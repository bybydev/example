import Foundation

/// Deterministic 200-message synthetic stress-test conversation generator shared across
/// `BYOKChatRendererCoreTests`, iOS Developer Tools, and macOS Developer Tools.
///
/// Produces 200 messages (100 turns) with dense prose, 100+ code blocks, 50+ multi-column
/// Markdown tables, and rich inline/display LaTeX formulas — flattening to 1,100+ virtualized
/// `TranscriptBlock`s for 120Hz ProMotion Instruments profiling.
public enum TranscriptStressFixture {
  public static let stressConversationTitle = "Native Renderer 200-Message Stress Test"

  public static func make200MessageStressFixture() -> [TranscriptInputMessage] {
    var messages: [TranscriptInputMessage] = []
    messages.reserveCapacity(200)

    for turn in 0..<100 {
      let userID = String(format: "stress-msg-%03d-user", turn + 1)
      let assistantID = String(format: "stress-msg-%03d-assistant", turn + 1)

      messages.append(
        TranscriptInputMessage(
          id: userID,
          role: .user,
          markdown: userPrompt(for: turn),
          isStreaming: false
        )
      )
      messages.append(
        TranscriptInputMessage(
          id: assistantID,
          role: .assistant,
          markdown: assistantResponse(for: turn),
          isStreaming: false
        )
      )
    }

    return messages
  }

  private static func userPrompt(for turn: Int) -> String {
    switch turn % 5 {
    case 0:
      return "Turn #\(turn + 1): Explain how to design an O(log N) Fenwick height index for 120Hz scrolling, include Swift and Python code snippets, a complexity table, and the recurrence equations."
    case 1:
      return "Turn #\(turn + 1): Compare CoreText off-main layout vs SwiftUI List self-sizing on 1,000+ blocks with benchmark tables, matrix transforms, and code."
    case 2:
      return "Turn #\(turn + 1): Walk through coordinate-system parity between UIKit and flipped AppKit views with CoreText and SwaTex display math."
    case 3:
      return "Turn #\(turn + 1): Show a multi-column SQLite FTS5 + LRU cache telemetry schema, TypeScript query helpers, and key rollout invariants."
    default:
      return "Turn #\(turn + 1): Summarize streaming Markdown stabilization, inline LaTeX baseline alignment, and anchor preservation when resizing windows."
    }
  }

  private static func assistantResponse(for turn: Int) -> String {
    let section = turn + 1
    // Each turn yields 10 assistant blocks (5 prose + 2 code + 1 table + 2 math, or 5 prose + 3 code + 2 math)
    // plus 1 user bubble = 11 blocks/turn -> 1,100+ flattened blocks across 200 messages.
    let middleStructuredBlock = (turn % 2 == 0)
      ? tableSample(for: turn)
      : codeSample(for: turn + 1)

    return [
      """
      ## Section \(section): Block-Virtualized Transcript Architecture

      When rendering **200 messages** (`1,100+` flattened blocks) at **120Hz ProMotion** (frame budget `8.33 ms`), keeping *all* Markdown parsing, table sizing, and CoreText line breaking off the main thread is essential. Inline math like $E = mc^2$ and $\\mathcal{O}(\\log N)$ aligns directly on the text baseline alongside [CoreText documentation](https://developer.apple.com/documentation/coretext) and ~~self-sizing List row jitter~~.

      > Invariant \(section): Off-screen height refinements strictly above the first visible block adjust `contentOffset.y` by exact $\\Delta H$ inside the same layout transaction.
      """,
      codeSample(for: turn),
      """
      ### Prefix-Sum & Anchor Preservation Notes

      - Measure visible viewport + 1 screen immediately (**Tier 1**).
      - Prefetch ±3 screens on a bounded background actor pool (**Tier 2**).
      - Estimate distant blocks in $\\mathcal{O}(1)$ using deterministic character heuristics (**Tier 3**).
      """,
      mathSample(for: turn),
      """
      The transformation matrix above preserves identical top-left y-down drawing across UIKit `UIView` and AppKit `NSView(isFlipped: true)` while keeping CoreText glyphs upright.
      """,
      middleStructuredBlock,
      """
      ### Caching & Memory Bounds

      1. Quantize container width to `0.5pt` increments inside `LayoutKey` to prevent redundant misses during fractional layout passes.
      2. Share one bounded `TranscriptLayoutEngine` across retained conversations and cancel Tier 2 prefetch whenever `isActive == false`.
      """,
      mathSample(for: turn + 1),
      """
      ### Secondary Implementation Reference

      Below is the companion instrumentation snippet verifying reverse-fling cache hit rates above `95%` at width `\(640 + (turn % 7) * 20)pt` with inline expressions $\\frac{a + b}{c}$ and $\\sum_{i=1}^{n} h_i$.
      """,
      codeSample(for: turn + 2),
      """
      Summary for Turn \(section): Zero nested hosting views, deterministic `contentHash` keys, and O(log N) visible-range queries verified.
      """,
    ].joined(separator: "\n\n")
  }

  private static func codeSample(for variant: Int) -> String {
    switch variant % 4 {
    case 0:
      return """
      ```swift
      // Variant \(variant + 1) — O(log N) Fenwick prefix sum update
      public mutating func setHeight(_ newHeight: CGFloat, at index: Int) -> CGFloat {
        let delta = max(0, newHeight) - heights[index]
        guard delta != 0 else { return 0 }
        heights[index] += delta
        var cursor = index + 1
        while cursor <= heights.count {
          tree[cursor] += delta
          cursor += cursor & -cursor
        }
        return delta
      }
      ```
      """
    case 1:
      return """
      ```python
      # Variant \(variant + 1) — Frame budget percentile analyzer (wide line to exercise horizontal scroll in code cells)
      def summarize_frame_times(samples_ms: list[float], target_hz: int = 120) -> dict[str, float]:
          budget_ms = 1000.0 / float(target_hz)
          ordered = sorted(samples_ms)
          p95 = ordered[int(0.95 * (len(ordered) - 1))] if ordered else 0.0
          dropped = sum(1 for sample in ordered if sample > budget_ms)
          return {"p95_ms": round(p95, 3), "dropped_frames": float(dropped), "budget_ms": round(budget_ms, 3)}
      ```
      """
    case 2:
      return """
      ```sql
      -- Variant \(variant + 1) — Indexed conversation shard metrics query
      SELECT conversation_id, COUNT(*) AS block_count, ROUND(AVG(layout_ms), 3) AS avg_layout_ms, MAX(frame_height_pt) AS max_block_pt
      FROM transcript_layout_telemetry
      WHERE platform IN ('iOS', 'macOS') AND theme_revision = \((variant % 5) + 1)
      GROUP BY conversation_id
      ORDER BY avg_layout_ms ASC
      LIMIT 25;
      ```
      """
    default:
      return """
      ```typescript
      // Variant \(variant + 1) — Bounded LRU cache descriptor for renderer diagnostics
      export interface LayoutCacheStats {
        readonly entries: number;
        readonly capacity: number;
        readonly hitRatio: number;
        readonly lastTier1BatchDurationMs: number;
      }
      ```
      """
    }
  }

  private static func tableSample(for turn: Int) -> String {
    """
    | Stage (Turn \(turn + 1)) | Complexity | Target Budget | Thread | Cache Strategy |
    | :--- | :---: | ---: | :---: | :--- |
    | Flattening (`swift-markdown`) | `O(N)` | 1.8 ms | Background | Per-message `contentVersion` |
    | CoreText Shaping (`CTFrame`) | `O(L)` | 0.9 ms | Background | Bounded LRU (`LayoutKey`) |
    | Height Lookup (`Fenwick`) | `O(log N)` | 0.01 ms | Main | Live prefix tree |
    | Math Typesetting (`SwaTex`) | `O(G)` | 0.35 ms | Background | `FormulaCache.shared` |
    | Table Canvas Paint | `O(R·C)` | 0.6 ms | Main | Precomputed cell `CTFrame`s |
    """
  }

  private static func mathSample(for variant: Int) -> String {
    switch variant % 3 {
    case 0:
      return """
      $$
      \\begin{align}
      Y(i) &= \\sum_{k=0}^{i-1} h_k, \\quad \\forall i \\in \\mathbb{N} \\\\
      \\Delta y_{\\text{anchor}} &= \\begin{cases} \\Delta h_j & \\text{if } j < i_{\\text{visible}} \\\\ 0 & \\text{otherwise} \\end{cases}
      \\end{align}
      $$
      """
    case 1:
      return """
      $$
      \\mathbf{M}_{\\text{flip}} = \\begin{pmatrix} 1 & 0 & 0 \\\\ 0 & -1 & H \\\\ 0 & 0 & 1 \\end{pmatrix}, \\quad x' = \\frac{1}{\\sqrt{2\\pi\\sigma^2}} e^{-\\frac{(x-\\mu)^2}{2\\sigma^2}}
      $$
      """
    default:
      return """
      $$
      f(x) = \\begin{cases} x^2 + \\alpha x & x \\ge 0 \\\\ -\\sqrt{|x|} & x < 0 \\end{cases}, \\quad \\mathbb{E}[T_{\\text{frame}}] \\le 8.33\\,\\text{ms}
      $$
      """
    }
  }
}
