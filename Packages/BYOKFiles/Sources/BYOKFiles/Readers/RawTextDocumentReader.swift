import BYOKFileImport
import Foundation

/// Preserves exact syntax, indentation, Markdown structure, and CSV/JSON delimiters
/// for plain text, Markdown, source code, and structured text files.
struct RawTextDocumentReader: DocumentReading {
  func canRead(format: BYOKFileFormat) -> Bool {
    format.isRawTextFamily
  }

  func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let data: Data
    switch source {
    case .data(let raw):
      data = raw
    case .fileURL(let url):
      do {
        data = try Data(contentsOf: url, options: [.mappedIfSafe])
      } catch {
        throw BYOKFileError.unreadableFile(filename: filename, reason: error.localizedDescription)
      }
    }

    guard !data.isEmpty else {
      throw BYOKFileError.emptyFile(filename: filename)
    }

    guard let decoded = TextEncodingDetector.decode(data) else {
      throw BYOKFileError.extractionFailed(
        filename: filename,
        reason: "Could not decode file as readable text."
      )
    }

    let normalized = decoded.text
      .replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")

    guard !normalized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    var warnings: [ExtractionWarning] = []
    if decoded.isLossy {
      warnings.append(
        ExtractionWarning(
          code: .lossyEncoding,
          message: "Decoded \(filename) with fallback encoding \(decoded.encoding.rawValue)."
        )
      )
    }

    let lines = splitLines(normalized)
    let units: [ExtractedUnit]
    let documentTitle: String?

    if format == .markdown {
      let parsed = splitMarkdownSections(lines: lines, maxLinesPerUnit: options.maxLinesPerRawTextUnit)
      units = parsed.units
      documentTitle = parsed.firstHeading
    } else {
      units = splitLineChunks(lines: lines, maxLinesPerUnit: options.maxLinesPerRawTextUnit)
      documentTitle = nil
    }

    return ExtractedDocument(
      filename: filename,
      format: format,
      title: documentTitle,
      units: units,
      warnings: warnings
    )
  }

  // MARK: - Line & Markdown Splitting

  private func splitLines(_ text: String) -> [String] {
    var result = text.components(separatedBy: "\n")
    // Drop a single trailing empty element produced by a final newline so
    // line counts match editor 1-based line numbers.
    if result.count > 1, result.last?.isEmpty == true {
      result.removeLast()
    }
    return result
  }

  private func splitLineChunks(lines: [String], maxLinesPerUnit: Int) -> [ExtractedUnit] {
    guard !lines.isEmpty else { return [] }
    var units: [ExtractedUnit] = []
    var startIndex = 0
    while startIndex < lines.count {
      let endIndex = min(lines.count, startIndex + maxLinesPerUnit)
      let chunkText = lines[startIndex..<endIndex].joined(separator: "\n")
      units.append(
        ExtractedUnit(
          location: .lineRange(start: startIndex + 1, end: endIndex),
          title: nil,
          text: chunkText,
          provenance: .native
        )
      )
      startIndex = endIndex
    }
    return units
  }

  private func splitMarkdownSections(
    lines: [String],
    maxLinesPerUnit: Int
  ) -> (units: [ExtractedUnit], firstHeading: String?) {
    struct RawSection {
      let title: String?
      let startLine: Int
      var lines: [String]
    }

    var sections: [RawSection] = []
    var current = RawSection(title: nil, startLine: 1, lines: [])
    var firstHeading: String?
    var activeFenceChar: Character?
    var activeFenceLength = 0

    for (zeroIndex, line) in lines.enumerated() {
      let lineNumber = zeroIndex + 1

      if let fence = parseFenceLine(line) {
        if let active = activeFenceChar {
          if fence.character == active && fence.count >= activeFenceLength && fence.isClosing {
            activeFenceChar = nil
            activeFenceLength = 0
          }
        } else {
          activeFenceChar = fence.character
          activeFenceLength = fence.count
        }
        current.lines.append(line)
        continue
      }

      if activeFenceChar == nil, let headingTitle = parseATXHeading(line) {
        if firstHeading == nil {
          firstHeading = headingTitle
        }
        if !current.lines.isEmpty {
          sections.append(current)
        }
        current = RawSection(title: headingTitle, startLine: lineNumber, lines: [line])
      } else {
        current.lines.append(line)
      }
    }

    if !current.lines.isEmpty {
      sections.append(current)
    }

    var units: [ExtractedUnit] = []
    for section in sections {
      var offset = 0
      while offset < section.lines.count {
        let count = min(maxLinesPerUnit, section.lines.count - offset)
        let slice = section.lines[offset..<(offset + count)]
        let startLine = section.startLine + offset
        let endLine = startLine + count - 1
        let text = slice.joined(separator: "\n")
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          units.append(
            ExtractedUnit(
              location: .lineRange(start: startLine, end: endLine),
              title: section.title,
              text: text,
              provenance: .native
            )
          )
        }
        offset += count
      }
    }

    return (units, firstHeading)
  }

  private func parseFenceLine(_ line: String) -> (character: Character, count: Int, isClosing: Bool)? {
    let trimmedLeading = line.drop { $0 == " " }
    let leadingSpaces = line.count - trimmedLeading.count
    guard leadingSpaces <= 3, let first = trimmedLeading.first, first == "`" || first == "~" else {
      return nil
    }
    let run = trimmedLeading.prefix { $0 == first }
    guard run.count >= 3 else { return nil }
    let rest = trimmedLeading.dropFirst(run.count)
    if first == "`" && rest.contains("`") {
      return nil
    }
    let isClosing = rest.allSatisfy { $0 == " " || $0 == "\t" }
    return (first, run.count, isClosing)
  }

  private func parseATXHeading(_ line: String) -> String? {
    let trimmedLeading = line.drop { $0 == " " }
    let leadingSpaces = line.count - trimmedLeading.count
    guard leadingSpaces <= 3 else { return nil }

    let hashes = trimmedLeading.prefix { $0 == "#" }
    guard (1...6).contains(hashes.count) else { return nil }

    let remainder = trimmedLeading.dropFirst(hashes.count)
    guard let firstAfter = remainder.first, firstAfter == " " || firstAfter == "\t" else {
      return nil
    }

    var title = String(remainder).trimmingCharacters(in: .whitespaces)
    // Strip optional closing ATX hashes (`## Title ##`).
    while title.hasSuffix("#") {
      let withoutTrailing = title.dropLast()
      if withoutTrailing.last == " " || withoutTrailing.last == "\t" || withoutTrailing.isEmpty {
        title = String(withoutTrailing).trimmingCharacters(in: .whitespaces)
      } else {
        break
      }
    }
    return title.isEmpty ? nil : title
  }
}
