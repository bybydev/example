# Local Notifications Plan (iOS & macOS)

> **Status:** Proposal / Design Draft — not yet implemented.
> **Scope:** Shared pure-Swift policy in `BYOKchatProviderCore`, plus platform adapters, Settings UI, and deep-linking for iOS (`BYOKchat`) and macOS (`BYOKmac`). Also notes optional macOS App Nap protection and future iOS `BGContinuedProcessingTask` pairing.

---

## 1. Goals & UX Principles

BYOK Chat supports long-running reasoning models, multi-round tool loops (up to 8 rounds in [ChatRuntime.swift](../Sources/BYOKchatProviderCore/ChatRuntime.swift)), and interactive MCP tool approvals/elicitations. When a user switches apps or windows mid-turn, they currently have no signal that a response finished, failed, or is blocked waiting for their input.

Design guardrails:

- **Opt-in, never prompted on cold launch:** Master toggle defaults to **Off**. Enabling it in Settings triggers `UNUserNotificationCenter.requestAuthorization(options: [.alert, .sound])`.
- **Quiet when already looking:** Never notify for the conversation currently visible and focused.
- **Privacy-first copy by default:** Show only status + conversation title (never message body previews), with a **Hide Chat Titles** toggle that redacts titles to generic `"BYOK Chat"` notifications for Lock Screen privacy.
- **No persistent badge clutter:** Use banners/alerts + optional sound (no red icon badge by default), and automatically clear delivered notifications once the user views that chat.
- **Clean teardown on delete/reset:** Deleting a chat clears its delivered notifications; **Reset All App Data** resets notification preferences and clears all pending/delivered notifications.

---

## 2. Current Baseline in This Codebase

- **iOS background survival:** [BackgroundActivityKeeper.swift](../BYOKchat/App/BackgroundActivityKeeper.swift) wraps active turns in `UIApplication.beginBackgroundTask` (~30s grace window), wired in [AppModel.swift](../BYOKchat/App/AppModel.swift) and [ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift). When time runs out, `handleBackgroundExpiration()` calls `stop(id)` on active conversations.
- **macOS background execution:** Runs natively in the background (with menu bar Quick Chat in [MacMenuBarController.swift](../BYOKmac/App/MacMenuBarController.swift)), though [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) does not yet hold a `ProcessInfo.processInfo.beginActivity` assertion against App Nap.
- **Turn lifecycle hooks:**
  - iOS: [ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift) consumes `.completed`, `.cancelled`, `.failed`, and `handleBackgroundExpiration()`.
  - macOS: [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) consumes `.completed`, `.cancelled`, and `.failed` (and distinguishes temporary Quick Chat sessions via `isTemporary`).
- **Interactive MCP pause hooks:**
  - Shared centers: `approvalCenter` and `elicitationCenter` in [BYOKCoreServices.swift](../Sources/BYOKchatProviderCore/BYOKCoreServices.swift).
  - iOS: `MCPManagementModel` in [AppModel.swift](../BYOKchat/App/AppModel.swift) observes `pendingApprovals` and `pendingElicitations`.
  - macOS: [MacMCPModel.swift](../BYOKmac/App/MacMCPModel.swift) observes `pendingApprovals` and `pendingElicitations`.
- **Existing conversation routing:**
  - iOS: `openConversation(_:initialScrollMessageID:)` in [AppRootView.swift](../BYOKchat/App/AppRootView.swift).
  - macOS: `pendingMainWindowConversationID` + `openConversationRequestID` in [MacAppModel.swift](../BYOKmac/App/MacAppModel.swift), consumed by [MacShellView.swift](../BYOKmac/App/MacShellView.swift), plus `bringMainWindowToFront()` in [BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift).

---

## 3. Triggers, Suppression & Copy

### 3.1 Trigger Events

| Event | Codebase Hook | Default (when master On) | Copy (Standard / Hide Titles) |
|---|---|---|---|
| **Response completed** | iOS: `ChatManagementModel` (`.completed`)<br>macOS: `MacChatSessionModel` (`.completed`) | **On** | Title: `<Chat Title>` / `BYOK Chat`<br>Body: `Response ready` |
| **Action required (MCP approval / elicitation)** | iOS: `MCPManagementModel` (`pendingApprovals` / `pendingElicitations`)<br>macOS: `MacMCPModel` (`pendingApprovals` / `pendingElicitations`) | **On** | Title: `<Chat Title>` / `BYOK Chat`<br>Body: `Tool approval needed` or `Input needed to continue` |
| **Response failed or interrupted** (incl. iOS background expiration) | iOS: `ChatManagementModel` (`.failed` + `handleBackgroundExpiration()`)<br>macOS: `MacChatSessionModel` (`.failed`) | **On** | Title: `<Chat Title>` / `BYOK Chat`<br>Body: `Stopped in background` (expiration) or `Response couldn't finish` |

### 3.2 Suppression Rules (Stay Silent When…)

1. **Disabled or unauthorized:** Master toggle or matching category toggle is Off, or OS authorization status is `.denied` / `.notDetermined`.
2. **Manual cancellation:** User explicitly tapped Stop (`.cancelled`). Note: iOS `handleBackgroundExpiration()` must be tagged distinctly (`.backgroundExpired`) so it is not suppressed as a manual stop.
3. **Already viewing that conversation:**
   - **iOS:** `scenePhase == .active`, the conversation is the active visible chat in [AppRootView.swift](../BYOKchat/App/AppRootView.swift), and neither `isSettingsPresented` nor `isSidebarPresented` is open.
   - **macOS:** `NSApp.isActive`, and either:
     - the main window is visible/key and `navigation.displayedID == conversationID` ([MacShellView.swift](../BYOKmac/App/MacShellView.swift)), or
     - the turn belongs to Quick Chat and the Quick Chat panel is visible ([MacQuickChatModel.swift](../BYOKmac/App/MacQuickChatModel.swift)).
4. **Short-turn noise guard (completion only):** Optionally skip notifying for very fast completions (e.g., `< 3s`) if the user briefly flicked away. Never debounce **MCP action required** or **background expiration**.
5. **Testing / Screenshot runs:** Suppress whenever `XCTestConfigurationFilePath != nil` or `UI_TEST_SCREENSHOTS` is set (matching `BYOKAppAnalytics.isSuppressedForTesting`).

### 3.3 Identifier & Notification Center Hygiene

- **`threadIdentifier`:** `conversationID.rawValue` (groups per chat).
- **Stable `request.identifier`:**
  - Turn outcomes: `byok.turn.<conversationID>` — newer completion/failure replaces any unread turn notification for the same chat instead of stacking duplicates.
  - MCP prompts: `byok.mcp.<requestID>` — removed immediately via `removeDeliveredNotifications(withIdentifiers:)` if resolved in-app.
- **`userInfo` payload:**
  - `"conversationID": conversationID.rawValue`
  - `"surface": "main" | "quickChat"`
  - `"kind": "completed" | "actionRequired" | "failed"`
- **Auto-clear on view:** Opening a conversation (or foregrounding onto it) clears all delivered notifications matching `threadIdentifier == conversationID.rawValue`.

---

## 4. Settings & Permission UX

### 4.1 Stored Preferences

Shared keys persisted in `UserDefaults` via [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift) and [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift) (and cleared in `reset()`):

- `notificationsEnabled: Bool = false`
- `notifyOnTurnCompleted: Bool = true`
- `notifyOnActionRequired: Bool = true`
- `notifyOnTurnFailed: Bool = true`
- `notificationSoundEnabled: Bool = true`
- `hideNotificationTitles: Bool = false`

*(Device-local preference; intentionally excluded from cross-device backup/portability archives.)*

### 4.2 OS Permission Flow

1. When the user turns **Enable Notifications** on:
   - Query `UNUserNotificationCenter.current().notificationSettings().authorizationStatus`.
   - `.notDetermined` → call `requestAuthorization(options: [.alert, .sound])`. If granted, persist `notificationsEnabled = true`; if denied, keep toggle Off and show the inline denied banner.
   - `.authorized` / `.provisional` → persist `notificationsEnabled = true`.
   - `.denied` → keep toggle Off and show an inline warning banner with an **Open Settings** button:
     - **iOS:** `UIApplication.openNotificationSettingsURLString` (fallback `UIApplication.openSettingsURLString`).
     - **macOS:** `x-apple.systempreferences:com.apple.Notifications-Settings.extension`.
2. Refresh `authorizationStatus` whenever Settings appears and whenever the app becomes active (`scenePhase == .active` on iOS; `NSApplication.didBecomeActiveNotification` on macOS).

### 4.3 iOS Settings UI

- **Entry point:** Add a **Notifications** `NavigationLink` row in [SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift) with summary text (`"Off"`, `"On"`, or `"Disabled in Settings"`), matching the `WebAccessSettingsView` pattern.
- **Subpage (`BYOKchat/Features/Settings/NotificationsSettingsView.swift`):** Styled like [WebAccessSettingsView.swift](../BYOKchat/Features/Settings/WebAccessSettingsView.swift):
  - **Section 1:** Master toggle (`Allow Notifications`) + conditional orange warning row & `Open iOS Settings` button when OS permission is `.denied`.
  - **Section 2 (`Notify When`, shown when enabled):**
    - `Response Ready`
    - `Tool Approval Needed` *(footer: "Alert when an MCP tool pauses for your approval or input.")*
    - `Response Failed or Interrupted`
  - **Section 3 (`Style & Privacy`, shown when enabled):**
    - `Sound`
    - `Hide Chat Titles` *(footer: "Show generic notifications without conversation titles on the Lock Screen.")*

### 4.4 macOS Settings UI

- **Placement:** Add a `MacSettingsCard("Notifications")` inside `MacGeneralSettingsView` in [MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift) (above Analytics), keeping the existing single-column Settings layout without adding a new tab:
  - Master switch (`Enable desktop notifications`) + conditional warning row with `Open System Settings` button when `.denied`.
  - When enabled, separated by `MacSettingsDivider()`:
    - `Response ready`
    - `Tool approval or input needed`
    - `Response failed`
    - `Play sound`
    - `Hide chat titles`

---

## 5. Deep-Linking & Foreground Handoff

### 5.1 iOS
1. Register the `UNUserNotificationCenterDelegate` early during app launch in [BYOKchatApp.swift](../BYOKchat/App/BYOKchatApp.swift) so cold-launch taps are captured before SwiftUI finishes mounting.
2. Store `pendingOpenConversationID: ConversationID?` + `routeRevision: UInt` on `LocalNotificationCoordinator` (owned by `AppModel`).
3. In [AppRootView.swift](../BYOKchat/App/AppRootView.swift), consume the pending route once `bootstrap.state == .ready` (and on subsequent `routeRevision` changes):
   - Verify `model.chats.hasConversation(id)` (safe no-op if deleted).
   - Dismiss `isSettingsPresented = false`, close the sidebar drawer if open, and call `selectConversation(id)`.
4. Sync active visibility state (`scenePhase`, visible `ConversationID`, modal/drawer state) back to `LocalNotificationCoordinator` so suppression and auto-clearing stay exact.

### 5.2 macOS
1. Set `UNUserNotificationCenter.current().delegate` inside `BYOKmacAppDelegate` ([BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift)) on launch.
2. On tap:
   - If `surface == "quickChat"` (temporary Quick Chat thread): show/focus the Quick Chat panel via `MacQuickChatCoordinator` (no-op if the temporary session was discarded).
   - Otherwise: call `bringMainWindowToFront()` and `model.requestOpenConversation(id)` — reusing the existing `pendingMainWindowConversationID` / `openConversationRequestID` flow in [MacAppModel.swift](../BYOKmac/App/MacAppModel.swift) and [MacShellView.swift](../BYOKmac/App/MacShellView.swift).
3. In `willPresent`: return `[.banner, .sound]` (or `[.banner]` when sound is off) only if the suppression policy permits foreground delivery (e.g., user is active in another thread); otherwise return `[]`.
4. **Companion macOS improvement:** Wrap active generations in [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) with `ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "BYOK Chat response streaming")` so App Nap doesn't throttle hidden Mac windows before they finish and notify.

---

## 6. Architecture & File-by-File Plan

### A. Shared Core (`Sources/BYOKchatProviderCore`) — Pure Swift, Platform-Neutral
No `UserNotifications` import here so core remains cross-platform and 100% unit-testable:

- **New `Sources/BYOKchatProviderCore/LocalNotificationPolicy.swift`**:
  - `LocalNotificationPreferences: Equatable, Sendable`
  - `LocalNotificationEvent: Equatable, Sendable` (`.turnCompleted`, `.actionRequired(kind: .approval | .elicitation, requestID:)`, `.turnFailed`, `.backgroundExpired`)
  - `LocalNotificationContext: Equatable, Sendable` (`isAppActive`, `visibleConversationID`, `isQuickChatVisible`, `isTemporaryConversation`, `turnDurationSeconds`)
  - `LocalNotificationPayload: Equatable, Sendable` (`identifier`, `threadIdentifier`, `title`, `body`, `playSound`, `userInfo`)
  - Pure decision function `LocalNotificationPolicy.payload(for:conversationID:conversationTitle:preferences:context:) -> LocalNotificationPayload?`

### B. iOS (`BYOKchat`)
- **New `BYOKchat/App/LocalNotificationCoordinator.swift`** (`@MainActor @Observable`):
  - Owns `UNUserNotificationCenterDelegate` bridge (using `nonisolated` Obj-C delegate methods hopping safely to `@MainActor` under Swift 6 strict concurrency), `authorizationStatus`, `post(...)`, `clear(conversationID:)`, `clear(requestID:)`, `clearAll()`, and pending deep-link route state.
- **Edit [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift)**: add notification properties, `notificationsSummaryText`, and `reset()` cleanup.
- **Edit [AppModel.swift](../BYOKchat/App/AppModel.swift)**: own `notifications: LocalNotificationCoordinator`, wire `ChatManagementModel` callbacks and `MCPManagementModel` approval/elicitation diffs, and hook deletion/reset cleanup.
- **Edit [ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift)**: record `turnStartedAt` per active turn and separate `handleBackgroundExpiration()` from user `stop(id)`.
- **Edit [BYOKchatApp.swift](../BYOKchat/App/BYOKchatApp.swift) & [AppRootView.swift](../BYOKchat/App/AppRootView.swift)**: attach delegate on launch, sync visibility state, consume deep-link routes after bootstrap.
- **New `BYOKchat/Features/Settings/NotificationsSettingsView.swift` & Edit [SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift)**: add Settings row and subpage.

### C. macOS (`BYOKmac`)
- **New `BYOKmac/App/MacNotificationCoordinator.swift`** (`@MainActor @Observable`):
  - macOS `UNUserNotificationCenter` adapter, authorization status refresh, and `openSystemNotificationSettings()`.
- **Edit [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift)**: add notification properties and `reset()` cleanup.
- **Edit [MacAppModel.swift](../BYOKmac/App/MacAppModel.swift), [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift), [MacMCPModel.swift](../BYOKmac/App/MacMCPModel.swift)**: wire turn completion/failure events (including `isTemporary`), MCP diffs, App Nap activity token, and deletion/reset cleanup.
- **Edit [BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift) & [MacShellView.swift](../BYOKmac/App/MacShellView.swift)**: attach delegate in `BYOKmacAppDelegate`, route taps to main window or Quick Chat, sync visible conversation and clear delivered notifications on selection/focus.
- **Edit [MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift)**: add `Notifications` card to `MacGeneralSettingsView`.

*(No `project.yml` entitlements or Info.plist permission keys are required for local `UserNotifications`.)*

---

## 7. Verification & Test Plan

### Unit Tests (`BYOKchatProviderCoreTests`, `BYOKchatAppTests`, `BYOKmacTests`)
- **`LocalNotificationPolicyTests`:**
  - All trigger types, master and per-category toggles, and `hideNotificationTitles` redaction.
  - Suppression when viewing the same chat vs. another chat vs. backgrounded.
  - Short-turn debounce for `.turnCompleted` and non-debouncing for `.actionRequired` / `.backgroundExpired`.
  - Temporary Quick Chat routing metadata (`surface == "quickChat"`) and stable identifier formatting.
- **Preference persistence & reset tests** for both `AppPreferencesModel` and `MacPreferencesModel`.
- **MCP diff tests** ensuring repeated stream snapshots of the same pending approval/elicitation do not re-post duplicate notifications, and resolved requests clear their delivered notification.

### Manual Device Checklist
- **Permission flow:** First enable → Allow; first enable → Deny → warning banner appears → Open Settings → enable → return to app refreshes state automatically.
- **Background completion & deep-link:** Both warm resume and cold launch tap land directly on the target conversation and clear the notification.
- **MCP action required:** Background/unfocus while a tool requests approval → notification fires → approving in-app dismisses delivered notification.
- **Multi-chat (macOS):** Start a turn in Chat A, switch to Chat B → verify chosen foreground behavior (see Open Question #1).
- **Deletion & reset:** Deleting a chat or resetting app data removes delivered notifications; tapping a stale notification is a safe no-op.

---

## 8. Open Questions to Decide Before Implementing

1. **Foreground other-chat notifications:** When the app *is* active, should notifications fire for turns finishing in a **different** chat (helpful on macOS multi-chat), or **only** when the entire app is backgrounded/inactive?
2. **Short-turn completion threshold:** Should fast completions under ~3 seconds be suppressed when briefly switching away, or should every background completion notify?
3. **macOS App Nap assertion:** Bundle `ProcessInfo.processInfo.beginActivity` in `MacChatSessionModel` as part of this feature?
4. **Future pairing with iOS `BGContinuedProcessingTask`:** Once local notifications are in place, upgrading iOS background survival from ~30s (`BackgroundActivityKeeper`) to iOS 26 `BGContinuedProcessingTask` will plug directly into the same completion/action-required/expiration hooks.
