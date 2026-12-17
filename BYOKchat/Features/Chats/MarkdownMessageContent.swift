import AppFoundation
import BYOKchatProviderCore
import CryptoKit
import Foundation
import LaTeXSwiftUI
import MarkdownUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Immutable pre-parsed representation of a message's Markdown/code/math blocks.
/// MarkdownUI's `MarkdownContent` wraps immutable block nodes but predates
/// `Sendable`; instances are constructed once off the main actor and published
/// read-only.
nonisolated final class PreparedMarkdownMessage: @unchecked Sendable {
  struct Segment: @unchecked Sendable {
    let text: String
    let useLaTeX: Bool
    let hasCitationLinks: Bool
    let hasFootnoteReferences: Bool
    let markdownContent: MarkdownContent?
    let columnAlignments: [TextAlignment]
  }

  enum Block: @unchecked Sendable {
    case markdown([Segment])
    case code(language: String?, content: String, isClosed: Bool)
    case math(String, isClosed: Bool)
    case table(ParsedMarkdownTable, isClosed: Bool)
    case callout(kind: AnswerCalloutKind, body: String)
    case details(summary: String, body: String, isClosed: Bool)
    case footnotes([ParsedFootnote])
  }

  let source: String
  let blocks: [Block]

  init(source: String) {
    self.source = source
    let parsedBlocks = AnswerContentParser.parseDetailed(source)
    self.blocks = parsedBlocks.map { parsed in
      switch parsed.block {
      case .markdown(let markdown):
        let segments = AnswerContentParser.splitMarkdownForInlineMath(markdown).map { segment in
          if segment.useLaTeX {
            return Segment(
              text: segment.text,
              useLaTeX: true,
              hasCitationLinks: false,
              hasFootnoteReferences: false,
              markdownContent: nil,
              columnAlignments: []
            )
          }
          return Segment(
            text: segment.text,
            useLaTeX: false,
            hasCitationLinks: AnswerCitationSupport.containsInlineCitationLink(in: segment.text),
            hasFootnoteReferences: AnswerContentParser.containsInlineFootnoteReference(in: segment.text),
            markdownContent: MarkdownContent(segment.text),
            columnAlignments: Self.tableColumnAlignments(in: segment.text) ?? []
          )
        }
        return .markdown(segments)
      case .code(let language, let content):
        return .code(language: language, content: content, isClosed: parsed.isClosed)
      case .math(let expression):
        return .math(expression, isClosed: parsed.isClosed)
      case .table(let table):
        return .table(table, isClosed: parsed.isClosed)
      case .callout(let kind, let body):
        return .callout(kind: kind, body: body)
      case .details(let summary, let body):
        return .details(summary: summary, body: body, isClosed: parsed.isClosed)
      case .footnotes(let footnotes):
        return .footnotes(footnotes)
      }
    }
  }

  /// Recovers GFM column alignments for rare nested tables that stay inside
  /// `.markdown` segments (for example inside blockquotes or list items).
  static func tableColumnAlignments(in markdown: String) -> [TextAlignment]? {
    guard markdown.contains("|"), markdown.contains("-") else { return nil }
    var inFence = false
    for line in markdown.components(separatedBy: .newlines) {
      var trimmed = line.trimmingCharacters(in: .whitespaces)
      while trimmed.hasPrefix(">") {
        trimmed = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
      }
      if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
        inFence.toggle()
        continue
      }
      guard !inFence, let alignments = AnswerContentParser.parseTableDelimiterRow(trimmed) else {
        continue
      }
      return alignments.map { alignment in
        switch alignment {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
      }
    }
    return nil
  }
}

/// Bounded thread-safe LRU cache for pre-parsed Markdown messages.
/// Parsing runs off the main actor (during conversation hydration or batch
/// expansion) so `MarkdownMessageContent.body` hits pre-built `MarkdownContent`
/// trees synchronously on frame 1.
nonisolated final class MarkdownParseCache: @unchecked Sendable {
  static let shared = MarkdownParseCache()

  private let lock = NSLock()
  private var values: [String: PreparedMarkdownMessage] = [:]
  private var order: [String] = []
  private var sourceBytes = 0
  private let limit: Int
  private let byteLimit: Int

  init(limit: Int = 128, byteLimit: Int = 8 * 1_024 * 1_024) {
    self.limit = max(limit, 1)
    self.byteLimit = max(byteLimit, 1)
  }

  func cached(for source: String) -> PreparedMarkdownMessage? {
    lock.lock()
    defer { lock.unlock() }
    guard let value = values[source] else { return nil }
    order.removeAll { $0 == source }
    order.append(source)
    return value
  }

  func prepare(for source: String) -> PreparedMarkdownMessage {
    if let existing = cached(for: source) {
      return existing
    }
    let prepared = PreparedMarkdownMessage(source: source)
    insert(prepared)
    return prepared
  }

  func prewarm(messages: [ChatMessage]) {
    for message in messages {
      if Task.isCancelled { return }
      guard !message.content.isEmpty, message.status != .streaming else { continue }
      _ = prepare(for: message.content)
    }
  }

  func removeAll() {
    lock.lock()
    defer { lock.unlock() }
    values.removeAll()
    order.removeAll()
    sourceBytes = 0
  }

  private func insert(_ value: PreparedMarkdownMessage) {
    let cost = value.source.utf8.count
    guard cost <= byteLimit else { return }
    lock.lock()
    defer { lock.unlock() }
    if values[value.source] == nil {
      sourceBytes += cost
    }
    values[value.source] = value
    order.removeAll { $0 == value.source }
    order.append(value.source)
    while order.count > limit || sourceBytes > byteLimit {
      let evicted = order.removeFirst()
      sourceBytes -= evicted.utf8.count
      values.removeValue(forKey: evicted)
    }
  }
}

/// Stable identity for `LaTeXSwiftUI.LaTeX` views. Keying `LaTeX` on its
/// rendered input and scaled font size forces a fresh `Renderer` and `.task`
/// if the input or Dynamic Type size ever changes, preventing `LaTeXSwiftUI`'s
/// `.onChange` reset from stranding the view on its redacted placeholder.
nonisolated struct LaTeXRenderIdentity: Hashable, Sendable {
  let text: String
  let fontSizeTenths: Int

  init(text: String, fontSize: CGFloat) {
    self.text = text
    self.fontSizeTenths = Int((fontSize * 10).rounded())
  }
}

struct MarkdownMessageContent: View {
  let text: String
  /// Stretch every block to the offered width. Off inside right-hugging user
  /// bubbles so the capsule shrinks to its content instead of filling the row.
  var fillsWidth = true
  var isStreaming = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var browserDestination: BrowserDestination?

  var body: some View {
    let prepared = isStreaming
      ? PreparedMarkdownMessage(source: text)
      : MarkdownParseCache.shared.prepare(for: text)

    let blockCount = prepared.blocks.count
    let blockOffsets = blockOccurrenceOffsets(for: prepared.blocks)

    VStack(alignment: .leading, spacing: 16) {
      ForEach(Array(prepared.blocks.enumerated()), id: \.offset) { offset, block in
        let localActive = localOccurrence(
          globalActive: activeFindOccurrence,
          startOffset: blockOffsets[offset].start,
          count: blockOffsets[offset].count
        )
        blockView(
          block,
          isTrailingBlock: offset == blockCount - 1,
          localActiveOccurrence: localActive
        )
      }
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard AnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        browserDestination = BrowserDestination(url: url)
        return .handled
      }
    )
    .sheet(item: $browserDestination) { destination in
      InAppBrowserView(url: destination.url)
        .ignoresSafeArea()
    }
  }

  /// While a message is actively streaming, hold off mounting `LaTeX` on the
  /// mutable trailing segment so `LaTeXSwiftUI` only renders completed inline
  /// math paragraphs once their text is final.
  nonisolated static func allowsInlineLaTeX(
    isStreaming: Bool,
    isTrailingBlock: Bool,
    segmentIndex: Int,
    segmentCount: Int
  ) -> Bool {
    guard isStreaming, isTrailingBlock else { return true }
    return segmentIndex < segmentCount - 1
  }

  private func blockOccurrenceOffsets(
    for blocks: [PreparedMarkdownMessage.Block]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: blocks.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(blocks.count)
    var running = 0
    for block in blocks {
      let count = ChatInChatFindSupport.matchCount(in: block, query: findQuery)
      result.append((running, count))
      running += count
    }
    return result
  }

  private func segmentOccurrenceOffsets(
    for segments: [PreparedMarkdownMessage.Segment]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: segments.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(segments.count)
    var running = 0
    for segment in segments {
      let count = ChatInChatFindSupport.matchCount(inMarkdownSegment: segment.text, query: findQuery)
      result.append((running, count))
      running += count
    }
    return result
  }

  private func localOccurrence(
    globalActive: Int?,
    startOffset: Int,
    count: Int
  ) -> Int? {
    guard let globalActive, count > 0 else { return nil }
    let local = globalActive - startOffset
    return (local >= 0 && local < count) ? local : nil
  }

  @ViewBuilder
  private func blockView(
    _ block: PreparedMarkdownMessage.Block,
    isTrailingBlock: Bool,
    localActiveOccurrence: Int?
  ) -> some View {
    switch block {
    case .markdown(let segments):
      let segmentCount = segments.count
      if segmentCount == 1, let only = segments.first {
        markdownSegmentView(
          only,
          allowLaTeX: Self.allowsInlineLaTeX(
            isStreaming: isStreaming,
            isTrailingBlock: isTrailingBlock,
            segmentIndex: 0,
            segmentCount: segmentCount
          ),
          localActiveOccurrence: localActiveOccurrence
        )
      } else {
        let segmentOffsets = segmentOccurrenceOffsets(for: segments)
        VStack(alignment: .leading, spacing: 14) {
          ForEach(Array(segments.enumerated()), id: \.offset) { offset, segment in
            let segLocalActive = localOccurrence(
              globalActive: localActiveOccurrence,
              startOffset: segmentOffsets[offset].start,
              count: segmentOffsets[offset].count
            )
            markdownSegmentView(
              segment,
              allowLaTeX: Self.allowsInlineLaTeX(
                isStreaming: isStreaming,
                isTrailingBlock: isTrailingBlock,
                segmentIndex: offset,
                segmentCount: segmentCount
              ),
              localActiveOccurrence: segLocalActive
            )
          }
        }
      }

    case .code(let language, let content, let isClosed):
      let blockComplete = isClosed || !isStreaming
      if AnswerContentParser.isMermaidLanguage(language) {
        MermaidAnswerView(source: content, isComplete: blockComplete)
      } else {
        HighlightedCodeBlock(
          language: language,
          content: content,
          isComplete: blockComplete,
          findQuery: findQuery,
          activeFindOccurrence: localActiveOccurrence
        )
      }

    case .math(let expression, let isClosed):
      MathAnswerView(expression: expression, isComplete: isClosed || !isStreaming)

    case .table(let table, let isClosed):
      let blockComplete = isClosed || !isStreaming
      MarkdownTableView(
        table: table,
        fillsWidth: fillsWidth,
        isComplete: blockComplete,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .callout(let kind, let body):
      CalloutAnswerView(
        kind: kind,
        bodyText: body,
        fillsWidth: fillsWidth,
        isStreaming: isStreaming && isTrailingBlock,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .details(let summary, let body, let isClosed):
      DetailsAnswerView(
        summary: summary,
        bodyText: body,
        isComplete: isClosed || !isStreaming,
        fillsWidth: fillsWidth,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .footnotes(let footnotes):
      FootnotesAnswerView(
        footnotes: footnotes,
        fillsWidth: fillsWidth,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )
    }
  }

  @ViewBuilder
  private func markdownSegmentView(
    _ segment: PreparedMarkdownMessage.Segment,
    allowLaTeX: Bool,
    localActiveOccurrence: Int?
  ) -> some View {
    let segmentMatches = !findQuery.isEmpty
      && ChatInChatFindSupport.matchCount(inMarkdownSegment: segment.text, query: findQuery) > 0
    let usesRichInlineRenderer = (segment.hasCitationLinks || segment.hasFootnoteReferences)
      && !segment.useLaTeX
      && !segment.text.contains("![")
      && segment.columnAlignments.isEmpty

    if segmentMatches || usesRichInlineRenderer {
      HighlightedMarkdownSegmentView(
        markdown: segment.text,
        bodyFontSize: bodyFontSize,
        fillsWidth: fillsWidth,
        findQuery: segmentMatches ? findQuery : "",
        activeFindOccurrence: segmentMatches ? localActiveOccurrence : nil
      )
    } else if segment.useLaTeX, allowLaTeX {
      LaTeX(segment.text)
        .parsingMode(.onlyEquations)
        .blockMode(.blockViews)
        .processEscapes()
        .renderingStyle(.redactedOriginal)
        .renderingAnimation(.easeOut(duration: 0.18))
        .errorMode(.original)
        .imageRenderingMode(.template)
        .imageAccessibility(.sre)
        .font(.system(size: bodyFontSize))
        .foregroundStyle(theme.primaryForegroundColor)
        .textSelection(.enabled)
        .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        .id(LaTeXRenderIdentity(text: segment.text, fontSize: bodyFontSize))
    } else {
      Markdown(segment.markdownContent ?? MarkdownContent(segment.text))
        .markdownImageProvider(MarkdownResponseImageProvider())
        .markdownTheme(
          chatTheme(columnAlignments: segment.columnAlignments)
        )
        .textSelection(.enabled)
        .tint(theme.accentColor)
        .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    }
  }

  private func horizontalAlignment(_ alignment: TextAlignment) -> HorizontalAlignment {
    switch alignment {
    case .leading: .leading
    case .center: .center
    case .trailing: .trailing
    @unknown default: .leading
    }
  }

  private func chatTheme(columnAlignments: [TextAlignment]) -> MarkdownUI.Theme {
    let isDark = colorScheme == .dark
    let markerColor = theme.primaryForegroundColor
    return MarkdownUI.Theme.basic
      .text {
        ForegroundColor(theme.primaryForegroundColor)
        FontSize(bodyFontSize)
      }
      .code {
        FontFamilyVariant(.monospaced)
        FontSize(.em(0.87))
        ForegroundColor(theme.primaryForegroundColor)
        BackgroundColor(theme.primaryForegroundColor.opacity(isDark ? 0.10 : 0.065))
      }
      .strong {
        FontWeight(.semibold)
      }
      .link {
        ForegroundColor(theme.accentColor)
      }
      .heading1 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(1.50), bottom: .em(0.53))
          .markdownTextStyle {
            FontWeight(.bold)
            FontSize(.em(1.32))
            ForegroundColor(theme.primaryForegroundColor)
          }
      }
      .heading2 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(1.40), bottom: .em(0.48))
          .markdownTextStyle {
            FontWeight(.bold)
            FontSize(.em(1.18))
            ForegroundColor(theme.primaryForegroundColor)
          }
      }
      .heading3 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(1.25), bottom: .em(0.42))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(1.08))
            ForegroundColor(theme.primaryForegroundColor)
          }
      }
      .heading4 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(1.05), bottom: .em(0.36))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(1.00))
            ForegroundColor(theme.primaryForegroundColor)
          }
      }
      .heading5 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(0.95), bottom: .em(0.32))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(0.94))
            ForegroundColor(theme.secondaryForegroundColor)
          }
      }
      .heading6 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.12))
          .markdownMargin(top: .em(0.87), bottom: .em(0.28))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(0.88))
            ForegroundColor(theme.accentColor)
          }
      }
      .paragraph { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.25))
          .markdownMargin(top: .zero, bottom: .em(0.95))
      }
      .blockquote { configuration in
        HStack(spacing: 0) {
          RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(theme.accentColor.opacity(0.68))
            .relativeFrame(width: .em(0.18))

          configuration.label
            .markdownTextStyle {
              ForegroundColor(theme.secondaryForegroundColor)
            }
            .relativeLineSpacing(.em(0.25))
            .relativePadding(.horizontal, length: .em(0.9))
            .relativePadding(.vertical, length: .em(0.62))
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        .background(
          theme.surfaceColor.opacity(0.72),
          in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .markdownMargin(top: .em(0.20), bottom: .em(0.95))
      }
      .listItem { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.25))
          .markdownMargin(top: .em(0.55))
      }
      .bulletedListMarker { configuration in
        let level = max(0, configuration.listLevel - 1)
        let dotSize = max(5, (bodyFontSize * 0.34 * 2).rounded() / 2)
        let squareSize = max(4, (bodyFontSize * 0.28 * 2).rounded() / 2)
        Group {
          switch level {
          case 0:
            Circle()
              .fill(markerColor.opacity(0.85))
              .frame(width: dotSize, height: dotSize)
          case 1:
            Circle()
              .stroke(markerColor.opacity(0.75), lineWidth: 1.25)
              .frame(width: dotSize, height: dotSize)
          default:
            RoundedRectangle(cornerRadius: 1, style: .continuous)
              .fill(markerColor.opacity(0.70))
              .frame(width: squareSize, height: squareSize)
          }
        }
        .relativeFrame(minWidth: .em(0.85), alignment: .trailing)
        .alignmentGuide(.firstTextBaseline) { dimensions in
          dimensions[VerticalAlignment.center] + bodyFontSize * 0.27
        }
      }
      .numberedListMarker { configuration in
        Text("\(configuration.itemNumber).")
          .font(.system(size: bodyFontSize, weight: .medium).monospacedDigit())
          .foregroundStyle(markerColor.opacity(0.85))
          .relativeFrame(minWidth: .em(1.15), alignment: .trailing)
      }
      .taskListMarker { configuration in
        Image(systemName: configuration.isCompleted ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(
            configuration.isCompleted ? theme.accentColor : theme.secondaryForegroundColor
          )
          .relativeFrame(minWidth: .em(1.15), alignment: .trailing)
      }
      .table { configuration in
        let fallbackCellWidth = max(120, ceil(bodyFontSize * 8.2))
        ScrollView(.horizontal) {
          configuration.label
            .markdownTableBorderStyle(.init(color: theme.borderColor.opacity(0.85)))
            .markdownTableBackgroundStyle(
              .alternatingRows(
                isDark ? theme.surfaceColor : theme.elevatedSurfaceColor,
                isDark ? theme.elevatedSurfaceColor.opacity(0.45) : theme.backgroundColor.opacity(0.42)
              )
            )
            .frame(minWidth: fallbackCellWidth, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
              RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.borderColor, lineWidth: 0.75)
            )
            .padding(.bottom, 4)
        }
        .scrollIndicators(.automatic)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        .markdownMargin(top: .em(0.25), bottom: .em(1.05))
      }
      .tableCell { configuration in
        let alignment = configuration.column < columnAlignments.count
          ? columnAlignments[configuration.column] : .leading
        let scaledWidth = max(120, ceil(bodyFontSize * 8.2))

        configuration.label
          .markdownTextStyle {
            FontSize(.em(0.88))
            if configuration.row == 0 {
              FontWeight(.semibold)
            }
            ForegroundColor(theme.primaryForegroundColor)
            BackgroundColor(nil)
          }
          .multilineTextAlignment(alignment)
          .frame(
            width: scaledWidth,
            alignment: Alignment(horizontal: horizontalAlignment(alignment), vertical: .top)
          )
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
      }
      .thematicBreak {
        HStack(spacing: 8) {
          Rectangle().fill(theme.borderColor)
          Circle().fill(theme.accentColor.opacity(0.72)).frame(width: 4, height: 4)
          Rectangle().fill(theme.borderColor)
        }
        .frame(height: 1)
        .markdownMargin(top: .em(1.25), bottom: .em(1.25))
      }
  }
}

// MARK: - Inline Citation Pills

private nonisolated struct CitationPillTextAttribute: TextAttribute, Hashable, Sendable {
  let id: Int
}

private nonisolated struct CitationPillTextRenderer: TextRenderer {
  let fillColor: Color
  let capHeight: CGFloat
  let pillHeight: CGFloat

  var displayPadding: EdgeInsets {
    EdgeInsets(top: 2, leading: 2, bottom: 2, trailing: 2)
  }

  func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
    for line in layout {
      for run in line {
        if run[CitationPillTextAttribute.self] != nil {
          let rect = run.typographicBounds.rect
          let baselineY = rect.maxY - run.typographicBounds.descent
          let digitCenterY = baselineY - capHeight / 2
          let pillY = round(digitCenterY - pillHeight / 2)
          let desiredWidth = max(rect.width + 1.0, pillHeight)
          let pillRect = CGRect(
            x: rect.midX - desiredWidth / 2,
            y: pillY,
            width: desiredWidth,
            height: pillHeight
          )
          let path = Path(
            roundedRect: pillRect,
            cornerRadius: pillRect.height / 2,
            style: .continuous
          )
          ctx.fill(path, with: .color(fillColor))
        }
        ctx.draw(run)
      }
    }
  }
}

/// Renders an inline `AttributedString`, upgrading numeric citation links
/// (`[1](url)`, `[[1]](url)`) into compact circular/capsule pills and inline
/// footnote references (`[^1]`) into raised superscript badges matching macOS.
private struct CitationPillRichText: View {
  let attributed: AttributedString
  let fontSize: CGFloat

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme

  private var pillFillColor: Color {
    theme.primaryForegroundColor.opacity(colorScheme == .dark ? 0.11 : 0.075)
  }

  private var citationFontSize: CGFloat {
    max(9.5, round(fontSize * 0.67))
  }

  private var citationBaseline: CGFloat {
    round(fontSize * 0.12)
  }

  private var footnoteFontSize: CGFloat {
    max(9.5, round(fontSize * 0.68))
  }

  private var footnoteBaseline: CGFloat {
    round(fontSize * 0.34)
  }

  private var hasCitationPills: Bool {
    attributed.runs.contains { run in
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      guard !isCode, run.link != nil else { return false }
      let segment = String(attributed[run.range].characters)
      return AnswerCitationSupport.citationBadgeLabel(for: segment) != nil
    }
  }

  private var hasFootnoteRefs: Bool {
    attributed.runs.contains { run in
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      guard !isCode, run.link == nil else { return false }
      let segment = String(attributed[run.range].characters)
      return AnswerContentParser.containsInlineFootnoteReference(in: segment)
    }
  }

  var body: some View {
    if hasCitationPills {
      let citationColor = theme.secondaryForegroundColor
      let capHeight = UIFont.monospacedDigitSystemFont(
        ofSize: citationFontSize,
        weight: .medium
      ).capHeight
      let verticalPad = max(6.0, round(citationFontSize * 0.60))
      let pillHeight = ceil(capHeight + verticalPad)

      builtText(citationColor: citationColor, footnoteColor: theme.accentColor)
        .textRenderer(
          CitationPillTextRenderer(
            fillColor: pillFillColor,
            capHeight: capHeight,
            pillHeight: pillHeight
          )
        )
    } else if hasFootnoteRefs {
      Text(expandedFootnotesOnly(footnoteColor: theme.accentColor))
    } else {
      Text(attributed)
    }
  }

  private func expandedFootnotesOnly(footnoteColor: Color) -> AttributedString {
    var output = AttributedString()
    for run in attributed.runs {
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      appendExpandingFootnotes(
        attributed[run.range],
        isCode: isCode,
        hasLink: run.link != nil,
        into: &output,
        supColor: footnoteColor
      )
    }
    return output
  }

  private func builtText(citationColor: Color, footnoteColor: Color) -> Text {
    var chunks: [Text] = []
    var pendingNormal = AttributedString()
    var pillCounter = 0

    func flushNormal() {
      guard !pendingNormal.characters.isEmpty else { return }
      chunks.append(Text(pendingNormal))
      pendingNormal = AttributedString()
    }

    for run in attributed.runs {
      let isCode = run.inlinePresentationIntent?.contains(.code) == true
      let segment = String(attributed[run.range].characters)

      if !isCode,
        let link = run.link,
        let citationLabel = AnswerCitationSupport.citationBadgeLabel(for: segment)
      {
        if let lastIndex = pendingNormal.characters.indices.last,
          pendingNormal.characters[lastIndex] == " "
        {
          pendingNormal.characters.replaceSubrange(
            lastIndex..<pendingNormal.characters.endIndex,
            with: "\u{00A0}"
          )
        }
        flushNormal()

        pillCounter += 1
        var pill = AttributedString("\u{00A0}\(citationLabel)\u{00A0}")
        pill.link = link
        pill.swiftUI.font = .system(size: citationFontSize, weight: .medium).monospacedDigit()
        pill.swiftUI.baselineOffset = citationBaseline
        pill.swiftUI.foregroundColor = citationColor
        if let highlightBackground = attributed[run.range].swiftUI.backgroundColor {
          pill.swiftUI.backgroundColor = highlightBackground
        }
        chunks.append(
          Text(pill)
            .foregroundStyle(citationColor)
            .customAttribute(CitationPillTextAttribute(id: pillCounter))
        )
        continue
      }

      appendExpandingFootnotes(
        attributed[run.range],
        isCode: isCode,
        hasLink: run.link != nil,
        into: &pendingNormal,
        supColor: footnoteColor
      )
    }

    flushNormal()

    guard var combined = chunks.first else {
      return Text(verbatim: "")
    }
    for chunk in chunks.dropFirst() {
      combined = Text("\(combined)\(chunk)")
    }
    return combined
  }

  private func appendExpandingFootnotes(
    _ runSlice: AttributedSubstring,
    isCode: Bool,
    hasLink: Bool,
    into target: inout AttributedString,
    supColor: Color
  ) {
    let segment = String(runSlice.characters)
    guard !isCode,
      !hasLink,
      segment.contains("[^"),
      let regex = AnswerContentParser.inlineFootnoteReferenceRegex
    else {
      target.append(AttributedString(runSlice))
      return
    }

    let fullRange = NSRange(segment.startIndex..<segment.endIndex, in: segment)
    let matches = regex.matches(in: segment, range: fullRange)
    guard !matches.isEmpty else {
      target.append(AttributedString(runSlice))
      return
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
        let lower = runSlice.characters.index(runSlice.startIndex, offsetBy: cursorOffset)
        let upper = runSlice.characters.index(runSlice.startIndex, offsetBy: matchStartOffset)
        target.append(AttributedString(runSlice[lower..<upper]))
      }

      let label = String(segment[labelRange])
      var badge = AttributedString("\u{2009}\(label)")
      badge.swiftUI.font = .system(size: footnoteFontSize, weight: .semibold).monospacedDigit()
      badge.swiftUI.baselineOffset = footnoteBaseline
      badge.swiftUI.foregroundColor = supColor
      let matchLower = runSlice.characters.index(runSlice.startIndex, offsetBy: matchStartOffset)
      let matchUpper = runSlice.characters.index(runSlice.startIndex, offsetBy: matchEndOffset)
      if let highlightBackground = runSlice[matchLower..<matchUpper].swiftUI.backgroundColor {
        badge.swiftUI.backgroundColor = highlightBackground
      }
      target.append(badge)
      cursorOffset = matchEndOffset
    }

    if cursorOffset < segmentCount {
      let lower = runSlice.characters.index(runSlice.startIndex, offsetBy: cursorOffset)
      target.append(AttributedString(runSlice[lower..<runSlice.endIndex]))
    }
  }
}

// MARK: - GFM Callouts, HTML Details & Footnotes

private struct CalloutAnswerView: View {
  let kind: AnswerCalloutKind
  let bodyText: String
  var fillsWidth = true
  var isStreaming = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16

  private var tintColor: Color {
    switch kind {
    case .note: theme.accentColor
    case .tip: Color.green
    case .important: Color.purple
    case .warning: Color.orange
    case .caution: Color.red
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Image(systemName: kind.systemImage)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(tintColor)
        Text(kind.title)
          .font(.system(size: max(13, bodyFontSize - 2), weight: .semibold))
          .foregroundStyle(tintColor)
      }

      MarkdownMessageContent(
        text: bodyText,
        fillsWidth: fillsWidth,
        isStreaming: isStreaming,
        findQuery: findQuery,
        activeFindOccurrence: activeFindOccurrence
      )
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    .padding(.leading, 16)
    .padding(.trailing, 14)
    .padding(.vertical, 12)
    .background(
      tintColor.opacity(colorScheme == .dark ? 0.11 : 0.06),
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
    .overlay(alignment: .leading) {
      RoundedRectangle(cornerRadius: 1.5, style: .continuous)
        .fill(tintColor.opacity(0.80))
        .frame(width: 3)
        .padding(.vertical, 8)
        .padding(.leading, 4)
    }
  }
}

private struct DetailsAnswerView: View {
  let summary: String
  let bodyText: String
  var isComplete = true
  var fillsWidth = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var isExpanded = false

  private var autoExpandedForFind: Bool {
    !isExpanded
      && !findQuery.isEmpty
      && ChatInChatFindSupport.assistantMarkdownContainsMatch(bodyText, query: findQuery)
  }

  var body: some View {
    let expanded = isExpanded || autoExpandedForFind
    let summaryMatches = findQuery.isEmpty
      ? 0
      : ChatInChatFindSupport.matchCount(in: summary, query: findQuery)
    let summaryActiveOccurrence: Int? = {
      guard let activeFindOccurrence, summaryMatches > 0, activeFindOccurrence < summaryMatches else {
        return nil
      }
      return activeFindOccurrence
    }()
    let bodyActiveOccurrence: Int? = {
      guard let activeFindOccurrence, activeFindOccurrence >= summaryMatches else {
        return nil
      }
      return activeFindOccurrence - summaryMatches
    }()
    let summaryDisplay: AttributedString = {
      let base = AttributedString(summary)
      guard summaryMatches > 0 else { return base }
      return ChatInChatFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
        activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
        activeOccurrence: summaryActiveOccurrence
      )
    }()

    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(.snappy(duration: 0.2)) {
          isExpanded.toggle()
        }
      } label: {
        HStack(spacing: 8) {
          Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
            .rotationEffect(.degrees(expanded ? 90 : 0))

          Text(summaryDisplay)
            .font(.system(size: max(13.5, bodyFontSize - 1.5), weight: .semibold))
            .foregroundStyle(theme.primaryForegroundColor)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .chatInChatFindScrollTarget(isActive: summaryActiveOccurrence != nil)

          Spacer(minLength: 8)

          if !isComplete {
            Text("STREAMING")
              .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75))
          }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      if expanded, !bodyText.isEmpty {
        Rectangle()
          .fill(theme.borderColor.opacity(0.65))
          .frame(height: 0.5)

        MarkdownMessageContent(
          text: bodyText,
          fillsWidth: fillsWidth,
          isStreaming: !isComplete,
          findQuery: findQuery,
          activeFindOccurrence: bodyActiveOccurrence
        )
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
      }
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(theme.borderColor.opacity(0.85), lineWidth: 0.75)
    }
  }
}

private struct FootnotesAnswerView: View {
  let footnotes: [ParsedFootnote]
  var fillsWidth = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16

  private var footnoteFontSize: CGFloat {
    max(12, bodyFontSize - 2)
  }

  private func footnoteOffsets() -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: footnotes.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(footnotes.count)
    var running = 0
    for footnote in footnotes {
      let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: footnote.body)
      let count = ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
      result.append((running, count))
      running += count
    }
    return result
  }

  private func localOccurrence(start: Int, count: Int) -> Int? {
    guard let activeFindOccurrence, count > 0 else { return nil }
    let local = activeFindOccurrence - start
    return (local >= 0 && local < count) ? local : nil
  }

  var body: some View {
    let badgeTint = theme.accentColor
    let offsets = footnoteOffsets()
    VStack(alignment: .leading, spacing: 8) {
      Rectangle()
        .fill(theme.borderColor.opacity(0.55))
        .frame(height: 0.5)

      VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(footnotes.enumerated()), id: \.offset) { index, footnote in
          let localActive = localOccurrence(start: offsets[index].start, count: offsets[index].count)
          HStack(alignment: .top, spacing: 8) {
            Text(footnote.label)
              .font(.system(size: max(10, footnoteFontSize - 2.5), weight: .semibold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(badgeTint)
              .padding(.horizontal, footnote.label.count > 2 ? 6 : 0)
              .frame(minWidth: 18, minHeight: 18)
              .background(badgeTint.opacity(0.13), in: Capsule())
              .padding(.top, 2)

            footnoteBodyView(
              footnote.body,
              accentColor: badgeTint,
              localActiveOccurrence: localActive
            )
          }
        }
      }
    }
    .padding(.top, 6)
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
  }

  private func footnoteBodyView(
    _ body: String,
    accentColor: Color,
    localActiveOccurrence: Int?
  ) -> some View {
    let base = FootnoteBodyFormatter.attributedString(
      for: body,
      fontSize: footnoteFontSize,
      foregroundColor: theme.secondaryForegroundColor,
      accentColor: accentColor,
      codeBackground: theme.primaryForegroundColor.opacity(colorScheme == .dark ? 0.10 : 0.065)
    )
    let display = findQuery.isEmpty
      ? base
      : ChatInChatFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
        activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
        activeOccurrence: localActiveOccurrence
      )

    return CitationPillRichText(attributed: display, fontSize: footnoteFontSize)
      .font(.system(size: footnoteFontSize))
      .foregroundStyle(theme.secondaryForegroundColor)
      .lineSpacing(footnoteFontSize * 0.30)
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .tint(accentColor)
      .chatInChatFindScrollTarget(isActive: localActiveOccurrence != nil)
  }
}

private enum FootnoteBodyFormatter {
  static func attributedString(
    for text: String,
    fontSize: CGFloat,
    foregroundColor: Color,
    accentColor: Color,
    codeBackground: Color
  ) -> AttributedString {
    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    var attributed = (try? AttributedString(markdown: text, options: options))
      ?? AttributedString(text)

    attributed.swiftUI.foregroundColor = foregroundColor
    for run in attributed.runs {
      let range = run.range
      if let intent = run.inlinePresentationIntent, intent.contains(.code) {
        let isBold = intent.contains(.stronglyEmphasized)
        attributed[range].swiftUI.font = .system(
          size: max(10.5, fontSize * 0.86),
          weight: isBold ? .semibold : .regular,
          design: .monospaced
        )
        attributed[range].swiftUI.backgroundColor = codeBackground
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = accentColor
      }
    }

    let loweredText = text.lowercased()
    if loweredText.contains("http://") || loweredText.contains("https://"),
      let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    {
      let plain = String(attributed.characters)
      let fullRange = NSRange(plain.startIndex..<plain.endIndex, in: plain)
      for match in detector.matches(in: plain, range: fullRange) {
        guard let url = match.url,
          AnswerContentParser.isValidBrowsableURL(url),
          let stringRange = Range(match.range, in: plain)
        else { continue }

        let startOffset = plain.distance(from: plain.startIndex, to: stringRange.lowerBound)
        let endOffset = plain.distance(from: plain.startIndex, to: stringRange.upperBound)
        guard endOffset > startOffset else { continue }

        let lower = attributed.characters.index(attributed.startIndex, offsetBy: startOffset)
        let upper = attributed.characters.index(attributed.startIndex, offsetBy: endOffset)
        let targetRange = lower..<upper
        let hasLinkOrCode = attributed[targetRange].runs.contains { run in
          run.link != nil || (run.inlinePresentationIntent?.contains(.code) ?? false)
        }
        guard !hasLinkOrCode else { continue }
        attributed[targetRange].link = url
        attributed[targetRange].swiftUI.foregroundColor = accentColor
      }
    }

    return attributed
  }
}

// MARK: - Rich / Highlighted Markdown Segment (Citation Pills & In-Chat Find)

private struct HighlightedMarkdownSegmentView: View {
  let markdown: String
  let bodyFontSize: CGFloat
  let fillsWidth: Bool
  let findQuery: String
  let activeFindOccurrence: Int?

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme

  private var highlightColor: Color {
    ChatInChatFindSupport.matchHighlightColor(for: colorScheme)
  }

  private var activeColor: Color {
    ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme)
  }

  var body: some View {
    let blocks = ChatInChatFindSupport.parseMarkdownBlocks(markdown)
    let offsets = blockOccurrenceOffsets(for: blocks)

    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
        let localActive = localOccurrence(
          globalActive: activeFindOccurrence,
          startOffset: offsets[index].start,
          count: offsets[index].count
        )
        let previousBlock = index > 0 ? blocks[index - 1] : nil
        renderBlock(block, localActiveOccurrence: localActive)
          .padding(.top, blockTopPadding(for: block, after: previousBlock))
      }
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
  }

  private func blockTopPadding(
    for block: ChatInChatFindMarkdownBlock,
    after previous: ChatInChatFindMarkdownBlock?
  ) -> CGFloat {
    guard let previous else { return 0 }
    if case .heading(let level, _) = block {
      return level <= 2 ? round(bodyFontSize * 1.40) : round(bodyFontSize * 1.20)
    }
    if case .heading = previous {
      return round(bodyFontSize * 0.55)
    }
    return 14
  }

  private func blockOccurrenceOffsets(
    for blocks: [ChatInChatFindMarkdownBlock]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: blocks.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(blocks.count)
    var running = 0
    for block in blocks {
      let count = blockMatchCount(block)
      result.append((running, count))
      running += count
    }
    return result
  }

  private func blockMatchCount(_ block: ChatInChatFindMarkdownBlock) -> Int {
    switch block {
    case .thematicBreak:
      return 0
    case .heading(_, let text), .blockquote(let text), .paragraph(let text):
      let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: text)
      return ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
    case .list(let items):
      return items.reduce(0) { partial, item in
        let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: item.body)
        return partial + ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
      }
    }
  }

  private func localOccurrence(
    globalActive: Int?,
    startOffset: Int,
    count: Int
  ) -> Int? {
    guard let globalActive, count > 0 else { return nil }
    let local = globalActive - startOffset
    return (local >= 0 && local < count) ? local : nil
  }

  @ViewBuilder
  private func renderBlock(
    _ block: ChatInChatFindMarkdownBlock,
    localActiveOccurrence: Int?
  ) -> some View {
    switch block {
    case .thematicBreak:
      Rectangle()
        .fill(theme.borderColor.opacity(0.65))
        .frame(height: 1)
        .padding(.vertical, 4)

    case .heading(let level, let text):
      let fontSize = headingFontSize(for: level)
      let weight: Font.Weight = level <= 2 ? .bold : .semibold
      let foreground: Color = switch level {
      case 5: theme.secondaryForegroundColor
      case 6: theme.accentColor
      default: theme.primaryForegroundColor
      }
      CitationPillRichText(
        attributed: highlightedInlineAttributed(
          text,
          fontSize: fontSize,
          isBold: true,
          localActiveOccurrence: localActiveOccurrence
        ),
        fontSize: fontSize
      )
      .font(.system(size: fontSize, weight: weight))
      .foregroundStyle(foreground)
      .lineSpacing(fontSize * 0.12)
      .fixedSize(horizontal: false, vertical: true)
      .textSelection(.enabled)
      .tint(theme.accentColor)
      .chatInChatFindScrollTarget(isActive: localActiveOccurrence != nil)

    case .blockquote(let text):
      let quoteRelativeY = relativeOffset(for: text, localActiveOccurrence: localActiveOccurrence)
      HStack(spacing: 0) {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
          .fill(theme.accentColor.opacity(0.68))
          .frame(width: 3)

        CitationPillRichText(
          attributed: highlightedInlineAttributed(
            text,
            fontSize: bodyFontSize,
            isBold: false,
            localActiveOccurrence: localActiveOccurrence
          ),
          fontSize: bodyFontSize
        )
        .font(.system(size: bodyFontSize))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineSpacing(bodyFontSize * 0.25)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .tint(theme.accentColor)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
      }
      .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
      .background(
        theme.surfaceColor.opacity(0.72),
        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
      )
      .chatInChatFindScrollTarget(
        isActive: localActiveOccurrence != nil,
        relativeY: quoteRelativeY
      )

    case .list(let items):
      let itemOffsets = listItemOccurrenceOffsets(for: items)
      let itemSpacing = round(bodyFontSize * 0.55)
      let markerToTextSpacing = round(bodyFontSize * 0.85)
      VStack(alignment: .leading, spacing: itemSpacing) {
        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
          let itemLocalActive = localOccurrence(
            globalActive: localActiveOccurrence,
            startOffset: itemOffsets[index].start,
            count: itemOffsets[index].count
          )
          let itemRelativeY = relativeOffset(for: item.body, localActiveOccurrence: itemLocalActive)
          HStack(alignment: .firstTextBaseline, spacing: markerToTextSpacing) {
            listMarker(for: item)
            CitationPillRichText(
              attributed: highlightedInlineAttributed(
                item.body,
                fontSize: bodyFontSize,
                isBold: false,
                localActiveOccurrence: itemLocalActive
              ),
              fontSize: bodyFontSize
            )
            .font(.system(size: bodyFontSize))
            .foregroundStyle(theme.primaryForegroundColor)
            .lineSpacing(bodyFontSize * 0.25)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .tint(theme.accentColor)
            .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
          }
          .padding(.leading, CGFloat(min(item.indentLevel, 6)) * 14)
          .chatInChatFindScrollTarget(
            isActive: itemLocalActive != nil,
            relativeY: itemRelativeY
          )
        }
      }

    case .paragraph(let text):
      let paraRelativeY = relativeOffset(for: text, localActiveOccurrence: localActiveOccurrence)
      CitationPillRichText(
        attributed: highlightedInlineAttributed(
          text,
          fontSize: bodyFontSize,
          isBold: false,
          localActiveOccurrence: localActiveOccurrence
        ),
        fontSize: bodyFontSize
      )
      .font(.system(size: bodyFontSize))
      .foregroundStyle(theme.primaryForegroundColor)
      .lineSpacing(bodyFontSize * 0.25)
      .fixedSize(horizontal: false, vertical: true)
      .textSelection(.enabled)
      .tint(theme.accentColor)
      .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
      .chatInChatFindScrollTarget(
        isActive: localActiveOccurrence != nil,
        relativeY: paraRelativeY
      )
    }
  }

  private func relativeOffset(
    for rawText: String,
    localActiveOccurrence: Int?
  ) -> CGFloat {
    guard let localActiveOccurrence else { return 0.5 }
    let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: rawText)
    return ChatInChatFindSupport.relativeVerticalOffset(
      forOccurrence: localActiveOccurrence,
      query: findQuery,
      in: plain
    )
  }

  private func listItemOccurrenceOffsets(
    for items: [ChatInChatFindMarkdownListItem]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: items.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(items.count)
    var running = 0
    for item in items {
      let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: item.body)
      let count = ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
      result.append((running, count))
      running += count
    }
    return result
  }

  @ViewBuilder
  private func listMarker(for item: ChatInChatFindMarkdownListItem) -> some View {
    switch item.kind {
    case .unordered:
      let dotSize = max(5, (bodyFontSize * 0.34 * 2).rounded() / 2)
      let squareSize = max(4, (bodyFontSize * 0.28 * 2).rounded() / 2)
      Group {
        switch item.indentLevel {
        case 0:
          Circle()
            .fill(theme.primaryForegroundColor.opacity(0.85))
            .frame(width: dotSize, height: dotSize)
        case 1:
          Circle()
            .stroke(theme.primaryForegroundColor.opacity(0.75), lineWidth: 1.25)
            .frame(width: dotSize, height: dotSize)
        default:
          RoundedRectangle(cornerRadius: 1, style: .continuous)
            .fill(theme.primaryForegroundColor.opacity(0.70))
            .frame(width: squareSize, height: squareSize)
        }
      }
      .frame(minWidth: max(13, round(bodyFontSize * 0.85)), alignment: .trailing)
      .alignmentGuide(.firstTextBaseline) { dimensions in
        dimensions[VerticalAlignment.center] + bodyFontSize * 0.27
      }
    case .ordered(let marker):
      Text(marker)
        .font(.system(size: bodyFontSize, weight: .medium).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor.opacity(0.85))
        .frame(minWidth: max(18, round(bodyFontSize * 1.15)), alignment: .trailing)
    case .task(let completed):
      Image(systemName: completed ? "checkmark.circle.fill" : "circle")
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(completed ? theme.accentColor : theme.secondaryForegroundColor)
        .frame(minWidth: max(18, round(bodyFontSize * 1.15)), alignment: .trailing)
    }
  }

  private func headingFontSize(for level: Int) -> CGFloat {
    switch level {
    case 1: bodyFontSize * 1.32
    case 2: bodyFontSize * 1.18
    case 3: bodyFontSize * 1.08
    case 4: bodyFontSize * 1.00
    case 5: bodyFontSize * 0.94
    default: bodyFontSize * 0.88
    }
  }

  private func highlightedInlineAttributed(
    _ raw: String,
    fontSize: CGFloat,
    isBold: Bool,
    localActiveOccurrence: Int?
  ) -> AttributedString {
    let sanitized = ChatInChatFindSupport.stripMarkdownImages(raw)
    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    var attributed = (try? AttributedString(markdown: sanitized, options: options))
      ?? AttributedString(sanitized)

    let isDark = colorScheme == .dark
    let runs = Array(attributed.runs)
    for run in runs {
      let range = run.range
      if let intent = run.inlinePresentationIntent {
        if intent.contains(.code) {
          let bold = isBold || intent.contains(.stronglyEmphasized)
          attributed[range].swiftUI.font = .system(
            size: max(11, fontSize * 0.87),
            weight: bold ? .semibold : .regular,
            design: .monospaced
          )
          attributed[range].swiftUI.backgroundColor = theme.primaryForegroundColor.opacity(
            isDark ? 0.10 : 0.065
          )
        } else if !isBold, intent.contains(.stronglyEmphasized) {
          let strongFont = Font.system(size: fontSize, weight: .semibold)
          attributed[range].swiftUI.font = intent.contains(.emphasized)
            ? strongFont.italic()
            : strongFont
        }
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = theme.accentColor
      }
    }

    guard !findQuery.isEmpty else {
      return attributed
    }

    return ChatInChatFindSupport.applyHighlights(
      to: attributed,
      query: findQuery,
      highlightColor: highlightColor,
      activeColor: activeColor,
      activeOccurrence: localActiveOccurrence
    )
  }
}

// MARK: - Markdown Tables

private struct MarkdownTablePalette {
  let cardBackground: Color
  let utilityBarBackground: Color
  let headerRowBackground: Color
  let evenRowBackground: Color
  let oddRowBackground: Color
  let codeChipBackground: Color
  let headerDivider: Color
  let rowDivider: Color
  let columnDivider: Color
  let edgeFadeColor: Color

  init(theme: AppTheme, colorScheme: ColorScheme) {
    if colorScheme == .dark {
      cardBackground = theme.surfaceColor
      utilityBarBackground = theme.elevatedSurfaceColor.opacity(0.68)
      headerRowBackground = theme.elevatedSurfaceColor
      evenRowBackground = theme.surfaceColor
      oddRowBackground = theme.elevatedSurfaceColor.opacity(0.38)
      codeChipBackground = theme.backgroundColor.opacity(0.75)
      headerDivider = theme.borderColor
      rowDivider = theme.borderColor.opacity(0.62)
      columnDivider = theme.borderColor.opacity(0.36)
      edgeFadeColor = theme.surfaceColor
    } else {
      cardBackground = theme.elevatedSurfaceColor
      utilityBarBackground = theme.backgroundColor.opacity(0.62)
      headerRowBackground = theme.backgroundColor.opacity(0.9)
      evenRowBackground = theme.elevatedSurfaceColor
      oddRowBackground = theme.backgroundColor.opacity(0.38)
      codeChipBackground = theme.backgroundColor
      headerDivider = theme.borderColor
      rowDivider = theme.borderColor.opacity(0.65)
      columnDivider = theme.borderColor.opacity(0.42)
      edgeFadeColor = theme.elevatedSurfaceColor
    }
  }
}

private struct HorizontalScrollEdges: Equatable {
  var canScrollLeading = false
  var canScrollTrailing = false
}

struct MarkdownTableView: View {
  let table: ParsedMarkdownTable
  var fillsWidth = true
  var isComplete = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var measuredWidth: CGFloat = 0
  @State private var scrollEdges = HorizontalScrollEdges()
  @State private var showFullScreen = false
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0

  private var cellFontSize: CGFloat {
    max(12, bodyFontSize * 0.88)
  }

  private var effectiveAvailableWidth: CGFloat {
    if measuredWidth > 1 {
      return measuredWidth
    }
    return fillsWidth ? 344 : 264
  }

  private var dimensionsLabel: String {
    let cols = table.columnCount
    let rows = table.rows.count
    if rows == 0 {
      return cols == 1 ? "TABLE · 1 COL" : "TABLE · \(cols) COLS"
    }
    return "\(cols) × \(rows)"
  }

  var body: some View {
    let palette = MarkdownTablePalette(theme: theme, colorScheme: colorScheme)
    let metrics = MarkdownTableLayout.compute(
      for: table,
      availableWidth: effectiveAvailableWidth,
      fontSize: cellFontSize,
      fillsWidth: fillsWidth
    )

    VStack(spacing: 0) {
      if fillsWidth {
        utilityBar(palette: palette)

        Rectangle()
          .fill(palette.rowDivider)
          .frame(height: 0.5)
      }

      ScrollView(.horizontal) {
        MarkdownTableGrid(
          table: table,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette,
          allowLaTeX: isComplete,
          findQuery: findQuery,
          activeFindOccurrence: activeFindOccurrence
        )
        .padding(.bottom, metrics.overflowsViewport ? 6 : 0)
      }
      .scrollIndicators(metrics.overflowsViewport ? .visible : .hidden)
      .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
      .onScrollGeometryChange(for: HorizontalScrollEdges.self) { geometry in
        let maxOffset = max(0, geometry.contentSize.width - geometry.containerSize.width)
        return HorizontalScrollEdges(
          canScrollLeading: geometry.contentOffset.x > 4,
          canScrollTrailing: maxOffset > 4 && geometry.contentOffset.x < maxOffset - 4
        )
      } action: { _, newValue in
        if scrollEdges != newValue {
          scrollEdges = newValue
        }
      }
      .overlay(alignment: .leading) {
        if metrics.overflowsViewport, scrollEdges.canScrollLeading {
          LinearGradient(
            colors: [palette.edgeFadeColor.opacity(0.92), palette.edgeFadeColor.opacity(0)],
            startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 18)
          .allowsHitTesting(false)
        }
      }
      .overlay(alignment: .trailing) {
        if metrics.overflowsViewport, scrollEdges.canScrollTrailing {
          LinearGradient(
            colors: [palette.edgeFadeColor.opacity(0), palette.edgeFadeColor.opacity(0.92)],
            startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 22)
          .allowsHitTesting(false)
        }
      }
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    .background(palette.cardBackground)
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .stroke(theme.borderColor, lineWidth: 0.75)
    )
    .shadow(color: theme.appearance.shadow.color.opacity(0.22), radius: 6, y: 2)
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { newWidth in
      if newWidth > 1, abs(newWidth - measuredWidth) > 1 {
        measuredWidth = newWidth
      }
    }
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.snappy(duration: 0.2)) {
        isCopied = false
      }
    }
    .sheet(isPresented: $showFullScreen) {
      FullScreenTableView(table: table)
    }
  }

  private func utilityBar(palette: MarkdownTablePalette) -> some View {
    HStack(spacing: 6) {
      Label(dimensionsLabel, systemImage: "tablecells")
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineLimit(1)

      Spacer(minLength: 8)

      Button("Open Full Screen", systemImage: "arrow.up.left.and.arrow.down.right") {
        showFullScreen = true
      }
      .labelStyle(.iconOnly)
      .frame(width: 36, height: 34)
      .contentShape(Rectangle())
      .disabled(!isComplete)
      .opacity(isComplete ? 1 : 0.35)

      Menu {
        Button("Copy as Markdown", systemImage: "doc.plaintext") {
          copyTable(table.markdownText)
        }
        Button("Copy for Spreadsheets", systemImage: "tablecells") {
          copyTable(table.tsvText)
        }
      } label: {
        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(isCopied ? theme.accentColor : theme.secondaryForegroundColor)
          .frame(width: 36, height: 34)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("Copy Table")
    }
    .font(.system(size: 12.5, weight: .semibold))
    .foregroundStyle(theme.secondaryForegroundColor)
    .buttonStyle(.plain)
    .padding(.leading, 12)
    .padding(.trailing, 4)
    .frame(minHeight: 36)
    .background(palette.utilityBarBackground)
  }

  private func copyTable(_ payload: String) {
    UIPasteboard.general.string = payload
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    withAnimation(.snappy(duration: 0.2)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

private struct MarkdownTableGrid: View {
  let table: ParsedMarkdownTable
  let columnWidths: [CGFloat]
  let totalWidth: CGFloat
  let fontSize: CGFloat
  let palette: MarkdownTablePalette
  var allowLaTeX = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  private func cellOffsets() -> (headers: [(start: Int, count: Int)], rows: [[(start: Int, count: Int)]]) {
    guard !findQuery.isEmpty else {
      let emptyHeaders = Array(repeating: (0, 0), count: columnWidths.count)
      let emptyRows = table.rows.map { _ in Array(repeating: (0, 0), count: columnWidths.count) }
      return (emptyHeaders, emptyRows)
    }
    var running = 0
    var headerOffsets: [(start: Int, count: Int)] = []
    headerOffsets.reserveCapacity(columnWidths.count)
    for colIndex in 0..<columnWidths.count {
      let text = colIndex < table.headers.count ? table.headers[colIndex] : ""
      let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: text)
      let count = ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
      headerOffsets.append((running, count))
      running += count
    }
    var rowOffsets: [[(start: Int, count: Int)]] = []
    rowOffsets.reserveCapacity(table.rows.count)
    for row in table.rows {
      var cols: [(start: Int, count: Int)] = []
      cols.reserveCapacity(columnWidths.count)
      for colIndex in 0..<columnWidths.count {
        let text = colIndex < row.count ? row[colIndex] : ""
        let plain = ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: text)
        let count = ChatInChatFindSupport.matchCount(in: plain, query: findQuery)
        cols.append((running, count))
        running += count
      }
      rowOffsets.append(cols)
    }
    return (headerOffsets, rowOffsets)
  }

  private func localOccurrence(start: Int, count: Int) -> Int? {
    guard let activeFindOccurrence, count > 0 else { return nil }
    let local = activeFindOccurrence - start
    return (local >= 0 && local < count) ? local : nil
  }

  var body: some View {
    let offsets = cellOffsets()
    VStack(alignment: .leading, spacing: 0) {
      rowView(
        cells: table.headers,
        offsets: offsets.headers,
        isHeader: true,
        background: palette.headerRowBackground
      )

      if !table.rows.isEmpty {
        Rectangle()
          .fill(palette.headerDivider)
          .frame(height: 1)

        ForEach(Array(table.rows.enumerated()), id: \.offset) { rowIndex, row in
          rowView(
            cells: row,
            offsets: offsets.rows[rowIndex],
            isHeader: false,
            background: rowIndex.isMultiple(of: 2)
              ? palette.evenRowBackground
              : palette.oddRowBackground
          )

          if rowIndex < table.rows.count - 1 {
            Rectangle()
              .fill(palette.rowDivider)
              .frame(height: 0.5)
          }
        }
      }
    }
    .frame(width: totalWidth, alignment: .leading)
    .overlay {
      if columnWidths.count > 1 {
        HStack(spacing: 0) {
          ForEach(Array(columnWidths.dropLast().enumerated()), id: \.offset) { _, width in
            Color.clear.frame(width: max(0, width - 0.5))
            Rectangle()
              .fill(palette.columnDivider)
              .frame(width: 0.5)
          }
          Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
      }
    }
  }

  private func rowView(
    cells: [String],
    offsets: [(start: Int, count: Int)],
    isHeader: Bool,
    background: Color
  ) -> some View {
    HStack(alignment: .top, spacing: 0) {
      ForEach(Array(columnWidths.enumerated()), id: \.offset) { colIndex, columnWidth in
        let cellText = colIndex < cells.count ? cells[colIndex] : ""
        let alignment = colIndex < table.alignments.count ? table.alignments[colIndex] : .leading
        let cellOffset = colIndex < offsets.count ? offsets[colIndex] : (start: 0, count: 0)

        MarkdownTableCellView(
          text: cellText,
          alignment: alignment,
          isHeader: isHeader,
          fontSize: isHeader ? max(11.5, fontSize * 0.96) : fontSize,
          columnWidth: columnWidth,
          codeChipBackground: palette.codeChipBackground,
          allowLaTeX: allowLaTeX,
          findQuery: findQuery,
          activeFindOccurrence: localOccurrence(start: cellOffset.start, count: cellOffset.count)
        )
      }
    }
    .background(background)
  }
}

private struct MarkdownTableCellView: View {
  let text: String
  let alignment: MarkdownTableAlignment
  let isHeader: Bool
  let fontSize: CGFloat
  let columnWidth: CGFloat
  let codeChipBackground: Color
  var allowLaTeX = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme

  private var textAlignment: TextAlignment {
    switch alignment {
    case .leading: .leading
    case .center: .center
    case .trailing: .trailing
    }
  }

  private var frameAlignment: Alignment {
    switch alignment {
    case .leading: .topLeading
    case .center: .top
    case .trailing: .topTrailing
    }
  }

  var body: some View {
    cellContent
      .multilineTextAlignment(textAlignment)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: frameAlignment)
      .padding(.horizontal, MarkdownTableLayout.cellHorizontalPadding)
      .padding(.vertical, MarkdownTableLayout.cellVerticalPadding)
      .frame(width: columnWidth, alignment: frameAlignment)
  }

  @ViewBuilder
  private var cellContent: some View {
    let hasFindMatch = !findQuery.isEmpty
      && ChatInChatFindSupport.containsMatch(
        in: ChatInChatFindSupport.visiblePlainText(fromInlineMarkdown: text),
        query: findQuery
      )

    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      Text(" ")
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .accessibilityHidden(true)
    } else if hasFindMatch {
      let sanitized = ChatInChatFindSupport.stripMarkdownImages(text)
      let base = MarkdownTableCellFormatter.attributedString(
        for: sanitized,
        fontSize: fontSize,
        isHeader: isHeader,
        accentColor: theme.accentColor,
        codeChipBackground: codeChipBackground
      ) ?? AttributedString(sanitized)
      let highlighted = ChatInChatFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
        activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
        activeOccurrence: activeFindOccurrence
      )
      CitationPillRichText(attributed: highlighted, fontSize: fontSize)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(theme.primaryForegroundColor)
        .lineSpacing(2)
        .textSelection(.enabled)
        .tint(theme.accentColor)
        .chatInChatFindScrollTarget(
          isActive: activeFindOccurrence != nil,
          scrollHorizontally: true
        )
    } else if text.contains("![") {
      Markdown(text)
        .markdownImageProvider(MarkdownResponseImageProvider())
        .markdownTheme(
          MarkdownUI.Theme.basic
            .text {
              ForegroundColor(theme.primaryForegroundColor)
              FontSize(fontSize)
              if isHeader {
                FontWeight(.semibold)
              }
            }
            .link {
              ForegroundColor(theme.accentColor)
            }
        )
        .textSelection(.enabled)
        .tint(theme.accentColor)
    } else if allowLaTeX, AnswerContentParser.shouldRenderCellAsInlineMath(text) {
      LaTeX(text)
        .parsingMode(.onlyEquations)
        .blockMode(.blockViews)
        .processEscapes()
        .renderingStyle(.redactedOriginal)
        .renderingAnimation(.easeOut(duration: 0.18))
        .errorMode(.original)
        .imageRenderingMode(.template)
        .imageAccessibility(.sre)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .foregroundStyle(theme.primaryForegroundColor)
        .textSelection(.enabled)
        .id(LaTeXRenderIdentity(text: text, fontSize: fontSize))
    } else if let attributed = MarkdownTableCellFormatter.attributedString(
      for: text,
      fontSize: fontSize,
      isHeader: isHeader,
      accentColor: theme.accentColor,
      codeChipBackground: codeChipBackground
    ) {
      CitationPillRichText(attributed: attributed, fontSize: fontSize)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(theme.primaryForegroundColor)
        .lineSpacing(2)
        .textSelection(.enabled)
        .tint(theme.accentColor)
    } else {
      Text(text)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(theme.primaryForegroundColor)
        .lineSpacing(2)
        .textSelection(.enabled)
    }
  }
}

private enum MarkdownTableCellFormatter {
  private static func needsRichFormatting(_ text: String) -> Bool {
    text.contains("*")
      || text.contains("_")
      || text.contains("`")
      || text.contains("~")
      || text.contains("[")
      || text.contains("<")
      || text.contains("\\")
      || text.contains("http://")
      || text.contains("https://")
  }

  static func attributedString(
    for text: String,
    fontSize: CGFloat,
    isHeader: Bool,
    accentColor: Color,
    codeChipBackground: Color
  ) -> AttributedString? {
    guard needsRichFormatting(text) else { return nil }

    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    var attributed = (try? AttributedString(markdown: text, options: options))
      ?? AttributedString(text)

    let runs = Array(attributed.runs)
    for run in runs {
      let range = run.range
      if let intent = run.inlinePresentationIntent, intent.contains(.code) {
        let isBold = isHeader || intent.contains(.stronglyEmphasized)
        attributed[range].swiftUI.font = .system(
          size: max(11, fontSize * 0.88),
          weight: isBold ? .semibold : .regular,
          design: .monospaced
        )
        attributed[range].swiftUI.backgroundColor = codeChipBackground
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = accentColor
      }
    }

    if text.contains("http://") || text.contains("https://"),
      let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    {
      let plain = String(attributed.characters)
      let fullRange = NSRange(plain.startIndex..<plain.endIndex, in: plain)
      for match in detector.matches(in: plain, range: fullRange) {
        guard let url = match.url,
          AnswerContentParser.isValidBrowsableURL(url),
          let stringRange = Range(match.range, in: plain)
        else { continue }

        let startOffset = plain.distance(from: plain.startIndex, to: stringRange.lowerBound)
        let endOffset = plain.distance(from: plain.startIndex, to: stringRange.upperBound)
        guard endOffset > startOffset else { continue }
        let lower = attributed.characters.index(attributed.startIndex, offsetBy: startOffset)
        let upper = attributed.characters.index(attributed.startIndex, offsetBy: endOffset)

        let targetRange = lower..<upper
        let hasLinkOrCode = attributed[targetRange].runs.contains { run in
          run.link != nil || (run.inlinePresentationIntent?.contains(.code) ?? false)
        }
        guard !hasLinkOrCode else { continue }
        attributed[targetRange].link = url
        attributed[targetRange].swiftUI.foregroundColor = accentColor
      }
    }

    return attributed
  }
}

private struct FullScreenTableView: View {
  let table: ParsedMarkdownTable

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var sheetWidth: CGFloat = 390
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0
  @State private var browserDestination: BrowserDestination?

  private var cellFontSize: CGFloat {
    max(12, bodyFontSize * 0.9)
  }

  var body: some View {
    let palette = MarkdownTablePalette(theme: theme, colorScheme: colorScheme)
    let metrics = MarkdownTableLayout.compute(
      for: table,
      availableWidth: max(320, sheetWidth - 32),
      fontSize: cellFontSize,
      fillsWidth: true,
      maxColumnWidthOverride: 320
    )

    NavigationStack {
      ScrollView([.horizontal, .vertical]) {
        MarkdownTableGrid(
          table: table,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette
        )
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(theme.borderColor, lineWidth: 0.75)
        )
        .padding(16)
      }
      .background(theme.backgroundColor.ignoresSafeArea())
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width
      } action: { newWidth in
        if newWidth > 1, abs(newWidth - sheetWidth) > 1 {
          sheetWidth = newWidth
        }
      }
      .navigationTitle(
        table.rows.isEmpty ? "Table" : "Table (\(table.columnCount) × \(table.rows.count))"
      )
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItemGroup(placement: .topBarTrailing) {
          ShareLink(item: table.markdownText) {
            Image(systemName: "square.and.arrow.up")
          }
          Menu {
            Button("Copy as Markdown", systemImage: "doc.plaintext") {
              copyTable(table.markdownText)
            }
            Button("Copy for Spreadsheets", systemImage: "tablecells") {
              copyTable(table.tsvText)
            }
          } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
          }
          .accessibilityLabel("Copy Table")

          Button("Done") { dismiss() }
        }
      }
      .environment(
        \.openURL,
        OpenURLAction { url in
          guard AnswerContentParser.isValidBrowsableURL(url) else {
            return .systemAction
          }
          browserDestination = BrowserDestination(url: url)
          return .handled
        }
      )
      .sheet(item: $browserDestination) { destination in
        InAppBrowserView(url: destination.url)
          .ignoresSafeArea()
      }
      .task(id: copyFeedbackRevision) {
        guard copyFeedbackRevision > 0 else { return }
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        withAnimation(.snappy(duration: 0.2)) {
          isCopied = false
        }
      }
    }
  }

  private func copyTable(_ payload: String) {
    UIPasteboard.general.string = payload
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    withAnimation(.snappy(duration: 0.2)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

nonisolated enum MarkdownImageSupport {
  static let maxByteCount = 20 * 1_024 * 1_024

  private struct RawByteCache: @unchecked Sendable {
    let storage: NSCache<NSString, NSData> = {
      let cache = NSCache<NSString, NSData>()
      cache.countLimit = 48
      cache.totalCostLimit = 24 * 1_024 * 1_024
      return cache
    }()
  }

  private static let rawByteCache = RawByteCache()

  static func isSupportedURL(_ url: URL) -> Bool {
    if AnswerContentParser.isValidBrowsableURL(url) { return true }
    return url.absoluteString.lowercased().hasPrefix("data:image/")
  }

  static func cacheKey(for url: URL) -> String {
    let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
      .prefix(16)
      .map { String(format: "%02x", $0) }
      .joined()
    return "mdimg::\(digest)"
  }

  static func cachedRawBytes(for key: String) -> Data? {
    rawByteCache.storage.object(forKey: key as NSString) as Data?
  }

  static func dataURIMetadata(for url: URL) -> (filename: String, mimeType: String)? {
    let raw = url.absoluteString
    guard raw.lowercased().hasPrefix("data:image/"),
      let semicolon = raw.firstIndex(of: ";")
    else { return nil }
    let mimeType = String(raw[raw.index(raw.startIndex, offsetBy: 5)..<semicolon]).lowercased()
    let subtype = mimeType.split(separator: "/").last.map(String.init) ?? "png"
    let fileExtension = subtype == "jpeg" ? "jpg" : subtype
    return ("image.\(fileExtension)", mimeType)
  }

  static func decodeDataURI(_ url: URL) -> (data: Data, filename: String, mimeType: String)? {
    let raw = url.absoluteString
    guard let meta = dataURIMetadata(for: url),
      let semicolon = raw.firstIndex(of: ";")
    else { return nil }
    let payload = raw[raw.index(after: semicolon)...]
    guard payload.lowercased().hasPrefix("base64,") else { return nil }
    let encoded = String(payload.dropFirst("base64,".count))
    guard !encoded.isEmpty, encoded.count <= (maxByteCount * 4) / 3 + 4 else { return nil }
    guard let data = Data(base64Encoded: encoded), !data.isEmpty, data.count <= maxByteCount else {
      return nil
    }
    return (data, meta.filename, meta.mimeType)
  }

  static func metadata(for url: URL) -> (filename: String, mimeType: String) {
    if let dataMeta = dataURIMetadata(for: url) {
      return dataMeta
    }
    let filename = ResponseImageScanner.suggestedFilename(for: .url(url), fallbackIndex: 1)
    let ext = (filename as NSString).pathExtension
    let mimeType = UTType(filenameExtension: ext)?.preferredMIMEType ?? "image/jpeg"
    return (filename, mimeType)
  }

  static func loadBytes(for url: URL) async -> (data: Data, filename: String, mimeType: String)? {
    guard isSupportedURL(url) else { return nil }
    let key = cacheKey(for: url)
    if let cached = cachedRawBytes(for: key) {
      let meta = metadata(for: url)
      return (cached, meta.filename, meta.mimeType)
    }

    if url.absoluteString.lowercased().hasPrefix("data:image/") {
      let decoded = await Task.detached(priority: .utility) {
        decodeDataURI(url)
      }.value
      guard let decoded else { return nil }
      rawByteCache.storage.setObject(
        decoded.data as NSData,
        forKey: key as NSString,
        cost: decoded.data.count
      )
      return decoded
    }

    guard AnswerContentParser.isValidBrowsableURL(url) else { return nil }
    var request = URLRequest(url: url)
    request.timeoutInterval = 15
    guard let (data, response) = try? await URLSession.shared.data(for: request),
      let http = response as? HTTPURLResponse,
      (200..<300).contains(http.statusCode),
      !data.isEmpty,
      data.count <= maxByteCount
    else { return nil }

    rawByteCache.storage.setObject(data as NSData, forKey: key as NSString, cost: data.count)
    let meta = metadata(for: url)
    return (data, meta.filename, meta.mimeType)
  }
}

private nonisolated struct MarkdownResponseImageProvider: ImageProvider {
  func makeImage(url: URL?) -> some View {
    MarkdownResponseImageView(url: url)
  }
}

private struct MarkdownResponseImageView: View {
  let url: URL?

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.displayScale) private var displayScale
  @State private var image: UIImage?
  @State private var isFailed = false
  @State private var isOpeningPreview = false
  @State private var preview: ChatAttachmentImagePreview?
  @State private var previewTempDirectory: URL?

  nonisolated init(url: URL?) {
    self.url = url
  }

  private var displayPixelSize: CGFloat {
    min(1_200, max(360, 360 * displayScale))
  }

  var body: some View {
    let cacheKey = url.map(MarkdownImageSupport.cacheKey(for:))
    let resolvedImage = image ?? cacheKey.flatMap {
      AttachmentThumbnailLoader.cachedImage(cacheKey: $0, maxPixelSize: displayPixelSize)
    }

    Group {
      if let resolvedImage {
        Button {
          openFullScreen(fallbackImage: resolvedImage)
        } label: {
          Image(uiImage: resolvedImage)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 360, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Image")
        .accessibilityHint("Double tap to view full screen")
      } else if isFailed || url == nil {
        HStack(spacing: 8) {
          Image(systemName: "photo.badge.exclamationmark")
          Text("Image unavailable")
            .font(.caption.weight(.medium))
        }
        .foregroundStyle(theme.secondaryForegroundColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
          theme.surfaceColor,
          in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75)
        )
      } else {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(theme.surfaceColor)
          .frame(maxWidth: .infinity)
          .frame(height: 180)
          .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
              .stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75)
          )
          .overlay {
            Image(systemName: "photo")
              .font(.system(size: 24, weight: .medium))
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.32))
          }
      }
    }
    .task(id: url) {
      await loadImage()
    }
    .sheet(item: $preview, onDismiss: {
      cleanupTempDirectory()
    }) { item in
      LibraryImageViewerView(
        entry: item.entry,
        image: item.image,
        shareFileURL: item.shareFileURL,
        onSaveToPhotos: {
          try await LibraryPhotoWriter.save(item.image)
        }
      )
    }
  }

  private func loadImage() async {
    guard let url, MarkdownImageSupport.isSupportedURL(url) else {
      isFailed = true
      return
    }
    let key = MarkdownImageSupport.cacheKey(for: url)
    let pixelSize = displayPixelSize
    if AttachmentThumbnailLoader.cachedImage(cacheKey: key, maxPixelSize: pixelSize) != nil {
      if isFailed { isFailed = false }
      return
    }
    image = nil
    isFailed = false
    guard let loaded = await MarkdownImageSupport.loadBytes(for: url) else {
      if !Task.isCancelled { isFailed = true }
      return
    }
    guard !Task.isCancelled else { return }
    let decoded = await AttachmentThumbnailLoader.decodeImage(
      from: loaded.data,
      cacheKey: key,
      maxPixelSize: pixelSize,
      alreadyDownsampled: false
    )
    guard !Task.isCancelled else { return }
    if let decoded {
      image = decoded
    } else {
      isFailed = true
    }
  }

  private func openFullScreen(fallbackImage: UIImage) {
    guard !isOpeningPreview, let url else { return }
    isOpeningPreview = true
    let key = MarkdownImageSupport.cacheKey(for: url)
    Task { @MainActor in
      defer { isOpeningPreview = false }
      let loaded = await MarkdownImageSupport.loadBytes(for: url)
      let fallbackMeta = MarkdownImageSupport.metadata(for: url)
      let filename = loaded?.filename ?? fallbackMeta.filename
      let mimeType = loaded?.mimeType ?? fallbackMeta.mimeType
      let rawData = loaded?.data
      let prepared = await Task.detached(priority: .userInitiated) {
        () -> (image: UIImage, shareData: Data?, materialized: LibraryTempFileSupport.MaterializedFile?) in
        let fullImage = rawData.flatMap(UIImage.init(data:)) ?? fallbackImage
        let shareData = rawData ?? fullImage.pngData()
        let materialized = shareData.flatMap { data in
          try? LibraryTempFileSupport.materializeTempFile(
            directoryPrefix: "byok-md-preview",
            filename: filename,
            data: data
          )
        }
        return (fullImage, shareData, materialized)
      }.value

      cleanupTempDirectory()
      previewTempDirectory = prepared.materialized?.directory
      let entry = LibraryEntry(
        id: LibraryEntryID(rawValue: key),
        filename: filename,
        kind: .image,
        mimeType: mimeType,
        byteCount: prepared.shareData?.count ?? 0,
        source: .manual
      )
      preview = ChatAttachmentImagePreview(
        entry: entry,
        image: prepared.image,
        shareFileURL: prepared.materialized?.fileURL,
        tempDirectory: prepared.materialized?.directory
      )
    }
  }

  private func cleanupTempDirectory() {
    if let directory = previewTempDirectory {
      previewTempDirectory = nil
      LibraryTempFileSupport.cleanupDirectory(directory)
    }
  }
}
