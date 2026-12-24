import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

private actor MockImageRendererProvider: ImageRendererProvider {
  private let validURLs: Set<String>
  private let validAttachmentIDs: Set<String>

  init(validURLs: Set<String> = [], validAttachmentIDs: Set<String> = []) {
    self.validURLs = validURLs
    self.validAttachmentIDs = validAttachmentIDs
  }

  func loadInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard validURLs.contains(urlString), let image = Self.makeTestCGImage(width: 400, height: 200) else {
      return nil
    }
    return RenderedImageAsset(
      image: SendableCGImage(image: image),
      pixelSize: CGSize(width: 400, height: 200)
    )
  }

  func loadAttachmentThumbnail(
    attachmentID: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard validAttachmentIDs.contains(attachmentID),
      let image = Self.makeTestCGImage(width: 200, height: 200)
    else { return nil }
    return RenderedImageAsset(
      image: SendableCGImage(image: image),
      pixelSize: CGSize(width: 200, height: 200)
    )
  }

  private static func makeTestCGImage(width: Int, height: Int) -> CGImage? {
    let bitmapInfo =
      CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let ctx = CGContext(
      data: nil,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: bitmapInfo
    ) else { return nil }
    ctx.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()
  }
}

struct Slice1FImagesAndAttachmentsTests {
  @Test func parserExtractsMarkdownDataURIAndHTMLImagesIgnoringCodeFences() {
    let markdown = """
    Intro paragraph.

    ![Revenue Chart](https://example.com/chart.png)

    ![Inline Pixel](data:image/png;base64,iVBORw0KGgo=)

    <img src="https://example.com/photo.jpg" alt="Sunset" />

    ```markdown
    ![Ignored In Code](https://example.com/ignored.png)
    ```

    Closing paragraph.
    """

    let blocks = BlockMarkdownParser.parseBlocks(markdown: markdown)
    let images = blocks.compactMap { block -> InlineImagePayload? in
      if case .inlineImage(let payload) = block { return payload }
      return nil
    }

    #expect(images.count == 3)
    #expect(images[0].urlString == "https://example.com/chart.png")
    #expect(images[0].altText == "Revenue Chart")
    #expect(images[1].urlString.hasPrefix("data:image/png;base64,"))
    #expect(images[1].altText == "Inline Pixel")
    #expect(images[2].urlString == "https://example.com/photo.jpg")
    #expect(images[2].altText == "Sunset")
  }

  @Test func flattenerEmitsUserAndAssistantAttachmentStrips() {
    let photo = TranscriptAttachmentItem(
      id: "att-photo",
      filename: "diagram.png",
      mimeType: "image/png",
      byteCount: 128_000,
      isImage: true
    )
    let pdf = TranscriptAttachmentItem(
      id: "att-pdf",
      filename: "report.pdf",
      mimeType: "application/pdf",
      byteCount: 450_000,
      isImage: false
    )

    let userWithTextAndMedia = TranscriptInputMessage(
      id: "u1",
      role: .user,
      markdown: "Please summarize these.",
      attachments: [photo, pdf]
    )
    let userBlocks = TranscriptFlattener.flattenMessage(userWithTextAndMedia)
    #expect(userBlocks.count == 2)
    if case .attachmentStrip(let strip) = userBlocks[0].kind {
      #expect(strip.isUserMessage)
      #expect(strip.items.count == 2)
    } else {
      Issue.record("Expected user attachmentStrip before userBubble")
    }
    if case .userBubble = userBlocks[1].kind {
      // Expected
    } else {
      Issue.record("Expected userBubble after attachmentStrip")
    }

    let attachmentOnlyUser = TranscriptInputMessage(
      id: "u2",
      role: .user,
      markdown: "   ",
      attachments: [photo]
    )
    let attachmentOnlyBlocks = TranscriptFlattener.flattenMessage(attachmentOnlyUser)
    #expect(attachmentOnlyBlocks.count == 1)
    if case .attachmentStrip(let strip) = attachmentOnlyBlocks[0].kind {
      #expect(strip.isUserMessage)
      #expect(strip.items.count == 1)
    } else {
      Issue.record("Expected single attachmentStrip for attachment-only user message")
    }

    let assistantWithFile = TranscriptInputMessage(
      id: "a1",
      role: .assistant,
      markdown: "Here is the exported file.",
      attachments: [pdf]
    )
    let assistantBlocks = TranscriptFlattener.flattenMessage(assistantWithFile)
    #expect(assistantBlocks.count == 2)
    if case .attachmentStrip(let strip) = assistantBlocks[1].kind {
      #expect(!strip.isUserMessage)
      #expect(strip.items.first?.id == "att-pdf")
    } else {
      Issue.record("Expected assistant attachmentStrip")
    }
  }

  @Test func layoutEngineMeasuresInlineImageAspectRatioFailureAndAttachmentStrips() async {
    let provider = MockImageRendererProvider(
      validURLs: ["https://example.com/wide.png"],
      validAttachmentIDs: ["att-img"]
    )
    let engine = TranscriptLayoutEngine(imageProvider: provider)
    let theme = TranscriptTheme.defaultLight

    let okBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "img-ok",
        role: .assistant,
        markdown: "![Wide](https://example.com/wide.png)"
      )
    ])
    let okSnapshot = await engine.layoutBlock(okBlocks[0], containerWidth: 432, theme: theme)
    if case .inlineImage(let data) = okSnapshot.payload {
      #expect(data.renderedImage != nil)
      #expect(!data.isFailed)
      #expect(abs(data.aspectRatio - 2.0) < 0.05)
      #expect(abs((data.cardRect.width / data.cardRect.height) - 2.0) < 0.1)
    } else {
      Issue.record("Expected inlineImage payload")
    }

    let failBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "img-fail",
        role: .assistant,
        markdown: "![Broken](https://example.com/missing.png)"
      )
    ])
    let failSnapshot = await engine.layoutBlock(failBlocks[0], containerWidth: 432, theme: theme)
    if case .inlineImage(let data) = failSnapshot.payload {
      #expect(data.renderedImage == nil)
      #expect(data.isFailed)
      #expect(data.fallbackFrame != nil)
      #expect(data.cardRect.height < 60)
    } else {
      Issue.record("Expected failed inlineImage payload")
    }

    let userStripBlocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "u-strip",
        role: .user,
        markdown: "",
        attachments: [
          TranscriptAttachmentItem(
            id: "att-img",
            filename: "shot.png",
            mimeType: "image/png",
            byteCount: 64_000,
            isImage: true
          ),
          TranscriptAttachmentItem(
            id: "att-doc",
            filename: "notes.txt",
            mimeType: "text/plain",
            byteCount: 2_048,
            isImage: false
          ),
        ]
      )
    ])
    let stripSnapshot = await engine.layoutBlock(userStripBlocks[0], containerWidth: 600, theme: theme)
    if case .attachmentStrip(let data) = stripSnapshot.payload {
      #expect(data.isUserMessage)
      #expect(data.tiles.count == 2)
      #expect(data.tiles[0].thumbnail != nil)
      #expect(data.tiles[1].titleFrame != nil)
      #expect(data.tiles[1].subtitleFrame != nil)
      // Right-aligned user strip sits flush with trailing 16pt inset.
      #expect(abs(data.stripRect.maxX - (600 - 16)) < 1.0)
    } else {
      Issue.record("Expected attachmentStrip payload")
    }
  }
}
