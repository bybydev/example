import Foundation
import Testing

@testable import BYOKFileImport

struct FileFormatSnifferTests {
  @Test func classifiesCodeAndConfigFilesDespiteOctetStreamMIME() {
    let cases: [(String, BYOKFileFormat)] = [
      ("AppModel.swift", .sourceCode),
      ("index.tsx", .sourceCode),
      ("main.rs", .sourceCode),
      ("schema.sql", .sourceCode),
      ("Dockerfile", .sourceCode),
      ("Cargo.toml", .structuredText),
      (".env.local", .structuredText),
      ("sales.csv", .structuredText),
      ("README.md", .markdown),
      ("notes.log", .plainText),
    ]

    for (filename, expectedFormat) in cases {
      let info = FileFormatSniffer.detect(
        filename: filename,
        mimeType: "application/octet-stream",
        data: Data("sample text\n".utf8)
      )
      #expect(info.format == expectedFormat, "Unexpected format for \(filename)")
      #expect(info.isTextLike == true, "Expected isTextLike for \(filename)")
      #expect(info.isImage == false)
      #expect(info.mimeType != "application/octet-stream")
    }
  }

  @Test func classifiesDocumentContainersByExtension() {
    let cases: [(String, BYOKFileFormat, String)] = [
      ("report.pdf", .pdf, "application/pdf"),
      ("proposal.docx", .docx, "application/vnd.openxmlformats-officedocument.wordprocessingml.document"),
      ("notes.odt", .odt, "application/vnd.oasis.opendocument.text"),
      ("deck.pptx", .pptx, "application/vnd.openxmlformats-officedocument.presentationml.presentation"),
      ("book.epub", .epub, "application/epub+zip"),
      ("memo.rtf", .rtf, "application/rtf"),
      ("page.html", .html, "text/html"),
      ("captions.srt", .srt, "application/x-subrip"),
      ("transcript.vtt", .vtt, "text/vtt"),
    ]

    for (filename, expectedFormat, expectedMIME) in cases {
      let info = FileFormatSniffer.detect(filename: filename, mimeType: "application/octet-stream")
      #expect(info.format == expectedFormat)
      #expect(info.mimeType == expectedMIME)
      #expect(info.isTextLike == false)
      #expect(info.isImage == false)
    }
  }

  @Test func detectsMagicBytesEvenWithUnknownExtension() {
    let pdfData = Data("%PDF-1.7\n1 0 obj\n".utf8)
    let pdfInfo = FileFormatSniffer.detect(filename: "blob", mimeType: "application/octet-stream", data: pdfData)
    #expect(pdfInfo.format == .pdf)
    #expect(pdfInfo.mimeType == "application/pdf")

    let pngData = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00])
    let pngInfo = FileFormatSniffer.detect(filename: "upload.bin", mimeType: "application/octet-stream", data: pngData)
    #expect(pngInfo.format == .image)
    #expect(pngInfo.isImage == true)
    #expect(pngInfo.mimeType == "image/png")

    let rtfData = Data("{\\rtf1\\ansi Hello}".utf8)
    let rtfInfo = FileFormatSniffer.detect(filename: "doc.bin", mimeType: nil, data: rtfData)
    #expect(rtfInfo.format == .rtf)
  }

  @Test func sniffsPlainTextFallbackForUnknownExtension() {
    let data = Data("Just some custom text config\nkey=value\n".utf8)
    let info = FileFormatSniffer.detect(
      filename: "settings.customext",
      mimeType: "application/octet-stream",
      data: data
    )
    #expect(info.format == .plainText)
    #expect(info.isTextLike == true)
    #expect(info.mimeType == "text/plain")
  }

  @Test func keepsOpaqueBinaryAsBinaryUnknown() {
    let zipData = Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00])
    let zipInfo = FileFormatSniffer.detect(filename: "archive.zip", mimeType: "application/zip", data: zipData)
    #expect(zipInfo.format == .binaryUnknown)
    #expect(zipInfo.isTextLike == false)
    #expect(zipInfo.isImage == false)
  }
}
