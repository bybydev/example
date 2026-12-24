#if DEBUG
import AppFoundation
import BYOKchatProviderCore
import Foundation
import UIKit

enum BYOKSeedPreset: String, CaseIterable, Identifiable, Sendable {
  case showcase
  case rendererTest
  case uiTest

  var id: String { rawValue }

  var title: String {
    switch self {
    case .showcase: "Showcase (App Store & Video)"
    case .rendererTest: "Renderer All-in-One (Long Test)"
    case .uiTest: "UI Test (Minimal)"
    }
  }

  var subtitle: String {
    switch self {
    case .showcase:
      "9 providers, 8 projects, 7 MCP servers, 15 rich chats, 12 Library files, and 24 days of analytics."
    case .rendererTest:
      "Shared 10-turn all-features renderer chat + 4 realistic companion chats, 4 projects, 3 MCP servers, Library files, and 14 days of analytics."
    case .uiTest:
      "Minimal deterministic set with 2 providers, 1 project, 1 MCP server, and 2 chats."
    }
  }
}

struct BYOKSeedConfiguration: Sendable, Equatable {
  var preset: BYOKSeedPreset
  var mode: BYOKSeedFixtures.SeedMode
  var selection: BYOKSeedFixtures.SeedSelection
  var preserveProvidersOnReset: Bool
  var themeID: String
  var proEnabled: Bool
  var openPaywallOnLaunch: Bool

  init(
    preset: BYOKSeedPreset = .showcase,
    mode: BYOKSeedFixtures.SeedMode = .resetAndSeed,
    selection: BYOKSeedFixtures.SeedSelection = .init(
      includeConversations: true,
      includeProjects: true,
      includeLibrary: true,
      includeTelemetry: true,
      includeMCPServers: true
    ),
    preserveProvidersOnReset: Bool = false,
    themeID: String = "aubergine",
    proEnabled: Bool = true,
    openPaywallOnLaunch: Bool = false
  ) {
    self.preset = preset
    self.mode = mode
    self.selection = selection
    self.preserveProvidersOnReset = preserveProvidersOnReset
    self.themeID = themeID
    self.proEnabled = proEnabled
    self.openPaywallOnLaunch = openPaywallOnLaunch
  }
}

@MainActor
enum BYOKSeedLaunchOptions {
  static let presetArgument = "-BYOKSeedPreset"
  static let themeArgument = "-BYOKSeedTheme"
  static let proArgument = "-BYOKSeedPro"
  static let openPaywallArgument = "-BYOKOpenPaywall"
  static let disableAnimationsArgument = "-BYOKDisableAnimations"
  static let legacyScreenshotArgument = "UI_TEST_SCREENSHOTS"

  private static var pendingLaunchSeed: BYOKSeedConfiguration?
  private static var pendingOpenPaywall = false

  static func prepareLaunchIfNeeded(arguments: [String] = ProcessInfo.processInfo.arguments) {
    if arguments.contains(disableAnimationsArgument) {
      UIView.setAnimationsEnabled(false)
    }

    guard let configuration = parse(arguments: arguments) else {
      pendingLaunchSeed = nil
      pendingOpenPaywall = false
      return
    }

    pendingLaunchSeed = configuration
    pendingOpenPaywall = configuration.openPaywallOnLaunch
    BYOKSeedDataService.applyDefaults(
      configuration,
      defaults: AppStorageEnvironment.current.makeUserDefaults()
    )
  }

  static func consumePendingLaunchSeed() -> BYOKSeedConfiguration? {
    defer { pendingLaunchSeed = nil }
    return pendingLaunchSeed
  }

  static func consumePendingOpenPaywall() -> Bool {
    defer { pendingOpenPaywall = false }
    return pendingOpenPaywall
  }

  static func parse(arguments: [String]) -> BYOKSeedConfiguration? {
    let hasPresetFlag = arguments.contains(presetArgument)
    let hasLegacyFlag = arguments.contains(legacyScreenshotArgument)
    guard hasPresetFlag || hasLegacyFlag else { return nil }

    let preset: BYOKSeedPreset
    if let rawPreset = value(after: presetArgument, in: arguments),
      let parsed = BYOKSeedPreset(rawValue: rawPreset)
    {
      preset = parsed
    } else {
      preset = .showcase
    }

    let validThemeIDs = Set(BYOKchatThemes.catalog.themes.map(\.id))
    let rawTheme = value(after: themeArgument, in: arguments)?.lowercased()
    let themeID = rawTheme.flatMap { validThemeIDs.contains($0) ? $0 : nil }
      ?? BYOKchatThemes.catalog.fallbackThemeID

    let proEnabled: Bool
    if let rawPro = value(after: proArgument, in: arguments)?.lowercased() {
      proEnabled = !(rawPro == "false" || rawPro == "0" || rawPro == "no")
    } else {
      proEnabled = true
    }

    let openPaywall = arguments.contains(openPaywallArgument)
    return BYOKSeedConfiguration(
      preset: preset,
      themeID: themeID,
      proEnabled: proEnabled,
      openPaywallOnLaunch: openPaywall
    )
  }

  private static func value(after flag: String, in arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
      return nil
    }
    let next = arguments[index + 1]
    return next.hasPrefix("-") ? nil : next
  }
}

enum BYOKSeedDataService {
  // MARK: - Stable Seed Identifiers

  static let heroConversationID: ConversationID = "seed-chat-hero"
  static let timelineSearchConversationID: ConversationID = "seed-chat-timeline-search"
  static let richRenderConversationID: ConversationID = "seed-chat-rich-render"
  static let reviewConversationID: ConversationID = "seed-chat-swift-audit"
  static let researchConversationID: ConversationID = "seed-chat-model-latency"
  static let travelConversationID: ConversationID = "seed-chat-tokyo-trip"
  static let designConversationID: ConversationID = "seed-chat-sidebar-polish"
  static let launchPricingConversationID: ConversationID = "seed-chat-launch-pricing"
  static let launchOnboardingConversationID: ConversationID = "seed-chat-launch-onboarding"
  static let launchBetaConversationID: ConversationID = "seed-chat-launch-beta"
  static let launchChecklistConversationID: ConversationID = "seed-chat-launch-checklist"
  static let launchMetricsConversationID: ConversationID = "seed-chat-launch-metrics"
  static let designTokensConversationID: ConversationID = "seed-chat-design-tokens"
  static let sdkDocsConversationID: ConversationID = "seed-chat-sdk-docs"
  static let homelabConversationID: ConversationID = "seed-chat-homelab-qwen"

  static let heroAssistantMessageID: ChatMessageID = "seed-msg-hero-assistant"
  static let timelineSearchAssistantMessageID: ChatMessageID = "seed-msg-timeline-search-assistant"
  static let richAssistantMessageID: ChatMessageID = "seed-msg-rich-assistant"

  static let anthropicAccountID: ProviderAccountID = "seed-account-anthropic"
  static let openAIAccountID: ProviderAccountID = "seed-account-openai"
  static let geminiAccountID: ProviderAccountID = "seed-account-gemini"
  static let deepSeekAccountID: ProviderAccountID = "seed-account-deepseek"
  static let openRouterAccountID: ProviderAccountID = "seed-account-openrouter"
  static let xAIAccountID: ProviderAccountID = "seed-account-xai"
  static let mistralAccountID: ProviderAccountID = "seed-account-mistral"
  static let ollamaAccountID: ProviderAccountID = "seed-account-ollama"
  static let lmStudioAccountID: ProviderAccountID = "seed-account-lmstudio"

  static let launchProjectID: ProjectID = "seed-project-launch"
  static let architectureProjectID: ProjectID = "seed-project-architecture"
  static let designSystemProjectID: ProjectID = "seed-project-design-system"
  static let researchProjectID: ProjectID = "seed-project-research"
  static let apiDocsProjectID: ProjectID = "seed-project-api-docs"
  static let marketingProjectID: ProjectID = "seed-project-marketing"
  static let travelProjectID: ProjectID = "seed-project-travel"
  static let homeLabProjectID: ProjectID = "seed-project-homelab"

  static let githubServerID: MCPServerID = "seed-mcp-github"
  static let webServerID: MCPServerID = "seed-mcp-web"
  static let linearServerID: MCPServerID = "seed-mcp-linear"
  static let notionServerID: MCPServerID = "seed-mcp-notion"
  static let supabaseServerID: MCPServerID = "seed-mcp-supabase"
  static let context7ServerID: MCPServerID = "seed-mcp-context7"
  static let figmaServerID: MCPServerID = "seed-mcp-figma"

  private static let launchChecklistAttachmentID = "seed-file-launch-checklist"
  private static let projectBriefAttachmentID = "seed-file-architecture-brief"
  private static let modelNotesAttachmentID = "seed-file-model-notes"
  private static let concurrencyNotesAttachmentID = "seed-file-concurrency-notes"
  private static let mcpSecurityAttachmentID = "seed-file-mcp-security"
  private static let onboardingCopyAttachmentID = "seed-file-onboarding-copy"
  private static let kyotoPlanAttachmentID = "seed-file-kyoto-plan"

  private static let simulatedPurchasesKey = "byokchat.simulatedPurchases"
  private static let themeStorageKey = "byokchat.themeState.v1"
  private static let onboardingCompletedKey = "byokchat.onboarding.completed.v1"
  private static let monthlyBudgetKey = "byokchat.usage.monthlyBudgetUSD"

  // MARK: - Public Entry Points

  @MainActor
  static func seedAll(
    _ configuration: BYOKSeedConfiguration,
    environment: BYOKStorageEnvironment = AppStorageEnvironment.current,
    telemetryRecorder: TelemetryRecorder? = nil
  ) async throws {
    try await seedStorage(
      configuration,
      environment: environment,
      telemetryRecorder: telemetryRecorder
    )
    applyDefaults(configuration, defaults: environment.makeUserDefaults())
  }

  /// Applies a seed configuration supporting both non-destructive Append / Merge
  /// and Reset & Seed (with optional preservation of configured provider accounts & keys).
  @MainActor
  static func applySeed(
    _ configuration: BYOKSeedConfiguration,
    services: BYOKCoreServices,
    activeTarget: (providerID: ProviderID, accountID: ProviderAccountID, modelID: ModelID),
    environment: BYOKStorageEnvironment = AppStorageEnvironment.current,
    telemetryRecorder: TelemetryRecorder? = nil
  ) async throws {
    if configuration.mode == .resetAndSeed, !configuration.preserveProvidersOnReset {
      try await seedAll(
        configuration,
        environment: environment,
        telemetryRecorder: telemetryRecorder
      )
      return
    }

    let now = Date()
    let recorder = telemetryRecorder ?? services.telemetryRecorder
    let selection = configuration.selection

    if configuration.mode == .resetAndSeed {
      try await services.conversationStore.deleteAllConversations()
      let existingProjects = await services.projectWorkspace.snapshot().projects
      for project in existingProjects {
        try await services.projectWorkspace.deleteProject(project.id)
      }
      let existingLibraryIDs = Set(await services.libraryStore.entries().map(\.id))
      if !existingLibraryIDs.isEmpty {
        try await services.libraryStore.deleteEntries(existingLibraryIDs)
      }
      if selection.includeMCPServers {
        let existingServers = await services.mcpWorkspace.allServers()
        for server in existingServers {
          try await services.mcpWorkspace.deleteServer(server.id)
        }
      }
      await recorder.clearAllTelemetry()
    }

    let conversationSpecs: [BYOKSeedFixtures.SeedConversationSpec] = switch configuration.preset {
    case .rendererTest:
      [
        BYOKSeedFixtures.rendererAllInOneConversation(referenceDate: now),
        BYOKSeedFixtures.markdownTortureTestConversation(referenceDate: now),
      ]
    case .showcase:
      BYOKSeedFixtures.allConversations(referenceDate: now)
    case .uiTest:
      BYOKSeedFixtures.minimalConversations(referenceDate: now)
    }

    var createdConversationsByProject: [String: [ConversationID]] = [:]
    var createdConversationIDs: [ConversationID] = []

    if selection.includeConversations {
      for (index, spec) in conversationSpecs.enumerated() {
        let existingSummaries = await services.conversationStore.conversationSummaries()
        for summary in existingSummaries where summary.title == spec.title {
          try await services.conversationStore.deleteConversation(summary.id)
        }
        let convID = ConversationID(rawValue: UUID().uuidString.lowercased())
        let built = BYOKSeedFixtures.makeChatConversation(
          from: spec,
          id: convID,
          providerID: activeTarget.providerID,
          accountID: activeTarget.accountID,
          modelID: activeTarget.modelID,
          baseDate: now.addingTimeInterval(Double(-3_600 * (index + 1)))
        )
        _ = try await services.conversationStore.saveConversation(built)
        createdConversationIDs.append(convID)
        if let projectKey = spec.projectKey {
          createdConversationsByProject[projectKey, default: []].append(convID)
        }
      }
    }

    if selection.includeProjects {
      let existingProjects = await services.projectWorkspace.snapshot().projects
      var projectsByName = Dictionary(
        existingProjects.map { ($0.name.lowercased(), $0) },
        uniquingKeysWith: { first, _ in first }
      )
      for spec in BYOKSeedFixtures.projects {
        let project: ChatProject
        if let existing = projectsByName[spec.name.lowercased()] {
          project = existing
        } else {
          let presets = spec.promptPresets.map {
            ProjectPromptPreset(id: $0.id, name: $0.name, prompt: $0.prompt)
          }
          let created = try await services.projectWorkspace.createProject(
            name: spec.name,
            symbolName: spec.symbolName,
            accentID: spec.accentID,
            accountID: activeTarget.accountID,
            modelID: activeTarget.modelID,
            instructions: spec.instructions,
            promptPresets: presets
          )
          projectsByName[spec.name.lowercased()] = created
          project = created
        }
        for conversationID in createdConversationsByProject[spec.key] ?? [] {
          try await services.projectWorkspace.assignConversation(conversationID, to: project.id)
        }
      }
    }

    if selection.includeLibrary {
      let assets = SeedAssetGenerator.generate(isShowcase: true)
      for file in BYOKSeedFixtures.libraryFiles {
        if let data = file.content.data(using: .utf8) {
          _ = try await services.libraryStore.add(
            filename: file.filename,
            mimeType: file.mimeType,
            data: data
          )
        }
      }
      _ = try await services.libraryStore.add(
        filename: "latency-p95-benchmark.png",
        mimeType: "image/png",
        data: assets.latencyChartPNG
      )
      _ = try await services.libraryStore.add(
        filename: "sync-pipeline-diagram.png",
        mimeType: "image/png",
        data: assets.architectureDiagramPNG
      )
    }

    if selection.includeMCPServers {
      for spec in BYOKSeedFixtures.mcpServers {
        guard let endpoint = URL(string: spec.endpointURLString) else { continue }
        let server = MCPRemoteServer(
          id: spec.id,
          name: spec.name,
          endpoint: endpoint,
          authentication: MCPAuthentication(kind: spec.authKind, headerName: spec.headerName),
          isEnabled: false,
          createdAt: now,
          updatedAt: now
        )
        try await services.mcpWorkspace.upsertServer(server)
      }
    }

    if selection.includeTelemetry {
      let events = BYOKSeedFixtures.telemetryEvents(
        referenceDate: now,
        conversationIDs: createdConversationIDs,
        primaryProviderID: activeTarget.providerID,
        primaryAccountID: activeTarget.accountID,
        primaryModelID: activeTarget.modelID
      )
      for event in events {
        await recorder.record(event)
      }
      await recorder.performMaintenance(referenceDate: now)
    }
  }

  @MainActor
  static func applyDefaults(
    _ configuration: BYOKSeedConfiguration,
    defaults: UserDefaults = .standard
  ) {
    defaults.set(true, forKey: onboardingCompletedKey)
    defaults.set(true, forKey: BYOKPurchaseStore.simulatedModeKey)

    if configuration.proEnabled {
      defaults.set([BYOKPurchaseStore.yearlyProductID], forKey: simulatedPurchasesKey)
    } else {
      defaults.removeObject(forKey: simulatedPurchasesKey)
    }

    let validTheme = BYOKchatThemes.catalog.theme(id: configuration.themeID)
      ?? BYOKchatThemes.catalog.fallbackTheme
    let committedID = (configuration.proEnabled || validTheme.access == .free)
      ? validTheme.id
      : BYOKchatThemes.catalog.fallbackThemeID
    let themeStore = UserDefaultsThemeStateStore(storageKey: themeStorageKey)
    themeStore.save(
      ThemeStoredState(
        selectedThemeID: validTheme.id,
        lastKnownHasPro: configuration.proEnabled,
        committedThemeID: committedID
      )
    )

    let pinnedIDs: Set<String> = switch configuration.preset {
    case .showcase:
      [
        heroConversationID.rawValue,
        timelineSearchConversationID.rawValue,
        richRenderConversationID.rawValue,
      ]
    case .rendererTest:
      [BYOKSeedFixtures.rendererAllInOneConversationID.rawValue]
    case .uiTest:
      [heroConversationID.rawValue]
    }
    defaults.set(SidebarPinStore.serialize(pinnedIDs), forKey: SidebarPinStore.storageKey)

    if configuration.preset == .showcase {
      defaults.set(30.0, forKey: monthlyBudgetKey)
    } else {
      defaults.removeObject(forKey: monthlyBudgetKey)
    }
  }

  @MainActor
  static func seedStorage(
    _ configuration: BYOKSeedConfiguration,
    environment: BYOKStorageEnvironment = AppStorageEnvironment.current,
    telemetryRecorder: TelemetryRecorder? = nil
  ) async throws {
    let now = Date()
    let recorder = telemetryRecorder ?? environment.makeTelemetryRecorder()
    let layout = environment.layout

    try await AppStorageBootstrap.resetLocalData(
      environment: environment,
      telemetryRecorder: recorder,
      createBackup: false
    )

    // resetLocalData clears onboarding & pins; restore seeded defaults right away.
    applyDefaults(configuration, defaults: environment.makeUserDefaults())

    try FileManager.default.createDirectory(
      at: environment.rootDirectory,
      withIntermediateDirectories: true
    )

    let isShowcase = configuration.preset == .showcase
    let isRendererTest = configuration.preset == .rendererTest
    let isRichWorkspace = isShowcase || isRendererTest
    let selection = configuration.selection
    let assets = SeedAssetGenerator.generate(isShowcase: isRichWorkspace)

    // 1. Providers + Keychain credentials via real store & vault.
    let providerWorkspace = ProviderWorkspaceStore(
      persistence: JSONFileProviderWorkspacePersistence(fileURL: layout.providersFile)
    )
    let providerData = try encodeStandard(providerState(now: now, isShowcase: isRichWorkspace))
    try await providerWorkspace.importConfiguration(providerData, strategy: .replaceExisting)

    let credentialVault = KeychainCredentialVault(service: environment.credentialService)
    let accountsNeedingKeys: [ProviderAccountID] = isRichWorkspace
      ? [
        anthropicAccountID,
        openAIAccountID,
        geminiAccountID,
        deepSeekAccountID,
        openRouterAccountID,
        xAIAccountID,
        mistralAccountID,
      ]
      : [anthropicAccountID, openAIAccountID]
    for accountID in accountsNeedingKeys {
      try await credentialVault.setSecret(
        "sk-byok-seed-demo-key",
        accountID: accountID,
        field: ProviderAccountManager.apiKeyField
      )
    }

    // 2. MCP servers, discovery snapshots, and chat tool configurations via real store & vault.
    if selection.includeMCPServers {
      let mcpWorkspace = MCPWorkspaceStore(
        persistence: JSONFileMCPWorkspacePersistence(fileURL: layout.mcpServersFile)
      )
      let mcpData = try encodeStandard(mcpState(now: now, isShowcase: isRichWorkspace))
      try await mcpWorkspace.importConfiguration(mcpData, strategy: .replaceExisting)

      let mcpVault = KeychainMCPCredentialVault(service: environment.mcpCredentialService)
      try await mcpVault.setCredential("byok-mcp-github-token", serverID: githubServerID)
      if isRichWorkspace {
        try await mcpVault.setCredential("byok-mcp-linear-token", serverID: linearServerID)
        try await mcpVault.setCredential("byok-mcp-notion-token", serverID: notionServerID)
        try await mcpVault.setCredential("byok-mcp-supabase-token", serverID: supabaseServerID)
        try await mcpVault.setCredential("byok-mcp-context7-token", serverID: context7ServerID)
        try await mcpVault.setCredential("byok-mcp-figma-token", serverID: figmaServerID)
      }
    }

    // 3. Shared blob store for chat attachments, project files, and Library items.
    let fileBlobStore = FileAttachmentBlobStore(directory: layout.filesDirectory)

    // 4. Conversations written as versioned ConversationShardRecord v1 shards (with blobs offloaded).
    let seededConversations: [ChatConversation] = selection.includeConversations
      ? (isRendererTest
        ? rendererTestConversations(now: now)
        : conversations(now: now, isShowcase: isShowcase, assets: assets))
      : []
    if !seededConversations.isEmpty {
      try await writeConversationShards(
        seededConversations,
        directory: layout.conversationsDirectory,
        blobs: fileBlobStore
      )
    }

    // 5. Projects + project reference files (with blobs offloaded and ISO-8601 dates).
    if selection.includeProjects {
      let seededProjects: ProjectWorkspaceState = isRendererTest
        ? rendererTestProjectState(now: now, assets: assets)
        : projectState(now: now, isShowcase: isShowcase, assets: assets)
      try await writeProjects(
        seededProjects,
        fileURL: layout.projectsFile,
        blobs: fileBlobStore
      )
    }

    // 6. Library entries via real LibraryStore.
    if selection.includeLibrary {
      let libraryStore = LibraryStore(
        persistence: JSONFileLibraryWorkspacePersistence(fileURL: layout.libraryFile),
        blobs: fileBlobStore
      )
      try await libraryStore.load()
      let seededLibraryEntries: [PortableLibraryEntry] = isRendererTest
        ? rendererTestLibraryEntries(now: now, assets: assets)
        : libraryEntries(now: now, isShowcase: isShowcase, assets: assets)
      try await libraryStore.restorePortableEntries(
        seededLibraryEntries,
        strategy: .replaceExisting
      )
    }

    // 7. Telemetry SQLite events for Analytics & Message Info.
    if selection.includeTelemetry {
      let seededTelemetry: [TelemetryEvent] = isRendererTest
        ? BYOKSeedFixtures.telemetryEvents(
          referenceDate: now,
          conversationIDs: seededConversations.map(\.id),
          primaryProviderID: BuiltInProviders.anthropicID,
          primaryAccountID: anthropicAccountID,
          primaryModelID: "claude-sonnet-5-5"
        )
        : telemetryEvents(now: now, isShowcase: isShowcase)
      for event in seededTelemetry {
        await recorder.record(event)
      }
      await recorder.performMaintenance(referenceDate: now)
    }
  }

  // MARK: - Persistence Helpers

  private static func writeConversationShards(
    _ conversations: [ChatConversation],
    directory: URL,
    blobs: FileAttachmentBlobStore
  ) async throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    var blobItems: [AttachmentBlobWriteItem] = []
    var strippedConversations: [ChatConversation] = []

    for var conversation in conversations {
      for messageIndex in conversation.messages.indices {
        guard var attachments = conversation.messages[messageIndex].attachments,
          !attachments.isEmpty
        else { continue }

        for attachmentIndex in attachments.indices {
          let payload = attachments[attachmentIndex].data
          if !payload.isEmpty {
            blobItems.append(
              AttachmentBlobWriteItem(
                id: attachments[attachmentIndex].id,
                data: payload,
                metadata: AttachmentBlobMetadata(
                  filename: attachments[attachmentIndex].filename,
                  mimeType: attachments[attachmentIndex].mimeType,
                  byteCount: payload.count,
                  createdAt: conversation.messages[messageIndex].createdAt
                )
              )
            )
            attachments[attachmentIndex].declaredByteCount = payload.count
            attachments[attachmentIndex].data = Data()
          }
        }
        conversation.messages[messageIndex].attachments = attachments
      }
      strippedConversations.append(conversation)
    }

    if !blobItems.isEmpty {
      try await blobs.writeBatchIfAbsent(blobItems)
    }

    for conversation in strippedConversations {
      let record = ConversationShardRecord(conversation: conversation)
      let data = try encodeStandard(record)
      try data.write(
        to: directory.appendingPathComponent("\(conversation.id.rawValue).json"),
        options: .atomic
      )
    }
  }

  private static func writeProjects(
    _ state: ProjectWorkspaceState,
    fileURL: URL,
    blobs: FileAttachmentBlobStore
  ) async throws {
    var mutableState = state
    var blobItems: [AttachmentBlobWriteItem] = []

    for projectIndex in mutableState.projects.indices {
      guard var files = mutableState.projects[projectIndex].files, !files.isEmpty else {
        continue
      }
      for fileIndex in files.indices {
        let payload = files[fileIndex].data
        if !payload.isEmpty {
          blobItems.append(
            AttachmentBlobWriteItem(
              id: files[fileIndex].id,
              data: payload,
              metadata: AttachmentBlobMetadata(
                filename: files[fileIndex].filename,
                mimeType: files[fileIndex].mimeType,
                byteCount: payload.count,
                createdAt: files[fileIndex].createdAt
              )
            )
          )
          files[fileIndex].declaredByteCount = payload.count
          files[fileIndex].data = Data()
        }
      }
      mutableState.projects[projectIndex].files = files
    }

    if !blobItems.isEmpty {
      try await blobs.writeBatchIfAbsent(blobItems)
    }

    let data = try encodeISO8601(mutableState)
    try data.write(to: fileURL, options: .atomic)
  }

  private static func encodeStandard<T: Encodable>(_ value: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
  }

  private static func encodeISO8601<T: Encodable>(_ value: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
  }

  // MARK: - Providers

  private static func providerState(now: Date, isShowcase: Bool) -> ProviderWorkspaceState {
    let claudeSonnet = ProviderModel(
      providerID: BuiltInProviders.anthropicID,
      id: "claude-sonnet-5-5",
      displayName: "Claude Sonnet 5.5",
      contextWindow: 1_000_000,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 128_000,
      supportedParameters: ["max_tokens", "thinking", "effort", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.000003",
      completionPricePerToken: "0.000015",
      cachedInputPricePerToken: "0.0000003"
    )
    let claudeOpus = ProviderModel(
      providerID: BuiltInProviders.anthropicID,
      id: "claude-opus-5-5",
      displayName: "Claude Opus 5.5",
      contextWindow: 1_000_000,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 128_000,
      supportedParameters: ["max_tokens", "thinking", "effort", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.000015",
      completionPricePerToken: "0.000075",
      cachedInputPricePerToken: "0.0000015"
    )
    let claudeHaiku = ProviderModel(
      providerID: BuiltInProviders.anthropicID,
      id: "claude-haiku-5-5",
      displayName: "Claude Haiku 5.5",
      contextWindow: 1_000_000,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 64_000,
      supportedParameters: ["max_tokens", "thinking", "effort", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.000001",
      completionPricePerToken: "0.000005",
      cachedInputPricePerToken: "0.0000001"
    )
    let claudeFable = ProviderModel(
      providerID: BuiltInProviders.anthropicID,
      id: "claude-fable-5-2",
      displayName: "Claude Fable 5.2",
      contextWindow: 1_000_000,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 64_000,
      supportedParameters: ["max_tokens", "thinking", "effort", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.000004",
      completionPricePerToken: "0.00002",
      cachedInputPricePerToken: "0.0000004"
    )
    let claudeMythos = ProviderModel(
      providerID: BuiltInProviders.anthropicID,
      id: "claude-mythos-5-2",
      displayName: "Claude Mythos 5.2",
      contextWindow: 1_000_000,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 128_000,
      supportedParameters: ["max_tokens", "thinking", "effort", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.00001",
      completionPricePerToken: "0.00005",
      cachedInputPricePerToken: "0.000001"
    )
    let gptAstra = ProviderModel(
      providerID: BuiltInProviders.openAIID,
      id: "gpt-6.3-astra",
      displayName: "GPT-6.3 Astra",
      contextWindow: 1_050_000,
      contextWindowKind: .combined,
      maxOutputTokens: 128_000,
      supportedParameters: ["max_output_tokens", "reasoning", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.0000025",
      completionPricePerToken: "0.00001",
      cachedInputPricePerToken: "0.000000625"
    )
    let gptSol = ProviderModel(
      providerID: BuiltInProviders.openAIID,
      id: "gpt-6.2-sol",
      displayName: "GPT-6.2 Sol",
      contextWindow: 1_050_000,
      contextWindowKind: .combined,
      maxOutputTokens: 128_000,
      supportedParameters: ["max_output_tokens", "reasoning", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.0000012",
      completionPricePerToken: "0.000006"
    )
    let gptTerra = ProviderModel(
      providerID: BuiltInProviders.openAIID,
      id: "gpt-6.1-terra",
      displayName: "GPT-6.1 Terra",
      contextWindow: 1_050_000,
      contextWindowKind: .combined,
      maxOutputTokens: 64_000,
      supportedParameters: ["max_output_tokens", "reasoning", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.0000004",
      completionPricePerToken: "0.000002"
    )
    let geminiHydrogen = ProviderModel(
      providerID: BuiltInProviders.geminiID,
      id: "gemini-4-hydrogen",
      displayName: "Gemini 4 Hydrogen",
      contextWindow: 1_048_576,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 65_536,
      supportedParameters: ["maxOutputTokens", "thinkingConfig", "tools"],
      inputModalities: ["text", "image", "audio", "file"],
      promptPricePerToken: "0.00000125",
      completionPricePerToken: "0.00001"
    )
    let geminiCarbon = ProviderModel(
      providerID: BuiltInProviders.geminiID,
      id: "gemini-4-carbon",
      displayName: "Gemini 4 Carbon",
      contextWindow: 1_048_576,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 65_536,
      supportedParameters: ["maxOutputTokens", "thinkingConfig", "tools"],
      inputModalities: ["text", "image", "audio", "file"],
      promptPricePerToken: "0.0000008",
      completionPricePerToken: "0.000005"
    )
    let geminiFlash = ProviderModel(
      providerID: BuiltInProviders.geminiID,
      id: "gemini-3.8-flash",
      displayName: "Gemini 3.8 Flash",
      contextWindow: 1_048_576,
      contextWindowKind: .inputOnly,
      maxOutputTokens: 65_536,
      supportedParameters: ["maxOutputTokens", "thinkingConfig", "tools"],
      inputModalities: ["text", "image", "audio", "file"],
      promptPricePerToken: "0.0000003",
      completionPricePerToken: "0.0000025"
    )
    let deepSeekPro = ProviderModel(
      providerID: BuiltInProviders.deepSeekID,
      id: "deepseek-v4-pro",
      displayName: "DeepSeek V4 Pro",
      contextWindow: 1_000_000,
      contextWindowKind: .combined,
      maxOutputTokens: 64_000,
      supportedParameters: ["temperature", "top_p", "max_tokens", "reasoning", "tools"],
      inputModalities: ["text"],
      promptPricePerToken: "0.00000055",
      completionPricePerToken: "0.0000022"
    )
    let deepSeekFlash = ProviderModel(
      providerID: BuiltInProviders.deepSeekID,
      id: "deepseek-flash",
      displayName: "DeepSeek Flash",
      contextWindow: 1_000_000,
      contextWindowKind: .combined,
      maxOutputTokens: 32_000,
      supportedParameters: ["temperature", "top_p", "max_tokens", "tools"],
      inputModalities: ["text"],
      promptPricePerToken: "0.0000002",
      completionPricePerToken: "0.0000008"
    )
    let openRouterClaude = ProviderModel(
      providerID: BuiltInProviders.openRouterID,
      id: "anthropic/claude-sonnet-5.5",
      displayName: "Claude Sonnet 5.5",
      contextWindow: 1_000_000,
      contextWindowKind: .combined,
      maxOutputTokens: 128_000,
      supportedParameters: ["temperature", "top_p", "max_tokens", "reasoning", "tools"],
      inputModalities: ["text", "image", "file"],
      promptPricePerToken: "0.000003",
      completionPricePerToken: "0.000015"
    )
    let grokFlagship = ProviderModel(
      providerID: BuiltInProviders.xAIID,
      id: "grok-4.7",
      displayName: "Grok 4.7",
      contextWindow: 500_000,
      contextWindowKind: .combined,
      maxOutputTokens: 64_000,
      supportedParameters: ["max_output_tokens", "reasoning", "tools"],
      inputModalities: ["text", "image"],
      promptPricePerToken: "0.000003",
      completionPricePerToken: "0.000015"
    )
    let mistralLarge = ProviderModel(
      providerID: BuiltInProviders.mistralID,
      id: "mistral-large-4-0",
      displayName: "Mistral Large 4",
      contextWindow: 1_048_576,
      contextWindowKind: .combined,
      maxOutputTokens: 32_000,
      supportedParameters: ["temperature", "top_p", "max_tokens", "tools"],
      inputModalities: ["text", "image"],
      promptPricePerToken: "0.000002",
      completionPricePerToken: "0.000006"
    )
    let qwenLocal = ProviderModel(
      providerID: BuiltInProviders.ollamaID,
      id: "qwen3:32b",
      displayName: "Qwen 3 32B",
      contextWindow: 131_072,
      contextWindowKind: .combined,
      maxOutputTokens: 16_384,
      supportedParameters: ["temperature", "top_p", "max_tokens", "tools"],
      inputModalities: ["text"]
    )
    let llamaLocal = ProviderModel(
      providerID: BuiltInProviders.lmStudioID,
      id: "llama-3.3-70b-instruct",
      displayName: "Llama 3.3 70B",
      contextWindow: 131_072,
      contextWindowKind: .combined,
      maxOutputTokens: 16_384,
      supportedParameters: ["temperature", "top_p", "max_tokens", "tools"],
      inputModalities: ["text"]
    )

    var accounts = [
      ProviderAccount(
        kind: .anthropic,
        id: anthropicAccountID,
        label: "Personal",
        defaultModelID: claudeSonnet.id,
        createdAt: now.addingTimeInterval(-86_400 * 28),
        updatedAt: now.addingTimeInterval(-900)
      ),
      ProviderAccount(
        kind: .openai,
        id: openAIAccountID,
        label: "Work",
        defaultModelID: gptAstra.id,
        createdAt: now.addingTimeInterval(-86_400 * 24),
        updatedAt: now.addingTimeInterval(-1_800)
      ),
    ]

    var records = [
      AccountModelRecord(
        accountID: anthropicAccountID,
        model: claudeSonnet,
        isFavorite: true,
        isManual: false,
        isAvailable: true
      ),
      AccountModelRecord(
        accountID: anthropicAccountID,
        model: claudeOpus,
        isFavorite: true,
        isManual: false,
        isAvailable: true
      ),
      AccountModelRecord(
        accountID: openAIAccountID,
        model: gptAstra,
        isFavorite: true,
        isManual: false,
        isAvailable: true
      ),
      AccountModelRecord(
        accountID: openAIAccountID,
        model: gptSol,
        isFavorite: false,
        isManual: false,
        isAvailable: true
      ),
    ]

    var providerDefaults: [String: String] = [
      BuiltInProviders.anthropicID.rawValue: anthropicAccountID.rawValue,
      BuiltInProviders.openAIID.rawValue: openAIAccountID.rawValue,
    ]
    var refreshTimes: [String: Date] = [
      anthropicAccountID.rawValue: now.addingTimeInterval(-900),
      openAIAccountID.rawValue: now.addingTimeInterval(-1_800),
    ]

    if isShowcase {
      records.append(contentsOf: [
        AccountModelRecord(
          accountID: anthropicAccountID,
          model: claudeHaiku,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: anthropicAccountID,
          model: claudeFable,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: anthropicAccountID,
          model: claudeMythos,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: openAIAccountID,
          model: gptTerra,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
      ])

      accounts.append(contentsOf: [
        ProviderAccount(
          kind: .gemini,
          id: geminiAccountID,
          label: "Personal",
          defaultModelID: geminiHydrogen.id,
          createdAt: now.addingTimeInterval(-86_400 * 21),
          updatedAt: now.addingTimeInterval(-2_700)
        ),
        ProviderAccount(
          kind: .deepSeek,
          id: deepSeekAccountID,
          label: "Personal",
          defaultModelID: deepSeekPro.id,
          createdAt: now.addingTimeInterval(-86_400 * 18),
          updatedAt: now.addingTimeInterval(-3_600)
        ),
        ProviderAccount(
          kind: .openRouter,
          id: openRouterAccountID,
          label: "Research",
          metadata: ["appTitle": "BYOK Chat"],
          defaultModelID: openRouterClaude.id,
          createdAt: now.addingTimeInterval(-86_400 * 15),
          updatedAt: now.addingTimeInterval(-4_500)
        ),
        ProviderAccount(
          kind: .xAI,
          id: xAIAccountID,
          label: "Personal",
          defaultModelID: grokFlagship.id,
          createdAt: now.addingTimeInterval(-86_400 * 12),
          updatedAt: now.addingTimeInterval(-5_400)
        ),
        ProviderAccount(
          kind: .mistral,
          id: mistralAccountID,
          label: "Personal",
          defaultModelID: mistralLarge.id,
          createdAt: now.addingTimeInterval(-86_400 * 10),
          updatedAt: now.addingTimeInterval(-6_300)
        ),
        ProviderAccount(
          kind: .ollama,
          id: ollamaAccountID,
          label: "Local Mac",
          defaultModelID: qwenLocal.id,
          createdAt: now.addingTimeInterval(-86_400 * 8),
          updatedAt: now.addingTimeInterval(-7_200)
        ),
        ProviderAccount(
          kind: .lmStudio,
          id: lmStudioAccountID,
          label: "Mac Studio",
          defaultModelID: llamaLocal.id,
          createdAt: now.addingTimeInterval(-86_400 * 5),
          updatedAt: now.addingTimeInterval(-8_100)
        ),
      ])

      records.append(contentsOf: [
        AccountModelRecord(
          accountID: geminiAccountID,
          model: geminiHydrogen,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: geminiAccountID,
          model: geminiCarbon,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: geminiAccountID,
          model: geminiFlash,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: deepSeekAccountID,
          model: deepSeekPro,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: deepSeekAccountID,
          model: deepSeekFlash,
          isFavorite: false,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: openRouterAccountID,
          model: openRouterClaude,
          isFavorite: true,
          isManual: true,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: xAIAccountID,
          model: grokFlagship,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: mistralAccountID,
          model: mistralLarge,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: ollamaAccountID,
          model: qwenLocal,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
        AccountModelRecord(
          accountID: lmStudioAccountID,
          model: llamaLocal,
          isFavorite: true,
          isManual: false,
          isAvailable: true
        ),
      ])

      providerDefaults[BuiltInProviders.geminiID.rawValue] = geminiAccountID.rawValue
      providerDefaults[BuiltInProviders.deepSeekID.rawValue] = deepSeekAccountID.rawValue
      providerDefaults[BuiltInProviders.openRouterID.rawValue] = openRouterAccountID.rawValue
      providerDefaults[BuiltInProviders.xAIID.rawValue] = xAIAccountID.rawValue
      providerDefaults[BuiltInProviders.mistralID.rawValue] = mistralAccountID.rawValue
      providerDefaults[BuiltInProviders.ollamaID.rawValue] = ollamaAccountID.rawValue
      providerDefaults[BuiltInProviders.lmStudioID.rawValue] = lmStudioAccountID.rawValue

      refreshTimes[geminiAccountID.rawValue] = now.addingTimeInterval(-2_700)
      refreshTimes[deepSeekAccountID.rawValue] = now.addingTimeInterval(-3_600)
      refreshTimes[openRouterAccountID.rawValue] = now.addingTimeInterval(-4_500)
      refreshTimes[xAIAccountID.rawValue] = now.addingTimeInterval(-5_400)
      refreshTimes[mistralAccountID.rawValue] = now.addingTimeInterval(-6_300)
      refreshTimes[ollamaAccountID.rawValue] = now.addingTimeInterval(-7_200)
      refreshTimes[lmStudioAccountID.rawValue] = now.addingTimeInterval(-8_100)
    }

    return ProviderWorkspaceState(
      accounts: accounts,
      modelRecords: records,
      defaultAccountID: anthropicAccountID,
      providerDefaultAccountIDs: providerDefaults,
      lastSuccessfulModelRefreshAt: refreshTimes
    )
  }

  // MARK: - Conversations

  private static func conversations(
    now: Date,
    isShowcase: Bool,
    assets: SeedAssets
  ) -> [ChatConversation] {
    var list = [
      heroConversation(now: now, assets: assets),
      richRenderConversation(now: now),
    ]

    if isShowcase {
      list.append(contentsOf: [
        timelineSearchConversation(now: now),
        launchPricingConversation(now: now),
        launchOnboardingConversation(now: now),
        reviewConversation(now: now),
        launchBetaConversation(now: now),
        launchChecklistConversation(now: now),
        designConversation(now: now),
        researchConversation(now: now),
        launchMetricsConversation(now: now),
        travelConversation(now: now),
        designTokensConversation(now: now),
        sdkDocsConversation(now: now),
        homelabConversation(now: now),
      ])
    }
    return list
  }

  private static func rendererTestConversations(now: Date) -> [ChatConversation] {
    let specs = BYOKSeedFixtures.allConversations(referenceDate: now)
    let targets: [(ProviderID, ProviderAccountID, ModelID)] = [
      (BuiltInProviders.anthropicID, anthropicAccountID, "claude-sonnet-5-5"),
      (BuiltInProviders.openAIID, openAIAccountID, "gpt-6.3-astra"),
      (BuiltInProviders.geminiID, geminiAccountID, "gemini-4-hydrogen"),
      (BuiltInProviders.openRouterID, openRouterAccountID, "anthropic/claude-sonnet-5.5"),
      (BuiltInProviders.geminiID, geminiAccountID, "gemini-3.8-flash"),
    ]
    return specs.enumerated().map { index, spec in
      let convID: ConversationID = index == 0
        ? BYOKSeedFixtures.rendererAllInOneConversationID
        : ConversationID(rawValue: "seed-chat-\(spec.key)")
      let target = targets[index % targets.count]
      let baseDate = now.addingTimeInterval(Double(-3_600 * (index + 1)))
      return BYOKSeedFixtures.makeChatConversation(
        from: spec,
        id: convID,
        providerID: target.0,
        accountID: target.1,
        modelID: target.2,
        baseDate: baseDate
      )
    }
  }

  private static func rendererTestProjectState(
    now: Date,
    assets: SeedAssets
  ) -> ProjectWorkspaceState {
    let accountMapping: [String: (ProviderAccountID, ModelID)] = [
      "architecture": (anthropicAccountID, "claude-sonnet-5-5"),
      "research": (openRouterAccountID, "anthropic/claude-sonnet-5.5"),
      "launch": (openAIAccountID, "gpt-6.3-astra"),
      "travel": (geminiAccountID, "gemini-3.8-flash"),
    ]
    var projectIDByKey: [String: ProjectID] = [:]
    let projects: [ChatProject] = BYOKSeedFixtures.projects.enumerated().map { index, spec in
      let projectID = ProjectID(rawValue: "seed-project-\(spec.key)")
      projectIDByKey[spec.key] = projectID
      let accountTarget = accountMapping[spec.key] ?? (anthropicAccountID, "claude-sonnet-5-5")
      let files: [ProjectFile]? = spec.key == "architecture"
        ? [
          ProjectFile(
            id: projectBriefAttachmentID,
            filename: "q4-release-brief.pdf",
            mimeType: "application/pdf",
            data: assets.releaseBriefPDF,
            createdAt: now.addingTimeInterval(-86_400 * 3)
          )
        ]
        : nil
      let presets = spec.promptPresets.map {
        ProjectPromptPreset(id: $0.id, name: $0.name, prompt: $0.prompt)
      }
      return ChatProject(
        id: projectID,
        name: spec.name,
        symbolName: spec.symbolName,
        accentID: spec.accentID,
        accountID: accountTarget.0,
        modelID: accountTarget.1,
        instructions: spec.instructions,
        createdAt: now.addingTimeInterval(Double(-86_400 * (12 - index * 2))),
        updatedAt: now.addingTimeInterval(Double(-3_600 * (index + 1))),
        files: files,
        promptPresets: presets.isEmpty ? nil : presets
      )
    }

    var memberships: [String: String] = [:]
    for (index, spec) in BYOKSeedFixtures.allConversations(referenceDate: now).enumerated() {
      guard let projectKey = spec.projectKey, let projectID = projectIDByKey[projectKey] else { continue }
      let convID = index == 0
        ? BYOKSeedFixtures.rendererAllInOneConversationID.rawValue
        : "seed-chat-\(spec.key)"
      memberships[convID] = projectID.rawValue
    }

    return ProjectWorkspaceState(
      projects: projects,
      conversationProjectIDs: memberships
    )
  }

  private static func rendererTestLibraryEntries(
    now: Date,
    assets: SeedAssets
  ) -> [PortableLibraryEntry] {
    var items: [PortableLibraryEntry] = BYOKSeedFixtures.libraryFiles.enumerated().compactMap { index, file in
      guard let data = file.content.data(using: .utf8) else { return nil }
      let timestamp = now.addingTimeInterval(Double(-1_800 * (index + 1)))
      return PortableLibraryEntry(
        entry: LibraryEntry(
          id: LibraryEntryID(rawValue: "seed-lib-shared-\(index + 1)"),
          filename: file.filename,
          kind: .file,
          mimeType: file.mimeType,
          byteCount: data.count,
          createdAt: timestamp,
          updatedAt: timestamp,
          source: .manual
        ),
        data: data
      )
    }
    items.append(contentsOf: [
      PortableLibraryEntry(
        entry: LibraryEntry(
          id: "seed-lib-latency-chart",
          filename: "latency-p95-benchmark.png",
          kind: .image,
          mimeType: "image/png",
          byteCount: assets.latencyChartPNG.count,
          createdAt: now.addingTimeInterval(-3_200),
          updatedAt: now.addingTimeInterval(-3_200),
          source: .manual
        ),
        data: assets.latencyChartPNG
      ),
      PortableLibraryEntry(
        entry: LibraryEntry(
          id: "seed-lib-sync-diagram",
          filename: "sync-pipeline-diagram.png",
          kind: .image,
          mimeType: "image/png",
          byteCount: assets.architectureDiagramPNG.count,
          createdAt: now.addingTimeInterval(-86_400),
          updatedAt: now.addingTimeInterval(-86_400),
          source: .manual
        ),
        data: assets.architectureDiagramPNG
      ),
      PortableLibraryEntry(
        entry: LibraryEntry(
          id: LibraryEntryID(rawValue: projectBriefAttachmentID),
          filename: "q4-release-brief.pdf",
          kind: .file,
          mimeType: "application/pdf",
          byteCount: assets.releaseBriefPDF.count,
          createdAt: now.addingTimeInterval(-86_400 * 3),
          updatedAt: now.addingTimeInterval(-86_400 * 3),
          source: .project(ProjectID(rawValue: "seed-project-architecture"))
        ),
        data: assets.releaseBriefPDF
      ),
    ])
    return items
  }

  private static func heroConversation(now: Date, assets: SeedAssets) -> ChatConversation {
    let userDate = now.addingTimeInterval(-1_500)
    let assistantDate = now.addingTimeInterval(-1_200)

    let specAttachment = ChatAttachment(
      id: launchChecklistAttachmentID,
      kind: .file,
      filename: "architecture-spec.md",
      mimeType: "text/markdown",
      data: assets.launchChecklistMarkdown
    )

    let searchToolName = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "search_code"
    )
    let toolRound = ChatToolRound(
      id: "seed-hero-tool-round",
      calls: [
        ChatToolCall(
          id: "seed-hero-tool-call-1",
          name: searchToolName,
          arguments: .object([
            "query": .string("GatewayCachePolicy staleWhileRevalidate")
          ])
        )
      ],
      results: [
        ChatToolResult(
          callID: "seed-hero-tool-call-1",
          name: searchToolName,
          content: .object([
            "status": .string("complete"),
            "matches": .number(3),
            "summary": .string("Verified GatewayCachePolicy and edge TTL headers in Sources/Gateway.")
          ])
        )
      ],
      assistantText: "",
      assistantReasoning: "",
      usage: ProviderUsage(inputTokens: 12_400, outputTokens: 640, cachedInputTokens: 7_200),
      createdAt: assistantDate.addingTimeInterval(-35)
    )

    return ChatConversation(
      id: heroConversationID,
      title: "API gateway caching strategy",
      createdAt: now.addingTimeInterval(-86_400 * 3),
      updatedAt: assistantDate,
      providerID: BuiltInProviders.anthropicID,
      accountID: anthropicAccountID,
      modelID: "claude-sonnet-5-5",
      systemPrompt: "Be concise, practical, and architecture-focused.",
      options: ProviderRequestOptions(
        reasoning: ReasoningOptions(enabled: true, effort: .high),
        webSearch: WebSearchOptions(enabled: true)
      ),
      messages: [
        ChatMessage(
          id: "seed-msg-hero-user",
          role: .user,
          content: "Review our gateway spec and turn it into the smallest high-confidence edge caching plan.",
          attachments: [specAttachment],
          createdAt: userDate,
          updatedAt: userDate,
          status: .complete,
          providerID: BuiltInProviders.anthropicID,
          accountID: anthropicAccountID,
          modelID: "claude-sonnet-5-5"
        ),
        ChatMessage(
          id: heroAssistantMessageID,
          role: .assistant,
          content: """
          ## Caching rollout plan

          Your origin read paths are already idempotent. Focus on these three high-leverage steps:

          1. **Serve stale-while-revalidate** for catalog responses so p95 stays under 40 ms during spikes.
          2. **Partition cache keys by tenant & locale** to prevent cross-account leaks on personalized headers.
          3. **Emit structured hit-rate telemetry** so cold-start regressions surface before traffic shifts.

          ```swift
          let policy = GatewayCachePolicy(
            maxAge: .seconds(60),
            staleWhileRevalidate: .seconds(300),
            varyHeaders: ["Accept-Language", "X-Tenant-ID"]
          )
          ```
          """,
          reasoning: """
          1. Checked `GatewayCachePolicy.swift` via GitHub MCP — existing middleware already parses `Vary` headers cleanly.
          2. Kept the rollout to three incremental changes that avoid rewriting origin invalidation hooks.
          3. Included a concrete Swift configuration struct matching the existing gateway module.
          """,
          toolRounds: [toolRound],
          createdAt: assistantDate,
          updatedAt: assistantDate,
          status: .complete,
          providerID: BuiltInProviders.anthropicID,
          accountID: anthropicAccountID,
          modelID: "claude-sonnet-5-5",
          finishReason: "stop",
          usage: ProviderUsage(
            inputTokens: 48_200,
            outputTokens: 6_420,
            cachedInputTokens: 29_400,
            reasoningTokens: 1_840
          ),
          metadata: [
            ChatBilling.costKey: "0.482",
            ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
            ChatBilling.completenessKey: "true",
            ChatBilling.inputPriceKey: "0.000003",
            ChatBilling.outputPriceKey: "0.000015",
            ChatBilling.modelRequestCountKey: "2",
            ChatBilling.toolCallCountKey: "1",
            "reasoningDurationSeconds": "5",
          ]
        ),
      ]
    )
  }

  private static func timelineSearchConversation(now: Date) -> ChatConversation {
    let userDate = now.addingTimeInterval(-2_700)
    let assistantDate = now.addingTimeInterval(-2_400)

    let searchToolName = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "search_code"
    )
    let toolRound = ChatToolRound(
      id: "seed-timeline-tool-round",
      calls: [
        ChatToolCall(
          id: "seed-timeline-tool-call-1",
          name: searchToolName,
          arguments: .object([
            "query": .string("SWIFT_DEFAULT_ACTOR_ISOLATION nonisolated")
          ])
        )
      ],
      results: [
        ChatToolResult(
          callID: "seed-timeline-tool-call-1",
          name: searchToolName,
          content: .object([
            "status": .string("complete"),
            "matches": .number(4),
            "summary": .string("Found 4 shared core modules using explicit nonisolated helpers.")
          ])
        )
      ],
      assistantText: "",
      assistantReasoning: "",
      usage: ProviderUsage(inputTokens: 9_800, outputTokens: 520, cachedInputTokens: 4_600),
      createdAt: assistantDate.addingTimeInterval(-22)
    )

    let searchResults = [
      ChatWebSearchResult(
        url: "https://www.swift.org/blog/swift-6.2-released/",
        title: "Swift 6.2 Approachable Concurrency"
      ),
      ChatWebSearchResult(
        url: "https://github.com/swiftlang/swift-evolution/blob/main/proposals/0466-control-default-actor-isolation.md",
        title: "SE-0466: Control Default Actor Isolation"
      ),
      ChatWebSearchResult(
        url: "https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md",
        title: "SE-0461: Run nonisolated async on Caller"
      ),
      ChatWebSearchResult(
        url: "https://developer.apple.com/documentation/swift/adoptingswift6",
        title: "Migrating to Swift 6 Concurrency"
      ),
    ]

    let webSearch = ChatWebSearchActivity(
      id: "seed-timeline-web-search-1",
      query: "Swift 6.2 default MainActor isolation",
      status: .completed,
      resultCount: searchResults.count,
      results: searchResults
    )

    let citations = searchResults.map {
      ChatCitation(url: $0.url, title: $0.title)
    }

    return ChatConversation(
      id: timelineSearchConversationID,
      title: "Swift 6.2 concurrency migration",
      createdAt: now.addingTimeInterval(-86_400 * 2),
      updatedAt: assistantDate,
      providerID: BuiltInProviders.anthropicID,
      accountID: anthropicAccountID,
      modelID: "claude-sonnet-5-5",
      options: ProviderRequestOptions(
        reasoning: ReasoningOptions(enabled: true, effort: .medium),
        webSearch: WebSearchOptions(enabled: true)
      ),
      messages: [
        ChatMessage(
          id: "seed-msg-timeline-user",
          role: .user,
          content: "What changes when we enable Swift 6.2 default MainActor isolation in our iOS app target?",
          createdAt: userDate,
          updatedAt: userDate,
          status: .complete,
          providerID: BuiltInProviders.anthropicID,
          accountID: anthropicAccountID,
          modelID: "claude-sonnet-5-5"
        ),
        ChatMessage(
          id: timelineSearchAssistantMessageID,
          role: .assistant,
          content: """
          ### Recommended migration steps

          1. **Keep the app target on `@MainActor` by default** so UI models and SwiftUI views drop repetitive annotations [1].
          2. **Mark pure parsers and I/O helpers `nonisolated`** or move CPU-heavy work into `@concurrent` async functions so it never blocks the main thread [2].
          3. **Leave your shared core package unisolated** — `SE-0461` keeps `nonisolated async` methods running on the caller's executor without extra hops [3].
          """,
          reasoning: "Cross-checked SE-0466 and SE-0461 against the repository's existing nonisolated core helpers to keep UI ergonomics clean without regressing background throughput.",
          toolRounds: [toolRound],
          citations: citations,
          webSearches: [webSearch],
          createdAt: assistantDate,
          updatedAt: assistantDate,
          status: .complete,
          providerID: BuiltInProviders.anthropicID,
          accountID: anthropicAccountID,
          modelID: "claude-sonnet-5-5",
          finishReason: "stop",
          usage: ProviderUsage(
            inputTokens: 34_600,
            outputTokens: 4_850,
            cachedInputTokens: 18_200,
            reasoningTokens: 1_240
          ),
          metadata: [
            ChatBilling.costKey: "0.394",
            ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
            ChatBilling.completenessKey: "true",
            ChatBilling.inputPriceKey: "0.000003",
            ChatBilling.outputPriceKey: "0.000015",
            ChatBilling.modelRequestCountKey: "2",
            ChatBilling.toolCallCountKey: "1",
            "reasoningDurationSeconds": "6",
          ]
        ),
      ]
    )
  }

  private static func richRenderConversation(now: Date) -> ChatConversation {
    let userDate = now.addingTimeInterval(-3_600)
    let assistantDate = now.addingTimeInterval(-3_300)

    return ChatConversation(
      id: richRenderConversationID,
      title: "Direct BYOK request architecture",
      createdAt: now.addingTimeInterval(-86_400 * 2),
      updatedAt: assistantDate,
      providerID: BuiltInProviders.openAIID,
      accountID: openAIAccountID,
      modelID: "gpt-6.3-astra",
      options: ProviderRequestOptions(
        reasoning: ReasoningOptions(enabled: true, effort: .medium)
      ),
      messages: [
        ChatMessage(
          id: "seed-msg-rich-user",
          role: .user,
          content: "Diagram our direct BYOK request flow, compare provider latencies, and give the blended cost equation.",
          createdAt: userDate,
          updatedAt: userDate,
          status: .complete,
          providerID: BuiltInProviders.openAIID,
          accountID: openAIAccountID,
          modelID: "gpt-6.3-astra"
        ),
        ChatMessage(
          id: richAssistantMessageID,
          role: .assistant,
          content: """
          ### Direct request flow

          ```mermaid
          flowchart LR
            A[iPhone App] -->|Keychain Key| B[Provider API]
            A -->|Local Policy| C[MCP Tools]
            B -->|SSE Stream| A
            C -->|Approved Result| A
          ```

          ### Provider benchmark

          | Provider | Median TTFT | Speed | Context |
          | :--- | ---: | ---: | ---: |
          | Anthropic | 0.72 s | 92 tok/s | 1M |
          | OpenAI | 0.84 s | 88 tok/s | 1M |
          | Gemini | 0.58 s | 124 tok/s | 1M |
          | Local Ollama | 0.31 s | 64 tok/s | 128K |

          ### Blended turn cost

          $$C_{\\text{turn}} = \\frac{T_{\\text{in}} \\cdot r_{\\text{in}} + T_{\\text{cache}} \\cdot r_{\\text{cache}} + T_{\\text{out}} \\cdot r_{\\text{out}}}{10^6}$$
          """,
          reasoning: "Combine a concise Mermaid diagram, aligned Markdown comparison table, and exact token-cost formula.",
          createdAt: assistantDate,
          updatedAt: assistantDate,
          status: .complete,
          providerID: BuiltInProviders.openAIID,
          accountID: openAIAccountID,
          modelID: "gpt-6.3-astra",
          finishReason: "stop",
          usage: ProviderUsage(
            inputTokens: 42_800,
            outputTokens: 7_420,
            cachedInputTokens: 21_400,
            reasoningTokens: 1_560
          ),
          metadata: [
            ChatBilling.costKey: "0.640",
            ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
            ChatBilling.completenessKey: "true",
            ChatBilling.inputPriceKey: "0.0000025",
            ChatBilling.outputPriceKey: "0.00001",
            ChatBilling.modelRequestCountKey: "2",
            ChatBilling.toolCallCountKey: "0",
            "reasoningDurationSeconds": "4",
          ]
        ),
      ]
    )
  }

  private static func makeShowcaseChat(
    id: ConversationID,
    title: String,
    daysAgo: Double,
    providerID: ProviderID,
    accountID: ProviderAccountID,
    modelID: ModelID,
    userPrompt: String,
    assistantReply: String,
    inputTokens: Int,
    outputTokens: Int,
    cachedInputTokens: Int = 0,
    reasoningTokens: Int = 0,
    costUSD: String,
    requestCount: Int = 2,
    toolCallCount: Int = 0,
    now: Date
  ) -> ChatConversation {
    let assistantDate = now.addingTimeInterval(-86_400 * daysAgo)
    let userDate = assistantDate.addingTimeInterval(-180)
    return ChatConversation(
      id: id,
      title: title,
      createdAt: assistantDate.addingTimeInterval(-3_600),
      updatedAt: assistantDate,
      providerID: providerID,
      accountID: accountID,
      modelID: modelID,
      messages: [
        ChatMessage(
          id: ChatMessageID(rawValue: "\(id.rawValue)-user"),
          role: .user,
          content: userPrompt,
          createdAt: userDate,
          updatedAt: userDate,
          status: .complete,
          providerID: providerID,
          accountID: accountID,
          modelID: modelID
        ),
        ChatMessage(
          id: ChatMessageID(rawValue: "\(id.rawValue)-assistant"),
          role: .assistant,
          content: assistantReply,
          createdAt: assistantDate,
          updatedAt: assistantDate,
          status: .complete,
          providerID: providerID,
          accountID: accountID,
          modelID: modelID,
          finishReason: "stop",
          usage: ProviderUsage(
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            cachedInputTokens: cachedInputTokens > 0 ? cachedInputTokens : nil,
            reasoningTokens: reasoningTokens > 0 ? reasoningTokens : nil
          ),
          metadata: [
            ChatBilling.costKey: costUSD,
            ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
            ChatBilling.completenessKey: "true",
            ChatBilling.modelRequestCountKey: String(requestCount),
            ChatBilling.toolCallCountKey: String(toolCallCount),
          ]
        ),
      ]
    )
  }

  private static func launchPricingConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: launchPricingConversationID,
      title: "Usage-based pricing tier analysis",
      daysAgo: 0.14,
      providerID: BuiltInProviders.anthropicID,
      accountID: anthropicAccountID,
      modelID: "claude-opus-5-5",
      userPrompt: "Compare flat monthly vs annual + lifetime tiers for a solo developer tool.",
      assistantReply: "Anchor the annual tier around 35% savings over monthly, keep lifetime at roughly 1.7x annual so early adopters fund roadmap work, and keep the core chat experience generous on Free.",
      inputTokens: 64_200,
      outputTokens: 8_940,
      cachedInputTokens: 32_100,
      reasoningTokens: 2_400,
      costUSD: "1.840",
      requestCount: 3,
      toolCallCount: 1,
      now: now
    )
  }

  private static func launchOnboardingConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: launchOnboardingConversationID,
      title: "First-run onboarding copy polish",
      daysAgo: 0.38,
      providerID: BuiltInProviders.openAIID,
      accountID: openAIAccountID,
      modelID: "gpt-6.3-astra",
      userPrompt: "Tighten our three onboarding slides so every headline stays under six words.",
      assistantReply: "Lead with concrete user value: 'Bring your own API keys', 'Connect tools on your terms', and 'Track every token locally'. Keep each subtitle to a single crisp sentence.",
      inputTokens: 52_400,
      outputTokens: 7_180,
      cachedInputTokens: 26_200,
      costUSD: "0.940",
      requestCount: 3,
      now: now
    )
  }

  private static func reviewConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: reviewConversationID,
      title: "Swift 6 actor isolation audit",
      daysAgo: 1.12,
      providerID: BuiltInProviders.openAIID,
      accountID: openAIAccountID,
      modelID: "gpt-6.3-astra",
      userPrompt: "What is the safest pattern for serializing actor writes while awaiting disk I/O?",
      assistantReply: "Queue mutations with a lightweight FIFO continuation gate inside the actor, compute the candidate snapshot after acquiring the gate, and publish in-memory state only after atomic persistence succeeds.",
      inputTokens: 78_600,
      outputTokens: 11_420,
      cachedInputTokens: 39_000,
      reasoningTokens: 2_100,
      costUSD: "1.420",
      requestCount: 4,
      toolCallCount: 2,
      now: now
    )
  }

  private static func launchBetaConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: launchBetaConversationID,
      title: "Beta feedback synthesis — Week 3",
      daysAgo: 1.85,
      providerID: BuiltInProviders.geminiID,
      accountID: geminiAccountID,
      modelID: "gemini-4-hydrogen",
      userPrompt: "Cluster the top 25 beta notes into ship blockers, polish items, and post-launch ideas.",
      assistantReply: "Three themes dominate: faster model switching from the composer, clearer cache-hit visibility in Message Info, and one-tap portable backups between iPhone and Mac.",
      inputTokens: 96_400,
      outputTokens: 14_200,
      cachedInputTokens: 48_000,
      costUSD: "1.180",
      requestCount: 4,
      now: now
    )
  }

  private static func launchChecklistConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: launchChecklistConversationID,
      title: "Release readiness verification",
      daysAgo: 2.6,
      providerID: BuiltInProviders.anthropicID,
      accountID: anthropicAccountID,
      modelID: "claude-sonnet-5-5",
      userPrompt: "Turn our engineering sign-off criteria into a focused pre-release QA checklist.",
      assistantReply: "Verify cold-start recovery on a fresh install, test streaming cancellation under packet loss, confirm Keychain migration across updates, and run backup round-trips between iOS and macOS.",
      inputTokens: 84_500,
      outputTokens: 10_800,
      cachedInputTokens: 42_000,
      reasoningTokens: 1_900,
      costUSD: "1.560",
      requestCount: 4,
      toolCallCount: 2,
      now: now
    )
  }

  private static func designConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: designConversationID,
      title: "Navigation drawer spacing & contrast",
      daysAgo: 3.4,
      providerID: BuiltInProviders.anthropicID,
      accountID: anthropicAccountID,
      modelID: "claude-opus-5-5",
      userPrompt: "Suggest spacing and contrast refinements for our iOS 26 navigation drawer.",
      assistantReply: "Keep primary destinations at 42 pt minimum touch targets, cap unpinned history at 20 rows, and separate pinned workspaces with a subtle 12 pt top cadence so scanning stays effortless.",
      inputTokens: 92_000,
      outputTokens: 12_600,
      cachedInputTokens: 54_000,
      reasoningTokens: 2_800,
      costUSD: "2.340",
      requestCount: 3,
      now: now
    )
  }

  private static func researchConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: researchConversationID,
      title: "Local Ollama vs cloud latency",
      daysAgo: 4.5,
      providerID: BuiltInProviders.openRouterID,
      accountID: openRouterAccountID,
      modelID: "anthropic/claude-sonnet-5.5",
      userPrompt: "When should I route prompts to Ollama on LAN instead of a cloud model?",
      assistantReply: "Use local models over Wi-Fi for sensitive drafts, offline workflows, and zero-cost iteration. Switch to cloud frontier models when you need deep multi-step reasoning, long context, or complex MCP tool chains.",
      inputTokens: 74_200,
      outputTokens: 9_800,
      cachedInputTokens: 24_000,
      costUSD: "1.380",
      requestCount: 3,
      toolCallCount: 1,
      now: now
    )
  }

  private static func launchMetricsConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: launchMetricsConversationID,
      title: "Launch week metrics & retention plan",
      daysAgo: 6.2,
      providerID: BuiltInProviders.deepSeekID,
      accountID: deepSeekAccountID,
      modelID: "deepseek-v4-pro",
      userPrompt: "Outline a privacy-respecting launch dashboard using only anonymous aggregate counters.",
      assistantReply: "Track first-provider connection rate, 7-day active chat return, and backup/restore completion using coarse counters—never log prompts, model responses, or user identifiers.",
      inputTokens: 88_400,
      outputTokens: 13_100,
      cachedInputTokens: 31_000,
      costUSD: "0.780",
      requestCount: 3,
      now: now
    )
  }

  private static func travelConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: travelConversationID,
      title: "Four-day Kyoto & Tokyo itinerary",
      daysAgo: 8.4,
      providerID: BuiltInProviders.geminiID,
      accountID: geminiAccountID,
      modelID: "gemini-3.8-flash",
      userPrompt: "Plan a calm four-day Japan work trip with mornings reserved for deep work.",
      assistantReply: "Block 8:00–12:00 at quiet hotel lounges, take the midday Shinkansen to Kyoto, and pair each afternoon with one walkable district: Higashiyama, Arashiyama, Daikanyama, and Yanaka.",
      inputTokens: 68_500,
      outputTokens: 11_900,
      costUSD: "0.520",
      requestCount: 4,
      now: now
    )
  }

  private static func designTokensConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: designTokensConversationID,
      title: "Dark mode contrast tokens audit",
      daysAgo: 11.3,
      providerID: BuiltInProviders.xAIID,
      accountID: xAIAccountID,
      modelID: "grok-4.7",
      userPrompt: "Audit our surface, border, and secondary foreground tokens for WCAG AA across 14 themes.",
      assistantReply: "Raise secondary text luminance slightly on OLED dark themes like Obsidian and Midnight, and keep elevated surfaces at least 6% lighter than the canvas for clear card separation.",
      inputTokens: 72_100,
      outputTokens: 10_400,
      cachedInputTokens: 28_000,
      costUSD: "1.460",
      requestCount: 3,
      now: now
    )
  }

  private static func sdkDocsConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: sdkDocsConversationID,
      title: "Streaming SSE error recovery guide",
      daysAgo: 15.2,
      providerID: BuiltInProviders.mistralID,
      accountID: mistralAccountID,
      modelID: "mistral-large-4-0",
      userPrompt: "Document clean retry semantics for mid-stream HTTP 429 and dropped SSE sockets.",
      assistantReply: "Distinguish pre-first-token failures (safe to retry automatically with jittered backoff) from partial-stream drops (preserve received output and prompt the user before retrying).",
      inputTokens: 104_000,
      outputTokens: 15_600,
      costUSD: "1.620",
      requestCount: 4,
      toolCallCount: 1,
      now: now
    )
  }

  private static func homelabConversation(now: Date) -> ChatConversation {
    makeShowcaseChat(
      id: homelabConversationID,
      title: "Quantized Qwen 3 32B on Mac Studio",
      daysAgo: 19.6,
      providerID: BuiltInProviders.ollamaID,
      accountID: ollamaAccountID,
      modelID: "qwen3:32b",
      userPrompt: "Compare Q4_K_M vs Q6_K memory footprint and tok/s on 64 GB unified memory.",
      assistantReply: "Q4_K_M fits comfortably at ~20 GB leaving headroom for 64K context at ~58–65 tok/s, while Q6_K improves subtle code refactoring accuracy at ~27 GB with ~46 tok/s.",
      inputTokens: 61_400,
      outputTokens: 8_900,
      costUSD: "0",
      requestCount: 3,
      now: now
    )
  }

  // MARK: - Projects

  private static func projectState(
    now: Date,
    isShowcase: Bool,
    assets: SeedAssets
  ) -> ProjectWorkspaceState {
    let searchCodeTool = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "search_code"
    )
    let openPRTool = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "open_pull_request"
    )

    let launchProject = ChatProject(
      id: launchProjectID,
      name: "Product Launch",
      symbolName: "paperplane.fill",
      accentID: "blue",
      accountID: anthropicAccountID,
      modelID: "claude-sonnet-5-5",
      instructions: "Keep recommendations crisp, native to iOS 26, and focused on shipping a high-quality release.",
      createdAt: now.addingTimeInterval(-86_400 * 18),
      updatedAt: now.addingTimeInterval(-1_200),
      files: [
        ProjectFile(
          id: launchChecklistAttachmentID,
          filename: "architecture-spec.md",
          mimeType: "text/markdown",
          data: assets.launchChecklistMarkdown,
          createdAt: now.addingTimeInterval(-86_400 * 5)
        ),
        ProjectFile(
          id: projectBriefAttachmentID,
          filename: "q4-release-brief.pdf",
          mimeType: "application/pdf",
          data: assets.releaseBriefPDF,
          createdAt: now.addingTimeInterval(-86_400 * 3)
        ),
        ProjectFile(
          id: onboardingCopyAttachmentID,
          filename: "onboarding-copy-v3.md",
          mimeType: "text/markdown",
          data: assets.onboardingCopyMarkdown,
          createdAt: now.addingTimeInterval(-86_400 * 1)
        ),
      ],
      mcpConfiguration: MCPChatToolConfiguration(
        enabledServerIDs: isShowcase
          ? [githubServerID, webServerID, linearServerID, context7ServerID]
          : [githubServerID],
        toolPolicies: [
          searchCodeTool: .alwaysAllow,
          openPRTool: .disabled,
        ]
      ),
      promptPresets: [
        ProjectPromptPreset(
          id: "seed-preset-release-review",
          name: "Release Review",
          prompt: "Audit the current release plan and call out any remaining ship blockers."
        ),
        ProjectPromptPreset(
          id: "seed-preset-changelog",
          name: "Release Notes",
          prompt: "Draft concise What's New notes highlighting direct BYOK privacy, Web Search, and MCP tools."
        ),
        ProjectPromptPreset(
          id: "seed-preset-qa",
          name: "Edge-Case QA",
          prompt: "Generate a focused failure-mode checklist covering offline recovery and backup restore."
        ),
      ]
    )

    var projects = [launchProject]
    var memberships: [String: String] = [
      heroConversationID.rawValue: launchProjectID.rawValue
    ]

    if isShowcase {
      projects.append(contentsOf: [
        ChatProject(
          id: architectureProjectID,
          name: "Core Architecture",
          symbolName: "cpu.fill",
          accentID: "indigo",
          accountID: openAIAccountID,
          modelID: "gpt-6.3-astra",
          instructions: "Enforce Swift 6 strict concurrency, atomic persistence, and zero third-party proxies.",
          createdAt: now.addingTimeInterval(-86_400 * 16),
          updatedAt: now.addingTimeInterval(-2_400),
          files: [
            ProjectFile(
              id: modelNotesAttachmentID,
              filename: "provider-pricing-sheet.pdf",
              mimeType: "application/pdf",
              data: assets.pricingSheetPDF,
              createdAt: now.addingTimeInterval(-86_400 * 4)
            ),
            ProjectFile(
              id: concurrencyNotesAttachmentID,
              filename: "swift-concurrency-notes.md",
              mimeType: "text/markdown",
              data: assets.concurrencyNotesMarkdown,
              createdAt: now.addingTimeInterval(-86_400 * 2)
            ),
          ]
        ),
        ChatProject(
          id: designSystemProjectID,
          name: "iOS Design System",
          symbolName: "paintpalette.fill",
          accentID: "pink",
          accountID: anthropicAccountID,
          modelID: "claude-opus-5-5",
          instructions: "Prioritize native iOS 26 Liquid Glass hierarchy, WCAG AA contrast, and Dynamic Type.",
          createdAt: now.addingTimeInterval(-86_400 * 14),
          updatedAt: now.addingTimeInterval(-86_400 * 3),
          files: [
            ProjectFile(
              id: mcpSecurityAttachmentID,
              filename: "mcp-security-policy.pdf",
              mimeType: "application/pdf",
              data: assets.mcpSecurityPDF,
              createdAt: now.addingTimeInterval(-86_400 * 6)
            )
          ]
        ),
        ChatProject(
          id: researchProjectID,
          name: "Model Research",
          symbolName: "sparkles",
          accentID: "purple",
          accountID: openRouterAccountID,
          modelID: "anthropic/claude-sonnet-5.5",
          instructions: "Compare frontier cloud and local models on TTFT, reasoning accuracy, and token cost.",
          createdAt: now.addingTimeInterval(-86_400 * 12),
          updatedAt: now.addingTimeInterval(-86_400 * 4)
        ),
        ChatProject(
          id: apiDocsProjectID,
          name: "API Docs & SDK",
          symbolName: "book.closed.fill",
          accentID: "teal",
          accountID: mistralAccountID,
          modelID: "mistral-large-4-0",
          instructions: "Write clear developer guides with runnable examples and explicit error semantics.",
          createdAt: now.addingTimeInterval(-86_400 * 11),
          updatedAt: now.addingTimeInterval(-86_400 * 6)
        ),
        ChatProject(
          id: marketingProjectID,
          name: "Marketing & Copy",
          symbolName: "megaphone.fill",
          accentID: "orange",
          accountID: deepSeekAccountID,
          modelID: "deepseek-v4-pro",
          instructions: "Keep copy concrete, honest, and focused on privacy, speed, and native craft.",
          createdAt: now.addingTimeInterval(-86_400 * 9),
          updatedAt: now.addingTimeInterval(-86_400 * 7)
        ),
        ChatProject(
          id: travelProjectID,
          name: "Tokyo Work Trip",
          symbolName: "airplane",
          accentID: "green",
          accountID: geminiAccountID,
          modelID: "gemini-3.8-flash",
          instructions: "Keep transit simple, protect morning focus blocks, and favor quiet neighborhoods.",
          createdAt: now.addingTimeInterval(-86_400 * 8),
          updatedAt: now.addingTimeInterval(-86_400 * 8),
          files: [
            ProjectFile(
              id: kyotoPlanAttachmentID,
              filename: "kyoto-transit-plan.pdf",
              mimeType: "application/pdf",
              data: assets.kyotoPlanPDF,
              createdAt: now.addingTimeInterval(-86_400 * 7)
            )
          ]
        ),
        ChatProject(
          id: homeLabProjectID,
          name: "Home Lab & Local AI",
          symbolName: "server.rack",
          accentID: "blue",
          accountID: ollamaAccountID,
          modelID: "qwen3:32b",
          instructions: "Optimize local inference throughput, quantization tradeoffs, and LAN security.",
          createdAt: now.addingTimeInterval(-86_400 * 6),
          updatedAt: now.addingTimeInterval(-86_400 * 9)
        ),
      ])

      // 7 chats in Product Launch so Project Detail looks richly populated.
      memberships[launchPricingConversationID.rawValue] = launchProjectID.rawValue
      memberships[launchOnboardingConversationID.rawValue] = launchProjectID.rawValue
      memberships[launchBetaConversationID.rawValue] = launchProjectID.rawValue
      memberships[launchChecklistConversationID.rawValue] = launchProjectID.rawValue
      memberships[designConversationID.rawValue] = launchProjectID.rawValue
      memberships[launchMetricsConversationID.rawValue] = launchProjectID.rawValue

      // Distribute remaining chats across the other projects.
      memberships[timelineSearchConversationID.rawValue] = architectureProjectID.rawValue
      memberships[richRenderConversationID.rawValue] = architectureProjectID.rawValue
      memberships[reviewConversationID.rawValue] = architectureProjectID.rawValue
      memberships[designTokensConversationID.rawValue] = designSystemProjectID.rawValue
      memberships[researchConversationID.rawValue] = researchProjectID.rawValue
      memberships[sdkDocsConversationID.rawValue] = apiDocsProjectID.rawValue
      memberships[travelConversationID.rawValue] = travelProjectID.rawValue
      memberships[homelabConversationID.rawValue] = homeLabProjectID.rawValue
    }

    return ProjectWorkspaceState(
      projects: projects,
      conversationProjectIDs: memberships
    )
  }

  // MARK: - MCP Servers

  private static func mcpState(now: Date, isShowcase: Bool) -> MCPWorkspaceState {
    let githubServer = MCPRemoteServer(
      id: githubServerID,
      name: "GitHub",
      endpoint: URL(string: "https://api.githubcopilot.com/mcp")!,
      authentication: MCPAuthentication(kind: .bearer),
      isEnabled: true,
      createdAt: now.addingTimeInterval(-86_400 * 16),
      updatedAt: now.addingTimeInterval(-900)
    )
    let githubSnapshot = MCPServerSnapshot(
      serverID: githubServerID,
      protocolVersion: "2025-06-18",
      era: .modern,
      serverInfo: MCPImplementationInfo(name: "github-mcp", version: "2.3.0", title: "GitHub"),
      capabilities: .object(["tools": .object([:])]),
      instructions: "Search code, inspect files, and manage pull requests across your repositories.",
      tools: [
        MCPRemoteTool(
          remoteName: "search_code",
          title: "Search Code",
          description: "Search source files across connected repositories.",
          inputSchema: objectSchema(properties: ["query": .object(["type": .string("string")])])
        ),
        MCPRemoteTool(
          remoteName: "read_file",
          title: "Read File",
          description: "Read a file at a specific branch or commit.",
          inputSchema: objectSchema(properties: ["path": .object(["type": .string("string")])])
        ),
        MCPRemoteTool(
          remoteName: "list_pull_requests",
          title: "List Pull Requests",
          description: "List open pull requests and review status.",
          inputSchema: objectSchema(properties: ["state": .object(["type": .string("string")])])
        ),
        MCPRemoteTool(
          remoteName: "open_pull_request",
          title: "Open Pull Request",
          description: "Create a new pull request from a branch.",
          inputSchema: objectSchema(properties: ["title": .object(["type": .string("string")])])
        ),
      ],
      refreshedAt: now.addingTimeInterval(-900),
      expiresAt: now.addingTimeInterval(86_400 * 7),
      cacheScope: "authenticated"
    )

    var servers = [githubServer]
    var snapshots = [githubSnapshot]

    if isShowcase {
      let webServer = MCPRemoteServer(
        id: webServerID,
        name: "Exa Search",
        endpoint: URL(string: "https://mcp.exa.ai/mcp")!,
        authentication: MCPAuthentication(kind: .none),
        isEnabled: true,
        createdAt: now.addingTimeInterval(-86_400 * 14),
        updatedAt: now.addingTimeInterval(-1_500)
      )
      let webSnapshot = MCPServerSnapshot(
        serverID: webServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "exa-mcp", version: "1.8.0", title: "Exa Search"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Search live web docs and extract structured article text.",
        tools: [
          MCPRemoteTool(
            remoteName: "search_web",
            title: "Search Web",
            description: "Search live web results with citations.",
            inputSchema: objectSchema(properties: ["query": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "fetch_page",
            title: "Fetch Page",
            description: "Extract readable markdown from a web page.",
            inputSchema: objectSchema(properties: ["url": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "extract_links",
            title: "Extract Links",
            description: "List relevant outgoing references from a URL.",
            inputSchema: objectSchema(properties: ["url": .object(["type": .string("string")])])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-1_500),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "public"
      )

      let linearServer = MCPRemoteServer(
        id: linearServerID,
        name: "Linear",
        endpoint: URL(string: "https://mcp.linear.app/mcp")!,
        authentication: MCPAuthentication(kind: .bearer),
        isEnabled: true,
        createdAt: now.addingTimeInterval(-86_400 * 12),
        updatedAt: now.addingTimeInterval(-2_400)
      )
      let linearSnapshot = MCPServerSnapshot(
        serverID: linearServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "linear-mcp", version: "1.4.0", title: "Linear"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Track sprint issues, milestones, and release blockers.",
        tools: [
          MCPRemoteTool(
            remoteName: "list_issues",
            title: "List Issues",
            description: "List active cycle issues for a team.",
            inputSchema: objectSchema(properties: ["team": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "search_issues",
            title: "Search Issues",
            description: "Find issues matching keywords or labels.",
            inputSchema: objectSchema(properties: ["query": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "create_issue",
            title: "Create Issue",
            description: "Open a new Linear issue in a project.",
            inputSchema: objectSchema(properties: ["title": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "update_issue",
            title: "Update Issue",
            description: "Update issue state, assignee, or priority.",
            inputSchema: objectSchema(properties: ["id": .object(["type": .string("string")])])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-2_400),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "authenticated"
      )

      let notionServer = MCPRemoteServer(
        id: notionServerID,
        name: "Notion",
        endpoint: URL(string: "https://mcp.notion.com/mcp")!,
        authentication: MCPAuthentication(kind: .bearer),
        isEnabled: true,
        createdAt: now.addingTimeInterval(-86_400 * 10),
        updatedAt: now.addingTimeInterval(-3_100)
      )
      let notionSnapshot = MCPServerSnapshot(
        serverID: notionServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "notion-mcp", version: "1.3.0", title: "Notion"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Search workspace pages, product specs, and meeting notes.",
        tools: [
          MCPRemoteTool(
            remoteName: "search_pages",
            title: "Search Pages",
            description: "Search Notion pages and databases.",
            inputSchema: objectSchema(properties: ["query": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "read_page",
            title: "Read Page",
            description: "Read markdown content from a Notion page.",
            inputSchema: objectSchema(properties: ["page_id": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "append_block",
            title: "Append Block",
            description: "Append notes to an existing page.",
            inputSchema: objectSchema(properties: ["page_id": .object(["type": .string("string")])])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-3_100),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "authenticated"
      )

      let supabaseServer = MCPRemoteServer(
        id: supabaseServerID,
        name: "Supabase",
        endpoint: URL(string: "https://mcp.supabase.com/mcp")!,
        authentication: MCPAuthentication(kind: .bearer),
        isEnabled: true,
        createdAt: now.addingTimeInterval(-86_400 * 8),
        updatedAt: now.addingTimeInterval(-4_200)
      )
      let supabaseSnapshot = MCPServerSnapshot(
        serverID: supabaseServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "supabase-mcp", version: "1.5.0", title: "Supabase"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Inspect Postgres schemas, read migrations, and query read replicas.",
        tools: [
          MCPRemoteTool(
            remoteName: "list_tables",
            title: "List Tables",
            description: "Inspect schemas and tables in a project.",
            inputSchema: objectSchema(properties: ["schema": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "execute_sql",
            title: "Run SQL Query",
            description: "Execute read-only SQL queries.",
            inputSchema: objectSchema(properties: ["query": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "list_migrations",
            title: "List Migrations",
            description: "List applied database migrations.",
            inputSchema: objectSchema(properties: [:])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-4_200),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "authenticated"
      )

      let context7Server = MCPRemoteServer(
        id: context7ServerID,
        name: "Context7 Docs",
        endpoint: URL(string: "https://mcp.context7.com/mcp")!,
        authentication: MCPAuthentication(kind: .bearer),
        isEnabled: true,
        createdAt: now.addingTimeInterval(-86_400 * 6),
        updatedAt: now.addingTimeInterval(-5_100)
      )
      let context7Snapshot = MCPServerSnapshot(
        serverID: context7ServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "context7-mcp", version: "2.1.0", title: "Context7"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Fetch version-specific SDK documentation and API examples.",
        tools: [
          MCPRemoteTool(
            remoteName: "resolve_library",
            title: "Resolve Library",
            description: "Find canonical library documentation IDs.",
            inputSchema: objectSchema(properties: ["libraryName": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "query_docs",
            title: "Query Docs",
            description: "Retrieve targeted library docs and snippets.",
            inputSchema: objectSchema(properties: ["topic": .object(["type": .string("string")])])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-5_100),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "authenticated"
      )

      let figmaServer = MCPRemoteServer(
        id: figmaServerID,
        name: "Figma",
        endpoint: URL(string: "https://mcp.figma.com/mcp")!,
        authentication: MCPAuthentication(kind: .bearer),
        isEnabled: false,
        createdAt: now.addingTimeInterval(-86_400 * 4),
        updatedAt: now.addingTimeInterval(-6_400)
      )
      let figmaSnapshot = MCPServerSnapshot(
        serverID: figmaServerID,
        protocolVersion: "2025-06-18",
        era: .modern,
        serverInfo: MCPImplementationInfo(name: "figma-mcp", version: "1.1.0", title: "Figma"),
        capabilities: .object(["tools": .object([:])]),
        instructions: "Read component tokens, frames, and design annotations.",
        tools: [
          MCPRemoteTool(
            remoteName: "get_design_context",
            title: "Get Design Context",
            description: "Inspect component structure and design tokens.",
            inputSchema: objectSchema(properties: ["file_key": .object(["type": .string("string")])])
          ),
          MCPRemoteTool(
            remoteName: "get_variables",
            title: "Get Variables",
            description: "Fetch color and spacing variables from a file.",
            inputSchema: objectSchema(properties: ["file_key": .object(["type": .string("string")])])
          ),
        ],
        refreshedAt: now.addingTimeInterval(-6_400),
        expiresAt: now.addingTimeInterval(86_400 * 7),
        cacheScope: "authenticated"
      )

      servers.append(contentsOf: [
        webServer,
        linearServer,
        notionServer,
        supabaseServer,
        context7Server,
        figmaServer,
      ])
      snapshots.append(contentsOf: [
        webSnapshot,
        linearSnapshot,
        notionSnapshot,
        supabaseSnapshot,
        context7Snapshot,
        figmaSnapshot,
      ])
    }

    let searchCodeTool = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "search_code"
    )
    let openPRTool = MCPToolNamespace.exposedName(
      serverID: githubServerID,
      remoteName: "open_pull_request"
    )
    let searchWebTool = MCPToolNamespace.exposedName(
      serverID: webServerID,
      remoteName: "search_web"
    )
    let queryDocsTool = MCPToolNamespace.exposedName(
      serverID: context7ServerID,
      remoteName: "query_docs"
    )

    var policies: [String: ChatToolPermissionPolicy] = [
      searchCodeTool: .alwaysAllow,
      openPRTool: .disabled,
    ]
    if isShowcase {
      policies[searchWebTool] = .alwaysAllow
      policies[queryDocsTool] = .alwaysAllow
    }

    let heroChatTools = MCPChatToolConfiguration(
      enabledServerIDs: isShowcase
        ? [githubServerID, webServerID, linearServerID, context7ServerID]
        : [githubServerID],
      toolPolicies: policies
    )

    var chatConfigurations: [String: MCPChatToolConfiguration] = [
      heroConversationID.rawValue: heroChatTools
    ]
    if isShowcase {
      chatConfigurations[timelineSearchConversationID.rawValue] = heroChatTools
    }

    return MCPWorkspaceState(
      servers: servers,
      snapshots: snapshots,
      chatConfigurations: chatConfigurations
    )
  }

  private static func objectSchema(properties: [String: JSONValue]) -> JSONValue {
    .object([
      "type": .string("object"),
      "properties": .object(properties),
    ])
  }

  // MARK: - Library

  private static func libraryEntries(
    now: Date,
    isShowcase: Bool,
    assets: SeedAssets
  ) -> [PortableLibraryEntry] {
    var items: [PortableLibraryEntry] = [
      PortableLibraryEntry(
        entry: LibraryEntry(
          id: "seed-lib-latency-chart",
          filename: "latency-benchmark.png",
          kind: .image,
          mimeType: "image/png",
          byteCount: assets.latencyChartPNG.count,
          createdAt: now.addingTimeInterval(-1_800),
          updatedAt: now.addingTimeInterval(-1_800),
          source: .chat(conversationID: richRenderConversationID, messageID: richAssistantMessageID)
        ),
        data: assets.latencyChartPNG
      ),
      PortableLibraryEntry(
        entry: LibraryEntry(
          id: LibraryEntryID(rawValue: launchChecklistAttachmentID),
          filename: "architecture-spec.md",
          kind: .file,
          mimeType: "text/markdown",
          byteCount: assets.launchChecklistMarkdown.count,
          createdAt: now.addingTimeInterval(-2_400),
          updatedAt: now.addingTimeInterval(-2_400),
          source: .chat(conversationID: heroConversationID, messageID: "seed-msg-hero-user")
        ),
        data: assets.launchChecklistMarkdown
      ),
    ]

    if isShowcase {
      items.append(contentsOf: [
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: "seed-lib-token-cost",
            filename: "token-cost-breakdown.png",
            kind: .image,
            mimeType: "image/png",
            byteCount: assets.tokenCostPNG.count,
            createdAt: now.addingTimeInterval(-5_400),
            updatedAt: now.addingTimeInterval(-5_400),
            source: .chat(
              conversationID: launchPricingConversationID,
              messageID: ChatMessageID(rawValue: "\(launchPricingConversationID.rawValue)-assistant")
            )
          ),
          data: assets.tokenCostPNG
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: onboardingCopyAttachmentID),
            filename: "onboarding-copy-v3.md",
            kind: .file,
            mimeType: "text/markdown",
            byteCount: assets.onboardingCopyMarkdown.count,
            createdAt: now.addingTimeInterval(-86_400 * 1 - 900),
            updatedAt: now.addingTimeInterval(-86_400 * 1 - 900),
            source: .project(launchProjectID)
          ),
          data: assets.onboardingCopyMarkdown
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: "seed-lib-sync-diagram",
            filename: "sync-architecture.png",
            kind: .image,
            mimeType: "image/png",
            byteCount: assets.architectureDiagramPNG.count,
            createdAt: now.addingTimeInterval(-86_400 * 1 - 3_200),
            updatedAt: now.addingTimeInterval(-86_400 * 1 - 3_200),
            source: .manual
          ),
          data: assets.architectureDiagramPNG
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: concurrencyNotesAttachmentID),
            filename: "swift-concurrency-notes.md",
            kind: .file,
            mimeType: "text/markdown",
            byteCount: assets.concurrencyNotesMarkdown.count,
            createdAt: now.addingTimeInterval(-86_400 * 2 - 1_400),
            updatedAt: now.addingTimeInterval(-86_400 * 2 - 1_400),
            source: .project(architectureProjectID)
          ),
          data: assets.concurrencyNotesMarkdown
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: "seed-lib-wireframe",
            filename: "iphone-wireframe.png",
            kind: .image,
            mimeType: "image/png",
            byteCount: assets.wireframePNG.count,
            createdAt: now.addingTimeInterval(-86_400 * 2 - 4_800),
            updatedAt: now.addingTimeInterval(-86_400 * 2 - 4_800),
            source: .project(launchProjectID)
          ),
          data: assets.wireframePNG
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: projectBriefAttachmentID),
            filename: "q4-release-brief.pdf",
            kind: .file,
            mimeType: "application/pdf",
            byteCount: assets.releaseBriefPDF.count,
            createdAt: now.addingTimeInterval(-86_400 * 3),
            updatedAt: now.addingTimeInterval(-86_400 * 3),
            source: .project(launchProjectID)
          ),
          data: assets.releaseBriefPDF
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: "seed-lib-theme-grid",
            filename: "theme-palette-grid.png",
            kind: .image,
            mimeType: "image/png",
            byteCount: assets.themePalettePNG.count,
            createdAt: now.addingTimeInterval(-86_400 * 4 - 2_100),
            updatedAt: now.addingTimeInterval(-86_400 * 4 - 2_100),
            source: .project(designSystemProjectID)
          ),
          data: assets.themePalettePNG
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: modelNotesAttachmentID),
            filename: "provider-pricing-sheet.pdf",
            kind: .file,
            mimeType: "application/pdf",
            byteCount: assets.pricingSheetPDF.count,
            createdAt: now.addingTimeInterval(-86_400 * 5),
            updatedAt: now.addingTimeInterval(-86_400 * 5),
            source: .project(architectureProjectID)
          ),
          data: assets.pricingSheetPDF
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: mcpSecurityAttachmentID),
            filename: "mcp-security-policy.pdf",
            kind: .file,
            mimeType: "application/pdf",
            byteCount: assets.mcpSecurityPDF.count,
            createdAt: now.addingTimeInterval(-86_400 * 6 - 1_800),
            updatedAt: now.addingTimeInterval(-86_400 * 6 - 1_800),
            source: .project(designSystemProjectID)
          ),
          data: assets.mcpSecurityPDF
        ),
        PortableLibraryEntry(
          entry: LibraryEntry(
            id: LibraryEntryID(rawValue: kyotoPlanAttachmentID),
            filename: "kyoto-transit-plan.pdf",
            kind: .file,
            mimeType: "application/pdf",
            byteCount: assets.kyotoPlanPDF.count,
            createdAt: now.addingTimeInterval(-86_400 * 8),
            updatedAt: now.addingTimeInterval(-86_400 * 8),
            source: .project(travelProjectID)
          ),
          data: assets.kyotoPlanPDF
        ),
      ])
    }

    return items
  }

  // MARK: - Telemetry Events (Analytics + Message Info)

  private static func telemetryEvents(now: Date, isShowcase: Bool) -> [TelemetryEvent] {
    var events: [TelemetryEvent] = [
      // Linked directly to heroAssistantMessageID so Message Info shows full Performance metrics.
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-1_240),
        dataClass: .analytics,
        category: .provider,
        name: .providerRequestCompleted,
        outcome: .success,
        conversationID: heroConversationID,
        messageID: heroAssistantMessageID,
        providerID: BuiltInProviders.anthropicID,
        accountID: anthropicAccountID,
        modelID: "claude-sonnet-5-5",
        durationMilliseconds: 1_940,
        timeToFirstTokenMilliseconds: 720,
        inputTokens: 19_800,
        outputTokens: 1_840,
        cachedInputTokens: 11_200,
        metadata: ["outputTokensPerSecond": "89.4"]
      ),
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-1_220),
        dataClass: .analytics,
        category: .tool,
        name: .toolCallCompleted,
        outcome: .success,
        conversationID: heroConversationID,
        messageID: heroAssistantMessageID,
        providerID: BuiltInProviders.anthropicID,
        accountID: anthropicAccountID,
        modelID: "claude-sonnet-5-5",
        durationMilliseconds: 310
      ),
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-1_215),
        dataClass: .analytics,
        category: .mcp,
        name: .mcpRequestCompleted,
        outcome: .success,
        conversationID: heroConversationID,
        messageID: heroAssistantMessageID,
        durationMilliseconds: 280
      ),
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-1_200),
        dataClass: .analytics,
        category: .provider,
        name: .providerRequestCompleted,
        outcome: .success,
        conversationID: heroConversationID,
        messageID: heroAssistantMessageID,
        providerID: BuiltInProviders.anthropicID,
        accountID: anthropicAccountID,
        modelID: "claude-sonnet-5-5",
        durationMilliseconds: 2_980,
        timeToFirstTokenMilliseconds: 780,
        inputTokens: 28_400,
        outputTokens: 4_580,
        cachedInputTokens: 18_200,
        reasoningTokens: 1_840,
        metadata: ["outputTokensPerSecond": "92.8"]
      ),
      // Linked to timelineSearchAssistantMessageID.
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-2_400),
        dataClass: .analytics,
        category: .provider,
        name: .providerRequestCompleted,
        outcome: .success,
        conversationID: timelineSearchConversationID,
        messageID: timelineSearchAssistantMessageID,
        providerID: BuiltInProviders.anthropicID,
        accountID: anthropicAccountID,
        modelID: "claude-sonnet-5-5",
        durationMilliseconds: 3_140,
        timeToFirstTokenMilliseconds: 760,
        inputTokens: 34_600,
        outputTokens: 4_850,
        cachedInputTokens: 18_200,
        reasoningTokens: 1_240,
        metadata: ["outputTokensPerSecond": "90.6"]
      ),
      // Linked to richAssistantMessageID.
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-3_300),
        dataClass: .analytics,
        category: .provider,
        name: .providerRequestCompleted,
        outcome: .success,
        conversationID: richRenderConversationID,
        messageID: richAssistantMessageID,
        providerID: BuiltInProviders.openAIID,
        accountID: openAIAccountID,
        modelID: "gpt-6.3-astra",
        durationMilliseconds: 2_690,
        timeToFirstTokenMilliseconds: 840,
        inputTokens: 42_800,
        outputTokens: 7_420,
        cachedInputTokens: 21_400,
        reasoningTokens: 1_560,
        metadata: ["outputTokensPerSecond": "88.2"]
      ),
    ]

    guard isShowcase else { return events }

    struct SampleSpec {
      let daysAgo: Double
      let providerID: ProviderID
      let accountID: ProviderAccountID
      let modelID: ModelID
      let ttftMs: Double
      let durationMs: Double
      let speed: Double
      let inputTokens: Int
      let outputTokens: Int
      let hasTool: Bool
    }

    let samples: [SampleSpec] = [
      // Today
      .init(daysAgo: 0.06, providerID: BuiltInProviders.geminiID, accountID: geminiAccountID, modelID: "gemini-3.8-flash", ttftMs: 540, durationMs: 1_720, speed: 126.4, inputTokens: 14_200, outputTokens: 3_480, hasTool: false),
      .init(daysAgo: 0.14, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-opus-5-5", ttftMs: 1_040, durationMs: 3_880, speed: 71.2, inputTokens: 32_100, outputTokens: 4_470, hasTool: true),
      .init(daysAgo: 0.24, providerID: BuiltInProviders.ollamaID, accountID: ollamaAccountID, modelID: "qwen3:32b", ttftMs: 310, durationMs: 2_150, speed: 64.0, inputTokens: 9_800, outputTokens: 2_390, hasTool: false),
      .init(daysAgo: 0.38, providerID: BuiltInProviders.openAIID, accountID: openAIAccountID, modelID: "gpt-6.3-astra", ttftMs: 860, durationMs: 2_920, speed: 86.5, inputTokens: 26_200, outputTokens: 3_590, hasTool: false),
      // Days 1–7
      .init(daysAgo: 1.1, providerID: BuiltInProviders.openAIID, accountID: openAIAccountID, modelID: "gpt-6.3-astra", ttftMs: 890, durationMs: 3_040, speed: 85.0, inputTokens: 39_300, outputTokens: 5_710, hasTool: true),
      .init(daysAgo: 1.4, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-sonnet-5-5", ttftMs: 740, durationMs: 2_680, speed: 91.2, inputTokens: 28_600, outputTokens: 4_200, hasTool: true),
      .init(daysAgo: 1.85, providerID: BuiltInProviders.geminiID, accountID: geminiAccountID, modelID: "gemini-4-hydrogen", ttftMs: 680, durationMs: 2_420, speed: 104.5, inputTokens: 48_200, outputTokens: 7_100, hasTool: false),
      .init(daysAgo: 2.3, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-sonnet-5-5", ttftMs: 770, durationMs: 2_820, speed: 89.8, inputTokens: 42_250, outputTokens: 5_400, hasTool: true),
      .init(daysAgo: 3.1, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-opus-5-5", ttftMs: 1_120, durationMs: 4_120, speed: 68.4, inputTokens: 46_000, outputTokens: 6_300, hasTool: true),
      .init(daysAgo: 3.7, providerID: BuiltInProviders.openAIID, accountID: openAIAccountID, modelID: "gpt-6.2-sol", ttftMs: 560, durationMs: 1_840, speed: 112.0, inputTokens: 21_400, outputTokens: 3_900, hasTool: false),
      .init(daysAgo: 4.5, providerID: BuiltInProviders.openRouterID, accountID: openRouterAccountID, modelID: "anthropic/claude-sonnet-5.5", ttftMs: 980, durationMs: 3_480, speed: 78.4, inputTokens: 37_100, outputTokens: 4_900, hasTool: true),
      .init(daysAgo: 5.2, providerID: BuiltInProviders.geminiID, accountID: geminiAccountID, modelID: "gemini-3.8-flash", ttftMs: 580, durationMs: 1_790, speed: 121.2, inputTokens: 24_500, outputTokens: 4_540, hasTool: false),
      .init(daysAgo: 6.2, providerID: BuiltInProviders.deepSeekID, accountID: deepSeekAccountID, modelID: "deepseek-v4-pro", ttftMs: 810, durationMs: 2_940, speed: 82.5, inputTokens: 44_200, outputTokens: 6_550, hasTool: false),
      .init(daysAgo: 7.0, providerID: BuiltInProviders.ollamaID, accountID: ollamaAccountID, modelID: "qwen3:32b", ttftMs: 330, durationMs: 2_380, speed: 62.5, inputTokens: 16_400, outputTokens: 3_120, hasTool: false),
      // Days 8–24
      .init(daysAgo: 8.4, providerID: BuiltInProviders.geminiID, accountID: geminiAccountID, modelID: "gemini-3.8-flash", ttftMs: 600, durationMs: 1_890, speed: 119.0, inputTokens: 34_250, outputTokens: 5_950, hasTool: false),
      .init(daysAgo: 9.6, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-sonnet-5-5", ttftMs: 790, durationMs: 2_890, speed: 90.4, inputTokens: 41_800, outputTokens: 6_100, hasTool: true),
      .init(daysAgo: 11.3, providerID: BuiltInProviders.xAIID, accountID: xAIAccountID, modelID: "grok-4.7", ttftMs: 840, durationMs: 2_960, speed: 84.2, inputTokens: 36_050, outputTokens: 5_200, hasTool: false),
      .init(daysAgo: 13.1, providerID: BuiltInProviders.openAIID, accountID: openAIAccountID, modelID: "gpt-6.3-astra", ttftMs: 870, durationMs: 2_880, speed: 87.6, inputTokens: 33_400, outputTokens: 5_100, hasTool: false),
      .init(daysAgo: 15.2, providerID: BuiltInProviders.mistralID, accountID: mistralAccountID, modelID: "mistral-large-4-0", ttftMs: 760, durationMs: 2_640, speed: 93.1, inputTokens: 52_000, outputTokens: 7_800, hasTool: true),
      .init(daysAgo: 17.4, providerID: BuiltInProviders.anthropicID, accountID: anthropicAccountID, modelID: "claude-sonnet-5-5", ttftMs: 750, durationMs: 2_640, speed: 91.8, inputTokens: 38_600, outputTokens: 5_780, hasTool: true),
      .init(daysAgo: 19.6, providerID: BuiltInProviders.ollamaID, accountID: ollamaAccountID, modelID: "qwen3:32b", ttftMs: 320, durationMs: 2_410, speed: 63.4, inputTokens: 30_700, outputTokens: 4_450, hasTool: false),
      .init(daysAgo: 21.8, providerID: BuiltInProviders.openRouterID, accountID: openRouterAccountID, modelID: "anthropic/claude-sonnet-5.5", ttftMs: 1_010, durationMs: 3_510, speed: 76.6, inputTokens: 29_200, outputTokens: 4_670, hasTool: false),
      .init(daysAgo: 23.5, providerID: BuiltInProviders.geminiID, accountID: geminiAccountID, modelID: "gemini-4-hydrogen", ttftMs: 710, durationMs: 2_540, speed: 102.0, inputTokens: 35_400, outputTokens: 5_420, hasTool: false),
    ]

    for sample in samples {
      let timestamp = now.addingTimeInterval(-86_400 * sample.daysAgo)
      events.append(
        TelemetryEvent(
          timestamp: timestamp,
          dataClass: .analytics,
          category: .provider,
          name: .providerRequestCompleted,
          outcome: .success,
          providerID: sample.providerID,
          accountID: sample.accountID,
          modelID: sample.modelID,
          durationMilliseconds: sample.durationMs,
          timeToFirstTokenMilliseconds: sample.ttftMs,
          inputTokens: sample.inputTokens,
          outputTokens: sample.outputTokens,
          metadata: ["outputTokensPerSecond": String(format: "%.1f", sample.speed)]
        )
      )
      if sample.hasTool {
        events.append(
          TelemetryEvent(
            timestamp: timestamp.addingTimeInterval(-10),
            dataClass: .analytics,
            category: .tool,
            name: .toolCallCompleted,
            outcome: .success,
            providerID: sample.providerID,
            accountID: sample.accountID,
            modelID: sample.modelID,
            durationMilliseconds: 290
          )
        )
        events.append(
          TelemetryEvent(
            timestamp: timestamp.addingTimeInterval(-12),
            dataClass: .analytics,
            category: .mcp,
            name: .mcpRequestCompleted,
            outcome: .success,
            durationMilliseconds: 270
          )
        )
      }
    }

    return events
  }
}

// MARK: - Programmatic Debug Assets (Zero Release Binary Overhead)

private struct SeedAssets: Sendable {
  let launchChecklistMarkdown: Data
  let onboardingCopyMarkdown: Data
  let concurrencyNotesMarkdown: Data
  let latencyChartPNG: Data
  let architectureDiagramPNG: Data
  let wireframePNG: Data
  let tokenCostPNG: Data
  let themePalettePNG: Data
  let releaseBriefPDF: Data
  let pricingSheetPDF: Data
  let mcpSecurityPDF: Data
  let kyotoPlanPDF: Data
}

@MainActor
private enum SeedAssetGenerator {
  static func generate(isShowcase: Bool) -> SeedAssets {
    let checklist = Data(
      """
      # Edge Gateway Caching Spec (v1.8)
      - Target p95 latency: < 40 ms on catalog read endpoints
      - Partition cache keys by `Accept-Language` and `X-Tenant-ID`
      - Use `stale-while-revalidate=300` for zero-jitter origin refresh
      - Emit hit-rate and origin-fallback metrics per region
      """.utf8
    )
    let onboardingCopy = Data(
      """
      # Onboarding Slide Copy v3
      1. Bring your own API keys — direct to cloud and local providers.
      2. Connect tools on your terms — built-in web search and remote MCP.
      3. Track every token locally — on-device usage, spend, and backups.
      """.utf8
    )
    let concurrencyNotes = Data(
      """
      # Swift 6.2 Migration Notes
      - Default `@MainActor` isolation on the iOS app target
      - Explicit `nonisolated` on core parsing and persistence helpers
      - Verified zero actor-hop regressions under Instruments
      """.utf8
    )

    let latencyChart = renderLatencyChartPNG()
    let architectureDiagram = isShowcase ? renderArchitectureDiagramPNG() : latencyChart
    let wireframe = isShowcase ? renderWireframePNG() : latencyChart
    let tokenCost = isShowcase ? renderTokenCostPNG() : latencyChart
    let themePalette = isShowcase ? renderThemePalettePNG() : latencyChart
    let releaseBrief = renderPDF(
      title: "BYOK Chat · Q4 Release Brief",
      lines: [
        "1. Direct-to-provider architecture with zero third-party proxy servers.",
        "2. API keys and MCP bearer tokens remain isolated in iOS Keychain.",
        "3. Remote MCP tools enforce explicit per-chat Always / Ask / Off policies.",
        "4. On-device SQLite analytics track spend, token usage, and TTFT locally.",
      ]
    )
    let pricingSheet = isShowcase
      ? renderPDF(
          title: "Provider Latency & Token Cost Notes",
          lines: [
            "Anthropic Claude Sonnet 5.5 — $3 / $15 per 1M tokens · 1M context.",
            "OpenAI GPT-6.3 Astra — $2.50 / $10 per 1M tokens · 1M context.",
            "Google Gemini 3.8 Flash — $0.30 / $2.50 per 1M tokens · 1M context.",
            "Local Ollama (Qwen 3 32B) — $0 local inference on private LAN.",
          ]
        )
      : releaseBrief
    let mcpSecurity = isShowcase
      ? renderPDF(
          title: "MCP Tool Permission Policy",
          lines: [
            "1. Read-only search and docs tools default to Always Allow per project.",
            "2. Mutating tools (create issue, open PR) require explicit per-call approval.",
            "3. Bearer tokens stay in Keychain and are never written to backups.",
          ]
        )
      : releaseBrief
    let kyotoPlan = isShowcase
      ? renderPDF(
          title: "Kyoto & Tokyo Work Trip — Transit Notes",
          lines: [
            "Day 1–2: Tokyo (Shibuya / Daikanyama) — morning deep work 08:00–12:00.",
            "Day 3–4: Kyoto (Higashiyama / Arashiyama) — Nozomi Shinkansen at 12:30.",
            "ICOCA loaded in Apple Wallet; quiet cafe list pinned in workspace.",
          ]
        )
      : releaseBrief

    return SeedAssets(
      launchChecklistMarkdown: checklist,
      onboardingCopyMarkdown: onboardingCopy,
      concurrencyNotesMarkdown: concurrencyNotes,
      latencyChartPNG: latencyChart,
      architectureDiagramPNG: architectureDiagram,
      wireframePNG: wireframe,
      tokenCostPNG: tokenCost,
      themePalettePNG: themePalette,
      releaseBriefPDF: releaseBrief,
      pricingSheetPDF: pricingSheet,
      mcpSecurityPDF: mcpSecurity,
      kyotoPlanPDF: kyotoPlan
    )
  }

  private static func renderLatencyChartPNG() -> Data {
    let size = CGSize(width: 960, height: 680)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { context in
      let cg = context.cgContext
      UIColor(red: 0.05, green: 0.09, blue: 0.16, alpha: 1).setFill()
      cg.fill(CGRect(origin: .zero, size: size))

      let cardRect = CGRect(x: 56, y: 56, width: size.width - 112, height: size.height - 112)
      let cardPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 32)
      UIColor(red: 0.09, green: 0.15, blue: 0.25, alpha: 1).setFill()
      cardPath.fill()
      UIColor(red: 0.20, green: 0.31, blue: 0.48, alpha: 1).setStroke()
      cardPath.lineWidth = 2
      cardPath.stroke()

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 34, weight: .bold),
        .foregroundColor: UIColor(red: 0.92, green: 0.95, blue: 0.99, alpha: 1),
      ]
      let subtitleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 22, weight: .medium),
        .foregroundColor: UIColor(red: 0.60, green: 0.68, blue: 0.80, alpha: 1),
      ]
      ("Provider TTFT Benchmark" as NSString).draw(at: CGPoint(x: 104, y: 102), withAttributes: titleAttrs)
      ("Median time to first token (lower is faster)" as NSString).draw(at: CGPoint(x: 104, y: 148), withAttributes: subtitleAttrs)

      let bars: [(String, CGFloat, String, UIColor)] = [
        ("Ollama Local", 0.34, "0.31 s", UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1)),
        ("Gemini 3.8", 0.54, "0.58 s", UIColor(red: 0.37, green: 0.66, blue: 1.00, alpha: 1)),
        ("Anthropic", 0.66, "0.72 s", UIColor(red: 0.66, green: 0.51, blue: 0.98, alpha: 1)),
        ("OpenAI", 0.78, "0.84 s", UIColor(red: 0.98, green: 0.62, blue: 0.29, alpha: 1)),
      ]

      let labelAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 24, weight: .semibold),
        .foregroundColor: UIColor(red: 0.88, green: 0.92, blue: 0.98, alpha: 1),
      ]
      let valueAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.monospacedDigitSystemFont(ofSize: 22, weight: .bold),
        .foregroundColor: UIColor(red: 0.72, green: 0.80, blue: 0.92, alpha: 1),
      ]

      for (index, item) in bars.enumerated() {
        let y = CGFloat(232 + index * 92)
        (item.0 as NSString).draw(at: CGPoint(x: 104, y: y), withAttributes: labelAttrs)
        (item.2 as NSString).draw(at: CGPoint(x: 760, y: y), withAttributes: valueAttrs)

        let track = UIBezierPath(roundedRect: CGRect(x: 104, y: y + 40, width: 736, height: 22), cornerRadius: 11)
        UIColor(red: 0.14, green: 0.22, blue: 0.35, alpha: 1).setFill()
        track.fill()

        let fill = UIBezierPath(roundedRect: CGRect(x: 104, y: y + 40, width: 736 * item.1, height: 22), cornerRadius: 11)
        item.3.setFill()
        fill.fill()
      }
    }
    return image.pngData() ?? Data()
  }

  private static func renderTokenCostPNG() -> Data {
    let size = CGSize(width: 960, height: 680)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { context in
      let cg = context.cgContext
      UIColor(red: 0.05, green: 0.10, blue: 0.09, alpha: 1).setFill()
      cg.fill(CGRect(origin: .zero, size: size))

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 34, weight: .bold),
        .foregroundColor: UIColor(red: 0.91, green: 0.96, blue: 0.94, alpha: 1),
      ]
      ("Monthly Token & Spend Mix" as NSString).draw(at: CGPoint(x: 72, y: 64), withAttributes: titleAttrs)

      let heights: [CGFloat] = [0.42, 0.56, 0.48, 0.72, 0.64, 0.88, 0.76, 0.68, 0.82, 0.92]
      for (index, ratio) in heights.enumerated() {
        let barHeight = 360 * ratio
        let x = CGFloat(78 + index * 82)
        let y = 560 - barHeight
        let rect = CGRect(x: x, y: y, width: 52, height: barHeight)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 14)
        let accent = index == heights.count - 1
          ? UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1)
          : UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 0.38)
        accent.setFill()
        path.fill()
      }
    }
    return image.pngData() ?? Data()
  }

  private static func renderThemePalettePNG() -> Data {
    let size = CGSize(width: 960, height: 680)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { context in
      let cg = context.cgContext
      UIColor(red: 0.11, green: 0.09, blue: 0.16, alpha: 1).setFill()
      cg.fill(CGRect(origin: .zero, size: size))

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 32, weight: .bold),
        .foregroundColor: UIColor.white,
      ]
      ("BYOK Theme Swatches" as NSString).draw(at: CGPoint(x: 72, y: 58), withAttributes: titleAttrs)

      let swatches: [(String, UIColor, UIColor)] = [
        ("Aubergine", UIColor(red: 0.13, green: 0.10, blue: 0.16, alpha: 1), UIColor(red: 0.72, green: 0.51, blue: 0.95, alpha: 1)),
        ("Midnight", UIColor(red: 0.03, green: 0.07, blue: 0.12, alpha: 1), UIColor(red: 0.37, green: 0.66, blue: 1.00, alpha: 1)),
        ("Evergreen", UIColor(red: 0.03, green: 0.08, blue: 0.07, alpha: 1), UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1)),
        ("Ember", UIColor(red: 0.09, green: 0.07, blue: 0.05, alpha: 1), UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1)),
        ("Paper", UIColor(red: 0.94, green: 0.92, blue: 0.87, alpha: 1), UIColor(red: 0.76, green: 0.35, blue: 0.16, alpha: 1)),
        ("Glacier", UIColor(red: 0.92, green: 0.96, blue: 0.96, alpha: 1), UIColor(red: 0.04, green: 0.48, blue: 0.59, alpha: 1)),
      ]

      for (index, item) in swatches.enumerated() {
        let col = index % 3
        let row = index / 3
        let rect = CGRect(x: 72 + col * 282, y: 140 + row * 240, width: 252, height: 210)
        let card = UIBezierPath(roundedRect: rect, cornerRadius: 24)
        item.1.setFill()
        card.fill()

        let dot = UIBezierPath(ovalIn: CGRect(x: rect.minX + 24, y: rect.minY + 24, width: 48, height: 48))
        item.2.setFill()
        dot.fill()

        let labelAttrs: [NSAttributedString.Key: Any] = [
          .font: UIFont.systemFont(ofSize: 22, weight: .semibold),
          .foregroundColor: item.2,
        ]
        (item.0 as NSString).draw(at: CGPoint(x: rect.minX + 24, y: rect.maxY - 52), withAttributes: labelAttrs)
      }
    }
    return image.pngData() ?? Data()
  }

  private static func renderArchitectureDiagramPNG() -> Data {
    let size = CGSize(width: 960, height: 680)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { context in
      let cg = context.cgContext
      UIColor(red: 0.08, green: 0.07, blue: 0.13, alpha: 1).setFill()
      cg.fill(CGRect(origin: .zero, size: size))

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 34, weight: .bold),
        .foregroundColor: UIColor(red: 0.96, green: 0.94, blue: 0.99, alpha: 1),
      ]
      ("Zero-Proxy BYOK Architecture" as NSString).draw(at: CGPoint(x: 72, y: 64), withAttributes: titleAttrs)

      let boxes: [(CGRect, String, String, UIColor)] = [
        (CGRect(x: 72, y: 240, width: 240, height: 180), "iPhone App", "Keychain + SQLite", UIColor(red: 0.45, green: 0.56, blue: 0.99, alpha: 1)),
        (CGRect(x: 380, y: 150, width: 250, height: 150), "AI Providers", "Anthropic · OpenAI · Gemini", UIColor(red: 0.72, green: 0.52, blue: 0.95, alpha: 1)),
        (CGRect(x: 380, y: 360, width: 250, height: 150), "Remote MCP", "GitHub · Web · Linear", UIColor(red: 0.20, green: 0.82, blue: 0.62, alpha: 1)),
        (CGRect(x: 690, y: 240, width: 200, height: 180), "Local LAN", "Ollama · LM Studio", UIColor(red: 0.98, green: 0.62, blue: 0.30, alpha: 1)),
      ]

      // Connecting lines
      UIColor(red: 0.58, green: 0.66, blue: 0.84, alpha: 0.65).setStroke()
      cg.setLineWidth(4)
      cg.move(to: CGPoint(x: 312, y: 310))
      cg.addLine(to: CGPoint(x: 380, y: 225))
      cg.move(to: CGPoint(x: 312, y: 350))
      cg.addLine(to: CGPoint(x: 380, y: 435))
      cg.move(to: CGPoint(x: 630, y: 225))
      cg.addLine(to: CGPoint(x: 690, y: 310))
      cg.strokePath()

      for (rect, title, detail, accent) in boxes {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 24)
        UIColor(red: 0.14, green: 0.12, blue: 0.22, alpha: 1).setFill()
        path.fill()
        accent.setStroke()
        path.lineWidth = 3
        path.stroke()

        let hAttrs: [NSAttributedString.Key: Any] = [
          .font: UIFont.systemFont(ofSize: 25, weight: .bold),
          .foregroundColor: UIColor.white,
        ]
        let sAttrs: [NSAttributedString.Key: Any] = [
          .font: UIFont.systemFont(ofSize: 17, weight: .medium),
          .foregroundColor: UIColor(red: 0.78, green: 0.75, blue: 0.88, alpha: 1),
        ]
        (title as NSString).draw(at: CGPoint(x: rect.minX + 20, y: rect.minY + 34), withAttributes: hAttrs)
        (detail as NSString).draw(at: CGPoint(x: rect.minX + 20, y: rect.minY + 78), withAttributes: sAttrs)
      }
    }
    return image.pngData() ?? Data()
  }

  private static func renderWireframePNG() -> Data {
    let size = CGSize(width: 960, height: 680)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { context in
      let cg = context.cgContext
      UIColor(red: 0.94, green: 0.92, blue: 0.88, alpha: 1).setFill()
      cg.fill(CGRect(origin: .zero, size: size))

      let phoneRect = CGRect(x: 320, y: 48, width: 320, height: 584)
      let phone = UIBezierPath(roundedRect: phoneRect, cornerRadius: 44)
      UIColor(red: 0.99, green: 0.98, blue: 0.96, alpha: 1).setFill()
      phone.fill()
      UIColor(red: 0.76, green: 0.70, blue: 0.62, alpha: 1).setStroke()
      phone.lineWidth = 4
      phone.stroke()

      let bubbleA = UIBezierPath(roundedRect: CGRect(x: 416, y: 132, width: 196, height: 68), cornerRadius: 20)
      UIColor(red: 0.76, green: 0.35, blue: 0.16, alpha: 1).setFill()
      bubbleA.fill()

      let cardB = UIBezierPath(roundedRect: CGRect(x: 348, y: 224, width: 264, height: 220), cornerRadius: 20)
      UIColor(red: 0.93, green: 0.89, blue: 0.83, alpha: 1).setFill()
      cardB.fill()

      let composer = UIBezierPath(roundedRect: CGRect(x: 348, y: 540, width: 264, height: 52), cornerRadius: 26)
      UIColor(red: 0.88, green: 0.83, blue: 0.76, alpha: 1).setFill()
      composer.fill()

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 22, weight: .bold),
        .foregroundColor: UIColor(red: 0.18, green: 0.14, blue: 0.11, alpha: 1),
      ]
      ("BYOK Chat · Wireframe" as NSString).draw(at: CGPoint(x: 48, y: 64), withAttributes: titleAttrs)
    }
    return image.pngData() ?? Data()
  }

  private static func renderPDF(title: String, lines: [String]) -> Data {
    let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
    let renderer = UIGraphicsPDFRenderer(bounds: bounds)
    return renderer.pdfData { context in
      context.beginPage()
      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 22, weight: .bold),
        .foregroundColor: UIColor.label,
      ]
      let bodyAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 13, weight: .regular),
        .foregroundColor: UIColor.darkGray,
      ]
      (title as NSString).draw(at: CGPoint(x: 48, y: 56), withAttributes: titleAttrs)
      for (index, line) in lines.enumerated() {
        (line as NSString).draw(
          in: CGRect(x: 48, y: 112 + index * 34, width: 516, height: 30),
          withAttributes: bodyAttrs
        )
      }
    }
  }
}
#endif
