import BYOKchatProviderCore
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
  static let byokMarkdown = UTType(filenameExtension: "md") ?? .plainText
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
  private let storageEnvironment: BYOKStorageEnvironment?
  private let fileBlobStore: FileAttachmentBlobStore?

  var onConversationsDeleted: (@MainActor () async -> Void)?
  var isBusy = false
  var isMeasuringStorage = false
  var storageReport: BYOKStorageUsageReport?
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
    storageEnvironment: BYOKStorageEnvironment? = nil,
    fileBlobStore: FileAttachmentBlobStore? = nil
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
    self.storageEnvironment = storageEnvironment
    self.fileBlobStore = fileBlobStore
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

  func makeBackupDocument() async -> JSONExportDocument? {
    await performResult(errorCode: "backup_export") {
      if chatsModel.hasActiveGenerations {
        throw ProviderError.invalidRequest(BYOKBackupPolicy.exportActiveGenerationErrorMessage)
      }
      await chatsModel.persistActiveMessages()
      let data = try await service.exportBackup(
        defaultSystemPrompt: preferences.defaultSystemPrompt,
        globalPromptPresets: preferences.globalPromptPresets
      )
      return JSONExportDocument(data: data)
    }
  }

  func importBackup(from url: URL, strategy: ProviderImportStrategy) async {
    var shouldSweepOrphans = false
    await perform(BYOKBackupPolicy.importSuccessMessage, errorCode: "backup_import") {
      let data = try await BYOKBackupPolicy.readSecurityScopedData(from: url)
      let existingDefaultPrompt = preferences.defaultSystemPrompt
      await chatsModel.stopAllGenerations()

      let summary: BYOKchatImportSummary
      do {
        summary = try await service.importBackup(data, strategy: strategy)
      } catch {
        // A failed full-backup import rolls persistent workspaces back as one logical
        // transaction. Reload best-effort so the presentation reflects that restored state.
        _ = await reloadAfterDataMutation()
        await refreshStorageUsage()
        throw error
      }

      shouldSweepOrphans = true
      preferences.defaultSystemPrompt = BYOKBackupPolicy.mergedDefaultSystemPrompt(
        existing: existingDefaultPrompt,
        imported: summary.defaultSystemPrompt,
        strategy: strategy
      )
      preferences.applyImportedGlobalPromptPresets(
        summary.globalPromptPresets,
        strategy: strategy
      )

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
      }

      if let cleanupWarning = BYOKBackupPolicy.credentialCleanupWarningMessage(
        providerFailures: summary.credentialCleanupFailures,
        mcpFailures: summary.mcpCredentialCleanupFailures
      ) {
        errorMessage = cleanupWarning
      }
    }

    if shouldSweepOrphans {
      await onConversationsDeleted?()
      await refreshStorageUsage()
    }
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

  private func reloadAfterDataMutation() async -> String? {
    providersModel.errorMessage = nil
    projectsModel.errorMessage = nil
    chatsModel.errorMessage = nil
    mcpModel.errorMessage = nil
    libraryModel.errorMessage = nil

    await providersModel.reloadFromStorage()
    await projectsModel.reloadFromStorage()
    await chatsModel.reloadFromStorage()
    await libraryModel.reloadFromStorage()
    await projectsModel.reconcile(conversations: chatsModel.conversations)
    await mcpModel.reloadFromStorage()
    AttachmentThumbnailLoader.clearMemoryCache()

    let errors = [
      providersModel.errorMessage,
      projectsModel.errorMessage,
      chatsModel.errorMessage,
      libraryModel.errorMessage,
      mcpModel.errorMessage,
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
    errorMessage = nil
    statusMessage = nil
    defer { isBusy = false }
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
    errorMessage = nil
    statusMessage = nil
    defer { isBusy = false }
    do {
      return try await operation()
    } catch {
      BYOKAppAnalytics.reportError(operation: errorCode, component: "data", error: error)
      errorMessage = error.localizedDescription
      return nil
    }
  }
}
