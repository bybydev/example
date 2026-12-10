import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Full backup transactions")
struct DataPortabilityTransactionTests {
  @Test("Full .byokchat archive stores deduplicated blobs and round-trips all workspaces")
  func fullBackupIsSelfContained() async throws {
    let fixture = try await makePortabilityFixture()
    let account = try await installAccount(
      in: fixture,
      accountID: "portable-account",
      modelID: "portable-model"
    )

    let chatBytes = Data("chat attachment bytes".utf8)
    let attachment = ChatAttachment(
      id: "chat-file",
      kind: .file,
      filename: "chat.txt",
      mimeType: "text/plain",
      data: chatBytes
    )
    _ = try await createCompletedConversation(
      in: fixture,
      account: account,
      modelID: "portable-model",
      userText: "Chat with file",
      attachments: [attachment]
    )

    let projectBytes = Data("project reference bytes".utf8)
    _ = try await fixture.projects.createProject(
      name: "Portable Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "portable-model",
      instructions: "",
      files: [
        ProjectFile(
          id: "project-file",
          filename: "reference.txt",
          mimeType: "text/plain",
          data: projectBytes
        )
      ]
    )

    let libraryBytes = Data("library bytes".utf8)
    let libraryEntry = try await fixture.library.add(
      filename: "library.txt",
      mimeType: "text/plain",
      data: libraryBytes
    )

    let archiveURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: archiveURL) }
    let manifest = try await fixture.service.exportBackupArchive(
      to: archiveURL,
      metadata: BYOKBackupSourceMetadata(platform: .ios, appVersion: "1.5", buildVersion: "1"),
      defaultSystemPrompt: "Portable"
    )
    #expect(manifest.formatVersion == BYOKBackupManifest.currentFormatVersion)
    #expect(manifest.sourcePlatform == .ios)
    #expect(manifest.includesAttachments)
    #expect(manifest.blobCount == 3)
    #expect(manifest.availability.conversationCount == 1)
    #expect(manifest.availability.projectCount == 1)
    #expect(manifest.availability.libraryEntryCount == 1)

    let destination = try await makePortabilityFixture()
    let summary = try await destination.service.importBackupArchive(
      from: archiveURL,
      strategy: .replaceExisting
    )
    #expect(summary.conversationCount == 1)
    #expect(summary.projectCount == 1)
    #expect(summary.libraryEntryCount == 1)
    #expect(try await destination.blobs.loadData(attachment.id) == chatBytes)
    #expect(try await destination.blobs.loadData("project-file") == projectBytes)
    #expect(try await destination.blobs.loadData(libraryEntry.id.rawValue) == libraryBytes)
  }

  @Test("Project replace import preserves IDs and publishes in one save")
  func projectReplaceIsOneAtomicCommit() async throws {
    let persistence = CountingProjectPersistence()
    let workspace = ProjectWorkspaceStore(persistence: persistence)
    try await workspace.load()
    let portability = ProjectPortabilityService(workspace: workspace)

    let first = ChatProject(id: "project-a", name: "A")
    let second = ChatProject(id: "project-b", name: "B")
    let imported = ProjectWorkspaceState(
      projects: [first, second],
      conversationProjectIDs: ["source-chat": first.id.rawValue]
    )
    await persistence.resetSaveCount()

    let mapping: [ConversationID: ConversationID] = ["source-chat": "local-chat"]
    let result = try await portability.importWorkspace(
      imported,
      strategy: .replaceExisting,
      conversationIDMapping: mapping
    )

    #expect(await persistence.saveCount() == 1)
    #expect(result.projectIDMapping[first.id] == first.id)
    #expect(result.projectIDMapping[second.id] == second.id)
    #expect(Set(await workspace.allProjects().map(\.id)) == Set([first.id, second.id]))
    #expect(await workspace.projectID(for: "local-chat") == first.id)
  }

  @Test("Failed Project restore rolls back core data before credentials are cleaned")
  func projectFailureRollsBackCoreAndPreservesCredentials() async throws {
    let source = try await makePortabilityFixture()
    let sourceAccount = try await installAccount(
      in: source,
      accountID: "imported-account",
      modelID: "imported-model"
    )
    let sourceConversation = try await createCompletedConversation(
      in: source,
      account: sourceAccount,
      modelID: "imported-model",
      userText: "Imported conversation"
    )
    let importedProject = try await source.projects.createProject(
      name: "Imported Project",
      symbolName: "shippingbox.fill",
      accentID: "orange",
      accountID: sourceAccount.id,
      modelID: "imported-model",
      instructions: "Imported"
    )
    try await source.projects.assignConversation(sourceConversation, to: importedProject.id)
    let backupURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: backupURL) }
    _ = try await source.service.exportBackupArchive(to: backupURL, defaultSystemPrompt: "Imported prompt")

    let projectPersistence = OneShotFailureProjectPersistence()
    let destination = try await makePortabilityFixture(projectPersistence: projectPersistence)
    let existingAccount = try await installAccount(
      in: destination,
      accountID: "existing-account",
      modelID: "existing-model"
    )
    try await destination.accountManager.setCredential("keep-me", accountID: existingAccount.id)
    let existingConversation = try await createCompletedConversation(
      in: destination,
      account: existingAccount,
      modelID: "existing-model",
      userText: "Existing conversation"
    )
    let existingProject = try await destination.projects.createProject(
      name: "Existing Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: existingAccount.id,
      modelID: "existing-model",
      instructions: "Existing"
    )
    try await destination.projects.assignConversation(existingConversation, to: existingProject.id)

    await projectPersistence.failNextSave()
    var failed = false
    do {
      _ = try await destination.service.importBackupArchive(
        from: backupURL,
        strategy: .replaceExisting
      )
    } catch {
      failed = true
    }
    #expect(failed)

    let accounts = await destination.providers.allAccounts()
    #expect(accounts.map(\.id) == [existingAccount.id])
    #expect(try await destination.accountManager.hasCredential(accountID: existingAccount.id))

    let restoredConversation = try #require(await destination.conversations.allConversations().first)
    #expect(restoredConversation.messages.first(where: { $0.role == .user })?.content == "Existing conversation")
    let restoredProject = try #require(await destination.projects.allProjects().first)
    #expect(restoredProject.id == existingProject.id)
    #expect(restoredProject.name == "Existing Project")
    #expect(await destination.projects.projectID(for: restoredConversation.id) == existingProject.id)
  }

  @Test("Failed Library restore rolls back already-committed Project and core workspaces")
  func libraryFailureRollsBackCoreAndProjects() async throws {
    let source = try await makePortabilityFixture()
    let sourceAccount = try await installAccount(
      in: source,
      accountID: "library-import-account",
      modelID: "library-import-model"
    )
    let sourceConversation = try await createCompletedConversation(
      in: source,
      account: sourceAccount,
      modelID: "library-import-model",
      userText: "Imported library conversation"
    )
    let sourceProject = try await source.projects.createProject(
      name: "Imported Library Project",
      symbolName: "folder.fill",
      accentID: "orange",
      accountID: sourceAccount.id,
      modelID: "library-import-model",
      instructions: "Imported"
    )
    try await source.projects.assignConversation(sourceConversation, to: sourceProject.id)
    _ = try await source.library.add(
      filename: "imported.txt",
      mimeType: "text/plain",
      data: Data("imported library".utf8)
    )
    let backupURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: backupURL) }
    _ = try await source.service.exportBackupArchive(to: backupURL, defaultSystemPrompt: "")

    let libraryPersistence = OneShotFailureLibraryPersistence()
    let destination = try await makePortabilityFixture(libraryPersistence: libraryPersistence)
    let existingAccount = try await installAccount(
      in: destination,
      accountID: "library-existing-account",
      modelID: "library-existing-model"
    )
    try await destination.accountManager.setCredential("keep-library-key", accountID: existingAccount.id)
    let existingConversation = try await createCompletedConversation(
      in: destination,
      account: existingAccount,
      modelID: "library-existing-model",
      userText: "Existing library conversation"
    )
    let existingProject = try await destination.projects.createProject(
      name: "Existing Library Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: existingAccount.id,
      modelID: "library-existing-model",
      instructions: "Existing"
    )
    try await destination.projects.assignConversation(existingConversation, to: existingProject.id)

    await libraryPersistence.failNextSave()
    var failed = false
    do {
      _ = try await destination.service.importBackupArchive(
        from: backupURL,
        strategy: .replaceExisting
      )
    } catch {
      failed = true
    }
    #expect(failed)

    #expect(await destination.providers.allAccounts().map(\.id) == [existingAccount.id])
    #expect(try await destination.accountManager.hasCredential(accountID: existingAccount.id))
    #expect(await destination.library.entries().isEmpty)

    let restoredConversation = try #require(await destination.conversations.allConversations().first)
    #expect(
      restoredConversation.messages.first(where: { $0.role == .user })?.content
        == "Existing library conversation"
    )
    let restoredProject = try #require(await destination.projects.allProjects().first)
    #expect(restoredProject.id == existingProject.id)
    #expect(restoredProject.name == "Existing Library Project")
    #expect(await destination.projects.projectID(for: restoredConversation.id) == existingProject.id)
  }

  @Test("Merge uses one authoritative conversation mapping for MCP and Projects")
  func mergeSharesConversationMappingAcrossWorkspaces() async throws {
    let source = try await makePortabilityFixture()
    let sourceAccount = try await installAccount(
      in: source,
      accountID: "shared-account",
      modelID: "shared-model"
    )
    let sourceConversation = try await createCompletedConversation(
      in: source,
      account: sourceAccount,
      modelID: "shared-model",
      userText: "Equivalent conversation"
    )
    let sourceProject = try await source.projects.createProject(
      name: "Mapped Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: sourceAccount.id,
      modelID: "shared-model",
      instructions: ""
    )
    try await source.projects.assignConversation(sourceConversation, to: sourceProject.id)

    let server = MCPRemoteServer(
      id: "mapping-server",
      name: "Mapping Server",
      endpoint: URL(string: "https://mapping.example.com/mcp")!
    )
    try await source.mcp.upsertServer(server)
    try await source.mcp.setChatServerEnabled(
      true,
      serverID: server.id,
      conversationID: sourceConversation
    )
    let backupURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: backupURL) }
    _ = try await source.service.exportBackupArchive(to: backupURL, defaultSystemPrompt: "")

    let destination = try await makePortabilityFixture()
    let destinationAccount = try await installAccount(
      in: destination,
      accountID: "shared-account",
      modelID: "shared-model"
    )
    let first = try await createCompletedConversation(
      in: destination,
      account: destinationAccount,
      modelID: "shared-model",
      userText: "Equivalent conversation"
    )
    let second = try await createCompletedConversation(
      in: destination,
      account: destinationAccount,
      modelID: "shared-model",
      userText: "Equivalent conversation"
    )

    _ = try await destination.service.importBackupArchive(from: backupURL, strategy: .keepExisting)

    var mcpMappedConversation: ConversationID?
    for id in [first, second] {
      let config = await destination.mcp.chatConfiguration(for: id)
      if config.enabledServerIDs.contains(server.id) {
        mcpMappedConversation = id
      }
    }
    let mappedConversation = try #require(mcpMappedConversation)
    #expect(await destination.projects.projectID(for: mappedConversation) != nil)
  }

  @Test("Global prompt preset policy validates, sanitizes, and merges")
  func globalPromptPresetPolicyValidationAndMerge() throws {
    let first = ProjectPromptPreset(id: "p1", name: "  Summarize  ", prompt: "  TL;DR this.  ")
    let afterFirst = try GlobalPromptPresetPolicy.validateUpsert(first, into: [])
    #expect(afterFirst == [ProjectPromptPreset(id: "p1", name: "Summarize", prompt: "TL;DR this.")])

    #expect(throws: GlobalPromptPresetError.emptyName) {
      _ = try GlobalPromptPresetPolicy.validateUpsert(
        ProjectPromptPreset(id: "p2", name: "   ", prompt: "Body"),
        into: afterFirst
      )
    }

    #expect(throws: GlobalPromptPresetError.emptyPrompt) {
      _ = try GlobalPromptPresetPolicy.validateUpsert(
        ProjectPromptPreset(id: "p2", name: "Valid", prompt: " \n "),
        into: afterFirst
      )
    }

    #expect(throws: GlobalPromptPresetError.duplicateName) {
      _ = try GlobalPromptPresetPolicy.validateUpsert(
        ProjectPromptPreset(id: "p2", name: "summarize", prompt: "Another body"),
        into: afterFirst
      )
    }

    // Editing the same ID with the same name is allowed.
    let edited = try GlobalPromptPresetPolicy.validateUpsert(
      ProjectPromptPreset(id: "p1", name: "Summarize", prompt: "Updated body"),
      into: afterFirst
    )
    #expect(edited == [ProjectPromptPreset(id: "p1", name: "Summarize", prompt: "Updated body")])

    let longName = String(repeating: "a", count: GlobalPromptPresetPolicy.maxNameLength + 1)
    #expect(throws: GlobalPromptPresetError.nameTooLong) {
      _ = try GlobalPromptPresetPolicy.validateUpsert(
        ProjectPromptPreset(id: "p3", name: longName, prompt: "Body"),
        into: edited
      )
    }

    let existing = [
      ProjectPromptPreset(id: "a", name: "Explain", prompt: "Local explain"),
      ProjectPromptPreset(id: "b", name: "Refactor", prompt: "Local refactor"),
    ]
    let imported = [
      ProjectPromptPreset(id: "a", name: "Renamed", prompt: "Same ID skipped"),
      ProjectPromptPreset(id: "c", name: "refactor", prompt: "Same name skipped"),
      ProjectPromptPreset(id: "d", name: "Review", prompt: "Imported review"),
    ]

    let mergedKeep = GlobalPromptPresetPolicy.merged(
      existing: existing,
      imported: imported,
      strategy: .keepExisting
    )
    #expect(mergedKeep.map(\.name) == ["Explain", "Refactor", "Review"])

    let mergedReplace = GlobalPromptPresetPolicy.merged(
      existing: existing,
      imported: imported,
      strategy: .replaceExisting
    )
    #expect(mergedReplace.map(\.name) == ["Renamed", "refactor", "Review"])
  }

  @Test("Full .byokchat archive round-trips global prompt presets and supports selective restore")
  func fullBackupRoundTripsGlobalPromptPresets() async throws {
    let source = try await makePortabilityFixture()
    let prompts = [
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Summarize in 3 bullets."),
      ProjectPromptPreset(id: "g2", name: "Critique", prompt: "Find edge cases and risks."),
    ]
    let backupURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: backupURL) }
    _ = try await source.service.exportBackupArchive(
      to: backupURL,
      defaultSystemPrompt: "Be concise.",
      globalPromptPresets: prompts
    )

    let destination = try await makePortabilityFixture()
    let summary = try await destination.service.importBackupArchive(
      from: backupURL,
      strategy: .replaceExisting
    )
    #expect(summary.defaultSystemPrompt == "Be concise.")
    #expect(summary.globalPromptPresets == prompts)
    #expect(summary.restoredPrompts)

    let defaultOnlyURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: defaultOnlyURL) }
    _ = try await source.service.exportBackupArchive(
      to: defaultOnlyURL,
      defaultSystemPrompt: "Default Only"
    )
    let defaultOnlySummary = try await destination.service.importBackupArchive(
      from: defaultOnlyURL,
      strategy: .keepExisting
    )
    #expect(defaultOnlySummary.defaultSystemPrompt == "Default Only")
    #expect(defaultOnlySummary.globalPromptPresets.isEmpty)
  }

  @Test("Global prompt preset shared helpers persist, merge drafts, summarize length, and group picker results")
  func globalPromptPresetSharedHelpers() throws {
    let suiteName = "byokchat.tests.globalPromptHelpers.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let saved = [
      ProjectPromptPreset(id: "g1", name: "  Summarize  ", prompt: "  Summarize clearly.  "),
      ProjectPromptPreset(id: "g2", name: "summarize", prompt: "Duplicate name dropped"),
      ProjectPromptPreset(id: "g3", name: "Critique", prompt: "Find edge cases."),
    ]
    GlobalPromptPresetPolicy.save(saved, to: defaults)
    let loaded = GlobalPromptPresetPolicy.load(from: defaults)
    #expect(loaded == [
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Summarize clearly."),
      ProjectPromptPreset(id: "g3", name: "Critique", prompt: "Find edge cases."),
    ])

    GlobalPromptPresetPolicy.save([], to: defaults)
    #expect(defaults.data(forKey: GlobalPromptPresetPolicy.userDefaultsKey) == nil)
    #expect(GlobalPromptPresetPolicy.load(from: defaults).isEmpty)

    #expect(GlobalPromptPresetPolicy.mergedDraftText(current: "", presetPrompt: "  Hello  ") == "Hello")
    #expect(GlobalPromptPresetPolicy.mergedDraftText(current: "   ", presetPrompt: "Hello") == "Hello")
    #expect(GlobalPromptPresetPolicy.mergedDraftText(current: "Existing", presetPrompt: "More") == "Existing\n\nMore")
    #expect(GlobalPromptPresetPolicy.mergedDraftText(current: "Existing", presetPrompt: "   ") == nil)

    #expect(GlobalPromptPresetPolicy.lengthSummary(for: "a") == "1 char")
    #expect(GlobalPromptPresetPolicy.lengthSummary(for: "hello") == "5 chars")
    #expect(GlobalPromptPresetPolicy.lengthSummary(for: String(repeating: "x", count: 40)) == "40 chars · ~10 tokens")

    let activeProject = ChatProject(
      id: ProjectID(rawValue: "proj-active"),
      name: "Active",
      promptPresets: [ProjectPromptPreset(id: "p1", name: "Debug", prompt: "Debug this crash.")]
    )
    let otherProject = ChatProject(
      id: ProjectID(rawValue: "proj-other"),
      name: "Other",
      promptPresets: [ProjectPromptPreset(id: "p2", name: "Translate", prompt: "Translate to Spanish.")]
    )
    let emptyProject = ChatProject(
      id: ProjectID(rawValue: "proj-empty"),
      name: "Empty",
      promptPresets: []
    )
    let globalPrompts = [
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Summarize key points."),
      ProjectPromptPreset(id: "g2", name: "Polish", prompt: "Polish tone and debug phrasing."),
    ]

    let allGroups = GlobalPromptPresetPolicy.pickerGroups(
      activeProject: activeProject,
      allProjects: [otherProject, activeProject, emptyProject],
      globalPrompts: globalPrompts
    )
    #expect(allGroups.map(\.id) == ["project:proj-active", "global", "project:proj-other"])

    let filtered = GlobalPromptPresetPolicy.pickerGroups(
      activeProject: activeProject,
      allProjects: [otherProject, activeProject, emptyProject],
      globalPrompts: globalPrompts,
      query: "debug"
    )
    #expect(filtered.map(\.id) == ["project:proj-active", "global"])
    #expect(filtered[0].presets.map(\.id) == ["p1"])
    #expect(filtered[1].presets.map(\.id) == ["g2"])
  }

  @Test("Backup policy helpers format .byokchat filenames, merge default prompts, and summarize cleanup warnings")
  func backupPolicyHelpers() async throws {
    let filename = BYOKBackupPolicy.suggestedFilename(for: Date(timeIntervalSince1970: 1_700_000_000))
    #expect(filename.hasPrefix("BYOKchat-backup-"))
    #expect(filename.hasSuffix(".byokchat"))

    #expect(
      BYOKBackupPolicy.mergedDefaultSystemPrompt(
        existing: "Local",
        imported: "  Imported  ",
        strategy: .keepExisting
      ) == "Local"
    )
    #expect(
      BYOKBackupPolicy.mergedDefaultSystemPrompt(
        existing: "   ",
        imported: "  Imported  ",
        strategy: .keepExisting
      ) == "Imported"
    )
    #expect(
      BYOKBackupPolicy.mergedDefaultSystemPrompt(
        existing: "Local",
        imported: "  Imported  ",
        strategy: .replaceExisting
      ) == "Imported"
    )

    #expect(
      BYOKBackupPolicy.credentialCleanupWarningMessage(providerFailures: [], mcpFailures: []) == nil
    )
    let warning = try #require(
      BYOKBackupPolicy.credentialCleanupWarningMessage(
        providerFailures: [ProviderAccountID(rawValue: "acct-1")],
        mcpFailures: [MCPServerID(rawValue: "mcp-1")]
      )
    )
    #expect(warning.contains("mcp-1"))

    let tempURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-backup-policy-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: tempURL) }
    let payload = Data("{\"ok\":true}".utf8)
    try payload.write(to: tempURL, options: .atomic)
    #expect(try await BYOKBackupPolicy.readSecurityScopedData(from: tempURL) == payload)
  }

  @Test("Library backup restore clears tombstones for restored entries")
  func libraryRestoreClearsTombstones() async throws {
    let persistence = InMemoryLibraryWorkspacePersistence()
    let fixture = try await makePortabilityFixture(libraryPersistence: persistence)
    let entry = try await fixture.library.add(
      filename: "notes.txt",
      mimeType: "text/plain",
      data: Data("library content".utf8)
    )
    let backupURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: backupURL) }
    _ = try await fixture.service.exportBackupArchive(to: backupURL, defaultSystemPrompt: "")

    try await fixture.library.deleteEntries([entry.id])
    let afterDeleteData = try #require(await persistence.loadData())
    let afterDeleteState = try JSONDecoder.provider.decode(
      LibraryWorkspaceState.self,
      from: afterDeleteData
    )
    #expect(afterDeleteState.tombstones[entry.id.rawValue] != nil)

    _ = try await fixture.service.importBackupArchive(
      from: backupURL,
      strategy: .replaceExisting
    )
    let afterRestoreData = try #require(await persistence.loadData())
    let afterRestoreState = try JSONDecoder.provider.decode(
      LibraryWorkspaceState.self,
      from: afterRestoreData
    )
    #expect(afterRestoreState.entries.map(\.id) == [entry.id])
    #expect(afterRestoreState.tombstones[entry.id.rawValue] == nil)
  }

  @Test("Selective export without attachments disables attachments on inspect and selective restore leaves unselected categories untouched")
  func selectiveExportAndImportRespectToggles() async throws {
    let source = try await makePortabilityFixture()
    let account = try await installAccount(
      in: source,
      accountID: "selective-account",
      modelID: "selective-model"
    )
    let chatAttachment = ChatAttachment(
      id: "selective-att",
      kind: .file,
      filename: "spec.txt",
      mimeType: "text/plain",
      data: Data("attachment bytes".utf8)
    )
    _ = try await createCompletedConversation(
      in: source,
      account: account,
      modelID: "selective-model",
      userText: "",
      attachments: [chatAttachment]
    )
    _ = try await source.library.add(
      filename: "lib.txt",
      mimeType: "text/plain",
      data: Data("library bytes".utf8)
    )

    let noAttachURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: noAttachURL) }
    let preview = await source.service.inspectExportPreview(
      defaultSystemPrompt: "Exported Prompt",
      globalPromptPresets: [ProjectPromptPreset(id: "g1", name: "Short", prompt: "Be short.")]
    )
    #expect(preview.availability.isAvailable(.attachments))
    #expect(preview.availability.isAvailable(.library))

    var exportSelection = BYOKBackupSelection.allAvailable(for: preview.availability)
    exportSelection.includeAttachments = false
    exportSelection.includeLibrary = false
    let manifest = try await source.service.exportBackupArchive(
      to: noAttachURL,
      selection: exportSelection,
      defaultSystemPrompt: "Exported Prompt",
      globalPromptPresets: [ProjectPromptPreset(id: "g1", name: "Short", prompt: "Be short.")]
    )
    #expect(!manifest.includesAttachments)
    #expect(!manifest.availability.isAvailable(.attachments))
    #expect(!manifest.availability.isAvailable(.library))
    #expect(manifest.availability.isAvailable(.chats))
    #expect(manifest.availability.isAvailable(.prompts))

    let destination = try await makePortabilityFixture()
    let localAccount = try await installAccount(
      in: destination,
      accountID: "local-account",
      modelID: "local-model"
    )
    _ = try await createCompletedConversation(
      in: destination,
      account: localAccount,
      modelID: "local-model",
      userText: "Keep my local chat"
    )

    // Restore ONLY prompts with Replace: local chats and connections stay untouched.
    let promptsOnlySelection = BYOKBackupSelection(
      includeProviders: false,
      includeChats: false,
      includeAttachments: false,
      includeProjects: false,
      includeLibrary: false,
      includeMCP: false,
      includePrompts: true
    )
    let promptsSummary = try await destination.service.importBackupArchive(
      from: noAttachURL,
      strategy: .replaceExisting,
      selection: promptsOnlySelection
    )
    #expect(promptsSummary.restoredPrompts)
    #expect(promptsSummary.defaultSystemPrompt == "Exported Prompt")
    #expect(promptsSummary.conversationCount == 0)
    #expect(await destination.providers.allAccounts().map(\.id) == [localAccount.id])
    #expect(await destination.conversations.allConversations().count == 1)

    // Restoring chats from the no-attachment archive succeeds using omitted fallback text.
    let fullSummary = try await destination.service.importBackupArchive(
      from: noAttachURL,
      strategy: .replaceExisting
    )
    #expect(fullSummary.conversationCount == 1)
    let restoredChat = try #require(await destination.conversations.allConversations().first)
    #expect(restoredChat.messages[0].content == ConversationStore.omittedAttachmentFallbackContent)
    #expect(restoredChat.messages[0].attachments == nil)
  }

  @Test("Corrupt non-archive file is rejected cleanly on inspection")
  func corruptArchiveRejectedOnInspect() async throws {
    let fixture = try await makePortabilityFixture()
    let badURL = makeTempBackupURL()
    defer { try? FileManager.default.removeItem(at: badURL) }
    try Data("not a zip archive".utf8).write(to: badURL, options: .atomic)

    var failed = false
    do {
      _ = try await fixture.service.inspectBackupArchive(at: badURL)
    } catch {
      failed = true
    }
    #expect(failed)
  }
}

private func makeTempBackupURL() -> URL {
  FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-test-\(UUID().uuidString).\(BYOKBackupPolicy.fileExtension)")
}

private struct PortabilityFixture {
  let providers: ProviderWorkspaceStore
  let conversations: ConversationStore
  let projects: ProjectWorkspaceStore
  let library: LibraryStore
  let mcp: MCPWorkspaceStore
  let blobs: InMemoryAttachmentBlobStore
  let accountManager: ProviderAccountManager
  let credentialVault: InMemoryCredentialVault
  let service: ProjectAwareDataPortabilityService
}

private func makePortabilityFixture(
  projectPersistence: any ProjectWorkspacePersistence = InMemoryProjectWorkspacePersistence(),
  libraryPersistence: any LibraryWorkspacePersistence = InMemoryLibraryWorkspacePersistence()
) async throws -> PortabilityFixture {
  let blobs = InMemoryAttachmentBlobStore()

  let providers = ProviderWorkspaceStore(persistence: InMemoryProviderWorkspacePersistence())
  try await providers.load()

  let conversations = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: blobs
  )
  try await conversations.load()

  let projects = ProjectWorkspaceStore(persistence: projectPersistence, blobs: blobs)
  try await projects.load()

  let library = LibraryStore(persistence: libraryPersistence, blobs: blobs)
  try await library.load()

  let mcp = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  try await mcp.load()

  let credentialVault = InMemoryCredentialVault()
  let accountManager = ProviderAccountManager(
    registry: try ProviderRegistry.builtIn(),
    workspace: providers,
    vault: credentialVault
  )
  let base = DataPortabilityService(
    providers: providers,
    conversations: conversations,
    accounts: accountManager,
    mcp: mcp,
    mcpCredentials: InMemoryMCPCredentialVault()
  )
  let service = ProjectAwareDataPortabilityService(
    base: base,
    projects: projects,
    conversations: conversations,
    library: library,
    blobs: blobs
  )

  return PortabilityFixture(
    providers: providers,
    conversations: conversations,
    projects: projects,
    library: library,
    mcp: mcp,
    blobs: blobs,
    accountManager: accountManager,
    credentialVault: credentialVault,
    service: service
  )
}

private func installAccount(
  in fixture: PortabilityFixture,
  accountID: ProviderAccountID,
  modelID: ModelID
) async throws -> ProviderAccount {
  let account = ProviderAccount(
    kind: ProviderKind(providerID: "deepseek"),
    id: accountID,
    providerID: "deepseek",
    label: accountID.rawValue,
    defaultModelID: modelID
  )
  try await fixture.providers.upsertAccount(account)
  try await fixture.providers.addManualModel(
    ProviderModel(
      providerID: account.providerID,
      id: modelID,
      displayName: modelID.rawValue
    ),
    for: account.id
  )
  return account
}

private func createCompletedConversation(
  in fixture: PortabilityFixture,
  account: ProviderAccount,
  modelID: ModelID,
  userText: String,
  attachments: [ChatAttachment] = []
) async throws -> ConversationID {
  let conversation = try await fixture.conversations.createConversation(
    providerID: account.providerID,
    accountID: account.id,
    modelID: modelID
  )
  let turn = try await fixture.conversations.beginTurn(
    conversationID: conversation.id,
    userText: userText,
    attachments: attachments
  )
  _ = try await fixture.conversations.completeMessage(
    conversationID: conversation.id,
    messageID: turn.assistantMessage.id,
    response: ProviderResponse(
      text: "Response",
      providerID: account.providerID,
      accountID: account.id,
      modelID: modelID
    )
  )
  return conversation.id
}

private enum PortabilityTransactionTestError: Error {
  case injectedSaveFailure
}

private actor CountingProjectPersistence: ProjectWorkspacePersistence {
  private var data: Data?
  private var saves = 0

  func loadData() -> Data? { data }

  func saveData(_ data: Data) {
    self.data = data
    saves += 1
  }

  func quarantineData() -> Bool {
    guard data != nil else { return false }
    data = nil
    return true
  }

  func resetSaveCount() {
    saves = 0
  }

  func saveCount() -> Int {
    saves
  }
}

private actor OneShotFailureProjectPersistence: ProjectWorkspacePersistence {
  private var data: Data?
  private var shouldFailNextSave = false

  func failNextSave() {
    shouldFailNextSave = true
  }

  func loadData() -> Data? { data }

  func saveData(_ data: Data) throws {
    if shouldFailNextSave {
      shouldFailNextSave = false
      throw PortabilityTransactionTestError.injectedSaveFailure
    }
    self.data = data
  }

  func quarantineData() -> Bool {
    guard data != nil else { return false }
    data = nil
    return true
  }
}

private actor OneShotFailureLibraryPersistence: LibraryWorkspacePersistence {
  private var data: Data?
  private var shouldFailNextSave = false

  func failNextSave() {
    shouldFailNextSave = true
  }

  func loadData() -> Data? { data }

  func saveData(_ data: Data) throws {
    if shouldFailNextSave {
      shouldFailNextSave = false
      throw PortabilityTransactionTestError.injectedSaveFailure
    }
    self.data = data
  }
}
