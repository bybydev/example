import BYOKchatProviderCore
import Foundation
import MacAppFoundation
import SwiftUI

/// Bounded product counters shared by lifecycle, commerce, and macOS app actions.
/// Mirrors iOS `BYOKAppAnalytics`: ephemeral in-memory storage, runtime opt-out,
/// and fixed product categories only (never content or resource identifiers).
@MainActor
enum MacAppAnalytics {
  typealias Event = BYOKProductAnalyticsEvent
  typealias Dimension = BYOKProductAnalyticsDimension

  nonisolated static let preferenceKey = "byokchat.analytics.shareUsageData"

  /// Prevents unit tests, UI tests, and seeded runs from emitting network
  /// events to the production analytics endpoint.
  nonisolated static var isSuppressedForTesting: Bool {
    let processInfo = ProcessInfo.processInfo
    let env = processInfo.environment
    if env["XCTestConfigurationFilePath"] != nil
      || env["XCTestSessionIdentifier"] != nil
      || env["XCTestBundlePath"] != nil
      || env["BYOK_DISABLE_ANALYTICS"] == "1"
    {
      return true
    }

    let args = processInfo.arguments
    if args.contains("-BYOKDisableAnalytics")
      || args.contains("-BYOKSeedPreset")
      || args.contains("UI_TEST_SCREENSHOTS")
    {
      return true
    }
    return false
  }

  nonisolated static var isDisabled: Bool {
    BYOKProductAnalyticsPolicy.isDisabled
  }

  nonisolated static var isFeatureEnabled: Bool {
    !isDisabled
  }

  nonisolated static func shareUsageDataPreference(
    in defaults: UserDefaults = .standard
  ) -> Bool {
    defaults.object(forKey: preferenceKey) as? Bool ?? true
  }

  nonisolated static func isCollectionAllowed(
    in defaults: UserDefaults = .standard,
    ignoreTestSuppression: Bool = false,
    ignoreKillSwitch: Bool = false
  ) -> Bool {
    if !ignoreKillSwitch && isDisabled {
      return false
    }
    if !ignoreTestSuppression && isSuppressedForTesting {
      return false
    }
    return shareUsageDataPreference(in: defaults)
  }

  static var isEnabled: Bool {
    get { isCollectionAllowed() }
    set { UserDefaults.standard.set(newValue, forKey: preferenceKey) }
  }

  nonisolated static func makeConfiguration(enabled: Bool) -> AppAnalyticsConfiguration {
    AppAnalyticsConfiguration(
      appID: "byokchat",
      appKey: Bundle.main.bundleIdentifier ?? "com.hoangbkit.byokchat",
      baseURL: URL(string: "https://analytics.133043.xyz")!,
      enabled: enabled,
      storageMode: .inMemory
    )
  }

  static let configuration = makeConfiguration(enabled: isEnabled)

  static var activeClient: AppAnalyticsClient? {
    isFeatureEnabled ? client : nil
  }

  static let client = AppAnalyticsClient(configuration: configuration)

  private static var pendingTrack: Task<Void, Never>?

  static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) async {
    defaults.set(enabled, forKey: preferenceKey)
    if defaults === UserDefaults.standard, isFeatureEnabled {
      await client.setEnabled(isSuppressedForTesting ? false : enabled)
    }
  }

  static func reportError(
    _ code: String,
    component: String,
    severity: AppAnalyticsErrorSeverity = .error
  ) {
    guard isEnabled else { return }
    let cleanCode = BYOKAnalyticsErrorClassifier.sanitizeSlug(code)
    let cleanComponent = BYOKAnalyticsErrorClassifier.sanitizeSlug(component)
    Task {
      guard isEnabled else { return }
      try? await client.trackError(cleanCode, component: cleanComponent, severity: severity)
    }
  }

  static func reportError(
    operation: String,
    component: String,
    error: Error,
    severity: AppAnalyticsErrorSeverity? = nil
  ) {
    guard isEnabled else { return }
    guard let report = BYOKAnalyticsErrorClassifier.productAnalyticsReport(
      operation: operation,
      component: component,
      error: error,
      severityOverride: severity == .fatal ? .fatal : nil
    ) else { return }
    let resolvedSeverity: AppAnalyticsErrorSeverity =
      severity ?? (report.severity == .fatal ? .fatal : .error)
    reportError(report.code, component: report.component, severity: resolvedSeverity)
  }

  static func reportError(
    operation: String,
    component: String,
    persistedChatErrorCode: String?,
    severity: AppAnalyticsErrorSeverity? = nil
  ) {
    guard isEnabled else { return }
    guard let report = BYOKAnalyticsErrorClassifier.productAnalyticsReport(
      operation: operation,
      component: component,
      persistedChatErrorCode: persistedChatErrorCode,
      severityOverride: severity == .fatal ? .fatal : nil
    ) else { return }
    let resolvedSeverity: AppAnalyticsErrorSeverity =
      severity ?? (report.severity == .fatal ? .fatal : .error)
    reportError(report.code, component: report.component, severity: resolvedSeverity)
  }

  nonisolated static func providerComponent(
    prefix: String,
    providerKind: ProviderKind
  ) -> String {
    BYOKAnalyticsErrorClassifier.providerComponent(prefix: prefix, providerKind: providerKind)
  }

  nonisolated static func providerComponent(
    prefix: String,
    providerID: ProviderID?
  ) -> String {
    BYOKAnalyticsErrorClassifier.providerComponent(prefix: prefix, providerID: providerID)
  }

  static func track(_ event: Event, detail: String?) {
    guard isEnabled else { return }
    let previousTrack = pendingTrack
    pendingTrack = Task {
      await previousTrack?.value
      guard isEnabled else { return }
      try? await client.track(event.rawValue, dimension: detail)
    }
  }

  static func track(_ event: Event, dimension: Dimension? = nil) {
    guard isEnabled else { return }
    let previousTrack = pendingTrack
    pendingTrack = Task {
      await previousTrack?.value
      guard isEnabled else { return }
      try? await client.track(event.rawValue, dimension: dimension?.rawValue)
    }
  }
}

extension BYOKProductAnalyticsDimension {
  init(feature: MacProFeature) {
    switch feature {
    case .themes:
      self = .themes
    case .providerAccounts:
      self = .providers
    case .projects:
      self = .projects
    case .mcpServers:
      self = .mcp
    case .analytics:
      self = .analyticsHistory
    case .chatSearch:
      self = .chatSearch
    }
  }
}

@MainActor
extension View {
  @ViewBuilder
  func managesMacAnalyticsIfEnabled(_ client: AppAnalyticsClient?) -> some View {
    if let client {
      self.managesAnalytics(client)
    } else {
      self
    }
  }
}
