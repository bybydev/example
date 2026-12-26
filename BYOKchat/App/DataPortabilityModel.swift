import BYOKchatProviderCore
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
  static let byokMarkdown = UTType(filenameExtension: "md") ?? .plainText
  static let byokBackupArchive =
    UTType(exportedAs: BYOKBackupPolicy.utiIdentifier, conformingTo: .zip)
}

struct JSONExportDocument: FileDocument, Sendable {
  static var readableContentTypes: [UTType] { [.json] }
  var data: Data

  init(data: Data = Data()) { self.data = data }

  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }

  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

struct BackupArchiveDocument: FileDocument, Sendable {
  static var readableContentTypes: [UTType] { [.byokBackupArchive] }
  var fileURL: URL

  init(fileURL: URL) {
    self.fileURL = fileURL
  }

  init(configuration: ReadConfiguration) throws {
    let tempURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-doc-\(UUID().uuidString).\(BYOKBackupPolicy.fileExtension)")
    let contents = configuration.file.regularFileContents ?? Data()
    try contents.write(to: tempURL, options: .atomic)
    self.fileURL = tempURL
  }

  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    try FileWrapper(url: fileURL, options: .withoutMapping)
  }
}

struct MarkdownExportDocument: FileDocument, Sendable {
  static var readableContentTypes: [UTType] { [.byokMarkdown, .plainText] }
  var data: Data

  init(data: Data = Data()) { self.data = data }

  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }

  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

private enum DataManagementError: LocalizedError {
  case combined(String)

  var errorDescription: String? {
    switch self {
    case .combined(let message): message
    }
  }
}

struct BackupArchiveInspection: Sendable, Equatable {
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

struct ExportedBackupArchiveResult: Sendable {
  let document: BackupArchiveDocument
  let manifest: BYOKBackupManifest
  let tempURL: URL
}

@MainActor
@Observable
final class DataPortabilityModel {
  private let service: ProjectAwareDataPortabilityService
  private let conversations: ConversationStore
  private let accountManager: ProviderAccountManager
  private let preferences: AppPreferencesModel
  private let providersModel: ProviderManagementModel
  private let chatsModel: ChatManagementModel
  private let projectsModel: ProjectManagementModel
  private let libraryModel: LibraryManagementModel
  private let mcpModel: MCPManagementModel
  private let memoryModel: MemoryManagementModel?
  private let storageEnvironment: BYOKStorageEnvironment?
  private let fileBlobStore: FileAttachmentBlobStore?
  private let telemetryRecorder: TelemetryRecorder?

  var onConversationsDeleted: (@MainActor () async -> Void)?
  var onNotificationsCleared: (@MainActor () -> Void)?
  var isBusy = false
  var isMeasuringStorage = false
  var storageReport: BYOKStorageUsageReport?
  private(set) var progress: BYOKBackupProgress?
  var statusMessage: String?
  var errorMessage: String?

  init(
    service: ProjectAwareDataPortabilityService,
    conversations: ConversationStore,
    accountManager: ProviderAccountManager,
    preferences: AppPreferencesModel,
    providersModel: ProviderManagementModel,
    chatsModel: ChatManagementModel,
    projectsModel: ProjectManagementModel,
    libraryModel: LibraryManagementModel,
    mcpModel: MCPManagementModel,
    memoryModel: MemoryManagementModel? = nil,
    storageEnvironment: BYOKStorageEnvironment? = nil,
    fileBlobStore: FileAttachmentBlobStore? = nil,
    telemetryRecorder: TelemetryRecorder? = nil
  ) {
    self.service = service
    self.conversations = conversations
    self.accountManager = accountManager
    self.preferences = preferences
    self.providersModel = providersModel
    self.chatsModel = chatsModel
    self.projectsModel = projectsModel
    self.libraryModel = libraryModel
    self.mcpModel = mcpModel
    self.memoryModel = memoryModel
    self.storageEnvironment = storageEnvironment
    self.fileBlobStore = fileBlobStore
    self.telemetryRecorder = telemetryRecorder
  }

  func refreshStorageUsage() async {
    guard let storageEnvironment, !isMeasuringStorage else { return }
    isMeasuringStorage = true
    defer { isMeasuringStorage = false }
    let layout = storageEnvironment.layout
    let telemetryDir = storageEnvironment.telemetryDirectory
    let report = await Task.detached(priority: .utility) {
      layout.measureUsage(telemetryDirectory: telemetryDir)
    }.value
    storageReport = report
  }

  func loadExportPreview() async -> BYOKBackupExportPreview {
    await service.inspectExportPreview(
      defaultSystemPrompt: preferences.defaultSystemPrompt,
      globalPromptPresets: preferences.globalPromptPresets
    )
  }

  func hasLocalDataAffectedByReplace(selection: BYOKBackupSelection) -> Bool {
    if selection.includeProviders && !providersModel.accounts.isEmpty { return true }
    if selection.includeChats && !chatsModel.historyConversations.isEmpty { return true }
    if selection.includeProjects && !projectsModel.projects.isEmpty { return true }
    if selection.includeLibrary && !libraryModel.entries.isEmpty { return true }
    if selection.includeMCP && !mcpModel.servers.isEmpty { return true }
    if selection.includePrompts
      && (preferences.hasDefaultSystemPrompt || !preferences.globalPromptPresets.isEmpty)
    {
      return true
    }
    if selection.includeMemory && !(memoryModel?.items.isEmpty ?? true) {
      return true
    }
    return false
  }

  func exportBackupArchive(selection: BYOKBackupSelection) async -> ExportedBackupArchiveResult? {
    await performResult(errorCode: "backup_export") {
      if chatsModel.hasActiveGenerations {
        throw ProviderError.invalidRequest(BYOKBackupPolicy.exportActiveGenerationErrorMessage)
      }
      await chatsModel.persistActiveMessages()
      let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("byok-export-\(UUID().uuidString).\(BYOKBackupPolicy.fileExtension)")
      do {
        let manifest = try await service.exportBackupArchive(
          to: tempURL,
          selection: selection,
          metadata: Self.sourceMetadata,
          defaultSystemPrompt: preferences.defaultSystemPrompt,
          globalPromptPresets: preferences.globalPromptPresets,
          onProgress: { [weak self] update in
            Task { @MainActor [weak self] in
              self?.progress = update
            }
          }
        )
        return ExportedBackupArchiveResult(
          document: BackupArchiveDocument(fileURL: tempURL),
          manifest: manifest,
          tempURL: tempURL
        )
      } catch {
        try? FileManager.default.removeItem(at: tempURL)
        throw error
      }
    }
  }

  func inspectBackupArchive(from url: URL) async throws -> BackupArchiveInspection {
    let manifest = try await service.inspectBackupArchive(at: url)
    let requiresMerge = await service.requiresProvidersForChatsImport(
      manifest: manifest,
      strategy: .keepExisting
    )
    let requiresReplace = await service.requiresProvidersForChatsImport(
      manifest: manifest,
      strategy: .replaceExisting
    )
    return BackupArchiveInspection(
      manifest: manifest,
      requiresProvidersForChatsMerge: requiresMerge,
      requiresProvidersForChatsReplace: requiresReplace
    )
  }

  @discardableResult
  func importBackupArchive(
    from url: URL,
    strategy: ProviderImportStrategy,
    selection: BYOKBackupSelection
  ) async -> BYOKchatImportSummary? {
    var shouldSweepOrphans = false
    let importedSummary: BYOKchatImportSummary? = await performResult(errorCode: "backup_import") {
      let existingDefaultPrompt = preferences.defaultSystemPrompt
      await chatsModel.stopAllGenerations()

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
        _ = await reloadAfterDataMutation()
        await refreshStorageUsage()
        throw error
      }

      shouldSweepOrphans = true
      if strategy == .replaceExisting {
        onNotificationsCleared?()
      }
      if summary.restoredPrompts {
        preferences.defaultSystemPrompt = BYOKBackupPolicy.mergedDefaultSystemPrompt(
          existing: existingDefaultPrompt,
          imported: summary.defaultSystemPrompt,
          strategy: strategy
        )
        preferences.applyImportedGlobalPromptPresets(
          summary.globalPromptPresets,
          strategy: strategy
        )
      }

      if let refreshError = await reloadAfterDataMutation() {
        BYOKAppAnalytics.reportError(
          operation: "post_import_refresh",
          component: "data",
          error: DataManagementError.combined(refreshError)
        )
        // Persistent restore is authoritative. A presentation refresh failure must not tell
        // the user the backup failed and invite a dangerous retry of an already-committed import.
        statusMessage =
          "Backup imported, but the app could not refresh its views: \(refreshError)"
      } else {
        statusMessage = BYOKBackupPolicy.importSuccessMessage
      }

      if let cleanupWarning = BYOKBackupPolicy.credentialCleanupWarningMessage(
        providerFailures: summary.credentialCleanupFailures,
        mcpFailures: summary.mcpCredentialCleanupFailures
      ) {
        errorMessage = cleanupWarning
      }
      return summary
    }

    if shouldSweepOrphans {
      await onConversationsDeleted?()
      await refreshStorageUsage()
    }
    return importedSummary
  }

  func clearThumbnailCache() async {
    await perform("Cached thumbnails cleared.") {
      _ = await fileBlobStore?.clearDerivedCache()
      AttachmentThumbnailLoader.clearMemoryCache()
      await refreshStorageUsage()
    }
  }

  func clearSearchIndex() async {
    await perform("Search index cleared.") {
      try await chatsModel.clearSearchIndex()
      await refreshStorageUsage()
    }
  }

  func purgeQuarantinedConversations() async {
    await perform("Unreadable chat files removed.") {
      _ = try await conversations.purgeQuarantinedShards()
      await chatsModel.reloadFromStorage()
      await refreshStorageUsage()
    }
  }

  func deleteAllConversations() async {
    var shouldSweepOrphans = false
    await perform("All conversations deleted.") {
      await chatsModel.stopAllGenerations()
      try await conversations.deleteAllConversations()
      onNotificationsCleared?()
      shouldSweepOrphans = true
      preferences.clearPinnedConversations()
      await chatsModel.reloadFromStorage()
      await projectsModel.reconcile(conversations: chatsModel.conversations)

      var cleanupError: (any Error)?
      do {
        try await mcpModel.removeAllChatConfigurations()
      } catch {
        cleanupError = error
        await mcpModel.reloadFromStorage()
      }
      if let cleanupError {
        throw cleanupError
      }
    }
    if shouldSweepOrphans {
      await onConversationsDeleted?()
      await refreshStorageUsage()
    }
  }

  func deleteAllCredentials() async {
    await perform("All credentials removed.") {
      await chatsModel.stopAllGenerations()

      var failureMessages: [String] = []
      do {
        try await accountManager.removeAllCredentials()
      } catch {
        failureMessages.append(error.localizedDescription)
      }

      do {
        try await mcpModel.deleteAllCredentials()
      } catch {
        failureMessages.append(error.localizedDescription)
      }

      await providersModel.reloadFromStorage()
      if !failureMessages.isEmpty {
        throw DataManagementError.combined(failureMessages.joined(separator: "\n\n"))
      }
    }
  }

  func resetAllAppData() async -> BYOKStorageResetResult? {
    await performResult(errorCode: "app_reset") {
      guard let storageEnvironment else {
        throw ProviderError.invalidRequest("Local storage is unavailable.")
      }
      await chatsModel.stopAllGenerations()
      let result = try await AppStorageBootstrap.resetLocalData(
        environment: storageEnvironment,
        telemetryRecorder: telemetryRecorder,
        createBackup: false
      )
      preferences.reset()
      onNotificationsCleared?()
      return result
    }
  }

  private static var sourceMetadata: BYOKBackupSourceMetadata {
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    return BYOKBackupSourceMetadata(platform: .ios, appVersion: version, buildVersion: build)
  }

  private func reloadAfterDataMutation() async -> String? {
    providersModel.errorMessage = nil
    projectsModel.errorMessage = nil
    chatsModel.errorMessage = nil
    mcpModel.errorMessage = nil
    libraryModel.errorMessage = nil
    memoryModel?.errorMessage = nil

    await providersModel.reloadFromStorage()
    await projectsModel.reloadFromStorage()
    await chatsModel.reloadFromStorage()
    let validConversationIDs = Set(chatsModel.conversations.map(\.id))
    preferences.prunePinnedConversations(keeping: validConversationIDs)
    SidebarPinStore.prune(keeping: validConversationIDs, in: .standard)
    await libraryModel.reloadFromStorage()
    await memoryModel?.reloadFromStorage()
    await projectsModel.reconcile(conversations: chatsModel.conversations)
    await mcpModel.reloadFromStorage()
    AttachmentThumbnailLoader.clearMemoryCache()

    let errors = [
      providersModel.errorMessage,
      projectsModel.errorMessage,
      chatsModel.errorMessage,
      libraryModel.errorMessage,
      mcpModel.errorMessage,
      memoryModel?.errorMessage,
    ].compactMap { $0 }
    return errors.isEmpty ? nil : errors.joined(separator: "\n")
  }

  private func perform(
    _ success: String,
    errorCode: String? = nil,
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
      if errorMessage == nil, statusMessage == nil {
        statusMessage = success
      }
    } catch {
      if let errorCode {
        BYOKAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      }
      errorMessage = error.localizedDescription
    }
  }

  private func performResult<Value>(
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
      BYOKAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      errorMessage = error.localizedDescription
      return nil
    }
  }
}
