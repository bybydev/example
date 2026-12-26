import BYOKchatProviderCore
import Foundation
import Observation
import UIKit
import UserNotifications

enum LocalNotificationAuthorizationState: Equatable, Sendable {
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

protocol LocalNotificationCenterClient: Sendable {
  func authorizationStatus() async -> LocalNotificationAuthorizationState
  func requestAuthorization() async -> Bool
  func add(_ payload: LocalNotificationPayload) async throws
  func remove(identifiers: [String]) async
  func remove(threadIdentifier: String) async
  func removeAll() async
}

struct SystemLocalNotificationCenterClient: LocalNotificationCenterClient {
  func authorizationStatus() async -> LocalNotificationAuthorizationState {
    await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        continuation.resume(
          returning: LocalNotificationAuthorizationState(settings.authorizationStatus)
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

/// Bridges `UNUserNotificationCenterDelegate` callbacks across app restarts so
/// cold-launch notification taps are never lost before SwiftUI finishes mounting.
final class LocalNotificationDelegateBridge: NSObject, UNUserNotificationCenterDelegate,
  @unchecked Sendable
{
  static let shared = LocalNotificationDelegateBridge()

  @MainActor private weak var coordinator: LocalNotificationCoordinator?
  @MainActor private var bufferedRoute: LocalNotificationRoute?
  @MainActor private var isInstalled = false

  @MainActor
  func installAndBind(_ coordinator: LocalNotificationCoordinator) {
    self.coordinator = coordinator
    if !BYOKAppAnalytics.isSuppressedForTesting, !isInstalled {
      UNUserNotificationCenter.current().delegate = self
      isInstalled = true
    }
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

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([])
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
final class LocalNotificationCoordinator {
  private let preferences: AppPreferencesModel
  private let client: any LocalNotificationCenterClient
  private let isSuppressed: @MainActor () -> Bool

  private(set) var authorizationStatus: LocalNotificationAuthorizationState = .notDetermined
  private(set) var routeRevision: UInt = 0

  @ObservationIgnored private var pendingRoute: LocalNotificationRoute?
  @ObservationIgnored private var isInBackground = false
  @ObservationIgnored private var visibleConversationID: ConversationID?
  @ObservationIgnored private var seenMCPRequestIDs: Set<String> = []
  @ObservationIgnored private var activeMCPRequestIDs: Set<String> = []
  @ObservationIgnored private var clearAllVersion: UInt = 0
  @ObservationIgnored private var conversationClearVersion: [ConversationID: UInt] = [:]

  init(
    preferences: AppPreferencesModel,
    client: any LocalNotificationCenterClient = SystemLocalNotificationCenterClient(),
    isSuppressed: @escaping @MainActor () -> Bool = { BYOKAppAnalytics.isSuppressedForTesting }
  ) {
    self.preferences = preferences
    self.client = client
    self.isSuppressed = isSuppressed
  }

  var isDenied: Bool {
    authorizationStatus == .denied
  }

  var isEffectivelyEnabled: Bool {
    preferences.notificationsEnabled && authorizationStatus == .authorized
  }

  var summaryText: String {
    LocalNotificationPolicy.summaryText(
      isEnabled: preferences.notificationsEnabled,
      isDenied: isDenied
    )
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
    let urlString = UIApplication.openNotificationSettingsURLString
    let fallbackString = UIApplication.openSettingsURLString
    guard let url = URL(string: urlString) ?? URL(string: fallbackString) else { return }
    UIApplication.shared.open(url)
  }

  func updateVisibility(
    isInBackground: Bool,
    visibleConversationID: ConversationID?
  ) {
    self.isInBackground = isInBackground
    self.visibleConversationID = visibleConversationID
    if !isInBackground, let visibleConversationID {
      clearNotifications(for: visibleConversationID)
    }
  }

  func handleEvent(
    _ event: LocalNotificationEvent,
    conversationID: ConversationID,
    conversationTitle: String?,
    turnDurationSeconds: TimeInterval? = nil
  ) {
    guard !isSuppressed(), isEffectivelyEnabled else { return }

    let context = LocalNotificationContext(
      isAppInBackground: isInBackground,
      allowForegroundOtherConversations: false,
      isMainWindowVisible: !isInBackground,
      visibleMainConversationID: visibleConversationID,
      surface: .main,
      isTemporaryConversation: false,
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

    schedule(payload, event: event, conversationID: conversationID)
  }

  func syncMCPInteractions(
    approvals: [MCPToolApprovalRequest],
    elicitations: [MCPElicitationRequest],
    titleForConversation: (ConversationID) -> String?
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
      handleEvent(
        .actionRequired(kind: .approval, requestID: request.id),
        conversationID: request.conversationID,
        conversationTitle: titleForConversation(request.conversationID)
      )
    }

    for request in elicitations where seenMCPRequestIDs.insert(request.id).inserted {
      handleEvent(
        .actionRequired(kind: .elicitation, requestID: request.id),
        conversationID: request.conversationID,
        conversationTitle: titleForConversation(request.conversationID)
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
  }

  func consumePendingRoute() -> LocalNotificationRoute? {
    defer { pendingRoute = nil }
    return pendingRoute
  }

  private func schedule(
    _ payload: LocalNotificationPayload,
    event: LocalNotificationEvent,
    conversationID: ConversationID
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
      let invalidatedByState =
        !preferences.notificationsEnabled
        || (!isInBackground && visibleConversationID == conversationID)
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
