import Foundation
import Testing

@testable import BYOKchatProviderCore

@Test func conversationImportPreservesAttachmentsToolRoundsAndReturnsIDMapping() async throws {
  let environment = try await makeConversationEnvironment()
  let attachment = ChatAttachment(
    id: "attachment-1",
    kind: .file,
    filename: "notes.txt",
    mimeType: "text/plain",
    data: Data("hello attachment".utf8)
  )
  let turn = try await environment.conversations.beginTurn(
    conversationID: environment.conversation.id,
    userText: "Use this file",
    attachments: [attachment]
  )
  let round = ChatToolRound(
    calls: [
      ChatToolCall(
        id: "tool-call-1",
        name: "tool_one",
        arguments: .object(["value": .string("hello")])
      )
    ],
    results: [
      ChatToolResult(
        callID: "tool-call-1",
        name: "tool_one",
        content: .string("done")
      )
    ],
    assistantText: "Checking",
    usage: ProviderUsage(inputTokens: 3, outputTokens: 2)
  )
  _ = try await environment.conversations.appendToolRound(
    conversationID: environment.conversation.id,
    messageID: turn.assistantMessage.id,
    round: round
  )
  _ = try await environment.conversations.completeMessage(
    conversationID: environment.conversation.id,
    messageID: turn.assistantMessage.id,
    response: ProviderResponse(
      text: "Finished",
      providerID: "deepseek",
      accountID: "account",
      modelID: "deepseek-v4-flash",
      finishReason: "stop",
      usage: ProviderUsage(inputTokens: 5, outputTokens: 4)
    )
  )

  let sourceID = environment.conversation.id
  let exported = try await environment.conversations.exportWorkspace()
  let mapping = try await environment.conversations.importWorkspace(
    exported,
    strategy: .replaceExisting
  )
  let restoredID = try #require(mapping[sourceID])
  #expect(restoredID != sourceID)

  let restored = try await environment.conversations.conversation(id: restoredID)
  #expect(restored.messages.count == 2)
  // Export re-embeds bytes at export time; the restore path re-offloads them
  // to the blob store, so the restored row is metadata-only again.
  let restoredAttachment = try #require(restored.messages[0].attachments?.first)
  #expect(restoredAttachment.id == attachment.id)
  #expect(restoredAttachment.data.isEmpty)
  #expect(restoredAttachment.declaredByteCount == attachment.data.count)
  #expect(restored.messages[1].toolRounds == [round])
  #expect(restored.messages[1].content == "Finished")
  #expect(restored.messages[1].status == .complete)
}

@Test func keepExistingConversationImportIsIdempotent() async throws {
  let source = ConversationStore(persistence: InMemoryConversationWorkspacePersistence())
  try await source.load()
  let conversation = try await source.createConversation(
    providerID: "deepseek",
    accountID: "account",
    modelID: "deepseek-chat",
    systemPrompt: "Be direct."
  )
  let turn = try await source.beginTurn(conversationID: conversation.id, userText: "Hello")
  _ = try await source.completeMessage(
    conversationID: conversation.id,
    messageID: turn.assistantMessage.id,
    response: ProviderResponse(
      text: "Hi",
      providerID: "deepseek",
      accountID: "account",
      modelID: "deepseek-chat"
    )
  )

  let data = try await source.exportWorkspace()
  let restored = ConversationStore(persistence: InMemoryConversationWorkspacePersistence())
  try await restored.load()
  try await restored.importWorkspace(data, strategy: .keepExisting)
  try await restored.importWorkspace(data, strategy: .keepExisting)

  #expect(await restored.allConversations().count == 1)
}

@Test func keepExistingConversationImportWithAttachmentsAndCitationsIsIdempotent() async throws {
  let sourceBlobs = InMemoryAttachmentBlobStore()
  let source = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: sourceBlobs
  )
  try await source.load()
  let conversation = try await source.createConversation(
    providerID: "deepseek",
    accountID: "account",
    modelID: "deepseek-chat",
    systemPrompt: "Cite sources."
  )
  let attachment = ChatAttachment(
    id: "att-dedupe-1",
    kind: .image,
    filename: "diagram.png",
    mimeType: "image/png",
    data: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
  )
  let turn = try await source.beginTurn(
    conversationID: conversation.id,
    userText: "Explain this image",
    attachments: [attachment]
  )
  let citation = ChatCitation(
    url: "https://example.com/docs",
    title: "Example Docs",
    snippet: "Reference snippet"
  )
  _ = try await source.completeMessage(
    conversationID: conversation.id,
    messageID: turn.assistantMessage.id,
    response: ProviderResponse(
      text: "Here is the explanation.",
      providerID: "deepseek",
      accountID: "account",
      modelID: "deepseek-chat",
      citations: [citation]
    )
  )

  let data = try await source.exportWorkspace()
  let restoredBlobs = InMemoryAttachmentBlobStore()
  let restored = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: restoredBlobs
  )
  try await restored.load()

  let firstMapping = try await restored.importWorkspace(data, strategy: .keepExisting)
  let secondMapping = try await restored.importWorkspace(data, strategy: .keepExisting)

  let all = await restored.allConversations()
  #expect(all.count == 1)
  #expect(firstMapping[conversation.id] == secondMapping[conversation.id])
  let saved = try #require(all.first)
  #expect(saved.messages[1].citations == [citation])
  #expect(try await restoredBlobs.loadData(attachment.id) == attachment.data)
}

@Test func conversationImportPreservesHistoricalTimestampsAndCitations() async throws {
  let historicalStart = Date(timeIntervalSince1970: 1_700_000_000)
  let historicalReply = Date(timeIntervalSince1970: 1_700_000_045)
  let citation = ChatCitation(url: "https://byok.pro", title: "BYOK")
  let sourceConversation = ChatConversation(
    id: ConversationID(rawValue: "historical-chat"),
    title: "Old Thread",
    createdAt: historicalStart,
    updatedAt: historicalReply,
    providerID: "deepseek",
    accountID: "account",
    modelID: "deepseek-chat",
    messages: [
      ChatMessage(
        role: .user,
        content: "Question",
        createdAt: historicalStart,
        updatedAt: historicalStart,
        status: .complete,
        providerID: "deepseek",
        accountID: "account",
        modelID: "deepseek-chat"
      ),
      ChatMessage(
        role: .assistant,
        content: "Answer",
        citations: [citation],
        createdAt: historicalReply,
        updatedAt: historicalReply,
        status: .complete,
        providerID: "deepseek",
        accountID: "account",
        modelID: "deepseek-chat",
        finishReason: "stop",
        usage: ProviderUsage(inputTokens: 10, outputTokens: 20)
      ),
    ]
  )
  let encoded = try JSONEncoder.providerEncoder.encode(
    ConversationWorkspaceState(conversations: [sourceConversation])
  )

  let store = ConversationStore(persistence: InMemoryConversationWorkspacePersistence())
  try await store.load()
  let mapping = try await store.importWorkspace(encoded, strategy: .replaceExisting)
  let restoredID = try #require(mapping[sourceConversation.id])
  let restored = try await store.conversation(id: restoredID)

  #expect(restored.createdAt == historicalStart)
  #expect(restored.updatedAt == historicalReply)
  #expect(restored.messages[0].createdAt == historicalStart)
  #expect(restored.messages[1].createdAt == historicalReply)
  #expect(restored.messages[1].citations == [citation])
}

@Test func exportSkipsEmptyIOSNewChatAndGuardsMissingAttachmentOnlyTurn() async throws {
  let blobs = InMemoryAttachmentBlobStore()
  let source = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: blobs
  )
  try await source.load()

  _ = try await source.createConversation(
    providerID: "deepseek",
    accountID: "account",
    modelID: "deepseek-chat",
    isIOSNewChat: true
  )

  let attachmentOnlyChat = try await source.createConversation(
    providerID: "deepseek",
    accountID: "account",
    modelID: "deepseek-chat"
  )
  let lostAttachment = ChatAttachment(
    id: "missing-blob",
    kind: .image,
    filename: "photo.jpg",
    mimeType: "image/jpeg",
    data: Data([0xFF, 0xD8, 0xFF])
  )
  let turn = try await source.beginTurn(
    conversationID: attachmentOnlyChat.id,
    userText: "",
    attachments: [lostAttachment]
  )
  _ = try await source.completeMessage(
    conversationID: attachmentOnlyChat.id,
    messageID: turn.assistantMessage.id,
    response: ProviderResponse(
      text: "Nice photo",
      providerID: "deepseek",
      accountID: "account",
      modelID: "deepseek-chat"
    )
  )
  try await blobs.deleteIDs([lostAttachment.id])

  let exported = try await source.exportWorkspace()
  let destination = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore()
  )
  try await destination.load()
  let mapping = try await destination.importWorkspace(exported, strategy: .replaceExisting)

  #expect(mapping.count == 1)
  let restoredID = try #require(mapping[attachmentOnlyChat.id])
  let restored = try await destination.conversation(id: restoredID)
  #expect(restored.messages[0].content == ConversationStore.missingAttachmentFallbackContent)
  #expect(restored.messages[0].attachments == nil)
}
