# Local Notifications

Official documentation for BYOKchat's local notifications feature across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

Local notifications use Apple's `UserNotifications` framework with **no push entitlements, no `UIBackgroundModes`, and no app icon badges** (`.alert` and optional `.sound` only).

---

## 1. Triggers & Notification Copy

Shared payload formatting and suppression policy live in [LocalNotificationPolicy.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LocalNotificationPolicy.swift).

| Event (`LocalNotificationEvent`) | Default (when enabled) | Title | Body | Identifier |
| :--- | :---: | :--- | :--- | :--- |
| **Response completed** (`.turnCompleted`) | **On** | Chat title *(fallback `"BYOK Chat"`; macOS temporary Quick Chat: `"Temporary Chat"`)* | `Response ready` | `byok.turn.<conversationID>` |
| **MCP approval / elicitation** (`.actionRequired`) | **On** | Same as above | `Tool approval needed` / `Input needed to continue` | `byok.mcp.<requestID>` |
| **Response failed** (`.turnFailed`) | **On** | Same as above | `Response couldn't finish` | `byok.turn.<conversationID>` |

- **Single-outcome guarantee per generation:** Because `ChatRuntime` yields `.failed` and then throws on error, both [ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift) (iOS) and [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) (macOS) track a dedicated `didEmitNotificationOutcome` flag per generation so each turn emits at most one notification.
- **Threading & replacement:** All notifications set `threadIdentifier = conversationID.rawValue`. Turn outcomes reuse `byok.turn.<conversationID>` so newer outcomes replace earlier unread ones for the same chat instead of stacking duplicates.

---

## 2. Suppression & Lifecycle Hygiene

### Suppression Rules (Stay Silent When…)
1. **Opt-in & permissions:** Master toggle (`notificationsEnabled`) is Off (default), matching category toggle is Off, or OS authorization is not `.authorized` / `.provisional`.
2. **Manual stop / cancellation:** `.cancelled` and `CancellationError` never notify.
3. **Already viewing the conversation:**
   - **iOS (`allowForegroundOtherConversations = false`):** Strictly background-only (`scenePhase == .background`). Both `.active` and `.inactive` (Control Center, app switcher, system sheets) stay silent, and `willPresent` always returns `[]`.
   - **macOS (`allowForegroundOtherConversations = true`):** Silent whenever `NSApp.isActive` **and** the target conversation is visible on **either** the key main window **or** the open Quick Chat panel (including saved chats moved between Quick Chat and the main window mid-generation). Notifies when viewing another chat, another app, or after hiding Quick Chat; `willPresent` returns `[.banner, .sound]` (or `[.banner]`) for unfocused chats.
4. **Short-turn debounce:** `.turnCompleted` is skipped when elapsed turn duration `< 3s` (`LocalNotificationPolicy.defaultMinimumCompletionDurationSeconds`). `.actionRequired` and `.turnFailed` are never debounced.
5. **Testing / non-bundled runs:** Suppressed when `BYOKAppAnalytics.isSuppressedForTesting` is `true` (iOS) or when `XCTestConfigurationFilePath != nil` / `Bundle.main.bundleURL.pathExtension != "app"` (macOS).

### Auto-Clear & Async Race Protection
- **In-flight race protection:** Both coordinators track per-identifier/conversation invalidation tokens plus a global `clearAllGeneration`. If a chat is deleted, focused, an MCP request resolves, or notifications are disabled while `UNUserNotificationCenter.add(_:)` is in flight, the scheduled notification is immediately removed from pending and delivered queues.
- **Automatic cleanup triggers:**
  - Viewing/focusing a conversation clears delivered notifications matching `threadIdentifier == conversationID.rawValue`.
  - Resolving or cancelling an MCP approval/elicitation clears `byok.mcp.<requestID>`.
  - Turning off `notificationsEnabled` clears all pending and delivered notifications immediately.
  - Deleting a conversation clears pending/delivered notifications for that chat.
  - **Delete All Conversations**, **startup recovery**, and **`.replaceExisting` backup import** clear all pending/delivered notifications while **preserving** the user's notification preferences.
  - **Full app data reset** clears all pending/delivered notifications **and** resets stored notification preferences to defaults.

---

## 3. Settings & OS Permission Flow

### Stored Preferences (`UserDefaults`, Excluded from Backups)
Shared across [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift) (iOS) and [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift) (macOS):

| Key | Property | Default |
| :--- | :--- | :---: |
| `byokchat.notifications.enabled` | `notificationsEnabled` | `false` |
| `byokchat.notifications.turnCompleted` | `notifyOnTurnCompleted` | `true` |
| `byokchat.notifications.actionRequired` | `notifyOnActionRequired` | `true` |
| `byokchat.notifications.turnFailed` | `notifyOnTurnFailed` | `true` |
| `byokchat.notifications.soundEnabled` | `notificationSoundEnabled` | `true` |

### Permission State Machine
- Cold launch never requests notification permission. Authorization (`requestAuthorization(options: [.alert, .sound])`) is only requested when the user turns the master toggle **On** in Settings.
- If OS permission is `.denied`, the toggle remains Off (or shows `"Disabled in Settings"` if previously enabled) with a direct button to OS Notification Settings (`UIApplication.openNotificationSettingsURLString` on iOS; `x-apple.systempreferences:com.apple.Notifications-Settings.extension` on macOS).
- Authorization status refreshes whenever Settings opens and whenever the app becomes active.

### Platform Settings UI
- **iOS:** **Notifications** row in `Section("AI")` of [SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift) pushing [NotificationsSettingsView.swift](../BYOKchat/Features/Settings/NotificationsSettingsView.swift) (`Allow Notifications`, `Notify When` category toggles, `Sound`).
- **macOS:** Compact 1-row `MacSettingsCard` in `MacGeneralSettingsView` ([MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift)) with `Allow notifications` toggle and a `Configure…` sheet (`MacNotificationsConfigSheet`) for category and sound toggles.

---

## 4. Deep-Linking & App Lifecycle

Every notification attaches `userInfo` keys (`conversationID`, `surface`, `isTemporary`, `kind`), parsed back via `LocalNotificationPolicy.route(from:)`.

- **iOS ([BYOKchatApp.swift](../BYOKchat/App/BYOKchatApp.swift), [AppRootView.swift](../BYOKchat/App/AppRootView.swift), [LocalNotificationCoordinator.swift](../BYOKchat/App/LocalNotificationCoordinator.swift)):**
  - `LocalNotificationDelegateBridge` attaches in `BYOKchatApp.init()` (capturing cold-launch taps) and rebinds on `restartApp()`.
  - Once `bootstrap.state == .ready && hasCompletedOnboarding`, `AppRootView` dismisses Settings/sidebar and calls `selectConversation(id)` (safe no-op if deleted).
  - Visibility sync tracks `scenePhase == .background` and the active visible conversation ID.
- **macOS ([BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift), [MacShellView.swift](../BYOKmac/App/MacShellView.swift), [MacNotificationCoordinator.swift](../BYOKmac/App/MacNotificationCoordinator.swift)):**
  - `MacNotificationDelegateBridge` buffers cold-launch taps until `model.startupState == .ready` and window/Quick Chat handlers are wired.
  - `.main` routes call `bringMainWindowToFront()` + `model.requestOpenConversationInMainWindow(conversationID)`.
  - `.quickChat` routes focus Quick Chat when matching (temporary sessions only if still active; saved Quick Chats fall back to the main window if Quick Chat switched away).

---

## 5. Key Source & Test Files

- **Core:** [LocalNotificationPolicy.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LocalNotificationPolicy.swift)
- **iOS:** [LocalNotificationCoordinator.swift](../BYOKchat/App/LocalNotificationCoordinator.swift), [NotificationsSettingsView.swift](../BYOKchat/Features/Settings/NotificationsSettingsView.swift), [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift), [AppRootView.swift](../BYOKchat/App/AppRootView.swift), [BYOKchatApp.swift](../BYOKchat/App/BYOKchatApp.swift)
- **macOS:** [MacNotificationCoordinator.swift](../BYOKmac/App/MacNotificationCoordinator.swift), [MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift), [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift), [MacShellView.swift](../BYOKmac/App/MacShellView.swift), [BYOKmacApp.swift](../BYOKmac/App/BYOKmacApp.swift)
- **Tests:**
  - [LocalNotificationPolicyTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/LocalNotificationPolicyTests.swift)
  - [LocalNotificationCoordinatorTests.swift](../Tests/BYOKchatAppTests/LocalNotificationCoordinatorTests.swift)
  - [MacNotificationCoordinatorTests.swift](../Tests/BYOKmacTests/MacNotificationCoordinatorTests.swift)
