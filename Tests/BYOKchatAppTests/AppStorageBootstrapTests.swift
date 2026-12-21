import BYOKchatProviderCore
import Foundation
import Testing

@testable import BYOKchat

@Suite("App storage bootstrap")
struct AppStorageBootstrapTests {
  @Test("Schema-less provider workspace migrates to schema one")
  func migratesLegacyProviderWorkspace() throws {
    let input = try JSONSerialization.data(withJSONObject: [:])
    let output = try AppStorageBootstrap.migrateDataForTesting(
      input,
      kind: .providers,
      currentSchemaVersion: 1
    )
    let object = try #require(JSONSerialization.jsonObject(with: output) as? [String: Any])
    #expect((object["schemaVersion"] as? NSNumber)?.intValue == 1)
    #expect((object["accounts"] as? [Any])?.isEmpty == true)
    #expect((object["modelRecords"] as? [Any])?.isEmpty == true)
    #expect((object["customProviders"] as? [Any])?.isEmpty == true)
  }

  @Test("Current workspace is left byte-for-byte unchanged")
  func currentDataIsUnchanged() throws {
    let input = Data("{\"schemaVersion\":1,\"conversations\":[]}".utf8)
    let output = try AppStorageBootstrap.migrateDataForTesting(
      input,
      kind: .conversations,
      currentSchemaVersion: 1
    )
    #expect(output == input)
  }

  @Test("Newer workspace is rejected without migration")
  func rejectsNewerWorkspace() throws {
    let input = Data("{\"schemaVersion\":2,\"projects\":[],\"conversationProjectIDs\":{}}".utf8)
    do {
      _ = try AppStorageBootstrap.migrateDataForTesting(
        input,
        kind: .projects,
        currentSchemaVersion: 1
      )
      Issue.record("Expected newer schema to be rejected")
    } catch let error as AppStorageMigrationError {
      #expect(error == .newerVersion(store: "projects", stored: 2, supported: 1))
    }
  }

  @MainActor
  @Test("Cold relaunch via AppBootstrapController preserves memory, prompts, web access, workspaces, and recovery export")
  func coldRelaunchPreservesMemorySettingsAndWorkspaces() async throws {
    let parent = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-ios-relaunch-tests-\(UUID().uuidString)", isDirectory: true)
    let suiteName = "byok-ios-relaunch-tests-\(UUID().uuidString)"
    defer {
      try? FileManager.default.removeItem(at: parent)
      UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }

    let environment = BYOKStorageEnvironment(
      rootDirectory: parent.appendingPathComponent("Workspace", isDirectory: true),
      userDefaultsSuiteName: suiteName,
      credentialService: "tests.byok.ios.relaunch.credentials.\(UUID().uuidString)",
      mcpCredentialService: "tests.byok.ios.relaunch.mcp.\(UUID().uuidString)",
      telemetryDirectory: parent.appendingPathComponent("Telemetry", isDirectory: true)
    )

    var firstServices: BYOKCoreServices?
    let firstModel = AppModel(storageEnvironment: environment) { env, prefs in
      let services = try BYOKCoreServices(
        environment: env,
        credentialVault: InMemoryCredentialVault(),
        mcpCredentialVault: InMemoryMCPCredentialVault(),
        isWebSearchEnabled: { @MainActor [weak prefs] in
          prefs?.webSearchEnabled ?? true
        },
        isWebFetchEnabled: { @MainActor [weak prefs] in
          prefs?.webFetchEnabled ?? true
        }
      )
      firstServices = services
      return services
    }

    let firstBootstrap = AppBootstrapController()
    await firstBootstrap.start(model: firstModel)
    guard case .ready = firstBootstrap.state else {
      Issue.record("Expected first iOS launch to reach ready state")
      return
    }
    let services1 = try #require(firstServices)

    await firstModel.memory.setSavedMemoriesEnabled(true)
    await firstModel.memory.setReferencePastChatsEnabled(true)
    #expect(await firstModel.memory.addMemory("Lives in Ho Chi Minh City"))
    #expect(firstModel.memory.errorMessage == nil)

    firstModel.preferences.defaultSystemPrompt = "Be direct and concise."
    #expect(
      firstModel.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g-relaunch", name: "Audit", prompt: "List risks first.")
      ) == nil
    )
    firstModel.preferences.webSearchEnabled = false
    firstModel.preferences.webFetchEnabled = false

    let account = try await services1.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-relaunch",
      defaultModelID: "gpt-4o"
    )
    let conversation = try await services1.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o"
    )
    let turn = try await services1.conversationStore.beginTurn(
      conversationID: conversation.id,
      userText: "Persist across relaunch"
    )
    _ = try await services1.conversationStore.completeMessage(
      conversationID: conversation.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "Saved.",
        providerID: account.providerID,
        accountID: account.id,
        modelID: "gpt-4o"
      )
    )
    _ = try await services1.projectWorkspace.createProject(
      name: "Relaunch Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Keep notes crisp."
    )
    _ = try await services1.libraryStore.add(
      filename: "guide.txt",
      mimeType: "text/plain",
      data: Data("relaunch library".utf8)
    )
    let server = MCPRemoteServer(
      id: "relaunch-mcp",
      name: "Docs",
      endpoint: try #require(URL(string: "https://mcp.example.com/relaunch"))
    )
    try await services1.mcpRuntime.saveServer(server, credential: nil)

    // Cold relaunch with a brand-new AppModel + AppBootstrapController on the same storage.
    var secondServices: BYOKCoreServices?
    let secondModel = AppModel(storageEnvironment: environment) { env, prefs in
      let services = try BYOKCoreServices(
        environment: env,
        credentialVault: InMemoryCredentialVault(),
        mcpCredentialVault: InMemoryMCPCredentialVault(),
        isWebSearchEnabled: { @MainActor [weak prefs] in
          prefs?.webSearchEnabled ?? true
        },
        isWebFetchEnabled: { @MainActor [weak prefs] in
          prefs?.webFetchEnabled ?? true
        }
      )
      secondServices = services
      return services
    }

    let secondBootstrap = AppBootstrapController()
    await secondBootstrap.start(model: secondModel)
    guard case .ready = secondBootstrap.state else {
      Issue.record("Expected relaunched iOS app to reach ready state")
      return
    }
    let services2 = try #require(secondServices)

    #expect(secondModel.memory.settings.savedMemoriesEnabled == true)
    #expect(secondModel.memory.settings.referencePastChatsEnabled == true)
    #expect(secondModel.memory.items.map(\.content) == ["Lives in Ho Chi Minh City"])

    // Toggling after relaunch must not overwrite previously persisted memories.
    await secondModel.memory.setReferencePastChatsEnabled(false)
    #expect(secondModel.memory.settings.savedMemoriesEnabled == true)
    #expect(secondModel.memory.settings.referencePastChatsEnabled == false)
    #expect(secondModel.memory.items.map(\.content) == ["Lives in Ho Chi Minh City"])

    #expect(secondModel.preferences.defaultSystemPrompt == "Be direct and concise.")
    #expect(secondModel.preferences.globalPromptPresets.map(\.id) == ["g-relaunch"])
    #expect(secondModel.preferences.webSearchEnabled == false)
    #expect(secondModel.preferences.webFetchEnabled == false)
    #expect(secondModel.providers.accounts.map(\.label) == ["OpenAI"])
    #expect(secondModel.projects.projects.map(\.name) == ["Relaunch Project"])
    #expect(secondModel.library.entries.map(\.filename) == ["guide.txt"])
    #expect(secondModel.mcp.servers.map(\.id) == ["relaunch-mcp"])
    #expect(secondModel.chats.conversations.contains(where: { $0.id == conversation.id }))

    let toolNames = Set(
      await services2.builtInToolRuntime.availableTools(conversationID: conversation.id).map(\.name)
    )
    #expect(!toolNames.contains(BuiltInToolID.fetchURL.rawValue))
    #expect(toolNames.contains(BuiltInToolID.manageMemory.rawValue))
    #expect(toolNames.contains(BuiltInToolID.runJS.rawValue))

    let recovery = try await AppStorageBootstrap.makeRecoveryDocument(
      failure: AppBootstrapFailure(
        stage: .loadingChats,
        error: ProviderError.invalidRequest("recovery check")
      ),
      environment: environment
    )
    #expect(recovery.files[BYOKStorageLayout.memoryFileName] != nil)
  }
}

@Suite("Library view support")
struct LibraryViewSupportTests {
  @Test("Date grouper classifies future dates as Upcoming and never emits duplicate section titles")
  func dateGrouperUniqueSections() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 14))!
    let future = calendar.date(byAdding: .day, value: 3, to: now)!
    let today = calendar.date(byAdding: .hour, value: -2, to: now)!
    let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
    let fourDaysAgo = calendar.date(byAdding: .day, value: -4, to: now)!
    let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: now)!
    let older = calendar.date(byAdding: .day, value: -45, to: now)!

    func makeEntry(_ name: String, createdAt: Date) -> LibraryEntry {
      LibraryEntry(
        filename: name,
        kind: .file,
        mimeType: "text/plain",
        byteCount: 16,
        createdAt: createdAt
      )
    }

    let entries = [
      makeEntry("future.txt", createdAt: future),
      makeEntry("today.txt", createdAt: today),
      makeEntry("yesterday.txt", createdAt: yesterday),
      makeEntry("four-days.txt", createdAt: fourDaysAgo),
      makeEntry("older.txt", createdAt: older),
      // Deliberately out-of-order entry in the same bucket to verify title deduplication.
      makeEntry("six-days.txt", createdAt: sixDaysAgo),
    ]

    let sections = LibraryDateGrouper.sections(for: entries, now: now, calendar: calendar)
    let titles = sections.map(\.title)
    #expect(Set(titles).count == titles.count)
    #expect(titles.prefix(4) == ["Upcoming", "Today", "Yesterday", "Previous 7 Days"])
    #expect(sections[3].entries.map(\.filename) == ["four-days.txt", "six-days.txt"])
  }

  @Test("Temp file support sanitizes path separators and cleans up materialized directories")
  func tempFileSanitizationAndCleanup() throws {
    #expect(LibraryTempFileSupport.safeFilename("2026/04:report.pdf") == "2026-04-report.pdf")
    #expect(LibraryTempFileSupport.safeFilename(".") == "file")
    #expect(LibraryTempFileSupport.safeFilename("..") == "file")
    #expect(LibraryTempFileSupport.safeFilename("   ") == "file")
    #expect(LibraryTempFileSupport.safeFilename(".env") == "file.env")

    let payload = Data("report bytes".utf8)
    let materialized = try LibraryTempFileSupport.materializeTempFile(
      directoryPrefix: "LibrarySupportTests",
      filename: "nested/dir/report.pdf",
      data: payload
    )
    defer { LibraryTempFileSupport.cleanupDirectory(materialized.directory) }

    #expect(materialized.fileURL.lastPathComponent == "nested-dir-report.pdf")
    #expect(try Data(contentsOf: materialized.fileURL) == payload)

    LibraryTempFileSupport.cleanupDirectory(materialized.directory)
    #expect(!FileManager.default.fileExists(atPath: materialized.directory.path))
  }

  @Test("Photo import support preserves PNG and JPEG payloads without lossy re-encoding")
  func photoImportPreservesSupportedFormats() {
    let pngHeader = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x01])
    let png = LibraryImportSupport.preparedPhotoPayload(from: pngHeader)
    #expect(png?.mimeType == "image/png")
    #expect(png?.fileExtension == "png")
    #expect(png?.data == pngHeader)

    let jpegHeader = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])
    let jpeg = LibraryImportSupport.preparedPhotoPayload(from: jpegHeader)
    #expect(jpeg?.mimeType == "image/jpeg")
    #expect(jpeg?.fileExtension == "jpg")
    #expect(jpeg?.data == jpegHeader)
  }

  @Test("Batch error formatter deduplicates and summarizes overflow errors")
  func batchErrorFormatting() {
    let formatted = LibraryImportSupport.formattedBatchErrors([
      "Error A",
      "Error A",
      "Error B",
      "Error C",
      "Error D",
      "Error E",
    ])
    #expect(formatted == "Error A\nError B\nError C\nAnd 2 more errors.")
  }
}

@Suite("Project view support")
struct ProjectViewSupportTests {
  @Test("File detail shows token estimates only for text-like files")
  func projectFileDetailRespectsMIMEType() {
    let textFile = ProjectFile(
      filename: "notes.md",
      mimeType: "text/markdown",
      data: Data(repeating: 0x61, count: 400)
    )
    #expect(projectFileDetail(textFile).contains("tokens"))

    let jsonFile = ProjectFile(
      filename: "config.json",
      mimeType: "application/json",
      data: Data(repeating: 0x7b, count: 400)
    )
    #expect(projectFileDetail(jsonFile).contains("tokens"))

    let imageFile = ProjectFile(
      filename: "diagram.jpg",
      mimeType: "IMAGE/JPEG",
      data: Data(repeating: 0xFF, count: 40_000)
    )
    #expect(ProjectFileImportSupport.isImageMIMEType(imageFile.mimeType))
    #expect(!projectFileDetail(imageFile).contains("tokens"))

    let pdfFile = ProjectFile(
      filename: "manual.pdf",
      mimeType: "application/pdf",
      data: Data(repeating: 0x25, count: 40_000)
    )
    #expect(!projectFileDetail(pdfFile).contains("tokens"))
  }

  @Test("Project tools summary formats singular, plural, and combined counts")
  func toolsSummaryFormatting() {
    let preset1 = ProjectToolPreset(name: "P1", configuration: MCPChatToolConfiguration())
    let preset2 = ProjectToolPreset(name: "P2", configuration: MCPChatToolConfiguration())
    let oneServer = MCPChatToolConfiguration(enabledServerIDs: [MCPServerID(rawValue: "a")])
    let twoServers = MCPChatToolConfiguration(
      enabledServerIDs: [MCPServerID(rawValue: "a"), MCPServerID(rawValue: "b")]
    )

    #expect(projectToolsSummary(configuration: nil, toolPresets: []) == "None")
    #expect(projectToolsSummary(configuration: nil, toolPresets: [preset1]) == "1 preset")
    #expect(projectToolsSummary(configuration: nil, toolPresets: [preset1, preset2]) == "2 presets")
    #expect(projectToolsSummary(configuration: oneServer, toolPresets: []) == "1 server")
    #expect(projectToolsSummary(configuration: twoServers, toolPresets: [preset1]) == "2 servers · 1 preset")
  }

  @Test("Project file import rejects empty files and loads non-empty text files")
  func importFilesValidation() throws {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("ProjectImportTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let emptyURL = dir.appendingPathComponent("empty.txt")
    try Data().write(to: emptyURL)
    #expect(throws: ProjectWorkspaceError.emptyFile("empty.txt")) {
      _ = try ProjectFileImportSupport.importFiles(from: [emptyURL], existingCount: 0, existingBytes: 0)
    }

    let validURL = dir.appendingPathComponent("brief.txt")
    let content = Data("Project brief".utf8)
    try content.write(to: validURL)
    let imported = try ProjectFileImportSupport.importFiles(
      from: [validURL],
      existingCount: 0,
      existingBytes: 0
    )
    #expect(imported.count == 1)
    #expect(imported[0].filename == "brief.txt")
    #expect(imported[0].mimeType == "text/plain")
    #expect(imported[0].data == content)
  }
}

@Suite("MCP UI support")
struct MCPUISupportTests {
  @Test("Tool count label uses singular and plural grammar")
  func toolCountLabelFormatting() {
    #expect(mcpToolCountLabel(0) == "0 tools")
    #expect(mcpToolCountLabel(1) == "1 tool")
    #expect(mcpToolCountLabel(3) == "3 tools")
  }

  @Test("Additional header parser rejects case-insensitive duplicates")
  func parseHeadersRejectsCaseInsensitiveDuplicates() throws {
    let parsed = try MCPServerFormSupport.parseHeaders("X-Tenant: alpha\nX-Region: eu-west\n")
    #expect(parsed == ["X-Tenant": "alpha", "X-Region": "eu-west"])

    #expect(throws: MCPError.self) {
      _ = try MCPServerFormSupport.parseHeaders("X-Tenant: alpha\nx-tenant: beta")
    }
  }

  @Test("Elicitation form handles integer defaults, trimmed numbers, optional enums, and array enums")
  func elicitationFormValidationAndPayload() {
    let fields: [MCPElicitationField] = [
      MCPElicitationField(
        name: "count",
        kind: .integer,
        isRequired: true,
        defaultValue: .number(5.0)
      ),
      MCPElicitationField(
        name: "ratio",
        kind: .number,
        isRequired: true
      ),
      MCPElicitationField(
        name: "mode",
        kind: .string,
        isRequired: false,
        allowedValues: ["fast", "safe"]
      ),
      MCPElicitationField(
        name: "tags",
        kind: .stringArray,
        isRequired: true,
        allowedValues: ["ios", "mcp", "core"]
      ),
    ]

    let initial = MCPElicitationFormSupport.initialValues(for: fields)
    // Integer default 5.0 formats cleanly as "5" (not "5.0")
    #expect(initial.text["count"] == "5")
    // Optional enum starts unset ("") rather than forcing the first value
    #expect(initial.text["mode"] == "")

    var text = initial.text
    text["count"] = " -12 "
    text["ratio"] = " 3.5\n"
    text["tags"] = ", , "
    // Comma-only input for a required stringArray must not be submittable
    #expect(!MCPElicitationFormSupport.canSubmit(mode: .form, url: nil, fields: fields, textValues: text))

    // Disallowed value in stringArray must not be submittable
    text["tags"] = "ios, invalid"
    #expect(!MCPElicitationFormSupport.canSubmit(mode: .form, url: nil, fields: fields, textValues: text))

    text["tags"] = "ios, mcp"
    #expect(MCPElicitationFormSupport.canSubmit(mode: .form, url: nil, fields: fields, textValues: text))

    let payload = MCPElicitationFormSupport.responseContent(
      fields: fields,
      textValues: text,
      boolValues: initial.bools
    )
    #expect(payload["count"] == .number(-12))
    #expect(payload["ratio"] == .number(3.5))
    #expect(payload["mode"] == nil)
    #expect(payload["tags"] == .array([.string("ios"), .string("mcp")]))
  }
}

@Suite("Local analytics formatting")
struct LocalAnalyticsFormattingTests {
  @Test("Provider display names cover OpenAI, xAI, custom accounts, and deleted UUIDs")
  func providerDisplayNames() {
    let customUUID = "7f8b9c21-3d4e-4567-89ab-0123456789ab"
    let deletedUUID = "11111111-2222-3333-4444-555555555555"
    let customAccount = ProviderAccount(
      kind: .openAICompatible,
      id: "custom-1",
      providerID: ProviderID(rawValue: customUUID),
      label: "My vLLM Server"
    )

    #expect(usageDisplayName("openai") == "OpenAI")
    #expect(usageDisplayName("xai") == "xAI")
    #expect(usageDisplayName(customUUID, accounts: [customAccount]) == "My vLLM Server")
    #expect(usageDisplayName(deletedUUID, accounts: [customAccount]) == "Custom Provider")
  }

  @Test("Currency, token, duration, request count, and error labels handle boundary values")
  func formattingEdgeCases() {
    #expect(usageFormatUSD(0) == "$0.00")
    #expect(usageFormatUSD(Decimal(string: "0.000021")!) == "$0.000021")
    #expect(usageFormatUSD(Decimal(string: "0.0009999")!) == "$0.0010")
    #expect(usageFormatUSD(Decimal(string: "0.99999")!) == "$1.00")
    #expect(usageFormatUSD(Decimal(string: "12.5")!) == "$12.50")

    #expect(usageCompactTokens(999) == "999")
    #expect(usageCompactTokens(999_949) == "999.9K")
    #expect(usageCompactTokens(999_950) == "1.00M")

    #expect(usageDuration(999.4) == "999 ms")
    #expect(usageDuration(999.6) == "1.00 s")
    #expect(usageDuration(9_999.9) == "10.0 s")

    #expect(usageRequestCountLabel(0) == "0 requests")
    #expect(usageRequestCountLabel(1) == "1 request")
    #expect(usageRequestCountLabel(2) == "2 requests")

    #expect(usageCategoryTitle(.mcp) == "MCP")
    #expect(usageCategoryTitle(.provider) == "Provider")
    #expect(usageErrorTitle("provider_http") == "Provider HTTP")
    #expect(usageErrorTitle("invalid_base_url") == "Invalid Base URL")
    #expect(usageErrorTitle("unsupported_api_family") == "Unsupported API Family")
  }
}

@Suite("Sidebar helpers")
struct SidebarHelperTests {
  @Test("SidebarPinStore toggles, removes, prunes orphans, and clears cleanly")
  func pinStoreLifecycle() throws {
    let first = ConversationID(rawValue: "chat-1")
    let second = ConversationID(rawValue: "chat-2")
    let third = ConversationID(rawValue: "chat-3")

    var raw = SidebarPinStore.toggled(second, in: "")
    raw = SidebarPinStore.toggled(first, in: raw)
    #expect(SidebarPinStore.parse(raw) == [first.rawValue, second.rawValue])

    raw = SidebarPinStore.toggled(first, in: raw)
    #expect(SidebarPinStore.parse(raw) == [second.rawValue])

    raw = SidebarPinStore.toggled(third, in: raw)
    let pruned = SidebarPinStore.pruned(raw, keeping: [second])
    #expect(SidebarPinStore.parse(pruned) == [second.rawValue])

    let suiteName = "byokchat.tests.sidebarPins.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }

    defaults.set(raw, forKey: SidebarPinStore.storageKey)
    SidebarPinStore.prune(keeping: [third], in: defaults)
    #expect(defaults.string(forKey: SidebarPinStore.storageKey) == third.rawValue)

    SidebarPinStore.clear(in: defaults)
    #expect(defaults.string(forKey: SidebarPinStore.storageKey) == nil)
  }

  @Test("Sidebar search subtitles avoid duplicating titles on title matches")
  func searchSubtitleDeduplicatesTitleMatches() {
    let conversationID = ConversationID(rawValue: "chat-pricing")
    let titleMatch = ConversationSearchResult(
      conversationID: conversationID,
      messageID: nil,
      role: .title,
      title: "Pricing Comparison",
      snippet: "Pricing Comparison",
      updatedAt: .now
    )
    let summaryWithPreview = ChatConversation(
      id: conversationID,
      title: "Pricing Comparison",
      providerID: "openai",
      accountID: "acct-1",
      modelID: "gpt-4o",
      indexedMessageCount: 2,
      indexedLastMessagePreview: "The new tier lowers input token cost by 30%."
    )
    let summaryWithoutPreview = ChatConversation(
      id: conversationID,
      title: "Pricing Comparison",
      providerID: "openai",
      accountID: "acct-1",
      modelID: "gpt-4o"
    )

    #expect(
      ChatSidebarView.searchSubtitle(for: titleMatch, summary: summaryWithPreview)
        == "The new tier lowers input token cost by 30%."
    )
    #expect(ChatSidebarView.searchSubtitle(for: titleMatch, summary: summaryWithoutPreview) == nil)
    #expect(ChatSidebarView.searchSubtitle(for: titleMatch, summary: nil) == nil)

    let messageMatch = ConversationSearchResult(
      conversationID: conversationID,
      messageID: ChatMessageID(rawValue: "msg-1"),
      role: .assistant,
      title: "Pricing Comparison",
      snippet: "…lowers input token cost by 30%…",
      updatedAt: .now
    )
    #expect(
      ChatSidebarView.searchSubtitle(for: messageMatch, summary: summaryWithPreview)
        == "…lowers input token cost by 30%…"
    )
  }

  @Test("Sidebar conversation buckets keep all pinned chats and cap recent chats")
  func conversationBucketsCapsRecentAndPreservesAllPinned() {
    let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
    let conversations: [ChatConversation] = (0..<26).map { index in
      let timestamp = baseDate.addingTimeInterval(Double(index) * 60)
      return ChatConversation(
        id: ConversationID(rawValue: String(format: "chat-%02d", index)),
        title: "Chat \(index)",
        createdAt: timestamp,
        updatedAt: timestamp,
        providerID: "openai",
        accountID: "acct-1",
        modelID: "gpt-4o",
        indexedMessageCount: 2
      )
    }
    let pinnedRaw = SidebarPinStore.serialize(["chat-00", "chat-05", "chat-10"])

    let buckets = ChatSidebarView.conversationBuckets(
      from: conversations,
      pinnedRaw: pinnedRaw,
      recentLimit: 20
    )

    #expect(buckets.pinned.map(\.id.rawValue) == ["chat-10", "chat-05", "chat-00"])
    #expect(buckets.recent.count == 20)
    #expect(buckets.recent.first?.id.rawValue == "chat-25")
    #expect(buckets.recent.last?.id.rawValue == "chat-04")
    #expect(buckets.totalHistoryCount == 26)
    #expect(buckets.hiddenRecentCount == 3)
    #expect(buckets.hasMoreRecent)
  }

  @Test("Sidebar conversation buckets hide All Chats trigger when unpinned chats fit in the cap")
  func conversationBucketsHidesAllChatsWhenRecentWithinLimit() {
    let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
    let conversations: [ChatConversation] = (0..<22).map { index in
      let timestamp = baseDate.addingTimeInterval(Double(index) * 60)
      return ChatConversation(
        id: ConversationID(rawValue: String(format: "chat-%02d", index)),
        title: "Chat \(index)",
        createdAt: timestamp,
        updatedAt: timestamp,
        providerID: "openai",
        accountID: "acct-1",
        modelID: "gpt-4o",
        indexedMessageCount: 1
      )
    }
    let pinnedRaw = SidebarPinStore.serialize(["chat-00", "chat-01"])

    let buckets = ChatSidebarView.conversationBuckets(
      from: conversations,
      pinnedRaw: pinnedRaw,
      recentLimit: 20
    )

    #expect(buckets.pinned.count == 2)
    #expect(buckets.recent.count == 20)
    #expect(buckets.hiddenRecentCount == 0)
    #expect(!buckets.hasMoreRecent)
  }

  @Test("All Chats grouping splits pinned, relative recency, and monthly sections")
  func chatListGroupingBuildsPinnedRelativeAndMonthlySections() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let locale = Locale(identifier: "en_US")
    let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 15))!

    func makeChat(_ id: String, date: Date) -> ChatConversation {
      ChatConversation(
        id: ConversationID(rawValue: id),
        title: id,
        createdAt: date,
        updatedAt: date,
        providerID: "openai",
        accountID: "acct-1",
        modelID: "gpt-4o",
        indexedMessageCount: 2
      )
    }

    let pinnedOld = makeChat(
      "pinned-old",
      date: calendar.date(from: DateComponents(year: 2026, month: 8, day: 10, hour: 12))!
    )
    let todayChat = makeChat(
      "today",
      date: calendar.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 9))!
    )
    let yesterdayChat = makeChat(
      "yesterday",
      date: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 18))!
    )
    let weekChat = makeChat(
      "week",
      date: calendar.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 12))!
    )
    let monthChat = makeChat(
      "last30",
      date: calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
    )
    let octoberChat = makeChat(
      "october",
      date: calendar.date(from: DateComponents(year: 2026, month: 10, day: 12, hour: 12))!
    )
    let septemberChat = makeChat(
      "september",
      date: calendar.date(from: DateComponents(year: 2026, month: 9, day: 3, hour: 12))!
    )

    let sections = ChatListGrouping.sections(
      from: [septemberChat, todayChat, pinnedOld, monthChat, octoberChat, yesterdayChat, weekChat],
      pinnedRaw: SidebarPinStore.serialize(["pinned-old"]),
      now: now,
      calendar: calendar,
      locale: locale
    )

    #expect(
      sections.map(\.title) == [
        "Pinned",
        "Today",
        "Yesterday",
        "Previous 7 Days",
        "Previous 30 Days",
        "October 2026",
        "September 2026",
      ]
    )
    #expect(sections[0].isPinned)
    #expect(sections[0].conversations.map(\.id.rawValue) == ["pinned-old"])
    #expect(sections[1].conversations.map(\.id.rawValue) == ["today"])
    #expect(sections[2].conversations.map(\.id.rawValue) == ["yesterday"])
    #expect(sections[3].conversations.map(\.id.rawValue) == ["week"])
    #expect(sections[4].conversations.map(\.id.rawValue) == ["last30"])
    #expect(sections[5].conversations.map(\.id.rawValue) == ["october"])
    #expect(sections[6].conversations.map(\.id.rawValue) == ["september"])
  }

  @Test("Initial bottom settle keeps adjusting until geometry is pinned and height stabilizes")
  func initialBottomSettlePredicate() {
    #expect(
      ChatTimelineGeometry.shouldContinueBottomSettle(
        geometry: nil,
        previousContentHeight: 0,
        isNearBottom: true
      )
    )
    #expect(
      ChatTimelineGeometry.shouldContinueBottomSettle(
        geometry: ChatTimelineGeometry(
          contentHeight: 2_400,
          containerHeight: 700,
          needsBottomPin: true,
          isNearBottom: false
        ),
        previousContentHeight: 2_400,
        isNearBottom: true
      )
    )
    #expect(
      ChatTimelineGeometry.shouldContinueBottomSettle(
        geometry: ChatTimelineGeometry(
          contentHeight: 2_400,
          containerHeight: 700,
          needsBottomPin: false,
          isNearBottom: true
        ),
        previousContentHeight: 2_400,
        isNearBottom: false
      )
    )
    #expect(
      ChatTimelineGeometry.shouldContinueBottomSettle(
        geometry: ChatTimelineGeometry(
          contentHeight: 4_200,
          containerHeight: 700,
          needsBottomPin: false,
          isNearBottom: true
        ),
        previousContentHeight: 2_400,
        isNearBottom: true
      )
    )
    #expect(
      !ChatTimelineGeometry.shouldContinueBottomSettle(
        geometry: ChatTimelineGeometry(
          contentHeight: 4_200,
          containerHeight: 700,
          needsBottomPin: false,
          isNearBottom: true
        ),
        previousContentHeight: 4_200,
        isNearBottom: true
      )
    )
  }

  @Test("Message window policy slices the recent tail and includes search targets with context")
  func messageWindowPolicyVisibleRange() {
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 0, visibleCount: 30, targetMessageIndex: nil) == 0..<0)
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 12, visibleCount: 30, targetMessageIndex: nil) == 0..<12)
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 120, visibleCount: 30, targetMessageIndex: nil) == 90..<120)
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 120, visibleCount: 60, targetMessageIndex: nil) == 60..<120)
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 120, visibleCount: 30, targetMessageIndex: 40) == 25..<120)
    #expect(ChatMessageWindowPolicy.visibleRange(totalCount: 120, visibleCount: 30, targetMessageIndex: 5) == 0..<120)
  }

  @Test("Markdown parse cache reuses prepared content and respects LRU bounds")
  func markdownParseCacheCachesAndEvicts() {
    let cache = MarkdownParseCache(limit: 2, byteLimit: 1024)
    let first = cache.prepare(for: "# First\n\n| A | B |\n| :--- | ---: |\n| 1 | 2 |")
    let firstAgain = cache.cached(for: first.source)
    #expect(firstAgain === first)

    _ = cache.prepare(for: "Second message")
    _ = cache.prepare(for: "Third message")
    #expect(cache.cached(for: first.source) == nil)
    #expect(cache.cached(for: "Second message") != nil)
    #expect(cache.cached(for: "Third message") != nil)
  }

  @Test("Response image presence check detects URLs and data URIs without decoding payloads")
  func responseImagePresenceCheck() {
    #expect(!ResponseImageScanner.hasImageCandidates(in: "Plain markdown with [link](https://example.com)"))
    #expect(!ResponseImageScanner.hasImageCandidates(in: "```\n![ignored](https://example.com/a.png)\n```"))
    #expect(ResponseImageScanner.hasImageCandidates(in: "Here is ![chart](https://example.com/chart.png)"))
    #expect(ResponseImageScanner.hasImageCandidates(in: "Inline ![img](data:image/png;base64,AAAA)"))
    #expect(!ResponseImageScanner.hasImageCandidates(in: "Broken ![img](data:image/png;base64,)"))
  }

  @Test("Attachment thumbnail cache shares one key across inline and persisted states")
  func attachmentThumbnailCacheKeyIsUnified() {
    #expect(AsyncAttachmentThumbnail.cacheKey(for: "att-123") == "attachment::att-123")
  }

  @Test("Markdown image support validates URLs, decodes data URIs, and hashes cache keys")
  func markdownImageSupportValidationAndDecoding() throws {
    let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2dIAAAAASUVORK5CYII="
    let dataURL = try #require(URL(string: "data:image/png;base64,\(pngBase64)"))
    let decoded = try #require(MarkdownImageSupport.decodeDataURI(dataURL))
    #expect(!decoded.data.isEmpty)
    #expect(decoded.filename == "image.png")
    #expect(decoded.mimeType == "image/png")

    let httpURL = try #require(URL(string: "https://example.com/assets/diagram.webp"))
    #expect(MarkdownImageSupport.isSupportedURL(httpURL))
    #expect(MarkdownImageSupport.metadata(for: httpURL).filename == "diagram.webp")
    #expect(MarkdownImageSupport.metadata(for: httpURL).mimeType == "image/webp")

    let fileURL = URL(fileURLWithPath: "/etc/passwd")
    #expect(!MarkdownImageSupport.isSupportedURL(fileURL))

    let key = MarkdownImageSupport.cacheKey(for: dataURL)
    #expect(key.hasPrefix("mdimg::"))
    #expect(key.count < 40)
  }
}

private actor PartiallyFailingCredentialVault: CredentialVault {
  private var values: [String: String] = [:]
  private var failingAccountIDs: Set<ProviderAccountID> = []

  func failRemoval(for accountID: ProviderAccountID) {
    failingAccountIDs.insert(accountID)
  }

  func secret(accountID: ProviderAccountID, field: String) -> String? {
    values["\(accountID.rawValue):\(field)"]
  }

  func setSecret(_ value: String?, accountID: ProviderAccountID, field: String) {
    let key = "\(accountID.rawValue):\(field)"
    if let value, !value.isEmpty { values[key] = value } else { values.removeValue(forKey: key) }
  }

  func removeAll(accountID: ProviderAccountID) throws {
    if failingAccountIDs.contains(accountID) {
      throw ProviderError.invalidRequest("Simulated Keychain delete failure for \(accountID.rawValue).")
    }
    let prefix = "\(accountID.rawValue):"
    for key in values.keys where key.hasPrefix(prefix) {
      values.removeValue(forKey: key)
    }
  }
}

@MainActor
private final class CallbackFlag {
  var called = false
}

@MainActor
@Suite("Data management")
struct DataManagementModelTests {
  private struct TestHarness {
    let model: DataPortabilityModel
    let providerWorkspace: ProviderWorkspaceStore
    let accountManager: ProviderAccountManager
    let providersModel: ProviderManagementModel
    let conversationStore: ConversationStore
    let chatsModel: ChatManagementModel
    let projectWorkspace: ProjectWorkspaceStore
    let projectsModel: ProjectManagementModel
    let libraryStore: LibraryStore
    let libraryModel: LibraryManagementModel
    let mcpWorkspace: MCPWorkspaceStore
    let mcpVault: InMemoryMCPCredentialVault
    let mcpRuntime: MCPRemoteRuntime
    let mcpModel: MCPManagementModel
    let memoryStore: MemoryStore
    let memoryModel: MemoryManagementModel
    let preferences: AppPreferencesModel
    let defaults: UserDefaults
    let defaultsSuiteName: String
  }

  private func makeHarness(
    providerVault: any CredentialVault = InMemoryCredentialVault()
  ) async throws -> TestHarness {
    let registry = try ProviderRegistry.builtIn()
    let blobs = InMemoryAttachmentBlobStore()
    let providerWorkspace = ProviderWorkspaceStore(
      persistence: InMemoryProviderWorkspacePersistence()
    )
    let accountManager = ProviderAccountManager(
      registry: registry,
      workspace: providerWorkspace,
      vault: providerVault
    )
    let providerRuntime = ProviderRuntime(
      registry: registry,
      workspace: providerWorkspace,
      accounts: accountManager
    )
    let conversationStore = ConversationStore(
      persistence: InMemoryConversationWorkspacePersistence(),
      blobs: blobs
    )
    let projectWorkspace = ProjectWorkspaceStore(
      persistence: InMemoryProjectWorkspacePersistence(),
      blobs: blobs
    )
    let libraryStore = LibraryStore(
      persistence: InMemoryLibraryWorkspacePersistence(),
      blobs: blobs
    )
    let memoryStore = MemoryStore(
      persistence: InMemoryMemoryWorkspacePersistence()
    )
    let mcpWorkspace = MCPWorkspaceStore(
      persistence: InMemoryMCPWorkspacePersistence()
    )
    let mcpVault = InMemoryMCPCredentialVault()
    let mcpRuntime = MCPRemoteRuntime(workspace: mcpWorkspace, vault: mcpVault)
    let approvals = MCPToolApprovalCenter()
    let elicitations = MCPElicitationCenter()
    let toolRuntime = MCPConversationToolRuntime(
      localRuntime: ToolRuntime(),
      mcpRuntime: mcpRuntime,
      workspace: mcpWorkspace,
      projectWorkspace: projectWorkspace,
      approvals: approvals,
      elicitations: elicitations
    )
    let chatRuntime = ChatRuntime(
      providerRuntime: providerRuntime,
      providerWorkspace: providerWorkspace,
      conversations: conversationStore,
      toolRuntime: toolRuntime
    )
    let basePortability = DataPortabilityService(
      providers: providerWorkspace,
      conversations: conversationStore,
      accounts: accountManager,
      mcp: mcpWorkspace,
      mcpCredentials: mcpVault
    )
    let dataPortabilityService = ProjectAwareDataPortabilityService(
      base: basePortability,
      projects: projectWorkspace,
      conversations: conversationStore,
      library: libraryStore,
      blobs: blobs,
      memory: memoryStore
    )

    let suiteName = "byokchat.tests.dataManagement.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    let preferences = AppPreferencesModel(defaults: defaults)

    let providersModel = ProviderManagementModel(
      registry: registry,
      workspace: providerWorkspace,
      accountManager: accountManager,
      runtime: providerRuntime
    )
    let projectsModel = ProjectManagementModel(workspace: projectWorkspace)
    let libraryModel = LibraryManagementModel(store: libraryStore)
    let chatsModel = ChatManagementModel(
      providerWorkspace: providerWorkspace,
      conversations: conversationStore,
      runtime: chatRuntime,
      preferences: preferences,
      mcpWorkspace: mcpWorkspace,
      projectWorkspace: projectWorkspace,
      resolveDefaultAccountID: { [weak providersModel] in
        providersModel?.resolvedDefaultAccount?.id
      }
    )
    let mcpModel = MCPManagementModel(
      runtime: mcpRuntime,
      workspace: mcpWorkspace,
      projectWorkspace: projectWorkspace,
      approvals: approvals,
      elicitations: elicitations
    )
    let memoryModel = MemoryManagementModel(store: memoryStore)
    let model = DataPortabilityModel(
      service: dataPortabilityService,
      conversations: conversationStore,
      accountManager: accountManager,
      preferences: preferences,
      providersModel: providersModel,
      chatsModel: chatsModel,
      projectsModel: projectsModel,
      libraryModel: libraryModel,
      mcpModel: mcpModel,
      memoryModel: memoryModel
    )

    return TestHarness(
      model: model,
      providerWorkspace: providerWorkspace,
      accountManager: accountManager,
      providersModel: providersModel,
      conversationStore: conversationStore,
      chatsModel: chatsModel,
      projectWorkspace: projectWorkspace,
      projectsModel: projectsModel,
      libraryStore: libraryStore,
      libraryModel: libraryModel,
      mcpWorkspace: mcpWorkspace,
      mcpVault: mcpVault,
      mcpRuntime: mcpRuntime,
      mcpModel: mcpModel,
      memoryStore: memoryStore,
      memoryModel: memoryModel,
      preferences: preferences,
      defaults: defaults,
      defaultsSuiteName: suiteName
    )
  }

  @Test("Delete all conversations clears chats, pins, memberships, and MCP chat overrides while keeping configuration")
  func deleteAllConversationsCleansAllChatState() async throws {
    let harness = try await makeHarness()
    defer { harness.defaults.removePersistentDomain(forName: harness.defaultsSuiteName) }

    await harness.providersModel.load()
    await harness.projectsModel.load()
    await harness.mcpModel.load()
    await harness.chatsModel.load()

    let account = try await harness.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-test",
      defaultModelID: "gpt-4o"
    )
    let project = try await harness.projectWorkspace.createProject(
      name: "Research",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Stay brief."
    )
    let server = MCPRemoteServer(
      id: "mcp-1",
      name: "Docs",
      endpoint: try #require(URL(string: "https://mcp.example.com/mcp")),
      authentication: MCPAuthentication(kind: .bearer)
    )
    try await harness.mcpRuntime.saveServer(server, credential: "mcp-secret")

    let conversation = try await harness.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o"
    )
    try await harness.projectWorkspace.assignConversation(conversation.id, to: project.id)
    try await harness.mcpWorkspace.setChatServerEnabled(
      true,
      serverID: server.id,
      conversationID: conversation.id
    )
    harness.defaults.set(conversation.id.rawValue, forKey: SidebarPinStore.storageKey)

    await harness.providersModel.reloadFromStorage()
    await harness.projectsModel.reloadFromStorage()
    await harness.mcpModel.reloadFromStorage()
    await harness.chatsModel.reloadFromStorage()

    let orphanSweepFlag = CallbackFlag()
    harness.model.onConversationsDeleted = {
      orphanSweepFlag.called = true
    }

    await harness.model.deleteAllConversations()

    #expect(harness.model.errorMessage == nil)
    #expect(harness.model.statusMessage == "All conversations deleted.")
    #expect(harness.chatsModel.conversations.isEmpty)
    #expect(harness.defaults.string(forKey: SidebarPinStore.storageKey) == nil)
    #expect(harness.projectsModel.projects.count == 1)
    #expect(harness.projectsModel.projectID(for: conversation.id) == nil)
    #expect(await harness.mcpWorkspace.snapshot().chatConfigurations == nil)
    #expect(harness.mcpModel.chatConfigurations.isEmpty)
    #expect(harness.providersModel.accounts.count == 1)
    #expect(harness.mcpModel.servers.count == 1)
    #expect(orphanSweepFlag.called)
  }

  @Test("Delete all credentials removes provider and MCP secrets while keeping configurations")
  func deleteAllCredentialsRemovesBothVaults() async throws {
    let harness = try await makeHarness()
    defer { harness.defaults.removePersistentDomain(forName: harness.defaultsSuiteName) }

    await harness.providersModel.load()
    await harness.projectsModel.load()
    await harness.mcpModel.load()
    await harness.chatsModel.load()

    let account = try await harness.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-secret",
      defaultModelID: "gpt-4o"
    )
    let server = MCPRemoteServer(
      id: "mcp-1",
      name: "Docs",
      endpoint: try #require(URL(string: "https://mcp.example.com/mcp")),
      authentication: MCPAuthentication(kind: .bearer)
    )
    try await harness.mcpRuntime.saveServer(server, credential: "mcp-secret")

    await harness.providersModel.reloadFromStorage()
    await harness.mcpModel.reloadFromStorage()
    #expect(harness.providersModel.credentialAccountIDs.contains(account.id))
    #expect(harness.mcpModel.hasCredential(server.id))

    await harness.model.deleteAllCredentials()

    #expect(harness.model.errorMessage == nil)
    #expect(harness.model.statusMessage == "All credentials removed.")
    #expect(harness.providersModel.accounts.count == 1)
    #expect(harness.mcpModel.servers.count == 1)
    #expect(!harness.providersModel.credentialAccountIDs.contains(account.id))
    #expect(!harness.mcpModel.hasCredential(server.id))
    #expect(await harness.mcpVault.credential(serverID: server.id) == nil)
  }

  @Test("Partial credential deletion failure still wipes remaining credentials and reloads models")
  func deleteAllCredentialsPartialFailureStillCleansAndReloads() async throws {
    let vault = PartiallyFailingCredentialVault()
    let harness = try await makeHarness(providerVault: vault)
    defer { harness.defaults.removePersistentDomain(forName: harness.defaultsSuiteName) }

    await harness.providersModel.load()
    await harness.projectsModel.load()
    await harness.mcpModel.load()
    await harness.chatsModel.load()

    let healthyAccount = try await harness.accountManager.createAccount(
      kind: .openai,
      label: "Healthy",
      credential: "sk-healthy",
      defaultModelID: "gpt-4o"
    )
    let failingAccount = try await harness.accountManager.createAccount(
      kind: .anthropic,
      label: "Failing",
      credential: "sk-failing",
      defaultModelID: "claude-sonnet-4-5"
    )
    await vault.failRemoval(for: failingAccount.id)

    let server = MCPRemoteServer(
      id: "mcp-1",
      name: "Docs",
      endpoint: try #require(URL(string: "https://mcp.example.com/mcp")),
      authentication: MCPAuthentication(kind: .bearer)
    )
    try await harness.mcpRuntime.saveServer(server, credential: "mcp-secret")

    await harness.providersModel.reloadFromStorage()
    await harness.mcpModel.reloadFromStorage()
    #expect(harness.providersModel.credentialAccountIDs.contains(healthyAccount.id))
    #expect(harness.providersModel.credentialAccountIDs.contains(failingAccount.id))
    #expect(harness.mcpModel.hasCredential(server.id))

    await harness.model.deleteAllCredentials()

    // Error is surfaced and success toast is suppressed, yet all other keys were wiped and UI reloaded.
    #expect(harness.model.errorMessage != nil)
    #expect(harness.model.statusMessage == nil)
    #expect(!harness.providersModel.credentialAccountIDs.contains(healthyAccount.id))
    #expect(harness.providersModel.credentialAccountIDs.contains(failingAccount.id))
    #expect(!harness.mcpModel.hasCredential(server.id))
    #expect(await harness.mcpVault.credential(serverID: server.id) == nil)
  }

  @Test("iOS backup export and import round-trip workspaces, prompts, memory, and trigger idle orphan sweep")
  func backupExportAndImportRoundTrip() async throws {
    let source = try await makeHarness()
    defer { source.defaults.removePersistentDomain(forName: source.defaultsSuiteName) }

    await source.providersModel.load()
    await source.projectsModel.load()
    await source.libraryModel.load()
    await source.mcpModel.load()
    await source.chatsModel.load()
    await source.memoryModel.load()

    let account = try await source.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-source",
      defaultModelID: "gpt-4o"
    )
    try await source.providerWorkspace.mergeModels(
      [ProviderModel(providerID: account.providerID, id: "gpt-4o", displayName: "GPT-4o")],
      for: account.id
    )
    let attachment = ChatAttachment(
      id: "ios-att-1",
      kind: .file,
      filename: "notes.txt",
      mimeType: "text/plain",
      data: Data("hello ios backup".utf8)
    )
    let conversation = try await source.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o"
    )
    let turn = try await source.conversationStore.beginTurn(
      conversationID: conversation.id,
      userText: "Backup this chat",
      attachments: [attachment]
    )
    _ = try await source.conversationStore.completeMessage(
      conversationID: conversation.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "Backed up.",
        providerID: account.providerID,
        accountID: account.id,
        modelID: "gpt-4o"
      )
    )
    let project = try await source.projectWorkspace.createProject(
      name: "iOS Backup Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Project instructions"
    )
    try await source.projectWorkspace.assignConversation(conversation.id, to: project.id)
    _ = try await source.libraryStore.add(
      filename: "reference.txt",
      mimeType: "text/plain",
      data: Data("library payload".utf8)
    )
    let server = MCPRemoteServer(
      id: "ios-mcp-1",
      name: "Docs MCP",
      endpoint: try #require(URL(string: "https://mcp.example.com/ios"))
    )
    try await source.mcpRuntime.saveServer(server, credential: nil)
    source.preferences.defaultSystemPrompt = "Be concise on iOS."
    #expect(
      source.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g-ios", name: "Summarize", prompt: "Give 3 bullets.")
      ) == nil
    )
    await source.memoryModel.setSavedMemoriesEnabled(true)
    await source.memoryModel.setReferencePastChatsEnabled(true)
    #expect(await source.memoryModel.addMemory("Prefers Swift 6 strict concurrency"))

    let preview = await source.model.loadExportPreview()
    #expect(preview.availability.isAvailable(.providers))
    #expect(preview.availability.isAvailable(.chats))
    #expect(preview.availability.isAvailable(.attachments))
    #expect(preview.availability.isAvailable(.projects))
    #expect(preview.availability.isAvailable(.library))
    #expect(preview.availability.isAvailable(.mcp))
    #expect(preview.availability.isAvailable(.prompts))
    #expect(preview.availability.isAvailable(.memory))

    let exportSelection = BYOKBackupSelection.allAvailable(for: preview.availability)
    let exported = try #require(await source.model.exportBackupArchive(selection: exportSelection))
    defer { try? FileManager.default.removeItem(at: exported.tempURL) }
    #expect(exported.manifest.sourcePlatform == .ios)
    #expect(exported.manifest.includesAttachments)

    let destination = try await makeHarness()
    defer { destination.defaults.removePersistentDomain(forName: destination.defaultsSuiteName) }
    await destination.providersModel.load()
    await destination.projectsModel.load()
    await destination.libraryModel.load()
    await destination.mcpModel.load()
    await destination.chatsModel.load()
    await destination.memoryModel.load()

    let sweepObservedIdle = CallbackFlag()
    destination.model.onConversationsDeleted = { [weak destModel = destination.model] in
      if destModel?.isBusy == false {
        sweepObservedIdle.called = true
      }
    }

    destination.preferences.defaultSystemPrompt = "Keep local default."
    #expect(
      destination.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g-local", name: "Local Only", prompt: "Stay on merge.")
      ) == nil
    )
    #expect(await destination.memoryModel.addMemory("Local iOS memory"))

    let inspection = try await destination.model.inspectBackupArchive(from: exported.tempURL)
    #expect(inspection.requiresProvidersForChats(strategy: .keepExisting))
    let restoreSelection = BYOKBackupSelection.allAvailable(for: inspection.manifest.availability)

    let mergeSummary = try #require(
      await destination.model.importBackupArchive(
        from: exported.tempURL,
        strategy: .keepExisting,
        selection: restoreSelection
      )
    )
    #expect(destination.model.errorMessage == nil)
    #expect(destination.model.statusMessage == BYOKBackupPolicy.importSuccessMessage)
    #expect(mergeSummary.importedAccountLabels == ["OpenAI"])
    #expect(sweepObservedIdle.called)
    #expect(destination.providersModel.accounts.map(\.id) == [account.id])
    #expect(!destination.providersModel.credentialAccountIDs.contains(account.id))
    #expect(destination.chatsModel.conversations.count == 1)
    #expect(destination.projectsModel.projects.map(\.name) == ["iOS Backup Project"])
    #expect(destination.libraryModel.entries.map(\.filename) == ["reference.txt"])
    #expect(destination.mcpModel.servers.map(\.id) == [server.id])
    #expect(destination.preferences.defaultSystemPrompt == "Keep local default.")
    #expect(Set(destination.preferences.globalPromptPresets.map(\.id)) == ["g-local", "g-ios"])
    #expect(
      Set(destination.memoryModel.items.map(\.content))
        == ["Local iOS memory", "Prefers Swift 6 strict concurrency"]
    )

    // Re-importing with Merge is idempotent even with attachments.
    _ = try #require(
      await destination.model.importBackupArchive(
        from: exported.tempURL,
        strategy: .keepExisting,
        selection: restoreSelection
      )
    )
    #expect(destination.chatsModel.conversations.count == 1)
    #expect(destination.memoryModel.items.count == 2)

    // Replace overwrites default system prompt, global prompts, and memory with backup state.
    _ = try #require(
      await destination.model.importBackupArchive(
        from: exported.tempURL,
        strategy: .replaceExisting,
        selection: restoreSelection
      )
    )
    #expect(destination.model.errorMessage == nil)
    #expect(destination.preferences.defaultSystemPrompt == "Be concise on iOS.")
    #expect(destination.preferences.globalPromptPresets.map(\.id) == ["g-ios"])
    #expect(destination.memoryModel.items.map(\.content) == ["Prefers Swift 6 strict concurrency"])
    #expect(destination.memoryModel.settings.savedMemoriesEnabled == true)
    #expect(destination.memoryModel.settings.referencePastChatsEnabled == true)
    #expect(destination.chatsModel.conversations.count == 1)
  }

  @Test("Default system prompt normalization treats whitespace-only as empty while preserving internal newlines")
  func defaultSystemPromptNormalization() throws {
    let suiteName = "byokchat.tests.defaultPrompt.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    defaults.set("   \n\t  ", forKey: "defaultSystemPrompt")
    let preferences = AppPreferencesModel(defaults: defaults)
    #expect(preferences.defaultSystemPrompt.isEmpty)
    #expect(!preferences.hasDefaultSystemPrompt)

    #expect(AppPreferencesModel.normalizedSystemPrompt("  Line 1\n\nLine 2  \n") == "Line 1\n\nLine 2")

    preferences.defaultSystemPrompt = "   "
    #expect(!preferences.hasDefaultSystemPrompt)

    preferences.defaultSystemPrompt = "Be direct."
    #expect(preferences.hasDefaultSystemPrompt)
  }

  @Test("AppPreferencesModel persists, validates, merges, and resets global prompt presets")
  func globalPromptPresetsPersistenceAndCRUD() throws {
    let suiteName = "byokchat.tests.globalPrompts.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let preferences = AppPreferencesModel(defaults: defaults)
    #expect(preferences.globalPromptPresets.isEmpty)

    let createError = preferences.upsertGlobalPromptPreset(
      ProjectPromptPreset(id: "g1", name: "  Summarize  ", prompt: "  Summarize in 3 bullets.  ")
    )
    #expect(createError == nil)
    #expect(preferences.globalPromptPresets == [
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Summarize in 3 bullets.")
    ])

    let duplicateError = preferences.upsertGlobalPromptPreset(
      ProjectPromptPreset(id: "g2", name: "summarize", prompt: "Duplicate body")
    )
    #expect(duplicateError == GlobalPromptPresetError.duplicateName.localizedDescription)

    let editError = preferences.upsertGlobalPromptPreset(
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Updated prompt")
    )
    #expect(editError == nil)

    // Reload from the same UserDefaults suite using the shared key.
    let reloaded = AppPreferencesModel(defaults: defaults)
    #expect(reloaded.globalPromptPresets == [
      ProjectPromptPreset(id: "g1", name: "Summarize", prompt: "Updated prompt")
    ])

    reloaded.applyImportedGlobalPromptPresets(
      [
        ProjectPromptPreset(id: "g2", name: "Critique", prompt: "Find edge cases."),
        ProjectPromptPreset(id: "g3", name: "summarize", prompt: "Conflicting name skipped"),
      ],
      strategy: .keepExisting
    )
    #expect(reloaded.globalPromptPresets.map(\.name) == ["Summarize", "Critique"])

    reloaded.deleteGlobalPromptPreset("g1")
    #expect(reloaded.globalPromptPresets.map(\.id) == ["g2"])

    reloaded.reset()
    #expect(reloaded.globalPromptPresets.isEmpty)
    #expect(defaults.data(forKey: GlobalPromptPresetPolicy.userDefaultsKey) == nil)
  }

  @Test("AppPreferencesModel persists and resets Web Access settings and summary text")
  func webAccessPreferencesPersistenceAndSummary() throws {
    let suiteName = "byokchat.tests.webAccess.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let preferences = AppPreferencesModel(defaults: defaults)
    #expect(preferences.webSearchEnabled == true)
    #expect(preferences.webFetchEnabled == true)
    #expect(preferences.webAccessSummaryText == "Search & Fetch")

    preferences.webFetchEnabled = false
    #expect(preferences.webAccessSummaryText == "Search")

    preferences.webSearchEnabled = false
    #expect(preferences.webAccessSummaryText == "Off")

    let reloaded = AppPreferencesModel(defaults: defaults)
    #expect(reloaded.webSearchEnabled == false)
    #expect(reloaded.webFetchEnabled == false)

    reloaded.webFetchEnabled = true
    #expect(reloaded.webAccessSummaryText == "Fetch")

    reloaded.reset()
    #expect(reloaded.webSearchEnabled == true)
    #expect(reloaded.webFetchEnabled == true)
    #expect(reloaded.webAccessSummaryText == "Search & Fetch")
  }

  @Test("Syncing default system prompt updates staged unsent chats without overwriting project instructions or active history")
  func syncDefaultSystemPromptUpdatesOnlyEligibleStagedChats() async throws {
    let harness = try await makeHarness()
    defer { harness.defaults.removePersistentDomain(forName: harness.defaultsSuiteName) }

    await harness.providersModel.load()
    await harness.projectsModel.load()
    await harness.mcpModel.load()
    await harness.chatsModel.load()

    let account = try await harness.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-test",
      defaultModelID: "gpt-4o"
    )
    let model = ProviderModel(
      providerID: BuiltInProviders.openAIID,
      id: "gpt-4o",
      displayName: "GPT-4o"
    )
    try await harness.providerWorkspace.mergeModels([model], for: account.id)
    await harness.providersModel.reloadFromStorage()

    let projectWithInstructions = try await harness.projectWorkspace.createProject(
      name: "Docs",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Always reply in JSON."
    )
    let projectWithoutInstructions = try await harness.projectWorkspace.createProject(
      name: "Scratch",
      symbolName: "folder.fill",
      accentID: "green",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "   "
    )

    harness.preferences.defaultSystemPrompt = "Old default"

    let stagedStandalone = try #require(await harness.chatsModel.newChat(projectID: nil))
    let stagedBlankProject = try #require(
      await harness.chatsModel.newChat(projectID: projectWithoutInstructions.id)
    )
    let stagedInstructedProject = try #require(
      await harness.chatsModel.newChat(projectID: projectWithInstructions.id)
    )
    let sentChat = try #require(await harness.chatsModel.newChat(projectID: nil))
    _ = try await harness.conversationStore.beginTurn(
      conversationID: sentChat,
      userText: "Hello"
    )
    await harness.chatsModel.reloadFromStorage()

    harness.preferences.defaultSystemPrompt = "New default"
    await harness.chatsModel.syncDefaultSystemPrompt(from: "Old default", to: "New default")

    let refreshedStandalone = try await harness.conversationStore.conversation(id: stagedStandalone)
    let refreshedBlankProject = try await harness.conversationStore.conversation(id: stagedBlankProject)
    let refreshedInstructedProject = try await harness.conversationStore.conversation(
      id: stagedInstructedProject
    )
    let refreshedSentChat = try await harness.conversationStore.conversation(id: sentChat)

    #expect(refreshedStandalone.systemPrompt == "New default")
    #expect(refreshedBlankProject.systemPrompt == "New default")
    #expect(refreshedInstructedProject.systemPrompt == "Always reply in JSON.")
    #expect(refreshedSentChat.systemPrompt == "Old default")
  }

  @Test("BeginTurn preserves a caller-supplied userMessageID to prevent optimistic row churn")
  func beginTurnPreservesSuppliedUserMessageID() async throws {
    let store = ConversationStore(persistence: InMemoryConversationWorkspacePersistence())
    try await store.load()
    let conversation = try await store.createConversation(
      providerID: BuiltInProviders.openAIID,
      accountID: ProviderAccountID(rawValue: "acct-1"),
      modelID: ModelID(rawValue: "gpt-4o")
    )
    let suppliedID = ChatMessageID(rawValue: "optimistic-user-msg")
    let turn = try await store.beginTurn(
      conversationID: conversation.id,
      userText: "Hello long chat",
      userMessageID: suppliedID
    )
    let persisted = try await store.conversation(id: conversation.id)

    #expect(turn.userMessage.id == suppliedID)
    #expect(persisted.messages.first?.id == suppliedID)
  }

  @Test("ChatSettingsSupport validates sampling support, max output tokens, and OpenRouter routing")
  func chatSettingsSupportValidation() {
    let effortControl = ModelReasoningControl(
      kind: .efforts,
      efforts: [.low, .medium, .high],
      defaultEffort: .medium,
      allowsOff: true
    )
    let lockedControl = ModelReasoningControl(
      kind: .efforts,
      efforts: [.low, .medium, .high],
      defaultEffort: .medium,
      allowsOff: false
    )

    // Sampling support mirrors adapter contracts.
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .anthropic,
      modelID: "claude-sonnet-4-5",
      reasoning: nil,
      reasoningControl: effortControl
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .openai,
      modelID: "gpt-5.4",
      reasoning: ReasoningOptions(enabled: true, effort: .medium),
      reasoningControl: effortControl
    ))
    #expect(ChatSettingsSupport.supportsSamplingControls(
      kind: .openai,
      modelID: "gpt-5.4",
      reasoning: ReasoningOptions(enabled: false),
      reasoningControl: effortControl
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .openai,
      modelID: "o3",
      reasoning: ReasoningOptions(enabled: false),
      reasoningControl: lockedControl
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .deepSeek,
      modelID: "deepseek-reasoner",
      reasoning: nil,
      reasoningControl: effortControl
    ))
    #expect(ChatSettingsSupport.supportsSamplingControls(
      kind: .deepSeek,
      modelID: "deepseek-chat",
      reasoning: ReasoningOptions(enabled: false),
      reasoningControl: effortControl
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .moonshot,
      modelID: "kimi-k2.5",
      reasoning: nil,
      reasoningControl: .init()
    ))
    #expect(ChatSettingsSupport.supportsSamplingControls(
      kind: .gemini,
      modelID: "gemini-2.5-pro",
      reasoning: nil,
      reasoningControl: .init()
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .gemini,
      modelID: "gemini-3.6-pro",
      reasoning: nil,
      reasoningControl: .init()
    ))
    #expect(!ChatSettingsSupport.supportsSamplingControls(
      kind: .gemini,
      modelID: "gemini-helium",
      reasoning: nil,
      reasoningControl: .init()
    ))

    // MiniMax temperature range clamps to 0.01...1.0; others allow 0.0...2.0.
    #expect(ChatSettingsSupport.clampedTemperature(0.0, for: .minimax) == 0.01)
    #expect(ChatSettingsSupport.clampedTemperature(1.8, for: .minimax) == 1.0)
    #expect(ChatSettingsSupport.clampedTemperature(1.5, for: .openai) == 1.5)

    // Max output tokens validation checks syntax, upper bound, and Anthropic budget.
    let blank = ChatSettingsSupport.parseMaxOutputTokens("  ", maxAllowed: 8_192, anthropicReasoningBudget: 2_048)
    #expect(blank.value == nil && blank.error == nil)

    let invalid = ChatSettingsSupport.parseMaxOutputTokens("-5", maxAllowed: 8_192, anthropicReasoningBudget: nil)
    #expect(invalid.value == nil && invalid.error != nil)

    let tooHigh = ChatSettingsSupport.parseMaxOutputTokens("9000", maxAllowed: 8_192, anthropicReasoningBudget: nil)
    #expect(tooHigh.value == nil && tooHigh.error != nil)

    let belowBudget = ChatSettingsSupport.parseMaxOutputTokens("2048", maxAllowed: 8_192, anthropicReasoningBudget: 2_048)
    #expect(belowBudget.value == nil && belowBudget.error != nil)

    let valid = ChatSettingsSupport.parseMaxOutputTokens("4096", maxAllowed: 8_192, anthropicReasoningBudget: 2_048)
    #expect(valid.value == 4_096 && valid.error == nil)

    // OpenRouter provider order parsing & empty normalization.
    #expect(ChatSettingsSupport.parseProviderOrder(" anthropic, openai , anthropic,\n google ") == ["anthropic", "openai", "google"])
    #expect(ChatSettingsSupport.normalizedOpenRouterRouting(OpenRouterRoutingOptions()) == nil)
    #expect(ChatSettingsSupport.normalizedOpenRouterRouting(OpenRouterRoutingOptions(sort: .latency))?.sort == .latency)
  }
}
