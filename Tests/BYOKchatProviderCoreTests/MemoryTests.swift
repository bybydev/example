import Foundation
import Testing

@testable import BYOKchatProviderCore

private actor MemoryTestStreamingRuntime: ProviderStreamingRuntime {
  private var responses: [ProviderResponse]
  private var recordedRequests: [ProviderRequest] = []

  init(responses: [ProviderResponse]) {
    self.responses = responses
  }

  func stream(
    request: ProviderRequest,
    accountID: ProviderAccountID
  ) async throws -> AsyncThrowingStream<ProviderStreamEvent, Error> {
    recordedRequests.append(request)
    let next = responses.isEmpty ? nil : responses.removeFirst()
    return AsyncThrowingStream { continuation in
      if let next {
        if !next.text.isEmpty {
          continuation.yield(.textDelta(next.text))
        }
        continuation.yield(.completed(next))
      }
      continuation.finish()
    }
  }

  func requests() -> [ProviderRequest] { recordedRequests }
}

private actor MutableProGate {
  private var allowed: Bool

  init(_ allowed: Bool) {
    self.allowed = allowed
  }

  func isAllowed() -> Bool { allowed }
  func setAllowed(_ value: Bool) { allowed = value }
}

@Test func memoryStoreDefaultsOffEnforcesLimitsDeduplicatesAndPersists() async throws {
  let tempDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-memory-tests-\(UUID().uuidString)", isDirectory: true)
  defer { try? FileManager.default.removeItem(at: tempDir) }
  let fileURL = tempDir.appendingPathComponent("memory-v1.json", isDirectory: false)

  let store = MemoryStore(persistence: JSONFileMemoryWorkspacePersistence(fileURL: fileURL))
  try await store.load()

  let defaults = await store.settings()
  #expect(defaults.savedMemoriesEnabled == false)
  #expect(defaults.referencePastChatsEnabled == false)
  #expect(await store.items().isEmpty)
  #expect(MemoryStore.formatForSystemPrompt(items: []) == nil)

  try await store.setSavedMemoriesEnabled(true)
  try await store.setReferencePastChatsEnabled(true)

  let saved = try await store.saveItem(content: "  iOS\nand   macOS dev using Swift 6  ")
  guard case .saved(let first) = saved else {
    Issue.record("Expected new memory to be saved")
    return
  }
  #expect(first.id == "m1")
  #expect(first.content == "iOS and macOS dev using Swift 6")

  // Case-insensitive duplicate does not create a second item.
  let dup = try await store.saveItem(content: "ios and macos dev using swift 6")
  guard case .alreadyExists(let existing) = dup else {
    Issue.record("Expected duplicate memory to return alreadyExists")
    return
  }
  #expect(existing.id == first.id)
  #expect(await store.items().count == 1)

  // Length normalization caps at maxItemLength.
  let longText = String(repeating: "a", count: MemoryStore.maxItemLength + 40)
  let longOutcome = try await store.saveItem(content: longText)
  #expect(longOutcome.item.content.count == MemoryStore.maxItemLength)

  // Update and delete work cleanly.
  let updated = try await store.updateItem(id: first.id, content: "Switched backend to Go")
  #expect(updated.content == "Switched backend to Go")
  _ = try await store.deleteItem(id: longOutcome.item.id)
  #expect(await store.items().count == 1)

  let formatted = try #require(MemoryStore.formatForSystemPrompt(items: await store.items()))
  #expect(formatted.contains("- [m1] Switched backend to Go"))

  // Reloading from disk preserves settings and items.
  let reloaded = MemoryStore(persistence: JSONFileMemoryWorkspacePersistence(fileURL: fileURL))
  try await reloaded.load()
  #expect(await reloaded.settings().savedMemoriesEnabled == true)
  #expect(await reloaded.settings().referencePastChatsEnabled == true)
  #expect(await reloaded.items().map(\.content) == ["Switched backend to Go"])

  // Enforces maxItems limit.
  for index in 2...MemoryStore.maxItems {
    _ = try await reloaded.saveItem(content: "Fact number \(index)")
  }
  #expect(await reloaded.items().count == MemoryStore.maxItems)
  await #expect(throws: MemoryStoreError.limitReached(maxItems: MemoryStore.maxItems)) {
    _ = try await reloaded.saveItem(content: "One fact too many")
  }

  try await reloaded.clearAllItems()
  #expect(await reloaded.items().isEmpty)
}

@Test func memoryToolDescriptorsAreHiddenFromToolsSheetAndResolveTimelineNames() {
  #expect(BuiltInToolDescriptor.displayName(forToolName: "manage_memory") == "Memory")
  #expect(BuiltInToolDescriptor.displayName(forToolName: "search_conversations") == "Past Chats")
  #expect(BuiltInToolDescriptor.displayName(forToolName: "read_conversation_excerpt") == "Past Chats")

  let configurableIDs = Set(BuiltInToolDescriptor.userConfigurable.map(\.id))
  #expect(!configurableIDs.contains(.fetchURL))
  #expect(!configurableIDs.contains(.manageMemory))
  #expect(!configurableIDs.contains(.searchConversations))
  #expect(!configurableIDs.contains(.readConversationExcerpt))
}

@Test func memoryToolsGateBySettingsProEntitlementAndExcludeCurrentAndStarterChats() async throws {
  let conversations = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore(),
    searchIndex: nil
  )
  try await conversations.load()

  let olderChat = try await conversations.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: "acct-1",
    modelID: "gpt-6.3-astra"
  )
  let oldTurn = try await conversations.beginTurn(
    conversationID: olderChat.id,
    userText: "How do I configure docker compose postgres locally?"
  )
  _ = try await conversations.completeMessage(
    conversationID: olderChat.id,
    messageID: oldTurn.assistantMessage.id,
    response: ProviderResponse(
      text: "Use postgres:16-alpine with a named volume for persistence.",
      reasoning: "Internal hidden reasoning that must not appear in excerpt.",
      providerID: BuiltInProviders.openAIID,
      accountID: "acct-1",
      modelID: "gpt-6.3-astra",
      finishReason: "stop"
    )
  )

  let activeChat = try await conversations.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: "acct-1",
    modelID: "gpt-6.3-astra"
  )
  let activeTurn = try await conversations.beginTurn(
    conversationID: activeChat.id,
    userText: "Remind me about docker compose postgres"
  )
  _ = try await conversations.completeMessage(
    conversationID: activeChat.id,
    messageID: activeTurn.assistantMessage.id,
    response: ProviderResponse(
      text: "Checking...",
      providerID: BuiltInProviders.openAIID,
      accountID: "acct-1",
      modelID: "gpt-6.3-astra",
      finishReason: "stop"
    )
  )

  let starterChat = try await conversations.createConversation(
    providerID: StarterPreviewTarget.providerID,
    accountID: StarterPreviewTarget.accountID,
    modelID: StarterPreviewTarget.modelID
  )

  let memoryStore = MemoryStore()
  let proGate = MutableProGate(false)
  let runtime = BuiltInToolRuntime(
    conversations: conversations,
    isWebFetchEnabled: { false },
    runJSEnabled: false,
    memoryStore: memoryStore,
    memoryEnabled: true,
    isPastChatSearchAllowed: { await proGate.isAllowed() }
  )

  // Defaults are OFF -> no memory or past-chat tools exposed.
  #expect(await runtime.availableTools(conversationID: activeChat.id).isEmpty)

  // Enable Saved Memories -> exposes manage_memory only.
  try await memoryStore.setSavedMemoriesEnabled(true)
  #expect(await runtime.availableTools(conversationID: activeChat.id).map(\.name) == ["manage_memory"])
  #expect(await runtime.availableTools(conversationID: starterChat.id).isEmpty)

  // Execute manage_memory save/update/delete.
  let saveResult = await runtime.execute(
    ChatToolCall(
      id: "mem_1",
      name: "manage_memory",
      arguments: .object([
        "action": .string("save"),
        "content": .string("Prefers PostgreSQL over MySQL"),
      ])
    ),
    conversationID: activeChat.id
  )
  #expect(saveResult.isError == false)
  let savedPayload = try #require(saveResult.content.objectValue)
  #expect(savedPayload["id"] == .string("m1"))
  #expect(await memoryStore.items().map(\.content) == ["Prefers PostgreSQL over MySQL"])

  // Enable Reference Past Chats while Free -> still gated out.
  try await memoryStore.setReferencePastChatsEnabled(true)
  #expect(await runtime.availableTools(conversationID: activeChat.id).map(\.name) == ["manage_memory"])
  let blockedSearch = await runtime.execute(
    ChatToolCall(
      id: "search_blocked",
      name: "search_conversations",
      arguments: .object(["query": .string("postgres")])
    ),
    conversationID: activeChat.id
  )
  #expect(blockedSearch.isError == true)

  // Upgrade to Pro -> exposes search_conversations & read_conversation_excerpt.
  await proGate.setAllowed(true)
  let proToolNames = await runtime.availableTools(conversationID: activeChat.id).map(\.name)
  #expect(proToolNames == ["manage_memory", "read_conversation_excerpt", "search_conversations"])
  #expect(await runtime.availableTools(conversationID: starterChat.id).isEmpty)

  // Search finds older chat and excludes the active conversation.
  let searchResult = await runtime.execute(
    ChatToolCall(
      id: "search_1",
      name: "search_conversations",
      arguments: .object(["query": .string("postgres")])
    ),
    conversationID: activeChat.id
  )
  #expect(searchResult.isError == false)
  let searchPayload = try #require(searchResult.content.objectValue)
  let matches: [JSONValue]
  if case .array(let array)? = searchPayload["matches"] {
    matches = array
  } else {
    Issue.record("Expected 'matches' array in search_conversations result")
    return
  }
  #expect(!matches.isEmpty)
  let returnedIDs: [String] = matches.compactMap { entry in
    guard let entryObject = entry.objectValue,
      case .string(let id)? = entryObject["conversation_id"]
    else { return nil }
    return id
  }
  #expect(returnedIDs.contains(olderChat.id.rawValue))
  #expect(!returnedIDs.contains(activeChat.id.rawValue))

  // Read excerpt returns user/assistant text without hidden reasoning.
  let excerptResult = await runtime.execute(
    ChatToolCall(
      id: "excerpt_1",
      name: "read_conversation_excerpt",
      arguments: .object([
        "conversation_id": .string(olderChat.id.rawValue),
        "message_id": .string(oldTurn.assistantMessage.id.rawValue),
      ])
    ),
    conversationID: activeChat.id
  )
  #expect(excerptResult.isError == false)
  let excerptPayload = try #require(excerptResult.content.objectValue)
  let excerptText: String
  if case .string(let text)? = excerptPayload["excerpt"] {
    excerptText = text
  } else {
    Issue.record("Expected 'excerpt' string in read_conversation_excerpt result")
    return
  }
  #expect(excerptText.contains("postgres:16-alpine"))
  #expect(!excerptText.contains("Internal hidden reasoning"))

  // Reading the active conversation is rejected.
  let activeExcerpt = await runtime.execute(
    ChatToolCall(
      id: "excerpt_self",
      name: "read_conversation_excerpt",
      arguments: .object(["conversation_id": .string(activeChat.id.rawValue)])
    ),
    conversationID: activeChat.id
  )
  #expect(activeExcerpt.isError == true)

  // Pro expires -> past-chat tools immediately lock out while saved preference & items remain.
  await proGate.setAllowed(false)
  #expect(await runtime.availableTools(conversationID: activeChat.id).map(\.name) == ["manage_memory"])
  #expect(await memoryStore.settings().referencePastChatsEnabled == true)
  #expect(await memoryStore.items().count == 1)
}

@Test func chatRuntimeInjectsFrozenMemorySnapshotAndEnforcesPerTurnCaps() async throws {
  let providerWorkspace = ProviderWorkspaceStore(
    persistence: InMemoryProviderWorkspacePersistence()
  )
  try await providerWorkspace.load()
  let account = ProviderAccount(
    kind: .openai,
    providerID: BuiltInProviders.openAIID,
    label: "OpenAI"
  )
  try await providerWorkspace.upsertAccount(account)

  let conversations = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore(),
    searchIndex: nil
  )
  try await conversations.load()

  let memoryStore = MemoryStore()
  try await memoryStore.setSavedMemoriesEnabled(true)
  _ = try await memoryStore.saveItem(content: "Prefers concise answers", source: .user)

  let builtInRuntime = BuiltInToolRuntime(
    conversations: conversations,
    runJSEnabled: false,
    memoryStore: memoryStore,
    memoryEnabled: true
  )

  // Round 1 makes maxCallsPerTurn + 1 manage_memory calls -> first maxCallsPerTurn succeed, last hits per-turn cap.
  let limit = BuiltInMemoryTool.maxCallsPerTurn
  let calls = (1...(limit + 1)).map { index in
    ChatToolCall(
      id: "mem_\(index)",
      name: "manage_memory",
      arguments: .object([
        "action": .string("save"),
        "content": .string("New durable fact \(index)"),
      ])
    )
  }
  let streaming = MemoryTestStreamingRuntime(
    responses: [
      ProviderResponse(
        text: "",
        providerID: BuiltInProviders.openAIID,
        accountID: account.id,
        modelID: "gpt-6.3-astra",
        finishReason: "tool_calls",
        toolCalls: calls
      ),
      ProviderResponse(
        text: "Saved your preferences.",
        providerID: BuiltInProviders.openAIID,
        accountID: account.id,
        modelID: "gpt-6.3-astra",
        finishReason: "stop"
      ),
    ]
  )
  let chatRuntime = ChatRuntime(
    providerRuntime: streaming,
    providerWorkspace: providerWorkspace,
    conversations: conversations,
    toolRuntime: builtInRuntime,
    memoryStore: memoryStore,
    memoryEnabled: true
  )

  let chat = try await conversations.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: account.id,
    modelID: "gpt-6.3-astra",
    systemPrompt: "You are a helpful assistant."
  )
  var completedMessage: ChatMessage?
  for try await event in await chatRuntime.send(
    conversationID: chat.id,
    userText: "Remember these things"
  ) {
    if case .completed(let message) = event {
      completedMessage = message
    }
  }

  let finished = try #require(completedMessage)
  let roundResults = try #require(finished.toolRounds?.first?.results)
  #expect(roundResults.count == limit + 1)
  #expect(roundResults.prefix(limit).allSatisfy { !$0.isError })
  #expect(roundResults.last?.isError == true)
  #expect(await memoryStore.items().count == 1 + limit)

  // Both Round 1 and Round 2 received the exact same turn-frozen system prompt prefix (cache-safe).
  let requests = await streaming.requests()
  #expect(requests.count == 2)
  let round1System = try #require(requests[0].messages.first(where: { $0.role == .system })?.content)
  let round2System = try #require(requests[1].messages.first(where: { $0.role == .system })?.content)
  #expect(round1System.contains("You are a helpful assistant."))
  #expect(round1System.contains("- [m1] Prefers concise answers"))
  #expect(round1System == round2System)
}

@Test func memoryBackupArchiveRoundTripAndLegacyManifestDecoding() async throws {
  // Legacy BYOKBackupAvailability JSON without `memoryItemCount` still decodes cleanly.
  let legacyJSON = Data(
    """
    {
      "providerAccountCount": 1,
      "customProviderCount": 0,
      "conversationCount": 2,
      "chatAttachmentBlobCount": 0,
      "chatAttachmentBlobBytes": 0,
      "projectCount": 0,
      "projectFileBlobCount": 0,
      "projectFileBlobBytes": 0,
      "deduplicatedAttachmentBlobCount": 0,
      "deduplicatedAttachmentBlobBytes": 0,
      "libraryEntryCount": 0,
      "libraryBlobBytes": 0,
      "mcpServerCount": 0,
      "hasDefaultSystemPrompt": false,
      "globalPromptCount": 0,
      "estimatedMetadataBytes": 4096
    }
    """.utf8
  )
  let legacyAvailability = try JSONDecoder.provider.decode(
    BYOKBackupAvailability.self,
    from: legacyJSON
  )
  #expect(legacyAvailability.memoryItemCount == 0)
  #expect(legacyAvailability.isAvailable(.memory) == false)

  // Full export -> restore round-trip through BYOKCoreServices & ProjectAwareDataPortabilityService.
  let rootA = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-mem-export-\(UUID().uuidString)", isDirectory: true)
  let rootB = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-mem-import-\(UUID().uuidString)", isDirectory: true)
  let archiveURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-mem-backup-\(UUID().uuidString).byokchat")
  defer {
    try? FileManager.default.removeItem(at: rootA)
    try? FileManager.default.removeItem(at: rootB)
    try? FileManager.default.removeItem(at: archiveURL)
  }

  let envA = BYOKStorageEnvironment(
    rootDirectory: rootA,
    credentialService: "test.mem.a",
    mcpCredentialService: "test.mem.mcp.a",
    telemetryDirectory: rootA.appendingPathComponent("Telemetry", isDirectory: true)
  )
  let servicesA = try BYOKCoreServices(
    environment: envA,
    credentialVault: InMemoryCredentialVault(),
    mcpCredentialVault: InMemoryMCPCredentialVault()
  )
  try await servicesA.loadStoredState()
  try await servicesA.memoryStore.setSavedMemoriesEnabled(true)
  _ = try await servicesA.memoryStore.saveItem(content: "Works on BYOKchat", source: .user)
  _ = try await servicesA.memoryStore.saveItem(content: "Prefers Swift 6", source: .assistant)

  let preview = await servicesA.dataPortability.inspectExportPreview(defaultSystemPrompt: "")
  #expect(preview.availability.memoryItemCount == 2)
  #expect(preview.availability.isAvailable(.memory) == true)

  let manifest = try await servicesA.dataPortability.exportBackupArchive(
    to: archiveURL,
    defaultSystemPrompt: ""
  )
  #expect(manifest.availability.memoryItemCount == 2)

  let envB = BYOKStorageEnvironment(
    rootDirectory: rootB,
    credentialService: "test.mem.b",
    mcpCredentialService: "test.mem.mcp.b",
    telemetryDirectory: rootB.appendingPathComponent("Telemetry", isDirectory: true)
  )
  let servicesB = try BYOKCoreServices(
    environment: envB,
    credentialVault: InMemoryCredentialVault(),
    mcpCredentialVault: InMemoryMCPCredentialVault()
  )
  try await servicesB.loadStoredState()
  _ = try await servicesB.memoryStore.saveItem(content: "Existing local fact", source: .user)

  let mergeSummary = try await servicesB.dataPortability.importBackupArchive(
    from: archiveURL,
    strategy: .keepExisting
  )
  #expect(mergeSummary.memoryItemCount == 2)
  let mergedContents = Set(await servicesB.memoryStore.items().map(\.content))
  #expect(mergedContents == Set(["Existing local fact", "Works on BYOKchat", "Prefers Swift 6"]))

  let replaceSummary = try await servicesB.dataPortability.importBackupArchive(
    from: archiveURL,
    strategy: .replaceExisting
  )
  #expect(replaceSummary.memoryItemCount == 2)
  #expect(Set(await servicesB.memoryStore.items().map(\.content)) == Set(["Works on BYOKchat", "Prefers Swift 6"]))
  #expect(await servicesB.memoryStore.settings().savedMemoriesEnabled == true)
}
