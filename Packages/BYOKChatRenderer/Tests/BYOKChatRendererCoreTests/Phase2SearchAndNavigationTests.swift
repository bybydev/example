import CoreGraphics
import Foundation
import Testing

@testable import BYOKChatRendererCore

struct Phase2SearchAndNavigationTests {
  @Test func searchIndexFindsCaseAndDiacriticInsensitiveMatchesAcrossBlockKinds() {
    let messages = [
      TranscriptInputMessage(
        id: "m-user",
        role: .user,
        markdown: "Please explain Café caching and cache keys."
      ),
      TranscriptInputMessage(
        id: "m-assistant",
        role: .assistant,
        markdown: """
        Here is how **cache** invalidation works:

        ```swift
        let cacheKey = makeCacheKey()
        ```

        | Layer | Policy |
        | :--- | :--- |
        | Memory | LRU Cache |
        | Disk | Stale Cache |

        > [!NOTE]
        > Keep the cafe cache bounded.
        """
      ),
    ]

    let blocks = TranscriptFlattener.flatten(messages)
    let index = TranscriptSearchEngine.index(query: "cache", in: blocks)

    #expect(!index.isEmpty)
    // User message has 1 match ("cache" in "cache keys")
    #expect(index.matchesByMessageID["m-user"]?.count == 1)
    // Assistant message has matches across prose, codeBlock, table (2 cells), and callout
    let assistantMatches = index.matchesByMessageID["m-assistant"] ?? []
    #expect(assistantMatches.count == 6)

    // Occurrence mapping resolves each occurrence to the exact owning block
    let firstAssistant = index.resolveMatch(messageID: "m-assistant", occurrenceInMessage: 0)
    let lastAssistant = index.resolveMatch(messageID: "m-assistant", occurrenceInMessage: 5)
    #expect(firstAssistant != nil)
    #expect(lastAssistant != nil)
    #expect(firstAssistant?.blockID != lastAssistant?.blockID)

    // Diacritic-insensitive search ("cafe" matches "Café" and "cafe")
    let cafeIndex = TranscriptSearchEngine.index(query: "cafe", in: blocks)
    #expect(cafeIndex.matches.count == 2)
  }

  @Test func coreTextHighlightRectsAndVerticalOffsetsWorkForProseCodeAndTables() async {
    let message = TranscriptInputMessage(
      id: "m-1",
      role: .assistant,
      markdown: """
      First line without target.
      Second line with Needle one and needle two.

      ```swift
      let a = 1
      let needle = 42
      ```

      | Key | Value |
      | :--- | :--- |
      | Alpha | Needle |
      """
    )

    let blocks = TranscriptFlattener.flattenMessage(message)
    let index = TranscriptSearchEngine.index(query: "needle", in: blocks)
    #expect(index.matches.count == 4)

    let engine = TranscriptLayoutEngine()
    let activeState = TranscriptSearchState(
      query: "needle",
      activeMessageID: "m-1",
      activeOccurrenceInMessage: 1
    )

    var verifiedProse = false
    var verifiedCode = false
    var verifiedTable = false

    for block in blocks {
      let ctx = index.blockContext(for: block, state: activeState)
      guard ctx.isActive else { continue }
      let snap = await engine.layoutBlock(block, containerWidth: 420, theme: .defaultDark)

      switch snap.payload {
      case .prose(let prose):
        let highlights = TranscriptSearchEngine.highlightRects(
          for: ctx,
          in: prose.frame,
          plainText: prose.plainText,
          textOrigin: prose.textOrigin
        )
        #expect(highlights.count == 2)
        #expect(highlights.filter(\.isActive).count == 1)
        let y = TranscriptSearchEngine.verticalOffset(for: ctx, in: snap.payload)
        #expect(y != nil && y! > 0)
        verifiedProse = true

      case .codeBlock(let code):
        let highlights = TranscriptSearchEngine.highlightRects(
          for: ctx,
          in: code.frame,
          plainText: code.code,
          textOrigin: CGPoint(x: code.textInsets.leading, y: code.textInsets.top)
        )
        #expect(highlights.count == 1)
        #expect(highlights.allSatisfy { !$0.isActive })
        let y = TranscriptSearchEngine.verticalOffset(for: ctx, in: snap.payload)
        #expect(y != nil && y! > code.headerHeight)
        verifiedCode = true

      case .table(let table):
        let highlights = TranscriptSearchEngine.tableHighlightRects(for: ctx, in: table)
        #expect(highlights.count == 1)
        let y = TranscriptSearchEngine.verticalOffset(for: ctx, in: snap.payload)
        #expect(y != nil && y! > table.headerHeight)
        verifiedTable = true

      default:
        break
      }
    }

    #expect(verifiedProse)
    #expect(verifiedCode)
    #expect(verifiedTable)
  }

  @Test func themeFontSizeChangeProducesDistinctLayoutKeysAndHeights() async {
    let engine = TranscriptLayoutEngine()
    let message = TranscriptInputMessage(
      id: "zoom-1",
      role: .assistant,
      markdown: "Adjustable typography should smoothly re-layout paragraphs at any zoom level across long lines of reading text."
    )
    let blocks = TranscriptFlattener.flattenMessage(message)
    guard let proseBlock = blocks.first else {
      Issue.record("Expected prose block")
      return
    }

    let smallTheme = TranscriptTheme(
      revision: 1,
      isDark: false,
      baseFontSize: 13,
      textPrimaryRGBA: TranscriptTheme.defaultLight.textPrimaryRGBA,
      textSecondaryRGBA: TranscriptTheme.defaultLight.textSecondaryRGBA,
      surfaceRGBA: TranscriptTheme.defaultLight.surfaceRGBA,
      codeBackgroundRGBA: TranscriptTheme.defaultLight.codeBackgroundRGBA,
      inlineCodeBackgroundRGBA: TranscriptTheme.defaultLight.inlineCodeBackgroundRGBA,
      borderRGBA: TranscriptTheme.defaultLight.borderRGBA,
      accentRGBA: TranscriptTheme.defaultLight.accentRGBA,
      userBubbleBackgroundRGBA: TranscriptTheme.defaultLight.userBubbleBackgroundRGBA
    )
    let largeTheme = TranscriptTheme(
      revision: 2,
      isDark: false,
      baseFontSize: 20,
      textPrimaryRGBA: TranscriptTheme.defaultLight.textPrimaryRGBA,
      textSecondaryRGBA: TranscriptTheme.defaultLight.textSecondaryRGBA,
      surfaceRGBA: TranscriptTheme.defaultLight.surfaceRGBA,
      codeBackgroundRGBA: TranscriptTheme.defaultLight.codeBackgroundRGBA,
      inlineCodeBackgroundRGBA: TranscriptTheme.defaultLight.inlineCodeBackgroundRGBA,
      borderRGBA: TranscriptTheme.defaultLight.borderRGBA,
      accentRGBA: TranscriptTheme.defaultLight.accentRGBA,
      userBubbleBackgroundRGBA: TranscriptTheme.defaultLight.userBubbleBackgroundRGBA
    )

    let smallSnap = await engine.layoutBlock(proseBlock, containerWidth: 360, theme: smallTheme)
    let largeSnap = await engine.layoutBlock(proseBlock, containerWidth: 360, theme: largeTheme)
    #expect(smallSnap.key != largeSnap.key)
    #expect(largeSnap.totalHeight > smallSnap.totalHeight)
  }
}
