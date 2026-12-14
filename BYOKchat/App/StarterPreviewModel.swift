import BYOKchatProviderCore
import Foundation
import Observation

@MainActor
@Observable
final class StarterPreviewModel {
  private static let hasSentMessageKey = "byokchat.starter.hasSentMessage.v1"
  private static let quotaExhaustedTrackedKey = "byokchat.starter.quotaExhaustedTracked.v1"
  private static let connectionAfterStarterTrackedKey = "byokchat.starter.connectionAfterStarterTracked.v1"

  private final class ObserverHandle: @unchecked Sendable {
    var task: Task<Void, Never>?
    deinit { task?.cancel() }
  }

  private let service: StarterPreviewService?
  private let defaults: UserDefaults
  @ObservationIgnored private let observerHandle = ObserverHandle()

  private(set) var availability: StarterPreviewAvailability
  private(set) var isRefreshing = false
  @ObservationIgnored private var didTrackUnavailableThisSession = false

  init(service: StarterPreviewService?, defaults: UserDefaults) {
    self.service = service
    self.defaults = defaults
    self.availability = service == nil ? .disabled : .unknown

    if let service {
      observerHandle.task = Task { [weak self] in
        let updates = await service.availabilityUpdates()
        for await next in updates {
          guard let self, !Task.isCancelled else { break }
          self.applyAvailability(next)
        }
      }
    }
  }

  var isConfigured: Bool {
    service != nil
  }

  var canSend: Bool {
    availability.canSend
  }

  var isExhausted: Bool {
    availability.isExhausted
  }

  var remainingMessages: Int? {
    availability.remainingMessages
  }

  var limitMessages: Int? {
    availability.limitMessages
  }

  var badgeText: String {
    availability.badgeText
  }

  var unavailableMessage: String? {
    if case .unavailable(let message) = availability {
      return message
    }
    return nil
  }

  var hasSentStarterMessage: Bool {
    defaults.bool(forKey: Self.hasSentMessageKey)
  }

  func refreshIfNeeded(hasConfiguredProviders: Bool) async {
    guard !hasConfiguredProviders, let service else { return }
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    let next = await service.refreshStatus()
    applyAvailability(next)
  }

  func forceRefresh() async {
    guard let service else { return }
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    let next = await service.refreshStatus()
    applyAvailability(next)
  }

  func recordStarterMessageSent() {
    if !defaults.bool(forKey: Self.hasSentMessageKey) {
      defaults.set(true, forKey: Self.hasSentMessageKey)
      BYOKAppAnalytics.track(.starterPreviewFirstMessageSent, dimension: .starterPreview)
    }
  }

  func recordConnectionCreated(kind: ProviderKind) {
    guard defaults.bool(forKey: Self.hasSentMessageKey),
      !defaults.bool(forKey: Self.connectionAfterStarterTrackedKey)
    else { return }
    defaults.set(true, forKey: Self.connectionAfterStarterTrackedKey)
    BYOKAppAnalytics.track(.connectionCreatedAfterStarter, dimension: .init(providerKind: kind))
  }

  private func applyAvailability(_ next: StarterPreviewAvailability) {
    availability = next
    if next.isExhausted, !defaults.bool(forKey: Self.quotaExhaustedTrackedKey) {
      defaults.set(true, forKey: Self.quotaExhaustedTrackedKey)
      BYOKAppAnalytics.track(.starterPreviewQuotaExhausted, dimension: .starterPreview)
    } else if case .unavailable = next, !didTrackUnavailableThisSession {
      didTrackUnavailableThisSession = true
      BYOKAppAnalytics.track(.starterPreviewUnavailable, dimension: .starterPreview)
    }
  }
}
