import BYOKFileImport
import Foundation

public enum DocumentSource: Sendable {
  case fileURL(URL)
  case data(Data)
}

public protocol DocumentReading: Sendable {
  func canRead(format: BYOKFileFormat) -> Bool

  func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument
}
