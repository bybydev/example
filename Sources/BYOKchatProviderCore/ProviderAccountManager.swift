import Foundation

public actor ProviderAccountManager {
  public static let apiKeyField = "apiKey"
  private let registry: ProviderRegistry
  private let workspace: ProviderWorkspaceStore
  private let vault: any CredentialVault

  public init(
    registry: ProviderRegistry, workspace: ProviderWorkspaceStore, vault: any CredentialVault
  ) {
    self.registry = registry
    self.workspace = workspace
    self.vault = vault
  }

  public func synchronizeCustomProviders() async throws {
    let builtInIDs = Set(BuiltInProviders.all.map(\.id))
    // Legacy workspaces can contain a custom provider whose ID later became a
    // first-class built-in (for example `xai`). Custom accounts are already
    // self-contained by kind, so keep the stored definition for portability but
    // never let it replace the built-in registry entry.
    let custom = await workspace.customProviderDefinitions().filter {
      !builtInIDs.contains($0.id)
    }
    let customIDs = Set(custom.map(\.id))
    for definition in await registry.allDefinitions()
    where !definition.isBuiltIn && !customIDs.contains(definition.id) {
      try await registry.remove(definition.id)
    }
    for definition in custom {
      try await registry.replace(definition)
    }
  }

  /// Creates an account for a supported provider kind. `.openAICompatible`
  /// accounts require an endpoint and carry their auth/path/seed configuration
  /// directly; built-in kinds derive everything from the kind spec.
  @discardableResult
  public func createAccount(
    kind: ProviderKind,
    label: String,
    credential: String?,
    providerID: ProviderID? = nil,
    apiFamily: ProviderAPIFamily? = nil,
    chatCompletionsPath: String? = nil,
    modelsPath: String? = nil,
    authChoice: ProviderAuthentication? = nil,
    seedModelIDs: [String]? = nil,
    baseURLOverride: URL? = nil,
    additionalHeaders: [String: String] = [:],
    metadata: [String: String] = [:],
    defaultModelID: ModelID? = nil
  ) async throws -> ProviderAccount {
    let resolvedProviderID =
      providerID
      ?? kind.defaultProviderID
      ?? ProviderID(rawValue: UUID().uuidString.lowercased())
    let normalizedBaseURL = baseURLOverride.map { kind.normalizedBaseURL($0) }
    let resolvedCustomAPIFamily =
      kind == .openAICompatible ? apiFamily?.normalizedOpenAICompatibleFamily : nil
    let definition = kind.definition(
      providerID: resolvedProviderID,
      displayName: label,
      apiFamily: resolvedCustomAPIFamily,
      baseURLOverride: kind == .openAICompatible ? normalizedBaseURL : nil,
      chatPath: chatCompletionsPath,
      modelsPath: modelsPath,
      authentication: authChoice,
      seedModelIDs: seedModelIDs
    )
    try ProviderRegistry.validate(definition)
    if let normalizedBaseURL, kind != .openAICompatible {
      _ = try ProviderHTTP.endpoint(
        baseURL: normalizedBaseURL,
        path: definition.chatCompletionsPath,
        allowsLocalHTTP: definition.allowsLocalHTTP
      )
    }
    try validateAdditionalHeaders(
      additionalHeaders,
      kind: kind,
      authentication: definition.authentication
    )
    let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedLabel.isEmpty else {
      throw ProviderError.invalidRequest("Account label cannot be empty.")
    }
    let account = ProviderAccount(
      kind: kind,
      providerID: resolvedProviderID,
      label: trimmedLabel,
      apiFamily: resolvedCustomAPIFamily,
      chatCompletionsPath: kind == .openAICompatible ? chatCompletionsPath : nil,
      modelsPath: kind == .openAICompatible ? modelsPath : nil,
      authChoice: kind == .openAICompatible ? authChoice : nil,
      seedModelIDs: kind == .openAICompatible ? seedModelIDs : nil,
      baseURLOverride: normalizedBaseURL,
      additionalHeaders: additionalHeaders,
      metadata: metadata,
      defaultModelID: defaultModelID
    )
    try await workspace.upsertAccount(account)
    do {
      try await vault.setSecret(credential, accountID: account.id, field: Self.apiKeyField)
    } catch {
      try? await workspace.deleteAccount(account.id)
      throw error
    }
    return account
  }

  public func updateAccount(_ account: ProviderAccount) async throws {
    var normalizedAccount = account
    normalizedAccount.apiFamily =
      account.kind == .openAICompatible ? account.apiFamily?.normalizedOpenAICompatibleFamily : nil
    normalizedAccount.baseURLOverride = account.baseURLOverride.map {
      account.kind.normalizedBaseURL($0)
    }
    let definition = normalizedAccount.definition
    try ProviderRegistry.validate(definition)
    if let url = normalizedAccount.baseURLOverride {
      _ = try ProviderHTTP.endpoint(
        baseURL: url,
        path: normalizedAccount.kind == .openAICompatible ? definition.chatCompletionsPath : "/",
        allowsLocalHTTP: definition.allowsLocalHTTP
      )
    }
    try validateAdditionalHeaders(
      normalizedAccount.additionalHeaders,
      kind: normalizedAccount.kind,
      authentication: definition.authentication
    )
    try await workspace.upsertAccount(normalizedAccount)
  }

  public func setCredential(_ value: String?, accountID: ProviderAccountID) async throws {
    _ = try await workspace.account(id: accountID)
    try await vault.setSecret(value, accountID: accountID, field: Self.apiKeyField)
  }

  public func hasCredential(accountID: ProviderAccountID) async throws -> Bool {
    guard let value = try await vault.secret(accountID: accountID, field: Self.apiKeyField) else {
      return false
    }
    return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  public func resolvedAccount(id: ProviderAccountID) async throws -> ResolvedProviderAccount {
    let account = try await workspace.account(id: id)
    let secret = try await vault.secret(accountID: id, field: Self.apiKeyField)
    let definition = account.definition
    if definition.requiresCredential,
      secret?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false
    {
      throw ProviderError.missingCredential(account.providerID)
    }
    return .init(
      kind: account.kind,
      id: account.id,
      providerID: account.providerID,
      label: account.label,
      apiKey: secret,
      baseURLOverride: account.baseURLOverride,
      additionalHeaders: account.additionalHeaders,
      metadata: account.metadata,
      apiFamily: account.apiFamily,
      chatCompletionsPath: account.chatCompletionsPath,
      modelsPath: account.modelsPath,
      authChoice: account.authChoice,
      seedModelIDs: account.seedModelIDs
    )
  }

  @discardableResult
  public func deleteAccount(_ id: ProviderAccountID) async throws -> [ProviderAccountID] {
    try await workspace.deleteAccount(id)
    return await removeCredentialsBestEffort(accountIDs: [id])
  }

  public func removeAllCredentials() async throws {
    try await removeCredentials(accountIDs: await workspace.allAccounts().map(\.id))
  }

  public func removeCredentials(accountIDs: [ProviderAccountID]) async throws {
    let failures = await removeCredentialsBestEffort(accountIDs: accountIDs)
    guard failures.isEmpty else {
      throw ProviderError.credentialCleanupFailed(failures)
    }
  }

  public func removeCredentialsBestEffort(
    accountIDs: [ProviderAccountID]
  ) async -> [ProviderAccountID] {
    var failures: [ProviderAccountID] = []
    let uniqueIDs = Set(accountIDs).sorted { $0.rawValue < $1.rawValue }
    for accountID in uniqueIDs {
      do {
        try await vault.removeAll(accountID: accountID)
      } catch {
        failures.append(accountID)
      }
    }
    return failures
  }

  private func validateAdditionalHeaders(
    _ headers: [String: String],
    kind: ProviderKind,
    authentication: ProviderAuthentication
  ) throws {
    let policy = HTTPHeaderValidationPolicy.provider(kind: kind, authentication: authentication)
    do {
      try HTTPHeaderValidator.validateHeaders(headers, policy: policy)
    } catch HTTPHeaderValidationError.forbiddenHeader(let name) {
      throw ProviderError.unsafeHeader(name)
    } catch {
      throw ProviderError.invalidRequest(error.localizedDescription)
    }
  }
}

public actor ProviderRuntime {
  private let registry: ProviderRegistry
  private let workspace: ProviderWorkspaceStore
  private let accounts: ProviderAccountManager
  private let transport: any ProviderHTTPTransport

  public init(
    registry: ProviderRegistry,
    workspace: ProviderWorkspaceStore,
    accounts: ProviderAccountManager,
    transport: any ProviderHTTPTransport = URLSessionProviderHTTPTransport()
  ) {
    self.registry = registry
    self.workspace = workspace
    self.accounts = accounts
    self.transport = transport
  }

  public func registerCustomProvider(_ definition: ProviderDefinition) async throws {
    try await workspace.upsertCustomProvider(definition)
    try await registry.replace(definition)
  }

  public func deleteCustomProvider(_ id: ProviderID) async throws {
    try await workspace.deleteCustomProvider(id)
    try await registry.remove(id)
  }

  public func testConnection(accountID: ProviderAccountID, modelID: ModelID? = nil) async throws {
    let stored = try await workspace.account(id: accountID)
    let cachedModels = await workspace.modelRecords(for: accountID)
    let selectedModel = modelID ?? stored.defaultModelID ?? cachedModels.first?.model.id
    guard let selectedModel else { throw ProviderError.invalidModel }
    let resolved = try await accounts.resolvedAccount(id: accountID)
    let adapter = makeAdapter(for: resolved)
    try await adapter.testConnection(account: resolved, model: selectedModel)
  }

  @discardableResult
  public func refreshModels(accountID: ProviderAccountID) async throws -> [AccountModelRecord] {
    let resolved = try await accounts.resolvedAccount(id: accountID)
    // Capture the configuration actually sent to discovery, rather than a
    // separate workspace read that could precede an account edit.
    let expectedAccount = ProviderAccount(
      kind: resolved.kind, id: resolved.id, providerID: resolved.providerID, label: resolved.label,
      apiFamily: resolved.apiFamily, chatCompletionsPath: resolved.chatCompletionsPath,
      modelsPath: resolved.modelsPath, authChoice: resolved.authChoice,
      baseURLOverride: resolved.baseURLOverride, additionalHeaders: resolved.additionalHeaders,
      metadata: resolved.metadata
    )
    let adapter = makeAdapter(for: resolved)
    let models = try await adapter.listModels(account: resolved)
    // A credential may be replaced while discovery is in flight. Never accept
    // results from an obsolete key, even when endpoint settings are unchanged.
    let currentAccount = try await accounts.resolvedAccount(id: accountID)
    guard currentAccount.apiKey == resolved.apiKey else {
      throw ProviderError.invalidRequest("Connection credentials changed during model discovery.")
    }
    guard try await workspace.mergeModels(
      models, for: accountID, expectedAccount: expectedAccount, markRefreshed: true
    ) else {
      throw ProviderError.invalidRequest("Connection changed during model discovery.")
    }
    return await workspace.modelRecords(for: accountID)
  }

  public func generate(request: ProviderRequest, accountID: ProviderAccountID) async throws
    -> ProviderResponse
  {
    let resolved = try await accounts.resolvedAccount(id: accountID)
    let prepared = try await prepare(request, account: resolved)
    return try await makeAdapter(for: resolved).generate(request: prepared, account: resolved)
  }

  public func stream(request: ProviderRequest, accountID: ProviderAccountID) async throws
    -> AsyncThrowingStream<ProviderStreamEvent, Error>
  {
    let resolved = try await accounts.resolvedAccount(id: accountID)
    let prepared = try await prepare(request, account: resolved)
    return makeAdapter(for: resolved).stream(request: prepared, account: resolved)
  }

  private func prepare(_ request: ProviderRequest, account: ResolvedProviderAccount) async throws -> ProviderRequest {
    var request = request
    if request.capabilities == nil {
      let record = await workspace.modelRecords(for: account.id, includeHidden: true)
        .first { $0.model.id == request.model }
      request.capabilities = ModelCapabilityResolver.resolve(kind: account.kind, modelID: request.model, model: record?.model)
    }
    return try ModelRequestPolicy.prepare(request, kind: account.kind)
  }

  /// Direct-resolution entry points: callers that already hold a
  /// `ResolvedProviderAccount` (preview flows with nothing persisted) can run
  /// against it without an account ID.
  public func testConnection(account: ResolvedProviderAccount, modelID: ModelID) async throws {
    try await makeAdapter(for: account).testConnection(account: account, model: modelID)
  }

  public func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel] {
    try await makeAdapter(for: account).listModels(account: account)
  }

  /// Adapter selection switches on the account's kind and derived API family.
  /// Built-in kinds pin their API family; `.openAICompatible` accounts choose
  /// between OpenAI Chat Completions and OpenAI Responses.
  private func makeAdapter(for account: ResolvedProviderAccount) -> any ProviderAdapter {
    if account.kind == .xAI {
      return XAIResponsesAdapter(definition: account.definition, transport: transport)
    }

    switch account.definition.apiFamily {
    case .openAIChatCompletions:
      return OpenAICompatibleAdapter(definition: account.definition, transport: transport)
    case .openAIResponses:
      return OpenAIResponsesAdapter(definition: account.definition, transport: transport)
    case .anthropicMessages:
      return AnthropicMessagesAdapter(definition: account.definition, transport: transport)
    case .geminiGenerateContent:
      return GeminiGenerateContentAdapter(definition: account.definition, transport: transport)
    }
  }
}

