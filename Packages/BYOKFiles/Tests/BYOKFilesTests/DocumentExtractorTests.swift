import Foundation
import Testing

@testable import BYOKFiles

struct DocumentExtractorTests {
  private let extractor = DocumentExtractor()

  @Test func extractsFromFileURLAndRoundTripsCodable() async throws {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-extractor-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let fileURL = tempDir.appendingPathComponent("notes.md")
    try Data("# Sprint Plan\n\nShip BYOKFiles first.\n".utf8).write(to: fileURL)

    let extracted = try await extractor.extract(
      at: fileURL,
      options: DocumentExtractionOptions(startAccessingSecurityScopedResource: false)
    )
    #expect(extracted.filename == "notes.md")
    #expect(extracted.estimatedTokenCount > 0)

    let encoded = try JSONEncoder().encode(extracted)
    let decoded = try JSONDecoder().decode(ExtractedDocument.self, from: encoded)
    #expect(decoded == extracted)
  }

  @Test func rendersPromptWithSectionMarkersAndRespectsTruncation() async throws {
    let markdown = """
      # Section One

      \(String(repeating: "Alpha content sentence. ", count: 25))

      ## Section Two

      \(String(repeating: "Beta content sentence. ", count: 25))
      """

    let doc = try await extractor.extract(data: Data(markdown.utf8), filename: "long.md")
    let full = doc.renderForPrompt()
    #expect(full.wasTruncated == false)
    #expect(full.text.contains("File: long.md"))
    #expect(full.text.contains("Section One"))
    #expect(full.text.contains("Section Two"))

    let capped = doc.renderForPrompt(maxCharacters: 300)
    #expect(capped.wasTruncated == true)
    #expect(capped.text.contains("[Truncated:"))
    #expect(capped.includedUnitCount <= capped.totalUnitCount)
  }

  @Test func enforcesMaxExtractedCharactersCapWithTruncatedWarning() async throws {
    let longText = String(repeating: "0123456789\n", count: 300) // 3,300 chars
    let options = DocumentExtractionOptions(maxExtractedCharacters: 1_200)
    let doc = try await extractor.extract(data: Data(longText.utf8), filename: "big.txt", options: options)

    #expect(doc.characterCount <= 1_200)
    #expect(doc.warnings.contains { $0.code == .truncated })
  }

  @Test func rejectsUnsupportedBinaryArchive() async throws {
    let zipData = try TestFixtureBuilder.makeZIP(entries: [("raw.bin", "payload")])
    await #expect(throws: BYOKFileError.unsupportedFormat(filename: "bundle.zip", mimeType: "application/zip")) {
      _ = try await extractor.extract(data: zipData, filename: "bundle.zip", mimeType: "application/zip")
    }
  }
}
