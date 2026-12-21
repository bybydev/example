import Foundation

/// Identifiers for client-side built-in tools shipped in `BYOKchatProviderCore`.
public enum BuiltInToolID: String, Codable, CaseIterable, Hashable, Sendable, Identifiable {
  case fetchURL = "fetch_url"
  case runJS = "run_js"
  case manageMemory = "manage_memory"
  case searchConversations = "search_conversations"
  case readConversationExcerpt = "read_conversation_excerpt"

  public var id: String { rawValue }
}

/// Static presentation and policy metadata for a built-in client tool.
public struct BuiltInToolDescriptor: Sendable, Equatable, Identifiable {
  public let id: BuiltInToolID
  public let displayName: String
  public let symbolName: String
  public let description: String
  public let defaultEnabled: Bool
  public let requiresModelTools: Bool
  /// Whether this tool is surfaced as a per-chat toggle in `Tools → Built-in`.
  /// Ambient tools with `isUserConfigurable == false` stay always-on when enabled by feature flag.
  public let isUserConfigurable: Bool

  public init(
    id: BuiltInToolID,
    displayName: String,
    symbolName: String,
    description: String,
    defaultEnabled: Bool,
    requiresModelTools: Bool,
    isUserConfigurable: Bool = true
  ) {
    self.id = id
    self.displayName = displayName
    self.symbolName = symbolName
    self.description = description
    self.defaultEnabled = defaultEnabled
    self.requiresModelTools = requiresModelTools
    self.isUserConfigurable = isUserConfigurable
  }

  public static let fetchURL = BuiltInToolDescriptor(
    id: .fetchURL,
    displayName: "Web Fetch",
    symbolName: "doc.text.magnifyingglass",
    description: "Lets the model read public webpages you link or reference. Runs locally with no search fee.",
    defaultEnabled: true,
    requiresModelTools: true,
    isUserConfigurable: false
  )

  public static let runJS = BuiltInToolDescriptor(
    id: .runJS,
    displayName: "JavaScript",
    symbolName: "chevron.left.forwardslash.chevron.right",
    description: "Runs sandboxed local JavaScript for exact math, date calculations, regex, and data transforms.",
    defaultEnabled: true,
    requiresModelTools: true,
    isUserConfigurable: false
  )

  public static let manageMemory = BuiltInToolDescriptor(
    id: .manageMemory,
    displayName: "Memory",
    symbolName: "brain",
    description: "Saves, updates, or deletes durable user facts and preferences stored locally across all providers.",
    defaultEnabled: false,
    requiresModelTools: true,
    isUserConfigurable: false
  )

  public static let searchConversations = BuiltInToolDescriptor(
    id: .searchConversations,
    displayName: "Past Chats",
    symbolName: "magnifyingglass",
    description: "Searches past conversations locally using Pro full-text search.",
    defaultEnabled: false,
    requiresModelTools: true,
    isUserConfigurable: false
  )

  public static let readConversationExcerpt = BuiltInToolDescriptor(
    id: .readConversationExcerpt,
    displayName: "Past Chats",
    symbolName: "text.magnifyingglass",
    description: "Reads a bounded text excerpt from a matched past conversation.",
    defaultEnabled: false,
    requiresModelTools: true,
    isUserConfigurable: false
  )

  public static let all: [BuiltInToolDescriptor] = [
    .fetchURL,
    .runJS,
    .manageMemory,
    .searchConversations,
    .readConversationExcerpt,
  ]

  public static var userConfigurable: [BuiltInToolDescriptor] {
    all.filter(\.isUserConfigurable)
  }

  public static func descriptor(for id: BuiltInToolID) -> BuiltInToolDescriptor {
    switch id {
    case .fetchURL:
      return .fetchURL
    case .runJS:
      return .runJS
    case .manageMemory:
      return .manageMemory
    case .searchConversations:
      return .searchConversations
    case .readConversationExcerpt:
      return .readConversationExcerpt
    }
  }

  /// Resolves a user-facing display name when `toolName` matches a built-in tool.
  public static func displayName(forToolName toolName: String) -> String? {
    guard let id = BuiltInToolID(rawValue: toolName) else { return nil }
    return descriptor(for: id).displayName
  }
}

/// Conversation-scoped executor for built-in client tools (such as `fetch_url`),
/// optionally delegating non-built-in local tools to an extra `ToolRuntime`.
public actor BuiltInToolRuntime: ChatConversationToolExecuting {
  private let conversations: ConversationStore
  private let extraLocalRuntime: (any ChatConversationToolExecuting)?
  private let webFetchTool: BuiltInWebFetchTool
  private var isWebFetchEnabledProvider: @Sendable () async -> Bool
  private let runJSTool: BuiltInRunJSTool
  private let runJSEnabled: Bool
  private let memoryStore: MemoryStore?
  private let memoryEnabled: Bool
  private let memoryTool: BuiltInMemoryTool
  private let conversationSearchTool: BuiltInConversationSearchTool
  private let isPastChatSearchAllowed: @Sendable () async -> Bool

  public init(
    conversations: ConversationStore,
    extraLocalRuntime: (any ChatConversationToolExecuting)? = nil,
    webFetchTool: BuiltInWebFetchTool = BuiltInWebFetchTool(),
    isWebFetchEnabled: (@Sendable () async -> Bool)? = nil,
    runJSTool: BuiltInRunJSTool = BuiltInRunJSTool(),
    runJSEnabled: Bool = BYOKFeatureFlags.builtInRunJS,
    memoryStore: MemoryStore? = nil,
    memoryEnabled: Bool = BYOKFeatureFlags.memory,
    memoryTool: BuiltInMemoryTool = BuiltInMemoryTool(),
    conversationSearchTool: BuiltInConversationSearchTool = BuiltInConversationSearchTool(),
    isPastChatSearchAllowed: (@Sendable () async -> Bool)? = nil
  ) {
    self.conversations = conversations
    self.extraLocalRuntime = extraLocalRuntime
    self.webFetchTool = webFetchTool
    self.isWebFetchEnabledProvider = isWebFetchEnabled ?? { true }
    self.runJSTool = runJSTool
    self.runJSEnabled = runJSEnabled
    self.memoryStore = memoryStore
    self.memoryEnabled = memoryEnabled
    self.memoryTool = memoryTool
    self.conversationSearchTool = conversationSearchTool
    self.isPastChatSearchAllowed = isPastChatSearchAllowed
      ?? { [conversations] in await conversations.fullTextSearchEnabled() }
  }

  public func setWebFetchEnabled(_ enabled: Bool) {
    isWebFetchEnabledProvider = { enabled }
  }

  public func setWebFetchEnabledProvider(_ provider: @escaping @Sendable () async -> Bool) {
    isWebFetchEnabledProvider = provider
  }

  public func availableTools(conversationID: ConversationID) async -> [ChatToolDefinition] {
    var tools: [ChatToolDefinition] = []
    if await isWebFetchEnabled(conversationID: conversationID) {
      tools.append(BuiltInWebFetchTool.definition)
    }
    if await isRunJSEnabled(conversationID: conversationID) {
      tools.append(BuiltInRunJSTool.definition)
    }
    if await isSavedMemoriesEnabled(conversationID: conversationID) {
      tools.append(BuiltInMemoryTool.definition)
    }
    if await isReferencePastChatsEnabled(conversationID: conversationID) {
      tools.append(BuiltInConversationSearchTool.searchDefinition)
      tools.append(BuiltInConversationSearchTool.readExcerptDefinition)
    }
    if let extraLocalRuntime {
      let existingNames = Set(tools.map(\.name))
      let extraTools = await extraLocalRuntime.availableTools(conversationID: conversationID)
      for tool in extraTools where !existingNames.contains(tool.name) {
        tools.append(tool)
      }
    }
    return tools.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
  }

  public func execute(
    _ call: ChatToolCall,
    conversationID: ConversationID
  ) async -> ChatToolResult {
    if call.name == BuiltInToolID.fetchURL.rawValue {
      guard await isWebFetchEnabled(conversationID: conversationID) else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("Web Fetch is disabled."),
          isError: true
        )
      }
      return await webFetchTool.execute(call)
    }

    if call.name == BuiltInToolID.runJS.rawValue {
      guard await isRunJSEnabled(conversationID: conversationID) else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("JavaScript execution is not available for this chat."),
          isError: true
        )
      }
      return await runJSTool.execute(call)
    }

    if call.name == BuiltInToolID.manageMemory.rawValue {
      guard await isSavedMemoriesEnabled(conversationID: conversationID), let memoryStore else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("Saved Memories is disabled."),
          isError: true
        )
      }
      return await memoryTool.execute(call, memoryStore: memoryStore)
    }

    if call.name == BuiltInToolID.searchConversations.rawValue {
      guard await isReferencePastChatsEnabled(conversationID: conversationID) else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("Reference Past Chats is disabled or requires BYOK Pro."),
          isError: true
        )
      }
      return await conversationSearchTool.executeSearch(
        call,
        currentConversationID: conversationID,
        conversations: conversations
      )
    }

    if call.name == BuiltInToolID.readConversationExcerpt.rawValue {
      guard await isReferencePastChatsEnabled(conversationID: conversationID) else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("Reference Past Chats is disabled or requires BYOK Pro."),
          isError: true
        )
      }
      return await conversationSearchTool.executeReadExcerpt(
        call,
        currentConversationID: conversationID,
        conversations: conversations
      )
    }

    if let extraLocalRuntime {
      return await extraLocalRuntime.execute(call, conversationID: conversationID)
    }

    return ChatToolResult(
      callID: call.id,
      name: call.name,
      content: .string("Tool not found: \(call.name)"),
      isError: true
    )
  }

  private func isRunJSEnabled(conversationID: ConversationID) async -> Bool {
    guard runJSEnabled, BuiltInRunJSTool.isSupportedOnCurrentPlatform else {
      return false
    }
    guard let conversation = try? await conversations.conversation(id: conversationID) else {
      return false
    }
    return !StarterPreviewTarget.isStarterConversation(conversation)
  }

  private func isSavedMemoriesEnabled(conversationID: ConversationID) async -> Bool {
    guard memoryEnabled, let memoryStore else { return false }
    guard await memoryStore.settings().savedMemoriesEnabled else { return false }
    guard let conversation = try? await conversations.conversation(id: conversationID) else {
      return false
    }
    return !StarterPreviewTarget.isStarterConversation(conversation)
  }

  private func isReferencePastChatsEnabled(conversationID: ConversationID) async -> Bool {
    guard memoryEnabled, let memoryStore else { return false }
    guard await memoryStore.settings().referencePastChatsEnabled else { return false }
    guard await isPastChatSearchAllowed() else { return false }
    guard let conversation = try? await conversations.conversation(id: conversationID) else {
      return false
    }
    return !StarterPreviewTarget.isStarterConversation(conversation)
  }

  private func isWebFetchEnabled(conversationID: ConversationID) async -> Bool {
    guard await isWebFetchEnabledProvider() else {
      return false
    }
    guard let conversation = try? await conversations.conversation(id: conversationID) else {
      return false
    }
    return !StarterPreviewTarget.isStarterConversation(conversation)
  }
}
