import Foundation
import Testing

@testable import BYOKFiles

struct OfficeAndTextReaderTests {
  private let extractor = DocumentExtractor()

  @Test func extractsDOCXParagraphs() async throws {
    let docx = try TestFixtureBuilder.makeDOCX(paragraphs: [
      "Marketing Strategy 2026",
      "Focus on native iOS experience and transparent BYOK pricing.",
    ])

    let doc = try await extractor.extract(data: docx, filename: "strategy.docx")
    #expect(doc.format == .docx)
    #expect(!doc.units.isEmpty)
    #expect(doc.fullText.contains("Marketing Strategy 2026"))
    #expect(doc.fullText.contains("transparent BYOK pricing"))
  }

  @Test func extractsPPTXSlidesAndRespectsSpeakerNotesOption() async throws {
    let pptx = try TestFixtureBuilder.makePPTX(slides: [
      (body: "Slide One Roadmap", notes: "Confidential presenter cue"),
      (body: "Slide Two Metrics", notes: nil),
    ])

    let withoutNotes = try await extractor.extract(
      data: pptx,
      filename: "deck.pptx",
      options: DocumentExtractionOptions(includePPTXSpeakerNotes: false)
    )
    #expect(withoutNotes.format == .pptx)
    #expect(withoutNotes.units.count == 2)
    #expect(withoutNotes.units[0].location == .slide(1))
    #expect(withoutNotes.units[1].location == .slide(2))
    #expect(withoutNotes.fullText.contains("Slide One Roadmap"))
    #expect(!withoutNotes.fullText.contains("Confidential presenter cue"))

    let withNotes = try await extractor.extract(
      data: pptx,
      filename: "deck.pptx",
      options: DocumentExtractionOptions(includePPTXSpeakerNotes: true)
    )
    #expect(withNotes.fullText.contains("Confidential presenter cue"))
  }

  @Test func extractsODTRTFHTMLAndSubtitles() async throws {
    let odt = try TestFixtureBuilder.makeODT(
      heading: "OpenDocument Title",
      paragraph: "Readable ODT body content."
    )
    let odtDoc = try await extractor.extract(data: odt, filename: "spec.odt")
    #expect(odtDoc.format == .odt)
    #expect(odtDoc.fullText.contains("OpenDocument Title"))
    #expect(odtDoc.fullText.contains("Readable ODT body content."))

    let rtf = Data("{\\rtf1\\ansi Hello from RTF document.\\par Second paragraph.}".utf8)
    let rtfDoc = try await extractor.extract(data: rtf, filename: "memo.rtf")
    #expect(rtfDoc.format == .rtf)
    #expect(rtfDoc.fullText.contains("Hello from RTF document"))

    let html = Data("<html><head><style>body{color:red}</style></head><body><h1>Notes</h1><p>Clean paragraph.</p></body></html>".utf8)
    let htmlDoc = try await extractor.extract(data: html, filename: "notes.html")
    #expect(htmlDoc.format == .html)
    #expect(htmlDoc.fullText.contains("Clean paragraph."))
    #expect(!htmlDoc.fullText.contains("color:red"))

    let vtt = Data("""
      WEBVTT

      00:00:01.000 --> 00:00:04.000
      Welcome to the workshop.

      00:00:05.000 --> 00:00:08.500
      Today we review local indexing.
      """.utf8)
    let vttDoc = try await extractor.extract(data: vtt, filename: "meeting.vtt")
    #expect(vttDoc.format == .vtt)
    #expect(!vttDoc.units.isEmpty)
    if case .timestamp = vttDoc.units[0].location {
      // Expected timestamp location
    } else {
      Issue.record("Expected .timestamp location for VTT subtitle unit")
    }
    #expect(vttDoc.fullText.contains("local indexing"))
  }
}
