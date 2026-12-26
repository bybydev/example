import BYOKFileImport
import EpubKit
import Foundation

struct EPUBDocumentReader: DocumentReading {
  func canRead(format: BYOKFileFormat) -> Bool {
    format == .epub
  }

  func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let epubOptions = EPUBParsingOptions(
      whitespaceMode: .preserveParagraphs,
      dropEmptyChapters: true,
      parseTableOfContentsTitles: true,
      detectEncryptedEPUB: true,
      maxEntrySizeBytes: options.maxArchiveEntryBytes,
      maxTotalExtractedBytes: options.maxExpandedArchiveBytes
    )

    let parser = EPUBParser()
    let document: EPUBDocument

    var temporaryFileURL: URL?
    defer {
      if let temporaryFileURL {
        try? FileManager.default.removeItem(at: temporaryFileURL)
      }
    }

    do {
      let targetURL: URL
      switch source {
      case .fileURL(let url):
        targetURL = url
      case .data(let data):
        let tempURL = FileManager.default.temporaryDirectory
          .appendingPathComponent("byok-epub-\(UUID().uuidString).epub")
        try data.write(to: tempURL, options: .atomic)
        temporaryFileURL = tempURL
        targetURL = tempURL
      }

      document = try await parser.parseAsync(fileURL: targetURL, options: epubOptions)
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch let error as EPUBParserError {
      throw mapError(error, filename: filename)
    } catch {
      throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
    }

    let units: [ExtractedUnit] = document.chapters.enumerated().compactMap { index, chapter in
      let text = chapter.text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !text.isEmpty else { return nil }
      let chapterTitle = chapter.title?.trimmingCharacters(in: .whitespacesAndNewlines)
      return ExtractedUnit(
        location: .chapter(index + 1),
        title: chapterTitle?.isEmpty == true ? nil : chapterTitle,
        text: text,
        provenance: .native
      )
    }

    guard !units.isEmpty else {
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    let warnings = document.diagnostics.compactMap { diagnostic -> ExtractionWarning? in
      guard diagnostic.severity != .info else { return nil }
      let lowerMessage = diagnostic.message.lowercased()
      let code: ExtractionWarning.Code
      if lowerMessage.contains("encryption") || diagnostic.path?.lowercased().contains("encryption.xml") == true {
        code = .encryptedHint
      } else if lowerMessage.contains("fixed-layout") {
        code = .fixedLayout
      } else {
        code = .readerWarning
      }
      return ExtractionWarning(code: code, message: diagnostic.message)
    }

    var metadata: [String: String] = [
      DocumentMetadataKey.chapterCount: String(units.count),
    ]
    let authors = document.metadata.creators
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    if !authors.isEmpty {
      metadata[DocumentMetadataKey.author] = authors.joined(separator: ", ")
    }
    if let publisher = document.metadata.publisher?.trimmingCharacters(in: .whitespacesAndNewlines),
      !publisher.isEmpty
    {
      metadata[DocumentMetadataKey.publisher] = publisher
    }
    if let language = document.metadata.language?.trimmingCharacters(in: .whitespacesAndNewlines),
      !language.isEmpty
    {
      metadata[DocumentMetadataKey.language] = language
    }
    if let modified = document.metadata.modified?.trimmingCharacters(in: .whitespacesAndNewlines),
      !modified.isEmpty
    {
      metadata[DocumentMetadataKey.modified] = modified
    }

    let title = document.metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines)
    return ExtractedDocument(
      filename: filename,
      format: .epub,
      title: title?.isEmpty == true ? nil : title,
      metadata: metadata,
      units: units,
      warnings: warnings
    )
  }

  private func mapError(_ error: EPUBParserError, filename: String) -> BYOKFileError {
    switch error {
    case .encryptedEPUB:
      return .encryptedDocument(filename: filename)
    case .noReadableContent, .missingSpine:
      return .noReadableContent(filename: filename)
    case .cancelled:
      return .cancelled
    case .fileDoesNotExist:
      return .unreadableFile(filename: filename, reason: error.localizedDescription)
    case .entryTooLarge(_, let limit):
      return .fileTooLarge(filename: filename, actualBytes: limit + 1, maxBytes: limit)
    case .archiveTooLarge(let limit):
      return .fileTooLarge(filename: filename, actualBytes: limit + 1, maxBytes: limit)
    default:
      return .extractionFailed(filename: filename, reason: error.localizedDescription)
    }
  }
}
