# Declared Age Range (iOS & macOS)

Official documentation for BYOKchat's Apple `DeclaredAgeRange` compliance implementation across **iOS (`BYOKchat`)** and **macOS (`BYOKmac`)**.

- **Regulatory context:** California AB 1043 (Digital Age Assurance Act, Civil Code §§ 1798.500–1798.505, amended by AB 1856; effective January 1, 2027 for new downloads and July 1, 2027 for existing installs).
- **Policy:** **Minimal pass-through, once per eligible install.** Requests the statutory OS age brackets (`ageGates: 13, 16, 18`), discards the returned response without storing, logging, or transmitting it, and preserves normal local/BYOK usage while keeping remote analytics and Starter Preview hard-disabled.

---

## 1. Entitlements & Framework Linking

Configured in [project.yml](../project.yml) (never edit `BYOKchat.xcodeproj` directly):

- **iOS (`BYOKchat`, deployment target iOS 26.0):**
  - [BYOKchat.entitlements](../BYOKchat/Resources/BYOKchat.entitlements) enables `com.apple.developer.declared-age-range: true`.
- **macOS (`BYOKmac`, deployment target macOS 15.0):**
  - [BYOKmac.entitlements](../BYOKmac/Resources/BYOKmac.entitlements) enables `com.apple.developer.declared-age-range: true` alongside explicit sandbox entitlements (`app-sandbox`, `network.client`, `files.user-selected.read-write`, `device.audio-input`).
  - Weak-links `DeclaredAgeRange.framework` (`weak: true`) in [project.yml](../project.yml) so the app still launches on macOS 15.0–25.x.
- **Signing:** Both targets use `CODE_SIGN_STYLE: Automatic`; GitHub Actions [release.yml](../.github/workflows/release.yml) builds unsigned (`CODE_SIGNING_ALLOWED=NO`).

---

## 2. Runtime Lifecycle & Guardrails

Implemented in [BYOKDeclaredAgeRange.swift](../BYOKchat/App/BYOKDeclaredAgeRange.swift) (iOS) and [MacDeclaredAgeRange.swift](../BYOKmac/App/MacDeclaredAgeRange.swift) (macOS):

1. **OS & regional eligibility (`26.2+`):**
   - Guards on `#available(iOS 26.2, *)` / `#available(macOS 26.2, *)` and calls `AgeRangeService.shared.isEligibleForAgeFeatures`.
   - Exits silently when `!isEligibleForAgeFeatures` so users outside regulated jurisdictions (and macOS builds where Apple reports `false`) never see a prompt.
2. **Once per eligible install:**
   - Calls `@Environment(\.requestAgeRange)` with `ageGates: 13, 16, 18` (California's `< 13`, `13–15`, `16–17`, `18+` brackets).
   - Marks `UserDefaults` key `"byokchat.ageRange.requested.v1"` **only after** `isEligibleForAgeFeatures == true` and `requestAgeRange` returns a response (whether `.sharing` or `.declinedSharing`).
   - Non-eligible regions and transient errors do not set the key; `CancellationError` resets `didAttemptInSession` so a cancelled task can retry later in the session.
   - Other `AgeRangeService.Error` values (`.notAvailable`, `.invalidRequest`, etc.) fail silently without alerting or blocking startup.
3. **Data minimization:**
   - The returned `AgeRangeService.Response` is immediately discarded (`_ = try await ...`)—never persisted, logged to `TelemetrySQLiteStore`, or transmitted over the network.
4. **Test & screenshot suppression:**
   - Suppressed whenever `XCTestConfigurationFilePath`, `XCTestSessionIdentifier`, `XCTestBundlePath`, `-BYOKSeedPreset`, or `UI_TEST_SCREENSHOTS` is present.
5. **UI presentation & overlap guards:**
   - **iOS ([AppRootView.swift](../BYOKchat/App/AppRootView.swift)):** Attached via `requestsDeclaredAgeRangeIfEligible(when:isRequestInFlight:)` after `bootstrap.state == .ready`, onboarding completion, and with no Settings/root error active. Tracks `isRequestingAgeRange` so `requestReview()` never overlaps while an age-range prompt is in flight.
   - **macOS ([BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift)):** Attached via `requestsMacDeclaredAgeRangeIfEligible(when:)` on the main window (`@available(macOS 26.0, *)`) once onboarding is complete and startup is ready.

---

## 3. Policy Alignment Guardrails

- **Remote product analytics:** Hard-disabled via `BYOKProductAnalyticsPolicy.isDisabled = true` in [BYOKProductAnalytics.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BYOKProductAnalytics.swift). If remote analytics is ever re-enabled, gate collection on the resolved age bracket (`18+` / `16+`).
- **Starter Preview:** Hard-disabled via `StarterPreviewConfiguration.isFeatureEnabled = false` (see [starter-preview.md](./starter-preview.md)). If re-enabled with a hosted service, gate `< 13` and unknown/declined brackets in regulated regions.

---

## 4. Key Files

- [project.yml](../project.yml)
- [BYOKchat.entitlements](../BYOKchat/Resources/BYOKchat.entitlements) & [BYOKmac.entitlements](../BYOKmac/Resources/BYOKmac.entitlements)
- [BYOKDeclaredAgeRange.swift](../BYOKchat/App/BYOKDeclaredAgeRange.swift) & [AppRootView.swift](../BYOKchat/App/AppRootView.swift)
- [MacDeclaredAgeRange.swift](../BYOKmac/App/MacDeclaredAgeRange.swift) & [BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift)
