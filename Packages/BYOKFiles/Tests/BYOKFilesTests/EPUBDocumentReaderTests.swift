import Foundation
import Testing

@testable import BYOKFiles

struct EPUBDocumentReaderTests {
  private let extractor = DocumentExtractor()

  @Test func extractsEPUBChaptersWithTOCTitlesAndMetadata() async throws {
    let epubData = try TestFixtureBuilder.makeEPUB(
      title: "Focus Handbook",
      creator: "Jane Doe",
      publisher: "BYOK Press",
      chapters: [
        (id: "ch1", title: "Building Habits", body: "Small daily improvements compound quickly."),
        (id: "ch2", title: "Deep Work", body: "Protect uninterrupted blocks of attention."),
      ]
    )

    let doc = try await extractor.extract(data: epubData, filename: "focus.epub")
    #expect(doc.format == .epub)
    #expect(doc.title == "Focus Handbook")
    #expect(doc.metadata[DocumentMetadataKey.author] == "Jane Doe")
    #expect(doc.metadata[DocumentMetadataKey.publisher] == "BYOK Press")
    #expect(doc.metadata[DocumentMetadataKey.language] == "en")
    #expect(doc.metadata[DocumentMetadataKey.chapterCount] == "2")
    #expect(doc.units.count == 2)

    let prompt = doc.renderForPrompt()
    #expect(prompt.text.contains("Author: Jane Doe"))
    #expect(prompt.text.contains("Publisher: BYOK Press"))
    #expect(prompt.text.contains("Chapters: 2"))

    #expect(doc.units[0].location == .chapter(1))
    #expect(doc.units[0].title == "Building Habits")
    #expect(doc.units[0].text.contains("Small daily improvements"))

    #expect(doc.units[1].location == .chapter(2))
    #expect(doc.units[1].title == "Deep Work")
    #expect(doc.units[1].text.contains("uninterrupted blocks"))
  }

  @Test func surfacesEncryptedHintDiagnosticWhenEncryptionXMLIsPresent() async throws {
    let epubData = try TestFixtureBuilder.makeEPUB(
      title: "Font Obfuscated Book",
      chapters: [
        (id: "ch1", title: "Intro", body: "Readable text remains available."),
      ],
      includeEncryptionXML: true
    )

    let doc = try await extractor.extract(data: epubData, filename: "hint.epub")
    #expect(doc.warnings.contains { $0.code == .encryptedHint })
    #expect(doc.fullText.contains("Readable text remains available"))
  }

  @Test func mapsEncryptedEPUBWithNoContentToEncryptedDocumentError() async throws {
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
          <dc:identifier id="uid">urn:uuid:locked</dc:identifier>
          <dc:title>Locked</dc:title>
        </metadata>
        <manifest>
          <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
        </manifest>
        <spine><itemref idref="ch1"/></spine>
      </package>
      """
    let lockedEPUB = try TestFixtureBuilder.makeZIP(entries: [
      ("mimetype", "application/epub+zip"),
      ("META-INF/container.xml", containerXML),
      ("META-INF/encryption.xml", "<encryption/>"),
      ("OEBPS/content.opf", opfXML),
      ("OEBPS/ch1.xhtml", "<html xmlns=\"http://www.w3.org/1999/xhtml\"><body></body></html>"),
    ])

    await #expect(throws: BYOKFileError.encryptedDocument(filename: "locked.epub")) {
      _ = try await extractor.extract(data: lockedEPUB, filename: "locked.epub")
    }
  }
}
