import BYOKchatProviderCore
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class MacStarterPreviewModel {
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
      MacAppAnalytics.track(.starterPreviewFirstMessageSent, dimension: .starterPreview)
    }
  }

  func recordConnectionCreated(kind: ProviderKind) {
    guard defaults.bool(forKey: Self.hasSentMessageKey),
      !defaults.bool(forKey: Self.connectionAfterStarterTrackedKey)
    else { return }
    defaults.set(true, forKey: Self.connectionAfterStarterTrackedKey)
    MacAppAnalytics.track(.connectionCreatedAfterStarter, dimension: .init(providerKind: kind))
  }

  private func applyAvailability(_ next: StarterPreviewAvailability) {
    availability = next
    if next.isExhausted, !defaults.bool(forKey: Self.quotaExhaustedTrackedKey) {
      defaults.set(true, forKey: Self.quotaExhaustedTrackedKey)
      MacAppAnalytics.track(.starterPreviewQuotaExhausted, dimension: .starterPreview)
    } else if case .unavailable = next, !didTrackUnavailableThisSession {
      didTrackUnavailableThisSession = true
      MacAppAnalytics.track(.starterPreviewUnavailable, dimension: .starterPreview)
    }
  }
}

struct MacStarterPreviewHandoffCard: View {
  enum Kind {
    case exhausted
    case unavailable(String)
    case switchToConnectedProvider(accountLabel: String)

    var allowsModelChoice: Bool {
      if case .switchToConnectedProvider = self { return true }
      return false
    }
  }

  let kind: Kind
  let primaryAction: () -> Void
  var secondaryTitle: String = "Choose Model"
  var secondaryAction: (() -> Void)? = nil

  private var icon: String {
    switch kind {
    case .exhausted: "sparkles"
    case .unavailable: "exclamationmark.triangle"
    case .switchToConnectedProvider: "arrow.triangle.swap"
    }
  }

  private var title: String {
    switch kind {
    case .exhausted:
      "Starter Preview complete"
    case .unavailable:
      "BYOKCloud preview is temporarily unavailable"
    case .switchToConnectedProvider:
      "Continue with your provider"
    }
  }

  private var message: String {
    switch kind {
    case .exhausted:
      "You've used all your free Starter Preview messages. Connect your own API key (free tiers on Gemini, Groq, and OpenRouter) or a local Ollama / LM Studio server to keep chatting."
    case .unavailable(let text):
      text
    case .switchToConnectedProvider(let label):
      "This chat started in Starter Preview. Switch it to \(label) (or choose another model) to continue."
    }
  }

  private var buttonTitle: String {
    switch kind {
    case .exhausted, .unavailable:
      "Add Provider Connection"
    case .switchToConnectedProvider(let label):
      "Continue with \(label)"
    }
  }

  var body: some View {
    HStack(alignment: .center, spacing: 12) {
      Image(systemName: icon)
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(MacDesignTokens.Colors.accent)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.callout.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        Text(message)
          .font(.caption)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .fixedSize(horizontal: false, vertical: true)
      }

      Spacer(minLength: 10)

      HStack(spacing: 8) {
        if let secondaryAction {
          Button(secondaryTitle, action: secondaryAction)
            .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
        }
        Button(buttonTitle, action: primaryAction)
          .buttonStyle(MacActionButtonStyle(.primary, size: .small))
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 11)
    .background(MacDesignTokens.Colors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 0.75)
    )
  }
}

struct MacStarterPreviewEmptyHero: View {
  let availability: StarterPreviewAvailability
  let compactLayout: Bool
  let onAddProvider: () -> Void

  @State private var showingInfoPopover = false

  var body: some View {
    VStack(spacing: compactLayout ? 10 : 14) {
      Button {
        showingInfoPopover.toggle()
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "sparkles")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(availability.isExhausted ? Color.orange : MacDesignTokens.Colors.accent)
          Text("\(StarterPreviewTarget.modelDisplayName) · \(availability.badgeText)")
            .font(.caption.weight(.medium))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          Image(systemName: "info.circle")
            .font(.system(size: 10.5))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(MacDesignTokens.Colors.surface, in: Capsule())
        .overlay(
          Capsule()
            .stroke(
              availability.isExhausted
                ? Color.orange.opacity(0.45)
                : MacDesignTokens.Colors.separator.opacity(0.8),
              lineWidth: 0.75
            )
        )
      }
      .buttonStyle(.plain)
      .popover(isPresented: $showingInfoPopover, arrowEdge: .bottom) {
        MacStarterPreviewInfoPopover(availability: availability) {
          showingInfoPopover = false
          MacAppAnalytics.track(.connectProviderOpened, dimension: .starterInfo)
          onAddProvider()
        }
      }

      Text(compactLayout ? "Quick Chat" : "How can I help?")
        .font(compactLayout ? .title3.weight(.semibold) : .title2.weight(.semibold))
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)

      Text("Try a few free preview messages now, or connect your own API key.")
        .font(compactLayout ? .caption : .callout)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .multilineTextAlignment(.center)
        .frame(maxWidth: compactLayout ? 270 : 360)

      Button {
        MacAppAnalytics.track(.connectProviderOpened, dimension: .starterHero)
        onAddProvider()
      } label: {
        Label("Connect Provider", systemImage: "key.horizontal")
      }
      .buttonStyle(MacActionButtonStyle(.primary, size: compactLayout ? .small : .regular))
      .padding(.top, 2)
    }
    .frame(maxWidth: .infinity)
  }
}

struct MacStarterPreviewInfoPopover: View {
  let availability: StarterPreviewAvailability
  let onAddProvider: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label("\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName)", systemImage: "sparkles")
          .font(.headline)
        Spacer()
        Text(availability.badgeText)
          .font(.caption.weight(.semibold))
          .foregroundStyle(availability.isExhausted ? Color.orange : MacDesignTokens.Colors.accent)
      }

      Text(
        "Starter Preview is for preview purposes only and includes just a small number of free messages so you can try BYOK Chat before adding an API key."
      )
      .font(.callout)
      .foregroundStyle(MacDesignTokens.Colors.textMuted)
      .fixedSize(horizontal: false, vertical: true)

      HStack(alignment: .top, spacing: 8) {
        Image(systemName: "exclamationmark.triangle.fill")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.orange)
          .padding(.top, 1)
        Text(
          "For everyday use, connect your own API key or local server. Starter Preview quota is strictly limited and may change."
        )
        .font(.caption)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .fixedSize(horizontal: false, vertical: true)
      }
      .padding(10)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

      VStack(alignment: .leading, spacing: 6) {
        Label("Text-only preview (no attachments or MCP tools)", systemImage: "text.bubble")
        Label("Routed via BYOKCloud without storing prompts", systemImage: "lock.shield")
        Label("Your own API keys connect directly from your Mac", systemImage: "key.horizontal")
      }
      .font(.caption)
      .foregroundStyle(MacDesignTokens.Colors.textPrimary)

      Divider()

      Button("Connect Your Own Provider", action: onAddProvider)
        .buttonStyle(MacActionButtonStyle(.primary))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .padding(16)
    .frame(width: 340)
  }
}
