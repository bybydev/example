import Foundation

public enum GlobalPromptPresetError: LocalizedError, Sendable, Equatable {
  case emptyName
  case emptyPrompt
  case nameTooLong
  case duplicateName
  case tooManyPresets

  public var errorDescription: String? {
    switch self {
    case .emptyName:
      "Enter a prompt name."
    case .emptyPrompt:
      "Enter the prompt text."
    case .nameTooLong:
      "Prompt names must be \(GlobalPromptPresetPolicy.maxNameLength) characters or fewer."
    case .duplicateName:
      "A global prompt with this name already exists."
    case .tooManyPresets:
      "You can save at most \(GlobalPromptPresetPolicy.maxCount) global prompts."
    }
  }
}

public enum PromptPresetPickerGroup: Identifiable, Sendable, Equatable {
  case global([ProjectPromptPreset])
  case project(ChatProject, [ProjectPromptPreset])

  public var id: String {
    switch self {
    case .global:
      "global"
    case .project(let project, _):
      "project:\(project.id.rawValue)"
    }
  }

  public var presets: [ProjectPromptPreset] {
    switch self {
    case .global(let presets), .project(_, let presets):
      presets
    }
  }
}

public enum GlobalPromptPresetPolicy {
  public static let userDefaultsKey = "byokchat.globalPromptPresets"
  public static let maxCount = 50
  public static let maxNameLength = ProjectWorkspaceStore.maxPresetNameLength

  public static func load(from defaults: UserDefaults) -> [ProjectPromptPreset] {
    guard let data = defaults.data(forKey: userDefaultsKey),
      let decoded = try? JSONDecoder().decode([ProjectPromptPreset].self, from: data)
    else {
      return []
    }
    return sanitized(decoded)
  }

  public static func save(_ presets: [ProjectPromptPreset], to defaults: UserDefaults) {
    let clean = sanitized(presets)
    if clean.isEmpty {
      defaults.removeObject(forKey: userDefaultsKey)
    } else if let encoded = try? JSONEncoder().encode(clean) {
      defaults.set(encoded, forKey: userDefaultsKey)
    }
  }

  public static func mergedDraftText(current: String, presetPrompt: String) -> String? {
    let value = presetPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return nil }
    if current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return value
    }
    return current + "\n\n" + value
  }

  public static func lengthSummary(for text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let charCount = trimmed.count
    let charLabel = charCount == 1 ? "1 char" : "\(charCount) chars"
    if charCount >= 40 {
      let approxTokens = max(1, Int((Double(charCount) / 4.0).rounded()))
      return "\(charLabel) · ~\(approxTokens) tokens"
    }
    return charLabel
  }

  public static func pickerGroups(
    activeProject: ChatProject?,
    allProjects: [ChatProject],
    globalPrompts: [ProjectPromptPreset],
    query: String = ""
  ) -> [PromptPresetPickerGroup] {
    let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
    func matching(_ presets: [ProjectPromptPreset]) -> [ProjectPromptPreset] {
      guard !trimmedQuery.isEmpty else { return presets }
      return presets.filter { preset in
        preset.name.localizedCaseInsensitiveContains(trimmedQuery)
          || preset.prompt.localizedCaseInsensitiveContains(trimmedQuery)
      }
    }

    var groups: [PromptPresetPickerGroup] = []
    if let activeProject {
      let matched = matching(activeProject.projectPromptPresets)
      if !matched.isEmpty {
        groups.append(.project(activeProject, matched))
      }
    }

    let matchedGlobal = matching(globalPrompts)
    if !matchedGlobal.isEmpty {
      groups.append(.global(matchedGlobal))
    }

    for project in allProjects where project.id != activeProject?.id {
      let matched = matching(project.projectPromptPresets)
      if !matched.isEmpty {
        groups.append(.project(project, matched))
      }
    }

    return groups
  }

  public static func sanitized(_ presets: [ProjectPromptPreset]) -> [ProjectPromptPreset] {
    var seenIDs: Set<String> = []
    var seenNames: Set<String> = []
    var result: [ProjectPromptPreset] = []
    result.reserveCapacity(min(presets.count, maxCount))

    for preset in presets {
      guard result.count < maxCount else { break }
      let id = preset.id.trimmingCharacters(in: .whitespacesAndNewlines)
      let name = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
      let prompt = preset.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !id.isEmpty, !name.isEmpty, !prompt.isEmpty, name.count <= maxNameLength else {
        continue
      }
      let nameKey = name.lowercased()
      guard seenIDs.insert(id).inserted, seenNames.insert(nameKey).inserted else {
        continue
      }
      result.append(ProjectPromptPreset(id: id, name: name, prompt: prompt))
    }

    return result
  }

  public static func validateUpsert(
    _ preset: ProjectPromptPreset,
    into existing: [ProjectPromptPreset]
  ) throws -> [ProjectPromptPreset] {
    let trimmedName = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedPrompt = preset.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedName.isEmpty else { throw GlobalPromptPresetError.emptyName }
    guard !trimmedPrompt.isEmpty else { throw GlobalPromptPresetError.emptyPrompt }
    guard trimmedName.count <= maxNameLength else { throw GlobalPromptPresetError.nameTooLong }

    let normalizedID = preset.id.trimmingCharacters(in: .whitespacesAndNewlines)
    let id = normalizedID.isEmpty ? UUID().uuidString.lowercased() : normalizedID
    let normalized = ProjectPromptPreset(id: id, name: trimmedName, prompt: trimmedPrompt)

    let nameKey = trimmedName.lowercased()
    if existing.contains(where: {
      $0.id != id
        && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == nameKey
    }) {
      throw GlobalPromptPresetError.duplicateName
    }

    var updated = existing
    if let index = updated.firstIndex(where: { $0.id == id }) {
      updated[index] = normalized
    } else {
      guard updated.count < maxCount else { throw GlobalPromptPresetError.tooManyPresets }
      updated.append(normalized)
    }
    return updated
  }

  public static func merged(
    existing: [ProjectPromptPreset],
    imported: [ProjectPromptPreset],
    strategy: ProviderImportStrategy
  ) -> [ProjectPromptPreset] {
    let cleanImported = sanitized(imported)
    switch strategy {
    case .replaceExisting:
      return cleanImported
    case .keepExisting:
      var result = sanitized(existing)
      var seenIDs = Set(result.map(\.id))
      var seenNames = Set(result.map { $0.name.lowercased() })
      for preset in cleanImported {
        guard result.count < maxCount else { break }
        let nameKey = preset.name.lowercased()
        guard !seenIDs.contains(preset.id), !seenNames.contains(nameKey) else { continue }
        seenIDs.insert(preset.id)
        seenNames.insert(nameKey)
        result.append(preset)
      }
      return result
    }
  }
}

public enum BYOKBackupPolicy {
  public static let fileExtension = "byokchat"
  public static let utiIdentifier = "com.hoangbkit.byokchat.backup"
  public static let exportActiveGenerationErrorMessage =
    "Wait for active replies to finish before exporting a backup."
  public static let importSuccessMessage =
    "Backup imported. Re-enter credentials for imported connections and MCP servers."

  public static func suggestedFilename(
    for date: Date = .now,
    prefix: String = "BYOKchat-backup"
  ) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    return "\(prefix)-\(formatter.string(from: date)).\(fileExtension)"
  }

  public static func mergedDefaultSystemPrompt(
    existing: String,
    imported: String,
    strategy: ProviderImportStrategy
  ) -> String {
    let cleanExisting = existing.trimmingCharacters(in: .whitespacesAndNewlines)
    let cleanImported = imported.trimmingCharacters(in: .whitespacesAndNewlines)
    switch strategy {
    case .replaceExisting:
      return cleanImported
    case .keepExisting:
      return cleanExisting.isEmpty ? cleanImported : cleanExisting
    }
  }

  public static func credentialCleanupWarningMessage(
    providerFailures: [ProviderAccountID],
    mcpFailures: [MCPServerID]
  ) -> String? {
    var messages: [String] = []
    if !providerFailures.isEmpty {
      messages.append(
        ProviderError.credentialCleanupFailed(providerFailures).localizedDescription
      )
    }
    if !mcpFailures.isEmpty {
      messages.append(
        "The backup was restored, but Keychain cleanup failed for MCP servers: "
          + mcpFailures.map(\.rawValue).joined(separator: ", ")
      )
    }
    return messages.isEmpty ? nil : messages.joined(separator: "\n\n")
  }

  public static func readSecurityScopedData(from url: URL) async throws -> Data {
    try await Task.detached(priority: .userInitiated) {
      #if canImport(Darwin)
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      #endif
      return try Data(contentsOf: url, options: .mappedIfSafe)
    }.value
  }

  private static let stagedRestoreDirectoryPrefix = "byok-staged-restore-"

  /// Copies a user-selected backup archive into a local temporary directory while
  /// security-scoped access is active and coordinated with `NSFileCoordinator` (so
  /// iCloud Drive and third-party File Providers download and vend the file reliably).
  public static func stageSecurityScopedArchive(from sourceURL: URL) async throws -> URL {
    try await Task.detached(priority: .userInitiated) {
      #if canImport(Darwin)
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
      #endif

      let fileManager = FileManager.default
      let stagingDir = fileManager.temporaryDirectory
        .appendingPathComponent("\(stagedRestoreDirectoryPrefix)\(UUID().uuidString)", isDirectory: true)
      try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)

      let rawFilename = sourceURL.lastPathComponent
      let safeFilename: String
      if rawFilename.isEmpty || rawFilename == "." || rawFilename == ".."
        || rawFilename.contains("/") || rawFilename.contains("\\") || rawFilename.contains("\0")
      {
        safeFilename = "backup.\(fileExtension)"
      } else {
        safeFilename = rawFilename
      }
      let stagedURL = stagingDir.appendingPathComponent(safeFilename, isDirectory: false)

      do {
        #if canImport(Darwin)
          var coordinatorError: NSError?
          var copyError: Error?
          let coordinator = NSFileCoordinator()
          coordinator.coordinate(readingItemAt: sourceURL, options: [], error: &coordinatorError) {
            coordinatedURL in
            do {
              try streamCopyFile(from: coordinatedURL, to: stagedURL)
            } catch {
              copyError = error
            }
          }
          if let coordinatorError { throw coordinatorError }
          if let copyError { throw copyError }
        #else
          try streamCopyFile(from: sourceURL, to: stagedURL)
        #endif
        return stagedURL
      } catch {
        try? fileManager.removeItem(at: stagingDir)
        throw error
      }
    }.value
  }

  /// Removes a temporary directory previously created by `stageSecurityScopedArchive(from:)`.
  public static func cleanupStagedArchive(at stagedURL: URL) {
    let parentDir = stagedURL.deletingLastPathComponent().standardizedFileURL
    let tempRoot = FileManager.default.temporaryDirectory.standardizedFileURL
    guard parentDir.deletingLastPathComponent().path == tempRoot.path,
      parentDir.lastPathComponent.hasPrefix(stagedRestoreDirectoryPrefix)
    else { return }
    try? FileManager.default.removeItem(at: parentDir)
  }

  private static func streamCopyFile(from sourceURL: URL, to destinationURL: URL) throws {
    let fileManager = FileManager.default
    if !fileManager.fileExists(atPath: destinationURL.path) {
      guard fileManager.createFile(atPath: destinationURL.path, contents: nil) else {
        throw ProviderError.invalidRequest("Could not create temporary staging file for backup restore.")
      }
    }
    let reader = try FileHandle(forReadingFrom: sourceURL)
    defer { try? reader.close() }
    let writer = try FileHandle(forWritingTo: destinationURL)
    defer { try? writer.close() }
    try writer.truncate(atOffset: 0)
    let chunkSize = 262_144
    while true {
      let chunk = try reader.read(upToCount: chunkSize) ?? Data()
      if chunk.isEmpty { break }
      try writer.write(contentsOf: chunk)
    }
  }
}

public struct BYOKchatBackupPreferences: Codable, Sendable, Equatable {
  public var defaultSystemPrompt: String
  public var globalPromptPresets: [ProjectPromptPreset]?

  public var resolvedGlobalPromptPresets: [ProjectPromptPreset] {
    GlobalPromptPresetPolicy.sanitized(globalPromptPresets ?? [])
  }

  public init(
    defaultSystemPrompt: String = "",
    globalPromptPresets: [ProjectPromptPreset]? = nil
  ) {
    self.defaultSystemPrompt = defaultSystemPrompt
    if let globalPromptPresets {
      let sanitized = GlobalPromptPresetPolicy.sanitized(globalPromptPresets)
      self.globalPromptPresets = sanitized.isEmpty ? nil : sanitized
    } else {
      self.globalPromptPresets = nil
    }
  }
}

public struct BYOKchatBackup: Codable, Sendable, Equatable {
  public static let currentSchemaVersion = 1

  public var schemaVersion: Int
  public var exportedAt: Date
  public var providerWorkspace: ProviderWorkspaceState
  public var conversationWorkspace: ConversationWorkspaceState
  public var mcpWorkspace: MCPWorkspaceState?
  public var preferences: BYOKchatBackupPreferences

  public init(
    schemaVersion: Int = Self.currentSchemaVersion,
    exportedAt: Date = .now,
    providerWorkspace: ProviderWorkspaceState,
    conversationWorkspace: ConversationWorkspaceState,
    mcpWorkspace: MCPWorkspaceState? = nil,
    preferences: BYOKchatBackupPreferences
  ) {
    self.schemaVersion = schemaVersion
    self.exportedAt = exportedAt
    self.providerWorkspace = providerWorkspace
    self.conversationWorkspace = conversationWorkspace
    self.mcpWorkspace = mcpWorkspace
    self.preferences = preferences
  }
}

public struct BYOKchatImportSummary: Sendable, Equatable {
  public var providerCount: Int
  public var accountCount: Int
  public var conversationCount: Int
  public var mcpServerCount: Int
  public var projectCount: Int
  public var libraryEntryCount: Int
  public var memoryItemCount: Int
  public var restoredAttachmentCount: Int
  public var defaultSystemPrompt: String
  public var globalPromptPresets: [ProjectPromptPreset]
  public var restoredPrompts: Bool
  public var importedAccountLabels: [String]
  public var importedMCPServerNames: [String]
  public var credentialCleanupFailures: [ProviderAccountID]
  public var mcpCredentialCleanupFailures: [MCPServerID]
  public var warnings: [String]

  public init(
    providerCount: Int,
    accountCount: Int,
    conversationCount: Int,
    mcpServerCount: Int = 0,
    projectCount: Int = 0,
    libraryEntryCount: Int = 0,
    memoryItemCount: Int = 0,
    restoredAttachmentCount: Int = 0,
    defaultSystemPrompt: String,
    globalPromptPresets: [ProjectPromptPreset] = [],
    restoredPrompts: Bool = true,
    importedAccountLabels: [String] = [],
    importedMCPServerNames: [String] = [],
    credentialCleanupFailures: [ProviderAccountID] = [],
    mcpCredentialCleanupFailures: [MCPServerID] = [],
    warnings: [String] = []
  ) {
    self.providerCount = providerCount
    self.accountCount = accountCount
    self.conversationCount = conversationCount
    self.mcpServerCount = mcpServerCount
    self.projectCount = projectCount
    self.libraryEntryCount = libraryEntryCount
    self.memoryItemCount = memoryItemCount
    self.restoredAttachmentCount = restoredAttachmentCount
    self.defaultSystemPrompt = defaultSystemPrompt
    self.globalPromptPresets = globalPromptPresets
    self.restoredPrompts = restoredPrompts
    self.importedAccountLabels = importedAccountLabels
    self.importedMCPServerNames = importedMCPServerNames
    self.credentialCleanupFailures = credentialCleanupFailures
    self.mcpCredentialCleanupFailures = mcpCredentialCleanupFailures
    self.warnings = warnings
  }
}

/// Internal two-phase import state. The core provider/chat/MCP workspaces are committed
/// first, but credential cleanup is intentionally delayed until the Project/Library layer
/// confirms the whole backup restore succeeded.
struct DataPortabilityImportTransaction: Sendable {
  var summary: BYOKchatImportSummary
  var conversationIDMapping: [ConversationID: ConversationID]
  var previousProviders: Data?
  var previousConversations: ConversationWorkspaceState?
  var previousMCP: Data?
  var previousAccountIDs: [ProviderAccountID]
  var previousMCPServerIDs: [MCPServerID]
  var mutatedProviders: Bool
  var mutatedConversations: Bool
  var mutatedMCP: Bool
  var strategy: ProviderImportStrategy
}

/// A core import can fail after its conversation store was already mutated. Core rollback
/// reconstructs those conversations and may assign new local IDs; the Project layer must be
/// given that exact rollback mapping so its pre-import memberships do not become stale.
struct DataPortabilityRolledBackImportError: LocalizedError, Sendable {
  var importDescription: String
  var conversationIDMapping: [ConversationID: ConversationID]

  var errorDescription: String? { importDescription }
}

public actor DataPortabilityService {
  private let providers: ProviderWorkspaceStore
  private let conversations: ConversationStore
  private let accounts: ProviderAccountManager
  private let mcp: MCPWorkspaceStore?
  private let mcpCredentials: (any MCPCredentialVault)?

  public init(
    providers: ProviderWorkspaceStore,
    conversations: ConversationStore,
    accounts: ProviderAccountManager,
    mcp: MCPWorkspaceStore? = nil,
    mcpCredentials: (any MCPCredentialVault)? = nil
  ) {
    self.providers = providers
    self.conversations = conversations
    self.accounts = accounts
    self.mcp = mcp
    self.mcpCredentials = mcpCredentials
  }

  public func exportBackup(
    defaultSystemPrompt: String,
    globalPromptPresets: [ProjectPromptPreset] = []
  ) async throws -> Data {
    let backup = await exportBackupModel(
      defaultSystemPrompt: defaultSystemPrompt,
      globalPromptPresets: globalPromptPresets
    )
    return try JSONEncoder.providerEncoder.encode(backup)
  }

  func exportBackupModel(
    defaultSystemPrompt: String,
    globalPromptPresets: [ProjectPromptPreset] = []
  ) async -> BYOKchatBackup {
    // ConversationStore keeps attachment rows metadata-only in normal runtime state.
    // Its portability export is the authoritative self-contained form because it
    // hydrates attachment payloads from the blob store and drops only confirmed-missing blobs.
    let conversationWorkspace = await conversations.exportWorkspaceState(
      excludingEmptyIOSPlaceholders: true
    )
    let exportedConversationIDs = Set(conversationWorkspace.conversations.map { $0.id.rawValue })
    var mcpSnapshot = await mcp?.snapshot()
    if let configurations = mcpSnapshot?.chatConfigurations {
      let filtered = configurations.filter { exportedConversationIDs.contains($0.key) }
      mcpSnapshot?.chatConfigurations = filtered.isEmpty ? nil : filtered
    }
    return BYOKchatBackup(
      providerWorkspace: await providers.snapshot(),
      conversationWorkspace: conversationWorkspace,
      mcpWorkspace: mcpSnapshot,
      preferences: .init(
        defaultSystemPrompt: defaultSystemPrompt,
        globalPromptPresets: globalPromptPresets
      )
    )
  }

  public func importBackup(
    _ data: Data,
    strategy: ProviderImportStrategy
  ) async throws -> BYOKchatImportSummary {
    let transaction = try await beginImportBackup(data, strategy: strategy)
    return await commitImport(transaction)
  }

  /// Commits provider/chat/MCP workspace data and returns a rollback-capable transaction.
  /// No provider or MCP credential is deleted here; destructive Keychain cleanup is delayed
  /// until `commitImport` after every higher-level workspace has committed.
  func beginImportBackup(
    _ data: Data,
    strategy: ProviderImportStrategy
  ) async throws -> DataPortabilityImportTransaction {
    let backup = try JSONDecoder.provider.decode(BYOKchatBackup.self, from: data)
    return try await beginImportBackup(backup, strategy: strategy)
  }

  func beginImportBackup(
    _ backup: BYOKchatBackup,
    strategy: ProviderImportStrategy
  ) async throws -> DataPortabilityImportTransaction {
    guard backup.schemaVersion == BYOKchatBackup.currentSchemaVersion else {
      throw ProviderError.backupVersionUnsupported(backup.schemaVersion)
    }
    return try await beginSelectiveImport(
      providerWorkspace: backup.providerWorkspace,
      conversationWorkspace: backup.conversationWorkspace,
      mcpWorkspace: backup.mcpWorkspace,
      preferences: backup.preferences,
      strategy: strategy,
      selection: BYOKBackupSelection(
        includeProviders: true,
        includeChats: true,
        includeAttachments: true,
        includeProjects: false,
        includeLibrary: false,
        includeMCP: true,
        includePrompts: true
      ),
      allowMetadataOnlyAttachments: false
    )
  }

  func beginSelectiveImport(
    providerWorkspace importedProviders: ProviderWorkspaceState?,
    conversationWorkspace importedConversations: ConversationWorkspaceState?,
    mcpWorkspace importedMCP: MCPWorkspaceState?,
    preferences importedPreferences: BYOKchatBackupPreferences?,
    strategy: ProviderImportStrategy,
    selection: BYOKBackupSelection,
    allowMetadataOnlyAttachments: Bool,
    bestEffort: Bool = false
  ) async throws -> DataPortabilityImportTransaction {
    let shouldImportProviders = selection.includeProviders && importedProviders != nil
    let shouldImportChats = selection.includeChats && importedConversations != nil
    let shouldImportMCP = selection.includeMCP && mcp != nil && (
      importedMCP != nil || strategy == .replaceExisting
    )
    let shouldReconcileMCPOnChatReplace =
      !shouldImportMCP && shouldImportChats && strategy == .replaceExisting && mcp != nil

    var warnings: [String] = []

    let preparedProviders: ProviderWorkspaceState?
    if let importedProviders, shouldImportProviders {
      guard importedProviders.schemaVersion == ProviderWorkspaceState.currentSchemaVersion else {
        throw ProviderError.invalidRequest("The backup contains an unsupported provider workspace version.")
      }
      if bestEffort {
        let sanitized = WorkspaceImportValidator.sanitizeProviderWorkspace(importedProviders)
        preparedProviders = sanitized.state
        warnings.append(contentsOf: sanitized.warnings)
      } else {
        try WorkspaceImportValidator.validateProviderWorkspace(importedProviders)
        preparedProviders = importedProviders
      }
    } else {
      preparedProviders = nil
    }

    let preparedConversations: ConversationWorkspaceState?
    if let importedConversations, shouldImportChats {
      guard importedConversations.schemaVersion == ConversationWorkspaceState.currentSchemaVersion else {
        throw ProviderError.invalidRequest("The backup contains an unsupported conversation workspace version.")
      }
      if bestEffort {
        let sanitized = WorkspaceImportValidator.sanitizeConversationWorkspace(
          importedConversations,
          allowMetadataOnlyAttachments: allowMetadataOnlyAttachments
        )
        preparedConversations = sanitized.state
        warnings.append(contentsOf: sanitized.warnings)
      } else {
        try WorkspaceImportValidator.validateConversationWorkspace(
          importedConversations,
          allowMetadataOnlyAttachments: allowMetadataOnlyAttachments
        )
        preparedConversations = importedConversations
      }
    } else {
      preparedConversations = nil
    }

    let preparedMCP: MCPWorkspaceState?
    if shouldImportMCP, let importedMCP {
      guard importedMCP.schemaVersion == MCPWorkspaceState.currentSchemaVersion else {
        throw ProviderError.invalidRequest("The backup contains an unsupported MCP workspace version.")
      }
      var candidateMCP = importedMCP
      if !shouldImportChats {
        candidateMCP.chatConfigurations = nil
      }
      if bestEffort {
        let validChatIDs = shouldImportChats
          ? preparedConversations.map { Set($0.conversations.map { $0.id.rawValue }) }
          : nil
        let sanitized = MCPWorkspaceStore.sanitizedForImport(
          candidateMCP,
          validConversationIDs: validChatIDs
        )
        preparedMCP = sanitized.state
        warnings.append(contentsOf: sanitized.warnings)
      } else {
        try MCPWorkspaceStore.validate(candidateMCP)
        if shouldImportChats, let preparedConversations {
          try validateMCPConversationReferences(
            candidateMCP,
            conversations: preparedConversations.conversations
          )
        }
        preparedMCP = candidateMCP
      }
    } else {
      preparedMCP = nil
    }

    let existingLocalAccountIDs = Set(await providers.allAccounts().map(\.id))
    let existingLocalMCPServerIDs = Set(await mcp?.allServers().map(\.id) ?? [])

    // Validate conversation -> account referential integrity. In resilient backup restore
    // (`bestEffort`), missing accounts (e.g. deleted connections) are permitted while real
    // providerID mismatches against an existing account still fail strictly.
    let effectiveAccounts: [ProviderAccount]
    if shouldImportProviders, let preparedProviders {
      switch strategy {
      case .replaceExisting:
        effectiveAccounts = preparedProviders.accounts
      case .keepExisting:
        var values = Dictionary(
          uniqueKeysWithValues: await providers.allAccounts().map { ($0.id, $0) }
        )
        for account in preparedProviders.accounts where values[account.id] == nil {
          values[account.id] = account
        }
        effectiveAccounts = Array(values.values)
      }
    } else {
      effectiveAccounts = await providers.allAccounts()
    }

    if shouldImportChats, let preparedConversations {
      try WorkspaceImportValidator.validateConversationTargets(
        preparedConversations.conversations,
        accounts: effectiveAccounts,
        allowMissingAccounts: bestEffort
      )
    }
    if shouldImportProviders, !shouldImportChats, case .replaceExisting = strategy {
      try WorkspaceImportValidator.validateConversationTargets(
        await conversations.allConversations(),
        accounts: effectiveAccounts,
        allowMissingAccounts: bestEffort
      )
    }

    let previousProviders = shouldImportProviders ? try await providers.exportConfiguration() : nil
    let previousConversations = shouldImportChats
      ? await conversations.exportWorkspaceState(excludingEmptyIOSPlaceholders: false)
      : nil
    let previousMCP = (shouldImportMCP || shouldReconcileMCPOnChatReplace)
      ? try await mcp?.exportConfiguration()
      : nil
    let previousAccountIDs = shouldImportProviders ? await providers.allAccounts().map(\.id) : []
    let previousMCPServerIDs = shouldImportMCP ? (await mcp?.allServers().map(\.id) ?? []) : []

    var conversationIDMapping: [ConversationID: ConversationID] = [:]
    var importedConversationCount = 0

    do {
      if shouldImportProviders, let preparedProviders {
        let providerData = try JSONEncoder.providerEncoder.encode(preparedProviders)
        try await providers.importConfiguration(providerData, strategy: strategy)
      }
      if shouldImportChats, let preparedConversations {
        let outcome = try await conversations.importWorkspaceStateWithOutcome(
          preparedConversations,
          strategy: strategy,
          allowMetadataOnlyAttachments: allowMetadataOnlyAttachments,
          bestEffort: bestEffort
        )
        conversationIDMapping = outcome.mapping
        importedConversationCount = outcome.importedCount
        if outcome.skippedCount > 0 {
          warnings.append(
            "\(outcome.skippedCount) unreadable \(outcome.skippedCount == 1 ? "chat was" : "chats were") skipped."
          )
        }
      }
      if shouldImportMCP, let mcp {
        if let preparedMCP {
          let remappedMCP: MCPWorkspaceState
          if shouldImportChats {
            let remapResult = try remapMCPWorkspace(
              preparedMCP,
              conversationIDMapping: conversationIDMapping,
              bestEffort: bestEffort
            )
            remappedMCP = remapResult.state
            warnings.append(contentsOf: remapResult.warnings)
          } else {
            remappedMCP = preparedMCP
          }
          let mcpData = try JSONEncoder.providerEncoder.encode(remappedMCP)
          try await mcp.importConfiguration(mcpData, strategy: strategy)
        } else if case .replaceExisting = strategy {
          let empty = try JSONEncoder.providerEncoder.encode(MCPWorkspaceState())
          try await mcp.importConfiguration(empty, strategy: .replaceExisting)
        }
      } else if shouldReconcileMCPOnChatReplace, let mcp {
        try await mcp.reconcileConversationIDs(Set(conversationIDMapping.values))
      }
    } catch let importError {
      let rollbackMapping: [ConversationID: ConversationID]
      do {
        rollbackMapping = try await restoreCore(
          providers: previousProviders,
          conversations: previousConversations,
          mcp: previousMCP
        )
      } catch let rollbackError {
        throw ProviderError.importConflict(
          "Import failed: \(importError.localizedDescription) Rollback also failed: \(rollbackError.localizedDescription)"
        )
      }
      throw DataPortabilityRolledBackImportError(
        importDescription: importError.localizedDescription,
        conversationIDMapping: rollbackMapping
      )
    }

    let newlyEffectiveAccounts: [ProviderAccount]
    if shouldImportProviders, let preparedProviders {
      switch strategy {
      case .replaceExisting:
        newlyEffectiveAccounts = preparedProviders.accounts
      case .keepExisting:
        newlyEffectiveAccounts = preparedProviders.accounts.filter {
          !existingLocalAccountIDs.contains($0.id)
        }
      }
    } else {
      newlyEffectiveAccounts = []
    }

    let newlyEffectiveMCPServers: [MCPRemoteServer]
    if shouldImportMCP, let preparedMCP {
      switch strategy {
      case .replaceExisting:
        newlyEffectiveMCPServers = preparedMCP.servers
      case .keepExisting:
        newlyEffectiveMCPServers = preparedMCP.servers.filter {
          !existingLocalMCPServerIDs.contains($0.id)
        }
      }
    } else {
      newlyEffectiveMCPServers = []
    }

    let importedAccountLabels = newlyEffectiveAccounts.map(\.label)
    let importedMCPServerNames = newlyEffectiveMCPServers
      .filter { $0.authentication.kind != .none }
      .map(\.name)

    return DataPortabilityImportTransaction(
      summary: BYOKchatImportSummary(
        providerCount: shouldImportProviders ? (preparedProviders?.customProviders.count ?? 0) : 0,
        accountCount: newlyEffectiveAccounts.count,
        conversationCount: shouldImportChats ? importedConversationCount : 0,
        mcpServerCount: newlyEffectiveMCPServers.count,
        defaultSystemPrompt: selection.includePrompts ? (importedPreferences?.defaultSystemPrompt ?? "") : "",
        globalPromptPresets: selection.includePrompts
          ? (importedPreferences?.resolvedGlobalPromptPresets ?? [])
          : [],
        restoredPrompts: selection.includePrompts && importedPreferences != nil,
        importedAccountLabels: importedAccountLabels,
        importedMCPServerNames: importedMCPServerNames,
        warnings: warnings
      ),
      conversationIDMapping: conversationIDMapping,
      previousProviders: previousProviders,
      previousConversations: previousConversations,
      previousMCP: previousMCP,
      previousAccountIDs: previousAccountIDs,
      previousMCPServerIDs: previousMCPServerIDs,
      mutatedProviders: shouldImportProviders,
      mutatedConversations: shouldImportChats,
      mutatedMCP: shouldImportMCP,
      strategy: strategy
    )
  }

  /// Finalizes a previously committed core import. This cannot invalidate workspace data;
  /// credential removal is best-effort and is reported as cleanup warnings in the summary.
  func commitImport(_ transaction: DataPortabilityImportTransaction) async -> BYOKchatImportSummary {
    var summary = transaction.summary
    guard case .replaceExisting = transaction.strategy else { return summary }

    if transaction.mutatedProviders {
      let importedAccountIDs = await providers.allAccounts().map(\.id)
      summary.credentialCleanupFailures = await accounts.removeCredentialsBestEffort(
        accountIDs: transaction.previousAccountIDs + importedAccountIDs
      )
    }
    if transaction.mutatedMCP {
      let importedMCPServerIDs = await mcp?.allServers().map(\.id) ?? []
      summary.mcpCredentialCleanupFailures = await removeMCPCredentialsBestEffort(
        serverIDs: transaction.previousMCPServerIDs + importedMCPServerIDs
      )
    }
    return summary
  }

  /// Restores the exact core workspace snapshots captured before `beginImportBackup`.
  /// Conversation restore can regenerate local IDs, so the returned mapping is the only
  /// authoritative bridge higher-level workspaces should use when restoring memberships.
  @discardableResult
  func rollbackImport(
    _ transaction: DataPortabilityImportTransaction
  ) async throws -> [ConversationID: ConversationID] {
    try await restoreCore(
      providers: transaction.previousProviders,
      conversations: transaction.previousConversations,
      mcp: transaction.previousMCP
    )
  }

  public func importProviderConfiguration(
    _ data: Data,
    strategy: ProviderImportStrategy
  ) async throws -> [ProviderAccountID] {
    let imported = try JSONDecoder.provider.decode(ProviderWorkspaceState.self, from: data)
    guard imported.schemaVersion == ProviderWorkspaceState.currentSchemaVersion else {
      throw ProviderError.workspaceVersionUnsupported(imported.schemaVersion)
    }
    try WorkspaceImportValidator.validateProviderWorkspace(imported)

    if case .replaceExisting = strategy {
      try WorkspaceImportValidator.validateConversationTargets(
        await conversations.allConversations(),
        accounts: imported.accounts
      )
    }

    let previousAccountIDs = await providers.allAccounts().map(\.id)
    try await providers.importConfiguration(data, strategy: strategy)

    guard case .replaceExisting = strategy else { return [] }
    let importedAccountIDs = await providers.allAccounts().map(\.id)
    return await accounts.removeCredentialsBestEffort(
      accountIDs: previousAccountIDs + importedAccountIDs
    )
  }

  public func exportConversationMarkdown(
    conversationID: ConversationID,
    accountLabel: String? = nil
  ) async throws -> Data {
    let conversation = try await conversations.conversation(id: conversationID)
    return Data(ConversationMarkdownFormatter.render(conversation, accountLabel: accountLabel).utf8)
  }

  func providerAccountIDs() async -> Set<ProviderAccountID> {
    Set(await providers.allAccounts().map(\.id))
  }

  func providerSnapshot() async -> ProviderWorkspaceState {
    await providers.snapshot()
  }

  func mcpSnapshot() async -> MCPWorkspaceState? {
    await mcp?.snapshot()
  }

  private func restoreCore(
    providers previousProviders: Data?,
    conversations previousConversations: ConversationWorkspaceState?,
    mcp previousMCP: Data?
  ) async throws -> [ConversationID: ConversationID] {
    if let previousProviders {
      try await providers.importConfiguration(previousProviders, strategy: .replaceExisting)
    }
    var rollbackMapping: [ConversationID: ConversationID] = [:]
    if let previousConversations {
      rollbackMapping = try await conversations.importWorkspaceState(
        previousConversations,
        strategy: .replaceExisting,
        skipStrictValidation: true,
        bestEffort: true
      )
    }
    if let mcp, let previousMCP {
      let previousMCPState = try JSONDecoder.provider.decode(MCPWorkspaceState.self, from: previousMCP)
      let remappedPreviousMCP: MCPWorkspaceState
      if previousConversations != nil {
        remappedPreviousMCP = try remapMCPWorkspace(
          previousMCPState,
          conversationIDMapping: rollbackMapping,
          bestEffort: true
        ).state
      } else {
        remappedPreviousMCP = previousMCPState
      }
      let remappedPreviousMCPData = try JSONEncoder.providerEncoder.encode(remappedPreviousMCP)
      try await mcp.importConfiguration(remappedPreviousMCPData, strategy: .replaceExisting)
    }
    return rollbackMapping
  }

  private func validateConversationTargets(
    in backup: BYOKchatBackup,
    strategy: ProviderImportStrategy
  ) async throws {
    let effectiveAccounts: [ProviderAccount]
    switch strategy {
    case .replaceExisting:
      effectiveAccounts = backup.providerWorkspace.accounts
    case .keepExisting:
      var values = Dictionary(
        uniqueKeysWithValues: await providers.allAccounts().map { ($0.id, $0) }
      )
      for account in backup.providerWorkspace.accounts where values[account.id] == nil {
        values[account.id] = account
      }
      effectiveAccounts = Array(values.values)
    }
    try WorkspaceImportValidator.validateConversationTargets(
      backup.conversationWorkspace.conversations,
      accounts: effectiveAccounts
    )
  }

  private func validateMCPConversationReferences(
    _ workspace: MCPWorkspaceState,
    conversations: [ChatConversation]
  ) throws {
    let conversationIDs = Set(conversations.map { $0.id.rawValue })
    let configuredConversationIDs = workspace.chatConfigurations.map { Array($0.keys) } ?? []
    for conversationID in configuredConversationIDs {
      guard conversationIDs.contains(conversationID) else {
        throw ProviderError.importConflict(
          "MCP tool settings reference conversation \(conversationID), which is not present in the backup."
        )
      }
    }
  }

  private func remapMCPWorkspace(
    _ workspace: MCPWorkspaceState,
    conversationIDMapping: [ConversationID: ConversationID],
    bestEffort: Bool = false
  ) throws -> (state: MCPWorkspaceState, warnings: [String]) {
    var result = workspace
    guard let sourceConfigurations = workspace.chatConfigurations else { return (result, []) }

    var remapped: [String: MCPChatToolConfiguration] = [:]
    var droppedUnmapped = 0
    var skippedCollisions = 0
    for (sourceIDValue, configuration) in sourceConfigurations {
      let sourceID = ConversationID(rawValue: sourceIDValue)
      guard let destinationID = conversationIDMapping[sourceID] else {
        if bestEffort {
          droppedUnmapped += 1
          continue
        }
        throw ProviderError.importConflict(
          "MCP tool settings could not be mapped to restored conversation \(sourceIDValue)."
        )
      }
      if let existing = remapped[destinationID.rawValue], existing != configuration {
        if bestEffort {
          skippedCollisions += 1
          continue
        }
        throw ProviderError.importConflict(
          "Multiple imported MCP tool settings map to the same restored conversation."
        )
      }
      remapped[destinationID.rawValue] = configuration
    }
    result.chatConfigurations = remapped.isEmpty ? nil : remapped

    var warnings: [String] = []
    if droppedUnmapped > 0 {
      warnings.append(
        "\(droppedUnmapped) unmapped MCP chat \(droppedUnmapped == 1 ? "setting was" : "settings were") removed."
      )
    }
    if skippedCollisions > 0 {
      warnings.append(
        "\(skippedCollisions) duplicate MCP chat \(skippedCollisions == 1 ? "setting was" : "settings were") merged using the existing configuration."
      )
    }
    return (result, warnings)
  }

  private func removeMCPCredentialsBestEffort(serverIDs: [MCPServerID]) async -> [MCPServerID] {
    guard let mcpCredentials else { return [] }
    var failures: [MCPServerID] = []
    for serverID in Set(serverIDs) {
      do {
        try await mcpCredentials.removeCredential(serverID: serverID)
      } catch {
        failures.append(serverID)
      }
    }
    return failures.sorted { $0.rawValue < $1.rawValue }
  }
}

public enum ConversationMarkdownFormatter {
  public static func render(_ conversation: ChatConversation, accountLabel: String?) -> String {
    var lines: [String] = [
      "# \(conversation.title)",
      "",
      "- Exported: \(ISO8601DateFormatter().string(from: .now))",
      "- Provider: \(conversation.providerID.rawValue)",
      "- Account: \(accountLabel ?? conversation.accountID.rawValue)",
      "- Model: \(conversation.modelID.rawValue)",
    ]
    if !conversation.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      lines += ["", "## System Prompt", "", conversation.systemPrompt]
    }
    lines += ["", "## Conversation"]
    for message in conversation.messages {
      lines += ["", message.role == .user ? "### User" : "### Assistant", ""]
      if !message.reasoning.isEmpty {
        lines += [
          "<details>",
          "<summary>Reasoning</summary>",
          "",
          message.reasoning,
          "",
          "</details>",
          "",
        ]
      }
      lines.append(message.content.isEmpty ? "_No visible content_" : message.content)
      if message.status != .complete {
        lines += ["", "_Status: \(message.status.rawValue)_"]
      }
    }
    return lines.joined(separator: "\n") + "\n"
  }
}
