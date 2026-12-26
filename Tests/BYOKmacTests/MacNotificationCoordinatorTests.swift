import BYOKchatProviderCore
import Foundation
import Testing
import UserNotifications

@testable import BYOKmac

private actor MockMacNotificationCenterClient: MacNotificationCenterClient {
  var status: MacNotificationAuthorizationState = .notDetermined
  var grantAuthorization = true
  var addedPayloads: [LocalNotificationPayload] = []
  var removedIdentifiers: [[String]] = []
  var removedThreadIdentifiers: [String] = []
  var removeAllCount = 0
  private var addContinuation: CheckedContinuation<Void, Never>?
  private var shouldSuspendNextAdd = false

  func setStatus(_ newStatus: MacNotificationAuthorizationState) {
    status = newStatus
  }

  func setGrantAuthorization(_ grant: Bool) {
    grantAuthorization = grant
  }

  func suspendNextAdd() {
    shouldSuspendNextAdd = true
  }

  func resumeSuspendedAdd() {
    addContinuation?.resume()
    addContinuation = nil
  }

  func authorizationStatus() async -> MacNotificationAuthorizationState {
    status
  }

  func requestAuthorization() async -> Bool {
    status = grantAuthorization ? .authorized : .denied
    return grantAuthorization
  }

  func add(_ payload: LocalNotificationPayload) async throws {
    if shouldSuspendNextAdd {
      shouldSuspendNextAdd = false
      await withCheckedContinuation { continuation in
        addContinuation = continuation
      }
    }
    addedPayloads.append(payload)
  }

  func remove(identifiers: [String]) async {
    removedIdentifiers.append(identifiers)
  }

  func remove(threadIdentifier: String) async {
    removedThreadIdentifiers.append(threadIdentifier)
  }

  func removeAll() async {
    removeAllCount += 1
  }
}

@MainActor
@Suite("macOS Local Notification Coordinator")
struct MacNotificationCoordinatorTests {
  private func makeDefaults() -> (UserDefaults, String) {
    let suite = "MacNotificationCoordinatorTests.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suite)!, suite)
  }

  @Test("Cross-window suppression and foreground presentation options respect active surfaces")
  func crossWindowSuppressionAndForegroundOptions() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = MacPreferencesModel(defaults: defaults)
    let client = MockMacNotificationCenterClient()
    await client.setStatus(.authorized)

    let coordinator = MacNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false },
      isMainWindowLiveVisible: { true }
    )
    await coordinator.setNotificationsEnabled(true)

    let chatA = ConversationID(rawValue: "mac-chat-a")
    let chatB = ConversationID(rawValue: "mac-chat-b")
    coordinator.updateAppActive(true)
    coordinator.updateMainWindow(isVisible: true, conversationID: chatB)
    coordinator.updateQuickChat(isVisible: true, isTemporary: false, conversationID: chatA)

    // Saved chatA moved into Quick Chat while app is active -> suppressed.
    coordinator.handleEvent(
      .turnCompleted,
      conversationID: chatA,
      conversationTitle: "Chat A",
      surface: .main,
      isTemporary: false,
      turnDurationSeconds: 10
    )
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.addedPayloads.isEmpty)

    // Foreground presentation options: empty for visible chatA, banner+sound for hidden chatC.
    let chatARoute = LocalNotificationRoute(conversationID: chatA, surface: .main, isTemporary: false)
    #expect(coordinator.foregroundPresentationOptions(for: chatARoute) == [])

    let chatC = ConversationID(rawValue: "mac-chat-c")
    let chatCRoute = LocalNotificationRoute(conversationID: chatC, surface: .main, isTemporary: false)
    #expect(coordinator.foregroundPresentationOptions(for: chatCRoute) == [.banner, .sound])

    // Hiding Quick Chat allows chatA to notify when active in chatB.
    coordinator.updateQuickChat(isVisible: false, isTemporary: false, conversationID: chatA)
    coordinator.handleEvent(
      .turnCompleted,
      conversationID: chatA,
      conversationTitle: "Chat A",
      surface: .quickChat,
      isTemporary: false,
      turnDurationSeconds: 10
    )
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.addedPayloads.count == 1)
    #expect(await client.addedPayloads.first?.title == "Chat A")
  }

  @Test("Cold-launch tap route stays buffered until consumed and invokes callback")
  func coldLaunchTapBuffering() {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = MacPreferencesModel(defaults: defaults)
    let client = MockMacNotificationCenterClient()
    let coordinator = MacNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false },
      isMainWindowLiveVisible: { false }
    )

    var tapCallbacks = 0
    coordinator.onTapReceived = {
      tapCallbacks += 1
    }

    let route = LocalNotificationRoute(
      conversationID: ConversationID(rawValue: "cold-launch-chat"),
      surface: .main,
      isTemporary: false
    )
    coordinator.receiveTap(route)
    #expect(tapCallbacks == 1)
    #expect(coordinator.routeRevision == 1)
    #expect(coordinator.consumePendingRoute() == route)
    #expect(coordinator.consumePendingRoute() == nil)
  }

  @Test("Temporary Quick Chat notifies with Temporary Chat title and MCP race invalidates cleanly")
  func temporaryQuickChatAndMCPRace() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = MacPreferencesModel(defaults: defaults)
    let client = MockMacNotificationCenterClient()
    await client.setStatus(.authorized)

    let coordinator = MacNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false },
      isMainWindowLiveVisible: { false }
    )
    await coordinator.setNotificationsEnabled(true)
    coordinator.updateAppActive(false)

    let tempID = ConversationID(rawValue: "temp-qc-1")
    coordinator.handleEvent(
      .turnFailed,
      conversationID: tempID,
      conversationTitle: "Private Prompt",
      surface: .quickChat,
      isTemporary: true,
      turnDurationSeconds: 1
    )
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.addedPayloads.count == 1)
    #expect(await client.addedPayloads.first?.title == "Temporary Chat")
    #expect(
      await client.addedPayloads.first?.userInfo[LocalNotificationPolicy.UserInfoKey.isTemporary]
        == "true"
    )

    // MCP resolves while `client.add` is suspended -> coordinator removes it immediately on resume.
    await client.suspendNextAdd()
    let approval = MCPToolApprovalRequest(
      id: "mac-appr-1",
      conversationID: tempID,
      callID: "call-1",
      serverID: MCPServerID(rawValue: "srv-1"),
      serverName: "Local",
      exposedToolName: "run",
      remoteToolName: "run",
      toolDescription: "Run",
      arguments: .object([:])
    )
    coordinator.syncMCPInteractions(
      approvals: [approval],
      elicitations: [],
      resolveConversation: { _ in (nil, .quickChat, true) }
    )
    try? await Task.sleep(for: .milliseconds(20))
    coordinator.syncMCPInteractions(
      approvals: [],
      elicitations: [],
      resolveConversation: { _ in (nil, .quickChat, true) }
    )
    await client.resumeSuspendedAdd()
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.removedIdentifiers.contains(["byok.mcp.mac-appr-1"]))

    // Full preferences reset restores defaults.
    preferences.notificationsEnabled = true
    preferences.notifyOnActionRequired = false
    preferences.notificationSoundEnabled = false
    preferences.reset()
    #expect(!preferences.notificationsEnabled)
    #expect(preferences.notifyOnTurnCompleted)
    #expect(preferences.notifyOnActionRequired)
    #expect(preferences.notifyOnTurnFailed)
    #expect(preferences.notificationSoundEnabled)
  }
}
