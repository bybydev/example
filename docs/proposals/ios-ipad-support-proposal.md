# Proposal: iPad Support for BYOKchat (iOS)

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* plan to bring universal iPad (and wide-screen iPhone Duo) support to `BYOKchat`. None of the adaptive iPad layouts, docked sidebar shell, `BYOKChatRendererUIKit` `maxContentWidth` changes, keyboard shortcuts, or `TARGETED_DEVICE_FAMILY: "1,2"` changes described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

- **Status** — **Proposal only** (not implemented)
- **Platform** — **iOS target (`BYOKchat`)** — universal iPhone + iPad (`TARGETED_DEVICE_FAMILY: "1,2"`), plus shared UIKit transcript centering in `Packages/BYOKChatRenderer` (`BYOKChatRendererUIKit`)
- **Overall Difficulty** — **Medium** for a clean v1 universal build; larger only if adding v2 iPad-native extras (multi-window, drag-and-drop, full hardware keyboard suite)

---

## 1. Current Baseline

- **Device family:** [project.yml](../../project.yml) sets `TARGETED_DEVICE_FAMILY: "1"` (iPhone-only).
- **Adaptive layout APIs:** Zero occurrences of `horizontalSizeClass`, `verticalSizeClass`, `userInterfaceIdiom`, or `NavigationSplitView` across `BYOKchat/`.
- **Architecture advantages:**
  - Clean root state separation in [AppRootView.swift](../../BYOKchat/App/AppRootView.swift) (`selectedConversationID`, `activeProjectViewID`, `activeScreen`, `navigationPath`).
  - The production native transcript renderer ([Packages/BYOKChatRenderer](../../Packages/BYOKChatRenderer/Package.swift)) already implements centered `maxContentWidth: 740` column geometry in `BYOKChatRendererAppKit` ([TranscriptTableViewController.swift](../../Packages/BYOKChatRenderer/Sources/BYOKChatRendererAppKit/TranscriptTableViewController.swift) & [MacTranscriptBlockCellViews.swift](../../Packages/BYOKChatRenderer/Sources/BYOKChatRendererAppKit/Cells/MacTranscriptBlockCellViews.swift)), giving a proven pattern to mirror in `BYOKChatRendererUIKit`.
  - Wide-screen proportions are already proven in `BYOKmac` ([MacDesignTokens.swift](../../BYOKmac/App/MacDesignTokens.swift): ~248–300pt sidebar, 740pt centered transcript and composer column).
- **Invariants to preserve:**
  - Centered floating scroll-to-bottom button (`↓`) placement stays unchanged.
  - Chat composer and top-right toolbar in `ChatView` remain always visible even when no provider is configured.
  - Timeline geometry stays aligned with [reasoning-timeline-design.md](../reasoning-timeline-design.md).

---

## 2. Size-Class Gating & Multi-Device Readiness Matrix

> **Size-class gating rule:** Gate wide/tablet layouts on **`horizontalSizeClass == .regular && verticalSizeClass == .regular`** (not `userInterfaceIdiom` and not `horizontalSizeClass` alone). That keeps **iPhone Pro Max landscape** (`.regular × .compact`) on the proven phone layout while unlocking wide layouts on **iPad** and the **iPhone Duo inner screen** (both `.regular × .regular`).
>
> **Scoring scale (`/10`):** Current codebase readiness before adaptive layout work (`P` = Portrait, `L` = Landscape).

### Key Screens

| Screen | iPhone (P / L) | Duo Outer (P / L) | Duo Inner (P / L) | iPad (P / L) | Score | Main Gaps Today |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **App Shell & Sidebar** (`AppRootView`, `ChatSidebarView`) | 10 / 8 | 9 / 8 | 4 / 4 | 4 / 3 | **5/10** | Slide-out 390pt drawer + dimming scrim over wide canvas; auto-closes on select; screen-level `.confirmationDialog`. |
| **Primary Chat & Composer** (`ChatView`, `NativeTranscriptView`, `ChatInputComposer`) | 10 / 9 | 9 / 8 | 5 / 4 | 5 / 4 | **6/10** | `BYOKChatRendererUIKit` and composer stretch edge-to-edge; needs centered `740pt` column (`maxContentWidth`) & keyboard shortcuts. |
| **Analytics Dashboard** (`UsageDashboardView`) | 10 / 8 | 9 / 8 | 5 / 4 | 4 / 3 | **5/10** | Hardcoded 2-col hero grid + full-width single-column card stack; screen-level `.confirmationDialog`. |
| **Library** (`LibraryView`) | 10 / 8 | 9 / 8 | 5 / 4 | 4 / 3 | **5/10** | `.listStyle(.plain)` stretches rows across wide screens; hides filters in menu; `ActivityShareSheet` & screen-level `.confirmationDialog`. |
| **All Chats** (`ChatListView`) | 10 / 8 | 9 / 8 | 6 / 5 | 5 / 4 | **6/10** | Uses `.listStyle(.plain)` (rows stretch edge-to-edge on wide screens); screen-level `.confirmationDialog`. |
| **Project Detail** (`ProjectDetailView`) | 10 / 8 | 9 / 8 | 6 / 5 | 6 / 5 | **7/10** | `.insetGrouped` margins help, but 3-tab `Chats \| Files \| Settings` forces tab-switching instead of 2-pane Chats + Context; screen-level `.confirmationDialog`. |
| **AI Providers, MCP Servers, Projects List** (`ProvidersView`, `MCPServerListView`, `SidebarProjectsView`) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` adapts automatically; only screen-level `.confirmationDialog` popover anchoring needs cleanup. |
| **Onboarding & Soft Paywall** (`BYOKOnboardingView`) | 10 / 7 | 9 / 7 | 4 / 3 | 4 / 3 | **5/10** | `.fullScreenCover` + `.frame(maxWidth: .infinity)` stretches demo card & CTA button across wide screens; landscape phone scrolls tightly. |

### Key Sheets, Pickers & Modals

| Sheet / Modal | iPhone (P / L) | Duo Outer (P / L) | Duo Inner (P / L) | iPad (P / L) | Score | Main Gaps Today |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Settings & Sub-Screens** (`SettingsView`, Prompts, Memory, Developer, Backup/Restore) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` `Form` works well in modal sheets; add `.presentationSizing(.form)` and audit `.confirmationDialog` in Prompts/Developer. |
| **Editors & Chat Settings** (`ChatSettingsView`, `ProjectEditorView`, `ConnectionEditorView`, `MCPServerEditorView`) | 10 / 9 | 9 / 9 | 8 / 8 | 8 / 8 | **8/10** | `.insetGrouped` `Form` scales cleanly; add `.presentationSizing(.form)` and audit `.confirmationDialog` in `ConnectionEditorView`. |
| **Model & Reasoning Picker** (`TargetPickerView`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 6 | **7/10** | Works as modal sheet, but `.medium`/`.large` detents feel heavy on wide screens vs. a composer-anchored `.popover`. |
| **Prompts Picker** (`ChatPromptsPickerView`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 7 | **8/10** | `.insetGrouped` adapts cleanly; drop iPhone `.medium` detent on `.regular` in favor of `.presentationSizing(.form)`. |
| **Message Info & Chat Analytics** (`MessageInfoView`, `ConversationAnalyticsView`, Budget Sheet) | 10 / 8 | 9 / 8 | 7 / 6 | 7 / 6 | **7/10** | Hardcoded 2-col grids; `UsageAnalyticsBudgetEditorSheet` locks `.presentationDetents([.medium])` only (tight in landscape & wide sheets). |
| **Reasoning & Detail Sheets** (`ReasoningSheet`, tool/in-chat sheets) | 10 / 8 | 9 / 8 | 6 / 6 | 6 / 6 | **7/10** | Hardcoded `.presentationDetents([.medium, .large])`; long-form content should use `.presentationSizing(.page)` on `.regular`. |
| **Library Picker & Save Images** (`LibraryAttachmentPickerView`, `ResponseImageSaveSheet`) | 10 / 8 | 9 / 8 | 7 / 7 | 7 / 7 | **8/10** | Bounded inside modal sheet; `LibraryAttachmentPickerView` benefits from `.presentationSizing(.form)` or grid preview. |
| **Image Viewer, QuickLook & Share** (`LibraryImageViewerView`, `LibraryQuickLookView`, `ActivityShareSheet`) | 10 / 9 | 9 / 9 | 6 / 6 | 6 / 5 | **7/10** | Presented in default `.sheet` instead of full-page/full-screen; `ActivityShareSheet` lacks popover config (migrate to `ShareLink`). |

---

## 3. Screen Classification (Custom iPad Design vs. Automatic Responsive)

Not every screen needs a bespoke iPad layout. Standard `.insetGrouped` lists and forms already gain readable centered margins inside the detail pane or `.form` sheets.

| Screen / Surface | Proposed Strategy on `.regular` | Rationale |
| :--- | :--- | :--- |
| `AppRootView` + `ChatSidebarView` + `ChatView` + `NativeTranscriptView` + `ChatInputComposer` | **Custom iPad design** | Slide-out drawer + scrim feels un-native; full-width transcript & composer produce >1,000pt lines. |
| `UsageDashboardView` (+ `ConversationAnalyticsView`) | **Custom iPad design** | Single-column card stack + 2×2 KPI strip stretches cards too wide and forces excessive scrolling. |
| `LibraryView` | **Custom iPad design** | `.plain` full-width list leaves huge whitespace between filename and date; hides media previews. |
| `ProjectDetailView` | **Custom iPad design** | 3-tab `Chats \| Files \| Settings` forces tab switching when Chats + Context fit side-by-side. |
| `BYOKOnboardingView` | **Custom iPad design** | Full-width demo card and full-width CTA button stretch awkwardly inside `.fullScreenCover`. |
| Sheets, Pickers & Popovers (`TargetPickerView`, `ReasoningSheet`, `MessageInfoView`, `confirmationDialog`) | **Custom iPad presentation** | `.medium` detents and screen-level action sheets feel cramped or mis-anchored on iPad. |
| `ProvidersView`, `MCPServerListView`, `SidebarProjectsView`, `SettingsView`, editors | **Automatic responsive** | `.insetGrouped` `List`/`Form` automatically adds readable margins inside the detail pane or `.form` sheet. |
| `ChatListView` | **Minor style tweak** | Switch from `.listStyle(.plain)` to `.insetGrouped` (or cap row width) so rows don't stretch edge-to-edge. |

---

## 4. Proposed Screen Designs

### 4.1 App Shell, Docked Sidebar & Primary Chat

**Files:** [AppRootView.swift](../../BYOKchat/App/AppRootView.swift), [ChatSidebarView.swift](../../BYOKchat/Features/Chats/ChatSidebarView.swift), [ChatView+Content.swift](../../BYOKchat/Features/Chats/ChatView+Content.swift), [ExperimentalNativeTranscriptView.swift](../../BYOKchat/Features/Chats/ExperimentalNativeTranscriptView.swift), [ChatInputComposer.swift](../../BYOKchat/Features/Chats/ChatInputComposer.swift), [TranscriptCollectionViewController.swift](../../Packages/BYOKChatRenderer/Sources/BYOKChatRendererUIKit/TranscriptCollectionViewController.swift), [TranscriptCollectionViewLayout.swift](../../Packages/BYOKChatRenderer/Sources/BYOKChatRendererUIKit/TranscriptCollectionViewLayout.swift)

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
│                           │       │ readable column (maxContentWidth: 740pt).│       │
│ Recent                    │       │                                          │       │
│  ▶ iPad support plan      │       │ Full-width UICollectionView keeps the    │       │
│  • SwiftUI List tuning    │       │ scroll indicator at the trailing edge &  │       │
│  • Provider sync plan     │       │ allows touch-scroll from outer gutters.  │       │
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
```

- **Keep `AppRootView`'s existing state machine (do not rewrite into `NavigationSplitView`):** Branch on size class so `.compact` keeps the proven slide-out drawer + scrim while `.regular × .regular` docks `ChatSidebarView` side-by-side (`280–300pt`) with a `0.5pt` border and no scrim, preserving `selectedConversationID`, `activeScreen`, and `navigationPath` across Split View / Stage Manager resizes.
- **Collapse toggle:** Use `sidebar.left` (`[◧]`) on `.regular` wired to `⌘\`. Collapse automatically in narrow `.regular` portrait if detail width would drop below `~520pt`.
- **Native transcript centering (`BYOKChatRendererUIKit`):** Add `maxContentWidth: CGFloat?` (e.g., `740pt` on `.regular`) to `TranscriptCollectionViewController` / `TranscriptCollectionViewLayout` (mirroring `BYOKChatRendererAppKit`) so `UICollectionView` remains full-width (keeping scroll indicators at the screen edge and outer-margin scrolling intact) while `TranscriptLayoutEngine` measures blocks at `min(viewportWidth, maxContentWidth)` and cells center horizontally.
- **Composer alignment:** Cap and center `ChatInputComposer` to `maxWidth: 740pt` on `.regular` to align with the transcript column.

---

### 4.2 Analytics Dashboard (`UsageDashboardView` & `ConversationAnalyticsView`)

**Files:** [UsageDashboardView.swift](../../BYOKchat/Features/Chats/UsageDashboardView.swift), [UsageAnalyticsComponents.swift](../../BYOKchat/Features/Chats/UsageAnalyticsComponents.swift), [ConversationAnalyticsView.swift](../../BYOKchat/Features/Chats/ConversationAnalyticsView.swift)

```text
  iPad (.regular — inside detail pane, maxWidth: 1000pt)
┌───────────────────────────────────────────────────────────┐
│ [◧]                     Analytics                         │
├───────────────────────────────────────────────────────────┤
│ [ Today | 7D | 30D | All ]          Updated just now      │
├─────────────┬─────────────┬─────────────┬─────────────────┤
│ Spend       │ Tokens      │ Requests    │ Reliability     │
│ $12.40      │ 1.8M        │ 148         │ 99.3%           │
│ 25% budget  │ 1.2M·600K   │ 24 chats    │ 420ms · 68 t/s  │
├─────────────┴─────────────┴─────────────┴─────────────────┤
│ Activity                            [Spend|Tokens|Reqs]   │
│   ▂ ▄ ▆ █ ▅ ▃ ▆ █ ▇ ▄ ▂ ▅ ▇ █ ▆ ▄ ▃ ▅ ▆ ▄ ▂ ▃ ▅ ▆ ▄       │
├─────────────────────────────┬─────────────────────────────┤
│ Model Share [Models|Provs]  │ Token Mix                   │
├─────────────────────────────┼─────────────────────────────┤
│ Performance & Reliability   │ Top Chats                   │
├─────────────────────────────┼─────────────────────────────┤
│ Monthly Budget    [Edit]    │ Local Analytics     [Clear] │
└─────────────────────────────┴─────────────────────────────┘
```

- Switch hero KPI grid from 2 columns to **4 columns** when container width `>= 640pt`.
- Keep the activity time-series chart spanning the full container (`maxWidth: 1000pt`).
- Pair complementary cards in a 2-column `LazyVGrid` (`>= 680pt`), falling back to 1 column in narrow Split View.
- Apply the same 4-col hero + 2-col card layout to `ConversationAnalyticsView` inside a `.page`-sized sheet.

---

### 4.3 Library (`LibraryView`)

**Files:** [LibraryView.swift](../../BYOKchat/Features/Library/LibraryView.swift), [LibraryThumbnailView.swift](../../BYOKchat/Features/Library/LibraryThumbnailView.swift), [LibraryImageViewerView.swift](../../BYOKchat/Features/Library/LibraryImageViewerView.swift)

- **Visual card grid on `.regular`:** Replace the stretched `.plain` list with an adaptive `LazyVGrid` (`GridItem(.adaptive(minimum: 180, maximum: 220), spacing: 14)`) under existing date headers, with an optional grid/list (`[⊞|≡]`) toggle.
- **Inline filter strip:** Surface `KindFilter` (`All | Images | Files`) and `SourceFilter` inline beside the storage summary instead of hiding both behind a toolbar menu.
- **Select mode & previews:** Overlay a top-trailing checkmark badge on cards in Select mode; present `LibraryImageViewerView` via `.fullScreenCover` or `.presentationSizing(.page)`.
- **Share sheet fix:** Replace `ActivityShareSheet` (`UIActivityViewController` wrapper without `popoverPresentationController`) with SwiftUI `ShareLink`.

---

### 4.4 Project Detail Workspace (`ProjectDetailView`)

**Files:** [ProjectViews.swift](../../BYOKchat/Features/Chats/ProjectViews.swift)

- When available width `>= 680pt`, replace the 3-tab `Chats | Files | Settings` segmented control with a 2-column layout: **~62% project conversations list** on the left + **`300–340pt` scrollable Project Context inspector rail** on the right (Defaults, Instructions, Reference Files, Prompt Presets).
- Automatically fall back to the 3-tab segmented control whenever detail width drops below `680pt` (e.g., portrait with docked sidebar or 50/50 Split View).

---

### 4.5 Onboarding & Soft Paywall (`BYOKOnboardingView`)

**Files:** [BYOKOnboardingView.swift](../../BYOKchat/App/BYOKOnboardingView.swift), [BYOKOnboardingDemos.swift](../../BYOKchat/App/BYOKOnboardingDemos.swift)

- Cap interactive demo cards to `420–480pt` wide (never `.frame(maxWidth: .infinity)`).
- On landscape iPads (`width >= 840pt`), use a centered split stage (`maxWidth: 880pt`) with the demo card on the left and copy + `Continue` button (`maxWidth: 320–340pt`) on the right.
- Keep `ProPaywallView` centered within `maxWidth: 540–620pt`.

---

### 4.6 Sheets, Popovers & Confirmation Dialogs

**Files:** [TargetPickerView.swift](../../BYOKchat/Features/Chats/TargetPickerView.swift), [ReasoningSheet.swift](../../BYOKchat/Features/Chats/ReasoningSheet.swift), [MessageInfoView.swift](../../BYOKchat/Features/Chats/MessageInfoView.swift), [ChatPromptsPickerView.swift](../../BYOKchat/Features/Chats/ChatPromptsPickerView.swift), [ChatView.swift](../../BYOKchat/Features/Chats/ChatView.swift)

- **Conditional detents & iOS 26 sizing:** Apply `.presentationDetents([.medium, .large])` only in `.compact`. On `.regular`, use `.presentationSizing(.form)` (~540pt) for Settings, Chat Settings, Message Info, Prompts Picker, Budget Editor, and editors; use `.presentationSizing(.page)` for `ReasoningSheet`, `ConversationAnalyticsView`, and media previews.
- **Anchored popovers:** Present `TargetPickerView` as a `.popover` anchored to the composer's model pill on `.regular`.
- **Audit all ~17 `.confirmationDialog` call sites:** Screen/list-level `.confirmationDialog` modifiers (`ChatSidebarView`, `LibraryView`, `ProjectViews`, `ConnectionsView`, `ConnectionEditorView`, `MCPSettingsViews`, `SidebarDestinationViews`, `ChatListView`, `UsageDashboardView`, `PromptsSettingsView`, `DeveloperSettingsSection`, `TelemetryDiagnosticsView`, `AppStartupView`) render as popovers on iPad and can detach/misalign; anchor them to specific trigger buttons or convert destructive prompts without a stable anchor to `.alert`.

---

## 5. Phased Implementation Plan

Because **iPhone Duo's inner display** (`~7.6"`, `.regular × .regular`) shares ~85–90% of iPad's adaptive layout requirements while still shipping under `TARGETED_DEVICE_FAMILY: "1"`, the rollout can de-risk wide layouts incrementally before flipping the universal iPad flag.

### Phase 1 — Popover/Sheet Correctness & Core Wide Shell (Duo-Ready Foundation)
1. **Fix `.regular` popover & modal bugs:**
   - Audit and anchor/convert screen-level `.confirmationDialog` modifiers across `BYOKchat/`.
   - Replace `ActivityShareSheet` in `LibraryView.swift` with `ShareLink`.
   - Gate `.presentationDetents([.medium, ...])` to `.compact` (fixing `UsageAnalyticsBudgetEditorSheet`, `ChatPromptsPickerView`, `ReasoningSheet`, `TargetPickerView`).
2. **Docked collapsible sidebar + centered 740pt chat column:**
   - Adapt `AppRootView` to dock `ChatSidebarView` (`280–300pt`) in `.regular × .regular` with `sidebar.left` toggle and seamless `.compact` fallback.
   - Add `maxContentWidth` support to `BYOKChatRendererUIKit` (`TranscriptCollectionViewController` / `TranscriptCollectionViewLayout`) and pass `740pt` on `.regular`.
   - Cap and center `ChatInputComposer` to `740pt` on `.regular`.
3. **High-visibility layout wins:**
   - Constrain `BYOKOnboardingView` demo cards (`460–480pt`) and CTA button (`320–340pt`).
   - Switch `ChatListView` to `.insetGrouped` (or capped row width) and update `UsageDashboardView` hero KPIs to 4 columns.

### Phase 2 — Custom Wide-Screen Upgrades (One Screen per PR)
1. `UsageDashboardView` + `ConversationAnalyticsView` 2-column bento card grid (`maxWidth: 1000pt`).
2. `LibraryView` adaptive visual card grid (`180–220pt`) + inline Kind/Source filter strip + full-page image viewer.
3. `ProjectDetailView` 2-pane Chats + Project Context inspector rail (`width >= 680pt`).
4. `TargetPickerView` composer-anchored `.popover` + `.presentationSizing(.form)` / `.page` polish across modals.
5. `BYOKOnboardingView` landscape split stage (`width >= 840pt`).

### Phase 3 — iPad Universal Enablement (`TARGETED_DEVICE_FAMILY: "1,2"`)
1. **Enable universal target in [project.yml](../../project.yml):** Change `TARGETED_DEVICE_FAMILY: "1"` → `"1,2"` and support all 4 iPad orientations (including Portrait Upside Down for Split View / Stage Manager compliance).
2. **11" / 13" canvas & live multitasking verification:** Verify outer gutters up to `1366pt`, continuous Stage Manager / Split View width resizing across breakpoints (`680pt` / `640pt` / `520pt`), and live `.regular` ↔ `.compact` transitions.
3. **Hardware keyboard support:** Add baseline Magic Keyboard shortcuts (`⌘N` new chat, `⌘F` find, `⌘,` settings, `⌘\` toggle sidebar) and verify Return vs. Shift+Return composer ergonomics.
4. **App Store Connect iPad screenshots:** Extend [BYOKScreenshotStudioView.swift](../../BYOKchat/Features/ScreenshotStudio/BYOKScreenshotStudioView.swift), `BYOKchatScreenshots`, and [.github/workflows/screenshots.yml](../../.github/workflows/screenshots.yml) for required iPad device sizes.

### Phase 4 — Deep iPad-Native Extras (Optional v2)
- Multi-window (`WindowGroup`) scene isolation
- Cross-app drag-and-drop for files/images/text into the composer and Library
- Expanded hardware keyboard navigation (conversation list arrows, `⌘K` quick switcher)

---

## 6. Open Decisions

1. **v1 launch scope:** Ship Phase 1 + Phase 2 + Phase 3 together as the first universal iPad release, or ship Phase 1 + Phase 3 first (keeping `ProjectDetailView` tabbed and `LibraryView` as a constrained list until v1.1)?
2. **iPad portrait sidebar default:** Start with the sidebar collapsed in iPad Portrait (maximizing chat width) and docked open in iPad Landscape, or persist the user's last manual toggle state per orientation?
3. **Multi-window (`UIApplicationSupportsMultipleScenes`):** Keep single-window for v1 iPad (matching iPhone state assumptions in `AppModel`) and defer multi-window to v2?
