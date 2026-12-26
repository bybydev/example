import BYOKchatProviderCore
import Foundation
import Testing

@testable import BYOKchat

private actor MockIOSNotificationCenterClient: LocalNotificationCenterClient {
  var status: LocalNotificationAuthorizationState = .notDetermined
  var grantAuthorization = true
  var addedPayloads: [LocalNotificationPayload] = []
  var removedIdentifiers: [[String]] = []
  var removedThreadIdentifiers: [String] = []
  var removeAllCount = 0
  private var addContinuation: CheckedContinuation<Void, Never>?
  private var shouldSuspendNextAdd = false

  func setStatus(_ newStatus: LocalNotificationAuthorizationState) {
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

  func authorizationStatus() async -> LocalNotificationAuthorizationState {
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
@Suite("iOS Local Notification Coordinator")
struct LocalNotificationCoordinatorTests {
  private func makeDefaults() -> (UserDefaults, String) {
    let suite = "LocalNotificationCoordinatorTests.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suite)!, suite)
  }

  @Test("Permission transitions update preferences and toggling Off clears notifications")
  func permissionTransitions() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = AppPreferencesModel(defaults: defaults)
    let client = MockIOSNotificationCenterClient()
    let coordinator = LocalNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false }
    )

    // Denied on first prompt keeps preference Off.
    await client.setGrantAuthorization(false)
    await coordinator.setNotificationsEnabled(true)
    #expect(!preferences.notificationsEnabled)
    #expect(coordinator.isDenied)
    #expect(!coordinator.isEffectivelyEnabled)

    // Already authorized enables cleanly.
    await client.setStatus(.authorized)
    await coordinator.setNotificationsEnabled(true)
    #expect(preferences.notificationsEnabled)
    #expect(coordinator.isEffectivelyEnabled)
    #expect(coordinator.summaryText == "On")

    // Turning Off clears delivered notifications.
    await coordinator.setNotificationsEnabled(false)
    try? await Task.sleep(for: .milliseconds(20))
    #expect(!preferences.notificationsEnabled)
    #expect(await client.removeAllCount == 1)

    // Full preferences reset restores notification defaults.
    preferences.notificationsEnabled = true
    preferences.notifyOnTurnFailed = false
    preferences.notificationSoundEnabled = false
    preferences.reset()
    #expect(!preferences.notificationsEnabled)
    #expect(preferences.notifyOnTurnCompleted)
    #expect(preferences.notifyOnActionRequired)
    #expect(preferences.notifyOnTurnFailed)
    #expect(preferences.notificationSoundEnabled)
  }

  @Test("MCP snapshot diffs deduplicate requests and clear resolved notifications")
  func mcpDiffDeduplicationAndResolution() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = AppPreferencesModel(defaults: defaults)
    let client = MockIOSNotificationCenterClient()
    await client.setStatus(.authorized)
    let coordinator = LocalNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false }
    )
    await coordinator.setNotificationsEnabled(true)
    coordinator.updateVisibility(isInBackground: true, visibleConversationID: nil)

    let chatID = ConversationID(rawValue: "chat-mcp")
    let approval = MCPToolApprovalRequest(
      id: "appr-1",
      conversationID: chatID,
      callID: "call-1",
      serverID: MCPServerID(rawValue: "srv-1"),
      serverName: "GitHub",
      exposedToolName: "list_issues",
      remoteToolName: "list_issues",
      toolDescription: "List issues",
      arguments: .object([:])
    )

    // Repeating identical snapshots should only schedule once.
    coordinator.syncMCPInteractions(
      approvals: [approval],
      elicitations: [],
      titleForConversation: { _ in "Repo Triage" }
    )
    coordinator.syncMCPInteractions(
      approvals: [approval],
      elicitations: [],
      titleForConversation: { _ in "Repo Triage" }
    )
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.addedPayloads.count == 1)
    #expect(await client.addedPayloads.first?.identifier == "byok.mcp.appr-1")

    // Resolving the approval removes its notification.
    coordinator.syncMCPInteractions(
      approvals: [],
      elicitations: [],
      titleForConversation: { _ in "Repo Triage" }
    )
    try? await Task.sleep(for: .milliseconds(30))
    #expect(await client.removedIdentifiers.contains(["byok.mcp.appr-1"]))
  }

  @Test("Async scheduling race removes notification if conversation is cleared mid-flight")
  func asyncSchedulingRaceInvalidation() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = AppPreferencesModel(defaults: defaults)
    let client = MockIOSNotificationCenterClient()
    await client.setStatus(.authorized)
    await client.suspendNextAdd()

    let coordinator = LocalNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false }
    )
    await coordinator.setNotificationsEnabled(true)
    coordinator.updateVisibility(isInBackground: true, visibleConversationID: nil)

    let chatID = ConversationID(rawValue: "chat-race")
    coordinator.handleEvent(
      .turnCompleted,
      conversationID: chatID,
      conversationTitle: "Race Chat",
      turnDurationSeconds: 8
    )

    // Yield briefly so the scheduling task enters `client.add`, then delete/clear the chat.
    try? await Task.sleep(for: .milliseconds(20))
    coordinator.clearNotifications(for: chatID)
    await client.resumeSuspendedAdd()
    try? await Task.sleep(for: .milliseconds(30))

    #expect(await client.removedIdentifiers.contains(["byok.turn.chat-race"]))
    #expect(await client.removedThreadIdentifiers.contains("chat-race"))
  }

  @Test("Tap routes are buffered and consumed once, and foreground focus clears thread")
  func tapRoutingAndVisibilityAutoClear() async {
    let (defaults, suite) = makeDefaults()
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

    let preferences = AppPreferencesModel(defaults: defaults)
    let client = MockIOSNotificationCenterClient()
    let coordinator = LocalNotificationCoordinator(
      preferences: preferences,
      client: client,
      isSuppressed: { false }
    )

    let chatID = ConversationID(rawValue: "chat-open")
    let route = LocalNotificationRoute(conversationID: chatID, surface: .main, isTemporary: false)
    coordinator.receiveTap(route)
    #expect(coordinator.routeRevision == 1)
    #expect(coordinator.consumePendingRoute() == route)
    #expect(coordinator.consumePendingRoute() == nil)

    coordinator.updateVisibility(isInBackground: false, visibleConversationID: chatID)
    try? await Task.sleep(for: .milliseconds(20))
    #expect(await client.removedThreadIdentifiers.contains("chat-open"))
  }
}
