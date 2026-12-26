# Proposal: macOS Unified Sidebar & Main-Window Workspaces Plan

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* refactor for `BYOKmac`. None of the architecture, renamed views, sidebar changes, `AI` umbrella consolidation, or removed `Settings` tabs described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

- **Status** — **Proposal only** (unapproved, not scheduled, not implemented)
- **Platform** — **macOS only (`BYOKmac`)** — no iOS (`BYOKchat`) changes in this proposal
- **Scope** — Full-app macOS navigation refactor affecting the sidebar, main window shell, chat header, all 6 workspace screens (and their 20+ internal sub-screens), macOS `Settings → AI` consolidation under the `AI` umbrella, Quick Chat / menu commands, shared search, and error/toast presentation

---

## Goal

Update the macOS sidebar to a unified top-list structure (`AI`, `Library`, `Projects`, `MCP Servers`, `Analytics` above `Pinned`, `Recent`, and `All Chats`) and move those six workspaces out of modal sheets (`MacUtilitySheetContainer`) into the main window's content pane. Once migrated, fold macOS `Settings → AI` (`Prompts`, `Memory`, `Web Access`) into the `AI` workspace so that screen is a cohesive hub instead of 1–2 provider rows floating in an empty window, and `Settings` (`⌘,`) stays purely app-level.

Because those six workspaces were originally built to live inside isolated `780×540` modal sheets with their own titlebars, sub-headers, alerts, and shortcuts, moving them into the main window touches **every major screen in `BYOKmac`** — not just `MacSidebarView`. This plan documents the full cross-screen design and splits the rollout into small, low-regression phases strictly scoped to `BYOKmac`.

---

## Visual Design

### 1. Chat Mode (Sidebar Open)

- Top-right of `MacChatHeader` is decluttered: `MacProHeaderButton` moves out of the header into the sidebar footer, leaving only the Quick Chat pop-out toggle (`[Pip]`).
- Sidebar footer uses a borderless `⚙ Settings` button on the left and a full-label tinted pill (`Unlock Pro` for Free; `Pro Monthly` / `Pro Yearly` / `Pro Lifetime` for Pro) on the right.
- Main window has **no bottom status bar** — content extends cleanly to the bottom edge.

```text
┌───────────────────────────┬─────────────────────────────────────────────────────────┐
│ ● ● ●                     │ [◧]  SwiftUI State Notes  [📁 App] [•••]          [Pip] │  52pt titlebar
├───────────────────────────┼─────────────────────────────────────────────────────────┤
│ BYOK                      │                                                         │
│ ┌───────────────────────┐ │         ┌─────────────────────────────────────┐         │
│ │ ✎  New Chat           │ │         │                      ┌────────────┐ │         │
│ └───────────────────────┘ │         │                      │ User msg   │ │         │
│ ┌───────────────────────┐ │         │                      └────────────┘ │         │
│ │ Q  Search…         ⌘K │ │         │                                     │         │
│ └───────────────────────┘ │         │  Assistant response stays centered  │         │
│                           │         │  in the 740pt readable column.      │         │
│  ✦  AI Providers          │         │                                     │         │
│  ▤  Library               │         │  (MacChatPane stays mounted while   │         │
│  📁  Projects              │         │   viewing workspaces so scroll &    │         │
│  🧩  MCP Servers           │         │   unsent drafts never reset.)       │         │
│  📊  Analytics             │         │                                     │         │
│                           │         │                                     │         │
│  Pinned                   │         │                                     │         │
│   • Release checklist     │         │                                     │         │
│  Recent                   │         │                                     │         │
│  ┌─────────────────────┐  │         │ ┌─────────────────────────────────┐ │         │
│  │ 📁 SwiftUI State…   │  │         │ │ Ask anything…                   │ │         │
│  └─────────────────────┘  │         │ │ [+] [Model ▾] [Tools]     [Send]│ │         │
│   • Provider pricing      │         │ └─────────────────────────────────┘ │         │
│   All Chats         42 ▸  │         └─────────────────────────────────────┘         │
├───────────────────────────┤                                                         │
│ ⚙ Settings   [Unlock Pro] │                                                         │
└───────────────────────────┴─────────────────────────────────────────────────────────┘
```

### 2. Workspace Mode (Single Unified `52pt` Header — No Double Toolbars)

Instead of stacking a `52pt` titlebar on top of each workspace's existing `54–62pt` sheet toolbar, every workspace and its sub-screens render inside **one unified `52pt` header bar** (`MacMainPaneHeader`):

```text
┌───────────────────────────┬─────────────────────────────────────────────────────────┐
│ ● ● ●                     │ [◧]  📁 Projects          [Q Search…]   [+ New Project] │  52pt unified header
├───────────────────────────┼─────────────────────────────────────────────────────────┤
│ BYOK                      │                                                         │
│ ┌───────────────────────┐ │    ┌───────────────────────┬───────────────────────┐    │
│ │ ✎  New Chat           │ │    │  📁 BYOK App          │  📁 Writing           │    │
│ └───────────────────────┘ │    │  12 chats · 4 sources │  5 chats · 2 sources  │    │
│ ┌───────────────────────┐ │    │  Claude · 2 MCP       │  App defaults         │    │
│ │ Q  Search…         ⌘K │ │    └───────────────────────┴───────────────────────┘    │
│ └───────────────────────┘ │                                                         │
│                           │                                                         │
│  ✦  AI Providers          │                                                         │
│  ▤  Library               │                                                         │
│ ┌───────────────────────┐ │                                                         │
│ │ 📁 Projects           │ │                                                         │
│ └───────────────────────┘ │                                                         │
│  🧩  MCP Servers           │                                                         │
│  📊  Analytics             │                                                         │
│                           │                                                         │
│  Pinned                   │                                                         │
│   • Release checklist     │                                                         │
│  Recent                   │                                                         │
│   • SwiftUI State Notes   │                                                         │
│   • Provider pricing      │                                                         │
│   All Chats         42 ▸  │                                                         │
├───────────────────────────┤                                                         │
│ ⚙ Settings   [Unlock Pro] │                                                         │
└───────────────────────────┴─────────────────────────────────────────────────────────┘
```

### 3. Collapsed Sidebar (`⌘⌃S`) + Deep-Linked Back Navigation

```text
┌─────────────────────────────────────────────────────────────────────────────────────┐
│ ● ● ●    [◧]  [‹ Back to Chat]  │  📊 Analytics   [Overview | Chats]  [Today ▾]     │  52pt unified header
├─────────────────────────────────┴───────────────────────────────────────────────────┤
│                                                                                     │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐            │
│   │ Tokens       │  │ Est. Cost    │  │ Requests     │  │ Avg Latency  │            │
│   └──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘            │
│                                                                                     │
│   ┌────────────────────────────────────────────────────────────────────────────┐    │
│   │  Usage Over Time (responsive chart)                                        │    │
│   └────────────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

### 4. Target `✦ AI` Umbrella Screen (Phase 7)

Because most BYOK users only configure 1–3 providers, Phase 7 evolves `AI Providers` into **`AI`** and moves macOS `Settings → AI` (`Prompts`, `Memory`, `Web Access`) into it, removing the `AI` tab from `MacSettingsView`:

```text
┌───────────────────────────┬─────────────────────────────────────────────────────────┐
│ ● ● ●                     │ [◧]  ✦ AI                              [+ Add Provider] │  52pt unified header
├───────────────────────────┼─────────────────────────────────────────────────────────┤
│ BYOK                      │                                                         │
│ ┌───────────────────────┐ │     PROVIDERS                                           │
│ │ ✎  New Chat           │ │     ┌───────────────────────────────────────────────┐   │
│ └───────────────────────┘ │     │ OpenAI     · gpt-4.1 · Ready                ▸ │   │
│ ┌───────────────────────┐ │     │ Anthropic  · claude-sonnet-4 · Ready        ▸ │   │
│ │ Q  Search…         ⌘K │ │     └───────────────────────────────────────────────┘   │
│ └───────────────────────┘ │                                                         │
│                           │     CAPABILITIES & DEFAULTS                             │
│ ┌───────────────────────┐ │     ┌───────────────────────────────────────────────┐   │
│ │ ✦  AI                 │ │     │ 💬 Prompts   Default set · 4 saved prompts  ▸ │   │
│ └───────────────────────┘ │     │ 🧠 Memory    Enabled · 12 saved memories    ▸ │   │
│  ▤  Library               │     │ 🌐 Web Search                           [●  ] │   │
│  📁  Projects              │     │ 🔗 Web Fetch                            [●  ] │   │
│  🧩  MCP Servers           │     └───────────────────────────────────────────────┘   │
│  📊  Analytics             │                                                         │
│                           │     (Clicking Prompts or Memory pushes inside the main  │
│  Pinned                   │      pane instead of opening nested Settings sheets.    │
│   • Release checklist     │      Settings ⌘, drops from 6 tabs to 5:                │
│  Recent                   │      General · Data · Theme · Plan · About.)            │
│   • SwiftUI State Notes   │                                                         │
│   All Chats         42 ▸  │                                                         │
├───────────────────────────┤                                                         │
│ ⚙ Settings   [Unlock Pro] │                                                         │
└───────────────────────────┴─────────────────────────────────────────────────────────┘
```

### 5. macOS Navigation Structure Summary

| Area | Target macOS (`BYOKmac`) |
| --- | --- |
| **Top-level workspaces** | 5 vertical rows at top of sidebar scroll view: `AI` (`AI Providers` in Phases 1–6 → `AI` in Phase 7), `Library`, `Projects`, `MCP Servers`, `Analytics` |
| **Conversation list** | `Pinned` → `Recent` (20) → `All Chats` |
| **Destination presentation** | Replaces main content pane (`MacChatPane` stays mounted underneath) |
| **New Chat & Search** | Pinned at top of sidebar (`New Chat` `⌘N` + inline `⌘K`) |
| **Sidebar footer** | Borderless `⚙ Settings` (left, opens native macOS Settings `⌘,`) + full-label tinted Pro pill (`Unlock Pro` / active plan name) on the right |
| **Settings window (`⌘,`)** | 5 app-level tabs after Phase 7: `General`, `Data`, `Theme`, `Plan`, `About` |
| **MCP Servers SF Symbol** | `puzzlepiece.extension` (replacing `shippingbox`) |
| **Per-chat inspectors** | Remain modal sheets (`MacChatSettingsView`, `MacChatToolsView`, `MacRenameConversationSheet`, etc.) |

---

## Core Architectural Changes

### 1. Main-Window Workspace Router (`MacMainWorkspaceRouter`)

Replace `MacUtilitySheetCoordinator` / `MacUtilitySheetDestination` ([MacUtilitySheets.swift](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacUtilitySheets.swift)) with a main-window router injected via `@Environment`:

- `activeDestination: MacSidebarDestination?` (`nil` = Chat mode; `.providers`, `.library`, `.projects`, `.mcpServers`, `.analytics`, `.allChats`).
- Deep-link payloads: `analyticsInitialConversationID`, `projectsInitialProjectID`, `providersStartWithPicker`.
- `returnToChatAvailable: Bool` — set when navigating into a workspace from inside a chat (e.g., chat header → Project, chat header → Analytics, empty chat → Add Provider), cleared when navigating directly from the sidebar.
- `rootResetRevision: Int` — incremented when clicking an already-active workspace row in the sidebar so sub-routes (e.g., Project Detail, Connection Editor, Library Preview, Conversation Analytics) cleanly reset to their workspace root.
- Preserves `MacAppAnalytics.track(.featureOpened, dimension:)` telemetry (still excluding `.allChats`).

### 2. Shared `52pt` Header Chrome (`MacMainPaneHeader`)

Every main-pane surface — `MacChatHeader` and every workspace screen + sub-screen — uses the same `52pt` (`MacDesignTokens.Layout.titlebarHeight`) chrome rules:

- **Leading:**
  - `titlebarTrafficLightReserve` (`76pt`) when `!sidebarVisible`
  - Sidebar toggle button (`sidebar.left`, `MacIconButtonStyle()`) *(or top-right of sidebar when open and here when collapsed — see Open Decisions)*
  - Back button (`‹ Back to Chat` when deep-linked at workspace root, or `‹ Projects` / `‹ AI Providers` / `‹ MCP Servers` / `‹ Library` / `‹ Overview` on pushed sub-routes)
  - Title / breadcrumb / icon
- **Middle:** `WindowDragGesture()` (`allowsWindowActivationEvents(true)`) so the window is always draggable from any workspace or sub-screen.
- **Trailing:** Screen-specific actions (search, filters, segmented controls, `+ New …`, overflow menu, or `[Pip]` in chat mode). **No modal `✕` close button** and **no `MacProHeaderButton`**.
- **Bottom border:** `1pt` `MacDesignTokens.Colors.separator.opacity(0.75)`.

### 3. Persistent `MacChatPane` Layer

Keep `MacChatPane` mounted as the base layer of a `ZStack` inside `MacAppShell` content (`.opacity(isChatActive ? 1 : 0)`, `.allowsHitTesting(isChatActive)`, `.accessibilityHidden(!isChatActive)`):

- Preserves `MacChatNavigation.retainedConversations` (`NSTableView`-backed transcripts), scroll offsets, unsent drafts, and in-chat Find state across workspace switches.
- Requires passing `isActiveSurface: Bool` into `MacChatPane` so hidden chat views do **not** accept focus requests, respond to `⌘F`/`⌘G`, or suppress notifications for the active conversation.

### 4. Critical Cross-Screen Bugs & UX Edge Cases to Prevent During Migration

Moving 6 sheet-hosted views into the same window as a live sidebar and mounted chat pane exposes 6 subtle collisions and UX edge cases that did not exist behind a modal sheet scrim:

1. **Shared Search State Collision (`MacSidebarView` vs. `MacAllChatsView`):**
   - Both [MacSidebarView](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacShellView.swift#L1297-L1303) and [MacAllChatsView](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacAllChatsView.swift#L140-L170) currently mutate and read `chats.updateSearch(_:)` / `chats.searchItems`, and `MacAllChatsView.onDisappear` calls `chats.updateSearch("")`.
   - With both visible side-by-side, typing in one overwrites the other.
   - **Fix:** Give `MacAllChatsView` isolated search execution/state (e.g., an async search method on `MacChatSessionModel` returning results into local `@State`, leaving `chats.searchItems` owned exclusively by `MacSidebarView`).
2. **Duplicate `.alert` Collisions in the Same Window:**
   - `MacShellModalPresenterHost` presents `.alert("Chat Error")` for `mcp.errorMessage` and `workspace.errorMessage`.
   - `MacProjectsWorkspaceView` presents `.alert("Project Error")` for `workspace.errorMessage ?? mcp.errorMessage` ([MacProjectsWorkspaceView.swift](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacProjectsWorkspaceView.swift#L325-L343)).
   - `MacLibraryView` presents `.alert("Library Error")` for `workspace.errorMessage` ([MacLibraryView.swift](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacLibraryView.swift#L550-L560)).
   - `MacMCPServerManagementView` presents `.alert("MCP Error")` for `mcp.errorMessage` ([MacMCPViews.swift](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacMCPViews.swift#L223-L232)).
   - **Fix:** Gate `MacShellModalPresenterHost`'s `workspace.errorMessage` and `mcp.errorMessage` alerts strictly to when no workspace owns them (`activeDestination == nil`, or `activeDestination` is `.providers`/`.analytics`/`.allChats` for MCP), so every error is presented by exactly one alert.
3. **Shortcut Collisions (`MacLibraryView` vs. Sidebar Search & `MacCommands`):**
   - `MacLibraryView` registers window-scoped `⌘A` (Select All) and `⌘⌫` (Delete Selected) triggers ([MacLibraryView.swift](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacLibraryView.swift#L596-L618)) gated only on `!isSearchFocused` (Library's own search field).
   - If the user focuses the **sidebar** search field (`⌘K`) while `Library` is open, `⌘A` would select Library files instead of selecting text in the sidebar search box.
   - **Fix:** Pass `isSidebarSearchFocused` (or disable Library's `keyboardShortcutTriggers` whenever an `NSTextView` field editor is first responder).
4. **Provider Target Refresh on Leave:**
   - Previously, `MacUtilitySheetPresenterHost`'s `.sheet(..., onDismiss:)` ran `model.chats?.refreshNewChatTargetAfterProviderChanges()`.
   - **Fix:** Run `refreshNewChatTargetAfterProviderChanges()` via `.onChange(of: router.activeDestination)` whenever leaving `.providers` (and whenever provider accounts/models change).
5. **Unsaved Form Loss When Clicking the Live Sidebar:**
   - Previously, modal sheets blocked the sidebar while creating or editing an AI Provider (`MacConnectionEditorView`), MCP Server (`MacMCPServerSettingsView`), Project (`MacProjectSettingsView`), or Prompt (`MacPromptsSettingsView`).
   - With the sidebar always interactive, clicking a chat or another workspace mid-edit would silently unmount the active form and drop unsaved input.
   - **Fix (decide before Phase 4/5):** Either (a) keep **create/edit forms** in compact modal sheets while browsing, detail, models, tools, and catalogs live in the main pane, **or** (b) register a dirty-state guard on `MacMainWorkspaceRouter` that prompts `"Discard unsaved changes?"` (or preserves in-memory drafts) before switching away via the sidebar.
6. **`Esc` Key Behavior in Main-Pane Sub-Routes & Previews:**
   - Previously, pressing `Esc` dismissed the modal utility sheet. Inside the main window, `Esc` must **never** close a top-level workspace.
   - **Fix:** Specify consistent `Esc` handling per surface — `Esc` closes `Library` Preview (`previewScreen` → `browserScreen`), dismisses active popovers/search bars, and optionally steps back one level from clean (non-dirty) pushed sub-routes without leaving the workspace.

---

## Screen-by-Screen Impact Breakdown

Every screen in `BYOKmac` affected by this refactor, what changes on it, and why:

### 1. Sidebar & Window Shell (`MacShellView.swift`, `MacSecondarySurfacesView.swift`, `MacUtilitySheets.swift`)

- **Sidebar top:** Keep `52pt` traffic-light drag strip, `BYOKWordmark`, `New Chat` (`⌘N`), and inline `Search` (`⌘K`).
- **Sidebar scroll body:** Place the 5 primary workspace rows (`AI Providers`, `Library`, `Projects`, `MCP Servers`, `Analytics`) at the top of the `ScrollView` above `Pinned`, `Recent` (20), and `All Chats` (`buckets.hasMoreRecent || activeDestination == .allChats`). Empty-chat state renders *below* the 5 rows so workspaces stay reachable with 0 chats.
- **Sidebar footer:** Remove `MacSidebarUtilityGrid`. Replace with a single horizontal row (`~44–48pt`): borderless `⚙ Settings` (`openSettings()`) on the left, `Spacer()`, and full-label `MacProSidebarButton` (`Unlock Pro` / `Pro Monthly` / `Pro Yearly` / `Pro Lifetime`) on the right.
- **Selection exclusivity:** Active workspace row highlights; chat row highlight clears. Clicking the *already-selected* chat in the sidebar still calls `router.returnToChat()` so the user returns to Chat mode.
- **Modal/Toast cleanup:** Remove `MacUtilitySheetPresenterHost`'s `.sheet(item:)`, remove duplicate toast overlay in `MacUtilitySheetContainer` (single root `MacToastOverlay` covers everything), and remove the `pendingUpsellFeature` 250ms sheet-dismiss workaround in `MacShellModalPresenterHost`.

### 2. Primary Chat Screen (`MacChatPaneView.swift`)

- **`MacChatHeader`:**
  - Remove `MacProHeaderButton` from the trailing edge (moved to sidebar footer).
  - Trailing edge now holds only the Quick Chat pop-out toggle (`[Pip]`), making the chat header calmer and consistent with workspace headers.
- **Deep-link callbacks:**
  - `openProjects(projectID)` → `router.openProject(id, fromChat: true)` or `router.open(.projects, fromChat: true)`.
  - `openAnalytics()` → `router.openAnalytics(conversationID: paneConversationID, fromChat: true)`.
  - `manageProviders()` → `router.openProviders(startWithPicker: providers.accounts.isEmpty, fromChat: true)`.
- **Hidden-state discipline:** When `router.activeDestination != nil`, ignore `inChatFindRequestID` / `composerFocusRequestID` and report `visibleConversationID = nil` to `MacNotificationCoordinator`.
- **Per-chat sheets (unchanged — remain sheets):** `MacChatSettingsView`, `MacChatToolsView` (`manageServers` closes sheet and routes main pane to `.mcpServers`), `MacRenameConversationSheet`, `MacAnswerSourcesSheet`, `MacResponseImageSaveSheet`, `MacArtifactPreviewView`, `MacLibraryAttachmentPickerView`.

### 3. AI Providers Screen (`MacProviderWorkspaceView.swift`, `MacProviderViews.swift`)

- **Internal routes affected (6):** `.list` (`providersHome`), `.detail(id)` (`MacConnectionEditorView`), `.models(id)` (`MacProviderModelsWorkspaceView`), `.pickProvider` (`MacProviderKindPickerSheet`), `.supportedProviders` (`MacSupportedProvidersCatalogView`), `.create(kind)`.
- **Header consolidation:**
  - Remove sheet-only top header when hosted in main pane (`showsCloseButton: false`).
  - Merge `providersHome`'s `54pt` search + `+ Add AI Provider` toolbar into `MacMainPaneHeader` (`52pt`) so there is only one header bar.
  - Integrate sub-route back bars (`‹ AI Providers`, `‹ Account`, `‹ Supported Providers`) into `MacMainPaneHeader` so traffic-light clearance and window dragging work on every pushed provider screen.
- **Navigation hooks:**
  - `startsWithPicker` / `onFirstConnectionFinished` calls `router.returnToChat()` instead of dismissing a sheet.
  - Re-clicking `AI Providers` in the sidebar resets `route = .list`.
  - Check [MacProviderViews.swift:1768](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacProviderViews.swift#L1768) (model picker's `"Manage Providers"` button): either keep sheet mode (`showsCloseButton: true`) for that secondary sheet, or dismiss the model picker and route the main pane to `.providers`.
- **Wide-window layout:** Cap single-column provider list, connection editor form, and model list to ~760–880pt centered while keeping scrollbars at the window edge.

### 4. Library Screen (`MacLibraryView.swift`)

- **Internal states affected (3):** Empty state, `browserScreen` (Gallery & List modes + bottom batch action bar + drag-and-drop overlay), and `previewScreen` (image/document/code preview + zoom + info popover + share + delete + open source chat/project).
- **Header consolidation:**
  - Merge `browserToolbar` (Search, Source/Type Filter menu, Gallery/List segmented toggle, `+ Import`) into `MacMainPaneHeader` (`52pt`).
  - Merge `previewScreen`'s top bar (`‹ Library`, filename, zoom controls, info, share, open source, delete) into `MacMainPaneHeader` (`52pt`) — preview now gets the full resizable main window instead of a `780×540` sheet!
  - Empty state still renders `MacMainPaneHeader` (`52pt`) so the window remains draggable and the sidebar toggle remains reachable when collapsed.
- **Cross-surface navigation:**
  - `openSourceChat` selects the conversation/message and calls `router.returnToChat()`.
  - `openSourceProject` calls `router.openProject(projectID)`.
  - Re-clicking `Library` in the sidebar closes any active preview and returns to `browserScreen`.
- **Shortcuts & errors:** Guard `⌘A` / `⌘⌫` against sidebar search focus; keep `"Library Error"` alert cleanly separated from root alert.
- **Wide-window layout:** Let gallery `LazyVGrid` columns scale dynamically across wide monitors; keep list rows readable without huge whitespace gaps; verify full-pane file/image drag-and-drop.

### 5. Projects Screen (`MacProjectsWorkspaceView.swift`)

- **Internal routes affected (7):** `.list` (`projectsHome`), `.create`, `.detail(id)` (`MacProjectSettingsView`), `.chats(id)` (`MacProjectChatsWorkspaceView`), `.sources(id)` (`MacProjectSourcesWorkspaceView`), `.prompts(id)` (`MacProjectPromptsWorkspaceView`), `.tools(id)` (`MacProjectToolsWorkspaceView`).
- **Header consolidation:**
  - Merge `projectsHome`'s `54pt` `homeToolbar` (Search + `+ New Project`) into `MacMainPaneHeader` (`52pt`).
  - Replace each sub-route's `62pt` header bar (Back button, project icon/title, saving indicator, action menu) with `MacMainPaneHeader` (`52pt`) so every project sub-screen has unified titlebar geometry, traffic-light clearance, and window dragging.
- **Cross-surface navigation:**
  - Update `MacProjectToolsWorkspaceView` ([lines 3158 & 3192](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacProjectsWorkspaceView.swift#L3158-L3192)) to call `router.open(.mcpServers)`.
  - `openChat` / `startNewChat` select/create the chat and call `router.returnToChat()`.
  - React to `initialProjectID` changes even while already mounted; re-clicking `Projects` in the sidebar resets `route = .list`.
- **Errors & wide-window layout:** Deduplicate `workspace.errorMessage` / `mcp.errorMessage` alerts against `MacShellModalPresenterHost`; cap single-column settings/editor forms (~740–840pt centered) while letting project cards, chat lists, and source lists expand comfortably.

### 6. MCP Servers Screen (`MacMCPViews.swift`, `MacSecondarySurfacesView.swift`)

- **Internal routes affected (7):** `.list` (`serverList`), `.addServer`, `.suggestedServers`, `.suggestedServerDetail`, `.addSuggestedServer`, `.server(id)`, `.serverTools(id)`.
- **Header consolidation:**
  - Merge `serverList`'s summary/Add Server top bar and all pushed sub-route back headers (`MacMCPServerSettingsView`, `MacSuggestedMCPServersCatalogView`, `MacSuggestedMCPServerDetailView`, `MacMCPServerToolsCatalogView`) into `MacMainPaneHeader` (`52pt`).
- **Icon & cleanup:**
  - Align MCP icon to `puzzlepiece.extension` (replacing `shippingbox` in sidebar/header; update empty state icon if desired).
  - Audit `MacMCPServerListView` ([MacSecondarySurfacesView.swift:52](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacSecondarySurfacesView.swift#L52)) — currently has no callers outside its own definition and can be removed if unused.
- **Errors & wide-window layout:** Prevent duplicate `mcp.errorMessage` alert with `MacShellModalPresenterHost`; audit `serverList`, suggested catalog grid, and tool catalog widths (forms already cap at `600–640pt`).

### 7. Analytics Screen (`MacAnalyticsView.swift`, `MacAnalyticsGateView.swift`)

- **Internal states affected (3):** Overview dashboard, Conversations list, and Conversation detail (including chat-header deep link).
- **Header consolidation:**
  - Integrate `workspaceControls` (Overview / Conversations segmented control, range selector, conversation detail back button, Clear Telemetry menu) into `MacMainPaneHeader` (`52pt`), with a clean responsive wrap/second strip only if window width is near the `760pt` minimum.
  - Support live `initialConversationID` updates and re-click reset to Overview.
- **Wide-window layout:** Take advantage of the wider main pane — expand KPI summary cards to 4 columns when wide, allow side-by-side chart/breakdown layouts where appropriate, and cap extreme ultra-wide container width (~1,080–1,160pt).

### 8. All Chats Screen (`MacAllChatsView.swift`)

- **Header consolidation:**
  - Integrate `MacAllChatsView`'s `54pt` `toolbar` (search field, All/Pinned segmented control, Project filter menu, `+ New Chat`) cleanly with `MacMainPaneHeader` (`52pt`) — e.g., title + count + `+ New Chat` in the `52pt` header and a compact filter/search strip, or unified single bar when width permits.
- **Search isolation (critical):** Decouple `MacAllChatsView`'s search query/results from `MacSidebarView`'s shared `chats.searchItems` so searching in `All Chats` never mutates or clears the sidebar.
- **Navigation & wide-window layout:** `openChat` / `startNewChat` call `router.returnToChat()`; cap list max width (~840–920pt centered) so titles and trailing metadata stay visually connected.

### 9. Menu Commands, Quick Chat & Notifications (`MacCommands.swift`, `MacAppModel.swift`, `MacQuickChatPanelController.swift`, `MacNotificationCoordinator.swift`)

- **`MacCommands` & `MacAppModel`:**
  - Track `isChatSurfaceActive` on `MacAppModel`.
  - Disable `Find in Conversation…` (`⌘F`), `Find Next` (`⌘G`), `Find Previous` (`⌘⇧G`), and `Export Conversation as Markdown…` (`⌘⇧E`) when `!isChatSurfaceActive`.
  - `New Chat` (`⌘N`) and `Previous/Next Chat` (`⌘⌥↑` / `⌘⌥↓`) always switch back to Chat mode.
- **Quick Chat:** `openProvidersInMainWindow` brings main window forward and opens `.providers` in the main pane; popping out or opening a chat in main window clears `activeDestination`.
- **Notifications:** Tapping a chat notification clears `activeDestination` and selects that conversation; while a workspace is active, `updateMainWindow(isVisible: true, conversationID: nil)` ensures active-chat notifications aren't suppressed.

---

## Phased Implementation Plan (Low-Regression Rollout)

To avoid regressions across 9 surfaces and 20+ internal routes, this macOS-only refactor is split into **8 small, independently shippable phases (Phase 0 – Phase 7)**.

**Rollout rules:**
- **Strictly macOS only (`BYOKmac` + `Tests/BYOKmacTests`).** Do not touch `BYOKchat` (iOS).
- Every phase leaves `BYOKmac` 100% buildable, testable in CI, and visually usable — never merge a half-wired state.
- **Never mix shell/routing refactors with large internal workspace rewrites.** Phase 1 moves the 6 existing workspaces into the main window behind a thin transitional `MacWorkspaceDetailContainer` without rewriting their internal routes; Phases 2–5 then convert each workspace to the unified `52pt` `MacMainPaneHeader` and wide-window layout one surface (or small pair) at a time.
- **Keep the `AI` umbrella consolidation (`Settings → AI` migration) isolated in Phase 7** so Settings tabs, Prompts/Memory sub-routes, and Quick Chat links are never mixed with the initial shell migration.
- Large files (`MacLibraryView.swift` ~2.3k lines, `MacProjectsWorkspaceView.swift` ~3.8k lines) each get their own isolated phase.

### Phase Overview

| Phase | Focus | Primary Files | Risk |
| --- | --- | --- | --- |
| **Phase 0** | Non-visual safety prerequisites (search isolation + shortcut focus guard) | `MacChatSessionModel.swift`, `MacAllChatsView.swift`, `MacLibraryView.swift` | Very Low |
| **Phase 1** | Router, unified sidebar + footer, `MacChatHeader` cleanup, main-window hosting (transitional container) | `MacUtilitySheets.swift`, `MacSecondarySurfacesView.swift`, `MacShellView.swift`, `MacChatPaneView.swift`, `MacAppModel.swift`, `MacCommands.swift` | Medium |
| **Phase 2** | Single `52pt` header + wide layout: **All Chats** & **Analytics** | `MacAllChatsView.swift`, `MacAnalyticsView.swift`, `MacAnalyticsGateView.swift` | Low |
| **Phase 3** | Single `52pt` header + wide layout: **Library** (browser, preview, drag-and-drop) | `MacLibraryView.swift` | Low–Medium |
| **Phase 4** | Single `52pt` header + wide layout: **AI Providers** & **MCP Servers** | `MacProviderWorkspaceView.swift`, `MacProviderViews.swift`, `MacMCPViews.swift`, `MacSecondarySurfacesView.swift` | Medium |
| **Phase 5** | Single `52pt` header + wide layout: **Projects** (all 7 routes) | `MacProjectsWorkspaceView.swift` | Medium |
| **Phase 6** | Remove transitional wrapper, Quick Chat / Notification / accessibility polish & audit | `MacShellView.swift`, `MacUtilitySheets.swift`, `MacDesignTokens.swift`, `Tests/BYOKmacTests/*` | Low |
| **Phase 7** | **`AI` Umbrella**: fold macOS `Settings → AI` (`Prompts`, `Memory`, `Web Access`) into `AI` workspace & remove `AI` tab from `MacSettingsView` | `MacProviderWorkspaceView.swift`, `MacSettingsView.swift`, `MacMemorySettingsView.swift`, `MacPurchaseStore.swift`, `MacChatPaneView.swift`, `MacQuickChatView.swift`, `MacQuickChatPanelController.swift`, `MacAppModel.swift`, `MacShellView.swift` | Low–Medium |

---

### Phase 0 — Non-Visual Safety Prerequisites (Zero UI Changes)

Fix shared-state hazards *while workspaces still live in sheets*, so Phase 1 cannot introduce silent search or shortcut regressions.

- [ ] **Isolate `All Chats` search from `MacSidebarView`:**
  - Add an isolated search API on `MacChatSessionModel` (returning `[SearchItem]` without mutating the sidebar's `chats.searchItems`), and switch `MacAllChatsView` to local `@State` search results + remove its `.onDisappear { chats.updateSearch("") }`.
- [ ] **Harden `MacLibraryView` keyboard shortcuts:**
  - Guard `MacLibraryView`'s `⌘A` and `⌘⌫` triggers so they are inactive whenever any window text field (`NSTextView` field editor) is first responder — not just Library's own search box.
- [ ] **Add unit test** proving `All Chats` search queries do not overwrite or clear sidebar search results.

**Exit gate:** CI green; zero visual changes; existing sheets behave identically.

---

### Phase 1 — Router, Unified Sidebar, Footer & Main-Window Shell Hosting

Move navigation out of modal sheets into the main window while keeping all 6 workspace views internally untouched (wrapped temporarily in a transitional `MacWorkspaceDetailContainer` with a `52pt` header).

- [ ] **Router & Header Primitive (`MacUtilitySheets.swift`):**
  - Replace `MacUtilitySheetCoordinator` / `MacUtilitySheetDestination` with `MacMainWorkspaceRouter` / `MacSidebarDestination` (`open(_:fromChat:)`, `openProviders(startWithPicker:fromChat:)`, `openAnalytics(conversationID:fromChat:)`, `openProject(_:fromChat:)`, `returnToChat()`, `rootResetRevision`).
  - Align MCP Servers icon from `shippingbox` → `puzzlepiece.extension`.
  - Build reusable `MacMainPaneHeader` (`52pt`, traffic-light clearance when `!sidebarVisible`, sidebar toggle, optional `‹ Back to Chat`, `WindowDragGesture()`, leading/trailing slots) and transitional `MacWorkspaceDetailContainer` using it.
  - Remove `MacSidebarUtilityGrid`.
- [ ] **Unified Sidebar & Footer (`MacShellView.swift`):**
  - Place the 5 primary workspace rows (`AI Providers`, `Library`, `Projects`, `MCP Servers`, `Analytics`) at the top of `MacSidebarView`'s `ScrollView` above `Pinned`, `Recent`, and `All Chats` (with empty chat state rendered below the 5 rows).
  - Add bottom footer: borderless `⚙ Settings` (`openSettings()`) on the left + `Spacer()` + full-label tinted Pro pill (`Unlock Pro` / `Pro Monthly` / `Pro Yearly` / `Pro Lifetime`) on the right.
  - Enforce mutually exclusive sidebar selection; clicking the already-selected conversation always calls `router.returnToChat()`.
- [ ] **Chat Header & Persistent Shell (`MacChatPaneView.swift`, `MacShellView.swift`, `MacSecondarySurfacesView.swift`):**
  - Remove `MacProHeaderButton` from `MacChatHeader` (leaving `[Pip]` on the trailing edge).
  - Host `MacChatPane` as the persistent base `ZStack` layer (kept alive when hidden so `MacChatNavigation.retainedConversations`, scroll offsets, and unsent drafts stay intact) with `MacWorkspaceDetailContainer` layered on top when `router.activeDestination != nil`.
  - Remove `MacUtilitySheetPresenterHost`'s `.sheet(item:)`; unify `MacRootToastOverlayHost` to a single root `MacToastOverlay`.
  - Remove the `pendingUpsellFeature` 250ms sheet-dismiss workaround in `MacShellModalPresenterHost`.
  - Gate `MacShellModalPresenterHost`'s `workspace.errorMessage` and `mcp.errorMessage` alerts so they never duplicate alerts presented by `Projects`, `Library`, or `MCP Servers`.
  - Run `model.chats?.refreshNewChatTargetAfterProviderChanges()` via `.onChange(of: router.activeDestination)` when leaving `.providers`.
- [ ] **Commands & Notifications (`MacAppModel.swift`, `MacCommands.swift`, `MacProjectsWorkspaceView.swift`):**
  - Add `MacAppModel.isChatSurfaceActive`; disable `⌘F`, `⌘G`, `⌘⇧G`, and `⌘⇧E` when a workspace is active; ensure `⌘N`, `⌘⌥↑`/`⌘⌥↓`, search selection, and notification taps return to Chat mode.
  - Report `visibleConversationID: isChatSurfaceActive ? navigation.displayedID : nil` to `MacNotificationCoordinator`.
  - Update the two `utilitySheets.destination = .mcpServers` calls in `MacProjectsWorkspaceView.swift` (`lines 3158, 3192`) to use `router.open(.mcpServers)`.
- [ ] **Update tests:** Update `MacAnalyticsTests.swift` (`sheetCoordinatorAnalyticsRouting`) and `MacProAccessTests.swift` (`fullHeightUtility`), plus add router unit tests (`fromChat`, `rootResetRevision`, `returnToChat`, `isChatSurfaceActive`).

**Exit gate:** CI green + all 6 workspaces open cleanly in the main pane; chat scroll & drafts survive round-trips; collapsed sidebar clears traffic lights; no duplicate alerts; Pro upsell opens cleanly over active workspaces. *(Temporary double-header in workspace views is expected and removed in Phases 2–5.)*

---

### Phase 2 — Unified `52pt` Header & Wide Layout: All Chats + Analytics

Smallest two workspaces first to validate the `MacMainPaneHeader` integration pattern before touching larger multi-route screens.

- [ ] **All Chats (`MacAllChatsView.swift`):**
  - Opt out of the transitional wrapper and render its own `MacMainPaneHeader` (`52pt`) integrated with its search/filter/`+ New Chat` controls (eliminating the double header).
  - Cap readable list width (~840–920pt centered) while keeping scrollbars at the window edge.
- [ ] **Analytics (`MacAnalyticsView.swift`, `MacAnalyticsGateView.swift`):**
  - Opt out of the transitional wrapper and integrate `workspaceControls` (Overview / Conversations segmented control, range selector, conversation detail back button, Clear Telemetry menu) into `MacMainPaneHeader`.
  - Observe live `initialConversationID` updates and `router.rootResetRevision` (re-clicking `Analytics` in sidebar resets to Overview).
  - Tune wide-window layout: 4-column KPI strip on wide windows, comfortable chart/breakdown spacing, max container width (~1,080–1,160pt).

**Exit gate:** CI green + `MacAnalyticsTests` green + verify `All Chats` and `Analytics` at `760×520`, `1080×720`, and full-screen, including Chat Header → Conversation Analytics → `‹ Back to Chat`.

---

### Phase 3 — Unified `52pt` Header & Wide Layout: Library

Isolated phase for `MacLibraryView.swift` (~2,350 lines) due to preview mode, zoom, multi-select batch bar, and drag-and-drop.

- [ ] Opt out of the transitional wrapper; render `MacMainPaneHeader` (`52pt`) across all 3 states:
  - **Empty state** (keeps window draggable and sidebar toggle accessible when collapsed)
  - **`browserScreen`** (Search, Source/Type filter menu, Gallery/List toggle, `+ Import` in a single `52pt` bar)
  - **`previewScreen`** (`‹ Library`, filename, zoom controls, info popover, share, open source, delete in a single `52pt` bar)
- [ ] Observe `router.rootResetRevision` to close an active preview back to `browserScreen` when re-clicking `Library` in the sidebar.
- [ ] Scale gallery `LazyVGrid` columns smoothly on wide monitors; balance list rows; verify full-pane file/image drag-and-drop, multi-select batch bar, and `openSourceChat` / `openSourceProject`.

**Exit gate:** CI green + verify Empty, Gallery, List, Preview, Zoom, Drag-and-Drop, Export/Share, Delete, and `⌘A`/`⌘⌫` vs. `⌘K` sidebar search.

---

### Phase 4 — Unified `52pt` Header & Wide Layout: AI Providers + MCP Servers

Both follow the same 6–7 route catalog + settings pattern and already constrain forms to ~600–640pt.

- [ ] **AI Providers (`MacProviderWorkspaceView.swift`, `MacProviderViews.swift`):**
  - Opt out of the transitional wrapper; adopt `MacMainPaneHeader` (`52pt`) across all 6 routes (`.list`, `.detail`, `.models`, `.pickProvider`, `.supportedProviders`, `.create`).
  - Wire `startsWithPicker` / `onFirstConnectionFinished` → `router.returnToChat()` and `router.rootResetRevision` → `route = .list`.
  - Audit `MacProviderViews.swift:1768` (model picker's `"Manage Providers"` button — keep sheet mode or route to main pane per Open Decision #2).
  - Cap readable single-column width (~760–880pt centered) on list, editor, and models views.
- [ ] **MCP Servers (`MacMCPViews.swift`, `MacSecondarySurfacesView.swift`):**
  - Opt out of the transitional wrapper; adopt `MacMainPaneHeader` (`52pt`) across all 7 routes (`.list`, `.addServer`, `.suggestedServers`, `.suggestedServerDetail`, `.addSuggestedServer`, `.server`, `.serverTools`).
  - Wire `router.rootResetRevision` → `route = .list`; align remaining icons to `puzzlepiece.extension`.
  - Remove dead `MacMCPServerListView` wrapper in `MacSecondarySurfacesView.swift` if confirmed unused.

**Exit gate:** CI green + `MacProviderModelTests` & `MacMCPModelTests` green + verify adding/editing/testing a provider, managing models, browsing/adding/discovering MCP servers, and `MacChatToolsView` → Manage Servers.

---

### Phase 5 — Unified `52pt` Header & Wide Layout: Projects

Isolated phase for `MacProjectsWorkspaceView.swift` (~3,815 lines, 7 routes).

- [ ] Opt out of the transitional wrapper; replace `homeToolbar` (`54pt`) and every sub-route's `62pt` header bar across all 7 routes (`.list`, `.create`, `.detail`, `.chats`, `.sources`, `.prompts`, `.tools`) with `MacMainPaneHeader` (`52pt`), preserving saving indicators and overflow menus.
- [ ] Verify live `initialProjectID` deep-linking (from Chat Header and Library) and `router.rootResetRevision` → `route = .list`.
- [ ] Cap single-column project settings/instruction/prompt forms (~740–840pt centered) while letting project cards, chat lists, and source lists scale comfortably.

**Exit gate:** CI green + `MacProjectWorkflowTests` green + verify all 7 project routes, creating/editing/deleting a project, starting a project chat, and Chat ↔ Project ↔ MCP Servers round-trips.

---

### Phase 6 — Cleanup, Cross-Surface Polish & Shell Regression Audit

- [ ] Remove the transitional `MacWorkspaceDetailContainer` wrapper (all 6 workspaces now own their unified `MacMainPaneHeader` directly).
- [ ] Audit Quick Chat (`openProvidersInMainWindow`, pop-out, return to main window), notification tap routing while viewing each workspace, VoiceOver labels, and full-screen / minimum-size (`760×520`) window resizing.
- [ ] Remove any now-unused utility sheet tokens or legacy helpers in `MacDesignTokens.swift` / `MacUtilitySheets.swift`.
- [ ] Confirm full CI build + `BYOKmacTests` pass.

---

### Phase 7 — macOS `AI` Umbrella (Fold `Settings → AI` into the `AI` Workspace)

Isolated final phase after all 6 workspaces are stable in the main window. Consolidates `AI Providers` + macOS `Settings → AI` (`Prompts`, `Memory`, `Web Access`) into a single **`AI`** hub, eliminating nested sheets inside the `Settings` window and keeping `MCP Servers` as its own top-level sidebar workspace.

- [ ] **Rename sidebar destination (`AI Providers` → `AI`):**
  - Update sidebar row title to `"AI"` (keeping `sparkles` icon) and update header title to `"AI"`.
- [ ] **Extract `MacPromptsSettingsView` into its own file:**
  - `MacPromptsSettingsView` is currently `private` inside `MacSettingsView.swift` (~1,664 lines). Extract it into a dedicated file (e.g., `BYOKmac/App/MacPromptsSettingsView.swift`, alongside `MacMemorySettingsView.swift`) instead of appending it to `MacProviderWorkspaceView.swift` (~1,425 lines).
- [ ] **Expand `MacProviderWorkspaceView` into the `AI` hub (`MacProviderWorkspaceView.swift`, `MacPromptsSettingsView.swift`, `MacMemorySettingsView.swift`):**
  - Root screen renders two sections inside the centered readable column (~760–880pt):
    1. **Providers** (always first, prominent `+ Add Provider` in the `52pt` header; when 0 accounts exist, show an inline empty-state card with `+ Add AI Provider` so Capabilities & Defaults remain accessible below).
    2. **Capabilities & Defaults**:
       - **Prompts** row (summary: `"Default set · N saved prompts"`) → pushes `.prompts` sub-route hosting `MacPromptsSettingsView` directly in the main pane with `MacMainPaneHeader` (`‹ AI`), replacing `MacPromptsManagementSheet`.
       - **Memory** row (when `BYOKFeatureFlags.memory`: enable toggle + summary + Manage action) → pushes `.memories` sub-route hosting memory management directly in the main pane with `MacMainPaneHeader` (`‹ AI`), replacing `MacManageMemoriesSheet`, plus the local-storage info note.
       - **Web Search** & **Web Fetch** inline toggles (matching current `MacAISettingsView` copy and bindings to `model.preferences`).
  - Keep provider search uncluttered (show provider search field only when account count exceeds a threshold, e.g., > 4, or inside the Providers section header).
  - Re-clicking `AI` in the sidebar resets to the `AI` hub root (including from `.prompts` and `.memories`).
- [ ] **Clean up macOS `Settings` (`MacSettingsView.swift`, `MacPurchaseStore.swift`):**
  - Remove the `AI` tab from `MacSettingsView` (leaving 5 app-level tabs: `General`, `Data`, `Theme`, `Plan`, `About`).
  - Remove `MacSettingsTab.ai`, `MacAISettingsSheet`, `MacAISettingsView`, and `MacPromptsManagementSheet`.
- [ ] **Reroute the 4 Prompts deep links to main-pane `AI → Prompts`:**
  - `MacChatPaneView.swift` ([line 546](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacChatPaneView.swift#L546) & [line 3109](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacChatPaneView.swift#L3109)): replace `settingsRouter.request(.ai, aiSheet: .prompts)` with `router.openPrompts(fromChat: true)` (with `‹ Back to Chat`).
  - `MacQuickChatView.swift` ([line 271](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacQuickChatView.swift#L271) & [line 554](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacQuickChatView.swift#L554)) + `MacQuickChatPanelController.swift` + `MacAppModel.swift`: route `"Global Prompts"` to bring the main window forward and open `AI → Prompts` (matching `openProvidersInMainWindow`).
- [ ] **Update tests:** Update `MacDataAndSettingsTests.swift`, `MacQuickChatTests.swift`, and router tests for the 5-tab `MacSettingsTab`, `AI → Prompts` / `AI → Memory` routing, and Quick Chat → `AI → Prompts` handoff.

**Exit gate:** CI green + full `BYOKmacTests` green + verify Providers, Prompts (default system prompt + reusable prompts), Memory (toggle + manage), Web Search / Web Fetch, Quick Chat → Prompts, Chat → Prompts → `‹ Back to Chat`, and 5-tab `Settings` (`⌘,`).

---

## Verification Checklist

| Scenario | Expected Result |
| --- | --- |
| Click each of the 5 top sidebar rows + `All Chats` | Opens directly in main window with a single `52pt` header (no double toolbar); active row highlights; chat row highlight clears |
| Switch Chat → Projects → click the *same* chat in sidebar | Returns instantly to Chat with scroll position, draft text, and attachments intact |
| Drill into a sub-screen (e.g., Project Sources, Library Preview, Provider Models, Prompts, Memory, MCP Server Tools) and collapse sidebar (`⌘⌃S`) | Single `52pt` header clears traffic lights cleanly, keeps window draggable, and shows sidebar toggle + sub-screen back button |
| Re-click the currently active workspace row in the sidebar from a sub-screen | Resets that workspace cleanly to its root list/overview |
| Deep-link from Chat Header → Project, Analytics, or Global Prompts | Opens target Project / Conversation Analytics / `AI → Prompts` with 1-click `‹ Back to Chat` |
| Type in `All Chats` search while sidebar search also has text (or close `All Chats`) | Sidebar search state and `All Chats` search state never overwrite or clear each other |
| Focus sidebar search (`⌘K`) while viewing `Library` and press `⌘A` / `⌘⌫` | Acts on the sidebar search text field, not Library file selection |
| Trigger an error inside Projects, Library, or MCP Servers | Shows exactly one alert (never duplicated by root chat error alert) |
| Trigger a Pro upsell while viewing Projects, Library, Analytics, or Memory | Upsell sheet presents directly over the workspace without dismissing or losing workspace state |
| Press `⌘N` or `⌘⌥↑`/`⌘⌥↓` while viewing a workspace | Switches back to Chat mode and creates/navigates chat |
| Press `⌘F` or `⌘⇧E` while viewing a workspace | Disabled in menu and ignored by hidden `MacChatPane` |
| Resize window across `760×520`, `1080×720`, and ultra-wide display | Sidebar footer (`⚙ Settings` + full Pro pill) fits without truncation; all 6 workspaces keep comfortable line lengths and responsive grids |
| Click `⚙ Settings` or Pro pill in sidebar footer | `⚙ Settings` opens 5-tab macOS Settings (`⌘,`, no `AI` tab after Phase 7); `Unlock Pro` opens paywall; Pro plan pill opens Settings → Plan |
| Quick Chat → "Global Prompts" or "Manage Providers" | Brings main window forward and opens `AI → Prompts` or `AI` hub directly |
| Click another chat/workspace in the sidebar while mid-edit in a Provider, Project, MCP Server, or Prompt form | Unsaved edits are never silently lost (either form is a compact sheet or dirty-state guard prompts/preserves before leaving) |
| Press `Esc` in `Library` Preview or a top-level workspace | Closes Preview back to `Library` browser; never closes or exits a top-level workspace |

---

## Open Decisions to Confirm Before Implementing

1. **Sidebar toggle `[◧]` placement when sidebar is open:** Keep `[◧]` at the leading edge of the main pane header (current BYOKmac pattern), or place `[◧]` at the top-right of the sidebar when open and move it to the main header only when collapsed (Spokio / native macOS `NavigationSplitView` pattern)?
2. **Model Picker's "Manage Providers" button ([MacProviderViews.swift:1768](file:///Users/hoangbkit/Developer/BYOKchat/BYOKmac/App/MacProviderViews.swift#L1768)):** Close the model picker and jump to main-pane `AI` / `AI Providers`, or keep the embedded sheet inside the model picker so the user returns straight to model picking?
3. **Create/Edit forms vs. live sidebar navigation:** Keep Create/Edit forms (new/edit Provider, MCP Server, Project, Prompt) as compact modal sheets so clicking the sidebar can't silently drop unsaved edits, or host them inline in the main pane with a router-level dirty-state confirmation guard?
4. **Workspace keyboard shortcuts:** Keep shortcuts chat-focused (`⌘N`, `⌘K`, `⌘,`) for v1, or also add `View` menu shortcuts (e.g. `⌘1`–`⌘6`)?
