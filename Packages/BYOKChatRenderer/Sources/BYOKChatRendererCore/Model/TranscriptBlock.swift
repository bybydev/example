import Foundation

/// Style flags for inline text runs within prose, callouts, details, footnotes, and table cells.
public struct InlineTextStyle: OptionSet, Hashable, Sendable {
  public let rawValue: UInt8

  public init(rawValue: UInt8) {
    self.rawValue = rawValue
  }

  public static let bold = InlineTextStyle(rawValue: 1 << 0)
  public static let italic = InlineTextStyle(rawValue: 1 << 1)
  public static let strikethrough = InlineTextStyle(rawValue: 1 << 2)
}

/// One inline run inside a prose paragraph, heading, list item, blockquote, callout, or footnote.
public enum InlineRun: Hashable, Sendable {
  case text(String, style: InlineTextStyle, linkURL: String?)
  case inlineCode(String, linkURL: String?)
  case inlineMath(latex: String)
  case footnoteRef(identifier: String, displayIndex: Int)
  case inlineCitation(index: Int, url: String)
  case lineBreak
}

/// Structured element inside a chunked prose block.
public enum ProseElement: Hashable, Sendable {
  case heading(level: Int, runs: [InlineRun])
  case paragraph(runs: [InlineRun])
  case listItem(marker: String, indentLevel: Int, runs: [InlineRun])
  case blockquote(runs: [InlineRun])
  case thematicBreak
}

/// Payload for a virtualized prose block (one or more Markdown prose elements).
public struct ProsePayload: Hashable, Sendable {
  public let elements: [ProseElement]
  public let plainTextLength: Int

  public init(elements: [ProseElement], plainTextLength: Int) {
    self.elements = elements
    self.plainTextLength = plainTextLength
  }
}

/// GitHub Flavored Markdown alert/callout categories (`> [!NOTE]`, etc.).
public enum CalloutKind: String, Hashable, Sendable, CaseIterable {
  case note
  case tip
  case important
  case warning
  case caution

  public var displayTitle: String {
    switch self {
    case .note: "Note"
    case .tip: "Tip"
    case .important: "Important"
    case .warning: "Warning"
    case .caution: "Caution"
    }
  }

  public func accentRGBA(isDark: Bool) -> RGBA {
    switch self {
    case .note:
      return isDark
        ? RGBA(r: 0.35, g: 0.65, b: 1.0, a: 1)
        : RGBA(r: 0.09, g: 0.42, b: 0.85, a: 1)
    case .tip:
      return isDark
        ? RGBA(r: 0.25, g: 0.78, b: 0.45, a: 1)
        : RGBA(r: 0.10, g: 0.55, b: 0.28, a: 1)
    case .important:
      return isDark
        ? RGBA(r: 0.67, g: 0.50, b: 0.98, a: 1)
        : RGBA(r: 0.51, g: 0.31, b: 0.87, a: 1)
    case .warning:
      return isDark
        ? RGBA(r: 0.95, g: 0.72, b: 0.25, a: 1)
        : RGBA(r: 0.74, g: 0.48, b: 0.04, a: 1)
    case .caution:
      return isDark
        ? RGBA(r: 0.97, g: 0.44, b: 0.40, a: 1)
        : RGBA(r: 0.82, g: 0.18, b: 0.18, a: 1)
    }
  }
}

/// One footnote definition rendered inside a `.footnotes` block at the bottom of a message.
public struct FootnoteItem: Hashable, Sendable {
  public let identifier: String
  public let displayIndex: Int
  public let runs: [InlineRun]

  public init(identifier: String, displayIndex: Int, runs: [InlineRun]) {
    self.identifier = identifier
    self.displayIndex = displayIndex
    self.runs = runs
  }
}

/// Column alignment for Markdown tables.
public enum TableColumnAlignment: UInt8, Hashable, Sendable {
  case left = 0
  case center = 1
  case right = 2
}

/// Payload for a virtualized Markdown table block.
public struct TablePayload: Hashable, Sendable {
  public let alignments: [TableColumnAlignment]
  public let headers: [[InlineRun]]
  public let rows: [[[InlineRun]]]

  public init(
    alignments: [TableColumnAlignment],
    headers: [[InlineRun]],
    rows: [[[InlineRun]]]
  ) {
    self.alignments = alignments
    self.headers = headers
    self.rows = rows
  }

  public var columnCount: Int {
    max(
      alignments.count,
      headers.count,
      rows.map(\.count).max() ?? 0
    )
  }

  /// Reconstructs clean GFM Markdown representation for Copy as Markdown and full-screen view.
  public var markdownText: String {
    let cols = max(columnCount, 1)
    func formatCell(_ runs: [InlineRun]) -> String {
      Self.markdownString(from: runs)
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "|", with: "\\|")
        .trimmingCharacters(in: .whitespaces)
    }

    var lines: [String] = []
    let headerCells = (0..<cols).map { col in
      col < headers.count ? formatCell(headers[col]) : ""
    }
    lines.append("| " + headerCells.joined(separator: " | ") + " |")

    let separatorCells = (0..<cols).map { col -> String in
      let alignment = col < alignments.count ? alignments[col] : .left
      switch alignment {
      case .left: return ":---"
      case .center: return ":---:"
      case .right: return "---:"
      }
    }
    lines.append("| " + separatorCells.joined(separator: " | ") + " |")

    for row in rows {
      let rowCells = (0..<cols).map { col in
        col < row.count ? formatCell(row[col]) : ""
      }
      lines.append("| " + rowCells.joined(separator: " | ") + " |")
    }
    return lines.joined(separator: "\n")
  }

  /// Tab-separated plain-text export for spreadsheet paste (Excel / Numbers / Sheets).
  public var tsvText: String {
    let cols = max(columnCount, 1)
    func formatCell(_ runs: [InlineRun]) -> String {
      Self.plainString(from: runs)
        .replacingOccurrences(of: "\t", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .trimmingCharacters(in: .whitespaces)
    }

    var lines: [String] = []
    lines.append(
      (0..<cols).map { $0 < headers.count ? formatCell(headers[$0]) : "" }.joined(separator: "\t")
    )
    for row in rows {
      lines.append(
        (0..<cols).map { $0 < row.count ? formatCell(row[$0]) : "" }.joined(separator: "\t")
      )
    }
    return lines.joined(separator: "\n")
  }

  private static func markdownString(from runs: [InlineRun]) -> String {
    runs.map { run in
      switch run {
      case .text(let s, let style, let url):
        var out = s
        if style.contains(.bold) && style.contains(.italic) {
          out = "***\(out)***"
        } else if style.contains(.bold) {
          out = "**\(out)**"
        } else if style.contains(.italic) {
          out = "*\(out)*"
        }
        if style.contains(.strikethrough) {
          out = "~~\(out)~~"
        }
        if let url {
          return "[\(out)](\(url))"
        }
        return out
      case .inlineCode(let c, let url):
        let code = "`\(c)`"
        return url.map { "[\(code)](\($0))" } ?? code
      case .inlineMath(let latex):
        return "$\(latex)$"
      case .footnoteRef(_, let idx):
        return "[\(idx)]"
      case .inlineCitation(let idx, let url):
        return "[\(idx)](\(url))"
      case .lineBreak:
        return " "
      }
    }.joined()
  }

  private static func plainString(from runs: [InlineRun]) -> String {
    runs.map { run in
      switch run {
      case .text(let s, _, _): s
      case .inlineCode(let c, _): c
      case .inlineMath(let latex): latex
      case .footnoteRef(_, let idx): "[\(idx)]"
      case .inlineCitation(let idx, _): "[\(idx)]"
      case .lineBreak: " "
      }
    }.joined()
  }
}

/// Per-block interactive display state (expand/collapse for `<details>`, long code blocks,
/// and the locked reasoning/tool-call timeline + per-sub-item expansion; soft-wrap and
/// line-number toggles for code blocks). Keyed by `TranscriptBlock.ID` and hashed into
/// `LayoutKey.expandedStateHash` so toggling hits the LRU cache on repeat toggles.
public struct BlockDisplayState: Hashable, Sendable {
  public var isExpanded: Bool
  public var isSoftWrapped: Bool
  public var showLineNumbers: Bool
  public var isShowingSource: Bool
  public var isShowingPreview: Bool
  public var expandedStepIDs: Set<String>
  public var isShowingAllTimelineSteps: Bool

  public static let `default` = BlockDisplayState(
    isExpanded: false,
    isSoftWrapped: false,
    showLineNumbers: true,
    isShowingSource: false,
    isShowingPreview: false,
    expandedStepIDs: [],
    isShowingAllTimelineSteps: false
  )

  public init(
    isExpanded: Bool = false,
    isSoftWrapped: Bool = false,
    showLineNumbers: Bool = true,
    isShowingSource: Bool = false,
    isShowingPreview: Bool = false,
    expandedStepIDs: Set<String> = [],
    isShowingAllTimelineSteps: Bool = false
  ) {
    self.isExpanded = isExpanded
    self.isSoftWrapped = isSoftWrapped
    self.showLineNumbers = showLineNumbers
    self.isShowingSource = isShowingSource
    self.isShowingPreview = isShowingPreview
    self.expandedStepIDs = expandedStepIDs
    self.isShowingAllTimelineSteps = isShowingAllTimelineSteps
  }

  public var stateHash: UInt64 {
    var hasher = ContentHasher()
    hasher.combine(isExpanded)
    hasher.combine(isSoftWrapped)
    hasher.combine(showLineNumbers)
    hasher.combine(isShowingSource)
    hasher.combine(isShowingPreview)
    hasher.combine(isShowingAllTimelineSteps)
    let sortedSteps = expandedStepIDs.sorted()
    hasher.combine(sortedSteps.count)
    for stepID in sortedSteps {
      hasher.combine(stepID)
    }
    return hasher.finalize()
  }
}

/// Descriptor for a hosted interactive SwiftUI card embedded inside the virtualized transcript
/// (used for rare interactive MCP tool-approval and elicitation forms without hurting scroll speed).
public struct TranscriptInteractiveCardDescriptor: Identifiable, Hashable, Sendable {
  public let id: String
  public let estimatedHeight: CGFloat
  public let revision: UInt64

  public init(
    id: String,
    estimatedHeight: CGFloat = 220,
    revision: UInt64 = 0
  ) {
    self.id = id
    self.estimatedHeight = max(60, estimatedHeight)
    self.revision = revision
  }
}

/// Payload for an inline Markdown or HTML image (`![alt](url)`, `data:image/...`, `<img src="...">`).
public struct InlineImagePayload: Hashable, Sendable {
  public let urlString: String
  public let altText: String?

  public init(urlString: String, altText: String? = nil) {
    self.urlString = urlString
    self.altText = altText
  }
}

/// Payload for a horizontal strip of image and/or file attachments on a user or assistant message.
public struct AttachmentStripPayload: Hashable, Sendable {
  public let items: [TranscriptAttachmentItem]
  public let isUserMessage: Bool

  public init(items: [TranscriptAttachmentItem], isUserMessage: Bool) {
    self.items = items
    self.isUserMessage = isUserMessage
  }
}

/// Kind of a single virtualized block in the flat transcript stream.
public enum BlockKind: Hashable, Sendable {
  case userBubble(text: String)
  case activityTimeline(TranscriptActivityTimelinePayload)
  case prose(ProsePayload)
  case callout(kind: CalloutKind, body: ProsePayload)
  case details(summary: String, body: ProsePayload, isClosed: Bool)
  case footnotes([FootnoteItem])
  case codeBlock(language: String?, code: String)
  case mermaidDiagram(source: String)
  case table(TablePayload)
  case displayMath(latex: String)
  case inlineImage(InlineImagePayload)
  case attachmentStrip(AttachmentStripPayload)
  case interactiveCard(TranscriptInteractiveCardDescriptor)
  case messageError(text: String)
  case statusNotice(TranscriptStatusBannerPayload)
  case messageActions(TranscriptMessageActionPayload)

  /// Compact discriminant tag included in `LayoutKey`.
  public var kindTag: UInt8 {
    switch self {
    case .userBubble: 1
    case .prose: 2
    case .codeBlock: 3
    case .table: 4
    case .displayMath: 5
    case .messageError: 6
    case .callout: 7
    case .details: 8
    case .footnotes: 9
    case .activityTimeline: 10
    case .messageActions: 11
    case .mermaidDiagram: 12
    case .statusNotice: 13
    case .inlineImage: 14
    case .attachmentStrip: 15
    case .interactiveCard: 16
    }
  }

  /// Stable prefix for `TranscriptBlock.ID.localKey`.
  public var keyPrefix: String {
    switch self {
    case .userBubble: "user"
    case .activityTimeline: "timeline"
    case .prose: "prose"
    case .callout: "callout"
    case .details: "details"
    case .footnotes: "footnotes"
    case .codeBlock: "code"
    case .mermaidDiagram: "mermaid"
    case .table: "table"
    case .displayMath: "math"
    case .inlineImage: "image"
    case .attachmentStrip: "attachments"
    case .interactiveCard: "interactive"
    case .messageError: "error"
    case .statusNotice: "status"
    case .messageActions: "actions"
    }
  }
}

/// One virtualized block inside the flat transcript array fed to UIKit/AppKit hosts.
public struct TranscriptBlock: Identifiable, Hashable, Sendable {
  public struct ID: Hashable, Sendable {
    public let messageID: String
    public let localKey: String

    public init(messageID: String, localKey: String) {
      self.messageID = messageID
      self.localKey = localKey
    }
  }

  public let id: ID
  public let messageID: String
  public let role: TranscriptRole
  public let kind: BlockKind
  public let contentHash: UInt64
  public let isStreamingTail: Bool
  public let isMessageEnd: Bool

  public init(
    id: ID,
    messageID: String,
    role: TranscriptRole,
    kind: BlockKind,
    contentHash: UInt64,
    isStreamingTail: Bool = false,
    isMessageEnd: Bool = false
  ) {
    self.id = id
    self.messageID = messageID
    self.role = role
    self.kind = kind
    self.contentHash = contentHash
    self.isStreamingTail = isStreamingTail
    self.isMessageEnd = isMessageEnd
  }
}
