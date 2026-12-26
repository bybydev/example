import Foundation

public enum LocalNotificationSurface: String, Equatable, Sendable {
  case main
  case quickChat
}

public struct LocalNotificationPreferences: Equatable, Sendable {
  public var isEnabled: Bool
  public var notifyOnTurnCompleted: Bool
  public var notifyOnActionRequired: Bool
  public var notifyOnTurnFailed: Bool
  public var playSound: Bool

  public init(
    isEnabled: Bool = false,
    notifyOnTurnCompleted: Bool = true,
    notifyOnActionRequired: Bool = true,
    notifyOnTurnFailed: Bool = true,
    playSound: Bool = true
  ) {
    self.isEnabled = isEnabled
    self.notifyOnTurnCompleted = notifyOnTurnCompleted
    self.notifyOnActionRequired = notifyOnActionRequired
    self.notifyOnTurnFailed = notifyOnTurnFailed
    self.playSound = playSound
  }
}

public enum LocalNotificationActionKind: String, Equatable, Sendable {
  case approval
  case elicitation
}

public enum LocalNotificationEvent: Equatable, Sendable {
  case turnCompleted
  case actionRequired(kind: LocalNotificationActionKind, requestID: String)
  case turnFailed
}

public struct LocalNotificationContext: Equatable, Sendable {
  public var isAppInBackground: Bool
  public var allowForegroundOtherConversations: Bool
  public var isMainWindowVisible: Bool
  public var visibleMainConversationID: ConversationID?
  public var isQuickChatVisible: Bool
  public var quickChatIsTemporary: Bool
  public var visibleQuickChatConversationID: ConversationID?
  public var surface: LocalNotificationSurface
  public var isTemporaryConversation: Bool
  public var turnDurationSeconds: TimeInterval?
  public var minimumCompletionDurationSeconds: TimeInterval

  public init(
    isAppInBackground: Bool,
    allowForegroundOtherConversations: Bool = false,
    isMainWindowVisible: Bool = false,
    visibleMainConversationID: ConversationID? = nil,
    isQuickChatVisible: Bool = false,
    quickChatIsTemporary: Bool = false,
    visibleQuickChatConversationID: ConversationID? = nil,
    surface: LocalNotificationSurface = .main,
    isTemporaryConversation: Bool = false,
    turnDurationSeconds: TimeInterval? = nil,
    minimumCompletionDurationSeconds: TimeInterval = LocalNotificationPolicy
      .defaultMinimumCompletionDurationSeconds
  ) {
    self.isAppInBackground = isAppInBackground
    self.allowForegroundOtherConversations = allowForegroundOtherConversations
    self.isMainWindowVisible = isMainWindowVisible
    self.visibleMainConversationID = visibleMainConversationID
    self.isQuickChatVisible = isQuickChatVisible
    self.quickChatIsTemporary = quickChatIsTemporary
    self.visibleQuickChatConversationID = visibleQuickChatConversationID
    self.surface = surface
    self.isTemporaryConversation = isTemporaryConversation
    self.turnDurationSeconds = turnDurationSeconds
    self.minimumCompletionDurationSeconds = minimumCompletionDurationSeconds
  }
}

public struct LocalNotificationPayload: Equatable, Sendable {
  public let identifier: String
  public let threadIdentifier: String
  public let title: String
  public let body: String
  public let playSound: Bool
  public let userInfo: [String: String]

  public init(
    identifier: String,
    threadIdentifier: String,
    title: String,
    body: String,
    playSound: Bool,
    userInfo: [String: String]
  ) {
    self.identifier = identifier
    self.threadIdentifier = threadIdentifier
    self.title = title
    self.body = body
    self.playSound = playSound
    self.userInfo = userInfo
  }
}

public struct LocalNotificationRoute: Equatable, Sendable {
  public let conversationID: ConversationID
  public let surface: LocalNotificationSurface
  public let isTemporary: Bool

  public init(
    conversationID: ConversationID,
    surface: LocalNotificationSurface = .main,
    isTemporary: Bool = false
  ) {
    self.conversationID = conversationID
    self.surface = surface
    self.isTemporary = isTemporary
  }
}

public enum LocalNotificationPolicy {
  public static let defaultMinimumCompletionDurationSeconds: TimeInterval = 3

  public enum UserInfoKey {
    public static let conversationID = "conversationID"
    public static let surface = "surface"
    public static let isTemporary = "isTemporary"
    public static let kind = "kind"
  }

  public static func turnIdentifier(for conversationID: ConversationID) -> String {
    "byok.turn.\(conversationID.rawValue)"
  }

  public static func mcpIdentifier(for requestID: String) -> String {
    "byok.mcp.\(requestID)"
  }

  public static func resolvedTitle(
    conversationTitle: String?,
    isTemporaryConversation: Bool
  ) -> String {
    if isTemporaryConversation {
      return "Temporary Chat"
    }
    let trimmed = (conversationTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "BYOK Chat" : trimmed
  }

  public static func summaryText(isEnabled: Bool, isDenied: Bool) -> String {
    if isEnabled && isDenied {
      return "Disabled in Settings"
    }
    return isEnabled ? "On" : "Off"
  }

  public static func isConversationVisible(
    _ conversationID: ConversationID,
    context: LocalNotificationContext
  ) -> Bool {
    guard !context.isAppInBackground else { return false }
    if context.isTemporaryConversation {
      return context.isQuickChatVisible
        && context.quickChatIsTemporary
        && context.visibleQuickChatConversationID == conversationID
    }
    let visibleInMain =
      context.isMainWindowVisible && context.visibleMainConversationID == conversationID
    let visibleInQuickChat =
      context.isQuickChatVisible
      && !context.quickChatIsTemporary
      && context.visibleQuickChatConversationID == conversationID
    return visibleInMain || visibleInQuickChat
  }

  public static func payload(
    for event: LocalNotificationEvent,
    conversationID: ConversationID,
    conversationTitle: String?,
    preferences: LocalNotificationPreferences,
    context: LocalNotificationContext
  ) -> LocalNotificationPayload? {
    guard preferences.isEnabled else { return nil }

    switch event {
    case .turnCompleted:
      guard preferences.notifyOnTurnCompleted else { return nil }
    case .actionRequired:
      guard preferences.notifyOnActionRequired else { return nil }
    case .turnFailed:
      guard preferences.notifyOnTurnFailed else { return nil }
    }

    if !context.isAppInBackground {
      guard context.allowForegroundOtherConversations else { return nil }
      guard !isConversationVisible(conversationID, context: context) else { return nil }
    }

    if case .turnCompleted = event,
      let duration = context.turnDurationSeconds,
      duration < context.minimumCompletionDurationSeconds
    {
      return nil
    }

    let identifier: String
    let body: String
    let kind: String

    switch event {
    case .turnCompleted:
      identifier = turnIdentifier(for: conversationID)
      body = "Response ready"
      kind = "completed"
    case .actionRequired(let actionKind, let requestID):
      identifier = mcpIdentifier(for: requestID)
      body =
        actionKind == .approval
        ? "Tool approval needed"
        : "Input needed to continue"
      kind = "actionRequired"
    case .turnFailed:
      identifier = turnIdentifier(for: conversationID)
      body = "Response couldn't finish"
      kind = "failed"
    }

    return LocalNotificationPayload(
      identifier: identifier,
      threadIdentifier: conversationID.rawValue,
      title: resolvedTitle(
        conversationTitle: conversationTitle,
        isTemporaryConversation: context.isTemporaryConversation
      ),
      body: body,
      playSound: preferences.playSound,
      userInfo: [
        UserInfoKey.conversationID: conversationID.rawValue,
        UserInfoKey.surface: context.surface.rawValue,
        UserInfoKey.isTemporary: context.isTemporaryConversation ? "true" : "false",
        UserInfoKey.kind: kind,
      ]
    )
  }

  public static func route(from userInfo: [AnyHashable: Any]) -> LocalNotificationRoute? {
    guard
      let rawConversationID = userInfo[UserInfoKey.conversationID] as? String,
      !rawConversationID.isEmpty
    else { return nil }
    let rawSurface = userInfo[UserInfoKey.surface] as? String ?? ""
    let surface = LocalNotificationSurface(rawValue: rawSurface) ?? .main
    let isTemporary = (userInfo[UserInfoKey.isTemporary] as? String) == "true"
    return LocalNotificationRoute(
      conversationID: ConversationID(rawValue: rawConversationID),
      surface: surface,
      isTemporary: isTemporary
    )
  }
}
