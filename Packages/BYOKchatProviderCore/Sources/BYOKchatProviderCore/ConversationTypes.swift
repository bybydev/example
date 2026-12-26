import BYOKFiles
import Foundation

public struct ConversationID: RawRepresentable, Hashable, Codable, Sendable,
  ExpressibleByStringLiteral, CustomStringConvertible
{
  public let rawValue: String

  public init(rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
  public init() { self.rawValue = UUID().uuidString.lowercased() }
  public var description: String { rawValue }
}

public struct ChatMessageID: RawRepresentable, Hashable, Codable, Sendable,
  ExpressibleByStringLiteral, CustomStringConvertible
{
  public let rawValue: String

  public init(rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
  public init() { self.rawValue = UUID().uuidString.lowercased() }
  public var description: String { rawValue }
}

public enum ChatAttachmentKind: String, Codable, Sendable {
  case image
  case file
}

public struct ChatAttachment: Codable, Sendable, Equatable, Identifiable {
  public var id: String
  public var kind: ChatAttachmentKind
  public var filename: String
  public var mimeType: String
  public var data: Data
  public var declaredByteCount: Int?

  private enum CodingKeys: String, CodingKey {
    case id, kind, filename, mimeType, data, declaredByteCount
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    kind = try container.decode(ChatAttachmentKind.self, forKey: .kind)
    filename = try container.decode(String.self, forKey: .filename)
    mimeType = try container.decode(String.self, forKey: .mimeType)
    data = try container.decodeIfPresent(Data.self, forKey: .data) ?? Data()
    declaredByteCount = try container.decodeIfPresent(Int.self, forKey: .declaredByteCount)
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(kind, forKey: .kind)
    try container.encode(filename, forKey: .filename)
    try container.encode(mimeType, forKey: .mimeType)
    let embedsData = encoder.userInfo[.byokEmbedsAttachmentData] as? Bool ?? true
    if embedsData {
      try container.encode(data, forKey: .data)
    }
    try container.encodeIfPresent(declaredByteCount, forKey: .declaredByteCount)
  }

  public init(
    id: String = UUID().uuidString.lowercased(),
    kind: ChatAttachmentKind,
    filename: String,
    mimeType: String,
    data: Data,
    declaredByteCount: Int? = nil
  ) {
    self.id = id
    self.kind = kind
    self.filename = filename
    self.mimeType = mimeType
    self.data = data
    self.declaredByteCount = declaredByteCount
  }

  public var byteCount: Int { data.isEmpty ? (declaredByteCount ?? 0) : data.count }

  public var isImage: Bool {
    kind == .image || mimeType.lowercased().hasPrefix("image/")
  }

  public var isTextLike: Bool {
    guard !isImage else { return false }
    if mimeType.lowercased() == "text/plain" {
      return true
    }
    let detected = FileFormatSniffer.detect(
      filename: filename,
      mimeType: mimeType,
      data: data.isEmpty ? nil : data
    )
    return detected.isTextLike
  }

  public var utf8Text: String? {
    guard isTextLike else { return nil }
    if data.isEmpty { return "" }
    return TextEncodingDetector.decode(data)?.text
  }

  public var dataURL: String {
    "data:\(mimeType);base64,\(data.base64EncodedString())"
  }
}

public enum ChatMessageRole: String, Codable, Sendable {
  case user
  case assistant
}

public enum ChatMessageStatus: String, Codable, Sendable {
  case pending
  case streaming
  case complete
  case failed
  case cancelled
  case interrupted
}

public struct ChatCitation: Codable, Sendable, Equatable, Hashable, Identifiable {
  public var url: String
  public var title: String?
  public var snippet: String?
  public var startIndex: Int?
  public var endIndex: Int?

  public var id: String {
    if let startIndex, let endIndex {
      return "\(url)#\(startIndex)-\(endIndex)"
    }
    return url
  }

  public init(
    url: String,
    title: String? = nil,
    snippet: String? = nil,
    startIndex: Int? = nil,
    endIndex: Int? = nil
  ) {
    self.url = url
    self.title = title
    self.snippet = snippet
    self.startIndex = startIndex
    self.endIndex = endIndex
  }
}

/// Normalizes provider-specific citation text indices to canonical UTF-16 code-unit
/// offsets and resolves safe Markdown insertion positions that never split words
/// or multi-scalar characters (such as emojis).
public enum ChatCitationOffsets {
  /// Converts a Unicode scalar (code point) offset (OpenAI, xAI, OpenRouter, DeepSeek)
  /// into a UTF-16 code-unit offset in `text`.
  public static func utf16Offset(fromUnicodeScalarOffset offset: Int, in text: String) -> Int? {
    guard offset >= 0 else { return nil }
    let scalars = text.unicodeScalars
    if let scalarIdx = scalars.index(
      scalars.startIndex,
      offsetBy: offset,
      limitedBy: scalars.endIndex
    ) {
      return scalarIdx.utf16Offset(in: text)
    }
    // Fallback if a custom compatible provider already supplied a UTF-16 offset.
    if offset <= text.utf16.count {
      return offset
    }
    return nil
  }

  /// Converts a UTF-8 byte offset (Google Gemini `groundingSupports[].segment`)
  /// into a UTF-16 code-unit offset in `text`.
  public static func utf16Offset(fromUTF8Offset offset: Int, in text: String) -> Int? {
    guard offset >= 0 else { return nil }
    let utf8 = text.utf8
    guard let utf8Idx = utf8.index(
      utf8.startIndex,
      offsetBy: offset,
      limitedBy: utf8.endIndex
    ) else { return nil }
    if let same = utf8Idx.samePosition(in: text.utf16) {
      return text.utf16.distance(from: text.utf16.startIndex, to: same)
    }
    var cursor = utf8Idx
    while cursor < utf8.endIndex, cursor.samePosition(in: text.utf16) == nil {
      cursor = utf8.index(after: cursor)
    }
    guard let aligned = cursor.samePosition(in: text.utf16) else { return nil }
    return text.utf16.distance(from: text.utf16.startIndex, to: aligned)
  }

  /// Resolves a safe `String.Index` for inserting an inline citation marker in `markdown`.
  /// Assumes `citation.endIndex` is UTF-16, self-heals legacy persisted Unicode-scalar
  /// offsets when UTF-16 lands mid-word, and snaps past split words / trailing sentence punctuation.
  public static func resolvedInsertionIndex(
    for citation: ChatCitation,
    in markdown: String
  ) -> String.Index? {
    guard let rawEnd = citation.endIndex, rawEnd > 0, !markdown.isEmpty else { return nil }

    let utf16Candidate = alignedCharacterIndex(utf16Offset: rawEnd, in: markdown)
    let scalarCandidate = alignedCharacterIndex(unicodeScalarOffset: rawEnd, in: markdown)

    var chosen: String.Index
    if let utf16Candidate {
      if let scalarCandidate,
        scalarCandidate != utf16Candidate,
        isMidWord(utf16Candidate, in: markdown),
        !isMidWord(scalarCandidate, in: markdown)
      {
        chosen = scalarCandidate
      } else {
        chosen = utf16Candidate
      }
    } else if let scalarCandidate {
      chosen = scalarCandidate
    } else {
      return nil
    }

    chosen = snapToCleanBoundary(from: chosen, in: markdown)
    return chosen
  }

  private static func alignedCharacterIndex(utf16Offset offset: Int, in text: String) -> String.Index? {
    guard offset >= 0, offset <= text.utf16.count else { return nil }
    let utf16Idx = text.utf16.index(text.utf16.startIndex, offsetBy: offset)
    if let exact = utf16Idx.samePosition(in: text) {
      return exact
    }
    var cursor = utf16Idx
    while cursor < text.utf16.endIndex, cursor.samePosition(in: text) == nil {
      cursor = text.utf16.index(after: cursor)
    }
    return cursor.samePosition(in: text) ?? text.endIndex
  }

  private static func alignedCharacterIndex(
    unicodeScalarOffset offset: Int,
    in text: String
  ) -> String.Index? {
    guard offset >= 0 else { return nil }
    let scalars = text.unicodeScalars
    guard let scalarIdx = scalars.index(
      scalars.startIndex,
      offsetBy: offset,
      limitedBy: scalars.endIndex
    ) else { return nil }
    if let exact = scalarIdx.samePosition(in: text) {
      return exact
    }
    var cursor = scalarIdx
    while cursor < scalars.endIndex, cursor.samePosition(in: text) == nil {
      cursor = scalars.index(after: cursor)
    }
    return cursor.samePosition(in: text) ?? text.endIndex
  }

  private static func isWordCharacter(_ character: Character) -> Bool {
    character.isLetter || character.isNumber
  }

  private static func isMidWord(_ index: String.Index, in text: String) -> Bool {
    guard index > text.startIndex, index < text.endIndex else { return false }
    let prev = text[text.index(before: index)]
    let next = text[index]
    return isWordCharacter(prev) && isWordCharacter(next)
  }

  private static let trailingClosingPunctuation: Set<Character> = [
    ".", "!", "?", ",", ";", ":", "\"", "”", "'", "’", ")", "*", "_",
  ]

  private static func snapToCleanBoundary(from index: String.Index, in text: String) -> String.Index {
    var cursor = index

    // Never split an identifier/word in half.
    if isMidWord(cursor, in: text) {
      while cursor < text.endIndex, isWordCharacter(text[cursor]) {
        cursor = text.index(after: cursor)
      }
    }

    // If immediately followed by closing punctuation/emphasis right before whitespace or
    // end-of-line/string, step past it so citations sit cleanly after "boom." rather than "boom .".
    var lookahead = cursor
    while lookahead < text.endIndex, trailingClosingPunctuation.contains(text[lookahead]) {
      lookahead = text.index(after: lookahead)
    }
    if lookahead > cursor {
      if lookahead == text.endIndex || text[lookahead].isWhitespace {
        cursor = lookahead
      }
    }

    return cursor
  }
}

public enum ChatWebSearchStatus: String, Codable, Sendable, Equatable, Hashable {
  case searching
  case completed
  case failed
}

public enum ChatWebSearchActionKind: String, Codable, Sendable, Equatable, Hashable {
  case search
  case openPage
  case findInPage
}

public struct ChatWebSearchResult: Codable, Sendable, Equatable, Hashable, Identifiable {
  public var url: String
  public var title: String?

  public var id: String { url }

  public init(url: String, title: String? = nil) {
    self.url = url
    self.title = title
  }
}

public struct ChatWebSearchActivity: Codable, Sendable, Equatable, Hashable, Identifiable {
  public var id: String
  public var query: String?
  public var status: ChatWebSearchStatus
  public var resultCount: Int?
  public var results: [ChatWebSearchResult]?
  public var actionKind: ChatWebSearchActionKind?

  public init(
    id: String = UUID().uuidString.lowercased(),
    query: String? = nil,
    status: ChatWebSearchStatus = .searching,
    resultCount: Int? = nil,
    results: [ChatWebSearchResult]? = nil,
    actionKind: ChatWebSearchActionKind? = nil
  ) {
    self.id = id
    self.query = query
    self.status = status
    self.resultCount = resultCount
    self.results = results
    self.actionKind = actionKind
  }

  /// User-facing single-line status/history label shared across iOS and macOS timelines.
  public var displayLabel: String {
    let trimmedQuery = query?.trimmingCharacters(in: .whitespacesAndNewlines)
    let label = trimmedQuery?.isEmpty == false ? trimmedQuery : nil
    switch actionKind ?? .search {
    case .search:
      if status == .searching {
        if let label { return "Searching “\(label)”…" }
        return "Searching the web…"
      }
      if let label { return "Searched “\(label)”" }
      return status == .failed ? "Web search" : "Searched the web"
    case .openPage:
      let pageLabel = label ?? results?.first.flatMap { Self.compactHostLabel(for: $0.url) }
      if status == .searching {
        if let pageLabel { return "Opening \(pageLabel)…" }
        return "Opening page…"
      }
      if let pageLabel { return "Opened \(pageLabel)" }
      return status == .failed ? "Open page" : "Opened page"
    case .findInPage:
      if status == .searching {
        if let label { return "Finding “\(label)”…" }
        return "Searching page…"
      }
      if let label { return "Searched page for “\(label)”" }
      return status == .failed ? "Find in page" : "Searched page"
    }
  }

  public static func compactHostLabel(for rawURL: String) -> String? {
    let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    if let host = URLComponents(string: trimmed)?.host, !host.isEmpty {
      return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
    return trimmed
  }

  /// Deduplicates search results by normalized URL while preserving order
  /// and filling in a missing title if a later duplicate provides one.
  public static func deduplicatedResults(_ results: [ChatWebSearchResult]) -> [ChatWebSearchResult] {
    var output: [ChatWebSearchResult] = []
    var indexByKey: [String: Int] = [:]
    for raw in results {
      let trimmedURL = raw.url.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmedURL.isEmpty else { continue }
      let trimmedTitle = raw.title?.trimmingCharacters(in: .whitespacesAndNewlines)
      let normalizedTitle = trimmedTitle?.isEmpty == false ? trimmedTitle : nil
      let key = normalizedDeduplicationKey(for: trimmedURL)
      if let existingIndex = indexByKey[key] {
        if output[existingIndex].title == nil, let normalizedTitle {
          output[existingIndex].title = normalizedTitle
        }
      } else {
        indexByKey[key] = output.count
        output.append(ChatWebSearchResult(url: trimmedURL, title: normalizedTitle))
      }
    }
    return output
  }

  /// Merges a newer update for the same search activity ID into an existing entry.
  public func merging(_ newer: ChatWebSearchActivity) -> ChatWebSearchActivity {
    var merged = self
    if let query = newer.query, !query.isEmpty { merged.query = query }
    if let actionKind = newer.actionKind { merged.actionKind = actionKind }
    merged.status = newer.status
    if let incomingResults = newer.results, !incomingResults.isEmpty {
      let combined = Self.deduplicatedResults((merged.results ?? []) + incomingResults)
      merged.results = combined.isEmpty ? nil : combined
      if let combinedCount = merged.results?.count {
        merged.resultCount = combinedCount
      }
    } else if let count = newer.resultCount {
      merged.resultCount = count
    }
    return merged
  }

  private static func normalizedDeduplicationKey(for rawURL: String) -> String {
    guard var components = URLComponents(string: rawURL) else {
      return rawURL.lowercased()
    }
    components.scheme = components.scheme?.lowercased()
    components.host = components.host?.lowercased()
    components.fragment = nil
    if components.path == "/" {
      components.path = ""
    }
    return components.string ?? rawURL.lowercased()
  }
}

public struct ChatMessage: Codable, Sendable, Equatable, Identifiable {
  public var id: ChatMessageID
  public var role: ChatMessageRole
  public var content: String
  public var reasoning: String
  public var attachments: [ChatAttachment]?
  public var toolRounds: [ChatToolRound]?
  public var citations: [ChatCitation]?
  public var webSearches: [ChatWebSearchActivity]?
  public var createdAt: Date
  public var updatedAt: Date
  public var status: ChatMessageStatus
  public var providerID: ProviderID?
  public var accountID: ProviderAccountID?
  public var modelID: ModelID?
  public var finishReason: String?
  public var usage: ProviderUsage?
  public var providerContinuation: ProviderToolContinuation?
  public var metadata: [String: String]
  public var errorCode: String?
  public var errorDescription: String?
  public var completionUncertain: Bool?

  public init(
    id: ChatMessageID = .init(),
    role: ChatMessageRole,
    content: String = "",
    reasoning: String = "",
    attachments: [ChatAttachment]? = nil,
    toolRounds: [ChatToolRound]? = nil,
    citations: [ChatCitation]? = nil,
    webSearches: [ChatWebSearchActivity]? = nil,
    createdAt: Date = .now,
    updatedAt: Date = .now,
    status: ChatMessageStatus,
    providerID: ProviderID? = nil,
    accountID: ProviderAccountID? = nil,
    modelID: ModelID? = nil,
    finishReason: String? = nil,
    usage: ProviderUsage? = nil,
    providerContinuation: ProviderToolContinuation? = nil,
    metadata: [String: String] = [:],
    errorCode: String? = nil,
    errorDescription: String? = nil,
    completionUncertain: Bool? = nil
  ) {
    self.id = id
    self.role = role
    self.content = content
    self.reasoning = reasoning
    self.attachments = attachments
    self.toolRounds = toolRounds
    self.citations = citations
    self.webSearches = webSearches
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.status = status
    self.providerID = providerID
    self.accountID = accountID
    self.modelID = modelID
    self.finishReason = finishReason
    self.usage = usage
    self.providerContinuation = providerContinuation
    self.metadata = metadata
    self.errorCode = errorCode
    self.errorDescription = errorDescription
    self.completionUncertain = completionUncertain
  }

  public var requiresRegenerationConfirmation: Bool { completionUncertain == true }
}

public struct ChatConversation: Codable, Sendable, Equatable, Identifiable {
  public var id: ConversationID
  public var title: String
  public var createdAt: Date
  public var updatedAt: Date
  public var providerID: ProviderID
  public var accountID: ProviderAccountID
  public var modelID: ModelID
  public var systemPrompt: String
  public var options: ProviderRequestOptions
  public var messages: [ChatMessage]
  public var lastContextOmittedMessageCount: Int
  public var draftText: String?

  /// Opt-in ownership for iOS new-chat cleanup. Older/imported/macOS records
  /// leave this nil. A persisted user message always takes precedence.
  public var isIOSNewChat: Bool?

  /// Present only on the lightweight conversation objects synthesized from
  /// `index.json`. Full conversation shards leave these nil.
  public var indexedMessageCount: Int?
  public var indexedLastMessagePreview: String?

  public init(
    id: ConversationID = .init(),
    title: String = "New Chat",
    createdAt: Date = .now,
    updatedAt: Date = .now,
    providerID: ProviderID,
    accountID: ProviderAccountID,
    modelID: ModelID,
    systemPrompt: String = "",
    options: ProviderRequestOptions = .init(),
    messages: [ChatMessage] = [],
    lastContextOmittedMessageCount: Int = 0,
    draftText: String? = nil,
    isIOSNewChat: Bool? = nil,
    indexedMessageCount: Int? = nil,
    indexedLastMessagePreview: String? = nil
  ) {
    self.id = id
    self.title = title
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.providerID = providerID
    self.accountID = accountID
    self.modelID = modelID
    self.systemPrompt = systemPrompt
    self.options = options
    self.messages = messages
    self.lastContextOmittedMessageCount = lastContextOmittedMessageCount
    self.draftText = draftText
    self.isIOSNewChat = isIOSNewChat
    self.indexedMessageCount = indexedMessageCount
    self.indexedLastMessagePreview = indexedLastMessagePreview
  }

  public var messageCount: Int { indexedMessageCount ?? messages.count }

  public var lastMessagePreview: String? {
    if let indexedLastMessagePreview { return indexedLastMessagePreview }
    return messages.last(where: { !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?
      .content
  }
}

/// Versioned envelope for one authoritative conversation shard. Version fields
/// are intentionally outside `ChatConversation` so readers can reject newer
/// formats before attempting to decode the conversation payload.
public struct ConversationShardRecord: Codable, Sendable, Equatable {
  public static let currentSchemaVersion = 1
  public static let currentReaderVersion = 1

  public var schemaVersion: Int
  public var minimumReaderVersion: Int
  public var conversation: ChatConversation

  public init(
    schemaVersion: Int = Self.currentSchemaVersion,
    minimumReaderVersion: Int = Self.currentReaderVersion,
    conversation: ChatConversation
  ) {
    self.schemaVersion = schemaVersion
    self.minimumReaderVersion = minimumReaderVersion
    self.conversation = conversation
  }
}

public struct ConversationWorkspaceState: Codable, Sendable, Equatable {
  public static let currentSchemaVersion = 1

  public var schemaVersion: Int
  public var conversations: [ChatConversation]
  public var tombstones: [String: Date]

  public init(
    schemaVersion: Int = Self.currentSchemaVersion,
    conversations: [ChatConversation] = [],
    tombstones: [String: Date] = [:]
  ) {
    self.schemaVersion = schemaVersion
    self.conversations = conversations
    self.tombstones = tombstones
  }

  private enum CodingKeys: String, CodingKey {
    case schemaVersion, conversations, tombstones
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
      ?? Self.currentSchemaVersion
    conversations = try container.decodeIfPresent([ChatConversation].self, forKey: .conversations) ?? []
    tombstones = try container.decodeIfPresent([String: Date].self, forKey: .tombstones) ?? [:]
  }
}

/// Compact message metadata kept in index.json for analytics and attachment
/// history without storing message content/reasoning/tool payloads there.
public struct ConversationIndexMessage: Codable, Sendable, Equatable {
  private static let retainedBillingMetadataKeys: Set<String> = [
    ChatBilling.completenessKey,
    ChatBilling.requestsKey,
    ChatBilling.reportedCostCompleteKey,
    ChatBilling.unsupportedContextKey,
    ChatBilling.scopedProviderCostKey,
    ChatBilling.costKey,
    ChatBilling.accuracyKey,
    ChatBilling.inputPriceKey,
    ChatBilling.outputPriceKey,
    ChatBilling.modelRequestCountKey,
    ChatBilling.toolCallCountKey,
  ]

  public var id: ChatMessageID
  public var role: ChatMessageRole
  public var createdAt: Date
  public var updatedAt: Date
  public var status: ChatMessageStatus
  public var providerID: ProviderID?
  public var accountID: ProviderAccountID?
  public var modelID: ModelID?
  public var usage: ProviderUsage?
  public var metadata: [String: String]
  public var attachments: [ChatAttachment]?

  public init(message: ChatMessage) {
    id = message.id
    role = message.role
    createdAt = message.createdAt
    updatedAt = message.updatedAt
    status = message.status
    providerID = message.providerID
    accountID = message.accountID
    modelID = message.modelID
    usage = message.usage

    if message.role == .assistant {
      var compactMetadata: [String: String] = [:]
      for (key, value) in message.metadata where Self.retainedBillingMetadataKeys.contains(key) {
        compactMetadata[key] = value
      }
      if compactMetadata[ChatBilling.modelRequestCountKey] == nil,
        message.status == .complete
      {
        compactMetadata[ChatBilling.modelRequestCountKey] = String(
          max(1, (message.toolRounds?.count ?? 0) + 1)
        )
      }
      if compactMetadata[ChatBilling.toolCallCountKey] == nil {
        let count = (message.toolRounds ?? []).reduce(0) { $0 + $1.calls.count }
        compactMetadata[ChatBilling.toolCallCountKey] = String(count)
      }
      metadata = compactMetadata
    } else {
      metadata = [:]
    }

    attachments = message.attachments?.map { attachment in
      var value = attachment
      if value.declaredByteCount == nil, !value.data.isEmpty {
        value.declaredByteCount = value.data.count
      }
      value.data = Data()
      return value
    }
  }

  public var summaryMessage: ChatMessage {
    ChatMessage(
      id: id,
      role: role,
      attachments: attachments,
      createdAt: createdAt,
      updatedAt: updatedAt,
      status: status,
      providerID: providerID,
      accountID: accountID,
      modelID: modelID,
      usage: usage,
      metadata: metadata
    )
  }
}

/// Lightweight list metadata for one sharded conversation. It deliberately
/// omits message content/reasoning while retaining compact per-message usage
/// and attachment metadata needed by existing analytics/library surfaces.
public struct ConversationIndexEntry: Codable, Sendable, Equatable, Identifiable {
  /// Maximum characters stored in `index.json` for list previews and draft
  /// snippets so multi-year indexes stay lightweight even when replies or
  /// drafts are tens of kilobytes long.
  public static let maxPreviewLength = 240

  public var id: ConversationID
  public var title: String
  public var createdAt: Date
  public var updatedAt: Date
  public var providerID: ProviderID
  public var accountID: ProviderAccountID
  public var modelID: ModelID
  public var draftText: String?
  public var isIOSNewChat: Bool?
  public var messageCount: Int
  public var lastMessagePreview: String?
  public var messages: [ConversationIndexMessage]
  public var referencedAttachmentIDs: [String]
  public var shardSchemaVersion: Int
  public var minimumReaderVersion: Int

  public init(conversation: ChatConversation) {
    id = conversation.id
    title = conversation.title
    createdAt = conversation.createdAt
    updatedAt = conversation.updatedAt
    providerID = conversation.providerID
    accountID = conversation.accountID
    modelID = conversation.modelID
    draftText = conversation.draftText.map(Self.truncatedPreview)
    isIOSNewChat = conversation.isIOSNewChat
    messageCount = conversation.messages.count
    lastMessagePreview = conversation.messages.last(where: {
      !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }).map { Self.truncatedPreview($0.content) }
    messages = conversation.messages.map(ConversationIndexMessage.init)
    referencedAttachmentIDs = Array(
      Set(
        conversation.messages.flatMap { message in
          (message.attachments ?? []).map(\.id)
        }
      )
    ).sorted()
    shardSchemaVersion = ConversationShardRecord.currentSchemaVersion
    minimumReaderVersion = ConversationShardRecord.currentReaderVersion
  }

  public static func truncatedPreview(_ raw: String) -> String {
    guard raw.count > maxPreviewLength else { return raw }
    let capped = String(raw.prefix(maxPreviewLength - 1))
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return capped + "…"
  }

  public var summaryConversation: ChatConversation {
    ChatConversation(
      id: id,
      title: title,
      createdAt: createdAt,
      updatedAt: updatedAt,
      providerID: providerID,
      accountID: accountID,
      modelID: modelID,
      messages: messages.map(\.summaryMessage),
      draftText: draftText,
      isIOSNewChat: isIOSNewChat,
      indexedMessageCount: messageCount,
      indexedLastMessagePreview: lastMessagePreview
    )
  }
}

/// Startup catalog for the sharded layout. Version 2 is intentionally rich
/// enough that normal launch never needs to decode conversation shards.
public struct ConversationIndexState: Codable, Sendable, Equatable {
  public static let currentSchemaVersion = 2

  public var schemaVersion: Int
  public var entries: [ConversationIndexEntry]
  public var tombstones: [String: Date]

  public init(
    schemaVersion: Int = Self.currentSchemaVersion,
    entries: [ConversationIndexEntry] = [],
    tombstones: [String: Date] = [:]
  ) {
    self.schemaVersion = schemaVersion
    self.entries = entries
    self.tombstones = tombstones
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // Missing schemaVersion is an old index, never silently treated as v2.
    schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
    entries = try container.decodeIfPresent([ConversationIndexEntry].self, forKey: .entries) ?? []
    tombstones = try container.decodeIfPresent([String: Date].self, forKey: .tombstones) ?? [:]
  }
}

public enum ConversationSearchMatchRole: String, Codable, Sendable {
  case title
  case user
  case assistant
}

public struct ConversationSearchResult: Sendable, Equatable, Identifiable {
  public var conversationID: ConversationID
  public var messageID: ChatMessageID?
  public var role: ConversationSearchMatchRole
  public var title: String
  public var snippet: String
  public var updatedAt: Date

  public var id: String {
    "\(conversationID.rawValue)::\(messageID?.rawValue ?? "title")"
  }

  public init(
    conversationID: ConversationID,
    messageID: ChatMessageID?,
    role: ConversationSearchMatchRole,
    title: String,
    snippet: String,
    updatedAt: Date
  ) {
    self.conversationID = conversationID
    self.messageID = messageID
    self.role = role
    self.title = title
    self.snippet = snippet
    self.updatedAt = updatedAt
  }
}

public struct ChatHistoryMutation: Sendable, Equatable {
  public var turn: ChatTurnStart
  public var removedMessageCount: Int

  public init(turn: ChatTurnStart, removedMessageCount: Int) {
    self.turn = turn
    self.removedMessageCount = removedMessageCount
  }
}

public struct ChatContextResult: Sendable, Equatable {
  public var messages: [ProviderMessage]
  public var omittedMessageCount: Int
  public var estimatedInputTokens: Int

  public init(
    messages: [ProviderMessage],
    omittedMessageCount: Int,
    estimatedInputTokens: Int
  ) {
    self.messages = messages
    self.omittedMessageCount = omittedMessageCount
    self.estimatedInputTokens = estimatedInputTokens
  }
}

public struct ChatTurnStart: Sendable, Equatable {
  public var conversationID: ConversationID
  public var userMessage: ChatMessage
  public var assistantMessage: ChatMessage

  public init(
    conversationID: ConversationID,
    userMessage: ChatMessage,
    assistantMessage: ChatMessage
  ) {
    self.conversationID = conversationID
    self.userMessage = userMessage
    self.assistantMessage = assistantMessage
  }
}

public enum ChatRuntimeEvent: Sendable, Equatable {
  case turnStarted(ChatTurnStart)
  case textDelta(messageID: ChatMessageID, value: String)
  case reasoningDelta(messageID: ChatMessageID, value: String)
  case webSearchActivity(messageID: ChatMessageID, value: ChatWebSearchActivity)
  case usage(messageID: ChatMessageID, value: ProviderUsage)
  case toolCallsStarted(messageID: ChatMessageID, value: [ChatToolCall])
  case toolRound(messageID: ChatMessageID, value: ChatToolRound)
  case completed(ChatMessage)
  case cancelled(ChatMessage)
  case failed(ChatMessage)
}
