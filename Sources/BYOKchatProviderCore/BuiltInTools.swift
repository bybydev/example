import Foundation

/// Identifiers for client-side built-in tools shipped in `BYOKchatProviderCore`.
public enum BuiltInToolID: String, Codable, CaseIterable, Hashable, Sendable, Identifiable {
  case fetchURL = "fetch_url"
  case runJS = "run_js"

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
    isUserConfigurable: true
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

  public static let all: [BuiltInToolDescriptor] = [
    .fetchURL,
    .runJS,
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
  private let runJSTool: BuiltInRunJSTool
  private let runJSEnabled: Bool

  public init(
    conversations: ConversationStore,
    extraLocalRuntime: (any ChatConversationToolExecuting)? = nil,
    webFetchTool: BuiltInWebFetchTool = BuiltInWebFetchTool(),
    runJSTool: BuiltInRunJSTool = BuiltInRunJSTool(),
    runJSEnabled: Bool = BYOKFeatureFlags.builtInRunJS
  ) {
    self.conversations = conversations
    self.extraLocalRuntime = extraLocalRuntime
    self.webFetchTool = webFetchTool
    self.runJSTool = runJSTool
    self.runJSEnabled = runJSEnabled
  }

  public func availableTools(conversationID: ConversationID) async -> [ChatToolDefinition] {
    var tools: [ChatToolDefinition] = []
    if await isToolEnabled(.fetchURL, conversationID: conversationID) {
      tools.append(BuiltInWebFetchTool.definition)
    }
    if await isRunJSEnabled(conversationID: conversationID) {
      tools.append(BuiltInRunJSTool.definition)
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
      guard await isToolEnabled(.fetchURL, conversationID: conversationID) else {
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .string("Web Fetch is disabled for this chat."),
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

  private func isToolEnabled(
    _ id: BuiltInToolID,
    conversationID: ConversationID
  ) async -> Bool {
    guard let conversation = try? await conversations.conversation(id: conversationID) else {
      return false
    }
    guard !StarterPreviewTarget.isStarterConversation(conversation) else {
      return false
    }
    return conversation.options.isBuiltInToolEnabled(id)
  }
}
