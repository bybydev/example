import CoreGraphics
import Foundation
import os

/// Active in-conversation search state passed from the host app's find bar into the native
/// transcript controller. Highlighting is painted at draw time with zero layout cache invalidation.
public struct TranscriptSearchState: Hashable, Sendable {
  public let query: String
  public let activeMessageID: String?
  public let activeOccurrenceInMessage: Int?

  public static let empty = TranscriptSearchState(
    query: "",
    activeMessageID: nil,
    activeOccurrenceInMessage: nil
  )

  public init(
    query: String,
    activeMessageID: String? = nil,
    activeOccurrenceInMessage: Int? = nil
  ) {
    self.query = query
    self.activeMessageID = activeMessageID
    self.activeOccurrenceInMessage = activeOccurrenceInMessage
  }

  public var normalizedQuery: String {
    query.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  public var isActive: Bool {
    !normalizedQuery.isEmpty
  }
}

/// Target for programmatic scroll navigation (global search jump-to-message or in-chat find match).
public enum TranscriptScrollTargetKind: Hashable, Sendable {
  case message(messageID: String)
  case findMatch(messageID: String, query: String, occurrenceInMessage: Int)

  public var messageID: String {
    switch self {
    case .message(let id): id
    case .findMatch(let id, _, _): id
    }
  }
}

/// Tokenized programmatic scroll request so repeated jumps to the same message or match still fire.
public struct TranscriptScrollTarget: Hashable, Sendable {
  public let token: String
  public let kind: TranscriptScrollTargetKind
  public let animated: Bool

  public init(
    token: String,
    kind: TranscriptScrollTargetKind,
    animated: Bool = false
  ) {
    self.token = token
    self.kind = kind
    self.animated = animated
  }
}

/// Precomputed highlight rectangle for an in-chat find match in flipped block coordinates.
public struct TranscriptFindHighlight: Hashable, Sendable {
  public let rect: CGRect
  public let isActive: Bool

  public init(rect: CGRect, isActive: Bool) {
    self.rect = rect
    self.isActive = isActive
  }
}

/// Lightweight per-block search context handed to cells at draw time.
public struct TranscriptBlockSearchContext: Hashable, Sendable {
  public let query: String
  public let activeLocalOccurrence: Int?

  public static let empty = TranscriptBlockSearchContext(query: "", activeLocalOccurrence: nil)

  public init(query: String, activeLocalOccurrence: Int? = nil) {
    self.query = query
    self.activeLocalOccurrence = activeLocalOccurrence
  }

  public var isActive: Bool {
    !query.isEmpty
  }
}

/// One indexed search match inside a flattened `TranscriptBlock`.
public struct TranscriptSearchMatch: Hashable, Sendable {
  public let messageID: String
  public let blockID: TranscriptBlock.ID
  public let blockIndex: Int
  public let occurrenceInMessage: Int
  public let occurrenceInBlock: Int
  public let utf16Range: NSRange

  public init(
    messageID: String,
    blockID: TranscriptBlock.ID,
    blockIndex: Int,
    occurrenceInMessage: Int,
    occurrenceInBlock: Int,
    utf16Range: NSRange
  ) {
    self.messageID = messageID
    self.blockID = blockID
    self.blockIndex = blockIndex
    self.occurrenceInMessage = occurrenceInMessage
    self.occurrenceInBlock = occurrenceInBlock
    self.utf16Range = utf16Range
  }
}

/// Indexed matches across all flattened `[TranscriptBlock]`s for a single search query.
public struct TranscriptSearchIndex: Sendable {
  public let query: String
  public let matches: [TranscriptSearchMatch]
  public let matchCountByBlockID: [TranscriptBlock.ID: Int]
  public let startingOccurrenceInMessageByBlockID: [TranscriptBlock.ID: Int]
  public let matchesByMessageID: [String: [TranscriptSearchMatch]]

  public static let empty = TranscriptSearchIndex(
    query: "",
    matches: [],
    matchCountByBlockID: [:],
    startingOccurrenceInMessageByBlockID: [:],
    matchesByMessageID: [:]
  )

  public var isEmpty: Bool {
    matches.isEmpty
  }

  /// Resolves the per-block search context (query + local active occurrence if this block owns
  /// the active match for `state`).
  public func blockContext(
    for block: TranscriptBlock,
    state: TranscriptSearchState
  ) -> TranscriptBlockSearchContext {
    guard !query.isEmpty, state.isActive else { return .empty }
    guard let blockMatchCount = matchCountByBlockID[block.id], blockMatchCount > 0 else {
      return .empty
    }

    var activeLocal: Int?
    if block.messageID == state.activeMessageID,
      let requestedOcc = state.activeOccurrenceInMessage,
      let startOcc = startingOccurrenceInMessageByBlockID[block.id]
    {
      let totalInMessage = matchesByMessageID[block.messageID]?.count ?? 0
      if totalInMessage > 0 {
        let clampedOcc = min(max(requestedOcc, 0), totalInMessage - 1)
        if clampedOcc >= startOcc && clampedOcc < startOcc + blockMatchCount {
          activeLocal = clampedOcc - startOcc
        }
      }
    }

    return TranscriptBlockSearchContext(query: query, activeLocalOccurrence: activeLocal)
  }

  /// Resolves the best matching `TranscriptSearchMatch` for `(messageID, occurrenceInMessage)`.
  public func resolveMatch(
    messageID: String,
    occurrenceInMessage: Int
  ) -> TranscriptSearchMatch? {
    guard let msgMatches = matchesByMessageID[messageID], !msgMatches.isEmpty else {
      return nil
    }
    let clamped = min(max(occurrenceInMessage, 0), msgMatches.count - 1)
    return msgMatches[clamped]
  }
}

/// Pure Swift cross-platform in-conversation search indexer and CoreText highlight geometry helper.
public enum TranscriptSearchEngine {
  private struct PlainTextCacheState: Sendable {
    var entries: [UInt64: String] = [:]
    var order: [UInt64] = []
  }

  private static let plainTextCache = OSAllocatedUnfairLock(initialState: PlainTextCacheState())
  private static let maxCachedPlainTextEntries = 4_096

  /// Returns all non-overlapping UTF-16 `NSRange`s matching `query` in `text`
  /// (case-insensitive & diacritic-insensitive, aligned on composed grapheme boundaries).
  public static func findUTF16Ranges(of query: String, in text: String) -> [NSRange] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !text.isEmpty else { return [] }

    let ns = text as NSString
    let totalLength = ns.length
    var results: [NSRange] = []
    var searchLocation = 0
    let options: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    while searchLocation < totalLength {
      let searchRange = NSRange(location: searchLocation, length: totalLength - searchLocation)
      let found = ns.range(of: trimmed, options: options, range: searchRange)
      guard found.location != NSNotFound, found.length > 0 else { break }
      let snapped = CoreTextSelectionGeometry.snapToComposedCharacterBoundaries(found, in: text)
      if snapped.length > 0 {
        results.append(snapped)
      }
      searchLocation = max(found.location + found.length, searchLocation + 1)
    }
    return results
  }

  /// Extracts searchable plain text from a `TranscriptBlock` matching visual reading order.
  /// Results for composite blocks (prose, callout, details, footnotes, table) are cached by
  /// `block.contentHash` so repeated keystrokes during in-chat find avoid re-concatenating runs.
  public static func searchablePlainText(for block: TranscriptBlock) -> String {
    switch block.kind {
    case .userBubble(let text):
      return text
    case .codeBlock(_, let code):
      return code
    case .displayMath(let latex):
      return latex
    case .messageError(let text):
      return text
    case .mermaidDiagram, .inlineImage, .attachmentStrip, .interactiveCard,
      .activityTimeline, .messageActions, .statusNotice:
      return ""
    case .prose, .callout, .details, .footnotes, .table:
      break
    }

    let key = block.contentHash
    if let cached = plainTextCache.withLock({ $0.entries[key] }) {
      return cached
    }

    let extracted: String
    switch block.kind {
    case .prose(let payload):
      extracted = plainText(from: payload.elements)
    case .callout(_, let body):
      extracted = plainText(from: body.elements)
    case .details(let summary, let body, _):
      let bodyText = plainText(from: body.elements)
      extracted = bodyText.isEmpty ? summary : "\(summary)\n\(bodyText)"
    case .footnotes(let items):
      extracted = items.map { item in
        let body = plainText(from: item.runs)
        return "[\(item.displayIndex)] \(body)"
      }.joined(separator: "\n")
    case .table(let payload):
      var parts: [String] = []
      parts.reserveCapacity(payload.headers.count + payload.rows.count * max(payload.columnCount, 1))
      for header in payload.headers {
        parts.append(plainText(from: header))
      }
      for row in payload.rows {
        for cell in row {
          parts.append(plainText(from: cell))
        }
      }
      extracted = parts.joined(separator: "\n")
    default:
      extracted = ""
    }

    plainTextCache.withLock { state in
      if state.entries[key] == nil {
        state.entries[key] = extracted
        state.order.append(key)
        if state.entries.count > maxCachedPlainTextEntries {
          let evictCount = maxCachedPlainTextEntries / 4
          let toEvict = state.order.prefix(evictCount)
          for oldKey in toEvict {
            state.entries.removeValue(forKey: oldKey)
          }
          state.order.removeFirst(min(evictCount, state.order.count))
        }
      }
    }
    return extracted
  }

  /// Indexes all occurrences of `query` across `[TranscriptBlock]` in O(total characters).
  public static func index(query: String, in blocks: [TranscriptBlock]) -> TranscriptSearchIndex {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !blocks.isEmpty else { return .empty }

    var allMatches: [TranscriptSearchMatch] = []
    var matchCountByBlockID: [TranscriptBlock.ID: Int] = [:]
    var startingOccByBlockID: [TranscriptBlock.ID: Int] = [:]
    var matchesByMessageID: [String: [TranscriptSearchMatch]] = [:]
    var runningOccByMessageID: [String: Int] = [:]

    for (blockIndex, block) in blocks.enumerated() {
      if (blockIndex & 31) == 0, Task.isCancelled {
        return .empty
      }
      let text = searchablePlainText(for: block)
      guard !text.isEmpty else { continue }
      let ranges = findUTF16Ranges(of: trimmed, in: text)
      guard !ranges.isEmpty else { continue }

      let startOcc = runningOccByMessageID[block.messageID] ?? 0
      startingOccByBlockID[block.id] = startOcc
      matchCountByBlockID[block.id] = ranges.count

      for (localIdx, range) in ranges.enumerated() {
        let match = TranscriptSearchMatch(
          messageID: block.messageID,
          blockID: block.id,
          blockIndex: blockIndex,
          occurrenceInMessage: startOcc + localIdx,
          occurrenceInBlock: localIdx,
          utf16Range: range
        )
        allMatches.append(match)
        matchesByMessageID[block.messageID, default: []].append(match)
      }
      runningOccByMessageID[block.messageID] = startOcc + ranges.count
    }

    return TranscriptSearchIndex(
      query: trimmed,
      matches: allMatches,
      matchCountByBlockID: matchCountByBlockID,
      startingOccurrenceInMessageByBlockID: startingOccByBlockID,
      matchesByMessageID: matchesByMessageID
    )
  }

  /// Computes flipped-coordinate `TranscriptFindHighlight` rects for a single CoreText frame.
  public static func highlightRects(
    for context: TranscriptBlockSearchContext,
    in sendableFrame: SendableCTFrame,
    plainText: String,
    textOrigin: CGPoint,
    occurrenceOffset: Int = 0
  ) -> [TranscriptFindHighlight] {
    guard context.isActive, !plainText.isEmpty else { return [] }
    let ranges = findUTF16Ranges(of: context.query, in: plainText)
    guard !ranges.isEmpty else { return [] }

    var highlights: [TranscriptFindHighlight] = []
    highlights.reserveCapacity(ranges.count)
    for (idx, range) in ranges.enumerated() {
      let isActive = (context.activeLocalOccurrence == (occurrenceOffset + idx))
      let rects = CoreTextSelectionGeometry.selectionRects(
        for: range,
        in: sendableFrame,
        textOrigin: textOrigin
      )
      for rect in rects {
        highlights.append(TranscriptFindHighlight(rect: rect, isActive: isActive))
      }
    }
    return highlights
  }

  /// Computes highlight rects for a collapsible `<details>` block across both summary and body.
  public static func detailsHighlightRects(
    for context: TranscriptBlockSearchContext,
    in data: DetailsLayoutData
  ) -> (summary: [TranscriptFindHighlight], body: [TranscriptFindHighlight]) {
    guard context.isActive else { return ([], []) }
    // `summaryFrame` prefixes `"▸  "` / `"▾  "` (3 UTF-16 code units) before `data.summary`.
    let summaryPrefix = data.isExpanded ? "▾  " : "▸  "
    let summaryFullText = "\(summaryPrefix)\(data.summary)"
    let summaryRanges = findUTF16Ranges(of: context.query, in: summaryFullText)
    var summaryHighlights: [TranscriptFindHighlight] = []
    for (idx, range) in summaryRanges.enumerated() {
      let isActive = (context.activeLocalOccurrence == idx)
      for rect in CoreTextSelectionGeometry.selectionRects(
        for: range,
        in: data.summaryFrame,
        textOrigin: data.summaryOrigin
      ) {
        summaryHighlights.append(TranscriptFindHighlight(rect: rect, isActive: isActive))
      }
    }

    var bodyHighlights: [TranscriptFindHighlight] = []
    if let body = data.body {
      bodyHighlights = highlightRects(
        for: context,
        in: body.frame,
        plainText: body.plainText,
        textOrigin: body.textOrigin,
        occurrenceOffset: summaryRanges.count
      )
    }
    return (summaryHighlights, bodyHighlights)
  }

  /// Computes highlight rects across all visible cells in a Markdown `TableLayoutData`.
  public static func tableHighlightRects(
    for context: TranscriptBlockSearchContext,
    in data: TableLayoutData
  ) -> [TranscriptFindHighlight] {
    guard context.isActive else { return [] }
    var highlights: [TranscriptFindHighlight] = []
    var runningOccurrence = 0

    func processCell(_ cell: TableCellLayout) {
      guard !cell.plainText.isEmpty else { return }
      let ranges = findUTF16Ranges(of: context.query, in: cell.plainText)
      for range in ranges {
        let isActive = (context.activeLocalOccurrence == runningOccurrence)
        runningOccurrence += 1
        let rects = CoreTextSelectionGeometry.selectionRects(
          for: range,
          in: cell.textFrame,
          textOrigin: cell.textOrigin
        )
        for rect in rects {
          highlights.append(TranscriptFindHighlight(rect: rect, isActive: isActive))
        }
      }
    }

    for cell in data.headerCells {
      processCell(cell)
    }
    for row in data.bodyRows {
      for cell in row {
        processCell(cell)
      }
    }
    return highlights
  }

  /// Computes the vertical offset (in block-local flipped coordinates) of the active match inside
  /// a measured `BlockLayoutPayload`, so scrolling lands directly on the matched line.
  public static func verticalOffset(
    for context: TranscriptBlockSearchContext,
    in payload: BlockLayoutPayload
  ) -> CGFloat? {
    guard context.isActive else { return nil }

    func pickY(from highlights: [TranscriptFindHighlight]) -> CGFloat? {
      if let active = highlights.first(where: \.isActive) {
        return active.rect.midY
      }
      return highlights.first?.rect.midY
    }

    switch payload {
    case .prose(let data):
      let rects = highlightRects(
        for: context,
        in: data.frame,
        plainText: data.plainText,
        textOrigin: data.textOrigin
      )
      return pickY(from: rects)

    case .callout(let data):
      guard let body = data.body else { return nil }
      let rects = highlightRects(
        for: context,
        in: body.frame,
        plainText: body.plainText,
        textOrigin: body.textOrigin
      )
      return pickY(from: rects)

    case .details(let data):
      let (summary, body) = detailsHighlightRects(for: context, in: data)
      return pickY(from: summary + body)

    case .footnotes(let data):
      let rects = highlightRects(
        for: context,
        in: data.prose.frame,
        plainText: data.prose.plainText,
        textOrigin: data.prose.textOrigin
      )
      return pickY(from: rects)

    case .userBubble(let data):
      let rects = highlightRects(
        for: context,
        in: data.frame,
        plainText: data.plainText,
        textOrigin: data.textOrigin
      )
      return pickY(from: rects)

    case .codeBlock(let data):
      guard !data.isShowingPreview else { return data.cardRect.minY }
      let rects = highlightRects(
        for: context,
        in: data.frame,
        plainText: data.code,
        textOrigin: CGPoint(x: data.textInsets.leading, y: data.textInsets.top)
      )
      guard let bodyY = pickY(from: rects) else { return nil }
      return data.contentViewportRect.minY + bodyY

    case .table(let data):
      let rects = tableHighlightRects(for: context, in: data)
      guard let tableY = pickY(from: rects) else { return nil }
      return data.cardRect.minY + data.headerHeight + tableY

    case .messageError(let data):
      let rects = highlightRects(
        for: context,
        in: data.frame,
        plainText: data.text,
        textOrigin: data.textOrigin
      )
      return pickY(from: rects)

    case .displayMath, .mermaidDiagram, .inlineImage, .attachmentStrip,
      .interactiveCard, .activityTimeline, .messageActions:
      return nil
    }
  }

  // MARK: - AST Plain Text Helpers

  private static func plainText(from elements: [ProseElement]) -> String {
    var parts: [String] = []
    parts.reserveCapacity(elements.count)
    for element in elements {
      switch element {
      case .heading(_, let runs), .paragraph(let runs), .blockquote(let runs), .listItem(_, _, let runs):
        let s = plainText(from: runs)
        if !s.isEmpty { parts.append(s) }
      case .thematicBreak:
        break
      }
    }
    return parts.joined(separator: "\n")
  }

  private static func plainText(from runs: [InlineRun]) -> String {
    var out = ""
    for run in runs {
      switch run {
      case .text(let s, _, _):
        out += s
      case .inlineCode(let c, _):
        out += c
      case .inlineMath(let latex):
        out += latex
      case .footnoteRef(_, let idx):
        out += "[\(idx)]"
      case .inlineCitation(let idx, _):
        out += "[\(idx)]"
      case .lineBreak:
        out += "\n"
      }
    }
    return out
  }
}
