import BYOKFileImport
import Foundation
import TextExtractor

struct OfficeAndTextReader: DocumentReading {
  private static let supportedFormats: Set<BYOKFileFormat> = [
    .docx, .odt, .pptx, .doc, .rtf, .html, .srt, .vtt,
  ]

  func canRead(format: BYOKFileFormat) -> Bool {
    Self.supportedFormats.contains(format)
  }

  func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let extractorOptions = TextExtractionOptions(
      maxInputBytes: options.maxInputBytes,
      normalizeWhitespace: true,
      preserveParagraphs: true,
      paragraphSeparator: "\n\n",
      startAccessingSecurityScopedResource: options.startAccessingSecurityScopedResource,
      includePPTXSpeakerNotes: options.includePPTXSpeakerNotes,
      maxArchiveEntryBytes: options.maxArchiveEntryBytes,
      maxExpandedArchiveBytes: options.maxExpandedArchiveBytes,
      maxArchiveEntryCount: options.maxArchiveEntryCount
    )

    let extracted: ExtractedTextDocument
    do {
      extracted = try await Task.detached(priority: .userInitiated) {
        try Task.checkCancellation()
        let extractor = TextExtractor()
        switch source {
        case .fileURL(let url):
          if url.lastPathComponent.caseInsensitiveCompare(filename) == .orderedSame {
            return try extractor.extract(from: url, options: extractorOptions)
          }
          // Extensionless blob URLs (e.g. files-v1/<uuid>) need the logical filename
          // for deterministic format dispatch in TextExtractor.
          let data = try Data(contentsOf: url, options: [.mappedIfSafe])
          return try extractor.extract(data: data, fileName: filename, options: extractorOptions)
        case .data(let data):
          return try extractor.extract(data: data, fileName: filename, options: extractorOptions)
        }
      }.value
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch let error as TextExtractionError {
      throw mapError(error, filename: filename, format: format)
    } catch {
      throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
    }

    let units = buildUnits(from: extracted, format: format)
    guard !units.isEmpty else {
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    let warnings = extracted.warnings.map { warning -> ExtractionWarning in
      let code: ExtractionWarning.Code = switch warning.code {
      case .lossyEncodingFallback: .lossyEncoding
      default: .readerWarning
      }
      return ExtractionWarning(code: code, message: warning.message)
    }

    let cleanedTitle = extracted.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let title: String? = (cleanedTitle.isEmpty
      || cleanedTitle.caseInsensitiveCompare(filename) == .orderedSame)
      ? nil
      : cleanedTitle

    var metadata: [String: String] = [:]
    if format == .pptx {
      metadata[DocumentMetadataKey.slideCount] = extracted.metadata["slideCount"] ?? String(units.count)
    }

    return ExtractedDocument(
      filename: filename,
      format: format,
      title: title,
      metadata: metadata,
      units: units,
      warnings: warnings
    )
  }

  // MARK: - Unit Mapping

  private func buildUnits(
    from document: ExtractedTextDocument,
    format: BYOKFileFormat
  ) -> [ExtractedUnit] {
    switch format {
    case .pptx where !document.segments.isEmpty:
      return document.segments.enumerated().compactMap { index, segment in
        let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let slideNumber = segment.metadata["slideIndex"].flatMap(Int.init) ?? (index + 1)
        return ExtractedUnit(
          location: .slide(slideNumber),
          title: nil,
          text: text,
          provenance: .native
        )
      }

    case .srt where !document.segments.isEmpty,
      .vtt where !document.segments.isEmpty:
      return groupSubtitleSegments(document.segments)

    default:
      return splitParagraphUnits(document.text)
    }
  }

  private func groupSubtitleSegments(_ segments: [ExtractedTextSegment]) -> [ExtractedUnit] {
    let batchSize = 20
    var units: [ExtractedUnit] = []
    var index = 0

    while index < segments.count {
      let end = min(segments.count, index + batchSize)
      let batch = segments[index..<end]
      let lines = batch.compactMap { segment -> String? in
        let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let start = segment.startTime {
          return "[\(formatTimestamp(start))] \(text)"
        }
        return text
      }

      if !lines.isEmpty {
        let firstStart = batch.compactMap(\.startTime).first
        let lastEnd = batch.compactMap(\.endTime).last ?? batch.compactMap(\.startTime).last
        let label: String
        if let firstStart, let lastEnd, lastEnd > firstStart {
          label = "\(formatTimestamp(firstStart))–\(formatTimestamp(lastEnd))"
        } else if let firstStart {
          label = formatTimestamp(firstStart)
        } else {
          label = "Cue \(index + 1)–\(end)"
        }
        units.append(
          ExtractedUnit(
            location: .timestamp(label),
            title: nil,
            text: lines.joined(separator: "\n"),
            provenance: .native
          )
        )
      }
      index = end
    }

    return units
  }

  private func splitParagraphUnits(_ text: String) -> [ExtractedUnit] {
    let paragraphs = text
      .replacingOccurrences(of: "\r\n", with: "\n")
      .components(separatedBy: "\n\n")
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }

    guard !paragraphs.isEmpty else { return [] }

    // Group paragraphs into bounded units (~3,000 chars) so large DOCX/HTML files
    // stay cleanly addressable without generating hundreds of tiny single-line units.
    let targetChars = 3_000
    var units: [ExtractedUnit] = []
    var currentBatch: [String] = []
    var currentChars = 0
    var batchStartParagraph = 1

    for (zeroIndex, paragraph) in paragraphs.enumerated() {
      let paragraphNumber = zeroIndex + 1
      if !currentBatch.isEmpty, currentChars + paragraph.count > targetChars {
        units.append(
          ExtractedUnit(
            location: .paragraph(batchStartParagraph),
            title: nil,
            text: currentBatch.joined(separator: "\n\n"),
            provenance: .native
          )
        )
        currentBatch = [paragraph]
        currentChars = paragraph.count
        batchStartParagraph = paragraphNumber
      } else {
        currentBatch.append(paragraph)
        currentChars += paragraph.count
      }
    }

    if !currentBatch.isEmpty {
      units.append(
        ExtractedUnit(
          location: .paragraph(batchStartParagraph),
          title: nil,
          text: currentBatch.joined(separator: "\n\n"),
          provenance: .native
        )
      )
    }

    return units
  }

  private func formatTimestamp(_ seconds: TimeInterval) -> String {
    let totalSeconds = max(0, Int(seconds.rounded(.down)))
    let hours = totalSeconds / 3_600
    let minutes = (totalSeconds % 3_600) / 60
    let secs = totalSeconds % 60
    if hours > 0 {
      return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%02d:%02d", minutes, secs)
  }

  private func mapError(
    _ error: TextExtractionError,
    filename: String,
    format: BYOKFileFormat
  ) -> BYOKFileError {
    switch error {
    case .fileTooLarge(let actual, let max):
      return .fileTooLarge(filename: filename, actualBytes: actual, maxBytes: max)
    case .emptyDocument:
      return .noReadableContent(filename: filename)
    case .unsupportedFileType:
      return .unsupportedFormat(filename: filename, mimeType: nil)
    case .unsupportedOnCurrentPlatform:
      return .unsupportedOnCurrentPlatform(format: format)
    case .unreadableTextEncoding:
      return .extractionFailed(filename: filename, reason: error.localizedDescription)
    case .invalidDocument(let reason):
      return .extractionFailed(filename: filename, reason: reason)
    }
  }
}
