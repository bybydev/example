import AppKit
import BYOKchatProviderCore
import Foundation
import Observation
import UserNotifications

enum MacNotificationAuthorizationState: Equatable, Sendable {
  case notDetermined
  case authorized
  case denied

  init(_ status: UNAuthorizationStatus) {
    switch status {
    case .authorized, .provisional, .ephemeral:
      self = .authorized
    case .denied:
      self = .denied
    case .notDetermined:
      self = .notDetermined
    @unknown default:
      self = .notDetermined
    }
  }
}

protocol MacNotificationCenterClient: Sendable {
  func authorizationStatus() async -> MacNotificationAuthorizationState
  func requestAuthorization() async -> Bool
  func add(_ payload: LocalNotificationPayload) async throws
  func remove(identifiers: [String]) async
  func remove(threadIdentifier: String) async
  func removeAll() async
}

struct SystemMacNotificationCenterClient: MacNotificationCenterClient {
  func authorizationStatus() async -> MacNotificationAuthorizationState {
    await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        continuation.resume(
          returning: MacNotificationAuthorizationState(settings.authorizationStatus)
        )
      }
    }
  }

  func requestAuthorization() async -> Bool {
    await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) {
        granted, _ in
        continuation.resume(returning: granted)
      }
    }
  }

  func add(_ payload: LocalNotificationPayload) async throws {
    try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<Void, any Error>) in
      let content = UNMutableNotificationContent()
      content.title = payload.title
      content.body = payload.body
      content.threadIdentifier = payload.threadIdentifier
      content.userInfo = payload.userInfo
      if payload.playSound {
        content.sound = .default
      }
      let request = UNNotificationRequest(
        identifier: payload.identifier,
        content: content,
        trigger: nil
      )
      UNUserNotificationCenter.current().add(request) { error in
        if let error {
          continuation.resume(throwing: error)
        } else {
          continuation.resume()
        }
      }
    }
  }

  func remove(identifiers: [String]) async {
    guard !identifiers.isEmpty else { return }
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: identifiers)
    center.removeDeliveredNotifications(withIdentifiers: identifiers)
  }

  func remove(threadIdentifier: String) async {
    let pendingIDs: [String] = await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
        let ids = requests
          .filter { $0.content.threadIdentifier == threadIdentifier }
          .map(\.identifier)
        continuation.resume(returning: ids)
      }
    }
    if !pendingIDs.isEmpty {
      UNUserNotificationCenter.current().removePendingNotificationRequests(
        withIdentifiers: pendingIDs
      )
    }

    let deliveredIDs: [String] = await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getDeliveredNotifications { notifications in
        let ids = notifications
          .filter { $0.request.content.threadIdentifier == threadIdentifier }
          .map(\.request.identifier)
        continuation.resume(returning: ids)
      }
    }
    if !deliveredIDs.isEmpty {
      UNUserNotificationCenter.current().removeDeliveredNotifications(
        withIdentifiers: deliveredIDs
      )
    }
  }

  func removeAll() async {
    let center = UNUserNotificationCenter.current()
    center.removeAllPendingNotificationRequests()
    center.removeAllDeliveredNotifications()
  }
}

/// Bridges `UNUserNotificationCenterDelegate` callbacks from app launch so
/// cold-launch notification clicks are buffered until startup completes.
final class MacNotificationDelegateBridge: NSObject, UNUserNotificationCenterDelegate,
  @unchecked Sendable
{
  static let shared = MacNotificationDelegateBridge()

  @MainActor private weak var coordinator: MacNotificationCoordinator?
  @MainActor private var bufferedRoute: LocalNotificationRoute?
  @MainActor private var isInstalled = false

  @MainActor
  func install() {
    guard !MacNotificationCoordinator.isEnvironmentSuppressed, !isInstalled else { return }
    UNUserNotificationCenter.current().delegate = self
    isInstalled = true
  }

  @MainActor
  func installAndBind(_ coordinator: MacNotificationCoordinator) {
    install()
    self.coordinator = coordinator
    if let route = bufferedRoute {
      bufferedRoute = nil
      coordinator.receiveTap(route)
    }
  }

  @MainActor
  private func deliverTap(_ route: LocalNotificationRoute) {
    if let coordinator {
      coordinator.receiveTap(route)
    } else {
      bufferedRoute = route
    }
  }

  @MainActor
  private func presentationOptions(
    for route: LocalNotificationRoute?
  ) -> UNNotificationPresentationOptions {
    guard let coordinator, let route else { return [] }
    return coordinator.foregroundPresentationOptions(for: route)
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let route = LocalNotificationPolicy.route(from: notification.request.content.userInfo)
    let options: UNNotificationPresentationOptions
    if Thread.isMainThread {
      options = MainActor.assumeIsolated {
        self.presentationOptions(for: route)
      }
    } else {
      options = DispatchQueue.main.sync {
        MainActor.assumeIsolated {
          self.presentationOptions(for: route)
        }
      }
    }
    completionHandler(options)
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let route = LocalNotificationPolicy.route(
      from: response.notification.request.content.userInfo
    ) {
      if Thread.isMainThread {
        MainActor.assumeIsolated {
          self.deliverTap(route)
        }
      } else {
        DispatchQueue.main.async {
          MainActor.assumeIsolated {
            self.deliverTap(route)
          }
        }
      }
    }
    completionHandler()
  }
}

@MainActor
@Observable
final class MacNotificationCoordinator {
  static var isEnvironmentSuppressed: Bool {
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
      || Bundle.main.bundleURL.pathExtension != "app"
  }

  private let preferences: MacPreferencesModel
  private let client: any MacNotificationCenterClient
  private let isSuppressed: @MainActor () -> Bool
  private let isMainWindowLiveVisible: @MainActor () -> Bool

  private(set) var authorizationStatus: MacNotificationAuthorizationState = .notDetermined
  private(set) var routeRevision: UInt = 0
  @ObservationIgnored var onTapReceived: (@MainActor () -> Void)?

  @ObservationIgnored private var pendingRoute: LocalNotificationRoute?
  @ObservationIgnored private var isAppActive = true
  @ObservationIgnored private var isMainWindowMounted = false
  @ObservationIgnored private var visibleMainConversationID: ConversationID?
  @ObservationIgnored private var isQuickChatVisible = false
  @ObservationIgnored private var quickChatIsTemporary = false
  @ObservationIgnored private var visibleQuickChatConversationID: ConversationID?
  @ObservationIgnored private var seenMCPRequestIDs: Set<String> = []
  @ObservationIgnored private var activeMCPRequestIDs: Set<String> = []
  @ObservationIgnored private var clearAllVersion: UInt = 0
  @ObservationIgnored private var conversationClearVersion: [ConversationID: UInt] = [:]

  init(
    preferences: MacPreferencesModel,
    client: any MacNotificationCenterClient = SystemMacNotificationCenterClient(),
    isSuppressed: @escaping @MainActor () -> Bool = {
      MacNotificationCoordinator.isEnvironmentSuppressed
    },
    isMainWindowLiveVisible: @escaping @MainActor () -> Bool = {
      NSApp?.windows.contains { window in
        !(window is NSPanel)
          && window.canBecomeMain
          && window.isVisible
          && !window.isMiniaturized
      } ?? false
    }
  ) {
    self.preferences = preferences
    self.client = client
    self.isSuppressed = isSuppressed
    self.isMainWindowLiveVisible = isMainWindowLiveVisible
    self.isAppActive = NSApp?.isActive ?? true
  }

  var isDenied: Bool {
    authorizationStatus == .denied
  }

  var isEffectivelyEnabled: Bool {
    preferences.notificationsEnabled && authorizationStatus == .authorized
  }

  func refreshAuthorizationStatus() async {
    guard !isSuppressed() else { return }
    authorizationStatus = await client.authorizationStatus()
  }

  func setNotificationsEnabled(_ enabled: Bool) async {
    guard enabled else {
      preferences.notificationsEnabled = false
      clearAllNotifications()
      return
    }

    guard !isSuppressed() else {
      preferences.notificationsEnabled = false
      return
    }

    let currentStatus = await client.authorizationStatus()
    authorizationStatus = currentStatus

    switch currentStatus {
    case .authorized:
      preferences.notificationsEnabled = true
    case .denied:
      preferences.notificationsEnabled = false
    case .notDetermined:
      let granted = await client.requestAuthorization()
      authorizationStatus = granted ? .authorized : await client.authorizationStatus()
      preferences.notificationsEnabled = granted && authorizationStatus == .authorized
    }
  }

  func openSystemNotificationSettings() {
    let urls = [
      URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"),
      URL(string: "x-apple.systempreferences:com.apple.preference.notifications"),
    ].compactMap { $0 }
    for url in urls where NSWorkspace.shared.open(url) {
      return
    }
  }

  func updateAppActive(_ active: Bool) {
    isAppActive = active
    guard active else { return }
    if effectiveMainWindowVisible, let visibleMainConversationID {
      clearNotifications(for: visibleMainConversationID)
    }
    if isQuickChatVisible, let visibleQuickChatConversationID {
      clearNotifications(for: visibleQuickChatConversationID)
    }
  }

  func updateMainWindow(isVisible: Bool, conversationID: ConversationID?) {
    isMainWindowMounted = isVisible
    visibleMainConversationID = conversationID
    if isAppActive, isVisible, let conversationID {
      clearNotifications(for: conversationID)
    }
  }

  func updateQuickChat(
    isVisible: Bool,
    isTemporary: Bool,
    conversationID: ConversationID?
  ) {
    isQuickChatVisible = isVisible
    quickChatIsTemporary = isTemporary
    visibleQuickChatConversationID = conversationID
    if isAppActive, isVisible, let conversationID {
      clearNotifications(for: conversationID)
    }
  }

  func foregroundPresentationOptions(
    for route: LocalNotificationRoute
  ) -> UNNotificationPresentationOptions {
    guard isEffectivelyEnabled else { return [] }
    let context = currentContext(
      surface: route.surface,
      isTemporary: route.isTemporary,
      turnDurationSeconds: nil
    )
    if LocalNotificationPolicy.isConversationVisible(route.conversationID, context: context) {
      return []
    }
    return preferences.notificationSoundEnabled ? [.banner, .sound] : [.banner]
  }

  func handleEvent(
    _ event: LocalNotificationEvent,
    conversationID: ConversationID,
    conversationTitle: String?,
    surface: LocalNotificationSurface,
    isTemporary: Bool,
    turnDurationSeconds: TimeInterval? = nil
  ) {
    guard !isSuppressed(), isEffectivelyEnabled else { return }

    let context = currentContext(
      surface: surface,
      isTemporary: isTemporary,
      turnDurationSeconds: turnDurationSeconds
    )

    guard
      let payload = LocalNotificationPolicy.payload(
        for: event,
        conversationID: conversationID,
        conversationTitle: conversationTitle,
        preferences: preferences.notificationPreferences,
        context: context
      )
    else { return }

    schedule(
      payload,
      event: event,
      conversationID: conversationID,
      surface: surface,
      isTemporary: isTemporary
    )
  }

  func syncMCPInteractions(
    approvals: [MCPToolApprovalRequest],
    elicitations: [MCPElicitationRequest],
    resolveConversation: (ConversationID) -> (title: String?, surface: LocalNotificationSurface, isTemporary: Bool)
  ) {
    let currentIDs = Set(approvals.map(\.id)).union(elicitations.map(\.id))
    let resolvedIDs = activeMCPRequestIDs.subtracting(currentIDs)
    activeMCPRequestIDs = currentIDs

    if !resolvedIDs.isEmpty {
      let identifiers = resolvedIDs.map { LocalNotificationPolicy.mcpIdentifier(for: $0) }
      seenMCPRequestIDs.subtract(resolvedIDs)
      if !isSuppressed() {
        let client = self.client
        Task { await client.remove(identifiers: identifiers) }
      }
    }

    for request in approvals where seenMCPRequestIDs.insert(request.id).inserted {
      let info = resolveConversation(request.conversationID)
      handleEvent(
        .actionRequired(kind: .approval, requestID: request.id),
        conversationID: request.conversationID,
        conversationTitle: info.title,
        surface: info.surface,
        isTemporary: info.isTemporary
      )
    }

    for request in elicitations where seenMCPRequestIDs.insert(request.id).inserted {
      let info = resolveConversation(request.conversationID)
      handleEvent(
        .actionRequired(kind: .elicitation, requestID: request.id),
        conversationID: request.conversationID,
        conversationTitle: info.title,
        surface: info.surface,
        isTemporary: info.isTemporary
      )
    }
  }

  func clearNotifications(for conversationID: ConversationID) {
    conversationClearVersion[conversationID, default: 0] &+= 1
    guard !isSuppressed() else { return }
    let client = self.client
    Task { await client.remove(threadIdentifier: conversationID.rawValue) }
  }

  func clearAllNotifications() {
    clearAllVersion &+= 1
    guard !isSuppressed() else { return }
    let client = self.client
    Task { await client.removeAll() }
  }

  func receiveTap(_ route: LocalNotificationRoute) {
    pendingRoute = route
    routeRevision &+= 1
    onTapReceived?()
  }

  func consumePendingRoute() -> LocalNotificationRoute? {
    defer { pendingRoute = nil }
    return pendingRoute
  }

  private var effectiveMainWindowVisible: Bool {
    isMainWindowMounted && isMainWindowLiveVisible()
  }

  private func currentContext(
    surface: LocalNotificationSurface,
    isTemporary: Bool,
    turnDurationSeconds: TimeInterval?
  ) -> LocalNotificationContext {
    LocalNotificationContext(
      isAppInBackground: !isAppActive,
      allowForegroundOtherConversations: true,
      isMainWindowVisible: effectiveMainWindowVisible,
      visibleMainConversationID: visibleMainConversationID,
      isQuickChatVisible: isQuickChatVisible,
      quickChatIsTemporary: quickChatIsTemporary,
      visibleQuickChatConversationID: visibleQuickChatConversationID,
      surface: surface,
      isTemporaryConversation: isTemporary,
      turnDurationSeconds: turnDurationSeconds
    )
  }

  private func schedule(
    _ payload: LocalNotificationPayload,
    event: LocalNotificationEvent,
    conversationID: ConversationID,
    surface: LocalNotificationSurface,
    isTemporary: Bool
  ) {
    let startClearAll = clearAllVersion
    let startConversationClear = conversationClearVersion[conversationID, default: 0]
    let client = self.client

    Task { @MainActor [weak self] in
      do {
        try await client.add(payload)
      } catch {
        return
      }
      guard let self else { return }

      let invalidatedByClear =
        clearAllVersion != startClearAll
        || conversationClearVersion[conversationID, default: 0] != startConversationClear
      let latestContext = currentContext(
        surface: surface,
        isTemporary: isTemporary,
        turnDurationSeconds: nil
      )
      let invalidatedByState =
        !preferences.notificationsEnabled
        || LocalNotificationPolicy.isConversationVisible(conversationID, context: latestContext)
      let invalidatedMCP: Bool = {
        if case .actionRequired(_, let requestID) = event {
          return !activeMCPRequestIDs.contains(requestID)
        }
        return false
      }()

      if invalidatedByClear || invalidatedByState || invalidatedMCP {
        await client.remove(identifiers: [payload.identifier])
      }
    }
  }
}
