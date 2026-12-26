import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import BYOKchatProviderCore

@Suite("Provider-aware attachment preparation")
struct AttachmentPreparationTests {
  // MARK: - Helpers (Zero External Dependencies — Compatible with iOS Xcode Tests)

  private func makeTempDirectory() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-attach-prep-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  private func makePDF(pages: [String]) -> Data {
    let mutableData = CFDataCreateMutable(nil, 0)!
    let consumer = CGDataConsumer(data: mutableData)!
    var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
    let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)!
    let font = CTFontCreateWithName("Helvetica" as CFString, 14, nil)
    let attributes: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): font,
    ]
    for pageText in pages {
      context.beginPDFPage(nil)
      let attributed = NSAttributedString(string: pageText, attributes: attributes)
      let framesetter = CTFramesetterCreateWithAttributedString(attributed)
      let path = CGPath(rect: CGRect(x: 50, y: 50, width: 512, height: 692), transform: nil)
      let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, nil)
      CTFrameDraw(frame, context)
      context.endPDFPage()
    }
    context.closePDF()
    return mutableData as Data
  }

  private func makeNoisyPNG(width: Int, height: Int) throws -> Data {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bytesPerRow = width * 4
    var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
    var state: UInt64 = 0xCAFE_BABE_1234_5678
    for i in stride(from: 0, to: pixels.count, by: 4) {
      state = state &* 6364136223846793005 &+ 1442695040888963407
      pixels[i] = UInt8((state >> 24) & 0xFF)
      pixels[i + 1] = UInt8((state >> 32) & 0xFF)
      pixels[i + 2] = UInt8((state >> 40) & 0xFF)
      pixels[i + 3] = 255
    }
    let cgImage: CGImage = try pixels.withUnsafeMutableBytes { raw in
      let baseAddress = try #require(raw.baseAddress)
      let context = try #require(
        CGContext(
          data: baseAddress,
          width: width,
          height: height,
          bitsPerComponent: 8,
          bytesPerRow: bytesPerRow,
          space: colorSpace,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
      )
      return try #require(context.makeImage())
    }
    let output = NSMutableData()
    let destination = try #require(
      CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
    )
    CGImageDestinationAddImage(destination, cgImage, nil)
    #expect(CGImageDestinationFinalize(destination) == true)
    return output as Data
  }

  private func makeStoredZIP(entries: [(name: String, contents: String)]) -> Data {
    func appendUInt16(_ value: UInt16, to data: inout Data) {
      var le = value.littleEndian
      withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
    func appendUInt32(_ value: UInt32, to data: inout Data) {
      var le = value.littleEndian
      withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
    func crc32(_ data: Data) -> UInt32 {
      var crc: UInt32 = 0xFFFF_FFFF
      for byte in data {
        crc ^= UInt32(byte)
        for _ in 0..<8 {
          crc = (crc & 1) != 0 ? ((crc >> 1) ^ 0xEDB8_8320) : (crc >> 1)
        }
      }
      return crc ^ 0xFFFF_FFFF
    }

    var archive = Data()
    var centralDirectory = Data()

    for entry in entries {
      let nameData = Data(entry.name.utf8)
      let contentData = Data(entry.contents.utf8)
      let crc = crc32(contentData)
      let size = UInt32(contentData.count)
      let localOffset = UInt32(archive.count)

      // Local File Header (30 bytes + filename + payload)
      appendUInt32(0x0403_4B50, to: &archive)
      appendUInt16(20, to: &archive)
      appendUInt16(0, to: &archive)
      appendUInt16(0, to: &archive) // STORE
      appendUInt16(0, to: &archive)
      appendUInt16(0, to: &archive)
      appendUInt32(crc, to: &archive)
      appendUInt32(size, to: &archive)
      appendUInt32(size, to: &archive)
      appendUInt16(UInt16(nameData.count), to: &archive)
      appendUInt16(0, to: &archive)
      archive.append(nameData)
      archive.append(contentData)

      // Central Directory Header (46 bytes + filename)
      appendUInt32(0x0201_4B50, to: &centralDirectory)
      appendUInt16(20, to: &centralDirectory)
      appendUInt16(20, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory) // STORE
      appendUInt16(0, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt32(crc, to: &centralDirectory)
      appendUInt32(size, to: &centralDirectory)
      appendUInt32(size, to: &centralDirectory)
      appendUInt16(UInt16(nameData.count), to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt16(0, to: &centralDirectory)
      appendUInt32(0, to: &centralDirectory)
      appendUInt32(localOffset, to: &centralDirectory)
      centralDirectory.append(nameData)
    }

    let cdOffset = UInt32(archive.count)
    let cdSize = UInt32(centralDirectory.count)
    let count = UInt16(entries.count)
    archive.append(centralDirectory)

    // End of Central Directory (22 bytes)
    appendUInt32(0x0605_4B50, to: &archive)
    appendUInt16(0, to: &archive)
    appendUInt16(0, to: &archive)
    appendUInt16(count, to: &archive)
    appendUInt16(count, to: &archive)
    appendUInt32(cdSize, to: &archive)
    appendUInt32(cdOffset, to: &archive)
    appendUInt16(0, to: &archive)

    return archive
  }

  private func makeDOCX(paragraphs: [String]) -> Data {
    let body = paragraphs.map { "<w:p><w:r><w:t>\($0)</w:t></w:r></w:p>" }.joined()
    let documentXML = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
        <w:body>\(body)</w:body>
      </w:document>
      """
    let contentTypes = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
      </Types>
      """
    return makeStoredZIP(entries: [
      ("[Content_Types].xml", contentTypes),
      ("word/document.xml", documentXML),
    ])
  }

  private func makeEPUB(
    title: String,
    creator: String = "Alex Rivera",
    publisher: String = "BYOK Press",
    chapterTitle: String,
    body: String
  ) -> Data {
    let containerXML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
        <rootfiles>
          <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
        </rootfiles>
      </container>
      """
    let opfXML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
        <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
          <dc:identifier id="uid">urn:uuid:epub-test</dc:identifier>
          <dc:title>\(title)</dc:title>
          <dc:creator>\(creator)</dc:creator>
          <dc:publisher>\(publisher)</dc:publisher>
          <dc:language>en</dc:language>
        </metadata>
        <manifest>
          <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
        </manifest>
        <spine><itemref idref="ch1"/></spine>
      </package>
      """
    let ch1 = """
      <?xml version="1.0" encoding="UTF-8"?>
      <html xmlns="http://www.w3.org/1999/xhtml">
        <head><title>\(chapterTitle)</title></head>
        <body><h1>\(chapterTitle)</h1><p>\(body)</p></body>
      </html>
      """
    return makeStoredZIP(entries: [
      ("mimetype", "application/epub+zip"),
      ("META-INF/container.xml", containerXML),
      ("OEBPS/content.opf", opfXML),
      ("OEBPS/ch1.xhtml", ch1),
    ])
  }

  // MARK: - Tests

  @Test("Swift code and UTF-16 CSV with octet-stream MIME succeed on Anthropic")
  func codeAndUTF16CSVSucceedOnAnthropic() async throws {
    let swiftData = Data("struct AppState { let count: Int }\n".utf8)
    let csvSource = "Plan,Price\nPro,19\nFree,0"
    var utf16CSV = Data([0xFF, 0xFE])
    utf16CSV.append(try #require(csvSource.data(using: .utf16LittleEndian)))

    let swiftAttachment = ChatAttachment(
      id: "swift-1",
      kind: .file,
      filename: "AppState.swift",
      mimeType: "application/octet-stream",
      data: swiftData
    )
    let csvAttachment = ChatAttachment(
      id: "csv-1",
      kind: .file,
      filename: "pricing.csv",
      mimeType: "application/octet-stream",
      data: utf16CSV
    )

    let conversation = ChatConversation(
      providerID: BuiltInProviders.anthropicID,
      accountID: "acc",
      modelID: "claude-sonnet-4-5",
      messages: [
        ChatMessage(
          role: .user,
          content: "Review these files",
          attachments: [swiftAttachment, csvAttachment],
          status: .complete
        ),
      ]
    )

    let capabilities = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    let prepared = try await AttachmentPreparation.prepare(
      conversation: conversation,
      kind: .anthropic,
      capabilities: capabilities,
      backend: .blobs(InMemoryAttachmentBlobStore())
    )

    let context = try ChatContextBuilder.build(
      conversation: prepared,
      contextWindow: 100_000,
      reservedOutputTokens: 1_024,
      capabilities: capabilities,
      providerKind: .anthropic
    )

    let wireAttachments = try #require(context.messages.last?.attachments)
    #expect(wireAttachments.count == 2)
    #expect(wireAttachments[0].utf8Text?.contains("struct AppState") == true)
    #expect(wireAttachments[1].utf8Text == csvSource)
    try ModelRequestPolicy.validateAttachments(wireAttachments, kind: .anthropic, capabilities: capabilities)
  }

  @Test("DOCX and EPUB stored as extensionless disk blobs extract cleanly and populate derived cache")
  func docxAndEPUBExtractFromDiskBlobsAndCache() async throws {
    let dir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }

    let store = FileAttachmentBlobStore(directory: dir)
    let docxData = makeDOCX(paragraphs: ["Quarterly Plan", "Ship BYOKFiles across iOS and macOS."])
    let epubData = makeEPUB(title: "Focus Book", chapterTitle: "Chapter 1", body: "Consistency wins.")

    try await store.writeIfAbsent("blob-docx-1", data: docxData)
    try await store.writeIfAbsent("blob-epub-1", data: epubData)

    let docxMeta = ChatAttachment(
      id: "blob-docx-1",
      kind: .file,
      filename: "plan.docx",
      mimeType: "application/octet-stream",
      data: Data(),
      declaredByteCount: docxData.count
    )
    let epubMeta = ChatAttachment(
      id: "blob-epub-1",
      kind: .file,
      filename: "focus.epub",
      mimeType: "application/epub+zip",
      data: Data(),
      declaredByteCount: epubData.count
    )

    let conversation = ChatConversation(
      providerID: BuiltInProviders.anthropicID,
      accountID: "acc",
      modelID: "claude-sonnet-4-5",
      messages: [
        ChatMessage(
          role: .user,
          content: "Summarize both",
          attachments: [docxMeta, epubMeta],
          status: .complete
        ),
      ]
    )

    let capabilities = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    let prepared = try await AttachmentPreparation.prepare(
      conversation: conversation,
      kind: .anthropic,
      capabilities: capabilities,
      backend: .blobs(store)
    )

    let attachments = try #require(prepared.messages.first?.attachments)
    #expect(attachments.count == 2)
    #expect(attachments[0].mimeType == "text/plain")
    #expect(attachments[0].utf8Text?.contains("Ship BYOKFiles across iOS and macOS.") == true)
    #expect(attachments[1].mimeType == "text/plain")
    #expect(attachments[1].utf8Text?.contains("Title: Focus Book") == true)
    #expect(attachments[1].utf8Text?.contains("Author: Alex Rivera") == true)
    #expect(attachments[1].utf8Text?.contains("Publisher: BYOK Press") == true)
    #expect(attachments[1].utf8Text?.contains("Chapters: 1") == true)
    #expect(attachments[1].utf8Text?.contains("Consistency wins.") == true)
    try ModelRequestPolicy.validateAttachments(attachments, kind: .anthropic, capabilities: capabilities)

    // Verify derived cache was written and gets swept on blob deletion.
    let extractedDir = dir.appendingPathComponent("derived/extracted", isDirectory: true)
    let cachedFilesBefore = (try? FileManager.default.contentsOfDirectory(atPath: extractedDir.path)) ?? []
    #expect(cachedFilesBefore.count == 2)

    try await store.deleteIDs(["blob-docx-1"])
    let cachedFilesAfterDelete = (try? FileManager.default.contentsOfDirectory(atPath: extractedDir.path)) ?? []
    #expect(cachedFilesAfterDelete.count == 1)

    let cleared = await store.clearDerivedCache()
    #expect(cleared >= 1)
    let cachedFilesAfterClear = (try? FileManager.default.contentsOfDirectory(atPath: extractedDir.path)) ?? []
    #expect(cachedFilesAfterClear.isEmpty)
  }

  @Test("PDF stays native on Anthropic and falls back to extracted text on text-only / Ollama models")
  func pdfNativeVsFallbackBehavior() async throws {
    let pdfData = makePDF(pages: [
      "Page One Summary\nTotal revenue reached 42 million.",
      "Page Two Risks\nMonitor infrastructure costs.",
    ])

    let pdfAttachment = ChatAttachment(
      id: "pdf-1",
      kind: .file,
      filename: "annual.pdf",
      mimeType: "application/pdf",
      data: pdfData
    )
    let conversation = ChatConversation(
      providerID: BuiltInProviders.anthropicID,
      accountID: "acc",
      modelID: "claude-sonnet-4-5",
      messages: [
        ChatMessage(role: .user, content: "Read report", attachments: [pdfAttachment], status: .complete),
      ]
    )

    // 1. Anthropic with native fileInput keeps native PDF bytes.
    let anthropicCaps = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    let anthropicPrepared = try await AttachmentPreparation.prepare(
      conversation: conversation,
      kind: .anthropic,
      capabilities: anthropicCaps,
      backend: .blobs(InMemoryAttachmentBlobStore())
    )
    let anthropicPDF = try #require(anthropicPrepared.messages.first?.attachments?.first)
    #expect(anthropicPDF.mimeType == "application/pdf")
    #expect(anthropicPDF.data == pdfData)

    // 2. Ollama text-only model automatically extracts PDF text via PDFKitAudio.
    var textOnlyEvidence = ModelCapabilityEvidence()
    textOnlyEvidence.set(.fileInput, supported: false, source: .discovery)
    let localModel = ProviderModel(
      providerID: BuiltInProviders.ollamaID,
      id: "llama3.2",
      displayName: "Llama 3.2",
      capabilityEvidence: textOnlyEvidence
    )
    let ollamaCaps = ModelCapabilityResolver.resolve(kind: .ollama, modelID: localModel.id, model: localModel)
    let ollamaPrepared = try await AttachmentPreparation.prepare(
      conversation: conversation,
      kind: .ollama,
      capabilities: ollamaCaps,
      backend: .blobs(InMemoryAttachmentBlobStore())
    )
    let ollamaPDF = try #require(ollamaPrepared.messages.first?.attachments?.first)
    #expect(ollamaPDF.mimeType == "text/plain")
    #expect(ollamaPDF.utf8Text?.contains("Page 1") == true)
    #expect(ollamaPDF.utf8Text?.contains("Total revenue reached 42 million") == true)
    #expect(ollamaPDF.utf8Text?.contains("Monitor infrastructure costs") == true)
    try ModelRequestPolicy.validateAttachments([ollamaPDF], kind: .ollama, capabilities: ollamaCaps)
  }

  @Test("Oversized PNG auto-downscales under Anthropic 5 MB limit without mutating original blob")
  func oversizedPNGAutoDownscalesForAnthropic() async throws {
    // 1600x1200 high-entropy PNG reliably exceeds Anthropic's 5 MB image cap.
    let largePNG = try makeNoisyPNG(width: 1_600, height: 1_200)
    #expect(largePNG.count > 5 * 1_024 * 1_024)

    let blobs = InMemoryAttachmentBlobStore()
    try await blobs.writeIfAbsent("huge-img-1", data: largePNG)

    let attachment = ChatAttachment(
      id: "huge-img-1",
      kind: .image,
      filename: "photo.png",
      mimeType: "image/png",
      data: Data(),
      declaredByteCount: largePNG.count
    )
    let conversation = ChatConversation(
      providerID: BuiltInProviders.anthropicID,
      accountID: "acc",
      modelID: "claude-sonnet-4-5",
      messages: [
        ChatMessage(role: .user, content: "Describe photo", attachments: [attachment], status: .complete),
      ]
    )

    let capabilities = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    let prepared = try await AttachmentPreparation.prepare(
      conversation: conversation,
      kind: .anthropic,
      capabilities: capabilities,
      backend: .blobs(blobs)
    )

    let wireImage = try #require(prepared.messages.first?.attachments?.first)
    #expect(wireImage.mimeType == "image/jpeg")
    #expect(wireImage.byteCount <= 5 * 1_024 * 1_024)
    try ModelRequestPolicy.validateAttachments([wireImage], kind: .anthropic, capabilities: capabilities)

    // Original blob remains untouched.
    let originalBlob = try #require(try await blobs.loadData("huge-img-1"))
    #expect(originalBlob == largePNG)
  }

  @Test("Unsupported binary archive fails cleanly on latest user turn")
  func unsupportedBinaryFailsCleanly() async {
    let zip = makeStoredZIP(entries: [("raw.bin", "opaque payload")])
    let attachment = ChatAttachment(
      id: "zip-1",
      kind: .file,
      filename: "bundle.zip",
      mimeType: "application/zip",
      data: zip
    )
    let conversation = ChatConversation(
      providerID: BuiltInProviders.openAIID,
      accountID: "acc",
      modelID: "gpt-4.1",
      messages: [
        ChatMessage(role: .user, content: "Inspect archive", attachments: [attachment], status: .complete),
      ]
    )

    let capabilities = ModelCapabilityResolver.resolve(kind: .openai, modelID: "gpt-4.1")
    await #expect(throws: ProviderError.self) {
      _ = try await AttachmentPreparation.prepare(
        conversation: conversation,
        kind: .openai,
        capabilities: capabilities,
        backend: .blobs(InMemoryAttachmentBlobStore())
      )
    }
  }

  @Test("Pre-send validation allows preparable documents, fallback PDFs, and oversized raster images while rejecting binaries and SVG")
  func preSendValidationMatchesPreparationCapabilities() throws {
    let anthropicCaps = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    let docx = ChatAttachment(
      kind: .file,
      filename: "spec.docx",
      mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      data: Data([0x50, 0x4B, 0x03, 0x04])
    )
    let largePNG = ChatAttachment(
      kind: .image,
      filename: "large.png",
      mimeType: "image/png",
      data: Data(),
      declaredByteCount: 8 * 1_024 * 1_024
    )
    try AttachmentPreparation.validateBeforeSend([docx, largePNG], kind: .anthropic, capabilities: anthropicCaps)

    var textOnlyEvidence = ModelCapabilityEvidence()
    textOnlyEvidence.set(.fileInput, supported: false, source: .discovery)
    textOnlyEvidence.set(.imageInput, supported: false, source: .discovery)
    let textOnlyModel = ProviderModel(
      providerID: BuiltInProviders.ollamaID,
      id: "llama3.2",
      displayName: "Llama 3.2",
      capabilityEvidence: textOnlyEvidence
    )
    let ollamaCaps = ModelCapabilityResolver.resolve(kind: .ollama, modelID: textOnlyModel.id, model: textOnlyModel)
    let pdf = ChatAttachment(
      kind: .file,
      filename: "paper.pdf",
      mimeType: "application/pdf",
      data: Data("%PDF-1.7".utf8)
    )
    try AttachmentPreparation.validateBeforeSend([pdf], kind: .ollama, capabilities: ollamaCaps)

    #expect(throws: ProviderError.self) {
      try AttachmentPreparation.validateBeforeSend([largePNG], kind: .ollama, capabilities: ollamaCaps)
    }

    let svg = ChatAttachment(kind: .image, filename: "diagram.svg", mimeType: "image/svg+xml", data: Data([1]))
    #expect(throws: ProviderError.self) {
      try AttachmentPreparation.validateBeforeSend([svg], kind: .anthropic, capabilities: anthropicCaps)
    }

    let zip = ChatAttachment(kind: .file, filename: "archive.zip", mimeType: "application/zip", data: Data([1, 2, 3]))
    #expect(throws: ProviderError.self) {
      try AttachmentPreparation.validateBeforeSend([zip], kind: .anthropic, capabilities: anthropicCaps)
    }
  }

  @Test("Gemini keeps native audio and video while non-Gemini providers allow pre-send validation and use cached transcripts")
  func audioAndVideoNativeOnGeminiAndCachedFallbackElsewhere() async throws {
    let audioBytes = Data("RIFF\u{24}\u{00}\u{00}\u{00}WAVEfmt ".utf8)
    let videoBytes = Data([0x00, 0x00, 0x00, 0x18]) + Data("ftypmp42".utf8)

    let audioAttachment = ChatAttachment(
      id: "audio-1",
      kind: .file,
      filename: "voice-memo.wav",
      mimeType: "audio/wav",
      data: audioBytes
    )
    let videoAttachment = ChatAttachment(
      id: "video-1",
      kind: .file,
      filename: "clip.mp4",
      mimeType: "video/mp4",
      data: videoBytes
    )

    // 1. Gemini keeps native audio and video payloads untouched.
    let geminiCaps = ModelCapabilityResolver.resolve(kind: .gemini, modelID: "gemini-2.5-pro")
    try AttachmentPreparation.validateBeforeSend([audioAttachment, videoAttachment], kind: .gemini, capabilities: geminiCaps)

    let geminiConvo = ChatConversation(
      providerID: BuiltInProviders.geminiID,
      accountID: "acc",
      modelID: "gemini-2.5-pro",
      messages: [
        ChatMessage(
          role: .user,
          content: "Summarize these clips",
          attachments: [audioAttachment, videoAttachment],
          status: .complete
        ),
      ]
    )
    let geminiPrepared = try await AttachmentPreparation.prepare(
      conversation: geminiConvo,
      kind: .gemini,
      capabilities: geminiCaps,
      backend: .blobs(InMemoryAttachmentBlobStore())
    )
    let geminiWire = try #require(geminiPrepared.messages.first?.attachments)
    #expect(geminiWire[0].mimeType == "audio/wav")
    #expect(geminiWire[0].data == audioBytes)
    #expect(geminiWire[1].mimeType == "video/mp4")
    #expect(geminiWire[1].data == videoBytes)

    // 2. Anthropic & Ollama allow audio/video pre-send validation and consume cached transcripts cleanly.
    let anthropicCaps = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-4-5")
    try AttachmentPreparation.validateBeforeSend([audioAttachment, videoAttachment], kind: .anthropic, capabilities: anthropicCaps)

    let blobs = InMemoryAttachmentBlobStore()
    try await blobs.writeIfAbsent("audio-1", data: audioBytes)
    let cachedAudioJSON = Data("""
      {
        "extractorVersion": 4,
        "filename": "voice-memo.wav",
        "format": "audio",
        "metadata": { "duration": "00:12" },
        "units": [
          {
            "location": { "timestamp": { "_0": "00:00–00:12" } },
            "text": "[00:00] Ship audio and video support.",
            "provenance": "native",
            "estimatedTokens": 10
          }
        ],
        "warnings": [],
        "estimatedTokenCount": 10
      }
      """.utf8)
    await blobs.saveDerivedExtractedData(cachedAudioJSON, for: "audio-1", cacheKey: "v4-audio-auto")

    let anthropicConvo = ChatConversation(
      providerID: BuiltInProviders.anthropicID,
      accountID: "acc",
      modelID: "claude-sonnet-4-5",
      messages: [
        ChatMessage(
          role: .user,
          content: "Summarize memo",
          attachments: [
            ChatAttachment(
              id: "audio-1",
              kind: .file,
              filename: "voice-memo.wav",
              mimeType: "audio/wav",
              data: Data(),
              declaredByteCount: audioBytes.count
            ),
          ],
          status: .complete
        ),
      ]
    )
    let anthropicPrepared = try await AttachmentPreparation.prepare(
      conversation: anthropicConvo,
      kind: .anthropic,
      capabilities: anthropicCaps,
      backend: .blobs(blobs)
    )
    let anthropicWire = try #require(anthropicPrepared.messages.first?.attachments?.first)
    #expect(anthropicWire.mimeType == "text/plain")
    #expect(anthropicWire.utf8Text?.contains("Duration: 00:12") == true)
    #expect(anthropicWire.utf8Text?.contains("Ship audio and video support.") == true)
    try ModelRequestPolicy.validateAttachments([anthropicWire], kind: .anthropic, capabilities: anthropicCaps)
  }

  @Test("Gemini video normalizes .mov and .m4v MIME types, excludes Gemma, and falls back above 14 MiB inline cap")
  func geminiVideoMIMENormalizationModelFilterAndInlineCap() async throws {
    let geminiCaps = ModelCapabilityResolver.resolve(kind: .gemini, modelID: "gemini-2.5-pro")

    // Gemma on Gemini endpoint must not receive raw native video/audio.
    #expect(
      AttachmentPreparation.prefersNativeVideo(
        kind: .gemini,
        capabilities: geminiCaps,
        modelID: "gemma-3-27b-it",
        byteCount: 1_024
      ) == false
    )
    #expect(
      AttachmentPreparation.prefersNativeAudio(
        kind: .gemini,
        capabilities: geminiCaps,
        modelID: "gemma-3-27b-it",
        byteCount: 1_024
      ) == false
    )

    // Videos over 14 MiB raw exceed Gemini's 20 MB base64 HTTP inline cap -> fall back to local transcript.
    #expect(
      AttachmentPreparation.prefersNativeVideo(
        kind: .gemini,
        capabilities: geminiCaps,
        modelID: "gemini-2.5-pro",
        byteCount: 15 * 1_024 * 1_024
      ) == false
    )
    #expect(
      AttachmentPreparation.prefersNativeVideo(
        kind: .gemini,
        capabilities: geminiCaps,
        modelID: "gemini-2.5-pro",
        byteCount: 14 * 1_024 * 1_024
      ) == true
    )

    // .mov and .m4v MIME types normalize to Gemini's documented video/mov and video/mp4.
    let movBytes = Data([0x00, 0x00, 0x00, 0x14]) + Data("ftypqt  ".utf8)
    let m4vBytes = Data([0x00, 0x00, 0x00, 0x14]) + Data("ftypM4V ".utf8)
    let movAttachment = ChatAttachment(
      id: "mov-1",
      kind: .file,
      filename: "screen.mov",
      mimeType: "video/quicktime",
      data: movBytes
    )
    let m4vAttachment = ChatAttachment(
      id: "m4v-1",
      kind: .file,
      filename: "clip.m4v",
      mimeType: "video/x-m4v",
      data: m4vBytes
    )
    let geminiConvo = ChatConversation(
      providerID: BuiltInProviders.geminiID,
      accountID: "acc",
      modelID: "gemini-2.5-pro",
      messages: [
        ChatMessage(
          role: .user,
          content: "Watch these",
          attachments: [movAttachment, m4vAttachment],
          status: .complete
        ),
      ]
    )
    let prepared = try await AttachmentPreparation.prepare(
      conversation: geminiConvo,
      kind: .gemini,
      capabilities: geminiCaps,
      backend: .blobs(InMemoryAttachmentBlobStore())
    )
    let wire = try #require(prepared.messages.first?.attachments)
    #expect(wire[0].mimeType == "video/mov")
    #expect(wire[1].mimeType == "video/mp4")

    // Large (15 MiB) video on Gemini falls back cleanly to cached local transcript instead of hitting HTTP 413.
    let largeVideoBytes = Data(repeating: 0x00, count: 15 * 1_024 * 1_024)
    let blobs = InMemoryAttachmentBlobStore()
    try await blobs.writeIfAbsent("big-vid-1", data: largeVideoBytes)
    let cachedVideoJSON = Data("""
      {
        "extractorVersion": 4,
        "filename": "long-demo.mp4",
        "format": "video",
        "metadata": { "duration": "02:30" },
        "units": [
          {
            "location": { "timestamp": { "_0": "00:00–02:30" } },
            "text": "[00:00] Long walkthrough transcript.",
            "provenance": "native",
            "estimatedTokens": 8
          }
        ],
        "warnings": [
          {
            "code": "partialContent",
            "message": "Audio transcript only; visual video frames were not included."
          }
        ],
        "estimatedTokenCount": 8
      }
      """.utf8)
    await blobs.saveDerivedExtractedData(cachedVideoJSON, for: "big-vid-1", cacheKey: "v4-video-auto")

    let bigVideoConvo = ChatConversation(
      providerID: BuiltInProviders.geminiID,
      accountID: "acc",
      modelID: "gemini-2.5-pro",
      messages: [
        ChatMessage(
          role: .user,
          content: "Summarize walkthrough",
          attachments: [
            ChatAttachment(
              id: "big-vid-1",
              kind: .file,
              filename: "long-demo.mp4",
              mimeType: "video/mp4",
              data: Data(),
              declaredByteCount: largeVideoBytes.count
            ),
          ],
          status: .complete
        ),
      ]
    )
    let bigPrepared = try await AttachmentPreparation.prepare(
      conversation: bigVideoConvo,
      kind: .gemini,
      capabilities: geminiCaps,
      backend: .blobs(blobs)
    )
    let bigWire = try #require(bigPrepared.messages.first?.attachments?.first)
    #expect(bigWire.mimeType == "text/plain")
    #expect(bigWire.utf8Text?.contains("Note: Audio transcript only; visual video frames were not included.") == true)
    #expect(bigWire.utf8Text?.contains("Long walkthrough transcript.") == true)
  }
}
