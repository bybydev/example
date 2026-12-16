import Foundation

public enum BYOKStorageStoreKind: String, Sendable, CaseIterable {
  case providers
  case conversations
  case projects
  case mcp
  case library
}

public enum BYOKStorageMigrationError: LocalizedError, Sendable, Equatable {
  case invalidJSON(store: String)
  case invalidRoot(store: String)
  case invalidSchemaVersion(store: String)
  case newerVersion(store: String, stored: Int, supported: Int)
  case unavailableMigration(store: String, from: Int, to: Int)
  case invalidMigrationOutput(store: String, message: String)

  public var errorDescription: String? {
    switch self {
    case .invalidJSON(let store):
      "The \(store) data file is not valid JSON."
    case .invalidRoot(let store):
      "The \(store) data file has an invalid structure."
    case .invalidSchemaVersion(let store):
      "The \(store) data file has an invalid schema version."
    case .newerVersion(let store, let stored, let supported):
      "The \(store) data was created by a newer version of BYOKchat (schema \(stored); this app supports \(supported))."
    case .unavailableMigration(let store, let from, let to):
      "BYOKchat cannot migrate \(store) data from schema \(from) to \(to)."
    case .invalidMigrationOutput(let store, let message):
      "The migrated \(store) data could not be validated: \(message)"
    }
  }
}

public enum BYOKStorageResetBackupPolicy: Sendable, Equatable {
  /// Permanently deletes the workspace directory and recreates a clean empty root.
  case deletePermanently
  /// Moves the workspace directory aside into a timestamped sibling recovery folder,
  /// pruning older copies beyond `maxCopies`.
  case moveAside(prefix: String = "BYOKchat-Recovery-", maxCopies: Int = 3)
}

public struct BYOKStorageResetResult: Sendable, Equatable {
  public let backupURL: URL?
  public let cleanupWarnings: [String]

  public init(backupURL: URL?, cleanupWarnings: [String]) {
    self.backupURL = backupURL
    self.cleanupWarnings = cleanupWarnings
  }
}

/// Shared bootstrap for versioned workspace files. Conversation shards own
/// their own per-shard compatibility/migration path in ConversationStore, so
/// they are intentionally not registered as a monolithic workspace here.
public enum BYOKStorageBootstrap {
  public static let defaultRecoveryPrefix = "BYOKchat-Recovery-"
  public static let defaultMaxRecoveryCopies = 3

  private struct StoreDescriptor: Sendable {
    let kind: BYOKStorageStoreKind
    let fileURL: URL
    let currentSchemaVersion: Int
  }

  public static func prepare(environment: BYOKStorageEnvironment) async throws {
    let root = environment.rootDirectory
    try await Task.detached(priority: .userInitiated) {
      try prepareSynchronously(root: root)
    }.value
  }

  /// Moves the current local workspace to a sibling recovery folder and recreates
  /// an empty root directory. Keychain credentials and telemetry are untouched.
  public static func moveWorkspaceAside(
    environment: BYOKStorageEnvironment,
    prefix: String = defaultRecoveryPrefix,
    maxCopies: Int = defaultMaxRecoveryCopies
  ) async throws -> URL? {
    let root = environment.rootDirectory
    return try await Task.detached(priority: .userInitiated) {
      let fileManager = FileManager.default
      let parent = root.deletingLastPathComponent()
      try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)

      guard fileManager.fileExists(atPath: root.path) else {
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return latestRecoveryBackupSynchronously(
          parent: parent,
          prefix: prefix,
          fileManager: fileManager
        )
      }

      let formatter = ISO8601DateFormatter()
      formatter.formatOptions = [.withInternetDateTime]
      let timestamp = formatter.string(from: .now)
        .replacingOccurrences(of: ":", with: "-")
      let backup = parent.appendingPathComponent(
        "\(prefix)\(timestamp)-\(UUID().uuidString.lowercased())",
        isDirectory: true
      )

      try fileManager.moveItem(at: root, to: backup)
      try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
      pruneRecoveryBackupsSynchronously(
        parent: parent,
        prefix: prefix,
        keeping: max(0, maxCopies),
        fileManager: fileManager
      )
      return backup
    }.value
  }

  public static func latestRecoveryBackup(
    environment: BYOKStorageEnvironment,
    prefix: String = defaultRecoveryPrefix
  ) async -> URL? {
    let parent = environment.rootDirectory.deletingLastPathComponent()
    return await Task.detached(priority: .utility) {
      latestRecoveryBackupSynchronously(
        parent: parent,
        prefix: prefix,
        fileManager: .default
      )
    }.value
  }

  /// Shared full workspace reset across iOS and macOS.
  ///
  /// Workspace bytes are moved aside or permanently deleted first, then an empty
  /// workspace root is recreated. Credential and telemetry cleanup runs best-effort
  /// so the app can always restart into the fresh workspace even if Keychain or
  /// telemetry cleanup reports a warning.
  public static func resetWorkspace(
    environment: BYOKStorageEnvironment,
    telemetryRecorder: TelemetryRecorder? = nil,
    backupPolicy: BYOKStorageResetBackupPolicy
  ) async throws -> BYOKStorageResetResult {
    let backupURL: URL?
    switch backupPolicy {
    case .moveAside(let prefix, let maxCopies):
      backupURL = try await moveWorkspaceAside(
        environment: environment,
        prefix: prefix,
        maxCopies: maxCopies
      )
    case .deletePermanently:
      let root = environment.rootDirectory
      try await Task.detached(priority: .userInitiated) {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: root.path) {
          try fileManager.removeItem(at: root)
        }
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
      }.value
      backupURL = nil
    }

    var warnings: [String] = []

    #if canImport(Security)
      do {
        try await KeychainCredentialVault(service: environment.credentialService).removeAllSecrets()
      } catch {
        warnings.append("Provider credentials could not all be removed: \(error.localizedDescription)")
      }
      do {
        try await KeychainMCPCredentialVault(service: environment.mcpCredentialService)
          .removeAllCredentials()
      } catch {
        warnings.append("MCP credentials could not all be removed: \(error.localizedDescription)")
      }
    #endif

    let recorder = telemetryRecorder ?? environment.makeTelemetryRecorder()
    await recorder.clearAllTelemetry()
    let telemetryHealth = await recorder.health()
    if telemetryHealth.consecutiveFailureCount > 0 {
      warnings.append(
        "Telemetry could not be fully cleared: "
          + (telemetryHealth.lastFailureDescription ?? "unknown telemetry storage error")
      )
    }

    ModelCatalogRegistry.resetToBundled()
    URLCache.shared.removeAllCachedResponses()

    return BYOKStorageResetResult(backupURL: backupURL, cleanupWarnings: warnings)
  }

  /// Test hook for migration behavior without touching the filesystem.
  public static func migrateDataForTesting(
    _ data: Data,
    kind: BYOKStorageStoreKind,
    currentSchemaVersion: Int
  ) throws -> Data {
    try migratedDataIfNeeded(
      data,
      descriptor: StoreDescriptor(
        kind: kind,
        fileURL: URL(fileURLWithPath: "/test.json"),
        currentSchemaVersion: currentSchemaVersion
      )
    ) ?? data
  }

  private static func descriptors(layout: BYOKStorageLayout) -> [StoreDescriptor] {
    [
      StoreDescriptor(
        kind: .providers,
        fileURL: layout.providersFile,
        currentSchemaVersion: ProviderWorkspaceState.currentSchemaVersion
      ),
      StoreDescriptor(
        kind: .projects,
        fileURL: layout.projectsFile,
        currentSchemaVersion: ProjectWorkspaceState.currentSchemaVersion
      ),
      StoreDescriptor(
        kind: .mcp,
        fileURL: layout.mcpServersFile,
        currentSchemaVersion: MCPWorkspaceState.currentSchemaVersion
      ),
      StoreDescriptor(
        kind: .library,
        fileURL: layout.libraryFile,
        currentSchemaVersion: LibraryWorkspaceState.currentSchemaVersion
      ),
    ]
  }

  private static func prepareSynchronously(root: URL) throws {
    let fileManager = FileManager.default
    let layout = BYOKStorageLayout(rootDirectory: root)
    try fileManager.createDirectory(at: root, withIntermediateDirectories: true)

    var migrationBackupDirectory: URL?
    for descriptor in descriptors(layout: layout) {
      guard fileManager.fileExists(atPath: descriptor.fileURL.path) else { continue }
      let original = try Data(contentsOf: descriptor.fileURL, options: .mappedIfSafe)
      guard let migrated = try migratedDataIfNeeded(original, descriptor: descriptor) else {
        continue
      }

      try validate(
        data: migrated,
        kind: descriptor.kind,
        expectedSchemaVersion: descriptor.currentSchemaVersion
      )
      if migrationBackupDirectory == nil {
        migrationBackupDirectory = try newBackupDirectory(
          recoveryDirectory: layout.recoveryDirectory,
          group: "MigrationBackups"
        )
      }
      try original.write(
        to: migrationBackupDirectory!.appendingPathComponent(descriptor.fileURL.lastPathComponent),
        options: .atomic
      )
      try migrated.write(to: descriptor.fileURL, options: .atomic)
    }

    try pruneBackups(
      recoveryDirectory: layout.recoveryDirectory,
      directory: "MigrationBackups",
      keeping: 3
    )
  }

  private static func migratedDataIfNeeded(
    _ data: Data,
    descriptor: StoreDescriptor
  ) throws -> Data? {
    let object: Any
    do {
      object = try JSONSerialization.jsonObject(with: data)
    } catch {
      throw BYOKStorageMigrationError.invalidJSON(store: descriptor.kind.rawValue)
    }
    guard var root = object as? [String: Any] else {
      throw BYOKStorageMigrationError.invalidRoot(store: descriptor.kind.rawValue)
    }

    let storedVersion: Int
    if let raw = root["schemaVersion"] {
      guard let number = raw as? NSNumber else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: descriptor.kind.rawValue)
      }
      storedVersion = number.intValue
    } else {
      storedVersion = 0
    }

    guard storedVersion <= descriptor.currentSchemaVersion else {
      throw BYOKStorageMigrationError.newerVersion(
        store: descriptor.kind.rawValue,
        stored: storedVersion,
        supported: descriptor.currentSchemaVersion
      )
    }
    guard storedVersion < descriptor.currentSchemaVersion else { return nil }

    var version = storedVersion
    while version < descriptor.currentSchemaVersion {
      root = try migrateOneStep(
        root,
        kind: descriptor.kind,
        from: version,
        to: version + 1
      )
      version += 1
    }

    let migrated = try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    do {
      try validate(
        data: migrated,
        kind: descriptor.kind,
        expectedSchemaVersion: descriptor.currentSchemaVersion
      )
    } catch {
      throw BYOKStorageMigrationError.invalidMigrationOutput(
        store: descriptor.kind.rawValue,
        message: error.localizedDescription
      )
    }
    return migrated
  }

  private static func migrateOneStep(
    _ root: [String: Any],
    kind: BYOKStorageStoreKind,
    from: Int,
    to: Int
  ) throws -> [String: Any] {
    var value = root
    value["schemaVersion"] = to
    switch kind {
    case .providers:
      switch (from, to) {
      case (0, 1):
        if value["customProviders"] == nil { value["customProviders"] = [] }
        if value["accounts"] == nil { value["accounts"] = [] }
        if value["modelRecords"] == nil { value["modelRecords"] = [] }
        if value["providerDefaultAccountIDs"] == nil { value["providerDefaultAccountIDs"] = [:] }
      case (1, 2):
        try migrateProvidersWorkspaceToKind(&value)
      default:
        throw BYOKStorageMigrationError.unavailableMigration(
          store: kind.rawValue,
          from: from,
          to: to
        )
      }
    case .conversations:
      guard from == 0, to == 1 else {
        throw BYOKStorageMigrationError.unavailableMigration(
          store: kind.rawValue, from: from, to: to)
      }
      if value["conversations"] == nil { value["conversations"] = [] }
      if value["tombstones"] == nil { value["tombstones"] = [:] }
    case .projects:
      guard from == 0, to == 1 else {
        throw BYOKStorageMigrationError.unavailableMigration(
          store: kind.rawValue, from: from, to: to)
      }
      if value["projects"] == nil { value["projects"] = [] }
      if value["conversationProjectIDs"] == nil { value["conversationProjectIDs"] = [:] }
      if value["tombstones"] == nil { value["tombstones"] = [:] }
    case .mcp:
      guard from == 0, to == 1 else {
        throw BYOKStorageMigrationError.unavailableMigration(
          store: kind.rawValue, from: from, to: to)
      }
      if value["servers"] == nil { value["servers"] = [] }
      if value["snapshots"] == nil { value["snapshots"] = [] }
      if value["tombstones"] == nil { value["tombstones"] = [:] }
    case .library:
      guard from == 0, to == 1 else {
        throw BYOKStorageMigrationError.unavailableMigration(
          store: kind.rawValue, from: from, to: to)
      }
      if value["entries"] == nil { value["entries"] = [] }
      if value["tombstones"] == nil { value["tombstones"] = [:] }
    }
    return value
  }

  /// Schema 1 → 2: fold provider kinds into accounts. Each account gains
  /// `kind` (mapped from its provider ID); accounts backed by a custom
  /// definition receive that definition's endpoint/auth/paths/seeds directly
  /// so they become self-contained. Definitions no longer referenced by any
  /// account are dropped.
  private static func migrateProvidersWorkspaceToKind(_ value: inout [String: Any]) throws {
    guard let accounts = value["accounts"] as? [[String: Any]] else {
      throw BYOKStorageMigrationError.invalidRoot(store: BYOKStorageStoreKind.providers.rawValue)
    }
    let customDefinitions = (value["customProviders"] as? [[String: Any]]) ?? []
    var definitionsByID: [String: [String: Any]] = [:]
    for definition in customDefinitions {
      guard let id = definition["id"] as? String else { continue }
      definitionsByID[id] = definition
    }

    var referencedDefinitionIDs: Set<String> = []
    var migratedAccounts: [[String: Any]] = []
    for var account in accounts {
      guard let providerID = account["providerID"] as? String else {
        throw BYOKStorageMigrationError.invalidRoot(store: BYOKStorageStoreKind.providers.rawValue)
      }
      guard account["kind"] == nil else {
        // Already migrated (defensive); keep it and count its definition as referenced.
        if definitionsByID[providerID] != nil { referencedDefinitionIDs.insert(providerID) }
        migratedAccounts.append(account)
        continue
      }

      if let definition = definitionsByID[providerID] {
        // Custom provider account: fold definition configuration into the account.
        referencedDefinitionIDs.insert(providerID)
        account["kind"] = ProviderKind.openAICompatible.rawValue
        if account["apiFamily"] == nil,
          let apiFamily = definition["apiFamily"] as? String
        {
          account["apiFamily"] = apiFamily
        }
        if account["chatCompletionsPath"] == nil,
          let chatPath = definition["chatCompletionsPath"] as? String
        {
          account["chatCompletionsPath"] = chatPath
        }
        if account["modelsPath"] == nil, let modelsPath = definition["modelsPath"] {
          account["modelsPath"] = modelsPath
        }
        if account["authChoice"] == nil, let authentication = definition["authentication"] {
          account["authChoice"] = authentication
        }
        if account["seedModelIDs"] == nil,
          let seedModels = definition["seedModels"] as? [[String: Any]]
        {
          account["seedModelIDs"] = seedModels.compactMap { $0["id"] as? String }
        }
        // The definition's base URL is the account's endpoint when the account
        // has no override of its own.
        if account["baseURLOverride"] == nil, let baseURL = definition["defaultBaseURL"] as? String {
          account["baseURLOverride"] = baseURL
        }
      } else {
        account["kind"] = ProviderKind(providerID: ProviderID(rawValue: providerID)).rawValue
      }
      migratedAccounts.append(account)
    }

    value["accounts"] = migratedAccounts
    value["customProviders"] = customDefinitions.filter { definition in
      guard let id = definition["id"] as? String else { return false }
      return referencedDefinitionIDs.contains(id)
    }
  }

  private static func validate(
    data: Data,
    kind: BYOKStorageStoreKind,
    expectedSchemaVersion: Int
  ) throws {
    switch kind {
    case .providers:
      let value = try JSONDecoder().decode(ProviderWorkspaceState.self, from: data)
      guard value.schemaVersion == expectedSchemaVersion else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: kind.rawValue)
      }
      try WorkspaceImportValidator.validateProviderWorkspace(value)
    case .conversations:
      let value = try JSONDecoder().decode(ConversationWorkspaceState.self, from: data)
      guard value.schemaVersion == expectedSchemaVersion else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: kind.rawValue)
      }
    case .projects:
      let decoder = JSONDecoder()
      decoder.dateDecodingStrategy = .iso8601
      let value = try decoder.decode(ProjectWorkspaceState.self, from: data)
      guard value.schemaVersion == expectedSchemaVersion else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: kind.rawValue)
      }
    case .mcp:
      let value = try JSONDecoder().decode(MCPWorkspaceState.self, from: data)
      guard value.schemaVersion == expectedSchemaVersion else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: kind.rawValue)
      }
      try MCPWorkspaceStore.validate(value)
    case .library:
      let value = try JSONDecoder().decode(LibraryWorkspaceState.self, from: data)
      guard value.schemaVersion == expectedSchemaVersion else {
        throw BYOKStorageMigrationError.invalidSchemaVersion(store: kind.rawValue)
      }
    }
  }

  private static func newBackupDirectory(
    recoveryDirectory: URL,
    group: String
  ) throws -> URL {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    let safeDate = formatter.string(from: .now).replacingOccurrences(of: ":", with: "-")
    let directory = recoveryDirectory
      .appendingPathComponent(group, isDirectory: true)
      .appendingPathComponent("\(safeDate)-\(UUID().uuidString.lowercased())", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }

  private static func pruneBackups(
    recoveryDirectory: URL,
    directory: String,
    keeping count: Int
  ) throws {
    let root = recoveryDirectory.appendingPathComponent(directory, isDirectory: true)
    guard FileManager.default.fileExists(atPath: root.path) else { return }
    let urls = try FileManager.default.contentsOfDirectory(
      at: root,
      includingPropertiesForKeys: [.contentModificationDateKey],
      options: [.skipsHiddenFiles]
    )
    let sorted = try urls.sorted {
      let lhs = try $0.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate ?? .distantPast
      let rhs = try $1.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate ?? .distantPast
      return lhs > rhs
    }
    for url in sorted.dropFirst(count) {
      try? FileManager.default.removeItem(at: url)
    }
  }

  private static func recoveryBackupsSynchronously(
    parent: URL,
    prefix: String,
    fileManager: FileManager
  ) -> [URL] {
    let values = (try? fileManager.contentsOfDirectory(
      at: parent,
      includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
      options: [.skipsHiddenFiles]
    )) ?? []
    return values.filter { url in
      guard url.lastPathComponent.hasPrefix(prefix) else { return false }
      return (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }
  }

  private static func latestRecoveryBackupSynchronously(
    parent: URL,
    prefix: String,
    fileManager: FileManager
  ) -> URL? {
    recoveryBackupsSynchronously(parent: parent, prefix: prefix, fileManager: fileManager)
      .sorted { lhs, rhs in
        let lhsDate =
          (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
          ?? .distantPast
        let rhsDate =
          (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
          ?? .distantPast
        return lhsDate > rhsDate
      }
      .first
  }

  private static func pruneRecoveryBackupsSynchronously(
    parent: URL,
    prefix: String,
    keeping count: Int,
    fileManager: FileManager
  ) {
    let sorted = recoveryBackupsSynchronously(
      parent: parent,
      prefix: prefix,
      fileManager: fileManager
    )
    .sorted { lhs, rhs in
      let lhsDate =
        (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        ?? .distantPast
      let rhsDate =
        (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        ?? .distantPast
      return lhsDate > rhsDate
    }
    for url in sorted.dropFirst(count) {
      try? fileManager.removeItem(at: url)
    }
  }
}
