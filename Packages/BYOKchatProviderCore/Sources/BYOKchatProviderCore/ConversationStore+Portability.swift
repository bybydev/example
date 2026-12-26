import Foundation

struct ConversationImportOutcome: Sendable {
  var mapping: [ConversationID: ConversationID]
  var importedCount: Int
  var skippedCount: Int
}

extension ConversationStore {
  static let missingAttachmentFallbackContent = "[Attachment unavailable in backup]"
  static let omittedAttachmentFallbackContent = "[Attachment omitted from backup]"

  /// Imports conversations and returns a mapping from source conversation IDs to the
  /// effective local IDs. Merge imports can map a source conversation onto an existing
  /// local conversation when the ID or portable fingerprint already exists.
  @discardableResult
  public func importWorkspace(
    _ data: Data,
    strategy: ProviderImportStrategy
  ) async throws -> [ConversationID: ConversationID] {
    let imported = try JSONDecoder.provider.decode(ConversationWorkspaceState.self, from: data)
    return try await importWorkspaceState(imported, strategy: strategy)
  }

  @discardableResult
  func importWorkspaceState(
    _ imported: ConversationWorkspaceState,
    strategy: ProviderImportStrategy,
    allowMetadataOnlyAttachments: Bool = false,
    skipStrictValidation: Bool = false,
    bestEffort: Bool = false
  ) async throws -> [ConversationID: ConversationID] {
    let outcome = try await importWorkspaceStateWithOutcome(
      imported,
      strategy: strategy,
      allowMetadataOnlyAttachments: allowMetadataOnlyAttachments,
      skipStrictValidation: skipStrictValidation,
      bestEffort: bestEffort
    )
    return outcome.mapping
  }

  func importWorkspaceStateWithOutcome(
    _ imported: ConversationWorkspaceState,
    strategy: ProviderImportStrategy,
    allowMetadataOnlyAttachments: Bool = false,
    skipStrictValidation: Bool = false,
    bestEffort: Bool = false
  ) async throws -> ConversationImportOutcome {
    guard imported.schemaVersion == ConversationWorkspaceState.currentSchemaVersion else {
      throw ProviderError.conversationVersionUnsupported(imported.schemaVersion)
    }
    if !skipStrictValidation && !bestEffort {
      try WorkspaceImportValidator.validateConversationWorkspace(
        imported,
        allowMetadataOnlyAttachments: allowMetadataOnlyAttachments
      )
    }

    // Validate and prepare every conversation BEFORE mutating or deleting local chats
    // so Replace mode never destroys existing data before imported chats are ready.
    struct PreparedImportItem {
      let sourceID: ConversationID
      let fingerprint: String
      let restored: ChatConversation
    }

    var preparedItems: [PreparedImportItem] = []
    preparedItems.reserveCapacity(imported.conversations.count)
    var skippedCount = 0

    for source in imported.conversations {
      if bestEffort {
        do {
          let restored = try Self.preparePortableConversation(source, bestEffort: true)
          let fingerprint = try Self.portableFingerprint(source)
          preparedItems.append(
            PreparedImportItem(sourceID: source.id, fingerprint: fingerprint, restored: restored)
          )
        } catch {
          skippedCount += 1
        }
      } else {
        let restored = try Self.preparePortableConversation(source, bestEffort: false)
        let fingerprint = try Self.portableFingerprint(source)
        preparedItems.append(
          PreparedImportItem(sourceID: source.id, fingerprint: fingerprint, restored: restored)
        )
      }
    }

    if bestEffort, !imported.conversations.isEmpty, preparedItems.isEmpty {
      throw ProviderError.invalidRequest("No valid chats could be restored from this backup.")
    }

    let replacing: Bool
    switch strategy {
    case .replaceExisting: replacing = true
    case .keepExisting: replacing = false
    }

    if replacing {
      try await deleteAllConversations()
    }

    let current = await allConversations()
    let existingByID = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
    var fingerprintToID: [String: ConversationID] = [:]
    if !replacing {
      for conversation in current {
        if let fingerprint = try? Self.portableFingerprint(conversation) {
          fingerprintToID[fingerprint] = conversation.id
        }
      }
    }

    var mapping: [ConversationID: ConversationID] = [:]
    var importedCount = 0
    var didImportAny = false
    var lastCommitError: Error?

    for item in preparedItems {
      if !replacing, let existing = existingByID[item.sourceID] {
        mapping[item.sourceID] = existing.id
        continue
      }

      if !replacing, let existingID = fingerprintToID[item.fingerprint] {
        mapping[item.sourceID] = existingID
        continue
      }

      if bestEffort {
        do {
          try await commitImportedConversation(item.restored)
          mapping[item.sourceID] = item.restored.id
          fingerprintToID[item.fingerprint] = item.restored.id
          importedCount += 1
          didImportAny = true
        } catch {
          skippedCount += 1
          lastCommitError = error
        }
      } else {
        try await commitImportedConversation(item.restored)
        mapping[item.sourceID] = item.restored.id
        fingerprintToID[item.fingerprint] = item.restored.id
        importedCount += 1
        didImportAny = true
      }
    }

    if bestEffort, importedCount == 0, let lastCommitError, mapping.isEmpty {
      throw lastCommitError
    }

    if didImportAny {
      try await flushImportedIndex()
      if isFullTextSearchEnabled {
        await reconcileSearchIndex()
      }
    }
    return ConversationImportOutcome(
      mapping: mapping,
      importedCount: importedCount,
      skippedCount: skippedCount
    )
  }

  private static func preparePortableConversation(
    _ source: ChatConversation,
    bestEffort: Bool
  ) throws -> ChatConversation {
    let trimmedTitle = source.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let title = trimmedTitle.isEmpty ? "New Chat" : trimmedTitle
    let draft = source.draftText?.isEmpty == true ? nil : source.draftText

    var restoredMessages: [ChatMessage] = []
    restoredMessages.reserveCapacity(source.messages.count)

    var index = 0
    while index < source.messages.count {
      let message = source.messages[index]
      guard message.role == .user else {
        index += 1
        continue
      }

      var trimmedUser = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
      let userAttachments = message.attachments ?? []
      if trimmedUser.isEmpty && userAttachments.isEmpty {
        if bestEffort {
          trimmedUser = Self.missingAttachmentFallbackContent
        } else {
          throw ProviderError.invalidMessages
        }
      }

      let userMessage = ChatMessage(
        role: .user,
        content: trimmedUser,
        attachments: userAttachments.isEmpty ? nil : userAttachments,
        createdAt: message.createdAt,
        updatedAt: message.updatedAt,
        status: .complete,
        providerID: message.providerID ?? source.providerID,
        accountID: message.accountID ?? source.accountID,
        modelID: message.modelID ?? source.modelID
      )
      restoredMessages.append(userMessage)

      let assistant = index + 1 < source.messages.count ? source.messages[index + 1] : nil
      if let assistant, assistant.role == .assistant {
        let assistantMessage: ChatMessage
        switch assistant.status {
        case .complete:
          assistantMessage = ChatMessage(
            role: .assistant,
            content: assistant.content,
            reasoning: assistant.reasoning,
            toolRounds: assistant.toolRounds,
            citations: assistant.citations,
            webSearches: assistant.webSearches,
            createdAt: assistant.createdAt,
            updatedAt: assistant.updatedAt,
            status: .complete,
            providerID: assistant.providerID ?? source.providerID,
            accountID: assistant.accountID ?? source.accountID,
            modelID: assistant.modelID ?? source.modelID,
            finishReason: assistant.finishReason,
            usage: assistant.usage,
            providerContinuation: assistant.providerContinuation,
            metadata: assistant.metadata,
            completionUncertain: false
          )
        case .cancelled:
          assistantMessage = ChatMessage(
            role: .assistant,
            content: assistant.content,
            reasoning: assistant.reasoning,
            toolRounds: assistant.toolRounds,
            citations: assistant.citations,
            webSearches: assistant.webSearches,
            createdAt: assistant.createdAt,
            updatedAt: assistant.updatedAt,
            status: .cancelled,
            providerID: assistant.providerID ?? source.providerID,
            accountID: assistant.accountID ?? source.accountID,
            modelID: assistant.modelID ?? source.modelID,
            finishReason: assistant.finishReason,
            usage: assistant.usage,
            metadata: assistant.metadata,
            completionUncertain: false
          )
        case .failed, .interrupted, .pending, .streaming:
          let description = assistant.errorDescription ?? "Imported generation did not complete."
          let error = ProviderError.invalidRequest(description)
          assistantMessage = ChatMessage(
            role: .assistant,
            content: assistant.content,
            reasoning: assistant.reasoning,
            toolRounds: assistant.toolRounds,
            citations: assistant.citations,
            webSearches: assistant.webSearches,
            createdAt: assistant.createdAt,
            updatedAt: assistant.updatedAt,
            status: .failed,
            providerID: assistant.providerID ?? source.providerID,
            accountID: assistant.accountID ?? source.accountID,
            modelID: assistant.modelID ?? source.modelID,
            finishReason: assistant.finishReason,
            usage: assistant.usage,
            metadata: assistant.metadata,
            errorCode: assistant.errorCode ?? String(describing: error),
            errorDescription: error.errorDescription ?? description,
            completionUncertain: false
          )
        }
        restoredMessages.append(assistantMessage)
        index += 2
      } else {
        restoredMessages.append(
          ChatMessage(
            role: .assistant,
            content: "",
            reasoning: "",
            createdAt: message.updatedAt,
            updatedAt: message.updatedAt,
            status: .cancelled,
            providerID: message.providerID ?? source.providerID,
            accountID: message.accountID ?? source.accountID,
            modelID: message.modelID ?? source.modelID,
            completionUncertain: false
          )
        )
        index += 1
      }
    }

    return ChatConversation(
      id: ConversationID(),
      title: title,
      createdAt: source.createdAt,
      updatedAt: source.updatedAt,
      providerID: source.providerID,
      accountID: source.accountID,
      modelID: source.modelID,
      systemPrompt: source.systemPrompt,
      options: source.options,
      messages: restoredMessages,
      lastContextOmittedMessageCount: max(0, source.lastContextOmittedMessageCount),
      draftText: draft
    )
  }

  private static func portableFingerprint(_ conversation: ChatConversation) throws -> String {
    let trimmedTitle = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let value = PortableConversationFingerprint(
      title: trimmedTitle.isEmpty ? "New Chat" : trimmedTitle,
      providerID: conversation.providerID,
      accountID: conversation.accountID,
      modelID: conversation.modelID,
      systemPrompt: conversation.systemPrompt,
      options: conversation.options,
      messages: conversation.messages.map { PortableMessageFingerprint($0, in: conversation) },
      lastContextOmittedMessageCount: max(0, conversation.lastContextOmittedMessageCount),
      draftText: conversation.draftText?.isEmpty == true ? nil : conversation.draftText
    )
    return try JSONEncoder.providerEncoderWithoutAttachmentData.encode(value).base64EncodedString()
  }
}

private struct PortableConversationFingerprint: Encodable {
  var title: String
  var providerID: ProviderID
  var accountID: ProviderAccountID
  var modelID: ModelID
  var systemPrompt: String
  var options: ProviderRequestOptions
  var messages: [PortableMessageFingerprint]
  var lastContextOmittedMessageCount: Int
  var draftText: String?
}

private struct PortableAttachmentFingerprint: Encodable {
  var id: String
  var kind: ChatAttachmentKind
  var filename: String
  var mimeType: String
  var byteCount: Int

  init(_ attachment: ChatAttachment) {
    id = attachment.id
    kind = attachment.kind
    filename = attachment.filename
    mimeType = attachment.mimeType
    byteCount = attachment.byteCount
  }
}

private struct PortableMessageFingerprint: Encodable {
  var role: ChatMessageRole
  var content: String
  var reasoning: String
  var attachments: [PortableAttachmentFingerprint]?
  var toolRounds: [ChatToolRound]?
  var citations: [ChatCitation]?
  var webSearches: [ChatWebSearchActivity]?
  var status: ChatMessageStatus
  var providerID: ProviderID?
  var accountID: ProviderAccountID?
  var modelID: ModelID?
  var finishReason: String?
  var usage: ProviderUsage?
  var providerContinuation: ProviderToolContinuation?
  var metadata: [String: String]
  var errorCode: String?
  var errorDescription: String?
  var completionUncertain: Bool?

  init(_ message: ChatMessage, in conversation: ChatConversation) {
    role = message.role
    content = message.role == .user
      ? message.content.trimmingCharacters(in: .whitespacesAndNewlines)
      : message.content
    reasoning = message.reasoning
    let mappedAttachments = message.attachments?.map(PortableAttachmentFingerprint.init)
    attachments = mappedAttachments?.isEmpty == true ? nil : mappedAttachments
    toolRounds = message.toolRounds
    citations = message.citations
    webSearches = message.webSearches
    status = switch message.status {
    case .complete: .complete
    case .cancelled: .cancelled
    case .failed, .interrupted, .pending, .streaming: .failed
    }
    providerID = message.providerID ?? conversation.providerID
    accountID = message.accountID ?? conversation.accountID
    modelID = message.modelID ?? conversation.modelID
    finishReason = message.finishReason
    usage = message.usage
    providerContinuation = status == .complete ? message.providerContinuation : nil
    metadata = message.metadata
    if status == .failed {
      let description = message.errorDescription ?? "Imported generation did not complete."
      let error = ProviderError.invalidRequest(description)
      errorCode = message.errorCode ?? String(describing: error)
      errorDescription = error.errorDescription ?? description
    } else {
      errorCode = nil
      errorDescription = nil
    }
    completionUncertain = false
  }
}
