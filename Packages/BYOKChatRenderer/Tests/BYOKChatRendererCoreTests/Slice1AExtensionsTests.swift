import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct Slice1AExtensionsTests {
  private struct StubHighlightProvider: HighlightProvider {
    func highlight(
      code: String,
      language: String?,
      theme: TranscriptTheme
    ) async -> [HighlightToken]? {
      guard code.utf16.count >= 4 else { return [] }
      return [
        HighlightToken(
          utf16Location: 0,
          utf16Length: 4,
          color: theme.accentRGBA,
          style: [.bold]
        )
      ]
    }
  }

  @Test func parsesAndMeasuresGFMCallouts() async {
    let markdown = """
    > [!WARNING]
    > Always verify **memory caps** before enabling tile baking.

    > [!TIP]
    > Use `FenwickHeightIndex` for O(log N) prefix updates.
    """

    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "callout-msg", role: .assistant, markdown: markdown)
    ])
    #expect(blocks.count == 2)

    if case .callout(let kind, let body) = blocks[0].kind {
      #expect(kind == .warning)
      #expect(!body.elements.isEmpty)
    } else {
      Issue.record("Expected .callout(.warning) at index 0")
    }

    if case .callout(let kind, _) = blocks[1].kind {
      #expect(kind == .tip)
    } else {
      Issue.record("Expected .callout(.tip) at index 1")
    }

    let engine = TranscriptLayoutEngine()
    for block in blocks {
      let snapshot = await engine.layoutBlock(block, containerWidth: 420, theme: .defaultLight)
      #expect(snapshot.totalHeight > 45)
      if case .callout(let data) = snapshot.payload {
        #expect(data.body != nil)
        #expect(data.accentBarRect.width > 0)
      } else {
        Issue.record("Expected .callout layout payload")
      }
    }
  }

  @Test func parsesAndTogglesCollapsibleDetailsHeight() async {
    let markdown = """
    <details>
    <summary>Benchmark Breakdown</summary>

    Detailed latency notes across **iPhone SE 2020** and **MacBook Air i3 2020**.
    </details>
    """

    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "details-msg", role: .assistant, markdown: markdown)
    ])
    #expect(blocks.count == 1)
    if case .details(let summary, let body, let isClosed) = blocks[0].kind {
      #expect(summary == "Benchmark Breakdown")
      #expect(isClosed)
      #expect(!body.elements.isEmpty)
    } else {
      Issue.record("Expected .details block")
    }

    let engine = TranscriptLayoutEngine()
    let collapsed = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: BlockDisplayState(isExpanded: false)
    )
    let expanded = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: BlockDisplayState(isExpanded: true)
    )
    #expect(expanded.totalHeight > collapsed.totalHeight + 16)
    #expect(collapsed.key != expanded.key)
  }

  @Test func parsesFootnotesAndGeneratesInlineFootnoteHitRects() async {
    let markdown = """
    CoreText runs safely off the main thread[^1] and pairs cleanly with SwaTex[^2].

    [^1]: CoreText `CTFramesetter` is immutable once created.
    [^2]: SwaTex uses pure Swift 6 without JavaScriptCore.
    """

    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "fn-msg", role: .assistant, markdown: markdown)
    ])
    #expect(blocks.count == 2)

    let engine = TranscriptLayoutEngine()
    let proseSnapshot = await engine.layoutBlock(blocks[0], containerWidth: 480, theme: .defaultLight)
    if case .prose(let data) = proseSnapshot.payload {
      #expect(data.footnoteHitRects.count == 2)
      #expect(data.footnoteHitRects[0].displayIndex == 1)
      #expect(data.footnoteHitRects[1].displayIndex == 2)
    } else {
      Issue.record("Expected .prose with footnote hit rects")
    }

    if case .footnotes(let items) = blocks[1].kind {
      #expect(items.count == 2)
      #expect(blocks[1].id.localKey == "footnotes")
    } else {
      Issue.record("Expected .footnotes block at index 1")
    }
    let fnSnapshot = await engine.layoutBlock(blocks[1], containerWidth: 480, theme: .defaultLight)
    #expect(fnSnapshot.totalHeight > 40)
  }

  @Test func streamingTailStabilizerClosesDanglingFencesAndInlineDelimiters() {
    let unclosedFence = """
    Intro line.

    ```swift
    let answer = 42
    """
    let stabilizedFence = StreamingTailStabilizer.stabilize(unclosedFence)
    #expect(stabilizedFence.hasSuffix("\n```"))

    let parsedFence = BlockMarkdownParser.parseBlocks(markdown: unclosedFence, isStreaming: true)
    #expect(parsedFence.count == 2)
    if case .codeBlock(let lang, let code) = parsedFence[1] {
      #expect(lang == "swift")
      #expect(code == "let answer = 42")
    } else {
      Issue.record("Expected stabilized unclosed fence to parse as .codeBlock")
    }

    let unclosedInline = "Streaming **bold with `code"
    let stabilizedInline = StreamingTailStabilizer.stabilize(unclosedInline)
    #expect(stabilizedInline == "Streaming **bold with `code`**")

    // Unclosed display math should remain untouched until the closing delimiter arrives.
    let unclosedMath = "$$\n\\frac{1}{"
    #expect(StreamingTailStabilizer.stabilize(unclosedMath) == unclosedMath)
  }

  @Test func codeBlockSupportsSoftWrapLineNumbersDiffTintingAndCollapse() async {
    let longLines = (1...30).map { i in
      "let line\(i) = \"This is a deliberately wide Swift line number \(i) that will wrap when soft-wrap mode is enabled.\""
    }.joined(separator: "\n")

    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "code-features",
        role: .assistant,
        markdown: "```swift\n\(longLines)\n```"
      )
    ])
    #expect(blocks.count == 1)

    let engine = TranscriptLayoutEngine(highlightProvider: StubHighlightProvider())

    let collapsed = await engine.layoutBlock(
      blocks[0],
      containerWidth: 360,
      theme: .defaultDark,
      displayState: BlockDisplayState(isExpanded: false, isSoftWrapped: false, showLineNumbers: true)
    )
    let expandedUnwrapped = await engine.layoutBlock(
      blocks[0],
      containerWidth: 360,
      theme: .defaultDark,
      displayState: BlockDisplayState(isExpanded: true, isSoftWrapped: false, showLineNumbers: true)
    )
    let expandedWrapped = await engine.layoutBlock(
      blocks[0],
      containerWidth: 360,
      theme: .defaultDark,
      displayState: BlockDisplayState(isExpanded: true, isSoftWrapped: true, showLineNumbers: true)
    )
    let noLineNumbers = await engine.layoutBlock(
      blocks[0],
      containerWidth: 360,
      theme: .defaultDark,
      displayState: BlockDisplayState(isExpanded: true, isSoftWrapped: false, showLineNumbers: false)
    )

    #expect(expandedUnwrapped.totalHeight > collapsed.totalHeight)
    #expect(expandedWrapped.totalHeight > expandedUnwrapped.totalHeight)

    if case .codeBlock(let collapsedData) = collapsed.payload,
      case .codeBlock(let expandedData) = expandedUnwrapped.payload,
      case .codeBlock(let wrappedData) = expandedWrapped.payload,
      case .codeBlock(let noNumbersData) = noLineNumbers.payload
    {
      #expect(collapsedData.isCollapsible)
      #expect(!collapsedData.isExpanded)
      #expect(collapsedData.footerHeight > 0)
      #expect(collapsedData.lineNumbers.count == CoreTextLayouter.codeCollapsedVisibleLines)

      #expect(expandedData.isExpanded)
      #expect(expandedData.lineNumbers.count == 30)
      #expect(expandedData.gutterWidth > 0)

      // Soft-wrapped code keeps exact logical line count (30) while fitting inside card width.
      #expect(wrappedData.lineNumbers.count == 30)
      #expect(wrappedData.horizontalContentWidth <= wrappedData.cardRect.width + 0.5)

      #expect(noNumbersData.gutterWidth == 0)
      #expect(noNumbersData.lineNumbers.isEmpty)
    } else {
      Issue.record("Expected .codeBlock layout payloads")
    }

    // Diff line tinting check
    let diffBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "diff-msg",
        role: .assistant,
        markdown: """
        ```diff
        @@ -1,2 +1,2 @@
        -let oldValue = 1
        +let newValue = 2
        ```
        """
      )
    ])
    let diffSnap = await engine.layoutBlock(diffBlocks[0], containerWidth: 400, theme: .defaultDark)
    if case .codeBlock(let diffData) = diffSnap.payload {
      #expect(diffData.diffLineTints.count == 2)
      #expect(diffData.diffLineTints.contains(where: { !$0.isAdded }))
      #expect(diffData.diffLineTints.contains(where: { $0.isAdded }))
    } else {
      Issue.record("Expected diff .codeBlock payload")
    }
  }
}
