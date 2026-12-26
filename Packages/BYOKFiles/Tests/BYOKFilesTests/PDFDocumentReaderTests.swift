import Foundation
import Testing

@testable import BYOKFiles

struct PDFDocumentReaderTests {
  private let extractor = DocumentExtractor()

  @Test func extractsMultiPageDigitalPDFWithPageLocations() async throws {
    let pdfData = TestFixtureBuilder.makePDF(pages: [
      "Quarterly Revenue Report\nSubscription revenue increased by 31 percent.",
      "Operating Highlights\nRetention improved across iOS devices.",
    ])

    let options = DocumentExtractionOptions(pdfOCRMode: .never, pdfOutputStyle: .plainText)
    let doc = try await extractor.extract(data: pdfData, filename: "report.pdf", options: options)

    #expect(doc.format == .pdf)
    #expect(doc.metadata[DocumentMetadataKey.pageCount] == "2")
    #expect(doc.units.count == 2)
    #expect(doc.units[0].location == .page(1))
    #expect(doc.units[0].provenance == .native)
    #expect(doc.units[0].text.contains("Subscription revenue"))

    #expect(doc.units[1].location == .page(2))
    #expect(doc.units[1].provenance == .native)
    #expect(doc.units[1].text.contains("Operating Highlights"))
  }

  @Test func supportsMarkdownOutputStyleForPDF() async throws {
    let pdfData = TestFixtureBuilder.makePDF(pages: [
      "Annual Summary\nRevenue grew steadily throughout the year.",
    ])

    let options = DocumentExtractionOptions(pdfOCRMode: .never, pdfOutputStyle: .markdown)
    let doc = try await extractor.extract(data: pdfData, filename: "summary.pdf", options: options)

    #expect(doc.units.count == 1)
    #expect(doc.units[0].location == .page(1))
    #expect(doc.units[0].text.contains("Annual Summary"))
  }

  @Test func mapsInvalidPDFToExtractionFailed() async {
    let invalid = Data("%PDF-1.7\ncorrupted-body".utf8)
    await #expect(throws: BYOKFileError.self) {
      _ = try await extractor.extract(
        data: invalid,
        filename: "broken.pdf",
        options: DocumentExtractionOptions(pdfOCRMode: .never)
      )
    }
  }
}
