import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct CoreTextLayouterTests {
  @Test func measuresNonZeroHeightsAcrossAllCoreBlockKinds() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let messages = [
      TranscriptInputMessage(id: "u1", role: .user, markdown: "Hello native CoreText renderer!"),
      TranscriptInputMessage(
        id: "a1",
        role: .assistant,
        markdown: """
        # Architecture Heading

        A paragraph with **bold**, *italic*, `inlineCode()`, $E = mc^2$, and [Apple](https://apple.com).

        - First bullet point with details
        - Second bullet point

        ```swift
        struct FastCell {
          let id: Int
        }
        ```

        | Column A | Column B | Column C |
        | :--- | :---: | ---: |
        | Alpha | Beta | 120 |
        | Gamma | Delta | 240 |

        $$
        \\sum_{i=1}^{n} i = \\frac{n(n+1)}{2}
        $$
        """
      ),
    ]

    let blocks = TranscriptFlattener.flatten(messages)
    #expect(blocks.count == 5)

    for block in blocks {
      let snapshot = await engine.layoutBlock(block, containerWidth: 420, theme: theme)
      #expect(snapshot.totalHeight > 20)
    }
  }

  @Test func narrowerWidthIncreasesWrappedProseHeight() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let longParagraph = String(
      repeating: "CoreText measures line breaks deterministically off the main thread. ",
      count: 10
    )
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "wrap-test", role: .assistant, markdown: longParagraph)
    ])
    #expect(blocks.count == 1)

    let wide = await engine.layoutBlock(blocks[0], containerWidth: 720, theme: theme)
    let narrow = await engine.layoutBlock(blocks[0], containerWidth: 280, theme: theme)
    #expect(narrow.totalHeight > wide.totalHeight)
  }

  @Test func layoutKeyCacheHitsOnRepeatedRequests() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultDark
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "cache-test",
        role: .assistant,
        markdown: "Cached layout verification with `LayoutKey` and **CoreText**."
      )
    ])
    let block = blocks[0]

    let first = await engine.layoutBlock(block, containerWidth: 500, theme: theme)
    let second = await engine.layoutBlock(block, containerWidth: 500, theme: theme)
    #expect(first.totalHeight == second.totalHeight)
    #expect(first.key == second.key)

    let stats = await engine.statistics()
    #expect(stats.cacheMisses == 1)
    #expect(stats.cacheHits == 1)
    #expect(stats.cacheEntryCount == 1)
  }

  @Test func anchorPreservationDeltaOnlyAdjustsForAboveViewportRefinements() {
    var index = FenwickHeightIndex(heights: [100, 100, 100, 100, 100])
    let firstVisible = 3

    // Block strictly above viewport grows by +35pt -> shift contentOffset.y by +35pt.
    let aboveDelta = index.setHeight(135, at: 1)
    let adjustAbove = FenwickHeightIndex.anchorOffsetDelta(
      updatedIndex: 1,
      heightDelta: aboveDelta,
      firstVisibleIndex: firstVisible
    )
    #expect(adjustAbove == 35)

    // Block at or below viewport grows by +50pt -> zero anchor shift.
    let belowDelta = index.setHeight(150, at: 3)
    let adjustBelow = FenwickHeightIndex.anchorOffsetDelta(
      updatedIndex: 3,
      heightDelta: belowDelta,
      firstVisibleIndex: firstVisible
    )
    #expect(adjustBelow == 0)
  }

  @Test func userBubbleLongMessageCollapsesAndExpands() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let longLines = (1...18).map { "Line \($0): Testing long user message collapse parity." }.joined(separator: "\n")
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "u-long", role: .user, markdown: longLines)
    ])
    #expect(blocks.count == 1)

    let collapsed = await engine.layoutBlock(blocks[0], containerWidth: 420, theme: theme)
    let expanded = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: theme,
      displayState: BlockDisplayState(isExpanded: true)
    )

    if case .userBubble(let cData) = collapsed.payload,
      case .userBubble(let eData) = expanded.payload
    {
      #expect(cData.isLong)
      #expect(!cData.isExpanded)
      #expect(cData.toggleRect != nil)
      #expect(cData.toggleFrame != nil)
      #expect(cData.cornerRadius == 20)
      #expect(eData.isLong)
      #expect(eData.isExpanded)
      #expect(eData.toggleRect != nil)
      #expect(expanded.totalHeight > collapsed.totalHeight)
    } else {
      Issue.record("Expected userBubble payload")
    }
  }

  @Test func userBubbleDetectsHTTPURLHitRects() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "u-url",
        role: .user,
        markdown: "Please check https://example.com/docs for details."
      )
    ])
    #expect(blocks.count == 1)

    let snapshot = await engine.layoutBlock(blocks[0], containerWidth: 420, theme: theme)
    if case .userBubble(let data) = snapshot.payload {
      #expect(!data.linkHitRects.isEmpty)
      #expect(data.linkHitRects.contains { $0.urlString == "https://example.com/docs" })
    } else {
      Issue.record("Expected userBubble payload")
    }
  }

  @Test func tableCollapsesOverTwelveRowsAndExportsMarkdownAndTSV() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let bodyLines = (1...16).map { "| Row \($0) | Value \($0) |" }.joined(separator: "\n")
    let markdown = """
    | Name | Metric |
    | :--- | ---: |
    \(bodyLines)
    """
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "t-long", role: .assistant, markdown: markdown)
    ])
    guard let tableBlock = blocks.first(where: {
      if case .table = $0.kind { return true }
      return false
    }) else {
      Issue.record("Expected table block")
      return
    }

    let collapsed = await engine.layoutBlock(tableBlock, containerWidth: 500, theme: theme)
    let expanded = await engine.layoutBlock(
      tableBlock,
      containerWidth: 500,
      theme: theme,
      displayState: BlockDisplayState(isExpanded: true)
    )

    if case .table(let cData) = collapsed.payload,
      case .table(let eData) = expanded.payload
    {
      #expect(cData.columnCount == 2)
      #expect(cData.totalRowCount == 16)
      #expect(cData.displayedRowCount == 12)
      #expect(cData.isCollapsible)
      #expect(!cData.isExpanded)
      #expect(cData.headerHeight == TableLayouter.headerBarHeight)
      #expect(cData.footerHeight == TableLayouter.footerBarHeight)
      #expect(cData.markdownText.contains("| Name | Metric |"))
      #expect(cData.tsvText.contains("Name\tMetric"))
      #expect(eData.displayedRowCount == 16)
      #expect(eData.isExpanded)
      #expect(expanded.totalHeight > collapsed.totalHeight)
    } else {
      Issue.record("Expected table payload")
    }
  }

  @Test func tableRendersInlineMathInsideCells() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let markdown = """
    | Formula | Description |
    | :--- | :--- |
    | $E = mc^2$ | Mass-energy equivalence |
    """
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "t-math", role: .assistant, markdown: markdown)
    ])
    guard let tableBlock = blocks.first(where: {
      if case .table = $0.kind { return true }
      return false
    }) else {
      Issue.record("Expected table block")
      return
    }

    let snapshot = await engine.layoutBlock(tableBlock, containerWidth: 500, theme: theme)
    if case .table(let data) = snapshot.payload {
      let firstCell = data.bodyRows.first?.first
      #expect(firstCell != nil)
      #expect(!(firstCell?.inlineMathPlacements.isEmpty ?? true))
    } else {
      Issue.record("Expected table payload")
    }
  }

  @Test func singleDigitInlineCitationPillIsCircular() async {
    let engine = TranscriptLayoutEngine()
    let theme = TranscriptTheme.defaultLight
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "cite-pill",
        role: .assistant,
        markdown: "Verified result [1](https://example.com) in production."
      )
    ])
    #expect(blocks.count == 1)

    let snapshot = await engine.layoutBlock(blocks[0], containerWidth: 420, theme: theme)
    if case .prose(let data) = snapshot.payload {
      #expect(data.inlineCitationChips.count == 1)
      if let chip = data.inlineCitationChips.first {
        #expect(abs(chip.rect.width - chip.rect.height) <= 0.5)
      }
    } else {
      Issue.record("Expected prose payload")
    }
  }
}
