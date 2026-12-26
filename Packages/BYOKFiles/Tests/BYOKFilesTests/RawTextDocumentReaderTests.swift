import Foundation
import Testing

@testable import BYOKFiles

struct RawTextDocumentReaderTests {
  private let extractor = DocumentExtractor()

  @Test func splitsMarkdownByHeadingsWhileIgnoringFencedCodeComments() async throws {
    let markdown = """
      # Architecture Guide

      Intro paragraph.

      ```bash
      # This is a bash comment, not a Markdown heading
      echo "hello"
      ```

      ## Storage Layer

      Details about blobs and caches.
      """

    let doc = try await extractor.extract(data: Data(markdown.utf8), filename: "guide.md")
    #expect(doc.format == .markdown)
    #expect(doc.title == "Architecture Guide")
    #expect(doc.units.count == 2)

    #expect(doc.units[0].title == "Architecture Guide")
    #expect(doc.units[0].location == .lineRange(start: 1, end: 9))
    #expect(doc.units[0].text.contains("# This is a bash comment"))

    #expect(doc.units[1].title == "Storage Layer")
    #expect(doc.units[1].location == .lineRange(start: 10, end: 12))
    #expect(doc.units[1].text.contains("Details about blobs"))
  }

  @Test func preservesExactSourceCodeIndentationAndChunksByLineLimit() async throws {
    let lines = (1...25).map { "  let value\($0) = \($0)" }.joined(separator: "\n")
    let options = DocumentExtractionOptions(maxLinesPerRawTextUnit: 10)

    let doc = try await extractor.extract(
      data: Data(lines.utf8),
      filename: "Sample.swift",
      mimeType: "application/octet-stream",
      options: options
    )

    #expect(doc.format == .sourceCode)
    #expect(doc.units.count == 3)
    #expect(doc.units[0].location == .lineRange(start: 1, end: 10))
    #expect(doc.units[1].location == .lineRange(start: 11, end: 20))
    #expect(doc.units[2].location == .lineRange(start: 21, end: 25))
    #expect(doc.units[0].text.hasPrefix("  let value1 = 1"))
  }

  @Test func decodesUTF16CSVExportIntact() async throws {
    let csv = "Product,Revenue\nPro Plan,1299\nStarter,0"
    var utf16 = Data([0xFF, 0xFE])
    utf16.append(try #require(csv.data(using: .utf16LittleEndian)))

    let doc = try await extractor.extract(data: utf16, filename: "sales.csv")
    #expect(doc.format == .structuredText)
    #expect(doc.fullText == csv)
  }
}
