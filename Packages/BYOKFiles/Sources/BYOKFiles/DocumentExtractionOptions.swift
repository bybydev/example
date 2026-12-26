import Foundation

public enum PDFOCRMode: String, Codable, Sendable, Equatable {
  case auto
  case always
  case never
}

public enum PDFOutputStyle: String, Codable, Sendable, Equatable {
  case plainText
  case markdown
}

public struct DocumentExtractionOptions: Sendable, Equatable {
  public var maxInputBytes: Int
  public var maxExtractedCharacters: Int
  public var maxLinesPerRawTextUnit: Int
  public var pdfOCRMode: PDFOCRMode
  public var pdfRecognitionLanguages: [String]
  public var pdfOutputStyle: PDFOutputStyle
  public var speechLocaleIdentifier: String?
  public var includePPTXSpeakerNotes: Bool
  public var maxArchiveEntryBytes: Int
  public var maxExpandedArchiveBytes: Int
  public var maxArchiveEntryCount: Int
  public var startAccessingSecurityScopedResource: Bool

  public init(
    maxInputBytes: Int = 20 * 1_024 * 1_024,
    maxExtractedCharacters: Int = 2_000_000,
    maxLinesPerRawTextUnit: Int = 200,
    pdfOCRMode: PDFOCRMode = .auto,
    pdfRecognitionLanguages: [String] = [],
    pdfOutputStyle: PDFOutputStyle = .plainText,
    speechLocaleIdentifier: String? = nil,
    includePPTXSpeakerNotes: Bool = false,
    maxArchiveEntryBytes: Int = 32 * 1_024 * 1_024,
    maxExpandedArchiveBytes: Int = 128 * 1_024 * 1_024,
    maxArchiveEntryCount: Int = 2_048,
    startAccessingSecurityScopedResource: Bool = true
  ) {
    self.maxInputBytes = max(1, maxInputBytes)
    self.maxExtractedCharacters = max(1_000, maxExtractedCharacters)
    self.maxLinesPerRawTextUnit = max(10, maxLinesPerRawTextUnit)
    self.pdfOCRMode = pdfOCRMode
    self.pdfRecognitionLanguages = pdfRecognitionLanguages
    self.pdfOutputStyle = pdfOutputStyle
    self.speechLocaleIdentifier = speechLocaleIdentifier
    self.includePPTXSpeakerNotes = includePPTXSpeakerNotes
    self.maxArchiveEntryBytes = max(1_024, maxArchiveEntryBytes)
    self.maxExpandedArchiveBytes = max(1_024, maxExpandedArchiveBytes)
    self.maxArchiveEntryCount = max(1, maxArchiveEntryCount)
    self.startAccessingSecurityScopedResource = startAccessingSecurityScopedResource
  }

  public static let `default` = DocumentExtractionOptions()
}
