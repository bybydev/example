import Foundation

/// Platform-neutral composition root for the BYOK data and runtime layer.
///
/// App targets provide only host policy (storage namespaces) and credential
/// vaults. This type owns construction of the shared stores/runtimes so iOS
/// and macOS cannot silently drift in how provider, chat, project, library,
/// MCP, telemetry, or portability services are wired.
public struct BYOKCoreServices {
  public let environment: BYOKStorageEnvironment
  public let telemetryRecorder: TelemetryRecorder
  public let modelCatalog: ModelCatalogStore

  public let providerRegistry: ProviderRegistry
  public let providerWorkspace: ProviderWorkspaceStore
  public let credentialVault: any CredentialVault
  public let accountManager: ProviderAccountManager
  public let providerRuntime: ProviderRuntime
  public let starterPreviewService: StarterPreviewService?
  public let streamingRuntime: any ProviderStreamingRuntime

  public let fileBlobStore: FileAttachmentBlobStore
  public let conversationSearchIndex: ConversationSearchIndexStore
  public let conversationStore: ConversationStore
  public let libraryStore: LibraryStore
  public let projectWorkspace: ProjectWorkspaceStore
  public let memoryStore: MemoryStore

  public let mcpWorkspace: MCPWorkspaceStore
  public let mcpCredentialVault: any MCPCredentialVault
  public let mcpRuntime: MCPRemoteRuntime
  public let approvalCenter: MCPToolApprovalCenter
  public let elicitationCenter: MCPElicitationCenter

  public let toolRuntime: ToolRuntime
  public let builtInToolRuntime: BuiltInToolRuntime
  public let conversationToolRuntime: MCPConversationToolRuntime
  public let chatRuntime: ChatRuntime

  public let baseDataPortability: DataPortabilityService
  public let dataPortability: ProjectAwareDataPortabilityService

  /// Standard composition validates and installs the built-in provider catalog.
  public init(
    environment: BYOKStorageEnvironment,
    credentialVault: any CredentialVault,
    mcpCredentialVault: any MCPCredentialVault,
    toolRuntime: ToolRuntime = ToolRuntime(),
    telemetryRecorder: TelemetryRecorder? = nil,
    modelCatalog: ModelCatalogStore? = nil,
    starterPreviewService: StarterPreviewService? = nil,
    isWebSearchEnabled: (@Sendable () async -> Bool)? = nil,
    isWebFetchEnabled: (@Sendable () async -> Bool)? = nil
  ) throws {
    let providerRegistry = try ProviderRegistry.builtIn()
    self.init(
      environment: environment,
      providerRegistry: providerRegistry,
      credentialVault: credentialVault,
      mcpCredentialVault: mcpCredentialVault,
      toolRuntime: toolRuntime,
      telemetryRecorder: telemetryRecorder,
      modelCatalog: modelCatalog,
      starterPreviewService: starterPreviewService,
      isWebSearchEnabled: isWebSearchEnabled,
      isWebFetchEnabled: isWebFetchEnabled
    )
  }

  /// Explicit-registry composition is nonthrowing. It exists so a host can
  /// construct enough of the graph to present recovery UI after provider
  /// catalog validation itself failed; normal app startup should use the
  /// validating initializer above.
  public init(
    environment: BYOKStorageEnvironment,
    providerRegistry: ProviderRegistry,
    credentialVault: any CredentialVault,
    mcpCredentialVault: any MCPCredentialVault,
    toolRuntime: ToolRuntime = ToolRuntime(),
    telemetryRecorder: TelemetryRecorder? = nil,
    modelCatalog: ModelCatalogStore? = nil,
    starterPreviewService: StarterPreviewService? = nil,
    isWebSearchEnabled: (@Sendable () async -> Bool)? = nil,
    isWebFetchEnabled: (@Sendable () async -> Bool)? = nil
  ) {
    self.environment = environment
    let telemetryRecorder = telemetryRecorder ?? environment.makeTelemetryRecorder()
    self.telemetryRecorder = telemetryRecorder
    self.providerRegistry = providerRegistry

    let layout = environment.layout
    let modelCatalog = modelCatalog ?? ModelCatalogStore(
      persistence: JSONFileModelCatalogPersistence(
        catalogFileURL: layout.modelCatalogFile,
        metadataFileURL: layout.modelCatalogMetadataFile
      )
    )
    self.modelCatalog = modelCatalog
    let providerWorkspace = ProviderWorkspaceStore(
      persistence: JSONFileProviderWorkspacePersistence(fileURL: layout.providersFile)
    )
    self.providerWorkspace = providerWorkspace
    self.credentialVault = credentialVault

    let accountManager = ProviderAccountManager(
      registry: providerRegistry,
      workspace: providerWorkspace,
      vault: credentialVault
    )
    self.accountManager = accountManager

    let providerRuntime = ProviderRuntime(
      registry: providerRegistry,
      workspace: providerWorkspace,
      accounts: accountManager
    )
    self.providerRuntime = providerRuntime
    self.starterPreviewService = starterPreviewService

    let fileBlobStore = FileAttachmentBlobStore(directory: layout.filesDirectory)
    self.fileBlobStore = fileBlobStore

    let conversationSearchIndex = ConversationSearchIndexStore(
      databaseURL: layout.searchIndexDatabaseFile
    )
    self.conversationSearchIndex = conversationSearchIndex

    let conversationStore = ConversationStore(
      persistence: JSONFileConversationWorkspacePersistence(
        directory: layout.conversationsDirectory
      ),
      blobs: fileBlobStore,
      searchIndex: conversationSearchIndex
    )
    self.conversationStore = conversationStore

    let libraryStore = LibraryStore(
      persistence: JSONFileLibraryWorkspacePersistence(fileURL: layout.libraryFile),
      blobs: fileBlobStore
    )
    self.libraryStore = libraryStore

    let projectWorkspace = ProjectWorkspaceStore(
      persistence: JSONFileProjectWorkspacePersistence(fileURL: layout.projectsFile),
      blobs: fileBlobStore
    )
    self.projectWorkspace = projectWorkspace

    let memoryStore = MemoryStore(
      persistence: JSONFileMemoryWorkspacePersistence(fileURL: layout.memoryFile)
    )
    self.memoryStore = memoryStore

    let mcpWorkspace = MCPWorkspaceStore(
      persistence: JSONFileMCPWorkspacePersistence(fileURL: layout.mcpServersFile)
    )
    self.mcpWorkspace = mcpWorkspace
    self.mcpCredentialVault = mcpCredentialVault

    let mcpRuntime = MCPRemoteRuntime(
      workspace: mcpWorkspace,
      vault: mcpCredentialVault,
      transport: MCPHTTPTransport(telemetryRecorder: telemetryRecorder)
    )
    self.mcpRuntime = mcpRuntime

    let approvalCenter = MCPToolApprovalCenter()
    self.approvalCenter = approvalCenter
    let elicitationCenter = MCPElicitationCenter()
    self.elicitationCenter = elicitationCenter

    self.toolRuntime = toolRuntime
    let builtInToolRuntime = BuiltInToolRuntime(
      conversations: conversationStore,
      extraLocalRuntime: toolRuntime,
      isWebFetchEnabled: isWebFetchEnabled,
      memoryStore: memoryStore,
      memoryEnabled: BYOKFeatureFlags.memory
    )
    self.builtInToolRuntime = builtInToolRuntime
    let conversationToolRuntime = MCPConversationToolRuntime(
      localRuntime: builtInToolRuntime,
      mcpRuntime: mcpRuntime,
      workspace: mcpWorkspace,
      projectWorkspace: projectWorkspace,
      approvals: approvalCenter,
      elicitations: elicitationCenter,
      telemetryRecorder: telemetryRecorder
    )
    self.conversationToolRuntime = conversationToolRuntime

    let streamingRuntime: any ProviderStreamingRuntime =
      starterPreviewService != nil
      ? RoutingProviderStreamingRuntime(
        primary: providerRuntime,
        starterPreview: starterPreviewService
      )
      : providerRuntime
    self.streamingRuntime = streamingRuntime
    let chatRuntime = ChatRuntime(
      providerRuntime: streamingRuntime,
      providerWorkspace: providerWorkspace,
      conversations: conversationStore,
      toolRuntime: conversationToolRuntime,
      telemetryRecorder: telemetryRecorder,
      injectCurrentDateContext: BYOKFeatureFlags.injectCurrentDateContext,
      memoryStore: memoryStore,
      memoryEnabled: BYOKFeatureFlags.memory,
      isWebSearchEnabled: isWebSearchEnabled
    )
    self.chatRuntime = chatRuntime

    let baseDataPortability = DataPortabilityService(
      providers: providerWorkspace,
      conversations: conversationStore,
      accounts: accountManager,
      mcp: mcpWorkspace,
      mcpCredentials: mcpCredentialVault
    )
    self.baseDataPortability = baseDataPortability
    self.dataPortability = ProjectAwareDataPortabilityService(
      base: baseDataPortability,
      projects: projectWorkspace,
      conversations: conversationStore,
      library: libraryStore,
      blobs: fileBlobStore,
      memory: memoryStore
    )
  }

  /// Loads the platform-neutral persistent stores without probing providers or
  /// refreshing MCP servers. Conversation startup remains index-only and does
  /// not hydrate message shards.
  public func loadStoredState() async throws {
    await modelCatalog.load()
    try await providerRegistry.refreshBuiltIns()
    try await providerWorkspace.load()
    try await projectWorkspace.load()
    try await mcpRuntime.load()
    try await conversationStore.load()
    try await libraryStore.load()
    try await memoryStore.load()
  }
}

#if canImport(Security)
  extension BYOKCoreServices {
    /// Production Apple-platform composition using the namespaces supplied by
    /// the host environment. Tests and non-Security platforms use the protocol
    /// based initializer above with in-memory vaults.
    public static func secure(
      environment: BYOKStorageEnvironment,
      toolRuntime: ToolRuntime = ToolRuntime(),
      telemetryRecorder: TelemetryRecorder? = nil,
      starterPreviewConfiguration: StarterPreviewConfiguration? = .fromBundle(),
      isWebSearchEnabled: (@Sendable () async -> Bool)? = nil,
      isWebFetchEnabled: (@Sendable () async -> Bool)? = nil
    ) throws -> BYOKCoreServices {
      let starterPreviewService: StarterPreviewService? = starterPreviewConfiguration.map { config in
        let installationStore = UserDefaultsStarterInstallationIDStore(
          suiteName: environment.userDefaultsSuiteName
        )
        return StarterPreviewService(
          configuration: config,
          installationIDStore: installationStore
        )
      }
      return try BYOKCoreServices(
        environment: environment,
        credentialVault: KeychainCredentialVault(service: environment.credentialService),
        mcpCredentialVault: KeychainMCPCredentialVault(
          service: environment.mcpCredentialService
        ),
        toolRuntime: toolRuntime,
        telemetryRecorder: telemetryRecorder,
        starterPreviewService: starterPreviewService,
        isWebSearchEnabled: isWebSearchEnabled,
        isWebFetchEnabled: isWebFetchEnabled
      )
    }

    /// Recovery-only graph used after validating production composition fails.
    /// It deliberately has no provider definitions and must never be allowed to
    /// proceed to the ready state.
    public static func secureRecoveryFallback(
      environment: BYOKStorageEnvironment
    ) -> BYOKCoreServices {
      BYOKCoreServices(
        environment: environment,
        providerRegistry: ProviderRegistry(),
        credentialVault: KeychainCredentialVault(service: environment.credentialService),
        mcpCredentialVault: KeychainMCPCredentialVault(
          service: environment.mcpCredentialService
        )
      )
    }
  }
#endif
