import CoreGraphics
import Foundation
import Testing

@testable import BYOKChatRendererCore

struct Slice1GArtifactsMCPAndAccessibilityTests {
  @Test func artifactPreviewDetectsHTMLSVGAndXMLWithSVGOnly() {
    #expect(ArtifactPreviewSupport.kind(for: "html", content: "<div>Hello</div>") == .html)
    #expect(ArtifactPreviewSupport.kind(for: "HTM", content: "<p>Hi</p>") == .html)
    #expect(ArtifactPreviewSupport.kind(for: "svg", content: "<svg viewBox='0 0 10 10'></svg>") == .svg)
    #expect(
      ArtifactPreviewSupport.kind(for: "xml", content: "<?xml version='1.0'?><svg></svg>") == .svg
    )
    #expect(ArtifactPreviewSupport.kind(for: "xml", content: "<root><item/></root>") == nil)
    #expect(ArtifactPreviewSupport.kind(for: "swift", content: "let x = 1") == nil)
    #expect(ArtifactPreviewSupport.kind(for: "html", content: "   \n  ") == nil)
  }

  @Test func artifactPreviewSandboxedDocumentInjectsStrictCSPAndColorScheme() {
    let html = ArtifactPreviewSupport.sandboxedDocument(
      for: "<html><head><title>Demo</title></head><body><h1>Hi</h1></body></html>",
      kind: .html,
      isDark: true
    )
    #expect(html.contains("Content-Security-Policy"))
    #expect(html.contains("default-src 'none'"))
    #expect(html.contains(#"name="color-scheme" content="dark""#))
    #expect(html.contains("<title>Demo</title>"))

    let svg = ArtifactPreviewSupport.sandboxedDocument(
      for: "<svg width='40' height='40'></svg>",
      kind: .svg,
      isDark: false
    )
    #expect(svg.contains("default-src 'none'"))
    #expect(svg.contains(#"name="color-scheme" content="light""#))
    #expect(svg.contains("<svg width='40' height='40'></svg>"))

    #expect(ArtifactPreviewSupport.isValidBrowsableURL(URL(string: "https://example.com")!))
    #expect(!ArtifactPreviewSupport.isValidBrowsableURL(URL(string: "javascript:alert(1)")!))
    #expect(!ArtifactPreviewSupport.isValidBrowsableURL(URL(string: "file:///etc/passwd")!))
  }

  @Test func codeBlockLayoutSwitchesCleanlyBetweenCodeAndArtifactPreview() async {
    let engine = TranscriptLayoutEngine()
    let message = TranscriptInputMessage(
      id: "artifact-msg",
      role: .assistant,
      markdown: """
      ```svg
      <svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="40"/></svg>
      ```
      """
    )
    let blocks = TranscriptFlattener.flattenMessage(message)
    guard let codeBlock = blocks.first(where: {
      if case .codeBlock = $0.kind { return true }
      return false
    }) else {
      Issue.record("Expected codeBlock for fenced SVG")
      return
    }

    let codeSnap = await engine.layoutBlock(
      codeBlock,
      containerWidth: 420,
      theme: .defaultDark,
      displayState: .default
    )
    guard case .codeBlock(let codeData) = codeSnap.payload else {
      Issue.record("Expected codeBlock layout payload")
      return
    }
    #expect(codeData.artifactKind == .svg)
    #expect(!codeData.isShowingPreview)
    #expect(codeData.previewRect == .zero)

    let previewState = BlockDisplayState(isShowingPreview: true)
    let previewSnap = await engine.layoutBlock(
      codeBlock,
      containerWidth: 420,
      theme: .defaultDark,
      displayState: previewState
    )
    guard case .codeBlock(let previewData) = previewSnap.payload else {
      Issue.record("Expected codeBlock preview layout payload")
      return
    }
    #expect(previewData.artifactKind == .svg)
    #expect(previewData.isShowingPreview)
    #expect(previewData.previewRect.height == ArtifactPreviewSupport.inlineHeight(for: .svg))
    #expect(!previewData.isCollapsible)
    #expect(codeSnap.key.expandedStateHash != previewSnap.key.expandedStateHash)
  }

  @Test func flattenerAndLayouterEmitInteractiveMCPCards() async {
    let msg = TranscriptInputMessage(id: "m1", role: .assistant, markdown: "Waiting for approval.")
    let approvalCard = TranscriptInteractiveCardDescriptor(
      id: "approval-1",
      estimatedHeight: 196,
      revision: 1
    )
    let elicitationCard = TranscriptInteractiveCardDescriptor(
      id: "elicitation-2",
      estimatedHeight: 280,
      revision: 2
    )

    var incremental = IncrementalTranscriptFlattener()
    let blocks = incremental.flatten([msg], interactiveCards: [approvalCard, elicitationCard])
    let cardBlocks = blocks.filter {
      if case .interactiveCard = $0.kind { return true }
      return false
    }
    #expect(cardBlocks.count == 2)
    #expect(cardBlocks[0].id.localKey == "card-approval-1")
    #expect(cardBlocks[1].id.localKey == "card-elicitation-2")
    #expect(cardBlocks[1].isMessageEnd)

    let engine = TranscriptLayoutEngine()
    let snap = await engine.layoutBlock(cardBlocks[1], containerWidth: 500, theme: .defaultLight)
    guard case .interactiveCard(let layout) = snap.payload else {
      Issue.record("Expected interactiveCard payload")
      return
    }
    #expect(layout.cardID == "elicitation-2")
    #expect(layout.cardRect.height == 280)
    #expect(layout.revision == 2)
  }

  @Test func rtlDetectionAndBidiProseLayoutHandleArabicAndHebrew() async {
    #expect(CoreTextLayouter.isStronglyRTL("مرحبا بالعالم"))
    #expect(CoreTextLayouter.isStronglyRTL("123 שלום עולם"))
    #expect(CoreTextLayouter.isStronglyRTL("🚀 مرحبا"))
    #expect(!CoreTextLayouter.isStronglyRTL("Hello مرحبا"))
    #expect(!CoreTextLayouter.isStronglyRTL("12345 !@#"))

    let rtlMessage = TranscriptInputMessage(
      id: "rtl-1",
      role: .assistant,
      markdown: """
      # عنوان رئيسي

      مرحبا بالعالم مع `code` و [رابط](https://example.com)

      > اقتباس عربي طويل
      """
    )
    let blocks = TranscriptFlattener.flattenMessage(rtlMessage)
    let engine = TranscriptLayoutEngine()
    var sawRTL = false
    var sawInlineCodePill = false
    var sawQuoteBar = false

    for block in blocks {
      let snap = await engine.layoutBlock(block, containerWidth: 390, theme: .defaultDark)
      if case .prose(let prose) = snap.payload {
        if prose.hasRTLText { sawRTL = true }
        for pill in prose.inlineCodePills {
          sawInlineCodePill = true
          #expect(pill.rect.width > 0)
          #expect(pill.rect.minX >= 0)
        }
        for bar in prose.quoteBars {
          sawQuoteBar = true
          #expect(bar.rect.minX > 200) // Trailing (right) edge for RTL blockquote!
        }
      }
    }
    #expect(sawRTL)
    #expect(sawInlineCodePill)
    #expect(sawQuoteBar)
  }

  @Test func selectionGeometryPreservesZWJEmojiAndMixedBidiBoundaries() {
    let text = "Hi 👨‍👩‍👧‍👦 family 🇺🇸 مرحبا"
    let ns = text as NSString
    let familyRange = ns.range(of: "👨‍👩‍👧‍👦")
    #expect(familyRange.length > 2)

    // Splitting inside the ZWJ family emoji snaps back to the whole grapheme cluster.
    let midSlice = NSRange(location: familyRange.location + 1, length: 2)
    let extracted = CoreTextSelectionGeometry.substring(in: midSlice, of: text)
    #expect(extracted == "👨‍👩‍👧‍👦")

    // Double-clicking inside "family" selects the full word.
    let famRange = ns.range(of: "family")
    let word = CoreTextSelectionGeometry.wordRange(at: famRange.location + 2, in: text)
    #expect(CoreTextSelectionGeometry.substring(in: word, of: text) == "family")

    // Double-clicking on an Arabic word selects the full Arabic word.
    let arabicRange = ns.range(of: "مرحبا")
    let arabicWord = CoreTextSelectionGeometry.wordRange(at: arabicRange.location + 1, in: text)
    #expect(CoreTextSelectionGeometry.substring(in: arabicWord, of: text) == "مرحبا")
  }

  @Test func accessibilityMetadataPopulatedForTablesTimelinesAndErrors() async {
    let engine = TranscriptLayoutEngine()
    let tableMsg = TranscriptInputMessage(
      id: "a11y-1",
      role: .assistant,
      markdown: """
      | Model | Latency |
      | :--- | ---: |
      | Fast | 12ms |
      """,
      status: .failed,
      errorMessage: "Rate limit exceeded",
      errorContext: "OpenAI · gpt-5",
      activityTimeline: TranscriptActivityTimelinePayload(
        steps: [
          .reasoning(id: "r1", text: "Checking options", isFinal: false),
          .toolCall(
            id: "t1",
            displayName: "Search Docs",
            argumentsJSON: "{}",
            resultJSON: nil,
            isError: true,
            roundNote: ""
          ),
        ],
        isStreaming: false,
        persistedDurationSeconds: 4
      )
    )

    let blocks = TranscriptFlattener.flattenMessage(tableMsg)
    var verifiedTable = false
    var verifiedTimeline = false
    var verifiedError = false

    for block in blocks {
      let snap = await engine.layoutBlock(block, containerWidth: 420, theme: .defaultLight)
      switch snap.payload {
      case .table(let table):
        #expect(table.headerTitles == ["Model", "Latency"])
        verifiedTable = true
      case .activityTimeline(let timeline):
        #expect(timeline.summaryText?.contains("Thought for 4s") == true)
        #expect(timeline.failureNote == "(1 failed)")
        verifiedTimeline = true
      case .messageError(let banner):
        #expect(banner.text == "Rate limit exceeded")
        #expect(banner.context == "OpenAI · gpt-5")
        verifiedError = true
      default:
        break
      }
    }

    #expect(verifiedTable)
    #expect(verifiedTimeline)
    #expect(verifiedError)
  }
}
