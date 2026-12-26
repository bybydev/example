import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Local Notification Policy")
struct LocalNotificationPolicyTests {
  private let chatA = ConversationID(rawValue: "conv-a")
  private let chatB = ConversationID(rawValue: "conv-b")
  private let enabledPreferences = LocalNotificationPreferences(isEnabled: true)

  @Test("Master and per-category toggles gate notification payloads")
  func preferenceToggles() {
    let backgroundContext = LocalNotificationContext(
      isAppInBackground: true,
      turnDurationSeconds: 10
    )

    let disabled = LocalNotificationPreferences(isEnabled: false)
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Swift Concurrency",
        preferences: disabled,
        context: backgroundContext
      ) == nil
    )

    var noCompletion = enabledPreferences
    noCompletion.notifyOnTurnCompleted = false
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Swift Concurrency",
        preferences: noCompletion,
        context: backgroundContext
      ) == nil
    )

    var noAction = enabledPreferences
    noAction.notifyOnActionRequired = false
    #expect(
      LocalNotificationPolicy.payload(
        for: .actionRequired(kind: .approval, requestID: "req-1"),
        conversationID: chatA,
        conversationTitle: "Swift Concurrency",
        preferences: noAction,
        context: backgroundContext
      ) == nil
    )

    var noFailure = enabledPreferences
    noFailure.notifyOnTurnFailed = false
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnFailed,
        conversationID: chatA,
        conversationTitle: "Swift Concurrency",
        preferences: noFailure,
        context: backgroundContext
      ) == nil
    )

    var silent = enabledPreferences
    silent.playSound = false
    let payload = LocalNotificationPolicy.payload(
      for: .turnFailed,
      conversationID: chatA,
      conversationTitle: "Swift Concurrency",
      preferences: silent,
      context: backgroundContext
    )
    #expect(payload?.playSound == false)
    #expect(payload?.body == "Response couldn't finish")
  }

  @Test("Title shows trimmed conversation title, fallback BYOK Chat, or Temporary Chat")
  func titleResolution() {
    #expect(
      LocalNotificationPolicy.resolvedTitle(
        conversationTitle: "  Refactor Plan  ",
        isTemporaryConversation: false
      ) == "Refactor Plan"
    )
    #expect(
      LocalNotificationPolicy.resolvedTitle(
        conversationTitle: "   \n ",
        isTemporaryConversation: false
      ) == "BYOK Chat"
    )
    #expect(
      LocalNotificationPolicy.resolvedTitle(
        conversationTitle: nil,
        isTemporaryConversation: false
      ) == "BYOK Chat"
    )
    #expect(
      LocalNotificationPolicy.resolvedTitle(
        conversationTitle: "Secret Prompt Title",
        isTemporaryConversation: true
      ) == "Temporary Chat"
    )
  }

  @Test("iOS background-only policy suppresses whenever app is not in background")
  func iosBackgroundOnlySuppression() {
    let foregroundContext = LocalNotificationContext(
      isAppInBackground: false,
      allowForegroundOtherConversations: false,
      isMainWindowVisible: true,
      visibleMainConversationID: chatB,
      turnDurationSeconds: 12
    )
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Chat A",
        preferences: enabledPreferences,
        context: foregroundContext
      ) == nil
    )
    #expect(
      LocalNotificationPolicy.payload(
        for: .actionRequired(kind: .elicitation, requestID: "req-2"),
        conversationID: chatA,
        conversationTitle: "Chat A",
        preferences: enabledPreferences,
        context: foregroundContext
      ) == nil
    )
  }

  @Test("macOS cross-window suppression checks both main window and Quick Chat for saved chats")
  func macCrossWindowSuppression() {
    // Saved chat started in main window, then popped out into Quick Chat mid-generation.
    let movedToQuickChat = LocalNotificationContext(
      isAppInBackground: false,
      allowForegroundOtherConversations: true,
      isMainWindowVisible: false,
      visibleMainConversationID: chatB,
      isQuickChatVisible: true,
      quickChatIsTemporary: false,
      visibleQuickChatConversationID: chatA,
      surface: .main,
      isTemporaryConversation: false,
      turnDurationSeconds: 10
    )
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Chat A",
        preferences: enabledPreferences,
        context: movedToQuickChat
      ) == nil
    )

    // Saved chat started in Quick Chat, then opened in main window mid-generation.
    let movedToMainWindow = LocalNotificationContext(
      isAppInBackground: false,
      allowForegroundOtherConversations: true,
      isMainWindowVisible: true,
      visibleMainConversationID: chatA,
      isQuickChatVisible: false,
      quickChatIsTemporary: false,
      visibleQuickChatConversationID: chatA,
      surface: .quickChat,
      isTemporaryConversation: false,
      turnDurationSeconds: 10
    )
    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Chat A",
        preferences: enabledPreferences,
        context: movedToMainWindow
      ) == nil
    )

    // Different chat visible in main window while Quick Chat is hidden -> notify!
    let otherChatVisible = LocalNotificationContext(
      isAppInBackground: false,
      allowForegroundOtherConversations: true,
      isMainWindowVisible: true,
      visibleMainConversationID: chatB,
      isQuickChatVisible: false,
      quickChatIsTemporary: false,
      visibleQuickChatConversationID: nil,
      surface: .main,
      isTemporaryConversation: false,
      turnDurationSeconds: 10
    )
    let delivered = LocalNotificationPolicy.payload(
      for: .turnCompleted,
      conversationID: chatA,
      conversationTitle: "Chat A",
      preferences: enabledPreferences,
      context: otherChatVisible
    )
    #expect(delivered?.title == "Chat A")
    #expect(delivered?.body == "Response ready")

    // Temporary Quick Chat hidden while main window is active -> notify with Temporary Chat title.
    let hiddenTempQuickChat = LocalNotificationContext(
      isAppInBackground: false,
      allowForegroundOtherConversations: true,
      isMainWindowVisible: true,
      visibleMainConversationID: chatB,
      isQuickChatVisible: false,
      quickChatIsTemporary: true,
      visibleQuickChatConversationID: chatA,
      surface: .quickChat,
      isTemporaryConversation: true,
      turnDurationSeconds: 10
    )
    let tempPayload = LocalNotificationPolicy.payload(
      for: .turnCompleted,
      conversationID: chatA,
      conversationTitle: "Should Not Appear",
      preferences: enabledPreferences,
      context: hiddenTempQuickChat
    )
    #expect(tempPayload?.title == "Temporary Chat")
    #expect(tempPayload?.userInfo[LocalNotificationPolicy.UserInfoKey.surface] == "quickChat")
    #expect(tempPayload?.userInfo[LocalNotificationPolicy.UserInfoKey.isTemporary] == "true")
  }

  @Test("Short-turn debounce applies only to completions, never to failures or MCP prompts")
  func shortTurnDebounce() {
    let quickTurn = LocalNotificationContext(
      isAppInBackground: true,
      turnDurationSeconds: 1.5
    )

    #expect(
      LocalNotificationPolicy.payload(
        for: .turnCompleted,
        conversationID: chatA,
        conversationTitle: "Fast Chat",
        preferences: enabledPreferences,
        context: quickTurn
      ) == nil
    )

    #expect(
      LocalNotificationPolicy.payload(
        for: .turnFailed,
        conversationID: chatA,
        conversationTitle: "Fast Chat",
        preferences: enabledPreferences,
        context: quickTurn
      ) != nil
    )

    #expect(
      LocalNotificationPolicy.payload(
        for: .actionRequired(kind: .approval, requestID: "req-fast"),
        conversationID: chatA,
        conversationTitle: "Fast Chat",
        preferences: enabledPreferences,
        context: quickTurn
      ) != nil
    )
  }

  @Test("Identifiers, threadIdentifier, and route userInfo round-trip cleanly")
  func identifiersAndRouteParsing() {
    let context = LocalNotificationContext(
      isAppInBackground: true,
      surface: .quickChat,
      isTemporaryConversation: true,
      turnDurationSeconds: 8
    )

    let mcpPayload = LocalNotificationPolicy.payload(
      for: .actionRequired(kind: .elicitation, requestID: "elic-42"),
      conversationID: chatA,
      conversationTitle: "Ignored",
      preferences: enabledPreferences,
      context: context
    )
    #expect(mcpPayload?.identifier == "byok.mcp.elic-42")
    #expect(mcpPayload?.threadIdentifier == chatA.rawValue)
    #expect(mcpPayload?.body == "Input needed to continue")

    let parsedRoute = LocalNotificationPolicy.route(from: mcpPayload?.userInfo ?? [:])
    #expect(
      parsedRoute
        == LocalNotificationRoute(
          conversationID: chatA,
          surface: .quickChat,
          isTemporary: true
        )
    )
    #expect(LocalNotificationPolicy.route(from: [:]) == nil)
    #expect(LocalNotificationPolicy.summaryText(isEnabled: false, isDenied: false) == "Off")
    #expect(LocalNotificationPolicy.summaryText(isEnabled: true, isDenied: false) == "On")
    #expect(
      LocalNotificationPolicy.summaryText(isEnabled: true, isDenied: true)
        == "Disabled in Settings"
    )
  }
}
