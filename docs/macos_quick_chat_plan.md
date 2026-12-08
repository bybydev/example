# Implementation Plan: macOS Menu Bar & Floating Quick Chat

**Target:** `BYOKmac` (macOS 15.0+, App Sandboxed / Mac App Store)  
**Target Release:** macOS v1.1  
**Related Backlog:** [`docs/macos_feature_backlog.md`](macos_feature_backlog.md)  
**Date:** 2026-12-08  

---

## Locked-In Design Decisions

1. **Container:** **Menu Bar icon → Floating draggable `NSPanel` directly** (no separate `MenuBarExtra(.window)` popover, avoiding macOS popover auto-dismiss bugs with other apps, file pickers, and nested popovers).
2. **Global Shortcut:** **Included in v1.1** using sandbox-safe Carbon `RegisterEventHotKey` (no Accessibility permission required). Defaults to `⌥Space` with graceful conflict handling and a customizable shortcut recorder in Settings.
3. **Persistence:** **Saves to normal conversation history** automatically once the first message is sent (zero data loss, instant handoff to Main Window). Ephemeral/temporary chat mode is deferred to a future release.
4. **Access Tier:** **Free for all users** — drives daily desktop usage while keeping BYOK Pro focused on cross-platform scale and depth (accounts, projects, MCP servers, analytics history, full-text search, themes).

---

## Architecture & Sandbox Notes

- **Single source of truth:** Quick Chat reuses `MacChatSessionModel`, `MacProviderModel`, `MacMCPModel`, and `MacPendingAttachmentStore` directly so streaming, prompt caching, billing, attachments, and search indexing stay completely in sync with the main window.
- **App Sandbox (`ENABLE_APP_SANDBOX: YES`):** `NSStatusItem`, `NSPanel`, and Carbon `RegisterEventHotKey` all work cleanly inside the Mac App Store sandbox with no extra entitlements.

---

## 3-Phase Implementation Plan

### Phase 1: Quick Chat State, Minimal UI & Floating `NSPanel`
**Goal:** A complete, working minimal floating Quick Chat window wired to the live chat runtime and main-window handoff.

1. **Preferences (`BYOKmac/App/MacPreferencesModel.swift`):**
   - Persist `showMenuBarQuickChat: Bool` (default `true`), `quickChatAlwaysOnTop: Bool` (default `true`), saved panel frame (`NSRect` clamped to visible screen bounds), and global shortcut configuration.
2. **Main-Window Handoff (`BYOKmac/App/MacAppModel.swift`, `BYOKmac/App/MacShellView.swift`):**
   - Add `openConversationInMainWindow(_ id: ConversationID)` request state on `MacAppModel` (matching `newChatRequestID` / `conversationSearchRequestID`).
   - Observe the request in `MacShellView` to select the conversation in `MacChatNavigation` and focus the main window (`BYOKmacWindowID.main`).
3. **Quick Chat Model (new `BYOKmac/App/MacQuickChatModel.swift`):**
   - Tracks `conversationID: ConversationID?` (`nil` until first message is sent), visibility, pin-on-top state, and pending attachments.
   - Reconciles cleanly if the active conversation is deleted or reloaded from the main window.
4. **Reusable Chat Surface (`BYOKmac/App/MacChatPaneView.swift`, new `BYOKmac/App/MacQuickChatView.swift`):**
   - Expose internal interfaces (or compact mode) for `MacTranscriptView` and `MacComposerView` so Quick Chat inherits full Markdown, code highlighting, LaTeX, Mermaid, HTML/SVG preview, reasoning disclosure, attachments, and the model/account target picker.
   - Build `MacQuickChatView` with:
     - Slim draggable header (~40pt): model/account pill, **Pin on Top** toggle (`pin`/`pin.fill`), **New Quick Chat** (`square.and.pencil`), **Open in Main Window** (`arrow.up.left.and.arrow.down.right`), and **Delete** (when a conversation exists).
     - Compact empty state and readiness fallback (e.g., **Open Connections in Main Window** if no provider/API key is configured).
     - Auto-focused composer on open, `⌘N` for New Quick Chat, `⌘.` to stop generation.
5. **Floating Panel Controller (new `BYOKmac/App/MacQuickChatPanelController.swift`):**
   - `NSPanel` subclass with `[.titled, .closable, .resizable, .fullSizeContentView, .utilityWindow]`, transparent hidden titlebar, `isMovableByWindowBackground = true`, `.floating` level when pinned, `[.canJoinAllSpaces, .fullScreenAuxiliary]`.
   - Default size `420 × 560` (min `360 × 380`), remembered frame clamped to screen `visibleFrame`, `Esc` hides panel when no popover/sheet is active.
   - Hosts `MacQuickChatView` with the same `.macAppTheme`, `PurchaseManager`, `MacProGateCenter`, and analytics modifiers as `BYOKmacApp`.

---

### Phase 2: Menu Bar Icon & App Lifecycle
**Goal:** Instant menu bar access and smooth background/window lifecycle behavior.

1. **Menu Bar Status Item (new `BYOKmac/App/MacMenuBarController.swift`):**
   - Left-click: toggles the floating Quick Chat panel (positioned neatly near the menu bar on first open, or at the user's last dragged position) and ensures `model.start()` has run if launched without the main window.
   - Right-click: compact `NSMenu` (`Toggle Quick Chat`, `New Quick Chat`, `Open Main Window`, `Settings…`, `Quit BYOK Chat`).
   - Reacts live to `preferences.showMenuBarQuickChat` (adds/removes the `NSStatusItem` dynamically).
2. **App Lifecycle (`BYOKmac/App/BYOKmacApp.swift`):**
   - Wire `MacMenuBarController` and `MacQuickChatPanelController` into `BYOKmacAppDelegate` / `BYOKmacApp`.
   - Keep the app alive when the main window closes while the menu bar item is enabled, and ensure clicking the Dock icon reopens the main window cleanly.
   - Flush pending state cleanly on quit even if only Quick Chat was used.

---

### Phase 3: Global Shortcut, Settings UI, Commands & Tests
**Goal:** System-wide hotkey summon, user controls in Settings, project regeneration, and unit test coverage.

1. **Global Hotkey Manager (new `BYOKmac/App/MacGlobalHotkeyManager.swift`):**
   - Carbon `RegisterEventHotKey` / `UnregisterEventHotKey` wrapper (sandbox-safe, zero dependencies).
   - Default `⌥Space` with conflict detection/reporting so users immediately see if another app (e.g. Raycast/Alfred) already claimed it.
   - Shortcut validator requiring at least one modifier key and rejecting bare typing keys.
2. **Settings & App Menu (`BYOKmac/App/MacSettingsView.swift`, `BYOKmac/App/MacCommands.swift`):**
   - Add a **Quick Chat** card in **Settings → General**:
     - Toggle: **Show in Menu Bar**
     - Toggle: **Float Quick Chat above other windows**
     - **Global Quick Chat Shortcut** recorder (with Clear / Reset + inline conflict notice if registration fails)
   - Add **Toggle Quick Chat** menu item in `MacCommands`.
3. **Project Generation & Tests (`Tests/BYOKmacTests/MacQuickChatTests.swift`):**
   - Run `xcodegen generate` to register all new files in `BYOKchat.xcodeproj`.
   - Add unit tests covering:
     - Preferences persistence (`showMenuBarQuickChat`, `quickChatAlwaysOnTop`, frame clamping to visible screen bounds)
     - `MacQuickChatModel` conversation creation, reset, deletion reconciliation, and main-window handoff
     - Global shortcut validation and serialization

---

## Files Summary

### New Files
- `BYOKmac/App/MacQuickChatModel.swift`
- `BYOKmac/App/MacQuickChatView.swift`
- `BYOKmac/App/MacQuickChatPanelController.swift`
- `BYOKmac/App/MacMenuBarController.swift`
- `BYOKmac/App/MacGlobalHotkeyManager.swift`
- `Tests/BYOKmacTests/MacQuickChatTests.swift`

### Modified Files
- `BYOKmac/App/BYOKmacApp.swift`
- `BYOKmac/App/MacAppModel.swift`
- `BYOKmac/App/MacPreferencesModel.swift`
- `BYOKmac/App/MacShellView.swift`
- `BYOKmac/App/MacChatPaneView.swift`
- `BYOKmac/App/MacSettingsView.swift`
- `BYOKmac/App/MacCommands.swift`
- `BYOKchat.xcodeproj/project.pbxproj` *(regenerated via `xcodegen generate`)*
