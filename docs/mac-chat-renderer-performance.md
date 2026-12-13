# macOS Chat Renderer Performance Review & Optimization Options

> **Status:** Review & Architectural Options — for evaluation, no changes implemented yet.
> **Scope:** macOS (`BYOKmac`) chat transcript & message renderer.
> **Related:** [Chat Renderer Feature Assessment](./chat-renderer.md)

This document diagnoses why CPU spikes during scrolling on macOS even after all messages in a conversation have finished rendering, and compares six architectural options—ranging from targeted incremental fixes to full "calculate everything in the background, views only render" designs.

---

## 1. Root-Cause Review: Why CPU Spikes While Scrolling a Finished Chat

Even when no response is streaming, scrolling through the macOS transcript causes SwiftUI `List` (backed by AppKit `NSTableView`) to dismantle off-screen rows and rematerialize incoming rows. In the current renderer, row rematerialization still triggers significant synchronous main-thread work:

### 1.1 Whole-Message `List` Rows (No Per-Block Virtualization)
* **Where:** `MacTranscriptView` ([MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift))
* **Issue:** One SwiftUI `List` row holds an entire `ChatMessage` (activity timeline, attachments, all Markdown/code/table/math/Mermaid blocks, citations, and action bar).
* **Impact:** When a long assistant message (e.g., 15–30 blocks) crosses the viewport edge by even 1 px, AppKit/SwiftUI must instantiate, diff, measure, and lay out **every block inside that message in a single scroll frame**.

### 1.2 Nested `NSHostingView` Inside `List` Rows
* **Where:** `MacHorizontalPassthroughScrollView` / `MacShiftHorizontalClipView` ([MacHorizontalPassthroughScrollView.swift](../BYOKmac/App/MacHorizontalPassthroughScrollView.swift))
* **Issue:** Every unwrapped code block (default), custom Markdown table, and display LaTeX card is wrapped in an `NSViewRepresentable` that owns a nested `NSHostingView` (`MacPassthroughHostingView`), with no view pooling.
* **Impact:**
  * Scrolling a row into view allocates fresh nested `NSHostingView`s.
  * `sizeThatFits` → `resolvedIdealSize()` invokes synchronous `hostingView.fittingSize` on the main thread.
  * `hostingView.onDidLayout` then triggers `scheduleIdealSizeSyncIfNeeded()`, invoking a **second** `hostingView.fittingSize` pass on the next main-actor turn.

### 1.3 Synchronous `@MainActor` Markdown → `NSAttributedString` & TextKit Layout on Scroll
* **Where:** `MacSelectableMarkdownBuilder`, `MacSelectableMarkdownTextView`, `MacSelectableTextView` ([MacTranscriptRendererSupport.swift](../BYOKmac/App/MacTranscriptRendererSupport.swift)) and `MacAnswerContentParseCache` ([MacAnswerContentParseCache.swift](../BYOKmac/App/MacAnswerContentParseCache.swift))
* **Issue:**
  * `MacAnswerContentParseCache` parses blocks off the main thread, but pre-builds MarkdownUI's `MarkdownContent`—which is **unused** for the majority of prose segments routed through `MacSelectableMarkdownTextView` (`canRenderNatively == true`).
  * `MacSelectableMarkdownBuilder.attributedString(for:style:)` is `@MainActor` and runs synchronously in `makeNSView`/`updateNSView` when a segment misses `MacSelectableMarkdownRenderCache`, parsing inline Markdown (`AttributedString(markdown:)`), rasterizing SF Symbol task checkboxes into `NSBitmapImageRep`, and constructing `NSAttributedString` on the main thread.
  * When the 64-entry / 256k-char `MacSelectableTextContainerPool` misses, `textView.textStorage?.setAttributedString(...)` invalidates glyphs and forces `NSLayoutManager` layout synchronously on the main thread.
  * `MacSelectableTextView.drawBackground(in:)` enumerates custom attributes (`blockquote`, `thematicBreak`, `inlineCode`), queries `NSLayoutManager` rects, and allocates `NSBezierPath` objects during draw passes as dirty bands scroll into view.

### 1.4 Heavy SwiftUI Subtrees Rematerialized on Scroll
* **Markdown Tables** ([MacMarkdownMessageContent.swift](../BYOKmac/App/MacMarkdownMessageContent.swift)): `MacMarkdownTableGrid` builds `rows × cols` SwiftUI `MacMarkdownTableCellView`s + divider `Rectangle`s inside a nested `NSHostingView`, re-evaluating cell formatting and layout on row mount.
* **Code Blocks** ([MacMarkdownMessageContent.swift](../BYOKmac/App/MacMarkdownMessageContent.swift)): `MacSyntaxHighlightStorage` is a 72-entry FIFO cache (no LRU touch on hit) and is not prewarmed by `MacAnswerContentParseCache`. Scrolling to evicted code blocks re-invokes `Highlighter` (JSContext/highlight.js) and causes a follow-up re-layout. With `wordWrap && showLineNumbers`, `MacHighlightedCodeText` splits the `AttributedString` into `N` individual `HStack`/`Text` views inside `body`.
* **LaTeX (`LaTeXSwiftUI`)** ([MacMarkdownMessageContent.swift](../BYOKmac/App/MacMarkdownMessageContent.swift)): `LaTeX(...)` views re-initialize internal lookup/layout state on row remount; display math also pays the nested `NSHostingView` tax.
* **Broad Row Dependencies & Geometry Observers** ([MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift), [MacRichMessageView.swift](../BYOKmac/App/MacRichMessageView.swift)): `MacTranscriptMessageRow` and `MacRichMessageView` hold `@Bindable` models (`providers`, `chats`, `mcp`) plus closures without `Equatable` isolation, recomputing `activitySummary`, `providerCitationSources`, and `displayAssistantContent` in `body`. Multiple `onGeometryChange` observers per block add layout-tracking overhead during mount/scroll.

---

## 2. Optimization Options

The options below span the full spectrum from surgical improvements inside the existing SwiftUI architecture to full background-computed native or WebKit renderers.

---

### Option 1: Block-Level `List` Virtualization + Background Precomputation (Keep SwiftUI `List`)

**Concept:** Keep SwiftUI `List`, but break the two largest bottlenecks: message-sized rows and main-thread preparation.

**How it works:**
1. **Flatten transcript rows from messages to blocks:** Transform visible messages into a flat list of typed block rows (`userBubble`, `activityTimeline`, `prose`, `code`, `table`, `math`, `mermaid`, `citations`, `messageActions`). Scrolling now mounts only 1–2 small blocks per frame instead of an entire message.
2. **Move all data/attributed-string prep off `@MainActor`:**
   * Make `MacSelectableMarkdownBuilder` `nonisolated` (using resolved RGB `NSColor`s and cached SF Symbol attachments) and prewarm prose `NSAttributedString`s in `MacAnswerContentParseCache`.
   * Stop building MarkdownUI `MarkdownContent` for prose segments handled natively by `MacSelectableMarkdownTextView`.
   * Prewarm syntax highlighting (upgraded to LRU, higher capacity), table cell attributed strings, and table column metrics in the background.
3. **Eliminate nested `NSHostingView`s:** Replace `MacHorizontalPassthroughScrollView<SwiftUIContent>` for code blocks and tables with pure AppKit views (or pooled lightweight views) so scrolling never triggers `NSHostingView.fittingSize`.
4. **Isolate row diffing:** Pass immutable value snapshots into `Equatable` row views instead of `@Bindable` app models.

| Pros | Cons |
| :--- | :--- |
| Lowest migration risk; reuses most existing SwiftUI chrome and modals | Still pays SwiftUI `List` ↔ `NSHostingView` cell bridging overhead per row |
| Directly removes 60–80% of current scroll CPU spikes | Cross-block text selection still stops at block boundaries |
| Incremental: each sub-step can ship independently | Long-term ceiling is still bounded by SwiftUI `List` row lifecycle on macOS |

---

### Option 2: Pure AppKit `NSTableView` / `NSCollectionView` with Reusable Block Cells + Background Prep

**Concept:** Remove SwiftUI `List` and `NSHostingView` from the scrolling hot path entirely while keeping standard AppKit controls.

**How it works:**
1. Host the transcript inside a single `NSViewRepresentable` wrapping a native `NSScrollView` + `NSTableView` (or `NSCollectionView`), using **`usesAutomaticRowHeights = false`** and O(1) cached heights from `tableView(_:heightOfRow:)`.
2. Each row is one **block** backed by a true AppKit **pooled `NSTableCellView`** (`makeView(withIdentifier:owner:)`): prose cell, code cell, table cell, math cell, mermaid cell, user bubble cell, action bar cell.
3. A background actor precomputes `NSAttributedString`s, syntax highlights, table layouts, and exact row heights for `(block, contentWidth, fontSize, theme)`.
4. Scrolling merely dequeues an already-allocated AppKit cell and swaps in precomputed data—zero SwiftUI `AttributeGraph` diffing, zero `NSHostingView` creation or `fittingSize` calls.

| Pros | Cons |
| :--- | :--- |
| Massive scroll CPU reduction; eliminates SwiftUI `List` bridging overhead | Requires rewriting transcript cell views (headers, tables, code cards, action bars) in AppKit |
| Keeps native `NSTextView` selection, context menus, links, and VoiceOver | Cross-block selection across different table rows still needs a custom coordinator |
| Deterministic scroll anchoring and instant jump-to-message via exact cached heights | Maintaining two UI paradigms (SwiftUI shell + AppKit transcript cells) |

---

### Option 3: Background CoreText Display-List Engine ("Calculate Everything in Background, Views Only Draw")

**Concept:** The purest native macOS realization of "compute everything off-main, views only paint"—similar to how Telegram macOS and AsyncDisplayKit/Texture work.

**How it works:**
1. A background layout engine takes `(block, contentWidth, fontSize, theme)` and produces an immutable **`BlockLayoutSnapshot`** off the main thread:
   * **Prose & code:** Builds `NSAttributedString` → CoreText `CTFramesetter` / `CTFrame` (or `[CTLine]` + line origins + exact height) + precomputed `CGRect`s for inline code pills, blockquote cards, thematic breaks, diff line tints, and clickable link hit rects.
   * **Tables:** Precomputes column widths, cell `CTFrame`s, exact row heights, grid divider coordinates, and cell backgrounds into one immutable table layout struct.
   * **Math / Mermaid / inline images:** Pre-rasterized `CGImage` + exact bounds.
2. **Main thread only draws:** Each cell in an AppKit `NSTableView` (or custom virtualized `NSScrollView` document) is a thin `NSView` whose `draw(_:)` only executes `CTFrameDraw` / `CGContext.fill` / `CGContext.draw(image)`. Zero parsing, zero SwiftUI diffing, zero `NSLayoutManager` layout during scrolling.
3. **Text selection:** Either:
   * **Lazy `NSTextView` overlay** mounted only on the single block where the user begins clicking/dragging (classic Telegram macOS technique), or
   * **Native CoreText selection** via `CTLineGetStringIndexForPosition` + selection highlight rects (which can even span across multiple blocks in the document!).

| Pros | Cons |
| :--- | :--- |
| Near-zero main-thread CPU during 120Hz ProMotion scrolling | Highest custom AppKit/CoreText engineering effort |
| Very low memory footprint and instant height lookups (no scroll jumps) | Must implement or carefully bridge text selection, copy-as-Markdown, link cursors, and VoiceOver accessibility |
| Can enable true cross-block text selection if using a unified CoreText selection controller | Window resize / font-size / theme changes require background re-layout invalidation |

---

### Option 4: Offscreen Bitmap / Tile Baking + Lazy Interactive Promotion (Hybrid Add-on)

**Concept:** Can be layered on top of **Option 1, 2, or 3**. Treat completed (immutable) blocks like GPU-composited image tiles while scrolling, and promote a block to a live interactive view only when the user interacts with it.

**How it works:**
1. Once a block is completed (not streaming), render its static visual output into a Retina `CGImage` on a background thread (using CoreText / `CGContext` for prose, code, tables, math, and Mermaid).
2. While scrolling, the visible cell sets **`layer.contents = cgImage`**—the GPU composites a pre-rendered texture with zero text shaping, zero SwiftUI diffing, and zero `draw(_:)` path drawing on the main thread.
3. **Promote on interaction:** When the pointer clicks, drags to select text, or hovers an interactive control on a block, swap that *single* block to its live interactive view (`NSTextView`, buttons, horizontal pan) on the same frame.

| Pros | Cons |
| :--- | :--- |
| Absolute lowest possible scroll CPU (~1–3% at 120Hz) uniformly across prose, complex tables, and dense code | Requires a bounded LRU tile cache (e.g., 64–128 MB) to keep RAM under control |
| Uniform rendering pipeline regardless of how complex a table or code block is | Must re-bake visible/cached tiles on window resize, theme change, font zoom, or `⌘F` highlight |
| Pairs naturally with Option 2 or Option 3 | Live promoted view and baked bitmap must match pixel-for-pixel so there is no visible shift on click |

---

### Option 5: Single Unified `NSTextView` (TextKit 2) Document

**Concept:** Render the visible conversation window inside one TextKit 2 `NSTextView`, letting Apple's viewport-only text engine handle virtualization.

**How it works:**
1. Use a single `NSScrollView` + `NSTextView` backed by **TextKit 2** (`NSTextContentStorage` + `NSTextLayoutManager` + `NSTextViewportLayoutController`), which natively lays out only the text fragments currently inside the visible viewport.
2. Build `NSAttributedString` chunks on a background thread and insert/replace ranges as messages load or complete.
3. Embed non-prose blocks (code blocks, tables, Mermaid diagrams, display math, attachments, tool timelines) via **`NSTextAttachmentViewProvider`** so AppKit mounts those subviews only while they intersect the viewport.

| Pros | Cons |
| :--- | :--- |
| Native viewport-only layout gives very low scroll CPU for prose-heavy chats | TextKit 2 still has macOS quirks with large dynamic-height `NSTextAttachmentViewProvider`s and scroll-position stability |
| True seamless cross-block text selection across prose paragraphs, headings, lists, and quotes | Customizing user message bubbles, right-aligned layout, and hover action bars inside one `NSTextView` is awkward |
| Native macOS `⌘F` find bar (`usesFindBar = true`) and accessibility out of the box | Complex attachment subviews (tables/code) still need lightweight AppKit implementations to avoid scroll spikes |

---

### Option 6: Single Pooled `WKWebView` Transcript (HTML / CSS / DOM)

**Concept:** Keep the native macOS shell (sidebar, titlebar, composer, settings, quick chat, sheets) in SwiftUI/AppKit, and render only the chat transcript in a single pooled `WKWebView`.

**How it works:**
1. Pre-render Markdown, syntax highlighting (Shiki / Prism / highlight.js), LaTeX (KaTeX), and Mermaid SVG into HTML on a background thread or Web Worker.
2. Patch blocks into the DOM using CSS `content-visibility: auto; contain-intrinsic-size` or virtualized DOM rows.
3. WebKit's C++ layout engine and GPU-tiled compositor handle 120Hz scrolling in the separate WebContent process off the main app thread.
4. Bridge user actions (Copy, Retry, Edit, Save to Library, Message Details, MCP interactive cards) between JS and Swift via `WKScriptMessageHandler`.

| Pros | Cons |
| :--- | :--- |
| Effortless 120Hz scrolling with near-zero main-app CPU | Higher baseline RAM (~80–150 MB for the WebContent process) |
| Seamless cross-block text selection across prose, code, tables, and math | Swift ↔ JS bridge overhead for native popovers, context menus, and MCP elicitation cards |
| Crisp vector Mermaid (selectable text + smooth zoom), fast KaTeX, native `⌘F`, easy HTML/SVG artifact previews | Requires careful CSS/font/theme synchronization to preserve a genuinely native macOS feel |
| Directly closes multiple feature gaps listed in [chat-renderer.md](./chat-renderer.md) | Must pool/reuse one `WKWebView` to avoid cold-start flashes on chat switch |

---

## 3. Comparison Matrix

| Option | Scroll CPU (Main App) | Engineering Effort | Cross-Block Selection | Memory Footprint | Native macOS Feel |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **1. Block-level SwiftUI `List` + BG prep** | Low–Medium | Low | Within prose blocks | Low | Native |
| **2. Pure AppKit `NSTableView` + BG prep** | Very Low | Medium | Within prose blocks | Low | Native |
| **3. BG CoreText Display-List** | Near-Zero | High | Custom or lazy overlay | Very Low | Native |
| **4. Offscreen `CGImage` Baking (hybrid)** | Near-Zero | Medium–High | Via lazy promotion | Medium (bounded LRU) | Native |
| **5. Unified TextKit 2 `NSTextView`** | Very Low (prose) | High | Native across prose | Low | Native |
| **6. Pooled `WKWebView` Transcript** | Near-Zero | Medium | Native across all blocks | Higher (+80–150 MB) | Good (with CSS care) |

---

## 4. Decision Guide & Recommended Paths

1. **Best Pure-Native Long-Term Architecture → Option 2 + Option 3/4:**
   Move the transcript to an AppKit `NSTableView` of per-block rows with exact precomputed heights, compute all Markdown/CoreText/code/table layouts on a background actor, and optionally bake completed static blocks (especially tables and code) to `CGImage`s with lazy interactive promotion on click/select.
2. **Lowest-Risk Incremental Path → Option 1 First:**
   Split `List` rows to block granularity, make `MacSelectableMarkdownBuilder` `nonisolated` and prewarm it + syntax highlights in `MacAnswerContentParseCache`, and replace nested `NSHostingView` inside `MacHorizontalPassthroughScrollView` for code/tables. Measure with Instruments Time Profiler before deciding whether a full AppKit or CoreText rewrite is still needed.
3. **Best Feature-Completeness + 120Hz Scroll Trade-Off → Option 6 (`WKWebView`):**
   If seamless cross-block text selection across tables/code/prose, vector Mermaid, fast KaTeX, and sandboxed HTML/SVG artifacts are just as important as 120Hz scrolling—and ~100 MB WebContent RAM is acceptable—a single pooled `WKWebView` solves both scroll performance and several open renderer gaps in one move.

### Suggested Verification Before Committing (Instruments)
Before choosing between Option 1 vs. Options 2–4 vs. Option 6, capture a 10-second **Instruments → Time Profiler** trace while rapidly scrolling a finished conversation containing long prose, multiple code blocks, tables, and LaTeX to quantify the exact share of CPU spent in:
* `NSHostingView.fittingSize` / SwiftUI `AttributeGraph` (`MacShiftHorizontalClipView`, `List` row hosting)
* `MacSelectableMarkdownBuilder` / `NSLayoutManager` / `drawBackground`
* `MacMarkdownTableGrid` / `MacHighlightedCodeText` / `LaTeXSwiftUI`
