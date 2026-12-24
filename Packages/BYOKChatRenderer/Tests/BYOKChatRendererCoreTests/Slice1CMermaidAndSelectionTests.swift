import CoreGraphics
import Foundation
import Testing

@testable import BYOKChatRendererCore

struct Slice1CMermaidAndSelectionTests {
  private actor StubDiagramProvider: DiagramProvider {
    private(set) var callCount = 0

    func renderMermaid(
      source: String,
      theme: TranscriptTheme,
      scale: CGFloat
    ) async -> RenderedDiagramImage? {
      callCount += 1
      let width = 160
      let height = 80
      let bitmapInfo =
        CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
      guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo
      ),
        let cgImage = context.makeImage()
      else { return nil }
      return RenderedDiagramImage(
        image: SendableCGImage(image: cgImage),
        pointSize: CGSize(width: 320, height: 160)
      )
    }

    func totalCalls() -> Int { callCount }
  }

  @Test func parsesMermaidFencesAndSkipsRasterizationWhileStreamingOrShowingSource() async {
    let markdown = """
    Architecture overview:

    ```mermaid
    flowchart LR
      A[Parser] --> B[CoreText]
    ```
    """

    let streamingBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "m-stream", role: .assistant, markdown: markdown, isStreaming: true)
    ])
    #expect(streamingBlocks.count == 2)
    guard case .mermaidDiagram(let src) = streamingBlocks[1].kind else {
      Issue.record("Expected .mermaidDiagram block for fenced mermaid")
      return
    }
    #expect(src.contains("flowchart LR"))

    let provider = StubDiagramProvider()
    let engine = TranscriptLayoutEngine(diagramProvider: provider)

    // Streaming tail must NOT trigger off-main Mermaid rasterization.
    let streamingSnapshot = await engine.layoutBlock(
      streamingBlocks[1],
      containerWidth: 480,
      theme: .defaultLight
    )
    #expect(await provider.totalCalls() == 0)
    if case .mermaidDiagram(let data) = streamingSnapshot.payload {
      #expect(data.renderedImage == nil)
      #expect(data.fallbackFrame != nil)
      #expect(data.isStreaming)
    } else {
      Issue.record("Expected .mermaidDiagram layout payload")
    }

    // Completed block renders via DiagramProvider and caches aspect-fit geometry.
    let completedBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "m-done", role: .assistant, markdown: markdown, isStreaming: false)
    ])
    let renderedSnapshot = await engine.layoutBlock(
      completedBlocks[1],
      containerWidth: 480,
      theme: .defaultLight
    )
    #expect(await provider.totalCalls() == 1)
    if case .mermaidDiagram(let data) = renderedSnapshot.payload {
      #expect(data.renderedImage != nil)
      #expect(!data.isShowingSource)
      #expect(data.contentRect.height >= 134)
    } else {
      Issue.record("Expected rendered .mermaidDiagram layout payload")
    }

    // Toggling to Source switches to fallbackFrame without calling DiagramProvider again.
    let sourceSnapshot = await engine.layoutBlock(
      completedBlocks[1],
      containerWidth: 480,
      theme: .defaultLight,
      displayState: BlockDisplayState(isShowingSource: true)
    )
    #expect(await provider.totalCalls() == 1)
    #expect(sourceSnapshot.key != renderedSnapshot.key)
    if case .mermaidDiagram(let data) = sourceSnapshot.payload {
      #expect(data.renderedImage == nil)
      #expect(data.isShowingSource)
      #expect(data.fallbackFrame != nil)
    } else {
      Issue.record("Expected source-mode .mermaidDiagram layout payload")
    }
  }

  @Test func computesCoreTextSelectionRectsWordRangesAndCleanSubstrings() async {
    let markdown = "Native CoreText selection supports **word** and paragraph ranges smoothly."
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(id: "sel-msg", role: .assistant, markdown: markdown)
    ])
    #expect(blocks.count == 1)

    let engine = TranscriptLayoutEngine()
    let snapshot = await engine.layoutBlock(blocks[0], containerWidth: 420, theme: .defaultLight)
    guard case .prose(let prose) = snapshot.payload else {
      Issue.record("Expected .prose payload")
      return
    }

    #expect(prose.plainText.contains("CoreText"))

    let wordRange = CoreTextSelectionGeometry.wordRange(at: 8, in: prose.plainText)
    let word = CoreTextSelectionGeometry.substring(in: wordRange, of: prose.plainText)
    #expect(word == "CoreText")

    let rects = CoreTextSelectionGeometry.selectionRects(
      for: wordRange,
      in: prose.frame,
      textOrigin: prose.textOrigin
    )
    #expect(!rects.isEmpty)
    #expect(rects[0].width > 20)
    #expect(rects[0].height > 10)

    let hitPoint = CGPoint(x: rects[0].midX, y: rects[0].midY)
    let hitIndex = CoreTextSelectionGeometry.characterIndex(
      at: hitPoint,
      in: prose.frame,
      textOrigin: prose.textOrigin
    )
    #expect(hitIndex != nil)
    if let hitIndex {
      #expect(hitIndex >= wordRange.location && hitIndex <= wordRange.location + wordRange.length)
    }

    // Object replacement placeholders (inline math/citations) must be stripped on copy.
    let stripped = CoreTextSelectionGeometry.substring(
      in: NSRange(location: 0, length: 7),
      of: "abc\u{FFFC}def"
    )
    #expect(stripped == "abcdef")
  }
}
