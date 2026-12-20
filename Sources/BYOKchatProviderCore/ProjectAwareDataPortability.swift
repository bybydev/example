import Foundation

/// Self-contained library entry for backups: metadata plus the byte payload,
/// so a single document restores on any device.
public struct PortableLibraryEntry: Codable, Sendable, Equatable {
  public var id: LibraryEntryID
  public var filename: String
  public var kind: ChatAttachmentKind
  public var mimeType: String
  public var createdAt: Date
  public var source: LibraryEntrySource
  public var data: Data

  public init(entry: LibraryEntry, data: Data) {
    id = entry.id
    filename = entry.filename
    kind = entry.kind
    mimeType = entry.mimeType
    createdAt = entry.createdAt
    source = entry.source
    self.data = data
  }
}

/// Backward-compatible full-backup envelope. `projectWorkspace` is optional so older
/// schema-v1 backups written before project data was added continue to decode.
/// `libraryEntries` is likewise optional for backups predating the library store.
public struct ProjectAwareBYOKchatBackup: Codable, Sendable, Equatable {
  public var schemaVersion: Int
  public var exportedAt: Date
  public var providerWorkspace: ProviderWorkspaceState
  public var conversationWorkspace: ConversationWorkspaceState
  public var mcpWorkspace: MCPWorkspaceState?
  public var projectWorkspace: ProjectWorkspaceState?
  public var libraryEntries: [PortableLibraryEntry]?
  public var preferences: BYOKchatBackupPreferences

  public init(
    schemaVersion: Int = BYOKchatBackup.currentSchemaVersion,
    exportedAt: Date = .now,
    providerWorkspace: ProviderWorkspaceState,
    conversationWorkspace: ConversationWorkspaceState,
    mcpWorkspace: MCPWorkspaceState? = nil,
    projectWorkspace: ProjectWorkspaceState? = nil,
    libraryEntries: [PortableLibraryEntry]? = nil,
    preferences: BYOKchatBackupPreferences
  ) {
    self.schemaVersion = schemaVersion
    self.exportedAt = exportedAt
    self.providerWorkspace = providerWorkspace
    self.conversationWorkspace = conversationWorkspace
    self.mcpWorkspace = mcpWorkspace
    self.projectWorkspace = projectWorkspace
    self.libraryEntries = libraryEntries
    self.preferences = preferences
  }
}

public actor ProjectAwareDataPortabilityService {
  private let base: DataPortabilityService
  private let projects: ProjectWorkspaceStore
  private let conversations: ConversationStore
  private let library: LibraryStore?
  private let blobs: any AttachmentBlobStoring
  private let memory: MemoryStore?
  private let projectPortability: ProjectPortabilityService

  public init(
    base: DataPortabilityService,
    projects: ProjectWorkspaceStore,
    conversations: ConversationStore,
    library: LibraryStore? = nil,
    blobs: any AttachmentBlobStoring = InMemoryAttachmentBlobStore(),
    memory: MemoryStore? = nil
  ) {
    self.base = base
    self.projects = projects
    self.conversations = conversations
    self.library = library
    self.blobs = blobs
    self.memory = memory
    self.projectPortability = ProjectPortabilityService(workspace: projects)
  }

  public func inspectExportPreview(
    defaultSystemPrompt: String,
    globalPromptPresets: [ProjectPromptPreset] = []
  ) async -> BYOKBackupExportPreview {
    let providerState = await base.providerSnapshot()
    let mcpState = await base.mcpSnapshot()
    let chatMetrics = await conversations.backupExportMetrics()
    let projectMetrics = await projects.backupExportMetrics()
    let libraryExport = await library?.exportMetadataEntries()
    let memorySnapshot = await memory?.snapshot()

    var deduplicatedAttachmentBytes: [String: Int] = chatMetrics.blobIDs
    for (id, byteCount) in projectMetrics.blobIDs where deduplicatedAttachmentBytes[id] == nil {
      deduplicatedAttachmentBytes[id] = byteCount
    }

    let trimmedDefaultPrompt = defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
    let cleanGlobalPrompts = GlobalPromptPresetPolicy.sanitized(globalPromptPresets)
    let memoryCount = memorySnapshot?.items.count ?? 0
    let estimatedMetadata = Int64(
      max(
        4_096,
        chatMetrics.conversationCount * 2_048
          + projectMetrics.projectCount * 1_024
          + providerState.accounts.count * 512
          + (mcpState?.servers.count ?? 0) * 512
          + (libraryExport?.entries.count ?? 0) * 256
          + memoryCount * 256
      )
    )

    let availability = BYOKBackupAvailability(
      providerAccountCount: providerState.accounts.count,
      customProviderCount: providerState.customProviders.count,
      conversationCount: chatMetrics.conversationCount,
      chatAttachmentBlobCount: chatMetrics.blobIDs.count,
      chatAttachmentBlobBytes: chatMetrics.blobIDs.values.reduce(0) { $0 + Int64($1) },
      projectCount: projectMetrics.projectCount,
      projectFileBlobCount: projectMetrics.blobIDs.count,
      projectFileBlobBytes: projectMetrics.blobIDs.values.reduce(0) { $0 + Int64($1) },
      deduplicatedAttachmentBlobCount: deduplicatedAttachmentBytes.count,
      deduplicatedAttachmentBlobBytes: deduplicatedAttachmentBytes.values.reduce(0) { $0 + Int64($1) },
      libraryEntryCount: libraryExport?.entries.count ?? 0,
      libraryBlobBytes: libraryExport?.blobs.reduce(0) { $0 + Int64($1.byteCount) } ?? 0,
      mcpServerCount: mcpState?.servers.count ?? 0,
      hasDefaultSystemPrompt: !trimmedDefaultPrompt.isEmpty,
      globalPromptCount: cleanGlobalPrompts.count,
      memoryItemCount: memoryCount,
      estimatedMetadataBytes: estimatedMetadata
    )
    return BYOKBackupExportPreview(availability: availability)
  }

  @discardableResult
  public func exportBackupArchive(
    to destinationURL: URL,
    selection requestedSelection: BYOKBackupSelection? = nil,
    metadata: BYOKBackupSourceMetadata = .init(),
    defaultSystemPrompt: String,
    globalPromptPresets: [ProjectPromptPreset] = [],
    onProgress: (@Sendable (BYOKBackupProgress) -> Void)? = nil
  ) async throws -> BYOKBackupManifest {
    onProgress?(
      BYOKBackupProgress(
        stage: .preparing,
        message: "Preparing backup…",
        completedUnits: 0,
        totalUnits: 1
      )
    )

    let preview = await inspectExportPreview(
      defaultSystemPrompt: defaultSystemPrompt,
      globalPromptPresets: globalPromptPresets
    )
    var selection = requestedSelection ?? .allAvailable(for: preview.availability)
    selection.normalize(for: preview.availability, requireProvidersForChats: true)
    guard selection.hasAnySelected else {
      throw ProviderError.invalidRequest("Select at least one category to export.")
    }

    var blobRecordsByID: [String: BYOKBackupBlobRecord] = [:]
    let exportedProviders: ProviderWorkspaceState? = selection.includeProviders
      ? await base.providerSnapshot()
      : nil

    var exportedConversations: ConversationWorkspaceState?
    var chatAttachmentBlobCount = 0
    var chatAttachmentBlobBytes: Int64 = 0
    var conversationAccountIDs: [ProviderAccountID]?
    if selection.includeChats {
      let chatExport = await conversations.exportMetadataWorkspaceState(
        excludingEmptyIOSPlaceholders: true,
        includeAttachments: selection.includeAttachments
      )
      exportedConversations = chatExport.workspace
      chatAttachmentBlobCount = chatExport.blobs.count
      chatAttachmentBlobBytes = chatExport.blobs.reduce(0) { $0 + Int64($1.byteCount) }
      let uniqueAccountIDs = Set(chatExport.workspace.conversations.map(\.accountID))
      conversationAccountIDs = uniqueAccountIDs.sorted { $0.rawValue < $1.rawValue }
      for record in chatExport.blobs where blobRecordsByID[record.id] == nil {
        blobRecordsByID[record.id] = record
      }
    }

    let exportedConversationIDs = Set(
      (exportedConversations?.conversations ?? []).map { $0.id.rawValue }
    )

    var exportedMCP: MCPWorkspaceState?
    if selection.includeMCP, var mcpSnapshot = await base.mcpSnapshot() {
      if selection.includeChats {
        if let configs = mcpSnapshot.chatConfigurations {
          let filtered = configs.filter { exportedConversationIDs.contains($0.key) }
          mcpSnapshot.chatConfigurations = filtered.isEmpty ? nil : filtered
        }
      } else {
        mcpSnapshot.chatConfigurations = nil
      }
      exportedMCP = mcpSnapshot
    }

    var exportedProjects: ProjectWorkspaceState?
    var projectFileBlobCount = 0
    var projectFileBlobBytes: Int64 = 0
    if selection.includeProjects {
      let projectExport = await projects.exportMetadataSnapshot(
        includeFiles: selection.includeAttachments
      )
      var projectState = projectExport.workspace
      if selection.includeChats {
        projectState.conversationProjectIDs = projectState.conversationProjectIDs.filter {
          exportedConversationIDs.contains($0.key)
        }
      } else {
        projectState.conversationProjectIDs = [:]
      }
      exportedProjects = projectState
      projectFileBlobCount = projectExport.blobs.count
      projectFileBlobBytes = projectExport.blobs.reduce(0) { $0 + Int64($1.byteCount) }
      for record in projectExport.blobs where blobRecordsByID[record.id] == nil {
        blobRecordsByID[record.id] = record
      }
    }

    let deduplicatedAttachmentRecords = blobRecordsByID.values.sorted { $0.id < $1.id }
    let deduplicatedAttachmentBytes = deduplicatedAttachmentRecords.reduce(0) {
      $0 + Int64($1.byteCount)
    }

    var exportedLibrary: [LibraryEntry]?
    var libraryBlobBytes: Int64 = 0
    if selection.includeLibrary, let library {
      let libraryExport = await library.exportMetadataEntries()
      exportedLibrary = libraryExport.entries
      libraryBlobBytes = libraryExport.blobs.reduce(0) { $0 + Int64($1.byteCount) }
      for record in libraryExport.blobs where blobRecordsByID[record.id] == nil {
        blobRecordsByID[record.id] = record
      }
    }

    let trimmedDefaultPrompt = defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
    let cleanGlobalPrompts = GlobalPromptPresetPolicy.sanitized(globalPromptPresets)
    let exportedPreferences: BYOKchatBackupPreferences? = selection.includePrompts
      ? BYOKchatBackupPreferences(
        defaultSystemPrompt: trimmedDefaultPrompt,
        globalPromptPresets: cleanGlobalPrompts
      )
      : nil

    let exportedMemory: MemoryWorkspaceState?
    if selection.includeMemory, let memory {
      let state = await memory.snapshot()
      exportedMemory = state.items.isEmpty ? nil : state
    } else {
      exportedMemory = nil
    }

    let allBlobRecords = blobRecordsByID.values.sorted { $0.id < $1.id }
    let availability = BYOKBackupAvailability(
      providerAccountCount: exportedProviders?.accounts.count ?? 0,
      customProviderCount: exportedProviders?.customProviders.count ?? 0,
      conversationCount: exportedConversations?.conversations.count ?? 0,
      chatAttachmentBlobCount: chatAttachmentBlobCount,
      chatAttachmentBlobBytes: chatAttachmentBlobBytes,
      projectCount: exportedProjects?.projects.count ?? 0,
      projectFileBlobCount: projectFileBlobCount,
      projectFileBlobBytes: projectFileBlobBytes,
      deduplicatedAttachmentBlobCount: deduplicatedAttachmentRecords.count,
      deduplicatedAttachmentBlobBytes: deduplicatedAttachmentBytes,
      libraryEntryCount: exportedLibrary?.count ?? 0,
      libraryBlobBytes: libraryBlobBytes,
      mcpServerCount: exportedMCP?.servers.count ?? 0,
      hasDefaultSystemPrompt: selection.includePrompts && !trimmedDefaultPrompt.isEmpty,
      globalPromptCount: selection.includePrompts ? cleanGlobalPrompts.count : 0,
      memoryItemCount: exportedMemory?.items.count ?? 0,
      estimatedMetadataBytes: preview.availability.estimatedMetadataBytes
    )

    let exportedProviderAccountIDs: [ProviderAccountID]? = exportedProviders.map {
      $0.accounts.map(\.id).sorted { $0.rawValue < $1.rawValue }
    }

    let manifest = BYOKBackupManifest(
      exportedAt: .now,
      sourcePlatform: metadata.platform,
      appVersion: metadata.appVersion,
      buildVersion: metadata.buildVersion,
      includesAttachments: selection.includeAttachments && !deduplicatedAttachmentRecords.isEmpty,
      availability: availability,
      blobCount: allBlobRecords.count,
      totalBlobBytes: allBlobRecords.reduce(0) { $0 + Int64($1.byteCount) },
      conversationAccountIDs: conversationAccountIDs,
      providerAccountIDs: exportedProviderAccountIDs
    )
    let workspace = BYOKBackupArchiveWorkspace(
      providerWorkspace: exportedProviders,
      conversationWorkspace: exportedConversations,
      mcpWorkspace: exportedMCP,
      projectWorkspace: exportedProjects,
      libraryEntries: exportedLibrary,
      preferences: exportedPreferences,
      memoryWorkspace: exportedMemory,
      blobRecords: allBlobRecords.isEmpty ? nil : allBlobRecords
    )

    try await BYOKBackupArchiveIO.writeArchive(
      to: destinationURL,
      manifest: manifest,
      workspace: workspace,
      blobRecords: allBlobRecords,
      blobStore: blobs,
      onProgress: onProgress
    )
    return try await inspectBackupArchive(at: destinationURL)
  }

  public func inspectBackupArchive(at sourceURL: URL) async throws -> BYOKBackupManifest {
    try await BYOKBackupArchiveIO.readManifest(at: sourceURL)
  }

  public func requiresProvidersForChatsImport(
    manifest: BYOKBackupManifest,
    strategy: ProviderImportStrategy
  ) async -> Bool {
    guard manifest.availability.isAvailable(.chats),
      manifest.availability.isAvailable(.providers),
      manifest.availability.providerAccountCount > 0
    else { return false }

    let chatAccountIDs = Set(manifest.conversationAccountIDs ?? [])
    if manifest.conversationAccountIDs != nil, chatAccountIDs.isEmpty {
      return false
    }

    let candidateAccountIDs: Set<ProviderAccountID>
    if let backupProviderAccountIDs = manifest.providerAccountIDs {
      candidateAccountIDs = chatAccountIDs.intersection(Set(backupProviderAccountIDs))
      if candidateAccountIDs.isEmpty {
        return false
      }
    } else {
      if case .replaceExisting = strategy {
        return true
      }
      guard !chatAccountIDs.isEmpty else {
        return true
      }
      candidateAccountIDs = chatAccountIDs
    }

    if case .replaceExisting = strategy {
      return true
    }
    let localAccounts = await base.providerAccountIDs()
    return !candidateAccountIDs.isSubset(of: localAccounts)
  }

  public func importBackupArchive(
    from sourceURL: URL,
    strategy: ProviderImportStrategy,
    selection requestedSelection: BYOKBackupSelection? = nil,
    onProgress: (@Sendable (BYOKBackupProgress) -> Void)? = nil
  ) async throws -> BYOKchatImportSummary {
    let manifestPreview = try await inspectBackupArchive(at: sourceURL)
    let requireProviders = await requiresProvidersForChatsImport(
      manifest: manifestPreview,
      strategy: strategy
    )
    var selection = requestedSelection ?? .allAvailable(for: manifestPreview.availability)
    selection.normalize(
      for: manifestPreview.availability,
      requireProvidersForChats: requireProviders
    )
    guard selection.hasAnySelected else {
      throw ProviderError.invalidRequest("Select at least one category to restore.")
    }

    let extracted = try await BYOKBackupArchiveIO.extractArchiveForImport(
      at: sourceURL,
      selection: selection,
      onProgress: onProgress
    )
    defer { try? FileManager.default.removeItem(at: extracted.tempDirectoryURL) }

    var warnings = extracted.decodeWarnings

    // Never wipe or mutate a category whose section failed to decode from `workspace.json`.
    var effectiveSelection = selection
    if extracted.failedCategories.contains(.providers) { effectiveSelection.includeProviders = false }
    if extracted.failedCategories.contains(.chats) { effectiveSelection.includeChats = false }
    if extracted.failedCategories.contains(.projects) { effectiveSelection.includeProjects = false }
    if extracted.failedCategories.contains(.library) { effectiveSelection.includeLibrary = false }
    if extracted.failedCategories.contains(.mcp) { effectiveSelection.includeMCP = false }
    if extracted.failedCategories.contains(.prompts) { effectiveSelection.includePrompts = false }
    if extracted.failedCategories.contains(.memory) { effectiveSelection.includeMemory = false }

    // Stream extracted blob files into the blob store one at a time before mutating
    // persistent metadata so peak memory stays flat and failed commits only leave
    // sweepable orphan blobs. One unreadable/unwritable blob is skipped with a warning.
    let metadataByID = Dictionary(
      uniqueKeysWithValues: (extracted.workspace.blobRecords ?? []).map { ($0.id, $0) }
    )
    var restoredBlobIDs: Set<String> = []
    var failedWriteBlobCount = 0
    let sortedBlobIDs = extracted.extractedBlobURLs.keys.sorted()
    for (index, blobID) in sortedBlobIDs.enumerated() {
      guard let fileURL = extracted.extractedBlobURLs[blobID] else { continue }
      do {
        let bytes = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        guard !bytes.isEmpty else {
          failedWriteBlobCount += 1
          continue
        }
        let record = metadataByID[blobID]
        let blobMetadata = AttachmentBlobMetadata(
          filename: record?.filename ?? "file",
          mimeType: record?.mimeType ?? "application/octet-stream",
          byteCount: bytes.count,
          createdAt: record?.createdAt ?? extracted.manifest.exportedAt
        )
        try await blobs.writeIfAbsent(blobID, data: bytes, metadata: blobMetadata)
        restoredBlobIDs.insert(blobID)
      } catch {
        failedWriteBlobCount += 1
      }
      onProgress?(
        BYOKBackupProgress(
          stage: .restoringFiles,
          message: "Restoring files (\(index + 1) of \(sortedBlobIDs.count))…",
          completedUnits: index + 1,
          totalUnits: max(1, sortedBlobIDs.count + 2)
        )
      )
    }

    let availableBlobIDs = ((try? await blobs.storedIDs()) ?? []).union(restoredBlobIDs)

    var unavailableChatAttachmentCount = 0
    var unavailableProjectFileCount = 0
    var unavailableLibraryEntryCount = 0

    // Prepare conversation workspace respecting `effectiveSelection.includeAttachments` and
    // stripping any attachment whose blob was absent from both archive and local store.
    var preparedConversations = extracted.workspace.conversationWorkspace
    if effectiveSelection.includeChats, var conversationState = preparedConversations {
      for convIndex in conversationState.conversations.indices {
        for msgIndex in conversationState.conversations[convIndex].messages.indices {
          let message = conversationState.conversations[convIndex].messages[msgIndex]
          guard let attachments = message.attachments, !attachments.isEmpty else { continue }
          if !effectiveSelection.includeAttachments {
            conversationState.conversations[convIndex].messages[msgIndex].attachments = nil
            if message.role == .user,
              message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
              conversationState.conversations[convIndex].messages[msgIndex].content =
                ConversationStore.omittedAttachmentFallbackContent
            }
          } else {
            let kept = attachments.filter { availableBlobIDs.contains($0.id) }
            unavailableChatAttachmentCount += attachments.count - kept.count
            conversationState.conversations[convIndex].messages[msgIndex].attachments =
              kept.isEmpty ? nil : kept
            if kept.isEmpty,
              message.role == .user,
              message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
              conversationState.conversations[convIndex].messages[msgIndex].content =
                ConversationStore.missingAttachmentFallbackContent
            }
          }
        }
      }
      preparedConversations = conversationState
    }

    // Prepare project workspace respecting `effectiveSelection.includeAttachments` and
    // `effectiveSelection.includeChats`. Dangling conversation/project links and invalid
    // presets/files are sanitized best-effort inside `projectPortability.importWorkspace`.
    var preparedProjects = extracted.workspace.projectWorkspace
    if effectiveSelection.includeProjects, var projectState = preparedProjects {
      if !effectiveSelection.includeChats {
        projectState.conversationProjectIDs = [:]
      }
      for index in projectState.projects.indices {
        guard let files = projectState.projects[index].files, !files.isEmpty else { continue }
        if !effectiveSelection.includeAttachments {
          projectState.projects[index].files = nil
        } else {
          let kept = files.filter { availableBlobIDs.contains($0.id) }
          unavailableProjectFileCount += files.count - kept.count
          projectState.projects[index].files = kept.isEmpty ? nil : kept
        }
      }
      preparedProjects = projectState
    }

    if unavailableChatAttachmentCount > 0 {
      warnings.append(
        "\(unavailableChatAttachmentCount) unavailable \(unavailableChatAttachmentCount == 1 ? "attachment was" : "attachments were") omitted."
      )
    }
    if unavailableProjectFileCount > 0 {
      warnings.append(
        "\(unavailableProjectFileCount) unavailable project \(unavailableProjectFileCount == 1 ? "file was" : "files were") omitted."
      )
    }

    onProgress?(
      BYOKBackupProgress(
        stage: .restoringWorkspaces,
        message: "Restoring workspace data…",
        completedUnits: max(1, sortedBlobIDs.count + 1),
        totalUnits: max(1, sortedBlobIDs.count + 2)
      )
    )

    // Keep a self-contained Project snapshot whenever Projects or Conversations may change.
    let shouldMutateProjects = effectiveSelection.includeProjects && (
      preparedProjects != nil || strategy == .replaceExisting
    )
    let previousProjects = (shouldMutateProjects || effectiveSelection.includeChats)
      ? await projectPortability.exportWorkspace()
      : nil
    let shouldMutateMemory = effectiveSelection.includeMemory && memory != nil && (
      extracted.workspace.memoryWorkspace != nil || strategy == .replaceExisting
    )
    let previousMemory = shouldMutateMemory ? await memory?.snapshot() : nil

    let transaction: DataPortabilityImportTransaction
    do {
      transaction = try await base.beginSelectiveImport(
        providerWorkspace: extracted.workspace.providerWorkspace,
        conversationWorkspace: preparedConversations,
        mcpWorkspace: extracted.workspace.mcpWorkspace,
        preferences: extracted.workspace.preferences,
        strategy: strategy,
        selection: effectiveSelection,
        allowMetadataOnlyAttachments: true,
        bestEffort: true
      )
    } catch let rolledBack as DataPortabilityRolledBackImportError {
      if let previousProjects, !rolledBack.conversationIDMapping.isEmpty {
        do {
          _ = try await projectPortability.importWorkspace(
            previousProjects,
            strategy: .replaceExisting,
            conversationIDMapping: rolledBack.conversationIDMapping,
            bestEffort: true
          )
        } catch let projectRollbackError {
          throw ProviderError.importConflict(
            "Backup restore failed: \(rolledBack.localizedDescription) Project rollback also failed: \(projectRollbackError.localizedDescription)"
          )
        }
      }
      throw rolledBack
    }

    var restoredProjectCount = 0
    var restoredLibraryCount = 0
    var restoredMemoryCount = 0
    var projectWarnings: [String] = []

    do {
      if shouldMutateProjects {
        let projectResult = try await projectPortability.importWorkspace(
          preparedProjects,
          strategy: strategy,
          conversationIDMapping: transaction.conversationIDMapping,
          bestEffort: true
        )
        restoredProjectCount = projectResult.importedProjectCount
        projectWarnings = projectResult.warnings
      } else if effectiveSelection.includeChats, case .replaceExisting = strategy {
        // Conversations were replaced while Projects were kept: clear stale memberships.
        try await projects.reconcileConversationIDs(Set(transaction.conversationIDMapping.values))
      }

      if effectiveSelection.includeLibrary, let library {
        let allEntries = extracted.workspace.libraryEntries ?? []
        let entriesToRestore = allEntries.filter {
          availableBlobIDs.contains($0.id.rawValue)
        }
        unavailableLibraryEntryCount = allEntries.count - entriesToRestore.count
        try await library.restoreMetadataEntries(entriesToRestore, strategy: strategy)
        restoredLibraryCount = entriesToRestore.count
      }

      if shouldMutateMemory, let memory {
        restoredMemoryCount = try await memory.restoreFromBackup(
          extracted.workspace.memoryWorkspace,
          strategy: strategy
        )
      }
    } catch let importError {
      do {
        let rollbackMapping = try await base.rollbackImport(transaction)
        if let previousProjects {
          if rollbackMapping.isEmpty {
            try await projects.replaceStateForImport(previousProjects)
          } else {
            _ = try await projectPortability.importWorkspace(
              previousProjects,
              strategy: .replaceExisting,
              conversationIDMapping: rollbackMapping,
              bestEffort: true
            )
          }
        }
        if let previousMemory, let memory {
          try await memory.replaceStateForImport(previousMemory)
        }
      } catch let rollbackError {
        throw ProviderError.importConflict(
          "Backup restore failed: \(importError.localizedDescription) Rollback also failed: \(rollbackError.localizedDescription)"
        )
      }
      throw importError
    }

    if unavailableLibraryEntryCount > 0 {
      warnings.append(
        "\(unavailableLibraryEntryCount) unavailable Library \(unavailableLibraryEntryCount == 1 ? "file was" : "files were") skipped."
      )
    }
    let totalBlobIssues = extracted.skippedBlobIDs.count + failedWriteBlobCount
    if totalBlobIssues > 0
      && unavailableChatAttachmentCount == 0
      && unavailableProjectFileCount == 0
      && unavailableLibraryEntryCount == 0
    {
      warnings.append(
        "\(totalBlobIssues) unreadable or oversized backup \(totalBlobIssues == 1 ? "file was" : "files were") skipped."
      )
    }

    var summary = await base.commitImport(transaction)
    summary.projectCount = restoredProjectCount
    summary.libraryEntryCount = restoredLibraryCount
    summary.memoryItemCount = restoredMemoryCount
    summary.restoredAttachmentCount = effectiveSelection.includeAttachments
      ? restoredBlobIDs.subtracting(
        Set((extracted.workspace.libraryEntries ?? []).map { $0.id.rawValue })
      ).count
      : 0
    summary.warnings = warnings + summary.warnings + projectWarnings

    onProgress?(
      BYOKBackupProgress(
        stage: .finalizing,
        message: "Restore complete.",
        completedUnits: max(1, sortedBlobIDs.count + 2),
        totalUnits: max(1, sortedBlobIDs.count + 2)
      )
    )
    return summary
  }

  public func importProviderConfiguration(
    _ data: Data,
    strategy: ProviderImportStrategy
  ) async throws -> [ProviderAccountID] {
    try await base.importProviderConfiguration(data, strategy: strategy)
  }

  public func exportConversationMarkdown(
    conversationID: ConversationID,
    accountLabel: String? = nil
  ) async throws -> Data {
    try await base.exportConversationMarkdown(
      conversationID: conversationID,
      accountLabel: accountLabel
    )
  }
}
