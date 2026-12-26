@_exported import BYOKFileImport
import Foundation

public enum DocumentLocation: Codable, Sendable, Equatable, Hashable {
  case lineRange(start: Int, end: Int)
  case page(Int)
  case slide(Int)
  case chapter(Int)
  case paragraph(Int)
  case timestamp(String)
  case sheet(String)

  public var displayLabel: String {
    switch self {
    case .lineRange(let start, let end):
      return start == end ? "Line \(start)" : "Lines \(start)–\(end)"
    case .page(let number):
      return "Page \(number)"
    case .slide(let number):
      return "Slide \(number)"
    case .chapter(let number):
      return "Chapter \(number)"
    case .paragraph(let number):
      return "Paragraph \(number)"
    case .timestamp(let range):
      return range
    case .sheet(let name):
      return "Sheet \(name)"
    }
  }

  /// Compact machine-readable location token suitable for citations and future tools.
  public var token: String {
    switch self {
    case .lineRange(let start, let end):
      return start == end ? "line:\(start)" : "line:\(start)-\(end)"
    case .page(let number):
      return "page:\(number)"
    case .slide(let number):
      return "slide:\(number)"
    case .chapter(let number):
      return "chapter:\(number)"
    case .paragraph(let number):
      return "paragraph:\(number)"
    case .timestamp(let range):
      return "time:\(range)"
    case .sheet(let name):
      return "sheet:\(name)"
    }
  }
}

public enum ExtractionProvenance: String, Codable, Sendable, Equatable, Hashable {
  case native
  case ocr
  case empty
}

public struct ExtractionWarning: Codable, Sendable, Equatable, Hashable {
  public enum Code: String, Codable, Sendable, Equatable, Hashable {
    case lossyEncoding
    case ocrUsed
    case emptyPages
    case encryptedHint
    case fixedLayout
    case partialContent
    case truncated
    case readerWarning
  }

  public let code: Code
  public let message: String
  public let location: DocumentLocation?

  public init(code: Code, message: String, location: DocumentLocation? = nil) {
    self.code = code
    self.message = message
    self.location = location
  }
}

public struct ExtractedUnit: Codable, Sendable, Equatable, Hashable {
  public let location: DocumentLocation
  public let title: String?
  public let text: String
  public let provenance: ExtractionProvenance
  public let estimatedTokens: Int

  public init(
    location: DocumentLocation,
    title: String? = nil,
    text: String,
    provenance: ExtractionProvenance = .native,
    estimatedTokens: Int? = nil
  ) {
    self.location = location
    self.title = title
    self.text = text
    self.provenance = provenance
    self.estimatedTokens = estimatedTokens ?? DocumentTokenEstimator.estimate(text)
  }
}

public struct RenderedDocumentText: Sendable, Equatable {
  public let text: String
  public let wasTruncated: Bool
  public let includedUnitCount: Int
  public let totalUnitCount: Int
  public let estimatedTokens: Int

  public init(
    text: String,
    wasTruncated: Bool,
    includedUnitCount: Int,
    totalUnitCount: Int,
    estimatedTokens: Int
  ) {
    self.text = text
    self.wasTruncated = wasTruncated
    self.includedUnitCount = includedUnitCount
    self.totalUnitCount = totalUnitCount
    self.estimatedTokens = estimatedTokens
  }
}

public struct ExtractedDocument: Codable, Sendable, Equatable {
  public static let currentExtractorVersion = 1

  public let extractorVersion: Int
  public let filename: String
  public let format: BYOKFileFormat
  public let title: String?
  public let units: [ExtractedUnit]
  public let warnings: [ExtractionWarning]
  public let estimatedTokenCount: Int

  public init(
    extractorVersion: Int = ExtractedDocument.currentExtractorVersion,
    filename: String,
    format: BYOKFileFormat,
    title: String? = nil,
    units: [ExtractedUnit],
    warnings: [ExtractionWarning] = [],
    estimatedTokenCount: Int? = nil
  ) {
    self.extractorVersion = extractorVersion
    self.filename = filename
    self.format = format
    self.title = title
    self.units = units
    self.warnings = warnings
    self.estimatedTokenCount = estimatedTokenCount ?? units.reduce(0) { $0 + $1.estimatedTokens }
  }

  public var fullText: String {
    units
      .map(\.text)
      .filter { !$0.isEmpty }
      .joined(separator: "\n\n")
  }

  public var characterCount: Int {
    units.reduce(0) { $0 + $1.text.count }
  }

  /// Formats the extracted document with explicit filename and section/page/slide
  /// markers for LLM prompts, optionally bounding the output length.
  public func renderForPrompt(maxCharacters: Int? = nil) -> RenderedDocumentText {
    let limit = maxCharacters.map { max(1, $0) }
    var header = "File: \(filename)"
    if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines),
      !title.isEmpty,
      title.caseInsensitiveCompare(filename) != .orderedSame
    {
      header += " (\(title))"
    }

    let useSectionMarkers = !format.isRawTextFamily || units.count > 1
    var output = header
    var includedUnits = 0
    var wasTruncated = false

    for unit in units {
      let body = unit.text
      guard !body.isEmpty else { continue }

      let block: String
      if useSectionMarkers {
        var marker = "--- \(unit.location.displayLabel)"
        if let unitTitle = unit.title?.trimmingCharacters(in: .whitespacesAndNewlines), !unitTitle.isEmpty {
          marker += ": \(unitTitle)"
        }
        marker += " ---"
        block = "\n\n\(marker)\n\(body)"
      } else {
        block = "\n\n\(body)"
      }

      if let limit, output.count + block.count > limit {
        let remaining = limit - output.count
        let notice = "\n\n[Truncated: showing \(includedUnits) of \(units.count) sections from \(filename)]"
        if remaining > notice.count + 64 {
          let sliceLength = remaining - notice.count
          output += String(block.prefix(sliceLength))
          includedUnits += 1
        }
        output += "\n\n[Truncated: showing \(includedUnits) of \(units.count) sections from \(filename)]"
        wasTruncated = true
        break
      }

      output += block
      includedUnits += 1
    }

    return RenderedDocumentText(
      text: output,
      wasTruncated: wasTruncated,
      includedUnitCount: includedUnits,
      totalUnitCount: units.count,
      estimatedTokens: DocumentTokenEstimator.estimate(output)
    )
  }
}

public enum DocumentTokenEstimator {
  public static func estimate(_ text: String) -> Int {
    guard !text.isEmpty else { return 0 }
    return max(1, Int(ceil(Double(text.utf8.count) / 4.0)))
  }
}
