import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct StressFixtureTests {
  @Test func generates200MessagesFlatteningToOver1000BlocksAndCompletesTier1Layout() async {
    let messages = TranscriptStressFixture.make200MessageStressFixture()
    #expect(messages.count == 200)

    let blocks = TranscriptFlattener.flatten(messages)
    #expect(blocks.count >= 1_000)

    var codeCount = 0
    var tableCount = 0
    var mathCount = 0
    var userCount = 0
    var proseCount = 0

    for block in blocks {
      switch block.kind {
      case .userBubble: userCount += 1
      case .prose: proseCount += 1
      case .codeBlock: codeCount += 1
      case .table: tableCount += 1
      case .displayMath: mathCount += 1
      case .callout, .details, .footnotes, .activityTimeline, .mermaidDiagram, .inlineImage, .attachmentStrip, .interactiveCard, .messageError, .statusNotice, .messageActions: break
      }
    }

    #expect(userCount == 100)
    #expect(codeCount >= 40)
    #expect(tableCount >= 20)
    #expect(mathCount >= 20)
    #expect(proseCount >= 200)

    // Exercise Tier 3 estimated initialization + Tier 1 bottom-anchored viewport batch layout
    // under Swift 6 strict concurrency.
    let theme = TranscriptTheme.defaultLight
    let width: CGFloat = 680
    let estimatedHeights = blocks.map {
      TranscriptLayoutEngine.estimatedHeight(for: $0, containerWidth: width, theme: theme)
    }
    var heightIndex = FenwickHeightIndex(heights: estimatedHeights)
    #expect(heightIndex.count == blocks.count)
    #expect(heightIndex.totalHeight > 10_000)

    let engine = TranscriptLayoutEngine()
    let tier1Start = max(0, blocks.count - 36)
    let tier1Range = tier1Start..<blocks.count
    let snapshots = await engine.layoutRange(
      blocks,
      range: tier1Range,
      containerWidth: width,
      theme: theme
    )
    #expect(snapshots.count == tier1Range.count)

    for idx in tier1Range {
      let block = blocks[idx]
      guard let snapshot = snapshots[block.id] else {
        Issue.record("Missing Tier 1 snapshot for block \(block.id)")
        continue
      }
      #expect(snapshot.totalHeight > 10)
      heightIndex.setHeight(snapshot.totalHeight, at: idx)
    }

    let uniqueKeys = Set(
      tier1Range.map {
        TranscriptLayoutEngine.makeLayoutKey(
          for: blocks[$0],
          containerWidth: width,
          theme: theme
        )
      }
    )
    let stats = await engine.statistics()
    #expect(stats.cacheEntryCount == uniqueKeys.count)
  }
}
