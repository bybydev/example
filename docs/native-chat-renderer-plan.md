# Native Block-Virtualized Chat Renderer Implementation Plan (iOS & macOS)

> **Status:** Production Native Renderer Only on iOS (`BYOKchat`), macOS (`BYOKmac`), and macOS Quick Chat — legacy SwiftUI transcript renderers, `MarkdownUI`, and `LaTeXSwiftUI` removed. Phases 0–2 Parity Complete (`#1`–`#23` verified).
> **Scope:** Shared local Swift package (`Packages/BYOKChatRenderer`) + thin native hosts for iOS (`BYOKchat` / UIKit `UICollectionView`) and macOS (`BYOKmac` / AppKit `NSTableView`).
> **Related:**
> - [Chat Renderer Feature Assessment](./chat-renderer.md)
> - [macOS Chat Renderer Performance Review](./mac-chat-renderer-performance.md)
> - [Reasoning & Tool-Call Timeline Design](./reasoning-timeline-design.md)

---

## Remaining Features Deferred for Future

All legacy-renderer parity features (`#1`–`#23`) are complete and live in production on iOS and macOS (including Quick Chat). The following post-parity enhancements are intentionally deferred:

| ID | Feature | Target Scope | Status | Notes |
| :--- | :--- | :--- | :---: | :--- |
| **N1** | **Cross-Block Text Selection + Copy as Markdown** | macOS *(iOS keeps per-block native selection)* | Deferred | Per-block CoreText selection (`#21`) is complete across prose, callouts, `<details>`, footnotes, bubbles, code, and table cells. Seamless drag-selection spanning multiple blocks + `Copy as Markdown` is deferred. |
| **N2** | **Rich File Attachment Cards** | Core / iOS / macOS | Deferred | Upgraded reusable file cards with QuickLook previews, metadata, file-type icons, and upload/download progress. |
| **N3** | **Native Audio Player & Audio Generation Card** | Core / iOS / macOS | Deferred | `AVPlayer` + CoreGraphics waveform scrubber, single-active-playback coordinator, and generation shimmer state. |
| **N4** | **Native Video Player Card** | Core / iOS / macOS | Deferred | Pooled `AVPlayerLayer` with poster aspect ratio, auto-pause on scroll-off, and `AVKit` fullscreen playback. |
| **N5** | **Image Generation Card** | Core / iOS / macOS | Deferred | Progressive preview, aspect-ratio lock, and generation shimmer state on top of the pooled inline image cell. |
| **N6** | **Optional Background `CGImage` Tile Baking** | Core / iOS / macOS | Deferred | Bounded LRU `CGImage` texture cache (`layer.contents`) for heavy static blocks; only revisit if Instruments traces show `CTFrameDraw` / table drawing exceeding the 120Hz frame budget. |
| **N7** | **Response Branching Switcher (`< 1 / 3 >`)** | Core / iOS / macOS | Deferred | Compact branch switcher control inside `messageActions` once `ConversationStore` supports branched responses. |
| **M1** | **Animated GIF / WebP & Remote SVG Image URLs** | iOS / macOS | Deferred | `ImageIO` currently renders frame 0 for animated images and does not rasterize remote `image/svg+xml` URLs (fenced SVG artifacts already render live via `WKWebView`). |

---

## 1. Executive Summary & Goals

BYOKchat currently maintains two separate SwiftUI `List`-based chat renderers—one in `BYOKchat/Features/Chats/` (iOS) and one in `BYOKmac/App/` (macOS). Both render **one entire `ChatMessage` per `List` row**, rely on `MarkdownUI` / `LaTeXSwiftUI` / nested hosting views during scroll rematerialization, and duplicate parsing, caching, and block presentation across platforms.

This plan proposes a **feature-flagged experimental native chat renderer** built around three core principles:

1. **Share the hard 80% once:** Put parsing, block flattening, background layout/height calculation, CoreText shaping, table metrics, and layout/tile caches in a single cross-platform package (`BYOKChatRendererCore`).
2. **Compute off-main, paint on-main:** All Markdown parsing, syntax highlighting, CoreText line breaking, table sizing, and exact `CGRect` / height computation happen on background Swift concurrency actors. During scrolling, the main thread only performs O(1) height lookups, cell reuse, and drawing.
3. **True native host per platform:**
   - **iOS (`BYOKchat`):** UIKit `UICollectionView` with a custom `UICollectionViewLayout` backed by precomputed block frames.
   - **macOS (`BYOKmac`):** AppKit `NSTableView` (`usesAutomaticRowHeights = false`) inside `NSScrollView`—because `BYOKmac` is native AppKit (macOS 15+), not Mac Catalyst, so `UICollectionView` does not exist on macOS.

### Target Outcomes
- **Silky 120Hz ProMotion scrolling** on conversations with 500–2,000+ messages and dense rich blocks (code, tables, math, diagrams, media).
- **Zero scroll jumps** on cold open, scroll-up pagination, expand/collapse, and jump-to-message.
- **Jitter-free streaming** with immutable prefix blocks and coalesced tail-only re-measurement.
- **Rich block extensibility** for current and roadmap features: Markdown (GFM alerts, footnotes, `<details>`), inline & display LaTeX, syntax-highlighted code, tables, Mermaid diagrams, locked reasoning/tool-call timeline, inline citations & sources, action bars, in-chat search (`⌘F`), file cards, audio player, video player, and image/audio generation cards.
- **Cross-block text selection** + Copy as Markdown (closing the #1 desktop ergonomics gap in [chat-renderer.md](./chat-renderer.md)).

### Locked Design Invariants (Must Not Change)
- **Reasoning & tool-call timeline:** Must preserve every layout, visual, and interaction invariant in [reasoning-timeline-design.md](./reasoning-timeline-design.md) (inline trailing chevron, 1-line collapsed items, nested `2pt` left guide lines, understated orange error/approval styling, unified live streaming line).
- **Floating scroll-to-bottom button (`↓`):** Centered floating placement remains unchanged; the new renderer simply exposes accurate scroll-offset / bottom-proximity state to drive it.
- **iOS `ChatView` chrome:** Chat composer and top-right toolbar remain unchanged and always visible; this renderer replaces only the scrollable transcript surface inside `ChatView` / `MacChatPaneView`.

---

## 2. Technical Research & Architectural Trade-Offs

### 2.1 Why Not `UICollectionView` on Both Platforms?
`BYOKmac` is a native AppKit target (`platform: macOS`, `deploymentTarget: "15.0"`, using `MacAppFoundation`, `NSPanel` Quick Chat, menu bar controller, global hotkeys). UIKit does not run on native macOS without migrating to Mac Catalyst—which would sacrifice AppKit ergonomics and require rewriting the Mac shell.

Using a shared CoreText/CoreGraphics layout core + thin `UICollectionView` (iOS) and `NSTableView` (macOS) hosts preserves 100% native platform feel while sharing almost all complex layout logic.

> **Why `NSTableView` over `NSCollectionView` on macOS?**
> Single-column `NSTableView` with `usesAutomaticRowHeights = false` and O(1) `tableView(_:heightOfRow:)` has far more predictable scroll anchoring, live window-resize behavior, and lower memory/layout overhead than AppKit's `NSCollectionView`.

### 2.2 CoreText vs. TextKit 2 for Background Sizing & Rendering

| Dimension | CoreText (`CTFramesetter` / `CTFrame`) | TextKit 2 (`NSTextLayoutManager`) |
| :--- | :--- | :--- |
| **Background thread safety** | Fully thread-safe; ideal for parallel actor pools measuring hundreds of blocks off-main. | Attached `UITextView`/`NSTextView` layout managers are main-thread bound; standalone off-main instances have higher overhead and known edge-case bugs with dynamic attachments. |
| **Cross-platform parity** | Identical C API on iOS 26 and macOS 15. | Subtle behavioral differences between UIKit and AppKit text views. |
| **Inline math & citation chips** | Exact baseline alignment via `CTRunDelegate` + custom draw rects (fixes mixing inline LaTeX with bold/links in one paragraph). | `NSTextAttachmentViewProvider` has scroll-stability quirks when many dynamic attachments enter/exit the viewport. |
| **Main-thread scroll cost** | Near-zero (`CTFrameDraw` or background-baked `CGImage` tiles). | Higher if mounting/tearing down many `UITextView`/`NSTextView` cells per second. |
| **Selection, Writing Tools & VoiceOver** | Requires custom selection controller (or lazy text-view overlay) + explicit accessibility elements. | Built-in on live `UITextView`/`NSTextView`. |

**Decision:** Use **CoreText** for all background measurement, line layout, and passive scroll rendering. Pair it with **either**:
- **Unified CoreText selection controller** (recommended for Phase 2—enables true cross-block drag selection across prose, code, and tables on macOS and iOS), **or**
- **Lazy TextKit 2 `UITextView`/`NSTextView` promotion** on single-block tap/drag (faster to build for Phase 1 if you want native selection handles immediately before cross-block selection).

### 2.3 PinLayout vs. Precomputed Frame Layout
- **Recommendation: Do not add PinLayout.**
- **Why:**
  1. PinLayout is a `@MainActor` `UIView`/`NSView` layout DSL that mutates view frames inside `layoutSubviews()`. It cannot run on a background actor without instantiating views.
  2. Once `BYOKChatRendererCore` computes a pure-value `BlockLayoutSnapshot` containing exact `CGRect`s (`CGFloat` arithmetic + CoreText bounds), applying those frames in `layoutSubviews()` / `layout()` is a flat list of `subview.frame = layout.xyzFrame` assignments—faster than PinLayout, zero external dependency, 100% Swift 6 `Sendable`, and shared across iOS and macOS.
  3. If a small stack/padding helper is wanted for chrome rows (headers, action bars, file cards), ~150 lines of pure `Sendable` geometry helpers inside `BYOKChatRendererCore` is simpler and safer under Swift 6 strict concurrency.

### 2.4 Optional Acceleration Layer: Background `CGImage` Tile Baking
For heavy, immutable completed blocks (dense syntax-highlighted code, multi-column tables, complex math + prose), rendering into a Retina `CGImage` on a background queue and assigning `layer.contents = cgImage` during scroll drops main-thread draw cost to GPU compositing (~1–3% CPU at 120Hz).
- Keep this as an **optional optimization** behind a bounded LRU byte cache (e.g., 48 MB iOS / 96 MB macOS), applied selectively to expensive block types if Phase 0 Instruments profiling shows `CTFrameDraw` or table drawing still taking >2 ms/frame.

---

## 3. Package & Module Structure

Create a **local Swift package inside this repository** at `Packages/BYOKChatRenderer/`:

```text
Packages/BYOKChatRenderer/
├── Package.swift                       # swift-tools-version: 6.2, iOS 26 / macOS 15
├── Sources/
│   ├── BYOKChatRendererCore/           # Pure Foundation + CoreText + CoreGraphics (zero UIKit/AppKit)
│   │   ├── Model/
│   │   │   ├── TranscriptBlock.swift           # Flat block enum + stable IDs + content hashes
│   │   │   ├── TranscriptFlattener.swift       # [ChatMessage] -> [TranscriptBlock]
│   │   │   ├── TranscriptTheme.swift           # Pure RGB/font/spacing Sendable theme snapshot
│   │   │   └── TranscriptInteraction.swift     # Action callbacks (copy, retry, link, citation, media, expand)
│   │   ├── Parsing/
│   │   │   ├── BlockMarkdownParser.swift       # Block splitter + inline parser (GFM, alerts, footnotes, <details>, inline math, citations)
│   │   │   ├── StreamingTailStabilizer.swift   # Immutable prefix + incremental inline Markdown/math tail
│   │   │   └── HighlightProvider.swift         # Protocol hook so Highlighter/tree-sitter runs off-main via injection
│   │   ├── Layout/
│   │   │   ├── BlockLayoutSnapshot.swift       # Immutable Sendable layout (height, CGRects, CTFrames, hit rects)
│   │   │   ├── CoreTextLayouter.swift          # CTFramesetter, CTRunDelegate (math/citations), pill/quote rects
│   │   │   ├── TableLayouter.swift             # Column widths, cell CTFrames, grid coordinates
│   │   │   ├── TranscriptLayoutEngine.swift    # Background actor + LRU cache + viewport-first batching
│   │   │   └── FenwickHeightIndex.swift        # O(log N) prefix-sum y-offsets & binary search hit-test
│   │   ├── Search/
│   │   │   └── TranscriptSearchEngine.swift    # Off-main text search + CoreText highlight range rects
│   │   └── Rendering/
│   │       ├── CoreTextBlockDrawer.swift       # Shared CGContext painter (prose, inline code pills, quotes, rules, citations, search highlights)
│   │       ├── TableBlockDrawer.swift          # Shared CGContext table painter
│   │       └── TileBakeCache.swift             # Optional bounded LRU CGImage cache for static blocks
│   ├── BYOKChatRendererUIKit/          # iOS target only (#if canImport(UIKit))
│   │   ├── TranscriptCollectionViewController.swift
│   │   ├── TranscriptCollectionViewLayout.swift # Custom UICollectionViewLayout using FenwickHeightIndex
│   │   ├── TranscriptSwiftUIBridge.swift        # UIViewControllerRepresentable for ChatView
│   │   └── Cells/                               # Reusable UICollectionViewCells per block kind
│   └── BYOKChatRendererAppKit/         # macOS target only (#if canImport(AppKit))
│       ├── TranscriptTableViewController.swift  # NSScrollView + single-column NSTableView
│       ├── TranscriptSwiftUIBridge.swift        # NSViewControllerRepresentable for MacChatPaneView
│       └── Cells/                               # Pooled NSTableCellViews + horizontal passthrough scroll
└── Tests/
    └── BYOKChatRendererCoreTests/      # Fast headless tests runnable via `swift test --package-path`
```

### Why a Local Package Inside This Repo (vs. Root `Package.swift` or Separate Repo)
- **Keeps root [Package.swift](../Package.swift) lean:** `BYOKchatProviderCore` stays lightweight and fast in CI without pulling rendering dependencies.
- **Strict module boundaries:** `BYOKChatRendererCore` has zero dependency on `AppFoundation`, `MacAppFoundation`, UIKit, or AppKit, preventing cross-platform leakage.
- **Atomic iteration:** App targets and renderer evolve in lockstep commits while the API is still experimental. Once stable, `Packages/BYOKChatRenderer` can be extracted to its own repository cleanly.
- **XcodeGen integration:** Add a local `path: Packages/BYOKChatRenderer` package entry in [project.yml](../project.yml) (never edit `.xcodeproj` directly), linking `BYOKChatRendererCore` + `BYOKChatRendererUIKit` to `BYOKchat` and `BYOKChatRendererCore` + `BYOKChatRendererAppKit` to `BYOKmac`.

### Feature Gating (`#if DEBUG` Only, Default `false`)
- **Strict `#if DEBUG` wiring:** All integration points in `BYOKchat` (`ChatView`) and `BYOKmac` (`MacChatPaneView`) that instantiate or switch to the new renderer are wrapped in `#if DEBUG`. Release / App Store builds always use the existing production renderer with zero runtime risk and allow dead-code stripping (`DEAD_CODE_STRIPPING = YES`) to exclude unused experiment code paths. *(Note: because `BYOKChatRenderer` is linked in [project.yml](../project.yml), Release builds still compile the package and may bundle SPM resources such as `SwaTex` math fonts; verify Release `.app`/`.ipa` bundle size in `Full CI` before shipping an App Store release while experimental.)*
- **Developer Tools toggle (default `false`):** Add a persisted toggle (e.g., `@AppStorage("byokchat.dev.experimentalNativeRenderer.v1")`, **defaulting to `false`**) inside the existing `#if DEBUG` Developer Tools on both:
  - **iOS:** `BYOKDeveloperToolsView` ([DeveloperSettingsSection.swift](../BYOKchat/Features/Settings/DeveloperSettingsSection.swift))
  - **macOS:** `MacDeveloperTools` ([MacDeveloperToolsView.swift](../BYOKmac/App/MacDeveloperToolsView.swift))
- **Live switching:** When `#if DEBUG` and the toggle is `false` (default), both apps run the current production SwiftUI renderer untouched. Turning the toggle `true` switches the transcript surface to the experimental native renderer for side-by-side testing and Instruments profiling on the same conversations.

---

## 4. Data Model & Block Virtualization

### 4.1 Flattening Messages into Virtualized Blocks
Instead of 1 row per `ChatMessage`, `TranscriptFlattener` maps `[ChatMessage]` into a flat `[TranscriptBlock]` array:

```swift
public struct TranscriptBlock: Identifiable, Hashable, Sendable {
  public struct ID: Hashable, Sendable {
    public let messageID: UUID
    public let localKey: String   // e.g. "header", "timeline", "body-0", "code-2", "actions"
  }

  public let id: ID
  public let messageID: UUID
  public let role: BlockRole      // .user, .assistant, .system
  public let kind: BlockKind
  public let contentHash: UInt64  // Stable xxHash/FNV hash of payload for O(1) layout cache lookup
  public let isStreamingTail: Bool
}
```

### 4.2 Block Kinds (Current + Roadmap)

| Category | `BlockKind` Cases | Notes |
| :--- | :--- | :--- |
| **Conversation Chrome** | `userBubble`, `messageError`, `omittedContextBanner`, `messageActions`, `citationBar` | Compact, fixed or single-pass measured heights. |
| **Reasoning & Tools** | `activityTimelineHeader`, `activityTimelineItem` (or single `activityTimeline` block with animated height updates) | Strictly adheres to [reasoning-timeline-design.md](./reasoning-timeline-design.md). |
| **Prose & Rich Text** | `prose` (headings, paragraphs, lists, task lists, blockquotes, rules, inline code, inline math, inline citation badges, footnote refs), `callout` (GFM alerts), `details` (collapsible `<details>`), `footnotes` | Long prose sections are automatically chunked at natural block boundaries (e.g., every ~2,000–4,000 chars or per top-level Markdown block) so no single cell is ever 50,000pt tall. |
| **Structured Blocks** | `codeBlock`, `table`, `displayMath`, `mermaidDiagram` | Each has independent horizontal scroll where needed, zero nested hosting views. |
| **Attachments & Media** | `fileCards`, `imageGallery` (inline/attached/generated), `audioPlayer` (playback & audio generation), `videoPlayer`, `generationProgress` (image/audio generation status) | Fixed/known aspect-ratio heights prevent layout shift while assets load. |
| **Interactive Forms** | `mcpElicitationCard` | Rare; can host a lightweight SwiftUI form inside a dedicated cell without hurting scroll performance. |

---

## 5. Background Layout & Height Engine

### 5.1 Cache Key & `BlockLayoutSnapshot`
Every layout result is immutable and keyed by:

```swift
public struct LayoutKey: Hashable, Sendable {
  public let contentHash: UInt64
  public let kindTag: UInt8
  public let containerWidth: Int   // Quantized to 0.5pt or 1pt pixels
  public let fontScalePermille: Int
  public let themeRevision: UInt64
  public let expandedStateHash: UInt64
}
```

`BlockLayoutSnapshot` stores:
- `totalHeight: CGFloat` (exact height returned to `UICollectionViewLayout` / `NSTableView`)
- `contentInsets: EdgeInsets`
- Block-specific precomputed geometry:
  - **Prose:** `CTFrame` (or `[LineSlice]` with `CTLine` + `CGPoint` origins), inline code pill `CGRect`s, blockquote bar rects, thematic break rects, clickable link & citation hit-test rects, inline math glyph attachment placements, character-index mapping for selection/search.
  - **Code:** Pre-highlighted `NSAttributedString`, `CTFrame` (wrapped or unwrapped width), line-number gutter width, header bar height, horizontal content width.
  - **Table:** Column widths array, header + cell `CTFrame`s, exact row y-offsets, divider segments, total horizontal width.
  - **Media / Mermaid / Math:** Known or cached aspect-ratio `CGSize` + card chrome rects.

### 5.2 O(log N) Height & Offset Indexing (`FenwickHeightIndex`)
For a 2,000-message conversation flattened to ~8,000 blocks:
- Store block heights in a Fenwick tree (Binary Indexed Tree) or segmented prefix-sum array:
  - **Height update (e.g., streaming tail or expand/collapse):** `O(log N)` instead of recomputing 8,000 frames.
  - **Offset lookup (`y` for block `i`):** `O(log N)` (~13 integer ops for 8,000 blocks).
  - **Visible range query (`rect -> Range<Int>`):** `O(log N)` binary search — makes `layoutAttributesForElements(in:)` on iOS instantaneous even for 10,000+ blocks.

### 5.3 Viewport-First Layout Scheduling & Invalidation
When opening a long conversation, resizing a macOS window, changing Dynamic Type, or zooming (`⌘+`/`⌘-`):
1. **Tier 1 (Immediate / High Priority):** Measure blocks inside the **visible viewport + 1 screen above/below** first (anchored to the bottom on cold open, or anchored to the top-visible block + delta offset on resize).
2. **Tier 2 (Prefetch Window):** Measure ±3 screens around the viewport on a background actor pool (bounded concurrency, e.g., `min(4, activeProcessorCount)`).
3. **Tier 3 (Lazy / Estimated Fallback):** Off-screen distant blocks use a fast O(1) heuristic height estimate (`~bytes / charsPerLine * lineHeight` or cached aspect ratio) until they approach the prefetch window or are needed for scrollbar accuracy, then refine seamlessly with **anchor preservation** (adjusting `contentOffset.y` by `ΔH` for any block strictly above the viewport so visible content never shifts by a single pixel).

---

## 6. Platform Host Architectures

### 6.1 iOS Host (`BYOKChatRendererUIKit`)
- **Container:** `UICollectionView` backed by a custom **`TranscriptCollectionViewLayout: UICollectionViewLayout`** (NOT `UICollectionViewCompositionalLayout` with estimated self-sizing, which re-triggers Auto Layout passes during scroll).
- **Exact Frames:** `TranscriptCollectionViewLayout` reads y-offsets and heights directly from `FenwickHeightIndex` — `shouldInvalidateLayout(forBoundsChange:)` returns `false` during vertical scroll (only invalidates when width changes).
- **Diffing & Updates:**
  - Structural changes (new messages, expand/collapse) apply targeted updates without reloading visible unchanged cells.
  - **Streaming tail updates:** Mutate only the last block's height in `FenwickHeightIndex`, invalidate layout minimally, and update the visible tail cell in place without cell replacement or flicker.
  - **Expand/collapse (Reasoning Timeline / Details / Long Code):** Animate height delta cleanly via `performBatchUpdates` with synchronized cell subview frames—eliminating SwiftUI `List`'s `ΔH / 2` header jump.
- **Prefetching:** Wire `UICollectionViewDataSourcePrefetching` directly into `TranscriptLayoutEngine.prefetch(indices:)` and cancel out-of-range tasks on rapid fling.
- **Keyboard & Floating Composer Insets:** Set `collectionView.keyboardDismissMode = .interactive` and synchronize `contentInset.bottom` / `verticalScrollIndicatorInsets.bottom` with the floating `ChatInputComposer` height so the final message scrolls cleanly above the composer and the centered floating `↓` button stays properly positioned.
- **Horizontal Scroll Inside Blocks:** Code blocks, tables, and wide display math embed a lightweight `UIScrollView` whose horizontal pan gesture fails gracefully for vertical drags.

### 6.2 macOS Host (`BYOKChatRendererAppKit`)
- **Container:** `NSScrollView` + single-column `NSTableView` with `usesAutomaticRowHeights = false`, `selectionHighlightStyle = .none`, `intercellSpacing = .zero`, and `rowSizeStyle = .custom`.
- **Height Lookup:** `tableView(_:heightOfRow:)` returns `heightIndex.height(at: row)` in O(1).
- **Row Updates & Above-Viewport Anchor Preservation:**
  - Streaming tail calls `noteHeightOfRows(withIndexesChanged: IndexSet(integer: lastRow))` inside `NSAnimationContext.runAnimationGroup` with `duration = 0` and `allowsImplicitAnimation = false` + live view update on `view(atColumn: 0, row: lastRow, makeIfNecessary: false)`.
  - When Tier 2/3 refines the height of a row **strictly above** the visible viewport, adjust `clipView.bounds.origin.y += deltaH` atomically in the same main-thread turn as `noteHeightOfRows(withIndexesChanged:)` (with `duration = 0, allowsImplicitAnimation = false`) so visible content never shifts by a pixel.
  - Expand/collapse animates row height smoothly via `noteHeightOfRows(withIndexesChanged:)`.
- **Horizontal Passthrough:** Reuse the proven wheel-routing logic from [MacHorizontalPassthroughScrollView.swift](../BYOKmac/App/MacHorizontalPassthroughScrollView.swift) directly on pure AppKit `NSScrollView`s (with **zero** nested `NSHostingView`!).
- **Resize Anchoring:** Capture `(anchorBlockID, offsetWithinBlock)` before live window resize and restore after Tier 1 re-layout so the reading position stays rock-solid while dragging the window edge.
- **Shared Cache Across `retainedConversations`:** Because `MacChatPaneView` keeps multiple `retainedConversations` mounted in a `ZStack`, share a single bounded `TranscriptLayoutEngine` / cache across retained instances and cancel/pause background Tier 2 prefetch tasks immediately when `isActive == false`.

---

## 7. Rich Content Rendering Specifications

### 7.1 Markdown, Inline Math, Citations & GFM Extensions
- **Parser:** `swiftlang/swift-markdown` (`cmark-gfm`) for spec-compliant GFM block & inline parsing, paired with lightweight pre/post passes for BYOK-specific extensions (math `$`/`$$`, GFM callouts, `<details>`, footnotes, inline citations).
- **Inline Math (`$...$`, `\(...\)`):** Pre-measure/render LaTeX expressions off-main into vector/high-DPI glyphs with ascent/descent metrics, then embed them inline via **`CTRunDelegate`** so inline math flows naturally alongside **bold**, *italic*, `inline code`, and `[links](url)`.
- **Inline Citations (`[1]`, structured OpenAI/Anthropic/Gemini citations):** Render as compact rounded citation chips inline using `CTRunDelegate` + hit-test rects, opening the sources popover/sheet on tap/hover.
- **GFM Callouts (`> [!NOTE]`, `[!WARNING]`, etc.) & `<details>`:** First-class block types with themed accent bars and collapsible state stored by `BlockID`.

### 7.2 Code Blocks
- **Background Syntax Highlighting:** Inject highlighting via `HighlightProvider` protocol (off-main LRU cache; can initially wrap `Highlighter` and later swap in a faster native/Tree-sitter tokenizer without touching the renderer).
- **Streaming Highlighting:** Fast lightweight regex/keyword tokenizer for the active unclosed streaming code fence, upgrading to full highlight once closed.
- **Features:** Theme-matched palette (no hardcoded `github`/`github-dark`), optional line numbers, soft-wrap toggle, diff (`+`/`-`) line tinting, collapse threshold for long blocks, Copy/Share/Expand header bar.

### 7.3 Tables
- Background `TableLayouter` computes column widths, alignments, and per-cell `CTFrame`s once per `(tableHash, maxWidth, fontScale)`.
- Rendered by `TableBlockDrawer` onto a single `CALayer`/canvas inside a horizontal scroll view—eliminating `rows × cols` SwiftUI view hierarchies.
- Supports row collapse (>12 rows), alternating row tints, edge fade indicators, full-screen sheet, Copy as Markdown/TSV/CSV.

### 7.4 Diagrams (Mermaid)
- Background `BeautifulMermaid` rendering (or vector CoreGraphics/SVG path rendering) cached by `(sourceHash, theme, scale)`.
- Layout engine caches diagram aspect ratio so the cell reserves exact height immediately; tap opens zoomable full-screen canvas with source toggle and export.

### 7.5 Reasoning & Tool-Call Timeline
- Dedicated native cell implementing **every invariant** in [reasoning-timeline-design.md](./reasoning-timeline-design.md):
  - Default collapsed 1-line summary with inline trailing chevron.
  - Top-level expanded list with strictly 1 compact line per sub-item.
  - Nested `2pt` vertical left guide bar (`cornerRadius: 1.5`) on outer wrapper and every expanded sub-item (orange-tinted on failure/waiting, no capsule badges).
  - Live streaming unified activity line with duration timer (`CADisplayLink`/1s timer on active cell only).

### 7.6 In-Conversation Search (`⌘F` / iOS Find Bar)
- `TranscriptSearchEngine` indexes plain text across `[TranscriptBlock]` off-main and computes exact `(blockIndex, NSRange)` matches.
- `CoreTextBlockDrawer` paints active/inactive match highlight rects directly behind glyphs—zero view rebuilding.
- Jumping to match `k` reads `heightIndex.offset(for: blockIndex) + matchLineY` for instant, exact scrolling even to unmounted blocks 500 messages away.

### 7.7 Rich Media & Generation Cards
- **File Cards:** Compact horizontal strip or stacked card cell with file type icon, filename, size, QuickLook tap handler, and fixed deterministic height.
- **Audio Player (Playback & Audio Generation):** Dedicated reusable cell with `AVPlayer` / shared audio playback coordinator (ensuring only one message plays at a time), waveform bar drawn in `CoreGraphics`/`CALayer`, scrubber, playback speed toggle, and generation-progress shimmer state.
- **Video Player:** Dedicated reusable cell hosting `AVPlayerLayer` directly (auto-pauses and detaches `AVPlayer` in `prepareForReuse()` so scrolling past videos never leaks decoders or drops frames), poster thumbnail with cached aspect ratio, and fullscreen presentation.
- **Image Generation / Inline Images:** Pooled image cell using `CGImageSource` background downsampling, cached aspect ratio (zero scroll jump), progressive generation preview / placeholder state, right-click **Copy Image**, Preview, and Save to Library.
- **Message Actions & Citations Footer:** Lightweight recycled row with Copy, Retry, Edit, Branch switcher (future), Sources count badge, and Message Info.

---

## 8. Text Selection, Copy as Markdown, & Accessibility

### 8.1 Text Selection Strategy (Asymmetric Per-Platform Path)
1. **iOS (Phase 1 — Lazy Per-Block `UITextView`):** Long-pressing/tapping a prose or code block promotes *only that single visible block* to an overlaid native `UITextView` with identical typography and margins (Telegram pattern). Zero scroll cost, instant native selection handles, loupe, edit menu, Look Up, Translate, and VoiceOver without custom UIKit text-interaction fragility (full-message/block Copy & Copy as Markdown remain available via context menu/action bar).
2. **macOS (Phase 1/2 — Direct Unified CoreText Selection + Copy as Markdown, Skipping `NSTextView` Overlay):** Instead of building throwaway `NSTextView` overlay alignment glue for CoreText frames containing `CTRunDelegate` inline math and inline code pills, macOS goes directly to `TranscriptSelectionController` over CoreText:
   - Maps mouse drag start/end points `(blockIndex, charIndex)` within and across adjacent prose, code, and table blocks using `CTLineGetStringIndexForPosition`.
   - Paints selection rects across all spanned visible cells in `CoreTextBlockDrawer`.
   - Copies either plain text or reconstructed **Markdown** (`Copy` / `Copy as Markdown`) directly from the underlying block AST.

### 8.2 Accessibility (VoiceOver) & Dynamic Type
- Each reusable cell exposes semantic `UIAccessibilityElement` (iOS) / `NSAccessibilityElement` (macOS) entries backed by the block's plain-text summary, link elements, and interactive action buttons.
- Subscribes to `UIContentSizeCategory.didChangeNotification` (iOS) and user font-zoom (`⌘+`/`⌘-`/`⌘0`, macOS), triggering Tier 1 viewport-first re-layout via `TranscriptLayoutEngine`.

---

## 9. Streaming Pipeline & Scroll Policy

1. **Coalesced Streaming Cadence:** Raw token deltas accumulate in a lightweight buffer (like [MacStreamAccumulator.swift](../BYOKmac/App/MacStreamAccumulator.swift)) and flush to `StreamingTailStabilizer` at most every **16–33 ms** (30–60Hz).
2. **Prefix Freezing:** As soon as a paragraph, code fence, table, or display math block closes, it becomes an immutable `TranscriptBlock` with a permanent `contentHash`—never re-parsed or re-laid-out again.
3. **Progressive Inline Markdown on Active Tail:** Close unclosed inline delimiters (`**`, `` ` ``, `$`) speculatively in `StreamingTailStabilizer` so the active streaming line renders formatted text smoothly without a visual "pop" on block completion.
4. **Bottom-Pinned Auto-Scroll:**
   - Track an explicit `isPinnedToBottom` state (respecting existing macOS [MacTranscriptScrollPolicy.swift](../BYOKmac/App/MacTranscriptScrollPolicy.swift) and iOS scroll rules).
   - When pinned, apply the tail height delta `ΔH` directly to `contentOffset.y` inside the same layout transaction—no animated scroll chasing, no rubber-band fighting when the user scrolls up to read earlier messages.

---

## 10. Feature Parity Checklist & Difficulty Assessment

This section serves as the **living implementation checklist** across the shared core and both platform hosts, plus a candid assessment of how hard full feature parity with the current iOS (`BYOKchat`) and macOS (`BYOKmac`) renderers actually is.

> **Legend:** `✅` Shipped in current renderer · `⚠️` Partial · `—` Not yet in current renderer  
> **New Renderer Tracking:** `[ ]` Not started · `[~]` In progress · `[x]` Verified parity

### 10.1 Current Renderer Features (Parity Checklist)

| # | Feature | Current iOS | Current macOS | Current Library | New Renderer Library / Engine | New Core | New iOS (UIKit) | New macOS (AppKit) | Parity Difficulty | Key Implementation Notes / Parity Risks |
| :-: | :--- | :-: | :-: | :--- | :--- | :-: | :-: | :-: | :---: | :--- |
| 1 | **Core Markdown Prose** (headings, lists, task checkboxes, blockquotes, links, thematic breaks, bold/italic/strike, inline code) | ✅ | ✅ | `MarkdownUI` + `AttributedString(markdown:)` + `NSTextView` (macOS) | **Drop `MarkdownUI`** → `swiftlang/swift-markdown` (`cmark-gfm`) + **CoreText** (`CTFramesetter` / `CTFrame`) | `[x]` | `[x]` | `[x]` | **Medium–High** | Custom drawing for inline code pills, blockquote left bars, task checkboxes, and link hit-testing. Must handle nested lists and long prose chunking cleanly. |
| 2 | **Streaming Incremental Render & Prefix Freezing** (immutable prefix blocks + progressive inline Markdown/math on active tail) | ✅ | ✅ | Custom (`AnswerContentParser` / `MacStreamingAnswerRenderer`) | **Custom** (`StreamingTailStabilizer` in `BYOKChatRendererCore`, pure Swift) | `[x]` | `[x]` | `[x]` | **High** | Port `StreamingTailStabilizer` + 30–60Hz coalesced tail updates without cell flicker or bottom-pin drift; avoid raw `**`/`$` pop. |
| 3 | **Code Blocks & Syntax Highlighting** (async highlight, copy/share, collapse long blocks, full-screen sheet, horizontal passthrough scroll, line numbers, wrap toggle) | ✅ | ✅ | `Highlighter` (`HighlighterSwift` / JSContext) + SwiftUI | **Keep `Highlighter` initially** behind `HighlightProvider` protocol (off-main LRU); **evaluate** native Swift/Tree-sitter tokenizer later + **CoreText** + native `UIScrollView`/`NSScrollView` | `[x]` | `[x]` | `[x]` | **High** | Optional line-number gutter, soft-wrap re-layout on toggle, zero nested hosting views, full-screen code sheet, share/copy feedback, and collapse footer. |
| 4 | **Markdown Tables** (column widths, alignments, alternating themed rows, edge fades, horizontal scroll, collapse >12 rows, full-screen view, Copy Markdown/TSV) | ✅ | ✅ | Custom SwiftUI grid (`MarkdownTableView`) | **Custom** (`TableLayouter` + `TableBlockDrawer` via **CoreText/CoreGraphics**) + native horizontal scroll | `[x]` | `[x]` | `[x]` | **High** | Utility header bar (`cols × rows`), Copy Markdown/TSV menu, full-screen table sheet, horizontal edge fades, >12-row collapse footer, and inline LaTeX math inside cells. |
| 5 | **Display & Inline LaTeX Math** (`$$`/`\[` display cards with copy-LaTeX & horizontal scroll; `$`/`\(` inline math) | ✅ | ✅ | `LaTeXSwiftUI` (fork `2.0.3`, wraps `MathJaxSwift` / JavaScriptCore + SRE) | **Drop `LaTeXSwiftUI` / `MathJaxSwift`** → pure-Swift **`SwaTex`** (`PhraseHQ/SwaTex`) or **`ExtendedSwiftMath` / `SwiftMath`** behind `MathRendererProvider` + **CoreText `CTRunDelegate`** | `[x]` | `[x]` | `[x]` | **High** | Eliminates the JSContext/MathJax/SVG/SRE bottleneck. Display math uses cached off-main rendering + scroll view; **inline math mixed with bold/links** needs exact ascent/descent metrics via `CTRunDelegate`. |
| 6 | **Mermaid Diagrams** (`BeautifulMermaid` async render, theme/scale cache, click-to-zoom full-screen canvas, source toggle, PNG save/share, unsupported fallback) | ✅ | ✅ | `BeautifulMermaid` (`1.0.4`) | **Keep `BeautifulMermaid`** off-main behind `DiagramProvider` protocol + native `UIImageView`/`NSImageView` or `CALayer` | `[x]` | `[x]` | `[x]` | **Medium** | Cache aspect ratios in `BlockLayoutSnapshot` to eliminate decode height jumps; keep existing full-screen zoom sheet. |
| 7 | **GFM Callouts (`> [!NOTE]`, `[!WARNING]`, etc.)** | ✅ | ✅ | Custom SwiftUI + `MarkdownUI` | **Custom** CoreText block + CoreGraphics accent bar | `[x]` | `[x]` | `[x]` | **Low** | Dedicated block with themed accent bar + nested prose CoreText layout. |
| 8 | **Collapsible `<details><summary>`** | ✅ | ✅ | Custom SwiftUI + `MarkdownUI` | **Custom** CoreText block + native disclosure cell | `[x]` | `[x]` | `[x]` | **Low–Medium** | Keyed expand state by `BlockID`; updates `FenwickHeightIndex` and animates single-block height delta. |
| 9 | **Footnotes (`[^1]` refs + footnote list)** | ✅ | ✅ | Custom SwiftUI | **Custom** CoreText inline ref + footnote block | `[x]` | `[x]` | `[x]` | **Low–Medium** | Inline ref hit-test jumps/highlights matching footnote block at message bottom. |
| 10 | **Reasoning & Tool-Call Timeline** (locked design: collapsed summary, 1-line sub-items, nested `2pt` left guide bars, orange failure/approval tint, live streaming line + duration timer, copy/expand) | ✅ | ✅ | Custom SwiftUI (`ChatComponents` / `MacRichMessageView`) | **Custom** UIKit / AppKit cell + CoreText + `CALayer` `2pt` guide bars | `[x]` | `[x]` | `[x]` | **High** | Must match every invariant in [reasoning-timeline-design.md](./reasoning-timeline-design.md) pixel-for-pixel. Native height animation eliminates iOS `List`'s `ΔH / 2` jump bug. |
| 11 | **Web Search Activity Row & Results Card** (live search status, expandable sources/results, copy all) | ✅ | ✅ | Custom SwiftUI | **Custom** UIKit / AppKit reusable cell | `[x]` | `[x]` | `[x]` | **Low–Medium** | Clean reusable cell + structured rows; shares timeline expand/collapse mechanics. |
| 12 | **MCP Tool Rounds & Elicitation Forms** (running/completed tool cards, JSON arguments/results, interactive approval/elicitation cards) | ✅ | ✅ | Custom SwiftUI | **Custom** native cells for tool cards; **keep SwiftUI** hosted inside an isolated cell for rare interactive MCP elicitation forms | `[x]` | `[x]` | `[x]` | **Medium** | Native timeline tool cards + hosted `.interactiveCard` cells (`UIHostingController` on iOS, `NSHostingView` on macOS) with reactive SwiftUI height measurement for `MCPToolApprovalCard` / `MCPElicitationCard` & `MacMCPApprovalCard` / `MacMCPElicitationCard`. |
| 13 | **Sources & Citations** (markdown + structured provider citations, inline `[1]` citation pills, sources sheet/popover, in-app browser) | ✅ | ✅ | Custom SwiftUI + `SafariServices` (iOS) | **Custom** CoreText `CTRunDelegate` citation chips + **keep** existing sources sheet/popover & `SafariServices` | `[x]` | `[x]` | `[x]` | **Medium** | Shared `mergedSources` extraction + inline tap/hover hit rects opening existing sources UI. |
| 14 | **Inline Images (Remote & Base64)** (memory/disk cache, `CGImageSource` downsampling, geometry cache, preview modal, Save to Library) | ✅ | ✅ | `ImageIO` (`CGImageSource`) + `MarkdownUI` `ImageProvider` | **Keep `ImageIO` (`CGImageSource`)** (drop `MarkdownUI` `ImageProvider`) + pooled `UIImageView`/`NSImageView` cell | `[x]` | `[x]` | `[x]` | **Medium** | Off-main `ImageRendererProvider` (`ImageIO` downsampling + geometry cache) + native `.inlineImage` cells + full-screen preview, Copy Image & Save Image on iOS + macOS. |
| 15 | **User Message Bubbles** (long-message collapse >12 lines / 900 chars, URL detection, attachment strip, Edit & Resend) | ✅ | ✅ | Custom SwiftUI + `NSDataDetector` | **Keep `NSDataDetector`** (off-main) + **CoreText** bubble cell | `[x]` | `[x]` | `[x]` | **Low–Medium** | 20pt bubble, >12-line/900-char collapse toggle, off-main URL detection, right-aligned horizontal attachment strip (QuickLook/image preview & Save to Library), context menu & Edit/Resend complete. |
| 16 | **Message Action Bar & Forking / Message Info** (Copy, Retry, Edit, Fork, Message Details sheet, Sources count) | ✅ | ✅ | Custom SwiftUI | **Custom** UIKit / AppKit recycled footer cell | `[x]` | `[x]` | `[x]` | **Low** | Lightweight recycled footer cell firing callbacks into existing app sheets/actions. |
| 17 | **Error & Interrupted Notices + Omitted Context Banner** (left-bar error styling, inline Retry, truncated-history banner) | ✅ | ✅ | Custom SwiftUI | **Custom** UIKit / AppKit banner cell | `[x]` | `[x]` | `[x]` | **Low** | Simple fixed/measured banner cells. |
| 18 | **Sandboxed HTML / SVG Artifact Preview** (`WKWebView` live preview toggle with scroll-wheel passthrough) | — | ✅ | `WebKit` (`WKWebView`) | **Keep `WebKit` (`WKWebView`)** (lazy-instantiated only when Preview is toggled on) | `[x]` | `[x]` | `[x]` | **Medium** | Shared `ArtifactPreviewSupport` (strict no-network CSP + dark/light scheme) + lazy non-persistent `WKWebView` preview toggle in both iOS (`CodeBlockCell` + `IOSNativeCodeArtifactSheet`) and macOS (`MacCodeBlockCellView` with vertical scroll-wheel passthrough + `MacFullScreenCodeView`). |
| 19 | **In-Conversation Find (`⌘F` / `⌘G` / `⇧⌘G`)** (match count, active/inactive match highlighting, scroll-to-match) | ✅ | ✅ | Custom (`MacTranscriptFindIndex` / iOS `findScrollBridge`) | **Custom** (`TranscriptSearchEngine` + `FenwickHeightIndex` + `CoreTextBlockDrawer` highlight rects) | `[x]` | `[x]` | `[x]` | **Medium–High** | Draw-time CoreText highlights across prose, callouts, `<details>`, footnotes, user bubbles, code, and tables (zero layout cache invalidation) + O(log N) jump-to-match with auto-expand on collapsed blocks on both iOS and macOS. |
| 20 | **Transcript Font Zoom (`⌘+`/`⌘-`/`⌘0`) & iOS Dynamic Type** | ✅ | ✅ | SwiftUI Environment | **Custom** `TranscriptTheme` + viewport-first re-layout in `TranscriptLayoutEngine` | `[x]` | `[x]` | `[x]` | **Medium** | Wired `@Environment(\.macTranscriptFontSize)` (`⌘+`/`⌘-`/`⌘0`) on macOS and Dynamic Type on iOS with reading-anchor preservation across live re-layout. |
| 21 | **Text Selection (Native iOS Per-Block & Direct macOS CoreText Selection)** | ✅ | ✅ | SwiftUI `.textSelection` + AppKit `NSTextView` (macOS) | **iOS:** Lazy TextKit 2 `UITextView` overlay per block; **macOS:** Direct **Custom CoreText** selection controller (skipping `NSTextView` overlay) | `[x]` | `[x]` | `[x]` | **High** | Full per-block selection parity across prose, callouts, `<details>`, footnotes, user bubbles, code blocks, and table cells on macOS (click/double-click/triple-click/drag, `⌘C`/`⌘A`, context menus) + lazy native `UITextView` on iOS (`N1` cross-block skipped for now). |
| 22 | **Scroll Anchoring, Bottom-Pinning & Centered Floating `↓` Button State** | ✅ | ✅ | SwiftUI `List` / `ScrollViewProxy` + `MacTranscriptScrollPolicy` | **Native** `UICollectionView` (`TranscriptCollectionViewLayout`) + `NSTableView` (`NSScrollView`) | `[x]` | `[x]` | `[x]` | **Medium** | Deterministic `contentOffset` bottom-pinning, resize/zoom anchoring, centered `↓` state, and direct `TranscriptScrollTarget` scroll-to-`messageID` navigation (`initialScrollMessageID` on iOS, `navigationTarget` on macOS). |
| 23 | **VoiceOver Accessibility, Keyboard Navigation & RTL/Emoji Correctness** | ✅ | ✅ | SwiftUI / AppKit defaults | **Native** `UIAccessibilityElement` / `NSAccessibilityElement` + CoreText UTF-16/bidi handling | `[x]` | `[x]` | `[x]` | **Very High** | Full VoiceOver labels/roles/traits/custom actions across all iOS & macOS cells (prose headings/links, callouts, `<details>`, footnotes, user bubbles, code, tables, math, timelines, error banners, Mermaid, images, attachments) + CoreText `.natural` writing direction, RTL `CTRun`/blockquote geometry, bidi selection rects, and composed-grapheme emoji safety. |

### 10.2 Net-New Capabilities (Post-Parity / Roadmap Checklist)

| # | Feature | Target Phase | Library / Engine | New Core | New iOS | New macOS | Difficulty | Notes |
| :-: | :--- | :-: | :--- | :-: | :-: | :-: | :---: | :--- |
| N1 | **Cross-Block Text Selection + Copy as Markdown** (drag-select seamlessly across prose, code, and tables) | Phase 2 *(Skipped for now)* | **Custom** CoreText selection controller + `NSMenu` (**macOS**); **iOS** keeps lazy native `UITextView` per block | `[-]` | `—` *(native per-block)* | `[-]` | **High (macOS)** | **Skipped for now** (not required for old-renderer parity; revisit post-parity). Keeping iOS on lazy native `UITextView` preserves native handles/loupe/VoiceOver. |
| N2 | **Rich File Attachment Cards** (QuickLook, metadata, file icons, progress) | Phase 3 | **Apple `QuickLook`** + `UniformTypeIdentifiers` + custom native cell | `[ ]` | `[ ]` | `[ ]` | **Low–Medium** | Fixed-height reusable card cell; hooks into existing QuickLook/Library stores. |
| N3 | **Native Audio Player & Audio Generation Card** (waveform scrubber, single-active playback coordinator, generation shimmer) | Phase 3 | **Apple `AVFoundation`** (`AVPlayer`) + `CoreGraphics` waveform layer | `[ ]` | `[ ]` | `[ ]` | **Medium** | Single-active-player coordinator; detach cleanly in `prepareForReuse()`. |
| N4 | **Native Video Player Card** (`AVPlayerLayer`, poster aspect ratio, fullscreen, auto-pause on scroll-off) | Phase 3 | **Apple `AVFoundation`** (`AVPlayerLayer`) + `AVKit` (fullscreen) | `[ ]` | `[ ]` | `[ ]` | **Medium** | Pool `AVPlayerLayer` carefully so fast scrolling never stalls the main thread or leaks decoders. |
| N5 | **Image Generation Card** (progressive preview, aspect-ratio lock, right-click Copy Image, Save to Library) | Phase 3 | **Apple `ImageIO`** + `QuartzCore` (`CALayer` shimmer) + pooled image cell | `[ ]` | `[ ]` | `[ ]` | **Low–Medium** | Extends pooled image gallery cell with generation progress/placeholder states. |
| N6 | **Optional Background `CGImage` Tile Baking** (bounded LRU texture cache for heavy static blocks) | Phase 2 *(Skipped for now)* | **Apple `CoreGraphics`** (`CGContext` / `CGImage`) + `QuartzCore` (`layer.contents`) | `[-]` | `[-]` | `[-]` | **Medium–High** | **Skipped for now** (not required for parity; only revisit if Instruments traces show `CTFrameDraw` / table drawing exceeding frame budget). |
| N7 | **Response Branching Switcher (`< 1 / 3 >`)** | Future | **Custom** native control in `messageActions` cell | `[ ]` | `[ ]` | `[ ]` | **Low** (renderer) | Renderer only needs a compact switcher control; core complexity is in `ConversationStore`. |

### 10.3 Library & Dependency Decision Matrix (Current vs. New Renderer)

| Library / Framework | Current Status | New Renderer Decision | Why |
| :--- | :--- | :--- | :--- |
| **`MarkdownUI`** (`gonzalezreal/swift-markdown-ui` `2.4.1`) | Used on iOS & macOS (fallback prose) | **Drop in new renderer** *(keep in legacy SwiftUI renderer while `#if DEBUG`)* | SwiftUI-only view tree; builds `MarkdownContent` + SwiftUI views on scroll, incompatible with off-main CoreText layout. |
| **`LaTeXSwiftUI`** (`hoangbkit/LaTeXSwiftUI` `2.0.3`) | Used on iOS & macOS (inline & display math) | **Drop in new renderer** *(keep in legacy SwiftUI renderer while `#if DEBUG`)* | Wraps `MathJaxSwift` (single-threaded JavaScriptCore MathJax 3 → SVG XML → rasterization, plus `.imageAccessibility(.sre)` JS pass on iOS), causing severe scroll/render lag on math-heavy chats. |
| **`SwaTex`** (`PhraseHQ/SwaTex`, MIT — `SwaTex` + `SwaTexRender`) | *Not currently used* | **Selected first for Phase 0** *(behind `MathRendererProvider`)* | Pure Swift 6 + CoreGraphics/CoreText (zero JS/WebView), ~99.9% KaTeX-compatible (`align`, `cases`, matrices, macros, `mhchem`), iOS 18+ / macOS 15+, built specifically for zero-re-rasterization scrolling in block editors. |
| **`SwiftMath` / `ExtendedSwiftMath`** (`mgriebling/SwiftMath` / `ChrisGVE/ExtendedSwiftMath`, MIT) | *Not currently used* | **Fallback candidate** *(only if `SwaTex` hits a snag)* | Pure Swift + CoreText (`iosMath` lineage) with native `MTTypesetter` ascent/descent/math-axis baseline metrics; easy swap via `MathRendererProvider` if `SwaTex` has inline-baseline or Swift 6 issues. |
| **`Highlighter`** (`smittytone/HighlighterSwift` `4.0.0`) | Used on iOS & macOS (code syntax highlighting) | **Keep initially (injected via `HighlightProvider` protocol); evaluate replacing later** | Works off-main behind an actor + LRU cache with zero immediate migration risk. Because it runs `highlight.js` inside `JSContext`, keeping it behind a protocol lets us swap in a faster native Swift / **`Tree-sitter`** / regex highlighter later if profiling flags JSContext latency/RAM. |
| **`BeautifulMermaid`** (`lukilabs/beautiful-mermaid-swift` `1.0.4`) | Used on iOS & macOS (Mermaid diagrams) | **Keep (injected via `DiagramProvider` protocol)** | Already supports off-main rasterization and custom theme/scale caching; fits cleanly into `BlockLayoutSnapshot` with cached aspect ratios. |
| **`AppFoundation` / `MacAppFoundation`** (`1.7.0` / `1.9.0`) | Used by app shells & themes | **Do not import inside `BYOKChatRendererCore`** *(map theme tokens at the app bridge)* | Keeps `BYOKChatRendererCore` 100% platform-agnostic and decoupled so both iOS and macOS share one engine and the package can be extracted later if desired. |
| **`swiftlang/swift-markdown`** (`cmark-gfm`, `0.9.0`) | *Not currently used* | **Selected for `BYOKChatRendererCore`** | Fast, spec-compliant C-backed GFM parser (tables, task lists, strikethrough, autolinks, nested lists) with zero UIKit/AppKit/SwiftUI dependency; pair with thin pre/post passes for BYOK extensions (math, callouts, `<details>`, footnotes, citations). |
| **`PinLayout`** | *Not currently used* | **Do NOT add** | Main-thread `UIView`/`NSView` frame DSL; cannot run off-main, adds Swift 6 concurrency friction, and is redundant once `BlockLayoutSnapshot` precomputes exact `CGRect`s. |
| **Apple System Frameworks** (`CoreText`, `CoreGraphics`, `QuartzCore`, `UIKit`, `AppKit`, `ImageIO`, `WebKit`, `AVFoundation`, `AVKit`, `QuickLook`, `SafariServices`) | Partially used today | **Core foundation (zero third-party risk)** | Native, thread-safe where needed (`CoreText`, `CoreGraphics`, `ImageIO`), 120Hz-friendly, and supported long-term on iOS 26 and macOS 15+. |

### 10.4 Candid Assessment of Feature Parity Difficulty

Because the current iOS and macOS renderers have already matured significantly (GFM callouts, `<details>`, footnotes, inline citation pills, structured web search cards, Mermaid, tables, LaTeX, sandboxed artifacts, macOS `⌘F` find, and a locked reasoning/tool-call timeline), reaching **100% feature parity** is a **High-effort** undertaking—not a weekend project:

| Tier | Share of Features | Share of Engineering Time | What Lives Here |
| :--- | :---: | :---: | :--- |
| **Low / Low–Medium** | ~40% | ~15% | User bubbles, action bars, error/omitted banners, callouts, `<details>`, footnotes, web search cards, file cards, image generation cards. |
| **Medium / High** | ~45% | ~45% | Full GFM prose CoreText shaping, streaming tail stabilization, syntax-highlighted code blocks (wrap + line numbers), canvas tables, inline math `CTRunDelegate`, Mermaid & artifact integration, locked reasoning timeline, `⌘F` find, resize/Dynamic Type anchoring, audio/video players. |
| **Very High (Long Tail)** | ~15% | ~40% | Pixel-identical lazy text-view overlay OR unified CoreText cross-block selection (especially iOS selection handles/loupe/edit menu), full VoiceOver accessibility parity, RTL & complex grapheme/emoji edge cases, and subtle AppKit/UIKit scroll-gesture edge cases. |

**Key takeaway for deciding whether to proceed:**
- **Phase 0 (3–5 days)** is low-risk and will immediately prove whether the 120Hz scroll / low-CPU architecture delivers a night-and-day feel on long conversations.
- **Getting to ~85% visual parity** (Phases 0 + 1) is very achievable (~3–4 weeks) because the core engine is shared across iOS and macOS.
- **The final 15% (selection, VoiceOver, RTL, subtle Markdown/math edge cases)** is where most custom native renderers stall—which is exactly why keeping the renderer strictly behind `#if DEBUG` + a default-`false` Developer Tools toggle lets you iterate safely without putting Release stability at risk.

---

## 11. Current vs. Experimental Renderer: Anticipated Performance & Consequences

Estimated deltas below reflect expected gains and trade-offs across iOS (`BYOKchat`) and macOS (`BYOKmac`), to be measured directly with Instruments in Phase 0 before committing to full parity.

### 11.1 Anticipated Performance & UX Comparison

| Metric / Dimension | Current Renderer (SwiftUI `List` + `MarkdownUI` + `LaTeXSwiftUI`) | Experimental Native Renderer (Block-Virtualized + BG CoreText + `SwaTex`/`SwiftMath`) | Estimated Impact | Anticipated Consequence |
| :--- | :--- | :--- | :---: | :--- |
| **Scroll Main-Thread CPU (finished long chat)** | High spikes when multi-block messages cross viewport (`NSHostingView.fittingSize`, SwiftUI diffing, `NSLayoutManager` misses) | O(1) height lookup + `CTFrameDraw` / recycled cells (zero SwiftUI diffing, zero nested hosting views) | **−65% to −85% CPU** | Cooler/quieter Mac, better iPhone battery life, and smooth scrolling on 1,000+ message chats. |
| **120Hz ProMotion Frame Stability (fast fling)** | Frequent drops to 40–70 FPS on dense code/table/math messages | Sustained **120 FPS** (≤8.3 ms/frame) once viewport/prefetch layouts hit cache | **+50% to +150% effective FPS** *(−80–95% dropped frames)* | Noticeably smoother scroll feel on both iPhone Pro and MacBook Pro. |
| **Cold Open Time (200-msg rich chat, bottom-anchored)** | 150–400 ms (whole-message layout + initial `MarkdownUI` / `LaTeX` mount) | ~20–50 ms (Tier 1 measures only bottom viewport + 1 screen; rest lazy/estimated) | **−70% to −85% latency** | Instant conversation switching, even for long agentic/coding threads. |
| **LaTeX Math Render Latency (inline & display)** | `LaTeXSwiftUI` (`MathJaxSwift` single-threaded JSContext + SVG + iOS SRE): ~15–60 ms/equation serialized | Pure Swift `SwaTex` / `ExtendedSwiftMath` off-main parallel actor + cache: ~0.3–2 ms/equation | **−90% to −98% latency** *(10×–50× faster)* | Eliminates redacted-placeholder flicker, scroll stalls on math-heavy answers, and JSContext memory spikes; unlocks inline math mixed with bold/links. |
| **Markdown Tables Scroll Cost** | `rows × cols` SwiftUI views inside nested `NSHostingView` | Single precomputed `CoreGraphics`/`CoreText` canvas inside native horizontal scroll | **−75% to −90% layout & draw time** | Large 50-row tables scroll like static cards instead of stalling frame entry. |
| **Code Blocks Scroll & Streaming Cost** | Nested `NSHostingView` + FIFO highlight cache + `N` SwiftUI `HStack`s when wrapped with line numbers | Pure native horizontal scroll + CoreText lines + off-main LRU highlight (+ fast streaming tokenizer) | **−60% to −80% CPU** | Smooth wrap/line-number toggles and live streaming highlighting without hitching. |
| **Streaming Tail Smoothness & Jitter** | Whole-message diffing + occasional bottom-scroll chasing / formatting pop | Frozen immutable prefix blocks + single tail block re-measured at 30–60Hz + exact `ΔH` offset pinning | **−50% to −75% streaming CPU** | Zero rubber-banding or viewport jumping while reading during fast token streams. |
| **Expand / Collapse (Reasoning Timeline / `<details>`)** | iOS `List` can suffer `ΔH / 2` header jump without fragile animation workarounds | Deterministic `FenwickHeightIndex` height delta + `performBatchUpdates` / `noteHeightOfRowsChanged` | **~100% jump elimination** | Crisp, synchronized expand/collapse preserving every invariant in [reasoning-timeline-design.md](./reasoning-timeline-design.md). |
| **In-Conversation Search (`⌘F`) Jump Accuracy** | macOS uses SwiftUI scroll-anchor heuristics; missing on iOS | Exact O(log N) jump to `(blockOffset + lineY)` + CoreText highlight rects on **both** platforms | **−80% jump jitter; +iOS parity** | Instant jump to matches 500 messages away without mounting intermediate views. |
| **Window Resize (macOS) / Dynamic Type (iOS)** | SwiftUI re-lays out visible `List` rows synchronously on main thread | Tier 1 visible viewport re-layouts first with anchor preservation; off-screen blocks re-measure lazily | **−40% to −65% resize hitch** *(+brief async settle)* | Smoother live window drag, provided anchor preservation is implemented cleanly. |
| **Memory Footprint (Baseline + Caches)** | Moderate–High (nested hosting views + `MathJax` JSContext + SwiftUI view graphs) | Lower view-tree RAM, plus bounded layout/glyph/tile LRU caches (+20–60 MB configurable cap) | **−15% to −35% RAM** *(without tile baking)* / **~0% to +15% RAM** *(with `CGImage` tile baking)* | Removing `MathJax` JSContext saves significant RAM; bounded LRU caps prevent runaway memory on huge chats. |
| **Media Playback (Audio / Video / Image Gen)** | Not built yet; adding to SwiftUI `List` risks decoder leaks & scroll jank | Native `AVPlayerLayer` / `AVPlayer` cells with deterministic `prepareForReuse()` detachment | **High headroom (near-zero idle scroll impact)** | Clean foundation for future multimodal outputs without degrading text scroll speed. |

### 11.2 Engineering & Product Consequences (Trade-Offs)

| Consequence Area | Current Renderer | Experimental Native Renderer | Net Trade-Off |
| :--- | :--- | :--- | :--- |
| **Cross-Platform Code Duplication** | High (~7,500+ lines duplicated across iOS and macOS renderers) | Low (1 shared `BYOKChatRendererCore` + thin UIKit/AppKit hosts) | **Big long-term win** — new features (search, citations, audio/video, math) are built once in core. |
| **Initial Build Effort to Full Parity** | Already shipped (8.2/10 feature set) | **High** (~3–4 weeks for ~85% visual parity; another 2–4 weeks for the final 15% polish) | **Major upfront time cost** — real opportunity cost vs. shipping other app features. |
| **Text Selection & Copy as Markdown** | Native per-block `.textSelection` works out of the box; no cross-block selection | Must build lazy `UITextView`/`NSTextView` overlay (Stage 1) and/or custom CoreText cross-block selection (Stage 2) | **Higher complexity upfront**, but unlocks **cross-block drag selection + Copy as Markdown** (impossible in SwiftUI `List`). |
| **Accessibility (VoiceOver) & RTL / Complex Scripts** | Mostly automatic via SwiftUI/AppKit | Manual `UIAccessibilityElement` / `NSAccessibilityElement` + UTF-16 grapheme/bidi care | **Regression risk** if not explicitly tested; biggest hidden maintenance tax of CoreText. |
| **Edge-Case Visual Regressions** | Battle-tested on real chats | New Markdown/math/table/gesture edge cases inevitable early on | **Mitigated cleanly** by keeping wiring strictly `#if DEBUG` + Developer Tools toggle (`false` by default) until proven. |
| **Feature Velocity for Simple UI Tweaks** | Very fast in SwiftUI | Slightly slower for UIKit/AppKit cell chrome (rare complex forms like MCP elicitation remain hosted SwiftUI cells) | **Acceptable trade-off** if core rendering stability and 120Hz feel are top product priorities. |

---

## 12. Phased Implementation Roadmap & Go/No-Go Gates

Do **not** replace the existing renderers up front. Validate the architecture empirically in Phase 0 before investing in full parity.

### Phase 0 — Full Cross-Platform Architecture Spike & Benchmark (5–7 days)
- **Deliverables:**
  - Scaffold `Packages/BYOKChatRenderer` (`BYOKChatRendererCore`, `BYOKChatRendererUIKit`, `BYOKChatRendererAppKit`) using `swiftlang/swift-markdown` (`cmark-gfm`), wire **both** `BYOKchat` (iOS) and `BYOKmac` (macOS) in [project.yml](../project.yml) guarded strictly behind `#if DEBUG` + a Developer Tools toggle defaulting to `false`, and add `swift test --package-path Packages/BYOKChatRenderer` to [fast-ci.yml](../.github/workflows/fast-ci.yml) and [full-ci.yml](../.github/workflows/full-ci.yml).
  - Build **both** platform hosts in parallel alongside `BYOKChatRendererCore`:
    - **iOS (`BYOKChatRendererUIKit`):** `UICollectionView` + custom `TranscriptCollectionViewLayout` (`FenwickHeightIndex`) + `#if DEBUG` `NativeRendererDeveloperView` tab.
    - **macOS (`BYOKChatRendererAppKit`):** `NSScrollView` + single-column `NSTableView` (`usesAutomaticRowHeights = false`) + `#if DEBUG` `MacNativeRendererDevTab` tab.
    - Verify CoreText/CoreGraphics coordinate-system parity (`isFlipped = true` on AppKit vs. UIKit top-left + CoreText bottom-left) on both platforms from commit #1.
  - Implement `TranscriptFlattener`, `FenwickHeightIndex`, `TranscriptLayoutEngine`, and CoreText layout/draw for **4 core block kinds**: `userBubble`, `prose` (headings, paragraphs, lists, links, inline code), `codeBlock` (plain + horizontal scroll), and `table` (canvas grid), plus a **`SwaTex`** proof-of-concept behind `MathRendererProvider` on a real LLM math fixture (inline `$...$`, `align`, `cases`, matrices, `\text{}`, `\mathbb{}`; evaluate `ExtendedSwiftMath` only if `SwaTex` hits baseline/Swift 6 snags).
  - Build a shared synthetic **200-message stress-test conversation** (long prose, 40+ code blocks, 20+ tables, 1,000+ flattened blocks) seedable from Developer Tools on **both** iOS and macOS.
- **Go / No-Go Exit Criteria (Instruments Time Profiler + Core Animation FPS on both iOS & macOS):**
  - Sustained **120Hz (≤8.3 ms/frame)** while rapidly flinging through the 200-message stress test on **both** iPhone ProMotion and macOS ProMotion displays.
  - Main-thread scroll CPU drops by **≥60%** vs. the current SwiftUI `List` renderer on both platforms.
  - Cold-open to bottom-anchored first frame in **<50 ms** for a 200-message chat on both iOS and macOS.
  - **Zero** visual scroll jumps during streaming, rapid scroll-up, iOS Dynamic Type changes, and macOS live window resize.

### Phase 1 — Core AI Chat Parity (2–3 weeks, iOS + macOS in Lockstep)
- Implement each feature slice across `BYOKChatRendererCore`, `BYOKChatRendererUIKit` (iOS), and `BYOKChatRendererAppKit` (macOS) together to prevent platform drift:
  - Full Markdown parity: GFM alerts/callouts, task lists, blockquotes, `<details>`, footnotes, progressive inline streaming tail.
  - Inline & display LaTeX (`CTRunDelegate` inline math + scrollable display math + click-to-copy source).
  - Off-main syntax highlighting with theme-matched palettes, line numbers, wrap toggle, diff highlighting.
  - Mermaid diagram cells with cached aspect ratios and full-screen zoom sheet.
  - Locked reasoning & tool-call timeline cells (verified against every invariant in [reasoning-timeline-design.md](./reasoning-timeline-design.md)).
  - Citations bar + inline `[1]` citation chips + message action bar + error/interrupted rows.
  - Text selection foundation: lazy native `UITextView` per-block overlay on **iOS** + direct CoreText selection foundation on **macOS** (skipping throwaway `NSTextView` overlay alignment glue) + VoiceOver labels.

### Phase 2 — Power Reading UX (1–2 weeks, iOS + macOS)
- ~~Complete unified CoreText **cross-block text selection** + **Copy as Markdown** on **macOS**~~ *(N1 — skipped for now; revisit post-parity)*.
- **In-conversation search (`⌘F` / iOS find bar)** with match highlighting and instant jump-to-offset on both platforms.
- Adjustable reading typography (`⌘+` / `⌘-` / `⌘0` on macOS, Dynamic Type on iOS).
- Scroll-to-message navigation (`initialScrollMessageID` on iOS, `navigationTarget` on macOS) and final bottom-pinning sign-off.
- ~~Evaluate whether optional `TileBakeCache` (`CGImage` baking) is needed for remaining heavy table/code frames~~ *(N6 — skipped for now)*.

### Phase 3 — Rich Media & Generative Blocks (1–2 weeks)
- File attachment cards with QuickLook preview.
- Native inline image gallery + generated image cards (progressive state, right-click Copy Image, Save to Library).
- Native audio player cell (waveform scrubber, single-active-player coordinator, audio generation progress state).
- Native video player cell (`AVPlayerLayer` with clean reuse lifecycle).
- MCP elicitation interactive card cell.

### Phase 4 — Evaluation & Optional Release Graduation
- Keep the finished renderer wired **only in `#if DEBUG`** behind the Developer Tools toggle (default `false`) while dogfooding and fixing edge cases across iOS and macOS (RTL, long-press menus, drag-and-drop, iPad split-view resize, macOS Quick Chat panel).
- Only after explicit sign-off on parity, accessibility, and stability would a separate follow-up decision lift the `#if DEBUG` guard, enable it for Release builds, and eventually retire the legacy SwiftUI transcript views.

---

## 13. Decisions (Recommended Defaults & Deferred Choices)

### 13.1 Baseline Decisions for Phase 0 (Recommended Defaults — Editable Before Start)

1. **Markdown parser:** Use **`swiftlang/swift-markdown`** (`cmark-gfm`, `0.9.0`) inside `BYOKChatRendererCore` for spec-compliant GFM inline/block parsing (tables, task lists, strikethrough, autolinks, nested lists), paired with small pre/post passes for BYOK-specific extensions (math `$`/`$$`, GFM callouts, `<details>`, footnotes, inline citations).
2. **Platform scope (Full iOS + macOS together):** Build **both** `BYOKChatRendererUIKit` (iOS `UICollectionView`) and `BYOKChatRendererAppKit` (macOS `NSTableView`) in parallel alongside `BYOKChatRendererCore` from Phase 0 through Phase 4 so coordinate systems, CoreText rendering, and every feature slice stay in 100% lockstep across both apps.
3. **LaTeX math engine:** Drop `LaTeXSwiftUI` (`MathJaxSwift`) in the new renderer and start Phase 0 with **`SwaTex`** (`PhraseHQ/SwaTex`, MIT — pure Swift + CoreGraphics, ~99.9% KaTeX coverage) behind `MathRendererProvider`; only evaluate **`ExtendedSwiftMath` / `SwiftMath`** as a fallback if `SwaTex` hits inline-baseline or Swift 6 concurrency snags.
4. **CI coverage:** Add `swift test --package-path Packages/BYOKChatRenderer` to [fast-ci.yml](../.github/workflows/fast-ci.yml) in Phase 0 so Swift 6 concurrency, parser, and height-index tests run automatically from day one.
5. **Release isolation:** Wire strictly inside `#if DEBUG` behind a persisted Developer Tools toggle defaulting to `false` on both iOS and macOS until explicit graduation sign-off.

### 13.2 Deferred Until After Phase 0 Profiling

6. **Syntax highlighting engine:** Keep `HighlighterSwift` behind `HighlightProvider` (off-main actor + LRU cache) for Phase 0–1; only replace with a native Swift / Tree-sitter highlighter if Instruments flags `JSContext` latency or memory.
7. **Text selection strategy (asymmetric — locked):** **iOS** uses lazy native per-block `UITextView` overlays (preserving native handles, loupe, edit menu, and VoiceOver). **macOS** skips Stage 1 `NSTextView` overlays entirely and goes straight to unified CoreText selection + Copy as Markdown, avoiding fragile `NSTextView` metric-matching for inline math (`CTRunDelegate`) and inline code pills.
8. **Optional `CGImage` tile baking:** Only build `TileBakeCache` if Phase 0/1 Instruments traces show `CTFrameDraw` or table canvas drawing exceeding the 8.3 ms (120Hz) frame budget.
9. **Quick Chat (macOS) scope:** Keep `MacQuickChatView` on SwiftUI during Phase 0–1 until the main transcript renderer proves out.

---

## 14. New-Session Agent Handoff & Phase 0 Blueprint

This section gives a fresh coding session everything needed to implement **Phase 0** cleanly without guesswork.

### 14.1 Agent Execution Protocol (Must Follow)
1. **Scope Phase 0 strictly (Full iOS + macOS):** Implement **Phase 0 only** across **both platforms** (shared `BYOKChatRendererCore` + iOS `BYOKChatRendererUIKit` host + macOS `BYOKChatRendererAppKit` host + `#if DEBUG` Developer Tools tabs & 200-message stress-test seeders on both iOS and macOS + `SwaTex` math PoC + unit tests + CI wiring). **Stop at the Phase 0 Go/No-Go gate** and report back so the user can profile both iPhone and Mac in Instruments before starting Phase 1.
2. **Keep Release untouched:** Every import and call site in `BYOKchat` (iOS) and `BYOKmac` (macOS) that switches to the experimental renderer **must** sit inside `#if DEBUG`, gated by `@AppStorage("byokchat.dev.experimentalNativeRenderer.v1")` with default `false`.
3. **Respect all repo & design rules:**
   - Never edit `BYOKchat.xcodeproj` directly (edit [project.yml](../project.yml) only; XcodeGen runs in CI).
   - Never run local builds, compilers, package downloads/resolutions (`swift package resolve`), or test suites (`swift test`, `xcodebuild`, etc.) unless the user explicitly asks. (`Packages/BYOKChatRenderer/Package.resolved` will be resolved automatically on the first CI run.)
   - Keep CI workflows `workflow_dispatch`-only.
   - Never break [reasoning-timeline-design.md](./reasoning-timeline-design.md), never move or touch the centered floating scroll-to-bottom button (`↓`), and never hide the iOS composer/toolbar.
4. **Update checklist as you go:** Check off completed items in **Section 10.1 / 10.2** (`[ ]` → `[~]` / `[x]`) in the same PR/commit when a feature lands.

### 14.2 Package & DTO Contract (`Packages/BYOKChatRenderer`)

Keep `Packages/BYOKChatRenderer` **100% decoupled from `BYOKchatProviderCore`, `AppFoundation`, and `MacAppFoundation`** (no `path: "../.."` parent-package dependency). Each app target maps its own `ChatMessage` and theme struct into pure `Sendable` DTOs at the `#if DEBUG` bridge.

```swift
// Packages/BYOKChatRenderer/Package.swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "BYOKChatRenderer",
  platforms: [.iOS(.v26), .macOS(.v15)],
  products: [
    .library(name: "BYOKChatRendererCore", targets: ["BYOKChatRendererCore"]),
    .library(name: "BYOKChatRendererUIKit", targets: ["BYOKChatRendererUIKit"]),
    .library(name: "BYOKChatRendererAppKit", targets: ["BYOKChatRendererAppKit"]),
  ],
  dependencies: [
    .package(url: "https://github.com/swiftlang/swift-markdown.git", exact: "0.9.0"),
    .package(url: "https://github.com/PhraseHQ/SwaTex.git", exact: "<verify-latest-tag-e.g.-0.6.x>"),
  ],
  targets: [
    .target(
      name: "BYOKChatRendererCore",
      dependencies: [
        .product(name: "Markdown", package: "swift-markdown"),
        .product(name: "SwaTex", package: "SwaTex"),
        .product(name: "SwaTexRender", package: "SwaTex"), // Verify exact product names in SwaTex's Package.swift when pinning
      ]
    ),
    .target(name: "BYOKChatRendererUIKit", dependencies: ["BYOKChatRendererCore"]),
    .target(name: "BYOKChatRendererAppKit", dependencies: ["BYOKChatRendererCore"]),
    .testTarget(name: "BYOKChatRendererCoreTests", dependencies: ["BYOKChatRendererCore"]),
  ],
  swiftLanguageModes: [.v6]
)
```

> **Swift 6 Strict Concurrency Rules:**
> - CoreFoundation types (`CTFrame`, `CTLine`, `CGImage`, `CGColor`) must be wrapped in tiny `final class SendableCTFrame: @unchecked Sendable` / `SendableCGImage: @unchecked Sendable` value-immutable boxes created off-main and read-only thereafter.
> - Wrap platform target sources in `#if canImport(UIKit)` (`BYOKChatRendererUIKit`) and `#if canImport(AppKit)` (`BYOKChatRendererAppKit`) so `swift test --package-path Packages/BYOKChatRenderer` builds cleanly on macOS CI runners without failing on UIKit imports.
> - Pin exact release tags for `swift-markdown` and `SwaTex` (matching [project.yml](../project.yml) `exactVersion` discipline).

#### Core Input DTOs (`BYOKChatRendererCore/Model/`)
```swift
public struct TranscriptInputMessage: Identifiable, Hashable, Sendable {
  public let id: UUID
  public let role: TranscriptRole          // .user, .assistant, .system
  public let markdown: String
  public let isStreaming: Bool
  public let errorMessage: String?
  public let contentVersion: UInt64        // Fast change token for diffing
}

public struct TranscriptTheme: Hashable, Sendable {
  public let revision: UInt64
  public let isDark: Bool
  public let baseFontSize: CGFloat
  public let textPrimaryRGBA: RGBA
  public let textSecondaryRGBA: RGBA
  public let surfaceRGBA: RGBA
  public let codeBackgroundRGBA: RGBA
  public let borderRGBA: RGBA
  public let accentRGBA: RGBA
  public let userBubbleBackgroundRGBA: RGBA
}
```

### 14.3 Exact XcodeGen (`project.yml`) & CI Wiring

1. **`project.yml` changes:**
   - Under top-level `packages:`:
     ```yaml
     BYOKChatRenderer:
       path: Packages/BYOKChatRenderer
     ```
   - Under `targets.BYOKmac.dependencies:` (Phase 0):
     ```yaml
     - package: BYOKChatRenderer
       product: BYOKChatRendererCore
     - package: BYOKChatRenderer
       product: BYOKChatRendererAppKit
     ```
   - Under `targets.BYOKchat.dependencies:` (Phase 0):
     ```yaml
     - package: BYOKChatRenderer
       product: BYOKChatRendererCore
     - package: BYOKChatRenderer
       product: BYOKChatRendererUIKit
     ```
2. **CI workflows ([fast-ci.yml](../.github/workflows/fast-ci.yml) and [full-ci.yml](../.github/workflows/full-ci.yml)):**
   - Add a `Run chat renderer package tests` step right after `Run package tests` (`swift test`):
     ```yaml
     - name: Run chat renderer package tests
       shell: bash
       run: |
         set -euo pipefail
         swift test --package-path Packages/BYOKChatRenderer
     ```
   - Include `Packages/BYOKChatRenderer/Package.swift` and `Packages/BYOKChatRenderer/Package.resolved` in the SwiftPM cache key hashes (`hashFiles` safely ignores `Package.resolved` until the first CI run generates it; do **not** run `swift package resolve` locally).
   - **Release bundle-size check:** Because `BYOKChatRenderer` is linked in [project.yml](../project.yml) for both Debug and Release, inspect Release `.app`/`.ipa` bundle size in `Full CI` (specifically any bundled `SwaTex` math font resources) before shipping an App Store release while the renderer remains `#if DEBUG`-only.

### 14.4 Exact App Integration Seams (`#if DEBUG` Only)

| Platform | Shared Storage Key | Transcript Integration Seam | Developer Tools Seam |
| :--- | :--- | :--- | :--- |
| **macOS (`BYOKmac`)** | `@AppStorage("byokchat.dev.experimentalNativeRenderer.v1")` (default `false`) | [MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift) around `MacTranscriptView(...)` (~line 302) inside `ForEach(retainedConversations)`. In `#if DEBUG`, branch on `useExperimentalNativeRenderer` to render `MacExperimentalTranscriptView` passing **unwindowed `allMessages`** (do **not** apply `MacChatMessageWindowPolicy.initialVisibleCount` cap, so the 200-message stress test actually exercises O(log N) virtualization), a **shared bounded `TranscriptLayoutEngine`** (cancelling Tier 2 prefetch when `isActive == false`), `bottomSpace`, `isActive`, `onInitialLayoutReady`, and scroll-to-bottom state while keeping `MacTranscriptFindBar`, `MacTranscriptSkeletonView`, and centered floating `↓` button intact. | [MacDeveloperToolsView.swift](../BYOKmac/App/MacDeveloperToolsView.swift) inside `MacDeveloperTools.configuration` (`sections` → `"byok-chat-tools"`, ~line 28). Add `.destination(id: "native-renderer", title: "Native Chat Renderer", systemImage: "bolt.horizontal.fill")` hosting `MacNativeRendererDevTab` with: (1) toggle `Use Experimental Native Renderer` (default `false`), (2) `Seed 200-Message Stress Chat` button, (3) live `TranscriptLayoutEngine` cache/timing stats. |
| **iOS (`BYOKchat`)** | `@AppStorage("byokchat.dev.experimentalNativeRenderer.v1")` (default `false`) | [ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift) around `ScrollViewReader { List { ... } }` (~line 382). In `#if DEBUG`, branch on `useExperimentalNativeRenderer` to render `ExperimentalNativeTranscriptView` fed with **unwindowed `allMessages`** (bypassing `visibleMessages` windowing so 200+ messages virtualize directly), with `collectionView.keyboardDismissMode = .interactive` and bottom `contentInset` synced to the floating composer height, while keeping composer, top-right toolbar, and centered floating `↓` button completely untouched. | [DeveloperSettingsSection.swift](../BYOKchat/Features/Settings/DeveloperSettingsSection.swift) inside `BYOKDeveloperToolsView` (`additionalSections` → `"byokchat"`, ~line 85). Add `.destination(id: "native-renderer", title: "Native Chat Renderer", systemImage: "bolt.horizontal.fill")` hosting `NativeRendererDeveloperView` with the same toggle (default `false`), 200-message stress-chat seeder, and cache stats. |

### 14.5 Mandatory Phase 0 Unit Tests & Manual Profiling Checklist

#### Automated Tests (`Packages/BYOKChatRenderer/Tests/BYOKChatRendererCoreTests/`)
Every Phase 0 PR must include deterministic headless tests covering:
- **`FenwickHeightIndexTests`:** `O(log N)` prefix-sum offsets, single-index delta updates, visible-range binary search across 10,000 blocks, zero-height and empty-index edge cases.
- **`TranscriptFlattenerTests`:** Stable `TranscriptBlock.ID`s across streaming updates, prose chunking on very long paragraphs, extraction of `userBubble` / `prose` / `codeBlock` / `table` / `displayMath`, deterministic `contentHash` stability.
- **`CoreTextLayouterTests`:** Non-zero measured height for headings/lists/paragraphs/code/tables, width-change re-wrapping (narrower width increases height), `LayoutKey` cache hit behavior, anchor-preservation delta math when off-screen blocks above the viewport refine height.
- **`MathRendererProviderTests`:** `SwaTex` smoke tests on inline `$E = mc^2$`, `\frac{a}{b}`, `\begin{align}...\end{align}`, `\begin{cases}...\end{cases}`, `\begin{pmatrix}...\end{pmatrix}`, and graceful fallback on malformed TeX (never crashes).
- **`StressFixtureTests`:** Generates the deterministic 200-message stress fixture (1,000+ flattened blocks) and verifies flattening + Tier 1 viewport layout completes cleanly under Swift 6 concurrency.

#### User Manual Verification (Phase 0 Go/No-Go Gate — Both iOS & macOS)
1. Trigger `Fast CI` (`workflow_dispatch`, platform: **`Both`**) and confirm `swift test --package-path Packages/BYOKChatRenderer` + both iOS and macOS app builds pass.
2. In `DEBUG` builds on **both iOS and macOS**, open **Developer Tools → Native Chat Renderer**, tap **Seed 200-Message Stress Chat**.
3. Profile **Current Renderer** (toggle `false`) vs. **Experimental Native Renderer** (toggle `true`) in **Instruments → Time Profiler & Core Animation FPS** on the exact same 200-message chat on **both iPhone and Mac**:
   - Rapid touch fling (iOS) and trackpad scroll (macOS) top-to-bottom and bottom-to-top (target: ≥60% lower main-thread CPU, sustained 120 FPS).
   - Cold switch into the 200-message chat on both devices (target: <50 ms to bottom-anchored first frame).
   - Live window resize drag (macOS) and Dynamic Type change (iOS) (target: zero visible anchor jump).
   - Math stress check with `SwaTex` on both platforms (verify rendering fidelity, flipped-coordinate parity, and speed vs. `LaTeXSwiftUI`).
4. Only after confirming Phase 0 numbers meet the gate on **both** iOS and macOS, proceed to Phase 1 (implementing each feature slice across Core + iOS + macOS in lockstep).
