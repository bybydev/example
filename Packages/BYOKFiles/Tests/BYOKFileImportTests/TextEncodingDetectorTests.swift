import Foundation
import Testing

@testable import BYOKFileImport

struct TextEncodingDetectorTests {
  @Test func decodesUTF8IncludingVietnameseCJKAndEmoji() throws {
    let source = "Xin chào thế giới! 日本語テスト 🚀\nLine 2\tindented"
    let decoded = try #require(TextEncodingDetector.decode(Data(source.utf8)))
    #expect(decoded.encoding == .utf8)
    #expect(decoded.text == source)
    #expect(decoded.isLossy == false)
  }

  @Test func decodesUTF8WithBOMStripped() throws {
    var bytes = Data([0xEF, 0xBB, 0xBF])
    bytes.append(Data("hello,world\n1,2".utf8))
    let decoded = try #require(TextEncodingDetector.decode(bytes))
    #expect(decoded.encoding == .utf8BOM)
    #expect(decoded.text == "hello,world\n1,2")
  }

  @Test func decodesUTF16LEAndBEWithBOM() throws {
    let source = "Name,Amount\nAlice,42"

    var leData = Data([0xFF, 0xFE])
    leData.append(try #require(source.data(using: .utf16LittleEndian)))
    let decodedLE = try #require(TextEncodingDetector.decode(leData))
    #expect(decodedLE.encoding == .utf16LittleEndian)
    #expect(decodedLE.text == source)

    var beData = Data([0xFE, 0xFF])
    beData.append(try #require(source.data(using: .utf16BigEndian)))
    let decodedBE = try #require(TextEncodingDetector.decode(beData))
    #expect(decodedBE.encoding == .utf16BigEndian)
    #expect(decodedBE.text == source)
  }

  @Test func decodesBOMLessUTF16LEExport() throws {
    let source = "col1,col2,col3\nalpha,beta,gamma"
    let raw = try #require(source.data(using: .utf16LittleEndian))
    let decoded = try #require(TextEncodingDetector.decode(raw))
    #expect(decoded.encoding == .utf16LittleEndian)
    #expect(decoded.text == source)
  }

  @Test func decodesWindowsCP1252Text() throws {
    // "Café — 50€" in Windows-1252: é = 0xE9, — = 0x97, € = 0x80
    let bytes = Data([0x43, 0x61, 0x66, 0xE9, 0x20, 0x97, 0x20, 0x35, 0x30, 0x80])
    let decoded = try #require(TextEncodingDetector.decode(bytes))
    #expect(decoded.encoding == .windowsCP1252)
    #expect(decoded.text == "Café — 50€")
  }

  @Test func rejectsNullHeavyBinaryPayload() {
    let binary = Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01, 0x02, 0x03, 0x00, 0xFF, 0xFE, 0x00])
    #expect(TextEncodingDetector.decode(binary) == nil)
    #expect(TextEncodingDetector.isLikelyText(binary) == false)
  }

  @Test func decodesEmptyDataAsEmptyUTF8() throws {
    let decoded = try #require(TextEncodingDetector.decode(Data()))
    #expect(decoded.encoding == .utf8)
    #expect(decoded.text.isEmpty)
  }
}
