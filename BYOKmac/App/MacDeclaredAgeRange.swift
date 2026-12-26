import Foundation
import SwiftUI

#if canImport(DeclaredAgeRange)
@preconcurrency import DeclaredAgeRange
#endif

/// Minimal California AB 1043 pass-through compliance hook for macOS.
/// Requests the OS age-bracket signal once per eligible install without
/// storing, logging, or transmitting the returned age range.
@MainActor
enum MacDeclaredAgeRange {
  nonisolated static let completedRequestKey = "byokchat.ageRange.requested.v1"

  nonisolated static var isSuppressedForTesting: Bool {
    let processInfo = ProcessInfo.processInfo
    let env = processInfo.environment
    if env["XCTestConfigurationFilePath"] != nil
      || env["XCTestSessionIdentifier"] != nil
      || env["XCTestBundlePath"] != nil
    {
      return true
    }

    let args = processInfo.arguments
    if args.contains("-BYOKSeedPreset")
      || args.contains("UI_TEST_SCREENSHOTS")
    {
      return true
    }
    return false
  }
}

@MainActor
extension View {
  @ViewBuilder
  func requestsMacDeclaredAgeRangeIfEligible(when ready: Bool) -> some View {
    #if canImport(DeclaredAgeRange)
    if #available(macOS 26.0, *) {
      modifier(MacDeclaredAgeRangeModifier(isReadyToRequest: ready))
    } else {
      self
    }
    #else
    self
    #endif
  }
}

#if canImport(DeclaredAgeRange)
@available(macOS 26.0, *)
@MainActor
private struct MacDeclaredAgeRangeModifier: ViewModifier {
  let isReadyToRequest: Bool

  @Environment(\.requestAgeRange) private var requestAgeRange
  @AppStorage(MacDeclaredAgeRange.completedRequestKey) private var hasRequestedAgeRange = false
  @State private var didAttemptInSession = false

  func body(content: Content) -> some View {
    content.task(id: isReadyToRequest) {
      guard isReadyToRequest, !didAttemptInSession, !hasRequestedAgeRange else { return }
      guard !MacDeclaredAgeRange.isSuppressedForTesting else { return }
      didAttemptInSession = true

      guard #available(macOS 26.2, *) else { return }

      do {
        guard try await AgeRangeService.shared.isEligibleForAgeFeatures else { return }
        _ = try await requestAgeRange(ageGates: 13, 16, 18)
        hasRequestedAgeRange = true
      } catch is CancellationError {
        didAttemptInSession = false
      } catch {
        // Stay silent on .notAvailable, .invalidRequest, or transient OS errors.
      }
    }
  }
}
#endif
