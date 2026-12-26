import BYOKchatProviderCore
import Foundation
import Observation
import UniformTypeIdentifiers

extension UTType {
  static let byokBackupArchive =
    UTType(exportedAs: BYOKBackupPolicy.utiIdentifier, conformingTo: .zip)
}

struct MacBackupArchiveInspection: Sendable, Equatable {
  let manifest: BYOKBackupManifest
  let requiresProvidersForChatsMerge: Bool
  let requiresProvidersForChatsReplace: Bool

  func requiresProvidersForChats(strategy: ProviderImportStrategy) -> Bool {
    switch strategy {
    case .keepExisting: requiresProvidersForChatsMerge
    case .replaceExisting: requiresProvidersForChatsReplace
    }
  }
}

@MainActor
@Observable
final class MacDataManagementModel {
  private(set) var isBusy = false
  private(set) var isMeasuringStorage = false
  private(set) var storageReport: BYOKStorageUsageReport?
  private(set) var quarantinedShardCount = 0
  private(set) var progress: BYOKBackupProgress?
  var statusMessage: String?
  var errorMessage: String?

  private unowned let app: MacAppModel
  private let service: ProjectAwareDataPortabilityService
  private let providerWorkspace: ProviderWorkspaceStore
  private let conversations: ConversationStore
  private let fileBlobStore: FileAttachmentBlobStore
  private let accountManager: ProviderAccountManager
  private let mcpRuntime: MCPRemoteRuntime
  private let mcpWorkspace: MCPWorkspaceStore

  init(
    app: MacAppModel,
    services: BYOKCoreServices
  ) {
    self.app = app
    service = services.dataPortability
    providerWorkspace = services.providerWorkspace
    conversations = services.conversationStore
    fileBlobStore = services.fileBlobStore
    accountManager = services.accountManager
    mcpRuntime = services.mcpRuntime
    mcpWorkspace = services.mcpWorkspace
  }

  func refreshStorageUsage() async {
    guard !isMeasuringStorage else { return }
    isMeasuringStorage = true
    defer { isMeasuringStorage = false }

    let layout = app.storageEnvironment.layout
    let telemetryDirectory = app.storageEnvironment.telemetryDirectory
    async let measuredReport = Task.detached(priority: .utility) {
      layout.measureUsage(telemetryDirectory: telemetryDirectory)
    }.value
    let storeQuarantinedCount = await conversations.quarantinedShardCount
    let report = await measuredReport
    storageReport = report
    quarantinedShardCount = max(report.quarantinedCount, storeQuarantinedCount)
  }

  @discardableResult
  func clearCache() async -> Bool {
    var succeeded = false
    await perform(nil, errorCode: "clear_cache") {
      _ = await fileBlobStore.clearDerivedCache()
      MacAttachmentThumbnailCache.shared.clear()
      try await conversations.clearSearchIndex()
      await refreshStorageUsage()
      succeeded = true
    }
    return succeeded
  }

  func clearThumbnailCache() async {
    await perform("Cached thumbnails cleared.", errorCode: "clear_thumbnails") {
      _ = await fileBlobStore.clearDerivedCache()
      MacAttachmentThumbnailCache.shared.clear()
      await refreshStorageUsage()
    }
  }

  func clearSearchIndex() async {
    await perform(
      "Search index cleared. It will rebuild automatically on your next search.",
      errorCode: "clear_search_idx"
    ) {
      try await conversations.clearSearchIndex()
      await refreshStorageUsage()
    }
  }

  func purgeQuarantinedConversations() async {
    await perform(
      "Unreadable chat files removed.",
      errorCode: "purge_quarantine"
    ) {
      _ = try await conversations.purgeQuarantinedShards()
      try await app.reloadAfterDataMutation()
      await refreshStorageUsage()
    }
  }

  func loadExportPreview() async -> BYOKBackupExportPreview {
    await service.inspectExportPreview(
      defaultSystemPrompt: app.preferences.defaultSystemPrompt,
      globalPromptPresets: app.preferences.globalPromptPresets
    )
  }

  func hasLocalDataAffectedByReplace(selection: BYOKBackupSelection) -> Bool {
    if selection.includeProviders && !(app.providers?.accounts.isEmpty ?? true) { return true }
    if selection.includeChats && !(app.chats?.conversationSummaries.isEmpty ?? true) { return true }
    if selection.includeProjects && !(app.workspace?.projects.isEmpty ?? true) { return true }
    if selection.includeLibrary && !(app.workspace?.libraryEntries.isEmpty ?? true) { return true }
    if selection.includeMCP && !(app.mcp?.servers.isEmpty ?? true) { return true }
    if selection.includePrompts
      && (app.preferences.hasDefaultSystemPrompt || !app.preferences.globalPromptPresets.isEmpty)
    {
      return true
    }
    if selection.includeMemory && !(app.memory?.items.isEmpty ?? true) {
      return true
    }
    return false
  }

  @discardableResult
  func exportBackupArchive(
    to destinationURL: URL,
    selection: BYOKBackupSelection
  ) async -> BYOKBackupManifest? {
    await performResult(errorCode: "backup_export") {
      if app.chats?.activeConversationIDs.isEmpty == false {
        throw ProviderError.invalidRequest(BYOKBackupPolicy.exportActiveGenerationErrorMessage)
      }
      await app.flushPendingState()
      let manifest = try await service.exportBackupArchive(
        to: destinationURL,
        selection: selection,
        metadata: Self.sourceMetadata,
        defaultSystemPrompt: app.preferences.defaultSystemPrompt,
        globalPromptPresets: app.preferences.globalPromptPresets,
        onProgress: { [weak self] update in
          Task { @MainActor [weak self] in
            self?.progress = update
          }
        }
      )
      statusMessage = "Exported \(destinationURL.lastPathComponent)"
      return manifest
    }
  }

  func inspectBackupArchive(at url: URL) async throws -> MacBackupArchiveInspection {
    let manifest = try await service.inspectBackupArchive(at: url)
    let requiresMerge = await service.requiresProvidersForChatsImport(
      manifest: manifest,
      strategy: .keepExisting
    )
    let requiresReplace = await service.requiresProvidersForChatsImport(
      manifest: manifest,
      strategy: .replaceExisting
    )
    return MacBackupArchiveInspection(
      manifest: manifest,
      requiresProvidersForChatsMerge: requiresMerge,
      requiresProvidersForChatsReplace: requiresReplace
    )
  }

  func makeProviderConfigurationData() async -> Data? {
    await performResult(errorCode: "provider_export") {
      try await providerWorkspace.exportConfiguration()
    }
  }

  @discardableResult
  func importBackupArchive(
    from url: URL,
    strategy: ProviderImportStrategy,
    selection: BYOKBackupSelection
  ) async -> BYOKchatImportSummary? {
    await performResult(errorCode: "backup_import") {
      let existingDefaultPrompt = app.preferences.defaultSystemPrompt
      await app.stopAllGenerations()

      let summary: BYOKchatImportSummary
      do {
        summary = try await service.importBackupArchive(
          from: url,
          strategy: strategy,
          selection: selection,
          onProgress: { [weak self] update in
            Task { @MainActor [weak self] in
              self?.progress = update
            }
          }
        )
      } catch {
        // A failed backup import rolls persistent workspaces back as one logical
        // transaction. Reload best-effort so the presentation reflects that restored state.
        try? await app.reloadAfterDataMutation()
        await refreshStorageUsage()
        throw error
      }

      if strategy == .replaceExisting {
        app.notifications.clearAllNotifications()
      }
      if summary.restoredPrompts {
        app.preferences.defaultSystemPrompt = BYOKBackupPolicy.mergedDefaultSystemPrompt(
          existing: existingDefaultPrompt,
          imported: summary.defaultSystemPrompt,
          strategy: strategy
        )
        app.preferences.applyImportedGlobalPromptPresets(
          summary.globalPromptPresets,
          strategy: strategy
        )
      }

      do {
        try await app.reloadAfterDataMutation()
        statusMessage = BYOKBackupPolicy.importSuccessMessage
      } catch {
        MacAppAnalytics.reportError(
          operation: "post_import_refresh",
          component: "data",
          error: error
        )
        // Persistent restore is authoritative. A presentation refresh failure must not tell
        // the user the backup failed and invite a dangerous retry of an already-committed import.
        statusMessage =
          "Backup imported, but the app could not refresh its views: \(error.localizedDescription)"
      }
      await app.sweepOrphanFilesIfIdle()
      await refreshStorageUsage()

      if let cleanupWarning = BYOKBackupPolicy.credentialCleanupWarningMessage(
        providerFailures: summary.credentialCleanupFailures,
        mcpFailures: summary.mcpCredentialCleanupFailures
      ) {
        errorMessage = cleanupWarning
      }
      return summary
    }
  }

  func importProviderConfiguration(from url: URL, strategy: ProviderImportStrategy) async {
    await perform(
      "Connection configuration imported. Credentials were not included.",
      errorCode: nil
    ) {
      let data = try await BYOKBackupPolicy.readSecurityScopedData(from: url)
      let imported = try JSONDecoder().decode(ProviderWorkspaceState.self, from: data)
      let existingState = await providerWorkspace.snapshot()
      let existing = existingState.accounts.map(\.id)

      switch MacProAccess.providerConfigurationImportDecision(
        existingIDs: existing,
        importedIDs: imported.accounts.map(\.id),
        strategy: strategy
      ) {
      case .allowed:
        break
      case .checking:
        throw ProviderError.invalidRequest(
          "Checking your BYOK Pro status before importing additional connections. Try again in a moment."
        )
      case .requiresPro:
        MacProAccess.requestUpgrade(.providerAccounts)
        throw ProviderError.invalidRequest(
          "This connection import would exceed the Free 1-connection limit. Upgrade to BYOK Pro to import it."
        )
      }

      await app.stopAllGenerations()
      do {
        let cleanupFailures = try await service.importProviderConfiguration(data, strategy: strategy)
        do {
          try await app.reloadAfterDataMutation()
        } catch {
          MacAppAnalytics.reportError(
            operation: "post_import_refresh",
            component: "data",
            error: error
          )
          statusMessage =
            "Connection configuration imported, but the app could not refresh its views: \(error.localizedDescription)"
        }
        await refreshStorageUsage()
        if !cleanupFailures.isEmpty {
          errorMessage = ProviderError.credentialCleanupFailed(cleanupFailures).localizedDescription
        }
      } catch {
        MacAppAnalytics.reportError(
          operation: "provider_import",
          component: "data",
          error: error
        )
        try? await app.reloadAfterDataMutation()
        await refreshStorageUsage()
        throw error
      }
    }
  }

  func deleteAllConversations() async {
    await perform("All conversations deleted.", errorCode: "delete_convs") {
      await app.stopAllGenerations()

      // Commit the primary destructive operation first. Chat-specific MCP and
      // project references are secondary metadata and must never make a failed
      // cleanup look like the conversations themselves were not deleted.
      try await conversations.deleteAllConversations()
      app.notifications.clearAllNotifications()
      clearPinnedConversations()

      var cleanupError: String?
      do {
        try await mcpWorkspace.removeAllChatConfigurations()
      } catch {
        cleanupError = error.localizedDescription
      }

      try await app.reloadAfterDataMutation()
      await refreshStorageUsage()
      if let cleanupError {
        errorMessage =
          "All conversations were deleted, but stale tool configurations could not be removed:\n\n\(cleanupError)"
      }
    }
  }

  func deleteAllCredentials() async {
    await perform(
      "All provider and MCP credentials removed",
      errorCode: "delete_creds"
    ) {
      await app.stopAllGenerations()
      var cleanupWarnings: [String] = []

      do {
        try await accountManager.removeAllCredentials()
      } catch {
        cleanupWarnings.append("Provider credentials: \(error.localizedDescription)")
      }

      let servers = await mcpRuntime.servers()
      for server in servers {
        do {
          try await mcpRuntime.saveServer(server, credential: "")
        } catch {
          cleanupWarnings.append("MCP credential for \(server.name): \(error.localizedDescription)")
        }
      }

      try await app.reloadAfterDataMutation()
      if !cleanupWarnings.isEmpty {
        errorMessage =
          "Credential removal completed with warnings:\n\n"
          + cleanupWarnings.joined(separator: "\n")
      }
    }
  }

  func resetApplicationDataKeepingBackup() async {
    guard !isBusy else { return }
    isBusy = true
    errorMessage = nil
    statusMessage = nil
    defer { isBusy = false }

    do {
      await app.stopAllGenerations()
      let result = try await MacStorageRecovery.resetApplicationDataKeepingBackup(
        environment: app.storageEnvironment,
        telemetryRecorder: app.coreServices?.telemetryRecorder
      )
      app.preferences.reset()
      app.notifications.clearAllNotifications()
      clearPinnedConversations()
      app.recordRecoveryBackup(result.backupURL)
      await app.restartAfterReset()
      await app.dataManagement?.refreshStorageUsage()

      if result.cleanupWarnings.isEmpty {
        app.dataManagement?.statusMessage = result.backupURL == nil
          ? "Application data reset"
          : "Application data reset. The previous workspace is available as a recovery backup."
      } else {
        app.dataManagement?.errorMessage =
          "The application data was reset, but some cleanup steps need attention:\n\n"
          + result.cleanupWarnings.joined(separator: "\n\n")
      }
    } catch {
      MacAppAnalytics.reportError(
        operation: "app_reset",
        component: "data",
        error: error,
        severity: .fatal
      )
      errorMessage = error.localizedDescription
    }
  }

  private func clearPinnedConversations() {
    app.preferences.clearPinnedConversations()
    MacSidebarPinStore.clear(in: .standard)
    if app.storageEnvironment.userDefaultsSuiteName != nil {
      MacSidebarPinStore.clear(in: app.storageEnvironment.makeUserDefaults())
    }
  }

  private static var sourceMetadata: BYOKBackupSourceMetadata {
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    return BYOKBackupSourceMetadata(platform: .macos, appVersion: version, buildVersion: build)
  }

  private func perform(
    _ success: String?,
    errorCode: String?,
    operation: @MainActor () async throws -> Void
  ) async {
    guard !isBusy else { return }
    isBusy = true
    progress = nil
    errorMessage = nil
    statusMessage = nil
    defer {
      isBusy = false
      progress = nil
    }
    do {
      try await operation()
      if errorMessage == nil, statusMessage == nil, let success { statusMessage = success }
    } catch {
      if let errorCode {
        MacAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      }
      errorMessage = error.localizedDescription
    }
  }

  private func performResult<Value: Sendable>(
    errorCode: String,
    _ operation: @MainActor () async throws -> Value
  ) async -> Value? {
    guard !isBusy else { return nil }
    isBusy = true
    progress = nil
    errorMessage = nil
    statusMessage = nil
    defer {
      isBusy = false
      progress = nil
    }
    do {
      return try await operation()
    } catch {
      MacAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      errorMessage = error.localizedDescription
      return nil
    }
  }
}
