import Foundation
import Testing

@testable import BYOKchatProviderCore

private actor StubCatalogTransport: ProviderHTTPTransport {
  struct RecordedRequest: Sendable {
    var url: URL?
    var ifNoneMatch: String?
  }

  private var responses: [Result<ProviderHTTPResponse, Error>]
  private(set) var recordedRequests: [RecordedRequest] = []

  init(responses: [Result<ProviderHTTPResponse, Error>]) {
    self.responses = responses
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    recordedRequests.append(
      RecordedRequest(
        url: request.url,
        ifNoneMatch: request.value(forHTTPHeaderField: "If-None-Match")
      )
    )
    guard !responses.isEmpty else {
      throw ProviderError.transport(message: "No stubbed response.", completionUnknown: true)
    }
    return try responses.removeFirst().get()
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    throw ProviderError.invalidResponse
  }
}

@Suite("Two-layer model catalog", .serialized)
struct ModelCatalogTests {
  @Test("Bundled Layer 1 catalog decodes and powers seeds, reasoning, and pricing")
  func bundledCatalogBaseline() throws {
    ModelCatalogRegistry.resetToBundled()
    let bundled = try #require(ModelCatalog.bundled)
    #expect(bundled.schemaVersion == ModelCatalog.supportedSchemaVersion)
    #expect(bundled.revision > 0)
    #expect(!ProviderKind.openai.seedModels.isEmpty)
    #expect(!ProviderKind.anthropic.seedModels.isEmpty)
    #expect(!ProviderKind.gemini.seedModels.isEmpty)

    let openAI = ProviderAccount(kind: .openai, id: "oa", providerID: "openai", label: "OpenAI")
    let pricing = try #require(ModelPriceResolver.resolve(account: openAI, modelID: "gpt-6.2-astra", model: nil))
    #expect(pricing.source == "bundledCatalog")
    #expect(pricing.version == bundled.version)
  }

  @Test("Layer 2 remote refresh activates newer revision, caches ETag, and handles 304")
  func remoteRefreshAndConditionalETag() async throws {
    let bundled = try #require(ModelCatalog.bundled)
    var remote = bundled
    remote.revision = bundled.revision + 10
    remote.version = "2026-12-01"
    remote.providers["openai"]?.models.insert(
      ModelCatalog.ModelEntry(
        id: "gpt-6.3-nova",
        displayName: "GPT-6.3 Nova",
        contextWindow: 2_000_000,
        contextWindowKind: .combined,
        maxOutputTokens: 256_000,
        inputModalities: ["text", "image", "file"],
        outputModalities: ["text"],
        supportedParameters: ["max_output_tokens", "reasoning", "tools"]
      ),
      at: 0
    )
    let encodedRemote = try JSONEncoder().encode(remote)

    let persistence = InMemoryModelCatalogPersistence()
    let transport = StubCatalogTransport(responses: [
      .success(
        ProviderHTTPResponse(
          statusCode: 200,
          headers: ["ETag": "\"rev-next\""],
          data: encodedRemote
        )
      ),
      .success(
        ProviderHTTPResponse(
          statusCode: 304,
          headers: ["ETag": "\"rev-next\""],
          data: Data()
        )
      ),
    ])

    let store = ModelCatalogStore(
      remoteURL: URL(string: "https://spokiostudio.com/byokchat/catalog/v1/models.json")!,
      persistence: persistence,
      transport: transport,
      activatesGlobally: false
    )

    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let first = try await store.refresh(force: true, now: t0)
    #expect(first == .updated(revision: remote.revision, version: "2026-12-01"))

    let status = await store.status()
    #expect(status.source == .remote)
    #expect(status.revision == remote.revision)
    #expect(status.version == "2026-12-01")
    #expect(await store.activeCatalog()?.seedModels(for: .openai).first?.id == "gpt-6.3-nova")

    // Second refresh within TTL returns .upToDate without hitting the network.
    let throttled = try await store.refresh(force: false, now: t0.addingTimeInterval(60))
    #expect(throttled == .upToDate)
    #expect(await transport.recordedRequests.count == 1)

    // Forced refresh sends If-None-Match and keeps the cached remote snapshot on 304.
    let second = try await store.refresh(force: true, now: t0.addingTimeInterval(120))
    #expect(second == .notModified)
    let requests = await transport.recordedRequests
    #expect(requests.count == 2)
    #expect(requests[1].ifNoneMatch == "\"rev-next\"")
    #expect(await store.status().source == .remote)
  }

  @Test("Remote catalog older than or equal to bundled is ignored")
  func ignoresOlderOrEqualRemoteRevision() async throws {
    let bundled = try #require(ModelCatalog.bundled)
    let encodedSame = try JSONEncoder().encode(bundled)

    let persistence = InMemoryModelCatalogPersistence()
    let transport = StubCatalogTransport(responses: [
      .success(ProviderHTTPResponse(statusCode: 200, headers: [:], data: encodedSame))
    ])
    let store = ModelCatalogStore(
      persistence: persistence,
      transport: transport,
      activatesGlobally: false
    )

    let result = try await store.refresh(force: true)
    #expect(
      result
        == .ignoredOlderThanBundled(
          remoteRevision: bundled.revision,
          bundledRevision: bundled.revision
        )
    )
    #expect(await store.status().source == .bundled)
    #expect(try await persistence.loadCatalogData() == nil)
  }

  @Test("Invalid remote payload is rejected and never overwrites Layer 1")
  func rejectsInvalidRemoteCatalog() async throws {
    let badJSON = Data(#"{"schemaVersion":99,"revision":9999999999,"version":"future","generatedAt":"2030-01-01T00:00:00Z","providers":{},"pricing":{"currency":"USD","units":"USD per 1000000 tokens","entries":[]}}"#.utf8)
    let persistence = InMemoryModelCatalogPersistence()
    let transport = StubCatalogTransport(responses: [
      .success(ProviderHTTPResponse(statusCode: 200, headers: [:], data: badJSON))
    ])
    let store = ModelCatalogStore(
      persistence: persistence,
      transport: transport,
      activatesGlobally: false
    )

    await #expect(throws: ModelCatalogError.invalidCatalog) {
      _ = try await store.refresh(force: true)
    }
    #expect(await store.status().source == .bundled)
    #expect(try await persistence.loadCatalogData() == nil)
  }

  @Test("Cached Layer 2 catalog loads from disk on startup and clears if bundled is newer")
  func loadsCachedRemoteAndEvictsStaleCache() async throws {
    let bundled = try #require(ModelCatalog.bundled)
    var remote = bundled
    remote.revision = bundled.revision + 5
    remote.version = "2026-12-05"
    let remoteData = try JSONEncoder().encode(remote)

    let persistence = InMemoryModelCatalogPersistence(
      catalogData: remoteData,
      metadata: ModelCatalogMetadata(
        etag: "\"v5\"",
        cachedRevision: remote.revision,
        cachedVersion: remote.version
      )
    )

    let store = ModelCatalogStore(
      persistence: persistence,
      activatesGlobally: false
    )
    await store.load()
    #expect(await store.status().source == .remote)
    #expect(await store.status().revision == remote.revision)

    // Simulate an App Store upgrade whose bundled revision is newer than the cached remote revision.
    var newerBundled = bundled
    newerBundled.revision = remote.revision + 1
    newerBundled.version = "2026-12-10"
    let upgradedStore = ModelCatalogStore(
      persistence: persistence,
      activatesGlobally: false,
      bundledSnapshot: ModelCatalogSnapshot(source: .bundled, catalog: newerBundled)
    )
    await upgradedStore.load()
    #expect(await upgradedStore.status().source == .bundled)
    #expect(await upgradedStore.status().revision == newerBundled.revision)
    #expect(try await persistence.loadCatalogData() == nil)
  }

  @Test("Global registry activation updates pricing source to remoteCatalog and resets cleanly")
  func globalActivationUpdatesResolvers() throws {
    defer { ModelCatalogRegistry.resetToBundled() }
    let bundled = try #require(ModelCatalog.bundled)
    var remote = bundled
    remote.revision = bundled.revision + 1
    remote.version = "2026-12-02"
    remote.pricing.entries.append(
      ModelPricingCatalog.Entry(
        provider: "openai",
        modelIDs: ["gpt-6.9-test"],
        sourceURL: "https://developers.openai.com/api/docs/pricing",
        verifiedAt: "2026-12-02",
        rates: ModelPricingRates(input: "3", output: "15")
      )
    )

    let activated = ModelCatalogRegistry.activate(
      ModelCatalogSnapshot(source: .remote, catalog: remote)
    )
    #expect(activated)

    let openAI = ProviderAccount(kind: .openai, id: "oa", providerID: "openai", label: "OpenAI")
    let pricing = try #require(
      ModelPriceResolver.resolve(account: openAI, modelID: "gpt-6.9-test", model: nil)
    )
    #expect(pricing.source == "remoteCatalog")
    #expect(pricing.version == "2026-12-02")
    #expect(pricing.rates.input == "3")

    ModelCatalogRegistry.resetToBundled()
    #expect(ModelPriceResolver.resolve(account: openAI, modelID: "gpt-6.9-test", model: nil) == nil)
  }

  @Test("ModelCatalog decodes optional releasedAt, rejects invalid dates, and overrides discovery timestamps")
  func catalogReleaseDateValidationAndPrecedence() throws {
    defer { ModelCatalogRegistry.resetToBundled() }
    let bundled = try #require(ModelCatalog.bundled)

    // Invalid calendar date must fail catalog validation.
    var invalid = bundled
    invalid.revision = bundled.revision + 1
    invalid.providers["gemini"]?.models.insert(
      ModelCatalog.ModelEntry(
        id: "gemini-invalid-date",
        displayName: "Gemini Invalid",
        releasedAt: "2026-02-30"
      ),
      at: 0
    )
    let invalidData = try JSONEncoder().encode(invalid)
    #expect(ModelCatalog.decode(invalidData) == nil)

    // Valid YYYY-MM-DD populates seedModels and overrides live discovery timestamp.
    var valid = bundled
    valid.revision = bundled.revision + 2
    valid.providers["gemini"]?.models.insert(
      ModelCatalog.ModelEntry(
        id: "gemini-dated-alpha",
        displayName: "Gemini Dated Alpha",
        releasedAt: "2026-11-01"
      ),
      at: 0
    )
    let validData = try JSONEncoder().encode(valid)
    let decoded = try #require(ModelCatalog.decode(validData))
    let snapshot = ModelCatalogSnapshot(source: .remote, catalog: decoded)
    #expect(ModelCatalogRegistry.activate(snapshot))

    let expectedDate = try #require(ProviderModelReleaseDateParser.parseCatalogDay("2026-11-01"))
    let seeded = try #require(snapshot.seedModels(for: .gemini).first { $0.id == "gemini-dated-alpha" })
    #expect(seeded.releasedAt == expectedDate)

    let discoveredWithNoisyDate = ProviderModel(
      providerID: BuiltInProviders.geminiID,
      id: "gemini-dated-alpha",
      displayName: "Gemini Dated Alpha",
      releasedAt: Date(timeIntervalSince1970: 1_700_000_000)
    )
    #expect(discoveredWithNoisyDate.effectiveReleasedAt == expectedDate)
  }

  @Test("Release date parser and sort order handle newest-first, favorites, and undated fallback")
  func releaseDateParserAndSortOrder() throws {
    let jan = try #require(ProviderModelReleaseDateParser.parseISO8601("2025-01-15T00:00:00Z"))
    let jun = try #require(ProviderModelReleaseDateParser.parseISO8601("2025-06-20T12:30:00.500Z"))
    #expect(ProviderModelReleaseDateParser.parseUnixTimestamp(0) == nil)
    #expect(ProviderModelReleaseDateParser.parseUnixTimestamp(-5) == nil)
    #expect(ProviderModelReleaseDateParser.parseUnixTimestamp(1_000) == nil)
    #expect(ProviderModelReleaseDateParser.parseUnixTimestamp(1_736_899_200) == jan)
    #expect(ProviderModelReleaseDateParser.parseUnixTimestamp(1_736_899_200_000) == jan)

    let older = AccountModelRecord(
      accountID: "a",
      model: ProviderModel(providerID: "custom", id: "alpha", displayName: "Alpha", releasedAt: jan)
    )
    let newer = AccountModelRecord(
      accountID: "a",
      model: ProviderModel(providerID: "custom", id: "zeta", displayName: "Zeta", releasedAt: jun)
    )
    let undated = AccountModelRecord(
      accountID: "a",
      model: ProviderModel(providerID: "custom", id: "beta", displayName: "Beta")
    )
    let favorite = AccountModelRecord(
      accountID: "a",
      model: ProviderModel(providerID: "custom", id: "fav", displayName: "Omega"),
      isFavorite: true
    )

    let newestSorted = [older, undated, newer, favorite].sorted {
      ProviderModelSortOrder.newest.areInIncreasingOrder($0, $1)
    }
    #expect(newestSorted.map(\.model.id) == ["fav", "zeta", "alpha", "beta"])

    let nameSorted = [older, undated, newer, favorite].sorted {
      ProviderModelSortOrder.name.areInIncreasingOrder($0, $1)
    }
    #expect(nameSorted.map(\.model.id) == ["fav", "alpha", "beta", "zeta"])

    #expect(ProviderModelSortOrder.canSortByReleaseDate([older, newer]))
    #expect(ProviderModelSortOrder.canSortByReleaseDate([older, undated]))
    #expect(!ProviderModelSortOrder.canSortByReleaseDate([undated]))
    #expect(!ProviderModelSortOrder.canSortByReleaseDate([undated, favorite]))
    let sameDate = AccountModelRecord(
      accountID: "a",
      model: ProviderModel(providerID: "custom", id: "gamma", displayName: "Gamma", releasedAt: jan)
    )
    #expect(!ProviderModelSortOrder.canSortByReleaseDate([older, sameDate]))
  }

  @Test("Adapters parse release timestamps from OpenAI-compatible, Anthropic, and xAI discovery")
  func adaptersParseDiscoveryReleaseDates() async throws {
    // OpenAI-compatible (`created` Unix seconds)
    let compatPayload = Data(
      """
      {"data":[
        {"id":"alpha-old","created":1735689600},
        {"id":"zeta-new","created":1751328000},
        {"id":"zero-ts","created":0}
      ]}
      """.utf8
    )
    let compatAdapter = OpenAICompatibleAdapter(
      definition: ProviderDefinition(
        id: "custom-compat",
        displayName: "Custom",
        behavior: .genericOpenAICompatible,
        defaultBaseURL: URL(string: "https://example.com/v1")!,
        modelsPath: "/models",
        seedModels: []
      ),
      transport: StubCatalogTransport(responses: [
        .success(ProviderHTTPResponse(statusCode: 200, headers: [:], data: compatPayload))
      ])
    )
    let compatModels = try await compatAdapter.listModels(
      account: ResolvedProviderAccount(
        kind: .openAICompatible,
        id: "acc-compat",
        providerID: "custom-compat",
        label: "Custom",
        apiKey: "key"
      )
    )
    #expect(compatModels.map(\.id) == ["zeta-new", "alpha-old", "zero-ts"])
    #expect(compatModels[0].releasedAt == Date(timeIntervalSince1970: 1_751_328_000))
    #expect(compatModels[2].releasedAt == nil)

    // Anthropic (`created_at` RFC 3339)
    let anthropicPayload = Data(
      """
      {"data":[
        {"id":"claude-old","display_name":"Claude Old","created_at":"2024-10-22T00:00:00Z"},
        {"id":"claude-new","display_name":"Claude New","created_at":"2025-05-14T10:00:00Z"}
      ],"has_more":false}
      """.utf8
    )
    let anthropicDef = ProviderDefinition(
      id: BuiltInProviders.anthropicID,
      displayName: "Anthropic",
      apiFamily: .anthropicMessages,
      behavior: .anthropic,
      defaultBaseURL: URL(string: "https://api.anthropic.com")!,
      chatCompletionsPath: "/v1/messages",
      modelsPath: "/v1/models",
      authentication: .header(name: "x-api-key"),
      seedModels: []
    )
    let anthropicAdapter = AnthropicMessagesAdapter(
      definition: anthropicDef,
      transport: StubCatalogTransport(responses: [
        .success(ProviderHTTPResponse(statusCode: 200, headers: [:], data: anthropicPayload))
      ])
    )
    let anthropicModels = try await anthropicAdapter.listModels(
      account: ResolvedProviderAccount(
        kind: .anthropic,
        id: "acc-anth",
        providerID: BuiltInProviders.anthropicID,
        label: "Anthropic",
        apiKey: "key"
      )
    )
    #expect(anthropicModels.map(\.id) == ["claude-new", "claude-old"])
    #expect(anthropicModels[0].releasedAt != nil)

    // xAI (`/language-models` `created` Unix seconds)
    let xAIPayload = Data(
      """
      {"models":[
        {"id":"grok-alpha-old","created":1730000000,"input_modalities":["text"],"output_modalities":["text"]},
        {"id":"grok-zeta-new","created":1760000000,"input_modalities":["text"],"output_modalities":["text"]}
      ]}
      """.utf8
    )
    let xAIDef = ProviderDefinition(
      id: BuiltInProviders.xAIID,
      displayName: "xAI",
      apiFamily: .openAIResponses,
      behavior: .genericOpenAICompatible,
      defaultBaseURL: URL(string: "https://api.x.ai/v1")!,
      chatCompletionsPath: "/responses",
      modelsPath: "/models",
      authentication: .bearer,
      seedModels: [],
      kind: .xAI
    )
    let xAIAdapter = XAIResponsesAdapter(
      definition: xAIDef,
      transport: StubCatalogTransport(responses: [
        .success(ProviderHTTPResponse(statusCode: 200, headers: [:], data: xAIPayload))
      ])
    )
    let xAIModels = try await xAIAdapter.listModels(
      account: ResolvedProviderAccount(
        kind: .xAI,
        id: "acc-xai",
        providerID: BuiltInProviders.xAIID,
        label: "xAI",
        apiKey: "key"
      )
    )
    #expect(xAIModels.map(\.id) == ["grok-zeta-new", "grok-alpha-old"])
    #expect(xAIModels[0].releasedAt == Date(timeIntervalSince1970: 1_760_000_000))
  }
}
