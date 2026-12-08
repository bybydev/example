import BYOKchatProviderCore
import Foundation
import Observation

@MainActor
@Observable
final class MacDataManagementModel {
  private(set) var isBusy = false
  private(set) var isMeasuringStorage = false
  private(set) var storageReport: BYOKStorageUsageReport?
  private(set) var quarantinedShardCount = 0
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

  func makeBackupData() async -> Data? {
    await performResult(errorCode: "backup_export") {
      try await service.exportBackup(
        defaultSystemPrompt: app.preferences.defaultSystemPrompt,
        globalPromptPresets: app.preferences.globalPromptPresets
      )
    }
  }

  func makeProviderConfigurationData() async -> Data? {
    await performResult(errorCode: "provider_export") {
      try await providerWorkspace.exportConfiguration()
    }
  }

  func importBackup(from url: URL, strategy: ProviderImportStrategy) async {
    await perform(
      "Backup imported. Re-enter credentials for imported connections and MCP servers.",
      errorCode: "backup_import"
    ) {
      let data = try await Self.readSecurityScopedData(from: url)
      let existingDefaultPrompt = app.preferences.defaultSystemPrompt
      await app.stopAllGenerations()

      let summary: BYOKchatImportSummary
      do {
        summary = try await service.importBackup(data, strategy: strategy)
      } catch {
        // A failed full-backup import now rolls persistent workspaces back as one logical
        // transaction. Reload best-effort so the presentation reflects that restored state.
        try? await app.reloadAfterDataMutation()
        await refreshStorageUsage()
        throw error
      }

      switch strategy {
      case .replaceExisting:
        app.preferences.defaultSystemPrompt = summary.defaultSystemPrompt
      case .keepExisting:
        if existingDefaultPrompt.isEmpty {
          app.preferences.defaultSystemPrompt = summary.defaultSystemPrompt
        }
      }
      app.preferences.applyImportedGlobalPromptPresets(
        summary.globalPromptPresets,
        strategy: strategy
      )

      do {
        try await app.reloadAfterDataMutation()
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
      await refreshStorageUsage()

      var cleanupMessages: [String] = []
      if !summary.credentialCleanupFailures.isEmpty {
        cleanupMessages.append(
          ProviderError.credentialCleanupFailed(summary.credentialCleanupFailures).localizedDescription
        )
      }
      if !summary.mcpCredentialCleanupFailures.isEmpty {
        cleanupMessages.append(
          "The backup was restored, but Keychain cleanup failed for MCP servers: "
            + summary.mcpCredentialCleanupFailures.map(\.rawValue).joined(separator: ", ")
        )
      }
      if !cleanupMessages.isEmpty {
        errorMessage = cleanupMessages.joined(separator: "\n\n")
      }
    }
  }

  func importProviderConfiguration(from url: URL, strategy: ProviderImportStrategy) async {
    await perform(
      "Connection configuration imported. Credentials were not included.",
      errorCode: nil
    ) {
      let data = try await Self.readSecurityScopedData(from: url)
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

  private nonisolated static func readSecurityScopedData(from url: URL) async throws -> Data {
    try await Task.detached(priority: .userInitiated) {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      return try Data(contentsOf: url, options: .mappedIfSafe)
    }.value
  }

  private func perform(
    _ success: String?,
    errorCode: String?,
    operation: @MainActor () async throws -> Void
  ) async {
    guard !isBusy else { return }
    isBusy = true
    errorMessage = nil
    statusMessage = nil
    defer { isBusy = false }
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
    errorMessage = nil
    statusMessage = nil
    defer { isBusy = false }
    do {
      return try await operation()
    } catch {
      MacAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      errorMessage = error.localizedDescription
      return nil
    }
  }
}
