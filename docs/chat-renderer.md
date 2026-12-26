# Chat Renderer

Official documentation for BYOKchat's production block-virtualized native chat renderer across **iOS (`BYOKchat`)**, **macOS (`BYOKmac`)**, and **macOS Quick Chat**, backed by the shared local Swift package [Packages/BYOKChatRenderer](../Packages/BYOKChatRenderer/Package.swift).

> **Related:** [Reasoning & Tool-Call Timeline Design](./reasoning-timeline-design.md)

---

## 1. Overview & Architecture

BYOKchat uses a single shared native rendering engine (`BYOKChatRenderer`) with thin platform hosts—replacing the earlier SwiftUI `List` / `MarkdownUI` / `LaTeXSwiftUI` renderers across all surfaces:

1. **Block-level virtualization:** Messages are flattened into individual blocks (`TranscriptBlock`) rather than rendering one whole message per row, keeping very long responses fast and responsive.
2. **Off-main layout, on-main paint:** Markdown parsing, syntax highlighting, LaTeX math rendering, CoreText line shaping, table metrics, and exact `CGRect` / height snapshots run on background Swift concurrency actors. Scrolling performs `O(1)` / `O(log N)` height lookups, cell reuse, and CoreGraphics/CoreText drawing.
3. **Native platform hosts:**
   - **iOS (`BYOKChatRendererUIKit`):** UIKit `UICollectionView` with a custom `TranscriptCollectionViewLayout` bridged to SwiftUI (`NativeTranscriptView` in [ExperimentalNativeTranscriptView.swift](../BYOKchat/Features/Chats/ExperimentalNativeTranscriptView.swift), mounted from [ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift)).
   - **macOS (`BYOKChatRendererAppKit`):** AppKit `NSScrollView` + single-column `NSTableView` (`usesAutomaticRowHeights = false`) bridged to SwiftUI (`MacNativeTranscriptView` in [MacExperimentalNativeRenderer.swift](../BYOKmac/App/MacExperimentalNativeRenderer.swift), mounted from [MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift) and [MacQuickChatView.swift](../BYOKmac/App/MacQuickChatView.swift)).

### Locked Design Invariants
- **Reasoning & tool-call timeline:** Preserves all layout, visual, and interaction invariants in [reasoning-timeline-design.md](./reasoning-timeline-design.md).
- **Floating scroll-to-bottom button (`↓`):** Centered floating placement is unchanged; the renderer reports bottom-proximity and scroll state to drive it.
- **iOS `ChatView` chrome:** The chat composer and top-right toolbar remain always visible; the renderer owns only the scrollable transcript surface.

---

## 2. Package Structure & Dependencies

[Packages/BYOKChatRenderer](../Packages/BYOKChatRenderer/Package.swift) (`swift-tools-version: 6.2`, Swift 6 strict concurrency, iOS 26 / macOS 15) is **decoupled from `BYOKchatProviderCore`, `AppFoundation`, and `MacAppFoundation`**. App bridges map `ChatMessage` and app theme values into pure `Sendable` DTOs (`TranscriptInputMessage`, `TranscriptTheme`).

```text
Packages/BYOKChatRenderer/
├── Package.swift
├── Sources/
│   ├── BYOKChatRendererCore/          # Foundation + CoreText + CoreGraphics (zero UIKit/AppKit)
│   │   ├── Model/                     # TranscriptBlock, TranscriptFlattener, TranscriptInputMessage, TranscriptTheme, ContentHasher
│   │   ├── Parsing/                   # BlockMarkdownParser, StreamingTailStabilizer, HighlightProvider, DiagramProvider, ImageRendererProvider, ArtifactPreviewSupport
│   │   ├── Layout/                    # TranscriptLayoutEngine, BlockLayoutSnapshot, CoreTextLayouter, CoreTextSelectionGeometry, TableLayouter, FenwickHeightIndex, SendableCoreGraphics
│   │   ├── Math/                      # MathRendererProvider (SwaTex)
│   │   ├── Rendering/                 # CoreTextBlockDrawer, TableBlockDrawer, TimelineMotion
│   │   ├── Search/                    # TranscriptSearchEngine
│   │   └── Fixtures/                  # TranscriptStressFixture
│   ├── BYOKChatRendererUIKit/         # iOS host (#if canImport(UIKit))
│   │   ├── TranscriptCollectionViewController.swift
│   │   ├── TranscriptCollectionViewLayout.swift
│   │   ├── TranscriptSwiftUIBridge.swift
│   │   └── Cells/TranscriptBlockCells.swift
│   └── BYOKChatRendererAppKit/        # macOS host (#if canImport(AppKit))
│       ├── TranscriptTableViewController.swift
│       ├── MacPassthroughHorizontalScrollView.swift
│       ├── TranscriptSwiftUIBridge.swift
│       └── Cells/MacTranscriptBlockCellViews.swift
└── Tests/
    └── BYOKChatRendererCoreTests/     # Run via `swift test --package-path Packages/BYOKChatRenderer`
```

### Dependencies

| Library / Framework | Role | Notes |
| :--- | :--- | :--- |
| **`swiftlang/swift-markdown`** (`0.9.0`) | GFM Markdown AST (`cmark-gfm`) | Direct dependency of `BYOKChatRendererCore`; paired with lightweight passes for BYOK extensions (math, callouts, `<details>`, footnotes, citations). |
| **`PhraseHQ/SwaTex`** (`0.6.0`) | Pure-Swift LaTeX math (`SwaTex` + `SwaTexRender`) | Runs off-main via `MathRendererProvider` with CoreGraphics/CoreText (zero JSContext/MathJax). |
| **`HighlighterSwift`** (`4.0.0`) | Code syntax highlighting | Injected from app hosts behind `HighlightProvider` (off-main actor + LRU cache). |
| **`BeautifulMermaid`** (`1.0.4`) | Mermaid diagram rasterization | Injected from app hosts behind `DiagramProvider` with cached aspect ratios. |
| **Apple Frameworks** | Rendering & platform primitives | `CoreText`, `CoreGraphics`, `QuartzCore`, `ImageIO`, `WebKit` (lazy sandboxed HTML/SVG preview), `UIKit` / `AppKit`, `SafariServices`. |

---

## 3. Data Model & Supported Block Kinds

`TranscriptFlattener` ([TranscriptFlattener.swift](../Packages/BYOKChatRenderer/Sources/BYOKChatRendererCore/Model/TranscriptFlattener.swift)) flattens `[TranscriptInputMessage]` into `[TranscriptBlock]`, chunking long prose at natural Markdown boundaries and hashing each block into `contentHash` for `O(1)` layout cache lookups.

All 16 `BlockKind` cases in [TranscriptBlock.swift](../Packages/BYOKChatRenderer/Sources/BYOKChatRendererCore/Model/TranscriptBlock.swift):

| Category | `BlockKind` Cases | Capabilities |
| :--- | :--- | :--- |
| **Prose & GFM** | `prose`, `callout`, `details`, `footnotes` | Headings, lists, task lists, blockquotes, rules, inline code pills, inline LaTeX (`CTRunDelegate`), inline citation pills (`[1]`), GFM alerts (`NOTE`/`TIP`/`IMPORTANT`/`WARNING`/`CAUTION`), collapsible `<details><summary>`, and clickable footnotes. |
| **Code & Artifacts** | `codeBlock` | Off-main syntax highlighting, theme-matched palette, optional line-number gutter, soft-wrap toggle, long-block collapse, full-screen sheet, Copy/Share, and lazy sandboxed `WKWebView` live preview for HTML/SVG artifacts (`ArtifactPreviewSupport` with strict no-network CSP). |
| **Tables** | `table` | Off-main `TableLayouter` + `TableBlockDrawer` canvas with horizontal scroll, column alignments, alternating themed rows, >12-row collapse, full-screen view, inline math in cells, and Copy as Markdown / TSV. |
| **Math & Diagrams** | `displayMath`, `mermaidDiagram` | Off-main `SwaTex` display math with horizontal scroll & copy-LaTeX; off-main `BeautifulMermaid` diagrams with cached aspect ratios, source toggle, PNG export, and full-screen zoom. |
| **Reasoning & Tools** | `activityTimeline` | Reasoning, web search, built-in tools, and MCP tool calls rendered per [reasoning-timeline-design.md](./reasoning-timeline-design.md) with a single `1pt` connecting rail, long-run folding, live timer, and expand/collapse animations. |
| **Media & Attachments** | `inlineImage`, `attachmentStrip` | Off-main `ImageIO` (`CGImageSource`) downsampling + geometry cache, full-screen preview, Copy Image, Save to Library, and horizontal attachment strips with QuickLook/image preview. |
| **Interactive Cards** | `interactiveCard` | Isolated SwiftUI-hosted cell (`UIHostingController` on iOS, `NSHostingView` on macOS) with reactive height measurement for interactive MCP approval and elicitation forms. |
| **Conversation Chrome** | `userBubble`, `messageError`, `statusNotice`, `messageActions` | User bubbles (>12-line / 900-char collapse + off-main URL detection), error/interrupted banners with Retry, status notices (e.g. omitted context), and recycled message action bars (Copy, Retry, Edit, Sources, Message Info). |

Per-block interactive toggles (`isExpanded`, `isSoftWrapped`, `showLineNumbers`, `isShowingSource`, `isShowingPreview`, `expandedStepIDs`, `isShowingAllTimelineSteps`) are stored in `BlockDisplayState`, keyed by `TranscriptBlock.ID` and hashed into `LayoutKey.expandedStateHash`.

---

## 4. Layout, Streaming & Platform Host Behavior

### Off-Main Layout & Height Indexing
- **`TranscriptLayoutEngine` ([TranscriptLayoutEngine.swift](../Packages/BYOKChatRenderer/Sources/BYOKChatRendererCore/Layout/TranscriptLayoutEngine.swift)):** Background actor with an LRU cache of immutable `BlockLayoutSnapshot`s keyed by `(contentHash, kindTag, containerWidth, fontScalePermille, themeRevision, expandedStateHash)`.
- **Viewport-first scheduling:** Measures visible viewport + buffer first (Tier 1), prefetches surrounding screens on a bounded background pool (Tier 2), and uses fast heuristic height estimates for distant off-screen blocks (Tier 3) with anchor-preserving `contentOffset` adjustments when above-viewport blocks refine height.
- **`FenwickHeightIndex` ([FenwickHeightIndex.swift](../Packages/BYOKChatRenderer/Sources/BYOKChatRendererCore/Layout/FenwickHeightIndex.swift)):** Binary Indexed Tree providing `O(log N)` single-block height updates, `O(log N)` y-offset lookups, and `O(log N)` visible-range binary search.

### Streaming & Scroll Anchoring
- **Prefix freezing (`StreamingTailStabilizer`):** Completed Markdown blocks freeze as immutable `TranscriptBlock`s; only the active streaming tail re-parses and re-measures on a coalesced cadence, with speculative inline delimiter stabilization to prevent raw Markdown/LaTeX flicker.
- **Bottom pinning & navigation:** Both hosts maintain explicit bottom-pinning during streaming, preserve reading anchor across window resizes / font zoom (`⌘+`/`⌘-`/`⌘0` on macOS, Dynamic Type on iOS), and support direct `O(log N)` scroll-to-message navigation (`initialScrollMessageID` on iOS, `navigationTarget` on macOS).
- **Horizontal scroll passthrough:** Code blocks, tables, and wide display math scroll horizontally inside dedicated native scroll views (`MacPassthroughHorizontalScrollView` on macOS avoids vertical trackpad scroll traps).

### Search, Selection & Accessibility
- **In-conversation find (`TranscriptSearchEngine`):** Indexes plain text off-main, paints active/inactive CoreText highlight rects at draw time (without invalidating layout caches), and jumps directly to matches (`⌘F` / `⌘G` / `⇧⌘G` on macOS, find bar on iOS), auto-expanding collapsed blocks as needed.
- **Text selection:**
  - **iOS:** Lazy native per-block `UITextView` overlay for prose/code selection handles, loupe, and edit menu with zero passive scroll cost.
  - **macOS:** Direct CoreText per-block selection (`CoreTextSelectionGeometry`) across prose, callouts, `<details>`, footnotes, user bubbles, code blocks, and table cells (click/double-click/triple-click/drag, `⌘C`/`⌘A`, context menus).
- **Accessibility & internationalization:** Explicit `UIAccessibilityElement` / `NSAccessibilityElement` support across all block cells, plus CoreText `.natural` writing direction, RTL run/blockquote geometry, bidi selection rects, and composed-grapheme emoji handling.

---

## 5. Known Limitations & Deferred Enhancements

The following enhancements are intentionally not implemented today:

| ID | Area | Current State |
| :--- | :--- | :--- |
| **N1** | **Cross-Block Text Selection + Copy as Markdown (macOS)** | Per-block CoreText selection is supported across all text blocks; single-drag selection spanning multiple blocks is deferred. |
| **N2** | **Rich File Attachment Cards** | Basic attachment strips with QuickLook/preview are supported; upgraded progress/metadata file cards are deferred. |
| **N3** | **Native Audio Player & Audio Generation Card** | Not implemented. |
| **N4** | **Native Video Player Card** | Not implemented. |
| **N5** | **Image Generation Card** | Standard inline/attached image cells are supported; dedicated progressive generation shimmer cards are deferred. |
| **N6** | **Background `CGImage` Tile Baking** | Deferred unless Instruments traces show `CTFrameDraw` / table drawing exceeding the 120Hz frame budget. |
| **N7** | **Response Branching Switcher (`< 1 / 3 >`)** | Deferred (no in-place message tree branching in `ConversationStore`). |
| **M1** | **Animated GIF / WebP & Remote SVG URLs** | `ImageIO` renders frame 0 for animated images and does not rasterize remote `image/svg+xml` URLs (fenced SVG code blocks render live via `WKWebView` preview). |

---

## 6. Test Suites

Headless unit tests live in [Packages/BYOKChatRenderer/Tests/BYOKChatRendererCoreTests/](../Packages/BYOKChatRenderer/Tests/BYOKChatRendererCoreTests) and run in CI via `swift test --package-path Packages/BYOKChatRenderer`:

- `FenwickHeightIndexTests.swift` — `O(log N)` height updates, prefix sums, and visible-range queries
- `TranscriptFlattenerTests.swift` — block flattening, prose chunking, streaming stability, and content hashing
- `CoreTextLayouterTests.swift` — CoreText measurement, width re-wrapping, cache hits, and anchor deltas
- `MathRendererProviderTests.swift` — `SwaTex` inline/display math and malformed-TeX fallback
- `Slice1AExtensionsTests.swift` — GFM callouts, `<details>`, footnotes, and Markdown extensions
- `Slice1BTimelineAndCitationsTests.swift` — reasoning/tool timeline geometry, folding, and citations
- `Slice1CMermaidAndSelectionTests.swift` — Mermaid diagrams and CoreText selection geometry
- `Slice1FImagesAndAttachmentsTests.swift` — inline images and attachment strips
- `Slice1GArtifactsMCPAndAccessibilityTests.swift` — HTML/SVG artifact CSP/preview, MCP cards, VoiceOver, and RTL/emoji handling
- `Phase2SearchAndNavigationTests.swift` — in-conversation search, match highlights, and jump-to-message
- `StressFixtureTests.swift` — 200-message stress fixture flattening and Tier 1 viewport layout
