import BYOKFileImport
import Foundation
import UniformTypeIdentifiers

/// Unified stateless document extraction facade.
///
/// Dispatches files to the appropriate reader (`RawTextDocumentReader`,
/// `PDFDocumentReader`, `OfficeAndTextReader`, or `EPUBDocumentReader`),
/// enforcing input-size bounds, extracted-character caps, and Swift task cancellation.
public struct DocumentExtractor: Sendable {
  private let readers: [any DocumentReading]

  public init(readers: [any DocumentReading]? = nil) {
    self.readers = readers ?? Self.defaultReaders()
  }

  public static func defaultReaders() -> [any DocumentReading] {
    [
      RawTextDocumentReader(),
      PDFDocumentReader(),
      OfficeAndTextReader(),
      EPUBDocumentReader(),
      AudioDocumentReader(),
      VideoDocumentReader(),
    ]
  }

  public func canExtract(format: BYOKFileFormat) -> Bool {
    readers.contains { $0.canRead(format: format) }
  }

  public func extract(
    at url: URL,
    filename: String? = nil,
    mimeType: String? = nil,
    options: DocumentExtractionOptions = .default
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let didAccess = options.startAccessingSecurityScopedResource
      ? url.startAccessingSecurityScopedResource()
      : false
    defer {
      if didAccess {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let resolvedFilename = try FileImportPolicy.validateFilename(filename ?? url.lastPathComponent)

    let values: URLResourceValues
    do {
      values = try url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey, .isDirectoryKey])
    } catch {
      throw BYOKFileError.unreadableFile(filename: resolvedFilename, reason: error.localizedDescription)
    }

    if values.isDirectory == true {
      throw BYOKFileError.folderNotSupported(filename: resolvedFilename)
    }
    if let fileSize = values.fileSize {
      if fileSize == 0 {
        throw BYOKFileError.emptyFile(filename: resolvedFilename)
      }
      if fileSize > options.maxInputBytes {
        throw BYOKFileError.fileTooLarge(
          filename: resolvedFilename,
          actualBytes: fileSize,
          maxBytes: options.maxInputBytes
        )
      }
    }

    // Read a small prefix for magic-byte / encoding sniffing without loading huge archives twice.
    let prefixData = readPrefix(from: url, maxBytes: 8_192)
    let info = FileFormatSniffer.detect(
      filename: resolvedFilename,
      mimeType: mimeType ?? values.contentType?.preferredMIMEType,
      data: prefixData,
      contentType: filename == nil ? values.contentType : nil
    )

    return try await dispatch(
      source: .fileURL(url),
      filename: resolvedFilename,
      info: info,
      options: options
    )
  }

  public func extract(
    data: Data,
    filename: String,
    mimeType: String? = nil,
    contentType: UTType? = nil,
    options: DocumentExtractionOptions = .default
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let validName = try FileImportPolicy.validateFilename(filename)
    guard !data.isEmpty else {
      throw BYOKFileError.emptyFile(filename: validName)
    }
    guard data.count <= options.maxInputBytes else {
      throw BYOKFileError.fileTooLarge(
        filename: validName,
        actualBytes: data.count,
        maxBytes: options.maxInputBytes
      )
    }

    let info = FileFormatSniffer.detect(
      filename: validName,
      mimeType: mimeType,
      data: data,
      contentType: contentType
    )

    return try await dispatch(
      source: .data(data),
      filename: validName,
      info: info,
      options: options
    )
  }

  // MARK: - Dispatch & Bounding

  private func dispatch(
    source: DocumentSource,
    filename: String,
    info: DetectedFileInfo,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    guard let reader = readers.first(where: { $0.canRead(format: info.format) }) else {
      throw BYOKFileError.unsupportedFormat(filename: filename, mimeType: info.mimeType)
    }

    let extracted = try await reader.extract(
      from: source,
      filename: filename,
      mimeType: info.mimeType,
      format: info.format,
      options: options
    )

    return enforceCharacterCap(extracted, maxCharacters: options.maxExtractedCharacters)
  }

  private func enforceCharacterCap(
    _ document: ExtractedDocument,
    maxCharacters: Int
  ) -> ExtractedDocument {
    guard document.characterCount > maxCharacters else { return document }

    var keptUnits: [ExtractedUnit] = []
    var remaining = maxCharacters

    for unit in document.units {
      guard remaining > 0 else { break }
      if unit.text.count <= remaining {
        keptUnits.append(unit)
        remaining -= unit.text.count
      } else {
        let truncatedText = String(unit.text.prefix(remaining))
        keptUnits.append(
          ExtractedUnit(
            location: unit.location,
            title: unit.title,
            text: truncatedText,
            provenance: unit.provenance
          )
        )
        remaining = 0
      }
    }

    var warnings = document.warnings
    warnings.append(
      ExtractionWarning(
        code: .truncated,
        message: "Extracted text exceeded the \(maxCharacters)-character limit and was truncated."
      )
    )

    return ExtractedDocument(
      extractorVersion: document.extractorVersion,
      filename: document.filename,
      format: document.format,
      title: document.title,
      metadata: document.metadata,
      units: keptUnits,
      warnings: warnings
    )
  }

  private func readPrefix(from url: URL, maxBytes: Int) -> Data? {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? handle.close() }
    return try? handle.read(upToCount: maxBytes)
  }
}
