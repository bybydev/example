# iOS Layout Review: Supporting iPhone & iPad Screen Sizes

> **Scope:** `BYOKchat` (iOS target, deployment target iOS 26.0)
> **Overall Difficulty:** **Medium** — straightforward for a clean v1 universal build; larger only if adding deep iPad-native extras like multi-window or split-pane secondary workspaces.

---

## Current State

- **Device family:** `project.yml` sets `TARGETED_DEVICE_FAMILY: "1"` (iPhone-only).
- **Adaptive layout APIs:** Zero occurrences of `horizontalSizeClass`, `verticalSizeClass`, `userInterfaceIdiom`, or `NavigationSplitView` across `BYOKchat/`.
- **Architecture advantages:**
  - Almost 100% SwiftUI (only 6 small `UIViewRepresentable` / `UIViewControllerRepresentable` bridges).
  - Clean root state separation in `BYOKchat/App/AppRootView.swift` (`selectedConversationID`, `activeProjectViewID`, `activeScreen`, `navigationPath`).
  - Wide-screen proportions are already proven in `BYOKmac` (`BYOKmac/App/MacDesignTokens.swift`: ~248–300pt sidebar, 740pt centered transcript and composer column).

---

## Effort Breakdown

### 1. Easy — Readable Column Widths & Responsive Grids

Right now, the primary chat surface stretches edge-to-edge:

- **Chat timeline & messages:**
  - `BYOKchat/Features/Chats/ChatView+Content.swift` (`chatTimelineRow`, 16pt horizontal insets) and `BYOKchat/Features/Chats/ChatComponents.swift` (`userMessage`) expand to full viewport width.
  - On iPad (`.regular`), keep the `List` (`UICollectionView`-backed) full-width so scrollbars stay at the screen edge and touch-scrolling works anywhere, while centering each row's inner content to a readable max width (~720–760pt).
- **Composer:**
  - `BYOKchat/Features/Chats/ChatInputComposer.swift` currently applies only `14pt` horizontal padding.
  - Cap and center the composer width in `.regular` to align with the transcript column width (matching `BYOKmac`).
- **Analytics & Onboarding:**
  - `BYOKchat/Features/Chats/UsageDashboardView.swift` (and `UsageAnalyticsComponents.swift`, `MessageInfoView.swift`, `ConversationAnalyticsView.swift`) hardcode 2-column `GridItem(.flexible())` grids inside full-width scroll views. Expanding to 3–4 columns or constraining container width on `.regular` is localized and simple.
  - `BYOKchat/App/BYOKOnboardingView.swift` stretches its demo card to `.frame(maxWidth: .infinity)` inside a `fullScreenCover`. Constraining the demo card to ~460–520pt prevents an overly wide layout on iPad.
- **Secondary list screens:**
  - `ProvidersView`, `SidebarProjectsView`, `MCPServerListView`, and `SettingsView` use `.insetGrouped` `List`/`Form`, which automatically gain readable margins on iPad and iPhone Duo's inner display.
  - `LibraryView` and `ChatListView` currently use `.listStyle(.plain)`, so rows stretch edge-to-edge on wide screens unless constrained or switched to grid / `.insetGrouped` presentation.

---

### 2. Medium — Adapting the Root Navigation Shell

In `BYOKchat/App/AppRootView.swift`, root navigation uses a custom slide-out drawer inside a `GeometryReader`:

- `drawerWidth = min(geometry.size.width * 0.80, 390)`
- `mainContent` shifts via `.offset(x: isSidebarPresented ? drawerWidth : 0)` with a dimming scrim and leading-edge drag gestures.
- Every top-level destination (`ChatView`, `ProvidersView`, `LibraryView`, `SidebarProjectsView`, `MCPServerListView`, `UsageDashboardView`, `ChatListView`) explicitly places a leading `openSidebar` button in its toolbar.

Because iPad Split View and Stage Manager dynamically transition between `.regular` and `.compact` horizontal size classes at runtime:

- **Recommended approach (lowest risk):** Keep the existing `AppRootView` state machine and branch on `@Environment(\.horizontalSizeClass)`:
  - **`.compact` (iPhone + narrow iPad Split View):** Preserve the existing slide-out drawer and scrim behavior.
  - **`.regular` (iPad full screen / wide Split View):** Dock `ChatSidebarView` side-by-side (~280–320pt) as a collapsible leading column without a scrim, and do not auto-close the sidebar when selecting a chat or destination.
- **Why not rewrite into `NavigationSplitView`?** Migrating to `NavigationSplitView` would require untangling the custom `AppRoute` stack, `activeProjectViewID`, `activeScreen`, and `sidebarChatTransitionShell`. Adapting the existing root shell keeps risk small and preserves all existing navigation invariants.

---

### 3. iPad-Specific Gotchas Already in the Code

Before flipping `TARGETED_DEVICE_FAMILY` from `"1"` to `"1,2"` in `project.yml`, audit these items:

1. **`confirmationDialog` popover anchoring:**
   - There are ~12 `.confirmationDialog(...)` modifiers attached at view/screen level (e.g., `ChatSidebarView.swift`, `LibraryView.swift`, `ProjectViews.swift`, `ConnectionsView.swift`, `MCPSettingsViews.swift`, `SidebarDestinationViews.swift`, `PromptsSettingsView.swift`, `AppStartupView.swift`, `DeveloperSettingsSection.swift`, `TelemetryDiagnosticsView.swift`).
   - On iPhone these render as bottom action sheets; on iPad SwiftUI presents them as popovers anchored to the modifier's host view. Anchoring to a whole screen or `List` can cause floating/misaligned popover arrows.
2. **Share sheet UIKit bridge:**
   - `BYOKchat/Features/Library/LibraryView.swift` wraps `UIActivityViewController` in `ActivityShareSheet` without `popoverPresentationController` configuration. While `.sheet` presentation usually avoids a crash, migrating to SwiftUI's `ShareLink` (already used in `ChatComponents.swift`) is safer on iPad.
3. **External keyboard support:**
   - There are currently zero `.keyboardShortcut(...)` modifiers in `BYOKchat/` (unlike `BYOKmac/App/MacCommands.swift`). Adding common shortcuts (`⌘N` new chat, `⌘F` find, `⌘,` settings, `⌘\` toggle sidebar) and verifying Return vs Shift+Return in `ChatInputComposer` improves iPad Magic Keyboard usability.
4. **Sheet presentation sizing:**
   - Several sheets (`ChatView.swift`, `ReasoningSheet.swift`, `ChatView+Content.swift`) specify `.presentationDetents([.medium, .large])`. Verify their appearance as form sheets on iPad and consider `.presentationSizing(.form)` / `.page` where appropriate on iOS 26.
5. **Multitasking orientations & App Store screenshots:**
   - iPad Split View / Stage Manager requires supporting all 4 orientations (unless explicitly opting out).
   - Shipping a universal build on the App Store also requires iPad screenshot coverage (e.g., updating `BYOKchat/Features/ScreenshotStudio/BYOKScreenshotStudioView.swift` and `BYOKchatScreenshots`).

---

## Multi-Device Readiness Matrix (iPhone, iPhone Duo, iPad)

> **Scoring scale (`/10`):** Current codebase readiness as-is (before adaptive layout work).
> `9–10` = Ships cleanly · `7–8` = Usable, minor presentation/popover polish · `5–6` = Stretched or cramped, needs `.regular` layout adaptation · `1–4` = Un-native or broken proportions on wide screens.
>
> **Column key:** **P** = Portrait, **L** = Landscape.
> **Size-class gating note:** Gate wide/tablet layouts on **`horizontalSizeClass == .regular && verticalSizeClass == .regular`** (not `userInterfaceIdiom` and not `horizontalSizeClass` alone). That keeps **iPhone Pro Max landscape** (`.regular × .compact`) on the proven phone layout while unlocking wide layouts on **iPad** and the **iPhone Duo inner screen** (both `.regular × .regular`, with iPhone Duo requiring the **iOS 27 SDK** for full-bleed resizing instead of compatibility letterboxing).

### Key Screens

| Screen | iPhone (P / L) | Duo Outer (P / L) | Duo Inner (P / L) | iPad (P / L) | Score | Main Gaps Today |
|---|---|---|---|---|---|---|
| **App Shell & Sidebar** (`AppRootView`, `ChatSidebarView`) | 10 / 8 | 9 / 8 | 4 / 4 | 4 / 3 | **5/10** | Slide-out 390pt drawer + dimming scrim over wide canvas; auto-closes on select; screen-level `.confirmationDialog`. |
| **Primary Chat & Composer** (`ChatView`, `ChatInputComposer`) | 10 / 9 | 9 / 8 | 5 / 4 | 5 / 4 | **6/10** | `.plain` `List` (16pt insets) and composer (14pt padding) stretch edge-to-edge; needs centered `740pt` column & keyboard shortcuts. |
| **Analytics Dashboard** (`UsageDashboardView`) | 10 / 8 | 9 / 8 | 5 / 4 | 4 / 3 | **5/10** | Hardcoded 2-col hero grid + full-width single-column card stack; screen-level `.confirmationDialog`. |
| **Library** (`LibraryView`) | 10 / 8 | 9 / 8 | 5 / 4 | 4 / 3 | **5/10** | `.listStyle(.plain)` stretches rows across wide screens; hides filters in menu; `ActivityShareSheet` & screen-level `.confirmationDialog`. |
| **All Chats** (`ChatListView`) | 10 / 8 | 9 / 8 | 6 / 5 | 5 / 4 | **6/10** | Uses `.listStyle(.plain)` (rows stretch edge-to-edge on wide screens); screen-level `.confirmationDialog`. |
| **Project Detail** (`ProjectDetailView`) | 10 / 8 | 9 / 8 | 6 / 5 | 6 / 5 | **7/10** | `.insetGrouped` margins help, but 3-tab `Chats \| Files \| Settings` forces tab-switching instead of 2-pane Chats + Context; screen-level `.confirmationDialog`. |
| **AI Providers, MCP Servers, Projects List** (`ProvidersView`, `MCPServerListView`, `SidebarProjectsView`) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` adapts automatically; only screen-level `.confirmationDialog` popover anchoring needs cleanup. |
| **Onboarding & Soft Paywall** (`BYOKOnboardingView`) | 10 / 7 | 9 / 7 | 4 / 3 | 4 / 3 | **5/10** | `.fullScreenCover` + `.frame(maxWidth: .infinity)` stretches demo card & CTA button across wide screens; landscape phone scrolls tightly. |

### Key Sheets, Pickers & Modals

| Sheet / Modal | iPhone (P / L) | Duo Outer (P / L) | Duo Inner (P / L) | iPad (P / L) | Score | Main Gaps Today |
|---|---|---|---|---|---|---|
| **Settings & Sub-Screens** (`SettingsView`, Prompts, Memory, Developer, Backup/Restore) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` `Form` works well in modal sheets; add `.presentationSizing(.form)` and audit `.confirmationDialog` in Prompts/Developer. |
| **Editors & Chat Settings** (`ChatSettingsView`, `ProjectEditorView`, `ConnectionEditorView`, `MCPServerEditorView`) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` `Form` scales cleanly; add `.presentationSizing(.form)` and audit `.confirmationDialog` in `ConnectionEditorView`. |
| **Model & Reasoning Picker** (`TargetPickerView`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 6 | **7/10** | Works as modal sheet, but `.medium`/`.large` detents feel heavy on wide screens vs. a composer-anchored `.popover`. |
| **Prompts Picker** (`ChatPromptsPickerView`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 7 | **8/10** | `.insetGrouped` adapts cleanly; drop iPhone `.medium` detent on `.regular` in favor of `.presentationSizing(.form)`. |
| **Message Info & Chat Analytics** (`MessageInfoView`, `ConversationAnalyticsView`, Budget Sheet) | 10 / 8 | 9 / 8 | 7 / 6 | 7 / 6 | **7/10** | Hardcoded 2-col grids; `UsageAnalyticsBudgetEditorSheet` locks `.presentationDetents([.medium])` only (tight in landscape & wide sheets). |
| **Reasoning & Detail Sheets** (`ReasoningSheet`, `AnswerPresentationViews` sheet, tool/in-chat sheets) | 10 / 8 | 9 / 8 | 6 / 6 | 6 / 6 | **7/10** | Hardcoded `.presentationDetents([.medium, .large])`; long-form content should use `.presentationSizing(.page)` on `.regular`. |
| **Library Picker & Save Images** (`LibraryAttachmentPickerView`, `ResponseImageSaveSheet`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 7 | **8/10** | Bounded inside modal sheet; `LibraryAttachmentPickerView` uses plain rows and benefits from `.presentationSizing(.form)` or grid preview. |
| **Image Viewer, QuickLook & Share** (`LibraryImageViewerView`, `LibraryQuickLookView`, `ActivityShareSheet`) | 10 / 9 | 9 / 9 | 6 / 6 | 6 / 5 | **7/10** | Presented in default `.sheet` instead of full-page/full-screen; `ActivityShareSheet` lacks popover config (migrate to `ShareLink`). |

---

## Custom iPad Designs vs. Automatic Responsive

Not every screen needs a bespoke iPad layout. Standard `.insetGrouped` lists and forms already gain readable centered margins on iPad and sit naturally inside the docked-sidebar detail pane. The screens below **must** have custom `.regular` iPad layouts because automatic responsive stretching causes unreadable line lengths, wasted horizontal whitespace, awkward modal proportions, or un-native drawer behavior.

### Screen Classification Matrix

| Screen / Surface | Strategy on iPad (`.regular`) | Why |
|---|---|---|
| `AppRootView` + `ChatSidebarView` + `ChatView` + `ChatInputComposer` | **Custom iPad design** | Slide-out drawer + scrim feels un-native; full-width transcript & composer produce >1,000pt lines. |
| `UsageDashboardView` (+ `ConversationAnalyticsView`) | **Custom iPad design** | Single-column card stack + 2×2 KPI strip stretches cards too wide and forces excessive scrolling. |
| `LibraryView` | **Custom iPad design** | `.plain` full-width list leaves huge whitespace between filename and date; hides media previews. |
| `ProjectDetailView` | **Custom iPad design** | 3-tab `Chats \| Files \| Settings` forces tab switching when Chats + Context fit side-by-side. |
| `BYOKOnboardingView` | **Custom iPad design** | Full-width demo card and full-width CTA button stretch awkwardly inside `.fullScreenCover`. |
| Sheets, Pickers & Popovers (`TargetPickerView`, `ReasoningSheet`, `MessageInfoView`, `confirmationDialog`) | **Custom iPad presentation** | `.medium` detents and screen-level action sheets feel cramped or mis-anchored on iPad. |
| `ProvidersView`, `MCPServerListView`, `SidebarProjectsView`, `SettingsView`, editors | **Automatic responsive** | `.insetGrouped` `List`/`Form` automatically adds readable margins inside the detail pane or `.form` sheet. |
| `ChatListView` | **Minor style tweak** | Currently `.listStyle(.plain)` (stretches edge-to-edge); switching to `.insetGrouped` or capping row width makes it match the screens above. |

---

### 1. App Shell & Primary Chat (`AppRootView` + `ChatSidebarView` + `ChatView`)

**Files:** `BYOKchat/App/AppRootView.swift`, `BYOKchat/Features/Chats/ChatSidebarView.swift`, `BYOKchat/Features/Chats/ChatView+Content.swift`, `BYOKchat/Features/Chats/ChatInputComposer.swift`

#### iPhone (`.compact` — and narrow iPad Split View / Slide Over)

```text
  Closed Drawer (Chat Full-Screen)             Open Drawer (Slide-Over + Scrim)
┌──────────────────────────────────┐        ┌──────────────────────────┬───────┐
│ [≡]   Project Pill    [New] [••] │        │ BYOK                [Q]  │░░░░░░░│
├──────────────────────────────────┤        ├──────────────────────────┤░░░░░░░│
│                                  │        │ * AI Providers           │░░░░░░░│
│              ┌─────────────────┐ │        │ # Library                │░dim░░░│
│              │ User prompt     │ │        │ > Projects               │░scrim░│
│              └─────────────────┘ │        │ + MCP Servers            │░░░░░░░│
│                                  │        │ = Analytics              │░tap░░░│
│ Assistant markdown response      │        │                          │░to░░░░│
│ stretches full width (16pt edge  │        │ Pinned                   │░close░│
│ insets).                         │        │  • Release checklist     │░░░░░░░│
│                                  │        │ Recent                   │░░░░░░░│
│                                  │        │  • iPad layout review    │░░░░░░░│
│                                  │        │  • SwiftUI List tuning   │░░░░░░░│
│                                  │        │  All Chats          42 ▸ │░░░░░░░│
├──────────────────────────────────┤        ├──────────────────────────┤░░░░░░░│
│ [+]  Ask anything...       [Mic] │        │ [+ Chat]      [Pro] [⚙]  │░░░░░░░│
└──────────────────────────────────┘        └──────────────────────────┴───────┘
  width: 100% (14–16pt padding)               drawer: min(80%w, 390pt)
```

#### iPad (`.regular` — Persistent Collapsible Sidebar + Centered 740pt Column)

```text
  Sidebar Docked (Default in Landscape / Wide Split View)
┌───────────────────────────┬──────────────────────────────────────────────────────────┐
│ BYOK                  [Q] │ [◧]               Project Pill               [New] [•••] │
├───────────────────────────┼──────────────────────────────────────────────────────────┤
│ * AI Providers            │                                                          │
│ # Library                 │       ┌──────────────────────────────────────────┐       │
│ > Projects                │       │                        ┌───────────────┐ │       │
│ + MCP Servers             │       │                        │ User prompt   │ │       │
│ = Analytics               │       │                        └───────────────┘ │       │
│                           │       │                                          │       │
│ Pinned                    │       │ Assistant markdown response, code blocks,│       │
│  • Release checklist      │       │ and tables stay within a centered        │       │
│                           │       │ readable column (maxWidth: 740pt).       │       │
│ Recent                    │       │                                          │       │
│  ▶ iPad layout review     │       │ Full-width List keeps scroll indicator   │       │
│  • SwiftUI List tuning    │       │ at the screen edge & allows drag-scroll  │       │
│  • Provider sync plan     │       │ from anywhere in the outer margins.      │       │
│                           │       └──────────────────────────────────────────┘       │
│  All Chats           42 ▸ │                                                          │
│                           │       ┌──────────────────────────────────────────┐       │
│                           │       │ [Web] [2 tools]                          │       │
│                           │       │ Ask anything...                          │       │
│                           │       │ [+] [Claude Sonnet 4 · Med ▾]  [Mic] [↑] │       │
├───────────────────────────┤       └──────────────────────────────────────────┘       │
│ [+ Chat]        [Pro] [⚙] │         centered composer (maxWidth: 740pt)              │
└───────────────────────────┴──────────────────────────────────────────────────────────┘
  fixed 280–300pt column      flexible detail column (remaining width)
  0.5pt border, no scrim      stays open when selecting a chat or destination

  Sidebar Collapsed (Toggled via [◧] or ⌘\)
┌──────────────────────────────────────────────────────────────────────────────────────┐
│ [◧]                                 Project Pill                         [New] [•••] │
├──────────────────────────────────────────────────────────────────────────────────────┤
│                                                                                      │
│                ┌────────────────────────────────────────────────────┐                │
│                │   Centered transcript column (maxWidth: 740pt)     │                │
│                │   — never stretches edge-to-edge even full-width   │                │
│                └────────────────────────────────────────────────────┘                │
│                                                                                      │
│                ┌────────────────────────────────────────────────────┐                │
│                │ [+]  Ask anything...  [Model Pill ▾]     [Mic] [↑] │                │
│                └────────────────────────────────────────────────────┘                │
└──────────────────────────────────────────────────────────────────────────────────────┘
```

**Custom iPad rules:**
- **Docked column, no scrim:** In `.regular`, `ChatSidebarView` docks at `280–300pt` (matching `BYOKmac` `248–300pt`) with a `0.5pt` divider. Selecting a chat or sidebar destination keeps the sidebar open.
- **Collapse toggle:** Replace the hamburger icon (`text.alignleft`) with `sidebar.left` (`[◧]`) on `.regular`, wired to `⌘\`. Collapse by default in narrow `.regular` portrait if detail width would drop below `~520pt`, or let user toggle freely.
- **Full-width `List` + centered inner rows:** Keep `List` full-width so scrollbars stay at the trailing screen edge and touch-scrolling works in the outer gutters; wrap each row's content and `ChatInputComposer` in `.frame(maxWidth: 740)` centered horizontally.
- **Multitasking fallback:** When Stage Manager or Split View narrows the window into `.compact`, automatically switch back to the existing slide-out drawer without losing `selectedConversationID`, `activeScreen`, or `navigationPath`.

---

### 2. Analytics Dashboard (`UsageDashboardView` + `ConversationAnalyticsView`)

**Files:** `BYOKchat/Features/Chats/UsageDashboardView.swift`, `BYOKchat/Features/Chats/UsageAnalyticsComponents.swift`, `BYOKchat/Features/Chats/ConversationAnalyticsView.swift`

#### iPhone (`.compact`) vs. iPad (`.regular` Bento Grid)

```text
  iPhone (.compact)                iPad (.regular — inside detail pane, maxWidth: 1000pt)
┌─────────────────────────┐      ┌───────────────────────────────────────────────────────────┐
│ [≡]    Analytics        │      │ [◧]                     Analytics                         │
├─────────────────────────┤      ├───────────────────────────────────────────────────────────┤
│ [Today|7D|30D|All]      │      │ [ Today | 7D | 30D | All ]          Updated just now      │
├───────────┬─────────────┤      ├─────────────┬─────────────┬─────────────┬─────────────────┤
│ Spend     │ Tokens      │      │ Spend       │ Tokens      │ Requests    │ Reliability     │
│ $12.40    │ 1.8M        │      │ $12.40      │ 1.8M        │ 148         │ 99.3%           │
│ 25% mo    │ 1.2M·600K   │      │ 25% budget  │ 1.2M·600K   │ 24 chats    │ 420ms · 68 t/s  │
├───────────┼─────────────┤      ├─────────────┴─────────────┴─────────────┴─────────────────┤
│ Requests  │ Reliability │      │ Activity                            [Spend|Tokens|Reqs]   │
│ 148       │ 99.3%       │      │   ▂ ▄ ▆ █ ▅ ▃ ▆ █ ▇ ▄ ▂ ▅ ▇ █ ▆ ▄ ▃ ▅ ▆ ▄ ▂ ▃ ▅ ▆ ▄       │
├───────────┴─────────────┤      │   Mon        Wed        Fri        Sun        Tue         │
│ Activity Chart          │      ├─────────────────────────────┬─────────────────────────────┤
│  ▂ ▄ █ ▅ ▃ ▆ █          │      │ Model Share [Models|Provs]  │ Token Mix                   │
├─────────────────────────┤      │ [███████▓▓▓░░]              │ [█████▓▓▓░░]                │
│ Model Share             │      │ • Claude Sonnet 4   $7.10   │ • Fresh Input      940K     │
├─────────────────────────┤      │ • GPT-5             $3.80   │ • Cached Input     260K     │
│ Token Mix               │      │ • Gemini 2.5 Pro    $1.50   │ • Output / Reason  600K     │
├─────────────────────────┤      ├─────────────────────────────┼─────────────────────────────┤
│ Performance             │      │ Performance & Reliability   │ Top Chats                   │
├─────────────────────────┤      │ TTFT 420ms · 68 tok/s       │ 1. iPad layout review $2.10 │
│ Top Chats               │      │ Tool calls: 31 · 0 errors   │ 2. Migration audit    $1.85 │
├─────────────────────────┤      ├─────────────────────────────┼─────────────────────────────┤
│ Monthly Budget          │      │ Monthly Budget    [Edit]    │ Local Analytics             │
├─────────────────────────┤      │ [████░░░░░░] $12.40 / $50   │ On-device telemetry [Clear] │
│ Local Analytics         │      └─────────────────────────────┴─────────────────────────────┘
└─────────────────────────┘        4-col hero strip + full-width chart + 2-col card grid
```

**Custom iPad rules:**
- **Adaptive hero strip:** Switch `heroColumns` from 2 columns (`.compact`) to **4 columns** when container width `>= 640pt` so all 4 KPIs (`Spend`, `Tokens`, `Requests`, `Reliability`) sit on a single scannable row.
- **Full-width time-series chart:** Keep `UsageAnalyticsActivityChartCard` spanning the full container width (`maxWidth: 1000pt`) so daily/hourly bars use the extra horizontal resolution.
- **2-column paired card grid:** Pair complementary cards side-by-side in a 2-column `LazyVGrid` (`Model/Provider Share` + `Token Mix`, `Performance` + `Top Chats`, `Monthly Budget` + `Local Analytics`) with equal top alignment; collapse cleanly back to 1 column when Split View width drops below `~680pt`.
- **Same rule for `ConversationAnalyticsView`:** 4-column hero strip (`Spend | Tokens | Messages | Speed`) + 2-column paired cards when presented in a `.page`-sized sheet on iPad.

---

### 3. Library (`LibraryView`)

**Files:** `BYOKchat/Features/Library/LibraryView.swift`, `BYOKchat/Features/Library/LibraryThumbnailView.swift`, `BYOKchat/Features/Library/LibraryImageViewerView.swift`

#### iPhone (`.compact` List) vs. iPad (`.regular` Visual Grid + Inline Filters)

```text
  iPhone (.compact)                iPad (.regular — inside detail pane)
┌─────────────────────────┐      ┌───────────────────────────────────────────────────────────┐
│ [≡]  Library  Sel [▽][+]│      │ [◧]        Library        [Q Search]   [Select] [⊞|≡] [+] │
├─────────────────────────┤      ├───────────────────────────────────────────────────────────┤
│ [Q Search files        ]│      │ [All] [Images] [Files]  │  [All Sources ▾]   28 items·14MB│
├─────────────────────────┤      ├───────────────────────────────────────────────────────────┤
│ 28 items · 14.2 MB      │      │ Today                                                     │
│                         │      │ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌────┐ │
│ Today                   │      │ │  ┌────────┐  │ │  ┌────────┐  │ │    ┌────┐    │ │    │ │
│ [img] hero-ui.png  2m   │      │ │  │ Image  │  │ │  │ Image  │  │ │    │PDF │    │ │... │ │
│       From chat · 1.2MB │      │ │  │ Thumb  │  │ │  │ Thumb  │  │ │    └────┘    │ │    │ │
│ ─────────────────────── │      │ │  └────────┘  │ │  └────────┘  │ │              │ │    │ │
│ [pdf] spec-v2.pdf  1h   │      │ │ hero-ui.png  │ │ mockup-2.jpg │ │ spec-v2.pdf  │ │    │ │
│       Project · 840KB   │      │ │ Chat · 1.2MB │ │ Saved·620KB  │ │ Proj · 840KB │ │    │ │
│                         │      │ └──────────────┘ └──────────────┘ └──────────────┘ └────┘ │
│ Previous 7 Days         │      │                                                           │
│ [img] chart.png    3d   │      │ Previous 7 Days                                           │
│       Saved · 410KB     │      │ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐        │
│                         │      │ │  ┌────────┐  │ │    ┌────┐    │ │  ┌────────┐  │        │
│                         │      │ │  │ Image  │  │ │    │CSV │    │ │  │ Image  │  │        │
│                         │      │ │  └────────┘  │ │    └────┘    │ │  └────────┘  │        │
│                         │      │ │ chart.png    │ │ export.csv   │ │ diagram.png  │        │
│                         │      │ │ Saved·410KB  │ │ Chat · 92KB  │ │ Chat · 1.8MB │        │
└─────────────────────────┘      │ └──────────────┘ └──────────────┘ └──────────────┘        │
  .listStyle(.plain)             └───────────────────────────────────────────────────────────┘
  single-column rows               adaptive grid (min 180pt, 3–5 cols) + inline filter bar
```

**Custom iPad rules:**
- **Visual card grid default on `.regular`:** Replace the stretched `.plain` list with an adaptive `LazyVGrid` (`GridItem(.adaptive(minimum: 180, maximum: 220), spacing: 14)`) grouped under the existing `LibraryDateGrouper` section headers. Optionally offer a `[⊞|≡]` toolbar toggle for users who prefer dense rows (with a constrained max row width).
- **Inline filter strip:** Surface `KindFilter` (`All | Images | Files`) as directly tappable segmented pills and `SourceFilter` (`All Sources | Saved | From Chats | Project Files`) beside the storage summary, instead of burying both behind the single `line.3.horizontal.decrease.circle` dropdown menu.
- **Select mode overlay:** In grid mode, display a top-trailing checkmark badge on each card and preserve multi-select + batch delete.
- **Share & preview fixes:** Replace `ActivityShareSheet` (`UIActivityViewController` wrapper) with SwiftUI `ShareLink` (or configure `popoverPresentationController`) to eliminate iPad popover anchoring hazards, and present `LibraryImageViewerView` full-page (`.fullScreenCover` or `.presentationSizing(.page)`) so pinch-to-zoom uses the full canvas.

---

### 4. Project Detail Workspace (`ProjectDetailView`)

**Files:** `BYOKchat/Features/Chats/ProjectViews.swift`

#### iPhone (`.compact` Segmented Tabs) vs. iPad (`.regular` 2-Pane Workspace)

```text
  iPhone (.compact)                iPad (.regular — detail width >= 680pt)
┌─────────────────────────┐      ┌───────────────────────────────────────────────────────────┐
│ [‹]  API Design [New][⚙]│      │ [‹]             API Design                    [New]  [⚙]  │
├─────────────────────────┤      ├───────────────────────────────────┬───────────────────────┤
│ [ Chats | Files | Set. ]│      │ Chats (6)        [+ New Chat]     │ Project Context       │
├─────────────────────────┤      ├───────────────────────────────────┤                       │
│                         │      │ ┌───────────────────────────────┐ │ DEFAULTS              │
│  • OpenAPI v3 review    │      │ │ OpenAPI v3 review       2m ago│ │ Model: Claude Sonnet  │
│    Updated 2m ago       │      │ │ "Let's check pagination..."   │ │ Tools: GitHub (3)     │
│  ─────────────────────  │      │ └───────────────────────────────┘ │                       │
│  • Rate limit design    │      │ ┌───────────────────────────────┐ │ INSTRUCTIONS   [Edit] │
│    Updated yesterday    │      │ │ Rate limit design    Yesterday│ │ "Act as a staff API   │
│  ─────────────────────  │      │ │ "Token bucket vs leaky..."    │ │  architect. Prefer    │
│  • Auth token rotation  │      │ └───────────────────────────────┘ │  RFC 9457 errors..."  │
│    Updated 4d ago       │      │ ┌───────────────────────────────┐ │                       │
│                         │      │ │ Auth token rotation     4d ago│ │ REFERENCE FILES  [+]  │
│  (must switch tabs to   │      │ │ "Short-lived JWT with..."     │ │  [doc] openapi.y 42KB │
│   see Files or Defaults)│      │ └───────────────────────────────┘ │  [doc] auth-spec 18KB │
│                         │      │                                   │  [img] diagram  310KB │
│                         │      │                                   │                       │
│                         │      │                                   │ PROMPT PRESETS (2)    │
│                         │      │                                   │  • Review Endpoint    │
│                         │      │                                   │  • Write OpenAPI Spec │
└─────────────────────────┘      └───────────────────────────────────┴───────────────────────┘
  1 tab visible at a time          ~62% chats list (left)              300–340pt inspector rail
```

**Custom iPad rules:**
- **Side-by-side workspace:** When `ProjectDetailView` has `>= 680pt` of available width, drop the `ThemedSegmentedControl` (`Chats | Files | Settings`) and render a 2-column workspace:
  - **Left (~62% width):** Project conversations list with quick `New Chat` button and context menus.
  - **Right (`300–340pt` scrollable rail):** Live Project Context showing **New Chat Defaults** (provider/model, active MCP tools), **Instructions** preview, **Reference Files** (tap to QuickLook, `+` to add), and **Prompt Presets**.
- **Automatic narrow fallback:** If the user docks the app sidebar *and* runs in iPad Portrait or 50/50 Split View (bringing detail width below `680pt`), seamlessly fall back to the `.compact` 3-tab `ThemedSegmentedControl` so neither column ever gets cramped.

---

### 5. Onboarding & Soft Paywall (`BYOKOnboardingView`)

**Files:** `BYOKchat/App/BYOKOnboardingView.swift`, `BYOKchat/App/BYOKOnboardingDemos.swift`

#### iPhone (`.compact`) vs. iPad (`.regular` Landscape Split Stage & Portrait Centered Column)

```text
  iPhone (.compact)               iPad Landscape (.regular, width >= 840pt)
┌─────────────────────────┐      ┌──────────────────────────────────────────────────────────┐
│ WELCOME            Skip │      │                                                     Skip │
├─────────────────────────┤      │                                                          │
│ ┌─────────────────────┐ │      │      ┌────────────────────────┐   ✦ WELCOME              │
│ │                     │ │      │      │                        │                          │
│ │   Interactive Demo  │ │      │      │                        │   Chat with any model    │
│ │   Card (100% width) │ │      │      │   Interactive Demo     │                          │
│ │                     │ │      │      │   Card                 │   Streaming answers,     │
│ └─────────────────────┘ │      │      │   (420–460pt wide)     │   reasoning, files, and  │
│                         │      │      │                        │   per-chat controls in   │
│   Chat with any model   │      │      │                        │   one native workspace.  │
│  Streaming answers and  │      │      │                        │                          │
│  files in one workspace │      │      │                        │   [     Continue     ]   │
│                         │      │      └────────────────────────┘      (maxWidth: 320pt)   │
│         • ○ ○           │      │                                                          │
│ ┌─────────────────────┐ │      │                         • ○ ○                            │
│ │      Continue       │ │      └──────────────────────────────────────────────────────────┘
│ └─────────────────────┘ │        centered stage (maxWidth: 880pt)
└─────────────────────────┘

  iPad Portrait (.regular, width < 840pt)
┌──────────────────────────────────────────────────────────┐
│                                                     Skip │
│                                                          │
│           ┌──────────────────────────────────┐           │
│           │     Interactive Demo Card        │           │
│           │        (maxWidth: 480pt)         │           │
│           └──────────────────────────────────┘           │
│                                                          │
│                   Chat with any model                    │
│          Streaming answers, reasoning, files,            │
│        and per-chat controls in one workspace.           │
│                                                          │
│                       • ○ ○                              │
│                ┌────────────────────┐                    │
│                │      Continue      │                    │
│                └────────────────────┘                    │
│                   (maxWidth: 340pt)                      │
└──────────────────────────────────────────────────────────┘
```

**Custom iPad rules:**
- **Never stretch demo cards edge-to-edge:** Cap the interactive demo card (`BYOKOnboardingChatDemo`, `BYOKOnboardingProvidersDemo`, `BYOKOnboardingWorkspaceDemo`) to `420–480pt` wide instead of `.frame(maxWidth: .infinity)`.
- **Landscape split hero:** On wide landscape iPads (`width >= 840pt`), arrange the demo card and copy/CTA side-by-side inside a centered stage (`maxWidth: 880pt`) so everything fits comfortably without vertical scrolling or giant blank margins.
- **Constrained CTA button:** Cap the primary `Continue` / `Get Started` button to `maxWidth: 320–340pt` so it looks intentional on iPad.
- **Soft Paywall (`ProPaywallView`):** Keep the follow-up paywall centered inside a constrained container (`maxWidth: 540–620pt`) rather than stretching pricing cards across 1,366pt.

---

### 6. Sheets, Pickers & Popovers (`TargetPickerView`, `ReasoningSheet`, `MessageInfoView`, `confirmationDialog`)

**Files:** `BYOKchat/Features/Chats/TargetPickerView.swift`, `BYOKchat/Features/Chats/ReasoningSheet.swift`, `BYOKchat/Features/Chats/MessageInfoView.swift`, `BYOKchat/Features/Chats/ChatPromptsPickerView.swift`, `BYOKchat/Features/Chats/ChatView.swift`

#### iPhone (`.compact` Bottom Sheets) vs. iPad (`.regular` Anchored Popovers & Sized Modals)

```text
  iPhone (.compact)                        iPad (.regular)
┌─────────────────────────┐              ┌──────────────────────────────────────────────────┐
│░░░░░░ dimmed chat ░░░░░░│              │  Chat surface stays visible & spatial            │
│                         │              │                                                  │
├─────────────────────────┤              │        ┌────────────────────────────────┐        │
│          ───            │              │        │ Close   Message Info     Done  │        │
│   Model / Reasoning     │              │        ├────────────────────────────────┤        │
│  (.medium / .large      │              │        │ Centered Form Sheet (~540pt)   │        │
│   bottom sheet)         │              │        │ • .presentationSizing(.form)   │        │
│                         │              │        │   (Settings, Chat Settings,    │        │
│                         │              │        │    Message Info, Prompts,      │        │
│                         │              │        │    Project/Connection Editors) │        │
│                         │              │        │ • .presentationSizing(.page)   │        │
│                         │              │        │   (Reasoning, Chat Analytics,  │        │
│                         │              │        │    Image/QuickLook Previews)   │        │
│                         │              │        └────────────────────────────────┘        │
│                         │              │                                                  │
│                         │              │   Anchored Popover (Model Pill / Row Delete):    │
│                         │              │        ┌──────────────────────────┐              │
│                         │              │        │ Claude Sonnet 4   ✓      │              │
│                         │              │        │ Reasoning: Medium  ▾     │              │
│                         │              │        └────────────┬─────────────┘              │
│                         │              │                     ▼                            │
│                         │              │        [+] [Claude Sonnet 4 · Med ▾]     [↑]     │
└─────────────────────────┘              └──────────────────────────────────────────────────┘
```

**Custom iPad rules:**
- **Drop iPhone `.medium` detents on `.regular`:** Only apply `.presentationDetents([.medium, .large])` when `horizontalSizeClass == .compact`. On `.regular`, use iOS 26 `.presentationSizing(.form)` (~540pt, matching `BYOKmac` `MacDesignTokens.Sheet.standardWidth`) for `ChatSettingsView`, `MessageInfoView`, `ChatPromptsPickerView`, `SettingsView`, and editors; use `.presentationSizing(.page)` for `ReasoningSheet` and `ConversationAnalyticsView`.
- **Anchored popovers for quick controls:** Present `TargetPickerView` as a `.popover` anchored directly to the composer's model pill on `.regular` (keeping `.sheet` on `.compact`) for fast model/reasoning switching without losing visual focus on the transcript.
- **Row-anchored destructive confirmations:** Attach `.confirmationDialog` modifiers to the specific row/toolbar trigger (or convert destructive prompts to `.alert` where no stable anchor view exists, such as swipe-to-delete rows in `ChatSidebarView`, `LibraryView`, `ProvidersView`, `MCPServerListView`, and `SidebarProjectsView`) so iPad never shows a floating detached popover.

---

## Rollout Strategy: iPhone Duo First → iPad

Because the **iPhone Duo inner display** (~7.6", `.regular × .regular`) behaves much like an iPad mini in SwiftUI size classes, **~85–90% of the adaptive layout work is shared** between iPhone Duo and iPad.

- **Current live state (important):**
  - The shipped release is **already built with the iOS 27 SDK**, so **iPhone Duo users are already running BYOKchat full-bleed on the inner screen today** (since Duo uses `TARGETED_DEVICE_FAMILY: "1"`).
  - **iPad** remains opt-in until `TARGETED_DEVICE_FAMILY` is flipped to `"1,2"` in `project.yml`.
- **Safe incremental path:** Gate all wide layouts on `horizontalSizeClass == .regular && verticalSizeClass == .regular` so normal iPhone and Pro Max landscape (`.regular × .compact`) remain untouched while fixes ship gradually.
- **Visual verification in CI:** Use the existing `.github/workflows/screenshots.yml` workflow (`phone: "iPhone Duo"`, `ios_version: "27"`, both `portrait` and `landscape`) to inspect the current Duo appearance and verify each fix before release.

### Wave 1 — Fix Now (Live Duo Triage, Highest Impact First)

The current app is usable on Duo today, so prioritize actual UX bugs and the highest-traffic surfaces first (lifts every `3–6/10` screen to `8+/10`):

1. **Popover & sheet correctness (real UX bugs on `.regular`):**
   - Audit screen-level `.confirmationDialog` modifiers (deleting chats/files/projects/providers can show floating/misaligned popovers on `.regular`).
   - Replace `ActivityShareSheet` in `BYOKchat/Features/Library/LibraryView.swift` with `ShareLink`.
   - Drop iPhone-only `.medium` detents on `.regular` (especially `UsageAnalyticsBudgetEditorSheet`, which currently locks to `.medium` only).
2. **Core Chat & Sidebar (`AppRootView` + `ChatView` + `ChatInputComposer`):**
   - Dock `ChatSidebarView` side-by-side (collapsible) when `horizontalSizeClass == .regular && verticalSizeClass == .regular` instead of sliding a 390pt drawer + dimming scrim over the inner display.
   - Center chat rows and composer to `maxWidth: 740pt` with comfortable side margins on the ~740–840pt inner display.
3. **First-impression & stretched list quick wins:**
   - Cap `BYOKOnboardingView` demo card (`~460–480pt`) and CTA button (`~320pt`) so new Duo users don't hit an edge-to-edge stretched onboarding screen.
   - Switch `ChatListView` from `.plain` to `.insetGrouped` (or cap row width) and give `UsageDashboardView` a 4-column hero strip + capped container width.

### Wave 2 — Next Update (Custom Wide-Screen Upgrades, One Screen per PR)

Can safely wait for follow-up updates after Wave 1 stabilizes Duo:

1. `UsageDashboardView` 2-column bento card grid
2. `LibraryView` adaptive visual card grid + inline Kind/Source filter bar
3. `ProjectDetailView` 2-pane Chats + Project Context inspector rail (`width >= 680pt`)
4. `TargetPickerView` composer-anchored `.popover` + `.presentationSizing(.form)` / `.page` polish

### Final iPad-Only Pass (Before Flipping `TARGETED_DEVICE_FAMILY: "1,2"`)

Once the app is Duo-ready, only these iPad-specific items remain:

1. **11" / 13" wide canvases (up to `1366pt`):** Verify every screen respects its `maxWidth` cap (`740pt` Chat/Composer, `1000pt` Analytics, `480–880pt` Onboarding) and adaptive grid bounds with clean outer gutters.
2. **Arbitrary Split View & Stage Manager resizing:** Duo transitions between two fixed displays (folded ↔ unfolded), whereas iPad windows resize continuously — verify width breakpoints (`ProjectDetailView` `< 680pt` fallback, sidebar auto-collapse in narrow portrait, live `.regular` ↔ `.compact` transitions).
3. **All 4 orientations:** Support Portrait Upside Down in addition to Portrait and Landscape Left/Right (iPhone-only defaults to `allButUpsideDown`, while iPad multitasking expects all 4).
4. **Strict `.pad` popover & hardware keyboard expectations:** Double-check every popover anchor on `.pad` idiom and add core Magic Keyboard shortcuts (`⌘N`, `⌘F`, `⌘,`, `⌘\`) plus Return vs. Shift+Return composer behavior.
5. **App Store Connect iPad screenshots:** Add iPad screenshot capture coverage (`BYOKScreenshotStudioView` / `BYOKchatScreenshots`) required for universal `"1,2"` submissions.

---

## Summary

- **v1 Universal iPhone + iPad Support** (docked collapsible sidebar in `.regular`, centered 740pt chat & composer column, 4-col/2-col Analytics bento grid, Library visual grid + inline filters, Onboarding constrained/split stage, and `.form`/`.page`/popover audit): **localized to ~10–12 SwiftUI view files**, with zero core/model changes.
- **v2 Deep iPad-Native Extras** (2-pane `ProjectDetailView` inspector, multi-window `WindowGroup` isolation, cross-app drag-and-drop, full hardware keyboard shortcut suite): cleanly layered on top once the v1 universal shell ships.
