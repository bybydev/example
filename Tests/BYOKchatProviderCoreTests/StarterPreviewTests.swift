import Foundation
import Testing

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

@testable import BYOKchatProviderCore

private actor MockStarterHTTPTransport: ProviderHTTPTransport {
  var lastDataRequest: URLRequest?
  var lastStreamRequest: URLRequest?
  var nextDataResponse: ProviderHTTPResponse
  var nextStreamResponse: ProviderHTTPByteStream

  init(
    dataResponse: ProviderHTTPResponse = ProviderHTTPResponse(statusCode: 200, headers: [:], data: Data()),
    streamResponse: ProviderHTTPByteStream = ProviderHTTPByteStream(
      statusCode: 200,
      headers: ["content-type": "text/event-stream"],
      chunks: AsyncThrowingStream { $0.finish() }
    )
  ) {
    self.nextDataResponse = dataResponse
    self.nextStreamResponse = streamResponse
  }

  func setDataResponse(_ response: ProviderHTTPResponse) {
    nextDataResponse = response
  }

  func setStreamResponse(_ response: ProviderHTTPByteStream) {
    nextStreamResponse = response
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    lastDataRequest = request
    return nextDataResponse
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    lastStreamRequest = request
    return nextStreamResponse
  }
}

private func makeChunkStream(_ payloads: [String]) -> AsyncThrowingStream<Data, Error> {
  AsyncThrowingStream { continuation in
    for payload in payloads {
      continuation.yield(Data(payload.utf8))
    }
    continuation.finish()
  }
}

@Suite("Starter Preview")
struct StarterPreviewTests {
  private func makeConfig() -> StarterPreviewConfiguration {
    StarterPreviewConfiguration(
      baseURL: URL(string: "https://api.133043.xyz")!,
      appID: "byokchat",
      appKey: "test-byokchat-app-key-123456",
      appVersion: "1.6",
      appBuild: "42"
    )
  }

  @Test("Status refresh sends required proxy headers and decodes lifetime quota")
  func statusRefreshDecodesLifetimeQuota() async throws {
    let statusJSON = """
      {
        "app": { "id": "byokchat", "displayName": "BYOKchat" },
        "enabled": true,
        "plan": "free",
        "usage": {
          "limit": 10,
          "used": 3,
          "remaining": 7,
          "period": "lifetime",
          "resetsAt": null,
          "credits": { "balance": 0 },
          "totalRemaining": 7
        }
      }
      """
    let transport = MockStarterHTTPTransport(
      dataResponse: ProviderHTTPResponse(
        statusCode: 200,
        headers: ["content-type": "application/json"],
        data: Data(statusJSON.utf8)
      )
    )
    let idStore = InMemoryStarterInstallationIDStore(installationID: "install-uuid-12345678")
    let service = StarterPreviewService(
      configuration: makeConfig(),
      installationIDStore: idStore,
      transport: transport
    )

    let availability = await service.refreshStatus()
    let request = await transport.lastDataRequest

    #expect(request?.url?.absoluteString == "https://api.133043.xyz/v1/status")
    #expect(request?.value(forHTTPHeaderField: "X-App-ID") == "byokchat")
    #expect(request?.value(forHTTPHeaderField: "X-App-Key") == "test-byokchat-app-key-123456")
    #expect(request?.value(forHTTPHeaderField: "X-Installation-ID") == "install-uuid-12345678")
    #expect(request?.value(forHTTPHeaderField: "X-App-Version") == "1.6")
    #expect(request?.value(forHTTPHeaderField: "X-App-Build") == "42")

    guard case .available(let quota) = availability else {
      Issue.record("Expected available quota, got \(availability)")
      return
    }
    #expect(quota.limit == 10)
    #expect(quota.used == 3)
    #expect(quota.remaining == 7)
    #expect(quota.totalRemaining == 7)
    #expect(quota.period == "lifetime")
  }

  @Test("OpenAI-compatible SSE stream emits deltas, usage, and updates quota from headers")
  func streamsOpenAICompatibleSSE() async throws {
    let sseChunks = [
      "data: {\"id\":\"chatcmpl-1\",\"model\":\"deepseek-v4-flash\",\"choices\":[{\"delta\":{\"content\":\"Hello \"}}]}\n\n",
      "data: {\"id\":\"chatcmpl-1\",\"model\":\"deepseek-v4-flash\",\"choices\":[{\"delta\":{\"content\":\"world!\"},\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":12,\"completion_tokens\":4}}\n\n",
      "data: [DONE]\n\n",
    ]
    let transport = MockStarterHTTPTransport(
      streamResponse: ProviderHTTPByteStream(
        statusCode: 200,
        headers: [
          "content-type": "text/event-stream",
          "x-ai-proxy-usage-used": "1",
          "x-ai-proxy-usage-remaining": "9",
          "x-ai-proxy-usage-limit": "10",
          "x-ai-proxy-usage-period": "lifetime",
        ],
        chunks: makeChunkStream(sseChunks)
      )
    )
    let service = StarterPreviewService(
      configuration: makeConfig(),
      installationIDStore: InMemoryStarterInstallationIDStore(installationID: "install-uuid-12345678"),
      transport: transport
    )

    let request = ProviderRequest(
      model: StarterPreviewTarget.modelID,
      messages: [.init(role: .user, content: "Say hello")]
    )
    let stream = try await service.stream(request: request, accountID: StarterPreviewTarget.accountID)

    var deltas = ""
    var completed: ProviderResponse?
    for try await event in stream {
      switch event {
      case .textDelta(let value):
        deltas += value
      case .completed(let response):
        completed = response
      default:
        break
      }
    }

    let wireRequest = await transport.lastStreamRequest
    #expect(wireRequest?.url?.absoluteString == "https://api.133043.xyz/v1/chat/completions")
    #expect(wireRequest?.httpMethod == "POST")
    #expect(wireRequest?.value(forHTTPHeaderField: "X-App-ID") == "byokchat")
    #expect(wireRequest?.value(forHTTPHeaderField: "X-Installation-ID") == "install-uuid-12345678")
    #expect(deltas == "Hello world!")
    #expect(completed?.text == "Hello world!")
    #expect(completed?.providerID == StarterPreviewTarget.providerID)
    #expect(completed?.accountID == StarterPreviewTarget.accountID)
    #expect(completed?.modelID == StarterPreviewTarget.modelID)
    #expect(UsageAnalyticsFormatting.providerDisplayName(StarterPreviewTarget.providerID.rawValue) == "BYOKCloud")
    #expect(completed?.usage?.inputTokens == 12)
    #expect(completed?.usage?.outputTokens == 4)

    let availability = await service.currentAvailability()
    guard case .available(let quota) = availability else {
      Issue.record("Expected updated available quota, got \(availability)")
      return
    }
    #expect(quota.used == 1)
    #expect(quota.remaining == 9)
    #expect(quota.limit == 10)
    #expect(quota.period == "lifetime")
  }

  @Test("Lifetime quota exceeded transitions availability to exhausted")
  func handlesLifetimeQuotaExceeded() async throws {
    let errorJSON = """
      {
        "error": {
          "code": "lifetime_quota_exceeded",
          "message": "Lifetime free quota has been reached.",
          "requestId": "req-1"
        }
      }
      """
    let transport = MockStarterHTTPTransport(
      streamResponse: ProviderHTTPByteStream(
        statusCode: 429,
        headers: ["content-type": "application/json"],
        chunks: makeChunkStream([errorJSON])
      )
    )
    let service = StarterPreviewService(
      configuration: makeConfig(),
      installationIDStore: InMemoryStarterInstallationIDStore(installationID: "install-uuid-12345678"),
      transport: transport
    )

    let request = ProviderRequest(
      model: StarterPreviewTarget.modelID,
      messages: [.init(role: .user, content: "One more")]
    )

    do {
      _ = try await service.stream(request: request, accountID: StarterPreviewTarget.accountID)
      Issue.record("Expected starterQuotaExhausted error")
    } catch let error as ProviderError {
      #expect(error == .starterQuotaExhausted)
    }

    let availability = await service.currentAvailability()
    #expect(availability.isExhausted)
    #expect(!availability.canSend)
  }

  @Test("ChatRuntime executes Starter Preview turn with zero configured provider accounts")
  func chatRuntimeRunsStarterTurnWithoutProviderAccounts() async throws {
    let sseChunks = [
      "data: {\"id\":\"chatcmpl-2\",\"model\":\"deepseek-v4-flash\",\"choices\":[{\"delta\":{\"content\":\"Starter reply\"},\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":8,\"completion_tokens\":3}}\n\n",
      "data: [DONE]\n\n",
    ]
    let transport = MockStarterHTTPTransport(
      streamResponse: ProviderHTTPByteStream(
        statusCode: 200,
        headers: [
          "content-type": "text/event-stream",
          "x-ai-proxy-usage-used": "1",
          "x-ai-proxy-usage-remaining": "9",
          "x-ai-proxy-usage-limit": "10",
          "x-ai-proxy-usage-period": "lifetime",
        ],
        chunks: makeChunkStream(sseChunks)
      )
    )
    let starterService = StarterPreviewService(
      configuration: makeConfig(),
      installationIDStore: InMemoryStarterInstallationIDStore(installationID: "install-uuid-12345678"),
      transport: transport
    )

    let workspace = ProviderWorkspaceStore(persistence: InMemoryProviderWorkspacePersistence())
    let registry = try ProviderRegistry.builtIn()
    let accounts = ProviderAccountManager(
      registry: registry,
      workspace: workspace,
      vault: InMemoryCredentialVault()
    )
    let providerRuntime = ProviderRuntime(
      registry: registry,
      workspace: workspace,
      accounts: accounts
    )
    let routingRuntime = RoutingProviderStreamingRuntime(
      primary: providerRuntime,
      starterPreview: starterService
    )
    let conversationStore = ConversationStore(
      persistence: InMemoryConversationWorkspacePersistence(),
      blobs: InMemoryAttachmentBlobStore(),
      searchIndex: nil
    )
    let chatRuntime = ChatRuntime(
      providerRuntime: routingRuntime,
      providerWorkspace: workspace,
      conversations: conversationStore
    )

    let created = try await conversationStore.createConversation(
      providerID: StarterPreviewTarget.providerID,
      accountID: StarterPreviewTarget.accountID,
      modelID: StarterPreviewTarget.modelID,
      systemPrompt: "",
      options: .init()
    )

    var completedContent: String?
    for try await event in await chatRuntime.send(conversationID: created.id, userText: "Hi") {
      if case .completed(let message) = event {
        completedContent = message.content
      }
    }

    #expect(completedContent == "Starter reply")
    let providerSnapshot = await workspace.snapshot()
    #expect(providerSnapshot.accounts.isEmpty)

    let saved = try await conversationStore.conversation(id: created.id)
    #expect(saved.messages.count == 2)
    #expect(saved.messages.last?.content == "Starter reply")
    #expect(saved.messages.last?.status == .complete)
  }

  @Test("Wire message preparation strips tool roles and respects limits")
  func preparesBoundedWireMessages() {
    let messages: [ProviderMessage] = [
      .init(role: .system, content: "Be concise."),
      .init(role: .user, content: "First"),
      .init(role: .assistant, content: "First reply"),
      .init(role: .tool, content: "Ignored tool payload"),
      .init(role: .user, content: "Latest question"),
    ]

    let prepared = StarterPreviewService.prepareWireMessages(
      from: messages,
      maxMessages: 3,
      maxInputChars: 5_000
    )

    #expect(prepared.count == 3)
    #expect(prepared[0].role == "system")
    #expect(prepared[1].role == "assistant")
    #expect(prepared[1].content == "First reply")
    #expect(prepared[2].role == "user")
    #expect(prepared[2].content == "Latest question")
  }

  @Test("UserDefaults installation ID store persists across instances")
  func userDefaultsInstallationIDPersists() async {
    let suiteName = "byok-starter-install-id-\(UUID().uuidString)"
    defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

    let firstStore = UserDefaultsStarterInstallationIDStore(suiteName: suiteName)
    let firstID = await firstStore.loadOrCreateInstallationID()
    #expect(firstID.count >= 8)

    let secondStore = UserDefaultsStarterInstallationIDStore(suiteName: suiteName)
    let secondID = await secondStore.loadOrCreateInstallationID()
    #expect(secondID == firstID)
  }

  @Test("Hard 5xx outage degrades to unavailable and recovers when status succeeds")
  func outageDegradesAndRecovers() async {
    let transport = MockStarterHTTPTransport(
      dataResponse: ProviderHTTPResponse(
        statusCode: 502,
        headers: ["content-type": "text/html"],
        data: Data("<html>Bad Gateway</html>".utf8)
      )
    )
    let service = StarterPreviewService(
      configuration: makeConfig(),
      installationIDStore: InMemoryStarterInstallationIDStore(installationID: "install-uuid-12345678"),
      transport: transport
    )

    let duringOutage = await service.refreshStatus()
    if case .unavailable = duringOutage {
      #expect(!duringOutage.canSend)
    } else {
      Issue.record("Expected unavailable during 502 outage, got \(duringOutage)")
    }

    let recoveredJSON = """
      {
        "app": { "id": "byokchat", "displayName": "BYOKchat" },
        "enabled": true,
        "plan": "free",
        "usage": {
          "limit": 10,
          "used": 2,
          "remaining": 8,
          "period": "lifetime",
          "resetsAt": null,
          "credits": { "balance": 0 },
          "totalRemaining": 8
        }
      }
      """
    await transport.setDataResponse(
      ProviderHTTPResponse(
        statusCode: 200,
        headers: ["content-type": "application/json"],
        data: Data(recoveredJSON.utf8)
      )
    )

    let recovered = await service.refreshStatus()
    guard case .available(let quota) = recovered else {
      Issue.record("Expected recovered available quota, got \(recovered)")
      return
    }
    #expect(recovered.canSend)
    #expect(quota.remaining == 8)
  }

  @Test("Bundle configuration returns nil while Starter Preview feature flag is disabled")
  func bundleConfigurationRespectsFeatureFlag() {
    #expect(!StarterPreviewConfiguration.isFeatureEnabled)
    #expect(StarterPreviewConfiguration.fromBundle() == nil)
  }
}
