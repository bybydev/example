import AppKit
import BYOKchatProviderCore
import Foundation
import MacAppFoundation
import QuartzCore
import SwiftUI
import os

// MARK: - Transcript Environment Keys

private struct MacTranscriptFontSizeKey: EnvironmentKey {
  static let defaultValue: CGFloat = 15
}

struct MacTranscriptFindContext: Equatable, Sendable {
  let query: String
  let activeMessageID: ChatMessageID?
  let activeOccurrenceInMessage: Int?
  let scrollToken: UUID?
  let scrollDelayMilliseconds: Int
  let bottomInset: CGFloat

  init(
    query: String,
    activeMessageID: ChatMessageID?,
    activeOccurrenceInMessage: Int?,
    scrollToken: UUID? = nil,
    scrollDelayMilliseconds: Int = 0,
    bottomInset: CGFloat = 0
  ) {
    self.query = query
    self.activeMessageID = activeMessageID
    self.activeOccurrenceInMessage = activeOccurrenceInMessage
    self.scrollToken = scrollToken
    self.scrollDelayMilliseconds = scrollDelayMilliseconds
    self.bottomInset = bottomInset
  }

  static let empty = MacTranscriptFindContext(
    query: "",
    activeMessageID: nil,
    activeOccurrenceInMessage: nil
  )

  var isActive: Bool {
    !query.isEmpty
  }
}

@MainActor
final class MacTranscriptFindScrollTracker {
  weak var activeAnchorView: NSView?
}

private struct MacTranscriptFindScrollTrackerKey: EnvironmentKey {
  static let defaultValue: MacTranscriptFindScrollTracker? = nil
}

private struct MacTranscriptFindContextKey: EnvironmentKey {
  static let defaultValue = MacTranscriptFindContext.empty
}

extension EnvironmentValues {
  var macTranscriptFontSize: CGFloat {
    get { self[MacTranscriptFontSizeKey.self] }
    set { self[MacTranscriptFontSizeKey.self] = newValue }
  }

  var macTranscriptFind: MacTranscriptFindContext {
    get { self[MacTranscriptFindContextKey.self] }
    set { self[MacTranscriptFindContextKey.self] = newValue }
  }

  var macTranscriptFindScrollTracker: MacTranscriptFindScrollTracker? {
    get { self[MacTranscriptFindScrollTrackerKey.self] }
    set { self[MacTranscriptFindScrollTrackerKey.self] = newValue }
  }
}

@MainActor
enum MacTranscriptFindScrollHelper {
  private static let topFindBarPadding: CGFloat = 56

  static func scrollToVerticalCenter(
    rect: NSRect,
    in sourceView: NSView,
    bottomInset: CGFloat,
    scrollHorizontally: Bool = false,
    animated: Bool = true
  ) {
    guard sourceView.window != nil,
      let scrollView = enclosingTranscriptScrollView(for: sourceView),
      let documentView = scrollView.documentView
    else { return }

    if scrollHorizontally,
      let horizontalScroll = enclosingHorizontalScrollView(for: sourceView, below: scrollView),
      let horizontalDoc = horizontalScroll.documentView
    {
      let rectInHorizontal = sourceView.convert(rect, to: horizontalDoc)
      let hClipBounds = horizontalScroll.contentView.bounds
      if horizontalDoc.bounds.width > hClipBounds.width + 2 {
        let desiredX = rectInHorizontal.midX - (hClipBounds.width / 2)
        let maxX = max(0, horizontalDoc.bounds.width - hClipBounds.width)
        let clampedX = min(max(desiredX, 0), maxX)
        if abs(hClipBounds.origin.x - clampedX) > 4 {
          let targetHPoint = NSPoint(x: clampedX, y: hClipBounds.origin.y)
          if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !animated {
            horizontalScroll.contentView.scroll(to: targetHPoint)
            horizontalScroll.reflectScrolledClipView(horizontalScroll.contentView)
          } else {
            NSAnimationContext.runAnimationGroup { context in
              context.duration = 0.18
              context.timingFunction = CAMediaTimingFunction(name: .easeOut)
              horizontalScroll.contentView.animator().setBoundsOrigin(targetHPoint)
            } completionHandler: {
              Task { @MainActor [weak horizontalScroll] in
                guard let horizontalScroll else { return }
                horizontalScroll.reflectScrolledClipView(horizontalScroll.contentView)
              }
            }
          }
        }
      }
    }

    let rectInDocument = sourceView.convert(rect, to: documentView)
    let clipBounds = scrollView.contentView.bounds
    let docHeight = documentView.bounds.height
    guard clipBounds.height > 40, docHeight > clipBounds.height + 1 else { return }

    let topClearance = min(topFindBarPadding, clipBounds.height * 0.25)
    let bottomClearance = max(0, min(bottomInset, clipBounds.height * 0.45))
    let usableHeight = max(40, clipBounds.height - topClearance - bottomClearance)

    let desiredY: CGFloat
    if documentView.isFlipped {
      let targetVisualCenterY = topClearance + (usableHeight / 2)
      desiredY = rectInDocument.midY - targetVisualCenterY
    } else {
      let targetVisualCenterFromBottom = bottomClearance + (usableHeight / 2)
      desiredY = rectInDocument.midY - targetVisualCenterFromBottom
    }

    let maxY = max(0, docHeight - clipBounds.height)
    let clampedY = min(max(desiredY, 0), maxY)
    guard abs(clipBounds.origin.y - clampedY) > 3 else { return }

    let targetPoint = NSPoint(x: clipBounds.origin.x, y: clampedY)
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !animated {
      scrollView.contentView.scroll(to: targetPoint)
      scrollView.reflectScrolledClipView(scrollView.contentView)
    } else {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0.2
        context.timingFunction = CAMediaTimingFunction(name: .easeOut)
        scrollView.contentView.animator().setBoundsOrigin(targetPoint)
      } completionHandler: {
        Task { @MainActor [weak scrollView] in
          guard let scrollView else { return }
          scrollView.reflectScrolledClipView(scrollView.contentView)
        }
      }
    }
  }

  private static func enclosingTranscriptScrollView(for view: NSView) -> NSScrollView? {
    var cursor: NSView? = view.superview
    var fallback: NSScrollView?
    while let current = cursor {
      if let scroll = current as? NSScrollView {
        if scroll.documentView is NSTableView {
          return scroll
        }
        if let doc = scroll.documentView,
          doc.bounds.height > scroll.contentView.bounds.height + 1
        {
          fallback = scroll
        }
      }
      cursor = current.superview
    }
    return fallback
  }

  private static func enclosingHorizontalScrollView(
    for view: NSView,
    below transcriptScrollView: NSScrollView
  ) -> NSScrollView? {
    var cursor: NSView? = view.superview
    while let current = cursor, current !== transcriptScrollView {
      if let scroll = current as? NSScrollView,
        !(scroll.documentView is NSTableView),
        let doc = scroll.documentView,
        doc.bounds.width > scroll.contentView.bounds.width + 1
      {
        return scroll
      }
      cursor = current.superview
    }
    return nil
  }
}

extension View {
  @ViewBuilder
  func macTranscriptFindScrollTarget(
    isActive: Bool,
    relativeY: CGFloat = 0.5,
    scrollHorizontally: Bool = false
  ) -> some View {
    if isActive {
      background(
        MacTranscriptFindScrollAnchor(
          relativeY: relativeY,
          scrollHorizontally: scrollHorizontally
        )
        .allowsHitTesting(false)
      )
    } else {
      self
    }
  }
}

@MainActor
private struct MacTranscriptFindScrollAnchor: NSViewRepresentable {
  let relativeY: CGFloat
  let scrollHorizontally: Bool

  @Environment(\.macTranscriptFind) private var findContext
  @Environment(\.macTranscriptIsActive) private var isTranscriptActive
  @Environment(\.macTranscriptFindScrollTracker) private var tracker

  func makeNSView(context: Context) -> MacTranscriptFindScrollAnchorView {
    let view = MacTranscriptFindScrollAnchorView()
    view.update(
      isEnabled: isTranscriptActive,
      context: findContext,
      relativeY: relativeY,
      scrollHorizontally: scrollHorizontally,
      tracker: tracker
    )
    return view
  }

  func updateNSView(_ nsView: MacTranscriptFindScrollAnchorView, context: Context) {
    nsView.update(
      isEnabled: isTranscriptActive,
      context: findContext,
      relativeY: relativeY,
      scrollHorizontally: scrollHorizontally,
      tracker: tracker
    )
  }

  static func dismantleNSView(_ nsView: MacTranscriptFindScrollAnchorView, coordinator: ()) {
    nsView.cancelPendingScroll()
  }
}

@MainActor
private final class MacTranscriptFindScrollAnchorView: NSView {
  private var isEnabled = false
  private var pendingToken: UUID?
  private var delayMilliseconds = 0
  private var bottomInset: CGFloat = 0
  private var relativeY: CGFloat = 0.5
  private var scrollHorizontally = false
  private var lastHandledToken: UUID?
  private weak var tracker: MacTranscriptFindScrollTracker?
  private var scrollTask: Task<Void, Never>?

  func cancelPendingScroll() {
    scrollTask?.cancel()
    scrollTask = nil
    if tracker?.activeAnchorView === self {
      tracker?.activeAnchorView = nil
    }
  }

  override var isFlipped: Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  func update(
    isEnabled: Bool,
    context: MacTranscriptFindContext,
    relativeY: CGFloat,
    scrollHorizontally: Bool,
    tracker: MacTranscriptFindScrollTracker?
  ) {
    self.isEnabled = isEnabled
    self.relativeY = min(max(relativeY, 0), 1)
    self.scrollHorizontally = scrollHorizontally
    self.delayMilliseconds = context.scrollDelayMilliseconds
    self.bottomInset = context.bottomInset
    self.tracker = tracker
    if let token = context.scrollToken {
      pendingToken = token
    }
    if window != nil && isEnabled {
      tracker?.activeAnchorView = self
    }
    scheduleScrollIfNeeded()
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window != nil && isEnabled {
      tracker?.activeAnchorView = self
      scheduleScrollIfNeeded()
    } else {
      if tracker?.activeAnchorView === self {
        tracker?.activeAnchorView = nil
      }
      scrollTask?.cancel()
      scrollTask = nil
    }
  }

  private func scheduleScrollIfNeeded() {
    guard isEnabled,
      window != nil,
      let token = pendingToken,
      lastHandledToken != token
    else { return }

    lastHandledToken = token
    let delay = delayMilliseconds
    let inset = bottomInset
    let horizontal = scrollHorizontally
    scrollTask?.cancel()
    scrollTask = Task { @MainActor [weak self] in
      guard let self else { return }
      if delay > 0 {
        do {
          try await Task.sleep(for: .milliseconds(delay))
        } catch {
          return
        }
      } else {
        await Task.yield()
      }
      guard !Task.isCancelled, self.window != nil, self.isEnabled, self.bounds.height > 0 else {
        return
      }
      let effectiveY = self.bounds.height <= 64 ? 0.5 : self.relativeY
      let targetY = self.bounds.height * effectiveY
      let targetRect = NSRect(x: self.bounds.minX, y: max(0, targetY - 10), width: self.bounds.width, height: 20)
      MacTranscriptFindScrollHelper.scrollToVerticalCenter(
        rect: targetRect,
        in: self,
        bottomInset: inset,
        scrollHorizontally: horizontal,
        animated: true
      )
    }
  }
}

// MARK: - In-Conversation Find Support

struct MacTranscriptFindMatch: Equatable, Sendable {
  let messageID: ChatMessageID
  let occurrenceInMessage: Int
}

struct MacTranscriptFindIndex: Equatable, Sendable {
  let query: String
  let matches: [MacTranscriptFindMatch]
  let countsByMessageID: [ChatMessageID: Int]

  static let empty = MacTranscriptFindIndex(query: "", matches: [], countsByMessageID: [:])

  var totalMatches: Int { matches.count }
}

enum MacTranscriptFindSupport {
  private struct VisibleSegmentsCacheState: Sendable {
    var entries: [String: [String]] = [:]
    var order: [String] = []
  }

  private static let visibleSegmentsCache = OSAllocatedUnfairLock(
    initialState: VisibleSegmentsCacheState()
  )
  private static let maxCachedVisibleSegmentEntries = 2_048

  /// Runs `search(query:in:)` off the main thread with cooperative cancellation propagation.
  nonisolated static func searchAsync(
    query rawQuery: String,
    in messages: [ChatMessage]
  ) async -> MacTranscriptFindIndex {
    let worker = Task.detached(priority: .userInitiated) {
      search(query: rawQuery, in: messages)
    }
    return await withTaskCancellationHandler {
      await worker.value
    } onCancel: {
      worker.cancel()
    }
  }

  /// Searches only visible user-facing text in a single conversation's user and
  /// assistant messages (excluding collapsed reasoning, raw Markdown syntax,
  /// hidden URLs, display LaTeX, and Mermaid diagram source).
  static func search(query rawQuery: String, in messages: [ChatMessage]) -> MacTranscriptFindIndex {
    let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return .empty }

    var matches: [MacTranscriptFindMatch] = []
    var counts: [ChatMessageID: Int] = [:]

    for (idx, message) in messages.enumerated() {
      if (idx & 7) == 0, Task.isCancelled {
        return .empty
      }
      var messageMatchCount = 0
      for text in visibleTextSegments(for: message) where !text.isEmpty {
        var searchStart = text.startIndex
        while searchStart < text.endIndex,
          let found = text.range(
            of: query,
            options: [.caseInsensitive, .diacriticInsensitive],
            range: searchStart..<text.endIndex
          )
        {
          matches.append(
            MacTranscriptFindMatch(
              messageID: message.id,
              occurrenceInMessage: messageMatchCount
            )
          )
          messageMatchCount += 1
          searchStart = found.upperBound
        }
      }
      if messageMatchCount > 0 {
        counts[message.id] = messageMatchCount
      }
    }

    return MacTranscriptFindIndex(
      query: query,
      matches: matches,
      countsByMessageID: counts
    )
  }

  static func containsMatch(in text: String, query: String) -> Bool {
    guard !query.isEmpty, !text.isEmpty else { return false }
    return text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
  }

  static func nsRangeOfOccurrence(
    _ occurrence: Int,
    query: String,
    in text: String
  ) -> NSRange? {
    guard !query.isEmpty, !text.isEmpty, occurrence >= 0 else { return nil }
    let nsString = text as NSString
    var searchLocation = 0
    var current = 0
    while searchLocation < nsString.length {
      let remaining = NSRange(location: searchLocation, length: nsString.length - searchLocation)
      let found = nsString.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: remaining
      )
      guard found.location != NSNotFound, found.length > 0 else { break }
      if current == occurrence {
        return found
      }
      current += 1
      searchLocation = found.location + found.length
    }
    return nil
  }

  static func relativeVerticalOffset(
    forOccurrence occurrence: Int,
    query: String,
    in text: String
  ) -> CGFloat {
    guard !query.isEmpty, !text.isEmpty, occurrence >= 0 else { return 0.5 }
    var searchStart = text.startIndex
    var current = 0
    while searchStart < text.endIndex,
      let found = text.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<text.endIndex
      )
    {
      if current == occurrence {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.count >= 3 {
          let lineIndex = text[..<found.lowerBound].reduce(into: 0) { count, ch in
            if ch == "\n" { count += 1 }
          }
          return min(max((CGFloat(lineIndex) + 0.5) / CGFloat(lines.count), 0.02), 0.98)
        }
        let totalChars = max(text.count, 1)
        let lower = text.distance(from: text.startIndex, to: found.lowerBound)
        let upper = text.distance(from: text.startIndex, to: found.upperBound)
        let mid = CGFloat(lower + upper) / 2.0
        return min(max(mid / CGFloat(totalChars), 0.05), 0.95)
      }
      current += 1
      searchStart = found.upperBound
    }
    return 0.5
  }

  static func estimatedMessageAnchor(
    occurrenceInMessage: Int,
    totalInMessage: Int
  ) -> UnitPoint {
    guard totalInMessage > 1 else { return .center }
    let ratio = Double(occurrenceInMessage) / Double(max(totalInMessage - 1, 1))
    if ratio <= 0.25 { return .top }
    if ratio >= 0.75 { return .bottom }
    return .center
  }

  static func matchCount(in text: String, query: String) -> Int {
    guard !query.isEmpty, !text.isEmpty else { return 0 }
    var count = 0
    var searchStart = text.startIndex
    while searchStart < text.endIndex,
      let found = text.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<text.endIndex
      )
    {
      count += 1
      searchStart = found.upperBound
    }
    return count
  }

  static func matchCount(inMarkdownSegment markdown: String, useLaTeX: Bool, query: String) -> Int {
    guard !query.isEmpty, !markdown.isEmpty else { return 0 }
    return visibleTextSegments(forMarkdownSegment: markdown, useLaTeX: useLaTeX).reduce(0) { partial, text in
      partial + matchCount(in: text, query: query)
    }
  }

  static func matchCount(in table: MacParsedMarkdownTable, query: String) -> Int {
    guard !query.isEmpty else { return 0 }
    var total = 0
    for header in table.headers {
      total += matchCount(in: visiblePlainText(fromInlineMarkdown: header), query: query)
    }
    for row in table.rows {
      for cell in row {
        total += matchCount(in: visiblePlainText(fromInlineMarkdown: cell), query: query)
      }
    }
    return total
  }

  static func matchCount(in block: MacAnswerContentBlock, query: String) -> Int {
    guard !query.isEmpty else { return 0 }
    return visibleTextSegments(forBlock: block).reduce(0) { partial, text in
      partial + matchCount(in: text, query: query)
    }
  }

  static func assistantMarkdownContainsMatch(_ markdown: String, query: String) -> Bool {
    guard !query.isEmpty, !markdown.isEmpty else { return false }
    return visibleTextSegments(forAssistantMarkdown: markdown).contains {
      containsMatch(in: $0, query: query)
    }
  }

  static func visibleTextSegments(for message: ChatMessage) -> [String] {
    guard message.role == .user || message.role == .assistant else { return [] }
    guard !message.content.isEmpty else { return [] }
    if message.role == .user {
      return [message.content]
    }
    return visibleTextSegments(forAssistantMarkdown: message.content)
  }

  static func visibleTextSegments(forAssistantMarkdown markdown: String) -> [String] {
    guard !markdown.isEmpty else { return [] }
    if let cached = visibleSegmentsCache.withLock({ $0.entries[markdown] }) {
      return cached
    }
    var result: [String] = []
    for block in MacAnswerContentParser.parse(markdown) {
      result.append(contentsOf: visibleTextSegments(forBlock: block))
    }
    let frozenResult = result
    visibleSegmentsCache.withLock { state in
      if state.entries[markdown] == nil {
        state.entries[markdown] = frozenResult
        state.order.append(markdown)
        if state.entries.count > maxCachedVisibleSegmentEntries {
          let evictCount = maxCachedVisibleSegmentEntries / 4
          for oldKey in state.order.prefix(evictCount) {
            state.entries.removeValue(forKey: oldKey)
          }
          state.order.removeFirst(min(evictCount, state.order.count))
        }
      }
    }
    return frozenResult
  }

  static func visibleTextSegments(forBlock block: MacAnswerContentBlock) -> [String] {
    switch block {
    case .markdown(let source):
      var segments: [String] = []
      for mathSegment in MacAnswerContentParser.splitMarkdownForInlineMath(source) {
        segments.append(
          contentsOf: visibleTextSegments(
            forMarkdownSegment: mathSegment.text,
            useLaTeX: mathSegment.useLaTeX
          )
        )
      }
      return segments

    case .code(let language, let content, _):
      guard !MacAnswerContentParser.isMermaidLanguage(language), !content.isEmpty else {
        return []
      }
      return [content]

    case .table(let table):
      var cells: [String] = []
      for header in table.headers {
        let plain = visiblePlainText(fromInlineMarkdown: header)
        if !plain.isEmpty { cells.append(plain) }
      }
      for row in table.rows {
        for cell in row {
          let plain = visiblePlainText(fromInlineMarkdown: cell)
          if !plain.isEmpty { cells.append(plain) }
        }
      }
      return cells

    case .callout(_, let body):
      return visibleTextSegments(forAssistantMarkdown: body)

    case .details(let summary, let body, _):
      var result: [String] = []
      if !summary.isEmpty {
        result.append(summary)
      }
      result.append(contentsOf: visibleTextSegments(forAssistantMarkdown: body))
      return result

    case .footnotes(let footnotes):
      return footnotes.compactMap { footnote in
        let plain = visiblePlainText(fromInlineMarkdown: footnote.body)
        return plain.isEmpty ? nil : plain
      }

    case .math:
      return []
    }
  }

  static func visibleTextSegments(forMarkdownSegment markdown: String, useLaTeX: Bool) -> [String] {
    let source = useLaTeX ? stripInlineMath(markdown) : markdown
    let lines = source.components(separatedBy: .newlines)
    var segments: [String] = []
    var index = 0

    while index < lines.count {
      let line = lines[index]
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.isEmpty {
        index += 1
        continue
      }

      if isThematicBreak(trimmed) {
        index += 1
        continue
      }

      if let heading = parseHeading(trimmed) {
        let plain = visiblePlainText(fromInlineMarkdown: heading)
        if !plain.isEmpty { segments.append(plain) }
        index += 1
        continue
      }

      if trimmed.hasPrefix(">") {
        var quoteLines: [String] = []
        while index < lines.count {
          var candidate = lines[index].trimmingCharacters(in: .whitespaces)
          guard candidate.hasPrefix(">") else { break }
          while candidate.hasPrefix(">") {
            let dropped = candidate.dropFirst()
            candidate = dropped.hasPrefix(" ") ? String(dropped.dropFirst()) : String(dropped)
          }
          quoteLines.append(candidate)
          index += 1
        }
        let plain = visiblePlainText(fromInlineMarkdown: quoteLines.joined(separator: "\n"))
        if !plain.isEmpty { segments.append(plain) }
        continue
      }

      if parseListItem(line) != nil {
        while index < lines.count, let body = parseListItem(lines[index]) {
          let plain = visiblePlainText(fromInlineMarkdown: body)
          if !plain.isEmpty { segments.append(plain) }
          index += 1
        }
        continue
      }

      var paraLines: [String] = []
      while index < lines.count {
        let candidate = lines[index]
        let candidateTrimmed = candidate.trimmingCharacters(in: .whitespaces)
        if candidateTrimmed.isEmpty
          || isThematicBreak(candidateTrimmed)
          || parseHeading(candidateTrimmed) != nil
          || candidateTrimmed.hasPrefix(">")
          || parseListItem(candidate) != nil
        {
          break
        }
        paraLines.append(candidate)
        index += 1
      }
      let plain = visiblePlainText(fromInlineMarkdown: paraLines.joined(separator: "\n"))
      if !plain.isEmpty { segments.append(plain) }
    }

    return segments
  }

  static func visiblePlainText(fromInlineMarkdown raw: String) -> String {
    guard !raw.isEmpty else { return "" }
    var sanitized = stripMarkdownImages(raw)
    guard !sanitized.isEmpty else { return "" }

    if sanitized.contains("[^"), let regex = MacAnswerContentParser.inlineFootnoteReferenceRegex {
      let fullRange = NSRange(sanitized.startIndex..<sanitized.endIndex, in: sanitized)
      sanitized = regex.stringByReplacingMatches(
        in: sanitized,
        range: fullRange,
        withTemplate: "\u{2009}$1"
      )
    }

    let hasInlineSyntax = sanitized.contains("*")
      || sanitized.contains("_")
      || sanitized.contains("`")
      || sanitized.contains("~")
      || sanitized.contains("[")
      || sanitized.contains("<")
      || sanitized.contains("\\")
    guard hasInlineSyntax else { return sanitized }

    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    if let attributed = try? AttributedString(markdown: sanitized, options: options) {
      return String(attributed.characters)
    }
    return MacAnswerContentParser.plainTableCellText(sanitized)
  }

  static func stripMarkdownImages(_ text: String) -> String {
    guard text.contains("![") else { return text }
    var result = ""
    result.reserveCapacity(text.count)
    var index = text.startIndex

    while index < text.endIndex {
      if text[index] == "!",
        let bracketOpen = text.index(index, offsetBy: 1, limitedBy: text.endIndex),
        bracketOpen < text.endIndex,
        text[bracketOpen] == "["
      {
        var cursor = text.index(after: bracketOpen)
        var bracketDepth = 1
        while cursor < text.endIndex && bracketDepth > 0 {
          let ch = text[cursor]
          if ch == "\\", let next = text.index(cursor, offsetBy: 1, limitedBy: text.endIndex), next < text.endIndex {
            cursor = text.index(after: next)
            continue
          }
          if ch == "[" { bracketDepth += 1 }
          else if ch == "]" { bracketDepth -= 1 }
          cursor = text.index(after: cursor)
        }
        if bracketDepth == 0, cursor < text.endIndex, text[cursor] == "(" {
          var parenCursor = text.index(after: cursor)
          var parenDepth = 1
          while parenCursor < text.endIndex && parenDepth > 0 {
            let ch = text[parenCursor]
            if ch == "\\", let next = text.index(parenCursor, offsetBy: 1, limitedBy: text.endIndex), next < text.endIndex {
              parenCursor = text.index(after: next)
              continue
            }
            if ch == "(" { parenDepth += 1 }
            else if ch == ")" { parenDepth -= 1 }
            parenCursor = text.index(after: parenCursor)
          }
          if parenDepth == 0 {
            index = parenCursor
            continue
          }
        }
      }
      result.append(text[index])
      index = text.index(after: index)
    }
    return result
  }

  private static func stripInlineMath(_ text: String) -> String {
    guard text.contains("$") || text.contains("\\(") else { return text }
    var result = text
    let patterns = [
      #"(?<![\\$\d])\$(?![$\s])(?:\\.|[^$\n])+(?<!\s)(?<!\\)\$(?![$\d])"#,
      #"(?<![\\$\d])\$[ \t]+(?:(?:\\.|[^$\n])*?[\\^_={}+<>](?:\\.|[^$\n])*?)[ \t]+\$(?![$\d])"#,
      #"\\\((?:\\(?![)])|[^\\\n])+\\\)"#,
    ]
    for pattern in patterns {
      result = result.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }
    return result
  }

  private static func isThematicBreak(_ trimmed: String) -> Bool {
    guard trimmed.count >= 3 else { return false }
    var marker: Character?
    var count = 0
    for ch in trimmed {
      if ch == " " || ch == "\t" { continue }
      if ch == "-" || ch == "*" || ch == "_" {
        if let existing = marker, existing != ch { return false }
        marker = ch
        count += 1
      } else {
        return false
      }
    }
    return count >= 3
  }

  private static func parseHeading(_ trimmed: String) -> String? {
    var level = 0
    var cursor = trimmed.startIndex
    while cursor < trimmed.endIndex, trimmed[cursor] == "#", level < 6 {
      level += 1
      cursor = trimmed.index(after: cursor)
    }
    guard level > 0, cursor < trimmed.endIndex, trimmed[cursor] == " " || trimmed[cursor] == "\t" else {
      return nil
    }
    var content = String(trimmed[cursor...]).trimmingCharacters(in: .whitespaces)
    while content.hasSuffix("#") {
      let withoutHash = content.dropLast()
      if withoutHash.isEmpty || withoutHash.last == " " || withoutHash.last == "\t" || withoutHash.last == "#" {
        content = String(withoutHash)
      } else {
        break
      }
    }
    content = content.trimmingCharacters(in: .whitespaces)
    return content.isEmpty ? nil : content
  }

  private static func parseListItem(_ line: String) -> String? {
    var cursor = line.startIndex
    while cursor < line.endIndex, line[cursor] == " " || line[cursor] == "\t" {
      cursor = line.index(after: cursor)
    }
    guard cursor < line.endIndex else { return nil }
    let remainder = line[cursor...]

    if let first = remainder.first, first == "-" || first == "*" || first == "+" {
      let afterMarker = remainder.index(after: remainder.startIndex)
      if afterMarker < remainder.endIndex, remainder[afterMarker] == " " || remainder[afterMarker] == "\t" {
        let body = String(remainder[remainder.index(after: afterMarker)...])
        if body.hasPrefix("[ ] ") || body.hasPrefix("[x] ") || body.hasPrefix("[X] ") {
          return String(body.dropFirst(4))
        }
        return body
      }
    }

    var digitEnd = remainder.startIndex
    var digitCount = 0
    while digitEnd < remainder.endIndex, remainder[digitEnd].isASCII, remainder[digitEnd].isNumber, digitCount < 9 {
      digitCount += 1
      digitEnd = remainder.index(after: digitEnd)
    }
    if digitCount > 0, digitEnd < remainder.endIndex {
      let delimiter = remainder[digitEnd]
      if delimiter == "." || delimiter == ")" {
        let afterDelimiter = remainder.index(after: digitEnd)
        if afterDelimiter < remainder.endIndex, remainder[afterDelimiter] == " " || remainder[afterDelimiter] == "\t" {
          return String(remainder[remainder.index(after: afterDelimiter)...])
        }
      }
    }

    return nil
  }

  static func applyHighlights(
    to attributed: AttributedString,
    query: String,
    highlightColor: Color,
    activeColor: Color,
    activeOccurrence: Int? = nil
  ) -> AttributedString {
    guard !query.isEmpty else { return attributed }
    let plain = String(attributed.characters)
    guard containsMatch(in: plain, query: query) else { return attributed }

    var result = attributed
    var searchStart = plain.startIndex
    var occurrence = 0

    while searchStart < plain.endIndex,
      let found = plain.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<plain.endIndex
      )
    {
      let lowerOffset = plain.distance(from: plain.startIndex, to: found.lowerBound)
      let upperOffset = plain.distance(from: plain.startIndex, to: found.upperBound)
      let attrStart = result.characters.index(result.startIndex, offsetBy: lowerOffset)
      let attrEnd = result.characters.index(result.startIndex, offsetBy: upperOffset)
      let isCurrent = activeOccurrence == occurrence
      result[attrStart..<attrEnd].backgroundColor = isCurrent ? activeColor : highlightColor
      occurrence += 1
      searchStart = found.upperBound
    }

    return result
  }

  static func applyNSColorHighlights(
    to attributed: NSMutableAttributedString,
    query: String,
    highlightColor: NSColor,
    activeColor: NSColor,
    activeOccurrence: Int? = nil
  ) {
    guard !query.isEmpty, attributed.length > 0 else { return }
    let nsString = attributed.string as NSString
    var searchLocation = 0
    var occurrence = 0

    while searchLocation < nsString.length {
      let remaining = NSRange(location: searchLocation, length: nsString.length - searchLocation)
      let found = nsString.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: remaining
      )
      guard found.location != NSNotFound, found.length > 0 else { break }
      let isCurrent = activeOccurrence == occurrence
      attributed.addAttribute(
        .backgroundColor,
        value: isCurrent ? activeColor : highlightColor,
        range: found
      )
      occurrence += 1
      searchLocation = found.location + found.length
    }
  }
}

// MARK: - Progressive Streaming Inline Markdown

enum MacStreamingTailFormatter {
  private static let unfinishedLinkTailRegex = try? NSRegularExpression(
    pattern: #"\[([^\]\n]+)\]\([^)\n]*$"#
  )

  /// Hides incomplete trailing math (`$...`, `\(...`) and half-streamed
  /// Markdown link destinations (`[label](https://...`) so raw syntax does
  /// not flicker on screen while tokens arrive.
  static func stabilizedSource(_ source: String) -> String {
    var result = stabilizeInlineMath(source)

    if let regex = unfinishedLinkTailRegex, result.contains("](") {
      let fullRange = NSRange(result.startIndex..<result.endIndex, in: result)
      if let match = regex.firstMatch(in: result, range: fullRange),
        match.numberOfRanges >= 2,
        let matchRange = Range(match.range, in: result),
        let labelRange = Range(match.range(at: 1), in: result)
      {
        let label = String(result[labelRange])
        result.replaceSubrange(matchRange, with: label + "…")
      }
    }

    return result
  }

  private static func stabilizeInlineMath(_ source: String) -> String {
    guard !MacAnswerContentParser.isLikelyBalancedInlineMath(source) else { return source }

    var lastUnescapedDollar: String.Index?
    var backslashCount = 0
    for index in source.indices {
      let character = source[index]
      if character == "\\" {
        backslashCount += 1
        continue
      }
      if character == "$", backslashCount % 2 == 0 {
        lastUnescapedDollar = index
      }
      backslashCount = 0
    }

    if let start = lastUnescapedDollar,
      !MacAnswerContentParser.isLikelyCompletedCurrency(startingAt: start, in: source)
    {
      return String(source[..<start]) + "…"
    }

    if let range = source.range(of: "\\(", options: .backwards),
      source.range(of: "\\)", range: range.upperBound..<source.endIndex) == nil
    {
      return String(source[..<range.lowerBound]) + "…"
    }

    return source
  }

  /// Renders a lightweight inline-formatted `AttributedString` for the active
  /// streaming tail without invoking MarkdownUI's full layout pass per token.
  static func formattedAttributedString(
    _ source: String,
    textSize: CGFloat,
    foregroundColor: Color,
    mutedColor: Color,
    accentColor: Color,
    codeBackground: Color,
    muted: Bool = false
  ) -> AttributedString {
    let stabilized = stabilizedSource(source)
    let lines = stabilized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let listLevels = normalizedStreamingListLevels(for: lines)
    var output = AttributedString()

    for (index, line) in lines.enumerated() {
      if index > 0 {
        output.append(AttributedString("\n"))
      }
      output.append(
        formattedLine(
          line,
          normalizedListLevel: listLevels[index],
          textSize: textSize,
          foregroundColor: foregroundColor,
          mutedColor: mutedColor,
          accentColor: accentColor,
          codeBackground: codeBackground,
          muted: muted
        )
      )
    }

    return output
  }

  private static func normalizedStreamingListLevels(for lines: [String]) -> [Int?] {
    var result: [Int?] = Array(repeating: nil, count: lines.count)
    var index = 0
    while index < lines.count {
      guard let rawIndent = rawListLineIndent(for: lines[index]) else {
        index += 1
        continue
      }
      var groupStart = index
      var rawIndents: [Int] = [rawIndent]
      index += 1
      while index < lines.count, let nextIndent = rawListLineIndent(for: lines[index]) {
        rawIndents.append(nextIndent)
        index += 1
      }
      let normalized = MacSelectableMarkdownBuilder.normalizedListIndentLevels(for: rawIndents)
      for level in normalized {
        result[groupStart] = level
        groupStart += 1
      }
    }
    return result
  }

  private static func rawListLineIndent(for line: String) -> Int? {
    let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
    guard let first = trimmed.first, first == "-" || first == "*" || first == "+" else {
      return nil
    }
    let afterMarker = trimmed.dropFirst()
    guard let second = afterMarker.first, second == " " || second == "\t" else {
      return nil
    }
    return line.prefix(while: { $0 == " " || $0 == "\t" }).reduce(0) { total, ch in
      total + (ch == "\t" ? 4 : 1)
    }
  }

  private static func formattedLine(
    _ line: String,
    normalizedListLevel: Int?,
    textSize: CGFloat,
    foregroundColor: Color,
    mutedColor: Color,
    accentColor: Color,
    codeBackground: Color,
    muted: Bool
  ) -> AttributedString {
    let trimmedLeading = line.drop(while: { $0 == " " || $0 == "\t" })

    // Headings (# .. ######)
    if trimmedLeading.hasPrefix("#") {
      let hashes = trimmedLeading.prefix(while: { $0 == "#" })
      let afterHashes = trimmedLeading.dropFirst(hashes.count)
      if (1...6).contains(hashes.count), let sep = afterHashes.first, sep == " " || sep == "\t" {
        let headingText = String(afterHashes.drop(while: { $0 == " " || $0 == "\t" }))
        let scale = MacSelectableMarkdownBuilder.headingScale(for: hashes.count)
        let weight: Font.Weight = hashes.count <= 2 ? .bold : .semibold
        let headingForeground: Color = switch hashes.count {
        case 5: mutedColor
        case 6: muted ? mutedColor : accentColor
        default: foregroundColor
        }
        return parseInlineMarkdown(
          headingText,
          baseFont: .system(size: textSize * scale, weight: weight),
          baseFontSize: textSize * scale,
          baseWeight: weight,
          codeFontSize: textSize * scale * 0.86,
          foregroundColor: headingForeground,
          mutedColor: mutedColor,
          accentColor: accentColor,
          codeBackground: codeBackground,
          muted: muted
        )
      }
    }

    // Blockquote (> ...)
    if trimmedLeading.hasPrefix("> ") || trimmedLeading == ">" {
      let body = trimmedLeading.hasPrefix("> ")
        ? String(trimmedLeading.dropFirst(2))
        : ""
      var prefix = AttributedString("▎ ")
      prefix.font = .system(size: textSize, weight: .semibold)
      prefix.foregroundColor = mutedColor.opacity(0.55)
      let content = parseInlineMarkdown(
        body,
        baseFont: .system(size: textSize),
        baseFontSize: textSize,
        baseWeight: .regular,
        codeFontSize: textSize * 0.86,
        foregroundColor: mutedColor,
        mutedColor: mutedColor,
        accentColor: accentColor,
        codeBackground: codeBackground,
        muted: muted
      )
      prefix.append(content)
      return prefix
    }

    // Task list / unordered list prefix
    let indentLevel = normalizedListLevel ?? 0
    let indent = String(repeating: "  ", count: min(indentLevel, 6))
    if let first = trimmedLeading.first,
      first == "-" || first == "*" || first == "+",
      let afterMarkerFirst = trimmedLeading.dropFirst().first,
      afterMarkerFirst == " " || afterMarkerFirst == "\t"
    {
      let afterMarker = trimmedLeading.dropFirst().drop(while: { $0 == " " || $0 == "\t" })
      if afterMarker.hasPrefix("[x]") || afterMarker.hasPrefix("[X]") || afterMarker.hasPrefix("[ ]") {
        let afterCheckbox = afterMarker.dropFirst(3)
        if let checkboxSep = afterCheckbox.first, checkboxSep == " " || checkboxSep == "\t" {
          let isCompleted = afterMarker.hasPrefix("[x]") || afterMarker.hasPrefix("[X]")
          let taskBody = String(afterCheckbox.drop(while: { $0 == " " || $0 == "\t" }))
          var prefix = AttributedString("\(indent)\(isCompleted ? "☑" : "☐") ")
          prefix.font = .system(size: textSize, weight: .medium)
          prefix.foregroundColor = isCompleted ? accentColor : mutedColor
          prefix.append(
            parseInlineMarkdown(
              taskBody,
              baseFont: .system(size: textSize),
              baseFontSize: textSize,
              baseWeight: .regular,
              codeFontSize: textSize * 0.9,
              foregroundColor: foregroundColor,
              mutedColor: mutedColor,
              accentColor: accentColor,
              codeBackground: codeBackground,
              muted: muted
            )
          )
          return prefix
        }
      }

      let bullet = MacSelectableMarkdownBuilder.unorderedBulletMarker(forIndentLevel: indentLevel)
      let bulletSize = MacSelectableMarkdownBuilder.bulletFontSize(for: textSize, indentLevel: indentLevel)
      let bulletWeight = MacSelectableMarkdownBuilder.bulletSwiftUIWeight(forIndentLevel: indentLevel)
      let bulletBaseColor = muted ? mutedColor : foregroundColor
      let bulletOpacity = MacSelectableMarkdownBuilder.bulletOpacity(forIndentLevel: indentLevel, muted: muted)

      var prefix = AttributedString(indent)
      prefix.font = .system(size: textSize, weight: .regular)
      var bulletPart = AttributedString(bullet)
      bulletPart.swiftUI.font = .system(size: bulletSize, weight: bulletWeight)
      bulletPart.swiftUI.foregroundColor = bulletBaseColor.opacity(bulletOpacity)
      let baselineOffset = MacSelectableMarkdownBuilder.bulletBaselineOffset(
        for: textSize,
        indentLevel: indentLevel
      )
      if baselineOffset != 0 {
        bulletPart.swiftUI.baselineOffset = baselineOffset
      }
      prefix.append(bulletPart)
      var spacePart = AttributedString(" ")
      spacePart.font = .system(size: textSize, weight: .regular)
      prefix.append(spacePart)
      prefix.append(
        parseInlineMarkdown(
          String(afterMarker),
          baseFont: .system(size: textSize),
          baseFontSize: textSize,
          baseWeight: .regular,
          codeFontSize: textSize * 0.86,
          foregroundColor: foregroundColor,
          mutedColor: mutedColor,
          accentColor: accentColor,
          codeBackground: codeBackground,
          muted: muted
        )
      )
      return prefix
    }

    return parseInlineMarkdown(
      line,
      baseFont: .system(size: textSize),
      baseFontSize: textSize,
      baseWeight: .regular,
      codeFontSize: textSize * 0.9,
      foregroundColor: foregroundColor,
      mutedColor: mutedColor,
      accentColor: accentColor,
      codeBackground: codeBackground,
      muted: muted
    )
  }

  private static func parseInlineMarkdown(
    _ text: String,
    baseFont: Font,
    baseFontSize: CGFloat,
    baseWeight: Font.Weight,
    codeFontSize: CGFloat,
    foregroundColor: Color,
    mutedColor: Color,
    accentColor: Color,
    codeBackground: Color,
    muted: Bool
  ) -> AttributedString {
    guard !text.isEmpty else { return AttributedString() }

    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace
    )
    var attributed = (try? AttributedString(markdown: text, options: options))
      ?? AttributedString(text)

    let strongWeight: Font.Weight = baseWeight == .bold ? .bold : .semibold
    let codeWeight: Font.Weight = baseWeight == .bold ? .semibold : (baseWeight == .semibold ? .medium : .regular)
    let hasFootnoteRefs = text.contains("[^") && MacAnswerContentParser.inlineFootnoteReferenceRegex != nil
    var hasCitationLinks = false

    attributed.foregroundColor = foregroundColor
    for run in attributed.runs {
      let range = run.range
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      if run.link != nil {
        attributed[range].foregroundColor = accentColor
        if !isCode,
          MacSelectableMarkdownBuilder.citationBadgeLabel(for: String(attributed[range].characters)) != nil
        {
          hasCitationLinks = true
        }
      }
      if let intent = run.inlinePresentationIntent {
        if intent.contains(.code) {
          attributed[range].font = .system(size: codeFontSize, weight: codeWeight, design: .monospaced)
          attributed[range].backgroundColor = codeBackground
        } else if intent.contains(.stronglyEmphasized) && intent.contains(.emphasized) {
          attributed[range].font = baseFont.weight(strongWeight).italic()
        } else if intent.contains(.stronglyEmphasized) {
          attributed[range].font = baseFont.weight(strongWeight)
        } else if intent.contains(.emphasized) {
          attributed[range].font = baseFont.italic()
        } else {
          attributed[range].font = baseFont
        }
        if intent.contains(.strikethrough) {
          attributed[range].strikethroughStyle = .single
        }
      } else {
        attributed[range].font = baseFont
      }
    }

    guard hasCitationLinks || hasFootnoteRefs else {
      return attributed
    }

    let supSize = max(9.5, round(baseFontSize * 0.68))
    let supBaseline = round(baseFontSize * 0.34)
    let supColor = muted ? mutedColor : accentColor
    let citationSize = max(9.5, round(baseFontSize * 0.67))
    let citationBaseline = round(baseFontSize * 0.12)
    let citationColor = mutedColor
    let citationBackground = foregroundColor.opacity(0.09)
    let footnoteRegex = hasFootnoteRefs ? MacAnswerContentParser.inlineFootnoteReferenceRegex : nil
    var output = AttributedString()

    for run in attributed.runs {
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      let segment = String(attributed[run.range].characters)

      if !isCode, let link = run.link,
        let citationLabel = MacSelectableMarkdownBuilder.citationBadgeLabel(for: segment)
      {
        var pill = AttributedString("\u{00A0}\(citationLabel)\u{00A0}")
        pill.link = link
        pill.swiftUI.font = .system(size: citationSize, weight: .medium).monospacedDigit()
        pill.swiftUI.baselineOffset = citationBaseline
        pill.swiftUI.foregroundColor = citationColor
        pill.swiftUI.backgroundColor = citationBackground
        output.append(pill)
        continue
      }

      guard let regex = footnoteRegex, !isCode, run.link == nil, segment.contains("[^") else {
        output.append(AttributedString(attributed[run.range]))
        continue
      }

      let fullRange = NSRange(segment.startIndex..<segment.endIndex, in: segment)
      let matches = regex.matches(in: segment, range: fullRange)
      guard !matches.isEmpty else {
        output.append(AttributedString(attributed[run.range]))
        continue
      }

      let segmentCount = segment.count
      var cursorOffset = 0
      for match in matches {
        guard match.numberOfRanges >= 2,
          let matchRange = Range(match.range, in: segment),
          let labelRange = Range(match.range(at: 1), in: segment)
        else { continue }

        let matchStartOffset = segment.distance(from: segment.startIndex, to: matchRange.lowerBound)
        let matchEndOffset = segment.distance(from: segment.startIndex, to: matchRange.upperBound)
        guard matchStartOffset >= cursorOffset,
          matchEndOffset > matchStartOffset,
          matchEndOffset <= segmentCount
        else { continue }

        if matchStartOffset > cursorOffset {
          let lower = attributed.characters.index(run.range.lowerBound, offsetBy: cursorOffset)
          let upper = attributed.characters.index(run.range.lowerBound, offsetBy: matchStartOffset)
          output.append(AttributedString(attributed[lower..<upper]))
        }

        let label = String(segment[labelRange])
        var badge = AttributedString("\u{2009}\(label)")
        badge.swiftUI.font = .system(size: supSize, weight: .semibold).monospacedDigit()
        badge.swiftUI.baselineOffset = supBaseline
        badge.swiftUI.foregroundColor = supColor
        output.append(badge)
        cursorOffset = matchEndOffset
      }

      if cursorOffset < segmentCount {
        let lower = attributed.characters.index(run.range.lowerBound, offsetBy: cursorOffset)
        output.append(AttributedString(attributed[lower..<run.range.upperBound]))
      }
    }

    return output
  }
}

// MARK: - Structured Citation Merging & Inline Annotation

enum MacCitationSupport {
  /// Merges structured provider citations (OpenAI `url_citation`, Anthropic
  /// web-search citations, Gemini grounding chunks) with Markdown-extracted
  /// sources, preserving provider titles/snippets and deduplicating by URL.
  static func mergedSources(
    structuredCitations: [ChatCitation]?,
    extractedSources: [MacAnswerSource],
    limit: Int = 50
  ) -> [MacAnswerSource] {
    guard limit > 0 else { return [] }
    var values: [MacAnswerSource] = []
    var indexByKey: [String: Int] = [:]

    func appendSource(_ source: MacAnswerSource) {
      let key = MacAnswerContentParser.normalizedURLKey(source.url)
      if let existingIndex = indexByKey[key] {
        let existing = values[existingIndex]
        let mergedTitle = existing.title ?? source.title
        let mergedSnippet = existing.snippet ?? source.snippet
        let mergedIsProvider = existing.isProviderCitation || source.isProviderCitation
        if mergedTitle != existing.title
          || mergedSnippet != existing.snippet
          || mergedIsProvider != existing.isProviderCitation
        {
          values[existingIndex] = MacAnswerSource(
            url: existing.url,
            title: mergedTitle,
            snippet: mergedSnippet,
            isProviderCitation: mergedIsProvider
          )
        }
        return
      }
      guard values.count < limit else { return }
      indexByKey[key] = values.count
      values.append(source)
    }

    for citation in structuredCitations ?? [] {
      let rawURL = citation.url.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let url = URL(string: rawURL),
        MacAnswerContentParser.isValidBrowsableURL(url)
      else { continue }
      let cleanTitle = citation.title?.trimmingCharacters(in: .whitespacesAndNewlines)
      let cleanSnippet = citation.snippet?.trimmingCharacters(in: .whitespacesAndNewlines)
      appendSource(
        MacAnswerSource(
          url: url,
          title: (cleanTitle?.isEmpty == false) ? cleanTitle : nil,
          snippet: (cleanSnippet?.isEmpty == false) ? cleanSnippet : nil,
          isProviderCitation: true
        )
      )
    }

    for source in extractedSources {
      appendSource(source)
    }

    return values
  }

  /// Inserts inline clickable citation markers (`[1](url)`) into Markdown at
  /// structured `endIndex` positions when the response does not already link
  /// the cited URL inline.
  static func annotateInlineCitations(
    in markdown: String,
    citations: [ChatCitation]?,
    mergedSources: [MacAnswerSource]
  ) -> String {
    guard let citations, !citations.isEmpty, !markdown.isEmpty else { return markdown }

    var numberByKey: [String: Int] = [:]
    for (idx, source) in mergedSources.enumerated() {
      numberByKey[MacAnswerContentParser.normalizedURLKey(source.url)] = idx + 1
    }

    struct Insertion {
      let offset: Int
      let badge: String
      let number: Int
    }

    let utf16Length = markdown.utf16.count
    var insertionsByOffset: [Int: [Insertion]] = [:]
    var seenOffsetAndNumber = Set<String>()

    for citation in citations {
      guard let resolvedIndex = ChatCitationOffsets.resolvedInsertionIndex(for: citation, in: markdown),
        let url = URL(string: citation.url.trimmingCharacters(in: .whitespacesAndNewlines)),
        MacAnswerContentParser.isValidBrowsableURL(url)
      else { continue }

      let resolvedOffset = resolvedIndex.utf16Offset(in: markdown)
      guard resolvedOffset > 0, resolvedOffset <= utf16Length else { continue }

      let key = MacAnswerContentParser.normalizedURLKey(url)
      guard let number = numberByKey[key] else { continue }
      let dedup = "\(resolvedOffset):\(number)"
      guard seenOffsetAndNumber.insert(dedup).inserted else { continue }

      // Avoid inserting a duplicate link if the URL is already right at the resolved position.
      let windowStart = max(0, resolvedOffset - 16)
      let windowEnd = min(utf16Length, resolvedOffset + citation.url.utf16.count + 16)
      let startUTF16 = markdown.utf16.index(markdown.utf16.startIndex, offsetBy: windowStart)
      let endUTF16 = markdown.utf16.index(markdown.utf16.startIndex, offsetBy: windowEnd)
      let startIdx = startUTF16.samePosition(in: markdown) ?? String.Index(utf16Offset: windowStart, in: markdown)
      let endIdx = endUTF16.samePosition(in: markdown) ?? String.Index(utf16Offset: windowEnd, in: markdown)
      if startIdx <= endIdx, markdown[startIdx..<endIdx].contains(citation.url) {
        continue
      }

      insertionsByOffset[resolvedOffset, default: []].append(
        Insertion(offset: resolvedOffset, badge: " [\(number)](\(url.absoluteString))", number: number)
      )
    }

    guard !insertionsByOffset.isEmpty else { return markdown }

    var result = markdown
    for offset in insertionsByOffset.keys.sorted(by: >) {
      guard offset <= result.utf16.count else { continue }
      let utf16Idx = result.utf16.index(result.utf16.startIndex, offsetBy: offset)
      let index = utf16Idx.samePosition(in: result) ?? String.Index(utf16Offset: offset, in: result)
      let badges = insertionsByOffset[offset]!
        .sorted { $0.number < $1.number }
        .map(\.badge)
        .joined()
      result.insert(contentsOf: badges, at: index)
    }
    return result
  }
}

// MARK: - Cross-Block Selectable Markdown Text View (AppKit NSTextView)

enum MacSelectableMarkdownBuilder {
  static let markdownSourceAttributeKey = NSAttributedString.Key("pro.byok.mac.markdownSource")
  static let blockquoteAttributeKey = NSAttributedString.Key("pro.byok.mac.blockquote")
  static let thematicBreakAttributeKey = NSAttributedString.Key("pro.byok.mac.thematicBreak")
  static let inlineCodeAttributeKey = NSAttributedString.Key("pro.byok.mac.inlineCode")
  static let citationPillAttributeKey = NSAttributedString.Key("pro.byok.mac.citationPill")

  struct Style: Equatable {
    let textSize: CGFloat
    let muted: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
    let textColor: NSColor
    let mutedColor: NSColor
    let accentColor: NSColor
    let codeBackgroundColor: NSColor
    let separatorColor: NSColor
    let findQuery: String
    let activeFindOccurrence: Int?
  }

  static func headingScale(for level: Int) -> CGFloat {
    switch level {
    case 1: 1.52
    case 2: 1.32
    case 3: 1.18
    case 4: 1.05
    case 5: 0.95
    default: 0.88
    }
  }

  static func unorderedBulletMarker(forIndentLevel indentLevel: Int) -> String {
    switch indentLevel {
    case 0: "•"
    case 1: "◦"
    default: "▪"
    }
  }

  static func bulletFontSize(for textSize: CGFloat, indentLevel: Int) -> CGFloat {
    switch indentLevel {
    case 0: round(textSize * 1.0)
    case 1: round(textSize * 0.96)
    default: round(textSize * 0.85)
    }
  }

  static func bulletBaselineOffset(for textSize: CGFloat, indentLevel: Int) -> CGFloat {
    switch indentLevel {
    case 0, 1: 0
    default: round(textSize * 0.04)
    }
  }

  static func bulletNSFontWeight(forIndentLevel indentLevel: Int) -> NSFont.Weight {
    switch indentLevel {
    case 0: .medium
    default: .regular
    }
  }

  static func bulletSwiftUIWeight(forIndentLevel indentLevel: Int) -> Font.Weight {
    switch indentLevel {
    case 0: .medium
    default: .regular
    }
  }

  static func bulletOpacity(forIndentLevel indentLevel: Int, muted: Bool) -> Double {
    switch indentLevel {
    case 0: muted ? 0.62 : 0.48
    case 1: muted ? 0.58 : 0.46
    default: muted ? 0.56 : 0.44
    }
  }

  /// Extracts a compact numeric citation label (`1`..`999`) from link text such
  /// as `[1](url)` or `[[1]](url)`, avoiding 4-digit years like `[2026](url)`.
  static func citationBadgeLabel(for segment: String) -> String? {
    let trimmed = segment.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    let unwrapped: Substring
    if trimmed.hasPrefix("["), trimmed.hasSuffix("]"), trimmed.count >= 3 {
      unwrapped = trimmed.dropFirst().dropLast()
    } else {
      unwrapped = trimmed[...]
    }
    guard (1...3).contains(unwrapped.count),
      unwrapped.allSatisfy({ $0.isASCII && $0.isNumber }),
      unwrapped.first != "0"
    else {
      return nil
    }
    return String(unwrapped)
  }

  /// Maps raw leading-space counts within a list group to logical nesting
  /// depths (`0, 1, 2, ...`) so both 2-space and 4-space LLM indentation step
  /// cleanly from `•` → `◦` → `▪`.
  static func normalizedListIndentLevels(for rawIndents: [Int]) -> [Int] {
    var stack: [Int] = []
    var levels: [Int] = []
    levels.reserveCapacity(rawIndents.count)

    for raw in rawIndents {
      while let top = stack.last, raw < top {
        stack.removeLast()
      }
      if stack.isEmpty || raw > stack.last! {
        stack.append(raw)
      }
      levels.append(max(0, stack.count - 1))
    }
    return levels
  }

  static func blockquoteVerticalPadding(for textSize: CGFloat) -> CGFloat {
    ceil(textSize * 0.14)
  }

  /// Returns true when a Markdown segment can be rendered natively inside
  /// `MacSelectableMarkdownTextView` (giving smooth cross-paragraph drag
  /// selection and Copy as Markdown) without losing inline images or math.
  static func canRenderNatively(_ markdown: String) -> Bool {
    guard !markdown.isEmpty else { return false }
    if markdown.contains("![") { return false }
    if MacAnswerContentParser.containsInlineMath(markdown) { return false }
    return true
  }

  /// Renders a prose Markdown segment into an `NSAttributedString` with attached
  /// source Markdown ranges so users can copy any selection as Markdown.
  @MainActor
  static func attributedString(
    for source: String,
    style: Style
  ) -> NSAttributedString {
    let result = NSMutableAttributedString(attributedString: renderMarkdownBlock(source, style: style))

    if !style.findQuery.isEmpty {
      MacTranscriptFindSupport.applyNSColorHighlights(
        to: result,
        query: style.findQuery,
        highlightColor: style.accentColor.withAlphaComponent(style.isDark ? 0.34 : 0.24),
        activeColor: style.accentColor.withAlphaComponent(style.isDark ? 0.62 : 0.48),
        activeOccurrence: style.activeFindOccurrence
      )
    }

    return result
  }

  static func markdownSnippet(
    from attributedString: NSAttributedString,
    selectedRange: NSRange
  ) -> String {
    guard selectedRange.length > 0,
      selectedRange.location != NSNotFound,
      selectedRange.location + selectedRange.length <= attributedString.length
    else {
      return ""
    }

    let selectedPlain = (attributedString.string as NSString).substring(with: selectedRange)
    var collectedBlocks: [String] = []
    var seenRanges = Set<String>()
    var coveredWholeSingleBlock = false

    attributedString.enumerateAttribute(
      markdownSourceAttributeKey,
      in: selectedRange,
      options: []
    ) { value, effectiveRange, _ in
      guard let raw = value as? String, !raw.isEmpty else { return }
      // Check if the selection covers the full block or only part of a single line.
      var fullBlockRange = NSRange(location: 0, length: 0)
      _ = attributedString.attribute(
        markdownSourceAttributeKey,
        at: effectiveRange.location,
        longestEffectiveRange: &fullBlockRange,
        in: NSRange(location: 0, length: attributedString.length)
      )
      let key = "\(fullBlockRange.location):\(fullBlockRange.length)"
      guard seenRanges.insert(key).inserted else { return }
      let coversWholeBlock = selectedRange.location <= fullBlockRange.location
        && (selectedRange.location + selectedRange.length) >= (fullBlockRange.location + fullBlockRange.length)
      if coversWholeBlock || seenRanges.count > 1 {
        collectedBlocks.append(raw)
        if coversWholeBlock && seenRanges.count == 1 {
          coveredWholeSingleBlock = true
        }
      }
    }

    if collectedBlocks.count > 1 {
      return collectedBlocks.joined(separator: "\n\n")
    }
    if collectedBlocks.count == 1,
      coveredWholeSingleBlock || selectedPlain.count >= max(1, collectedBlocks[0].count / 2)
    {
      return collectedBlocks[0]
    }
    return selectedPlain
  }

  @MainActor
  private static func renderMarkdownBlock(
    _ markdown: String,
    style: Style
  ) -> NSAttributedString {
    let lines = markdown.components(separatedBy: .newlines)
    var renderedBlocks: [NSMutableAttributedString] = []
    var index = 0
    var blockquoteCounter = 0
    var citationPillCounter = 0

    let bodyLineSpacing = style.textSize * 0.42
    let listLineSpacing = style.textSize * 0.40
    let paragraphGap = style.textSize * 1.00
    let listItemGap = style.textSize * 0.60
    let listTrailingGap = style.textSize * 1.02
    let blockquoteVerticalPad = blockquoteVerticalPadding(for: style.textSize)

    while index < lines.count {
      let line = lines[index]
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.isEmpty {
        index += 1
        continue
      }

      let isFirstBlock = renderedBlocks.isEmpty

      // Thematic break (drawn full-width in MacSelectableTextView.drawBackground)
      if isThematicBreak(trimmed) {
        let para = NSMutableParagraphStyle()
        para.paragraphSpacingBefore = isFirstBlock ? 0 : style.textSize * 0.75
        para.paragraphSpacing = style.textSize * 1.00
        let rule = NSMutableAttributedString(
          string: "\u{00A0}",
          attributes: [
            .font: NSFont.systemFont(ofSize: max(6, style.textSize * 0.5)),
            .foregroundColor: NSColor.clear,
            .paragraphStyle: para,
            thematicBreakAttributeKey: true,
            markdownSourceAttributeKey: trimmed,
          ]
        )
        renderedBlocks.append(rule)
        index += 1
        continue
      }

      // ATX Heading
      if let heading = parseHeading(trimmed) {
        let scale = headingScale(for: heading.level)
        let headingFontSize = style.textSize * scale
        let weight: NSFont.Weight = heading.level <= 2 ? .bold : .semibold
        let color: NSColor = switch heading.level {
        case 5: style.mutedColor
        case 6: style.muted ? style.mutedColor : style.accentColor
        default: style.muted ? style.mutedColor : style.textColor
        }
        let spacingBefore: CGFloat = switch heading.level {
        case 1: style.textSize * 1.10
        case 2: style.textSize * 0.95
        case 3: style.textSize * 0.80
        default: style.textSize * 0.62
        }
        let spacingAfter: CGFloat = switch heading.level {
        case 1: style.textSize * 0.60
        case 2: style.textSize * 0.55
        case 3: style.textSize * 0.50
        default: style.textSize * 0.42
        }
        let headingKern: CGFloat? = switch heading.level {
        case 1, 2: -(headingFontSize * 0.02)
        case 3: -(headingFontSize * 0.015)
        default: nil
        }
        let para = NSMutableParagraphStyle()
        para.lineSpacing = style.textSize * 0.20
        para.paragraphSpacingBefore = isFirstBlock ? 0 : spacingBefore
        para.paragraphSpacing = spacingAfter

        let rendered = renderInlineMarkdown(
          heading.text,
          fontSize: headingFontSize,
          fontWeight: weight,
          foregroundColor: color,
          style: style,
          paragraphStyle: para,
          rawSource: trimmed,
          kern: headingKern,
          citationPillCounter: &citationPillCounter
        )
        renderedBlocks.append(rendered)
        index += 1
        continue
      }

      // Blockquote group (rounded card + full-height accent bar drawn in MacSelectableTextView)
      if trimmed.hasPrefix(">") {
        var quoteLines: [String] = []
        var rawLines: [String] = []
        while index < lines.count {
          let candidate = lines[index].trimmingCharacters(in: .whitespaces)
          guard candidate.hasPrefix(">") else { break }
          rawLines.append(lines[index])
          let stripped = candidate.dropFirst()
          quoteLines.append(stripped.hasPrefix(" ") ? String(stripped.dropFirst()) : String(stripped))
          index += 1
        }
        blockquoteCounter += 1
        let quoteID = blockquoteCounter
        let innerPara = NSMutableParagraphStyle()
        innerPara.firstLineHeadIndent = 14
        innerPara.headIndent = 14
        innerPara.tailIndent = -4
        innerPara.lineSpacing = bodyLineSpacing
        innerPara.paragraphSpacing = style.textSize * 0.25

        let combined = quoteLines.joined(separator: "\n")
        let rawSource = rawLines.joined(separator: "\n")
        let rendered = renderInlineMarkdown(
          combined.isEmpty ? " " : combined,
          fontSize: style.textSize,
          fontWeight: .regular,
          foregroundColor: style.mutedColor,
          style: style,
          paragraphStyle: innerPara,
          rawSource: rawSource,
          citationPillCounter: &citationPillCounter
        )
        adjustParagraphSpacing(
          in: rendered,
          firstSpacingBefore: isFirstBlock ? 0 : style.textSize * 0.35,
          lastSpacingAfter: paragraphGap + blockquoteVerticalPad
        )
        rendered.addAttribute(
          blockquoteAttributeKey,
          value: quoteID,
          range: NSRange(location: 0, length: rendered.length)
        )
        rendered.addAttribute(
          markdownSourceAttributeKey,
          value: rawSource,
          range: NSRange(location: 0, length: rendered.length)
        )
        renderedBlocks.append(rendered)
        continue
      }

      // List item (unordered, task, or ordered) with tab-stopped hanging indents
      if parseListItem(line) != nil {
        var parsedItems: [(item: ParsedListItem, rawLine: String)] = []
        while index < lines.count, let item = parseListItem(lines[index]) {
          parsedItems.append((item: item, rawLine: lines[index]))
          index += 1
        }

        let normalizedLevels = normalizedListIndentLevels(for: parsedItems.map(\.item.rawIndent))
        let orderedMarkerFont = NSFont.monospacedDigitSystemFont(ofSize: style.textSize, weight: .medium)
        var maxOrderedWidthByIndent: [Int: CGFloat] = [:]
        for (itemOffset, entry) in parsedItems.enumerated() {
          let indentLevel = normalizedLevels[itemOffset]
          if case .ordered(let marker) = entry.item.kind {
            let width = ceil((marker as NSString).size(withAttributes: [.font: orderedMarkerFont]).width)
            maxOrderedWidthByIndent[indentLevel] = max(
              maxOrderedWidthByIndent[indentLevel] ?? 0,
              width
            )
          }
        }

        let indentStep = round(style.textSize * 1.35)
        let defaultMarkerColumn = round(style.textSize * 1.40)
        let unorderedMarkerColumn = round(style.textSize * 1.05)
        let orderedTrailingGap = round(style.textSize * 0.55)
        let listGroup = NSMutableAttributedString()
        let rawGroupSource = parsedItems.map(\.rawLine).joined(separator: "\n")

        for (itemOffset, entry) in parsedItems.enumerated() {
          let item = entry.item
          let indentLevel = normalizedLevels[itemOffset]
          let isLastItem = itemOffset == parsedItems.count - 1
          let clampedIndent = min(indentLevel, 6)
          let baseIndent = CGFloat(clampedIndent) * indentStep
          let markerStart = baseIndent + round(style.textSize * 0.65)
          let markerColumn: CGFloat
          let firstLineIndent: CGFloat
          switch item.kind {
          case .unordered:
            markerColumn = unorderedMarkerColumn
            firstLineIndent = markerStart
          case .ordered(let marker):
            if let maxOrderedWidth = maxOrderedWidthByIndent[indentLevel] {
              let markerWidth = ceil((marker as NSString).size(withAttributes: [.font: orderedMarkerFont]).width)
              let alignedWidth = max(defaultMarkerColumn - orderedTrailingGap, maxOrderedWidth)
              markerColumn = alignedWidth + orderedTrailingGap
              firstLineIndent = max(markerStart, markerStart + alignedWidth - markerWidth)
            } else {
              markerColumn = defaultMarkerColumn
              firstLineIndent = markerStart
            }
          case .task:
            markerColumn = defaultMarkerColumn
            firstLineIndent = markerStart
          }
          let textStart = markerStart + markerColumn

          let para = NSMutableParagraphStyle()
          para.firstLineHeadIndent = firstLineIndent
          para.headIndent = textStart
          para.tabStops = [NSTextTab(textAlignment: .left, location: textStart)]
          para.lineSpacing = listLineSpacing
          para.paragraphSpacing = isLastItem ? listTrailingGap : listItemGap

          let prefix: NSAttributedString
          switch item.kind {
          case .task(let isCompleted):
            let color = isCompleted ? style.accentColor : style.mutedColor
            prefix = taskMarkerPrefix(
              isCompleted: isCompleted,
              textSize: style.textSize,
              markerColor: color,
              paragraphStyle: para
            )
          case .unordered:
            let marker = unorderedBulletMarker(forIndentLevel: indentLevel)
            let bulletSize = bulletFontSize(for: style.textSize, indentLevel: indentLevel)
            let bulletWeight = bulletNSFontWeight(forIndentLevel: indentLevel)
            let baseMarkerColor = style.muted ? style.mutedColor : style.textColor
            let markerAlpha = CGFloat(bulletOpacity(forIndentLevel: indentLevel, muted: style.muted))
            var bulletAttrs: [NSAttributedString.Key: Any] = [
              .font: NSFont.systemFont(ofSize: bulletSize, weight: bulletWeight),
              .foregroundColor: baseMarkerColor.withAlphaComponent(markerAlpha),
              .paragraphStyle: para,
            ]
            let baseline = bulletBaselineOffset(for: style.textSize, indentLevel: indentLevel)
            if baseline != 0 {
              bulletAttrs[.baselineOffset] = baseline
            }
            let mutablePrefix = NSMutableAttributedString(string: marker, attributes: bulletAttrs)
            mutablePrefix.append(
              NSAttributedString(
                string: "\t",
                attributes: [
                  .font: NSFont.systemFont(ofSize: style.textSize, weight: .regular),
                  .paragraphStyle: para,
                ]
              )
            )
            prefix = mutablePrefix
          case .ordered(let marker):
            let baseMarkerColor = style.muted ? style.mutedColor : style.textColor
            let markerAlpha: CGFloat = style.muted ? 0.78 : 0.56
            prefix = NSAttributedString(
              string: marker + "\t",
              attributes: [
                .font: orderedMarkerFont,
                .foregroundColor: baseMarkerColor.withAlphaComponent(markerAlpha),
                .paragraphStyle: para,
              ]
            )
          }

          listGroup.append(prefix)
          listGroup.append(
            renderInlineMarkdown(
              item.body,
              fontSize: style.textSize,
              fontWeight: .regular,
              foregroundColor: style.muted ? style.mutedColor : style.textColor,
              style: style,
              paragraphStyle: para,
              rawSource: entry.rawLine,
              citationPillCounter: &citationPillCounter
            )
          )

          if !isLastItem {
            listGroup.append(
              NSAttributedString(
                string: "\n",
                attributes: [
                  .font: NSFont.systemFont(ofSize: style.textSize, weight: .regular),
                  .paragraphStyle: para,
                ]
              )
            )
          }
        }

        listGroup.addAttribute(
          markdownSourceAttributeKey,
          value: rawGroupSource,
          range: NSRange(location: 0, length: listGroup.length)
        )
        renderedBlocks.append(listGroup)
        continue
      }

      // Ordinary paragraph (collect consecutive non-special lines)
      var paraLines: [String] = []
      while index < lines.count {
        let candidate = lines[index]
        let candidateTrimmed = candidate.trimmingCharacters(in: .whitespaces)
        if candidateTrimmed.isEmpty
          || isThematicBreak(candidateTrimmed)
          || parseHeading(candidateTrimmed) != nil
          || candidateTrimmed.hasPrefix(">")
          || parseListItem(candidate) != nil
        {
          break
        }
        paraLines.append(candidate)
        index += 1
      }
      let joined = paraLines.joined(separator: "\n")
      let para = NSMutableParagraphStyle()
      para.lineSpacing = bodyLineSpacing
      para.paragraphSpacing = paragraphGap

      let rendered = renderInlineMarkdown(
        joined,
        fontSize: style.textSize,
        fontWeight: .regular,
        foregroundColor: style.muted ? style.mutedColor : style.textColor,
        style: style,
        paragraphStyle: para,
        rawSource: joined,
        citationPillCounter: &citationPillCounter
      )
      renderedBlocks.append(rendered)
    }

    let output = NSMutableAttributedString()
    for (blockIndex, block) in renderedBlocks.enumerated() {
      let isLastBlock = blockIndex == renderedBlocks.count - 1
      if isLastBlock {
        adjustParagraphSpacing(in: block, lastSpacingAfter: 0)
      }
      output.append(block)
      if !isLastBlock {
        var newlineAttrs: [NSAttributedString.Key: Any] = [
          .font: NSFont.systemFont(ofSize: style.textSize, weight: .regular)
        ]
        if block.length > 0 {
          let lastIdx = block.length - 1
          if let font = block.attribute(.font, at: lastIdx, effectiveRange: nil) {
            newlineAttrs[.font] = font
          }
          if let para = block.attribute(.paragraphStyle, at: lastIdx, effectiveRange: nil) {
            newlineAttrs[.paragraphStyle] = para
          }
        }
        output.append(NSAttributedString(string: "\n", attributes: newlineAttrs))
      }
    }

    return output
  }

  private static func adjustParagraphSpacing(
    in attributed: NSMutableAttributedString,
    firstSpacingBefore: CGFloat? = nil,
    lastSpacingAfter: CGFloat? = nil
  ) {
    let nsString = attributed.string as NSString
    guard nsString.length > 0 else { return }

    if let firstSpacingBefore {
      let firstRange = nsString.paragraphRange(for: NSRange(location: 0, length: 0))
      var updates: [(NSRange, NSParagraphStyle)] = []
      attributed.enumerateAttribute(.paragraphStyle, in: firstRange, options: []) { value, range, _ in
        let mutable = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
          ?? NSMutableParagraphStyle()
        mutable.paragraphSpacingBefore = firstSpacingBefore
        updates.append((range, mutable))
      }
      for (range, para) in updates {
        attributed.addAttribute(.paragraphStyle, value: para, range: range)
      }
    }

    if let lastSpacingAfter {
      let lastRange = nsString.paragraphRange(for: NSRange(location: nsString.length - 1, length: 0))
      var updates: [(NSRange, NSParagraphStyle)] = []
      attributed.enumerateAttribute(.paragraphStyle, in: lastRange, options: []) { value, range, _ in
        let mutable = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
          ?? NSMutableParagraphStyle()
        mutable.paragraphSpacing = lastSpacingAfter
        updates.append((range, mutable))
      }
      for (range, para) in updates {
        attributed.addAttribute(.paragraphStyle, value: para, range: range)
      }
    }
  }

  @MainActor
  private static func taskMarkerPrefix(
    isCompleted: Bool,
    textSize: CGFloat,
    markerColor: NSColor,
    paragraphStyle: NSParagraphStyle
  ) -> NSAttributedString {
    let baseFont = NSFont.systemFont(ofSize: textSize, weight: .regular)
    let symbolSize = max(12, round(textSize * 0.92))
    let symbolName = isCompleted ? "checkmark.circle.fill" : "circle"
    let config = NSImage.SymbolConfiguration(pointSize: symbolSize, weight: .semibold)
    if let symbol = NSImage(
      systemSymbolName: symbolName,
      accessibilityDescription: isCompleted ? "Completed" : "Incomplete"
    )?.withSymbolConfiguration(config),
      symbol.size.width > 0,
      symbol.size.height > 0
    {
      let scale: CGFloat = 2
      let pixelWidth = max(1, Int(ceil(symbol.size.width * scale)))
      let pixelHeight = max(1, Int(ceil(symbol.size.height * scale)))
      if let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelWidth,
        pixelsHigh: pixelHeight,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
      ) {
        // Set logical point size BEFORE creating NSGraphicsContext so AppKit
        // configures the 2x Retina CTM rather than drawing into the 1x bottom-left quarter.
        rep.size = symbol.size
        if let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) {
          NSGraphicsContext.saveGraphicsState()
          NSGraphicsContext.current = graphicsContext
          let drawRect = NSRect(origin: .zero, size: symbol.size)
          symbol.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
          markerColor.setFill()
          drawRect.fill(using: .sourceAtop)
          NSGraphicsContext.restoreGraphicsState()

          let tinted = NSImage(size: symbol.size)
          tinted.addRepresentation(rep)
          tinted.isTemplate = false

          let attachment = NSTextAttachment()
          attachment.image = tinted
          let yOffset = round((baseFont.capHeight - symbol.size.height) / 2)
          attachment.bounds = CGRect(origin: CGPoint(x: 0, y: yOffset), size: symbol.size)

          let result = NSMutableAttributedString(attachment: attachment)
          result.addAttributes(
            [
              .font: baseFont,
              .paragraphStyle: paragraphStyle,
            ],
            range: NSRange(location: 0, length: result.length)
          )
          result.append(
            NSAttributedString(
              string: "\t",
              attributes: [
                .font: baseFont,
                .foregroundColor: markerColor,
                .paragraphStyle: paragraphStyle,
              ]
            )
          )
          return result
        }
      }
    }

    return NSAttributedString(
      string: (isCompleted ? "☑" : "☐") + "\t",
      attributes: [
        .font: NSFont.systemFont(ofSize: textSize, weight: .medium),
        .foregroundColor: markerColor,
        .paragraphStyle: paragraphStyle,
      ]
    )
  }

  @MainActor
  private static func italicVariant(of font: NSFont) -> NSFont {
    let descriptor = font.fontDescriptor.withSymbolicTraits(.italic)
    if let converted = NSFont(descriptor: descriptor, size: font.pointSize) {
      return converted
    }
    return NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
  }

  @MainActor
  private static func renderInlineMarkdown(
    _ text: String,
    fontSize: CGFloat,
    fontWeight: NSFont.Weight,
    foregroundColor: NSColor,
    style: Style,
    paragraphStyle: NSParagraphStyle,
    rawSource: String,
    kern: CGFloat? = nil,
    citationPillCounter: inout Int
  ) -> NSMutableAttributedString {
    let baseFont = NSFont.systemFont(ofSize: fontSize, weight: fontWeight)
    let boldFont = NSFont.systemFont(ofSize: fontSize, weight: fontWeight == .bold ? .bold : .semibold)
    let italicFont = italicVariant(of: baseFont)
    let boldItalicFont = italicVariant(of: boldFont)
    let codeWeight: NSFont.Weight = fontWeight == .bold ? .semibold : (fontWeight == .semibold ? .medium : .regular)
    let codeFont = NSFont.monospacedSystemFont(ofSize: fontSize * 0.86, weight: codeWeight)

    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace
    )
    let parsed = (try? AttributedString(markdown: text, options: options))
      ?? AttributedString(text)

    let output = NSMutableAttributedString()
    let supSize = max(9.5, round(fontSize * 0.68))
    let supFont = NSFont.monospacedDigitSystemFont(ofSize: supSize, weight: .semibold)
    let supBaseline = round(fontSize * 0.34)
    let supColor = style.muted ? style.mutedColor : style.accentColor
    let citationFontSize = max(9.5, round(fontSize * 0.67))
    let citationFont = NSFont.monospacedDigitSystemFont(ofSize: citationFontSize, weight: .medium)
    let citationBaseline = round(fontSize * 0.12)
    let citationColor = style.mutedColor

    for run in parsed.runs {
      let segment = String(parsed[run.range].characters)
      let isCode = run.inlinePresentationIntent?.contains(.code) == true

      if !isCode, let link = run.link, let citationLabel = citationBadgeLabel(for: segment) {
        if output.length > 0,
          (output.string as NSString).character(at: output.length - 1) == 0x20
        {
          output.replaceCharacters(
            in: NSRange(location: output.length - 1, length: 1),
            with: "\u{00A0}"
          )
        }
        citationPillCounter += 1
        let pillAttrs: [NSAttributedString.Key: Any] = [
          .font: citationFont,
          .foregroundColor: citationColor,
          .baselineOffset: citationBaseline,
          .link: link,
          .paragraphStyle: paragraphStyle,
          citationPillAttributeKey: citationPillCounter,
          markdownSourceAttributeKey: rawSource,
        ]
        output.append(NSAttributedString(string: "\u{00A0}\(citationLabel)\u{00A0}", attributes: pillAttrs))
        continue
      }

      var attrs: [NSAttributedString.Key: Any] = [
        .font: baseFont,
        .foregroundColor: foregroundColor,
        .paragraphStyle: paragraphStyle,
        markdownSourceAttributeKey: rawSource,
      ]
      if let kern, !isCode {
        attrs[.kern] = kern
      }

      if let intent = run.inlinePresentationIntent {
        if isCode {
          attrs[.font] = codeFont
          attrs[inlineCodeAttributeKey] = true
        } else if intent.contains(.stronglyEmphasized) && intent.contains(.emphasized) {
          attrs[.font] = boldItalicFont
        } else if intent.contains(.stronglyEmphasized) {
          attrs[.font] = boldFont
        } else if intent.contains(.emphasized) {
          attrs[.font] = italicFont
        }
        if intent.contains(.strikethrough) {
          attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
      }

      if let link = run.link {
        attrs[.link] = link
        attrs[.foregroundColor] = style.accentColor
      }

      if !isCode, run.link == nil, segment.contains("[^"),
        let regex = MacAnswerContentParser.inlineFootnoteReferenceRegex
      {
        let fullRange = NSRange(segment.startIndex..<segment.endIndex, in: segment)
        let matches = regex.matches(in: segment, range: fullRange)
        if !matches.isEmpty {
          var cursor = segment.startIndex
          let supAttrs: [NSAttributedString.Key: Any] = [
            .font: supFont,
            .foregroundColor: supColor,
            .baselineOffset: supBaseline,
            .paragraphStyle: paragraphStyle,
            markdownSourceAttributeKey: rawSource,
          ]
          for match in matches {
            guard match.numberOfRanges >= 2,
              let matchRange = Range(match.range, in: segment),
              let labelRange = Range(match.range(at: 1), in: segment)
            else { continue }

            if matchRange.lowerBound > cursor {
              output.append(NSAttributedString(string: String(segment[cursor..<matchRange.lowerBound]), attributes: attrs))
            }
            let label = String(segment[labelRange])
            output.append(NSAttributedString(string: "\u{2009}\(label)", attributes: supAttrs))
            cursor = matchRange.upperBound
          }
          if cursor < segment.endIndex {
            output.append(NSAttributedString(string: String(segment[cursor..<segment.endIndex]), attributes: attrs))
          }
          continue
        }
      }

      output.append(NSAttributedString(string: segment, attributes: attrs))
    }

    return output
  }

  private struct ParsedHeading {
    let level: Int
    let text: String
  }

  private static func parseHeading(_ trimmed: String) -> ParsedHeading? {
    guard trimmed.hasPrefix("#") else { return nil }
    let hashes = trimmed.prefix(while: { $0 == "#" })
    guard (1...6).contains(hashes.count) else { return nil }
    let rest = trimmed.dropFirst(hashes.count)
    guard let first = rest.first, first == " " || first == "\t" else { return nil }
    return ParsedHeading(
      level: hashes.count,
      text: String(rest.drop(while: { $0 == " " || $0 == "\t" }))
    )
  }

  private struct ParsedListItem {
    enum Kind {
      case unordered
      case ordered(marker: String)
      case task(isCompleted: Bool)
    }

    let rawIndent: Int
    let kind: Kind
    let body: String
  }

  private static func parseListItem(_ line: String) -> ParsedListItem? {
    let leadingSpaces = line.prefix(while: { $0 == " " || $0 == "\t" }).reduce(0) { total, ch in
      total + (ch == "\t" ? 4 : 1)
    }
    let trimmed = line.trimmingCharacters(in: .whitespaces)

    if let first = trimmed.first,
      first == "-" || first == "*" || first == "+",
      let afterMarkerFirst = trimmed.dropFirst().first,
      afterMarkerFirst == " " || afterMarkerFirst == "\t"
    {
      let afterMarker = trimmed.dropFirst().drop(while: { $0 == " " || $0 == "\t" })
      if afterMarker.hasPrefix("[x]") || afterMarker.hasPrefix("[X]") || afterMarker.hasPrefix("[ ]") {
        let afterCheckbox = afterMarker.dropFirst(3)
        if let checkboxSep = afterCheckbox.first, checkboxSep == " " || checkboxSep == "\t" {
          let isCompleted = afterMarker.hasPrefix("[x]") || afterMarker.hasPrefix("[X]")
          return ParsedListItem(
            rawIndent: leadingSpaces,
            kind: .task(isCompleted: isCompleted),
            body: String(afterCheckbox.drop(while: { $0 == " " || $0 == "\t" }))
          )
        }
      }
      return ParsedListItem(
        rawIndent: leadingSpaces,
        kind: .unordered,
        body: String(afterMarker)
      )
    }
    if let matchEnd = orderedMarkerEndIndex(in: trimmed) {
      let marker = String(trimmed[..<matchEnd]).trimmingCharacters(in: .whitespaces)
      let body = String(trimmed[matchEnd...])
      return ParsedListItem(
        rawIndent: leadingSpaces,
        kind: .ordered(marker: marker),
        body: body
      )
    }
    return nil
  }

  private static func orderedMarkerEndIndex(in trimmed: String) -> String.Index? {
    var cursor = trimmed.startIndex
    var digits = 0
    while cursor < trimmed.endIndex, trimmed[cursor].isASCII, trimmed[cursor].isNumber {
      digits += 1
      cursor = trimmed.index(after: cursor)
    }
    guard digits > 0, digits <= 4, cursor < trimmed.endIndex else { return nil }
    let punct = trimmed[cursor]
    guard punct == "." || punct == ")" else { return nil }
    var afterPunct = trimmed.index(after: cursor)
    guard afterPunct < trimmed.endIndex,
      trimmed[afterPunct] == " " || trimmed[afterPunct] == "\t"
    else { return nil }
    while afterPunct < trimmed.endIndex,
      trimmed[afterPunct] == " " || trimmed[afterPunct] == "\t"
    {
      afterPunct = trimmed.index(after: afterPunct)
    }
    return afterPunct
  }

  static func isThematicBreak(_ trimmed: String) -> Bool {
    guard !trimmed.contains("|") else { return false }
    let stripped = trimmed.filter { !$0.isWhitespace }
    guard stripped.count >= 3, let first = stripped.first, first == "-" || first == "*" || first == "_" else {
      return false
    }
    return stripped.allSatisfy { $0 == first }
  }
}

@MainActor
final class MacLRUCache<Key: Hashable, Value> {
  private final class Node {
    let key: Key
    var value: Value
    var cost: Int
    weak var prev: Node?
    var next: Node?

    init(key: Key, value: Value, cost: Int) {
      self.key = key
      self.value = value
      self.cost = cost
    }
  }

  private var nodes: [Key: Node] = [:]
  private var head: Node?
  private weak var tail: Node?
  private(set) var totalCost: Int = 0

  let countLimit: Int
  let costLimit: Int?

  init(countLimit: Int, costLimit: Int? = nil) {
    self.countLimit = max(1, countLimit)
    self.costLimit = costLimit.map { max(1, $0) }
  }

  var count: Int { nodes.count }

  func contains(_ key: Key) -> Bool {
    nodes[key] != nil
  }

  func value(for key: Key) -> Value? {
    guard let node = nodes[key] else { return nil }
    if head !== node {
      detach(node)
      attachAtHead(node)
    }
    return node.value
  }

  @discardableResult
  func insert(_ value: Value, for key: Key, cost: Int = 1) -> [Value] {
    let safeCost = max(0, cost)
    if let costLimit, safeCost > costLimit {
      if let removed = removeValue(forKey: key) {
        return [removed]
      }
      return []
    }

    if let existing = nodes[key] {
      totalCost += safeCost - existing.cost
      existing.value = value
      existing.cost = safeCost
      if head !== existing {
        detach(existing)
        attachAtHead(existing)
      }
    } else {
      let node = Node(key: key, value: value, cost: safeCost)
      nodes[key] = node
      totalCost += safeCost
      attachAtHead(node)
    }

    var evicted: [Value] = []
    while nodes.count > countLimit || (costLimit != nil && totalCost > costLimit!) {
      guard let oldest = popLeastRecentlyUsed() else { break }
      evicted.append(oldest.value)
    }
    return evicted
  }

  @discardableResult
  func removeValue(forKey key: Key) -> Value? {
    guard let node = nodes.removeValue(forKey: key) else { return nil }
    detach(node)
    totalCost -= node.cost
    return node.value
  }

  @discardableResult
  func popLeastRecentlyUsed() -> (key: Key, value: Value, cost: Int)? {
    guard let oldest = tail else { return nil }
    nodes.removeValue(forKey: oldest.key)
    detach(oldest)
    totalCost -= oldest.cost
    return (oldest.key, oldest.value, oldest.cost)
  }

  func removeAll() {
    nodes.removeAll()
    head = nil
    tail = nil
    totalCost = 0
  }

  private func detach(_ node: Node) {
    let prev = node.prev
    let next = node.next
    if let prev {
      prev.next = next
    } else {
      head = next
    }
    if let next {
      next.prev = prev
    } else {
      tail = prev
    }
    node.prev = nil
    node.next = nil
  }

  private func attachAtHead(_ node: Node) {
    node.prev = nil
    node.next = head
    if let currentHead = head {
      currentHead.prev = node
    } else {
      tail = node
    }
    head = node
  }
}

@MainActor
final class MacSelectableMarkdownRenderCache {
  struct RenderedEntry {
    let attributed: NSAttributedString
    let characterCost: Int
    let startsWithBlockquote: Bool
    let endsWithBlockquote: Bool
    let hasBlockquotes: Bool
    let hasThematicBreaks: Bool
    let hasInlineCode: Bool
    let hasCitationPills: Bool
  }

  private struct HeightKey: Hashable {
    let renderKey: AnyHashable
    let widthHalfPoints: Int
  }

  static let shared = MacSelectableMarkdownRenderCache()

  private let entries: MacLRUCache<AnyHashable, RenderedEntry>
  private let heights: MacLRUCache<HeightKey, CGFloat>

  private let scratchStorage = NSTextStorage()
  private let scratchLayoutManager = NSLayoutManager()
  private let scratchTextContainer = NSTextContainer(
    size: NSSize(width: 640, height: CGFloat.greatestFiniteMagnitude)
  )

  init(
    entryLimit: Int = 512,
    entryCharacterLimit: Int = 2_000_000,
    heightLimit: Int = 1_536
  ) {
    entries = MacLRUCache(countLimit: entryLimit, costLimit: entryCharacterLimit)
    heights = MacLRUCache(countLimit: heightLimit)
    scratchTextContainer.lineFragmentPadding = 0
    scratchLayoutManager.addTextContainer(scratchTextContainer)
    scratchStorage.addLayoutManager(scratchLayoutManager)
  }

  var entryCount: Int { entries.count }
  var heightCount: Int { heights.count }

  func entry(for key: AnyHashable) -> RenderedEntry? {
    entries.value(for: key)
  }

  func store(_ entry: RenderedEntry, for key: AnyHashable) {
    entries.insert(entry, for: key, cost: entry.characterCost)
  }

  func height(for renderKey: AnyHashable, widthHalfPoints: Int) -> CGFloat? {
    heights.value(for: HeightKey(renderKey: renderKey, widthHalfPoints: widthHalfPoints))
  }

  func storeHeight(_ height: CGFloat, for renderKey: AnyHashable, widthHalfPoints: Int) {
    let key = HeightKey(renderKey: renderKey, widthHalfPoints: widthHalfPoints)
    heights.insert(height, for: key)
  }

  func measureHeight(
    of attributed: NSAttributedString,
    width: CGFloat,
    topInset: CGFloat,
    bottomInset: CGFloat
  ) -> CGFloat {
    // Measure on a detached scratch layout stack so SwiftUI sizeThatFits never
    // mutates the live NSTextView geometry or allocates a fresh TextKit stack
    // on every probe.
    scratchTextContainer.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
    scratchStorage.setAttributedString(attributed)
    scratchLayoutManager.ensureLayout(for: scratchTextContainer)
    return ceil(scratchLayoutManager.usedRect(for: scratchTextContainer).height) + topInset + bottomInset
  }

  static func makeEntry(from attributed: NSAttributedString) -> RenderedEntry {
    let length = attributed.length
    guard length > 0 else {
      return RenderedEntry(
        attributed: attributed,
        characterCost: 1,
        startsWithBlockquote: false,
        endsWithBlockquote: false,
        hasBlockquotes: false,
        hasThematicBreaks: false,
        hasInlineCode: false,
        hasCitationPills: false
      )
    }
    let fullRange = NSRange(location: 0, length: length)
    let startsWithBlockquote =
      attributed.attribute(MacSelectableMarkdownBuilder.blockquoteAttributeKey, at: 0, effectiveRange: nil) != nil
    let endsWithBlockquote =
      attributed.attribute(MacSelectableMarkdownBuilder.blockquoteAttributeKey, at: length - 1, effectiveRange: nil) != nil

    var hasBlockquotes = startsWithBlockquote || endsWithBlockquote
    if !hasBlockquotes {
      attributed.enumerateAttribute(
        MacSelectableMarkdownBuilder.blockquoteAttributeKey,
        in: fullRange,
        options: []
      ) { value, _, stop in
        if value != nil {
          hasBlockquotes = true
          stop.pointee = true
        }
      }
    }

    var hasThematicBreaks = false
    attributed.enumerateAttribute(
      MacSelectableMarkdownBuilder.thematicBreakAttributeKey,
      in: fullRange,
      options: []
    ) { value, _, stop in
      if (value as? Bool) == true {
        hasThematicBreaks = true
        stop.pointee = true
      }
    }

    var hasInlineCode = false
    attributed.enumerateAttribute(
      MacSelectableMarkdownBuilder.inlineCodeAttributeKey,
      in: fullRange,
      options: []
    ) { value, _, stop in
      if (value as? Bool) == true {
        hasInlineCode = true
        stop.pointee = true
      }
    }

    var hasCitationPills = false
    attributed.enumerateAttribute(
      MacSelectableMarkdownBuilder.citationPillAttributeKey,
      in: fullRange,
      options: []
    ) { value, _, stop in
      if value != nil {
        hasCitationPills = true
        stop.pointee = true
      }
    }

    return RenderedEntry(
      attributed: attributed,
      characterCost: max(1, length),
      startsWithBlockquote: startsWithBlockquote,
      endsWithBlockquote: endsWithBlockquote,
      hasBlockquotes: hasBlockquotes,
      hasThematicBreaks: hasThematicBreaks,
      hasInlineCode: hasInlineCode,
      hasCitationPills: hasCitationPills
    )
  }
}

/// Reuses detached `MacPassthroughSelectableTextContainer` instances across
/// `List` row virtualization. Keyed hits preserve the container's populated
/// `NSTextStorage` and laid-out `NSLayoutManager` glyphs so scrolling back into
/// view avoids rebuilding TextKit state on the main thread.
@MainActor
final class MacSelectableTextContainerPool {
  static let shared = MacSelectableTextContainerPool()

  private let keyedContainers: MacLRUCache<AnyHashable, MacPassthroughSelectableTextContainer>
  private var spareContainers: [MacPassthroughSelectableTextContainer] = []
  private var pendingContainers: [ObjectIdentifier: MacPassthroughSelectableTextContainer] = [:]
  private var pendingOrder: [ObjectIdentifier] = []
  private var drainScheduled = false

  let maxSingleContainerCharacters: Int
  let spareLimit: Int
  private let pendingLimit = 64

  init(
    countLimit: Int = 64,
    characterCostLimit: Int = 256_000,
    maxSingleContainerCharacters: Int = 24_000,
    spareLimit: Int = 8
  ) {
    keyedContainers = MacLRUCache(countLimit: countLimit, costLimit: characterCostLimit)
    self.maxSingleContainerCharacters = max(1, maxSingleContainerCharacters)
    self.spareLimit = max(0, spareLimit)
  }

  var keyedCount: Int { keyedContainers.count }
  var spareCount: Int { spareContainers.count }
  var pendingCount: Int { pendingContainers.count }

  func acquire(forKey key: AnyHashable) -> MacPassthroughSelectableTextContainer {
    if !pendingContainers.isEmpty {
      drainDetachedPending()
    }

    if let hit = keyedContainers.removeValue(forKey: key) {
      hit.isInPool = false
      hit.owningPool = nil
      if hit.superview == nil, hit.window == nil {
        hit.needsLayout = true
        return hit
      }
    }

    while let spare = spareContainers.popLast() {
      spare.isInPool = false
      spare.owningPool = nil
      if spare.superview == nil, spare.window == nil {
        return spare
      }
    }

    if keyedContainers.count >= keyedContainers.countLimit,
      let oldest = keyedContainers.popLeastRecentlyUsed()?.value
    {
      oldest.isInPool = false
      oldest.owningPool = nil
      if oldest.superview == nil, oldest.window == nil {
        oldest.clearContentForSparePool()
        return oldest
      }
    }

    return MacPassthroughSelectableTextContainer()
  }

  func release(_ container: MacPassthroughSelectableTextContainer) {
    guard !container.isInPool, !container.pendingPoolReturn else { return }
    if let window = container.window, window.firstResponder === container.textView {
      window.makeFirstResponder(nil)
    }
    container.prepareForPoolRelease()

    if container.superview == nil, container.window == nil {
      checkinDetached(container)
      return
    }

    let id = ObjectIdentifier(container)
    container.owningPool = self
    container.pendingPoolReturn = true
    pendingContainers[id] = container
    pendingOrder.append(id)
    while pendingOrder.count > pendingLimit {
      let droppedID = pendingOrder.removeFirst()
      if let dropped = pendingContainers.removeValue(forKey: droppedID) {
        dropped.pendingPoolReturn = false
        dropped.owningPool = nil
      }
    }
    schedulePendingDrainIfNeeded()
  }

  fileprivate func completePendingDetachmentIfReady(_ container: MacPassthroughSelectableTextContainer) {
    guard container.pendingPoolReturn, container.superview == nil, container.window == nil else { return }
    let id = ObjectIdentifier(container)
    container.pendingPoolReturn = false
    container.owningPool = nil
    if pendingContainers.removeValue(forKey: id) != nil {
      pendingOrder.removeAll { $0 == id }
    }
    checkinDetached(container)
  }

  private func schedulePendingDrainIfNeeded() {
    guard !drainScheduled, !pendingContainers.isEmpty else { return }
    drainScheduled = true
    Task { @MainActor [weak self] in
      await Task.yield()
      guard let self else { return }
      self.drainScheduled = false
      self.drainDetachedPending()
    }
  }

  private func drainDetachedPending() {
    guard !pendingContainers.isEmpty else { return }
    var remainingOrder: [ObjectIdentifier] = []
    remainingOrder.reserveCapacity(pendingOrder.count)
    var ready: [MacPassthroughSelectableTextContainer] = []

    for id in pendingOrder {
      guard let container = pendingContainers[id] else { continue }
      if container.superview == nil, container.window == nil {
        container.pendingPoolReturn = false
        container.owningPool = nil
        pendingContainers.removeValue(forKey: id)
        ready.append(container)
      } else {
        remainingOrder.append(id)
      }
    }
    pendingOrder = remainingOrder
    for container in ready {
      checkinDetached(container)
    }
  }

  private func checkinDetached(_ container: MacPassthroughSelectableTextContainer) {
    guard !container.isInPool, container.superview == nil, container.window == nil else { return }
    let cost = container.characterCost
    if let key = container.lastRenderKey,
      cost > 0,
      cost <= maxSingleContainerCharacters
    {
      if keyedContainers.contains(key) {
        _ = keyedContainers.value(for: key)
        storeSpareIfPossible(container)
      } else {
        container.isInPool = true
        container.owningPool = self
        let evicted = keyedContainers.insert(container, for: key, cost: cost)
        for old in evicted {
          old.isInPool = false
          old.owningPool = nil
          storeSpareIfPossible(old)
        }
      }
    } else {
      storeSpareIfPossible(container)
    }
  }

  private func storeSpareIfPossible(_ container: MacPassthroughSelectableTextContainer) {
    guard spareContainers.count < spareLimit else { return }
    container.clearContentForSparePool()
    container.isInPool = true
    container.owningPool = self
    spareContainers.append(container)
  }
}

@MainActor
struct MacSelectableMarkdownTextView: NSViewRepresentable {
  let source: String
  var textSize: CGFloat = 15
  var muted: Bool = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @Environment(\.macTranscriptIsActive) private var isTranscriptActive
  @Environment(\.macTranscriptFind) private var findContext
  @Environment(\.macTranscriptFindScrollTracker) private var scrollTracker

  private var renderKey: RenderKey {
    RenderKey(
      source: source,
      fontSizeTenths: Int((textSize * 10).rounded()),
      muted: muted,
      isDark: colorScheme == .dark,
      themeID: MacThemeFoundation.store.effectiveThemeID(hasPro: MacPurchaseStore.manager.hasPro),
      findQuery: findQuery,
      activeFindOccurrence: activeFindOccurrence
    )
  }

  private struct RenderKey: Hashable {
    let source: String
    let fontSizeTenths: Int
    let muted: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
    let findQuery: String
    let activeFindOccurrence: Int?
  }

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeNSView(context: Context) -> MacPassthroughSelectableTextContainer {
    let key = renderKey
    let wrappedKey = AnyHashable(key)
    let container = MacSelectableTextContainerPool.shared.acquire(forKey: wrappedKey)
    container.isHidden = !isTranscriptActive
    container.textView.delegate = context.coordinator
    updateContainer(container, key: key, wrappedKey: wrappedKey, touchCacheOnHit: true)
    scheduleFindScrollIfNeeded(container: container, coordinator: context.coordinator)
    return container
  }

  func updateNSView(_ nsView: MacPassthroughSelectableTextContainer, context: Context) {
    nsView.isHidden = !isTranscriptActive
    nsView.textView.delegate = context.coordinator
    if !isTranscriptActive, nsView.lastRenderKey != nil {
      return
    }
    let key = renderKey
    let wrappedKey = AnyHashable(key)
    updateContainer(nsView, key: key, wrappedKey: wrappedKey, touchCacheOnHit: false)
    scheduleFindScrollIfNeeded(container: nsView, coordinator: context.coordinator)
  }

  static func dismantleNSView(
    _ nsView: MacPassthroughSelectableTextContainer,
    coordinator: Coordinator
  ) {
    coordinator.cancelFindScroll()
    MacSelectableTextContainerPool.shared.release(nsView)
  }

  private func scheduleFindScrollIfNeeded(
    container: MacPassthroughSelectableTextContainer,
    coordinator: Coordinator
  ) {
    guard isTranscriptActive,
      let occurrence = activeFindOccurrence,
      !findQuery.isEmpty,
      let token = findContext.scrollToken
    else {
      if scrollTracker?.activeAnchorView === container {
        scrollTracker?.activeAnchorView = nil
      }
      return
    }

    scrollTracker?.activeAnchorView = container
    guard coordinator.lastScrolledFindToken != token else { return }
    coordinator.lastScrolledFindToken = token
    let query = findQuery
    let delay = findContext.scrollDelayMilliseconds
    let bottomInset = findContext.bottomInset
    coordinator.findScrollTask?.cancel()
    coordinator.findScrollTask = Task { @MainActor [weak container] in
      if delay > 0 {
        do {
          try await Task.sleep(for: .milliseconds(delay))
        } catch {
          return
        }
      } else {
        await Task.yield()
      }
      guard !Task.isCancelled, let container, container.window != nil else { return }
      let textView = container.textView
      guard let layoutManager = textView.layoutManager,
        let textContainer = textView.textContainer
      else { return }
      layoutManager.ensureLayout(for: textContainer)
      let targetRect: NSRect
      if let charRange = MacTranscriptFindSupport.nsRangeOfOccurrence(
        occurrence,
        query: query,
        in: textView.string
      ) {
        let glyphRange = layoutManager.glyphRange(
          forCharacterRange: charRange,
          actualCharacterRange: nil
        )
        var glyphRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        let origin = textView.textContainerOrigin
        glyphRect.origin.x += origin.x
        glyphRect.origin.y += origin.y
        targetRect = glyphRect
      } else {
        targetRect = textView.bounds
      }
      MacTranscriptFindScrollHelper.scrollToVerticalCenter(
        rect: targetRect,
        in: textView,
        bottomInset: bottomInset,
        animated: true
      )
    }
  }

  func sizeThatFits(
    _ proposal: ProposedViewSize,
    nsView: MacPassthroughSelectableTextContainer,
    context: Context
  ) -> CGSize? {
    let width = max(proposal.width ?? 640, 1)
    let height = nsView.measureHeight(forWidth: width)
    return CGSize(width: width, height: max(height, 1))
  }

  private func updateContainer(
    _ container: MacPassthroughSelectableTextContainer,
    key: RenderKey,
    wrappedKey: AnyHashable,
    touchCacheOnHit: Bool
  ) {
    if container.lastRenderKey == wrappedKey {
      if touchCacheOnHit {
        _ = MacSelectableMarkdownRenderCache.shared.entry(for: wrappedKey)
      }
      return
    }
    container.lastRenderKey = wrappedKey

    let style = MacSelectableMarkdownBuilder.Style(
      textSize: textSize,
      muted: muted,
      isDark: colorScheme == .dark,
      themeID: key.themeID,
      textColor: NSColor(theme.textPrimary),
      mutedColor: NSColor(theme.textMuted),
      accentColor: NSColor(theme.accent),
      codeBackgroundColor: NSColor(theme.textPrimary.opacity(colorScheme == .dark ? 0.09 : 0.055)),
      separatorColor: NSColor(theme.separator.opacity(0.45)),
      findQuery: findQuery,
      activeFindOccurrence: activeFindOccurrence
    )

    let entry: MacSelectableMarkdownRenderCache.RenderedEntry
    if let cached = MacSelectableMarkdownRenderCache.shared.entry(for: wrappedKey) {
      entry = cached
    } else {
      let attributed = MacSelectableMarkdownBuilder.attributedString(
        for: source,
        style: style
      )
      entry = MacSelectableMarkdownRenderCache.makeEntry(from: attributed)
      MacSelectableMarkdownRenderCache.shared.store(entry, for: wrappedKey)
    }
    container.setRenderedEntry(entry, style: style)
  }

  @MainActor
  final class Coordinator: NSObject, NSTextViewDelegate {
    var lastScrolledFindToken: UUID?
    var findScrollTask: Task<Void, Never>?

    func cancelFindScroll() {
      findScrollTask?.cancel()
      findScrollTask = nil
    }

    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
      let url: URL?
      if let direct = link as? URL {
        url = direct
      } else if let raw = link as? String {
        url = URL(string: raw)
      } else {
        url = nil
      }
      guard let url, MacAnswerContentParser.isValidBrowsableURL(url) else { return false }
      NSWorkspace.shared.open(url)
      return true
    }
  }
}

@MainActor
final class MacPassthroughSelectableTextContainer: NSView {
  let textView: MacSelectableTextView
  var lastRenderKey: AnyHashable?
  fileprivate var isInPool = false
  fileprivate var pendingPoolReturn = false
  fileprivate weak var owningPool: MacSelectableTextContainerPool?
  private var attributedStorage = NSAttributedString()
  private var topInset: CGFloat = 0
  private var bottomInset: CGFloat = 0
  private(set) var lastLayoutWidth: CGFloat = 0

  var characterCost: Int { attributedStorage.length }

  override var isFlipped: Bool { true }

  override init(frame frameRect: NSRect) {
    let textStorage = NSTextStorage()
    let layoutManager = NSLayoutManager()
    textStorage.addLayoutManager(layoutManager)
    let textContainer = NSTextContainer(size: NSSize(width: 640, height: CGFloat.greatestFiniteMagnitude))
    textContainer.widthTracksTextView = false
    textContainer.heightTracksTextView = false
    textContainer.lineFragmentPadding = 0
    layoutManager.addTextContainer(textContainer)

    textView = MacSelectableTextView(frame: .zero, textContainer: textContainer)
    super.init(frame: frameRect)

    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.backgroundColor = .clear
    textView.isVerticallyResizable = false
    textView.isHorizontallyResizable = false
    textView.textContainerInset = .zero
    textView.isAutomaticLinkDetectionEnabled = false
    textView.isAutomaticDataDetectionEnabled = false
    textView.translatesAutoresizingMaskIntoConstraints = true
    addSubview(textView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidMoveToSuperview() {
    super.viewDidMoveToSuperview()
    if pendingPoolReturn, superview == nil, window == nil {
      owningPool?.completePendingDetachmentIfReady(self)
    }
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if pendingPoolReturn, superview == nil, window == nil {
      owningPool?.completePendingDetachmentIfReady(self)
    }
  }

  func setRenderedEntry(
    _ entry: MacSelectableMarkdownRenderCache.RenderedEntry,
    style: MacSelectableMarkdownBuilder.Style
  ) {
    attributedStorage = entry.attributed
    let verticalPad = MacSelectableMarkdownBuilder.blockquoteVerticalPadding(for: style.textSize)
    topInset = entry.startsWithBlockquote ? verticalPad : 0
    bottomInset = entry.endsWithBlockquote ? verticalPad : 0
    lastLayoutWidth = 0

    textView.topContentInset = topInset
    textView.blockquoteVerticalPadding = verticalPad
    textView.hasBlockquotes = entry.hasBlockquotes
    textView.hasThematicBreaks = entry.hasThematicBreaks
    textView.hasInlineCode = entry.hasInlineCode
    textView.hasCitationPills = entry.hasCitationPills
    textView.blockquoteAccentColor = style.mutedColor.withAlphaComponent(style.isDark ? 0.50 : 0.42)
    textView.inlineCodeBackgroundColor = style.codeBackgroundColor
    textView.citationPillBackgroundColor = style.textColor.withAlphaComponent(style.isDark ? 0.11 : 0.075)
    textView.thematicBreakColor = style.separatorColor
    textView.linkTextAttributes = [
      .cursor: NSCursor.pointingHand,
    ]
    textView.textStorage?.setAttributedString(entry.attributed)
    textView.needsDisplay = true
    needsLayout = true
  }

  fileprivate func prepareForPoolRelease() {
    textView.delegate = nil
    if textView.selectedRange().length > 0 {
      textView.setSelectedRange(NSRange(location: 0, length: 0))
    }
    isHidden = false
    alphaValue = 1
    if frame.origin != .zero {
      setFrameOrigin(.zero)
    }
  }

  fileprivate func clearContentForSparePool() {
    lastRenderKey = nil
    attributedStorage = NSAttributedString()
    topInset = 0
    bottomInset = 0
    lastLayoutWidth = 0
    textView.topContentInset = 0
    textView.hasBlockquotes = false
    textView.hasThematicBreaks = false
    textView.hasInlineCode = false
    textView.hasCitationPills = false
    textView.textStorage?.setAttributedString(NSAttributedString())
    frame = .zero
    textView.frame = .zero
  }

  func measureHeight(forWidth width: CGFloat) -> CGFloat {
    guard attributedStorage.length > 0, width > 1 else { return 1 }
    let widthHalfPoints = Int((width * 2).rounded())
    if let key = lastRenderKey,
      let cached = MacSelectableMarkdownRenderCache.shared.height(
        for: key,
        widthHalfPoints: widthHalfPoints
      )
    {
      return cached
    }
    let measured = MacSelectableMarkdownRenderCache.shared.measureHeight(
      of: attributedStorage,
      width: width,
      topInset: topInset,
      bottomInset: bottomInset
    )
    if let key = lastRenderKey {
      MacSelectableMarkdownRenderCache.shared.storeHeight(
        measured,
        for: key,
        widthHalfPoints: widthHalfPoints
      )
    }
    return measured
  }

  override func layout() {
    super.layout()
    let width = max(bounds.width, 1)
    let widthChanged = abs(lastLayoutWidth - width) > 0.5
    if widthChanged {
      lastLayoutWidth = width
      textView.textContainer?.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
    }
    let frameChanged = textView.frame != bounds
    if frameChanged {
      textView.frame = bounds
    }
    if widthChanged || frameChanged {
      textView.needsDisplay = true
    }
  }
}

@MainActor
final class MacSelectableTextView: NSTextView {
  var topContentInset: CGFloat = 0
  var blockquoteVerticalPadding: CGFloat = 8
  var hasBlockquotes = false
  var hasThematicBreaks = false
  var hasInlineCode = false
  var hasCitationPills = false
  var blockquoteAccentColor: NSColor = NSColor.secondaryLabelColor.withAlphaComponent(0.42)
  var inlineCodeBackgroundColor: NSColor = NSColor.quaternaryLabelColor
  var citationPillBackgroundColor: NSColor = NSColor.labelColor.withAlphaComponent(0.075)
  var thematicBreakColor: NSColor = NSColor.separatorColor

  override var textContainerOrigin: NSPoint {
    NSPoint(x: 0, y: topContentInset)
  }

  override func drawBackground(in rect: NSRect) {
    drawCustomDecorations(in: rect)
    super.drawBackground(in: rect)
  }

  private func drawCustomDecorations(in rect: NSRect) {
    guard hasBlockquotes || hasThematicBreaks || hasInlineCode || hasCitationPills else { return }
    guard let layoutManager = self.layoutManager,
      let textContainer = self.textContainer,
      let storage = self.textStorage,
      storage.length > 0
    else { return }

    let origin = textContainerOrigin
    let viewWidth = bounds.width
    let containerRect = rect
      .offsetBy(dx: -origin.x, dy: -origin.y)
      .insetBy(dx: 0, dy: -blockquoteVerticalPadding)
    let visibleGlyphRange = layoutManager.glyphRange(forBoundingRect: containerRect, in: textContainer)
    guard visibleGlyphRange.length > 0 else { return }
    let visibleCharRange = layoutManager.characterRange(forGlyphRange: visibleGlyphRange, actualGlyphRange: nil)
    let fullDocRange = NSRange(location: 0, length: storage.length)

    // 1. Editorial blockquote rounded vertical bar
    if hasBlockquotes {
      var drawnBlockquoteIDs = Set<Int>()
      storage.enumerateAttribute(
        MacSelectableMarkdownBuilder.blockquoteAttributeKey,
        in: visibleCharRange,
        options: []
      ) { value, effectiveRange, _ in
        guard let quoteID = value as? Int, drawnBlockquoteIDs.insert(quoteID).inserted else { return }
        var fullBlockRange = NSRange(location: 0, length: 0)
        _ = storage.attribute(
          MacSelectableMarkdownBuilder.blockquoteAttributeKey,
          at: effectiveRange.location,
          longestEffectiveRange: &fullBlockRange,
          in: fullDocRange
        )
        let glyphRange = layoutManager.glyphRange(forCharacterRange: fullBlockRange, actualCharacterRange: nil)
        guard glyphRange.length > 0 else { return }

        var unionRect = NSRect.null
        layoutManager.enumerateLineFragments(forGlyphRange: glyphRange) { _, usedRect, _, _, _ in
          unionRect = unionRect.isNull ? usedRect : unionRect.union(usedRect)
        }
        guard !unionRect.isNull else { return }

        let barRect = NSRect(
          x: origin.x,
          y: unionRect.minY + origin.y + 1,
          width: 2.5,
          height: max(2, unionRect.height - 2)
        )
        let barPath = NSBezierPath(roundedRect: barRect, xRadius: 1.25, yRadius: 1.25)
        blockquoteAccentColor.setFill()
        barPath.fill()
      }
    }

    // 2. Full-width thematic breaks
    if hasThematicBreaks {
      storage.enumerateAttribute(
        MacSelectableMarkdownBuilder.thematicBreakAttributeKey,
        in: visibleCharRange,
        options: []
      ) { value, effectiveRange, _ in
        guard (value as? Bool) == true else { return }
        let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
        guard glyphRange.length > 0 else { return }
        let usedRect = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphRange.location, effectiveRange: nil)
        let ruleY = floor(usedRect.midY + origin.y)
        let ruleRect = NSRect(x: origin.x, y: ruleY, width: max(viewWidth, 1), height: 1)
        thematicBreakColor.setFill()
        ruleRect.fill()
      }
    }

    // 3. Soft rounded inline code pills
    if hasInlineCode {
      let pillFillColor = inlineCodeBackgroundColor
      storage.enumerateAttribute(
        MacSelectableMarkdownBuilder.inlineCodeAttributeKey,
        in: visibleCharRange,
        options: []
      ) { value, effectiveRange, _ in
        guard (value as? Bool) == true else { return }
        let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
        guard glyphRange.length > 0 else { return }
        let runFont = storage.attribute(.font, at: effectiveRange.location, effectiveRange: nil) as? NSFont
        let targetPillHeight = runFont.map { ceil($0.ascender - $0.descender + 2.5) }
        layoutManager.enumerateEnclosingRects(
          forGlyphRange: glyphRange,
          withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
          in: textContainer
        ) { enclosingRect, _ in
          var pillRect = enclosingRect.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -2.5, dy: -0.5)
          if let targetPillHeight, pillRect.height > targetPillHeight + 1.5 {
            let excess = pillRect.height - targetPillHeight
            pillRect.origin.y += floor(excess / 2)
            pillRect.size.height = targetPillHeight
          }
          let minX = max(0, pillRect.minX)
          let maxX = min(viewWidth, pillRect.maxX)
          pillRect.origin.x = minX
          pillRect.size.width = max(0, maxX - minX)
          guard pillRect.width > 0, pillRect.height > 0 else { return }
          let path = NSBezierPath(roundedRect: pillRect, xRadius: 5, yRadius: 5)
          pillFillColor.setFill()
          path.fill()
        }
      }
    }

    // 4. Neutral borderless circular inline citation pills
    if hasCitationPills {
      let pillFillColor = citationPillBackgroundColor
      storage.enumerateAttribute(
        MacSelectableMarkdownBuilder.citationPillAttributeKey,
        in: visibleCharRange,
        options: []
      ) { value, effectiveRange, _ in
        guard value != nil else { return }
        let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
        guard glyphRange.length > 0 else { return }
        let runFont = storage.attribute(.font, at: effectiveRange.location, effectiveRange: nil) as? NSFont
        let lineRect = layoutManager.lineFragmentRect(forGlyphAt: glyphRange.location, effectiveRange: nil)
        let glyphLocation = layoutManager.location(forGlyphAt: glyphRange.location)

        layoutManager.enumerateEnclosingRects(
          forGlyphRange: glyphRange,
          withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
          in: textContainer
        ) { enclosingRect, _ in
          let shiftedRect = enclosingRect.offsetBy(dx: origin.x, dy: origin.y)
          let pillHeight: CGFloat
          let pillY: CGFloat
          if let runFont {
            let capHeight = runFont.capHeight
            let verticalPad = max(6.0, round(runFont.pointSize * 0.60))
            pillHeight = ceil(capHeight + verticalPad)
            // NSLayoutManager.location(forGlyphAt:) already accounts for .baselineOffset.
            let baselineY = origin.y + lineRect.minY + glyphLocation.y
            let digitCenterY = baselineY - capHeight / 2
            pillY = round(digitCenterY - pillHeight / 2)
          } else {
            pillHeight = min(shiftedRect.height, 14)
            pillY = shiftedRect.midY - pillHeight / 2
          }

          let desiredWidth = max(shiftedRect.width + 1.0, pillHeight)
          let rawMinX = shiftedRect.midX - desiredWidth / 2
          let minX = max(0, rawMinX)
          let maxX = min(viewWidth, rawMinX + desiredWidth)
          let pillRect = NSRect(
            x: minX,
            y: pillY,
            width: max(0, maxX - minX),
            height: pillHeight
          )
          guard pillRect.width > 0, pillRect.height > 0 else { return }

          let radius = pillRect.height / 2
          let path = NSBezierPath(roundedRect: pillRect, xRadius: radius, yRadius: radius)
          pillFillColor.setFill()
          path.fill()
        }
      }
    }
  }

  override func scrollWheel(with event: NSEvent) {
    // Forward all wheel/trackpad scrolling so the enclosing SwiftUI List scrolls smoothly.
    nextResponder?.scrollWheel(with: event)
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    let baseMenu = super.menu(for: event) ?? NSMenu()
    let selection = selectedRange()
    if selection.length > 0 {
      let item = NSMenuItem(
        title: "Copy as Markdown",
        action: #selector(copySelectionAsMarkdown(_:)),
        keyEquivalent: ""
      )
      item.target = self
      let insertIndex = baseMenu.items.firstIndex(where: { $0.action == #selector(NSText.copy(_:)) })
        .map { $0 + 1 } ?? 0
      baseMenu.insertItem(item, at: insertIndex)
    }
    return baseMenu
  }

  @objc private func copySelectionAsMarkdown(_ sender: Any?) {
    guard let storage = textStorage else { return }
    let markdown = MacSelectableMarkdownBuilder.markdownSnippet(
      from: storage,
      selectedRange: selectedRange()
    )
    guard !markdown.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(markdown, forType: .string)
  }
}
