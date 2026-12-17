import AppKit
import BeautifulMermaid
import CoreGraphics
import CryptoKit
import Foundation
import Highlighter
import ImageIO
import LaTeXSwiftUI
import MacAppFoundation
import MarkdownUI
import Observation
import os
import SwiftUI
import UniformTypeIdentifiers

struct MacMarkdownMessageContent: View {
  let text: String
  var isStreaming = false
  /// Base body font size. Code/theme styles derive from it; defaults to the
  /// standard answer size.
  var textSize: CGFloat = 15
  /// Renders body and inline code in the theme's muted foreground (used for
  /// secondary reasoning traces so they stay visually subordinate to answers).
  var muted = false
  /// Optional in-conversation find query and active match index for highlighting.
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @State private var completedAnswer: MacPreparedAnswer?
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var appTheme
  @Environment(\.macPreparedAnswers) private var preparedAnswers
  @Environment(\.macTranscriptIsActive) private var isTranscriptActive
  @Environment(\.macTranscriptContentWidth) private var transcriptContentWidth

  private var textCacheKey: MacAnswerCacheKey {
    MacAnswerCacheKey(source: text)
  }

  private var preparedAnswer: MacPreparedAnswer? {
    let key = textCacheKey
    if let completedAnswer, completedAnswer.cacheKey == key { return completedAnswer }
    return preparedAnswers[key] ?? MacAnswerContentParseCache.shared.cachedAnswer(forKey: key)
  }

  private struct RenderRequest: Equatable {
    let cacheKey: MacAnswerCacheKey
    let isStreaming: Bool
    let isActive: Bool
  }

  private static let renderSignpostLog = OSLog(
    subsystem: "pro.byok.BYOKchat",
    category: "MacStreamingRenderer"
  )

  var body: some View {
    let cacheKey = textCacheKey
    Group {
      if isStreaming {
        renderedBlocks(parsedStreamingBlocks())
      } else if let preparedAnswer {
        renderedBlocks(preparedAnswer.blocks)
      } else {
        // Keep initial row materialization cheap. Completed structural parsing
        // happens asynchronously on MacAnswerContentParseCache, never here.
        Text(text)
          .font(.system(size: textSize))
          .foregroundStyle(muted ? appTheme.textMuted : appTheme.textPrimary)
          .lineSpacing(textSize * 0.42)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard MacAnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        NSWorkspace.shared.open(url)
        return .handled
      }
    )
    .task(id: RenderRequest(cacheKey: cacheKey, isStreaming: isStreaming, isActive: isTranscriptActive)) {
      guard !isStreaming, isTranscriptActive else { return }
      if let preparedAnswer {
        completedAnswer = preparedAnswer
        return
      }
      let source = text
      do {
        let prepared = try await MacAnswerContentParseCache.shared.answer(for: source)
        guard !Task.isCancelled, cacheKey == textCacheKey else { return }
        completedAnswer = prepared
      } catch {
        // A recycled or inactive row no longer needs this preparation.
      }
    }
  }

  private func blockOccurrenceOffsets(
    for blocks: [MacAnswerContentBlock]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: blocks.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(blocks.count)
    var running = 0
    for block in blocks {
      let count = MacTranscriptFindSupport.matchCount(in: block, query: findQuery)
      result.append((running, count))
      running += count
    }
    return result
  }

  private func segmentOccurrenceOffsets(
    for segments: [MacPreparedAnswer.MarkdownSegment]
  ) -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: segments.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(segments.count)
    var running = 0
    for segment in segments {
      let count = MacTranscriptFindSupport.matchCount(
        inMarkdownSegment: segment.text,
        useLaTeX: segment.useLaTeX,
        query: findQuery
      )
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
  private func renderedBlocks(_ blocks: [MacAnswerContentBlock]) -> some View {
    let offsets = blockOccurrenceOffsets(for: blocks)
    VStack(alignment: .leading, spacing: 20) {
      ForEach(Array(blocks.enumerated()), id: \.offset) { offset, block in
        let localActive = localOccurrence(
          globalActive: activeFindOccurrence,
          startOffset: offsets[offset].start,
          count: offsets[offset].count
        )
        blockView(
          block,
          isTrailingBlock: offset == blocks.count - 1,
          localActiveOccurrence: localActive
        )
      }
    }
  }

  private func parsedStreamingBlocks() -> [MacAnswerContentBlock] {
    os_signpost(.event, log: Self.renderSignpostLog, name: "Stream Presentation")
    os_signpost(.begin, log: Self.renderSignpostLog, name: "Stream Parse")
    defer {
      os_signpost(.end, log: Self.renderSignpostLog, name: "Stream Parse")
    }
    return MacAnswerContentParser.parse(text)
  }

  @ViewBuilder
  private func blockView(
    _ block: MacAnswerContentBlock,
    isTrailingBlock: Bool,
    localActiveOccurrence: Int?
  ) -> some View {
    switch block {
    case .markdown(let source):
      let markdown = isStreaming ? stabilizedStreamingMarkdown(source) : source
      let segments = resolvedSegments(for: markdown)
      if segments.count == 1, let only = segments.first {
        markdownSegmentView(only, localActiveOccurrence: localActiveOccurrence)
      } else {
        let segOffsets = segmentOccurrenceOffsets(for: segments)
        VStack(alignment: .leading, spacing: 16) {
          ForEach(Array(segments.enumerated()), id: \.offset) { offset, segment in
            let segLocalActive = localOccurrence(
              globalActive: localActiveOccurrence,
              startOffset: segOffsets[offset].start,
              count: segOffsets[offset].count
            )
            markdownSegmentView(segment, localActiveOccurrence: segLocalActive)
          }
        }
      }

    case .code(let language, let content, let isComplete):
      let blockComplete = isComplete || !isStreaming
      if MacAnswerContentParser.isMermaidLanguage(language) {
        MacMermaidAnswerView(source: content, isComplete: blockComplete)
      } else {
        MacHighlightedCodeBlock(
          language: language,
          content: content,
          isStreaming: isStreaming && !isComplete,
          textSize: textSize,
          findQuery: findQuery,
          activeFindOccurrence: localActiveOccurrence
        )
      }

    case .math(let expression, let isComplete):
      if isComplete || !isStreaming {
        MacMathAnswerView(expression: expression)
      } else {
        HStack(spacing: 8) {
          ProgressView()
            .controlSize(.mini)
          Text("Rendering equation…")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
      }

    case .table(let table):
      MacMarkdownTableView(
        table: table,
        textSize: textSize,
        isComplete: !(isStreaming && isTrailingBlock),
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .callout(let kind, let body):
      MacCalloutAnswerView(
        kind: kind,
        bodyText: body,
        textSize: textSize,
        muted: muted,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .details(let summary, let body, let isComplete):
      MacDetailsAnswerView(
        summary: summary,
        bodyText: body,
        isComplete: isComplete || !isStreaming,
        textSize: textSize,
        muted: muted,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )

    case .footnotes(let footnotes):
      MacFootnotesAnswerView(
        footnotes: footnotes,
        textSize: textSize,
        muted: muted,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )
    }
  }

  private func resolvedSegments(for markdown: String) -> [MacPreparedAnswer.MarkdownSegment] {
    if !isStreaming, let cached = preparedAnswer?.markdownSegments[markdown] {
      return cached
    }
    return MacAnswerContentParser.splitMarkdownForInlineMath(markdown).map { segment in
      if segment.useLaTeX {
        return MacPreparedAnswer.MarkdownSegment(
          text: segment.text,
          useLaTeX: true,
          markdownContent: nil,
          columnAlignments: []
        )
      }
      return MacPreparedAnswer.MarkdownSegment(
        text: segment.text,
        useLaTeX: false,
        markdownContent: preparedAnswer?.markdown[segment.text],
        columnAlignments: MacMarkdownTableAlignment.columnAlignments(in: segment.text) ?? []
      )
    }
  }

  @ViewBuilder
  private func markdownSegmentView(
    _ segment: MacPreparedAnswer.MarkdownSegment,
    localActiveOccurrence: Int?
  ) -> some View {
    if segment.useLaTeX {
      let widthBucket = transcriptContentWidth > 1 ? Int((transcriptContentWidth / 8).rounded()) : 0
      let heightKey = MacTranscriptBlockHeightCache.Key.inlineMath(
        text: segment.text,
        fontSizeTenths: Int((textSize * 10).rounded()),
        widthBucket: widthBucket
      )
      let cachedHeight: CGFloat? =
        (!isStreaming && widthBucket > 0)
        ? MacTranscriptBlockHeightCache.shared.height(for: heightKey)
        : nil

      LaTeX(segment.text)
        .font(NSFont.systemFont(ofSize: textSize))
        .parsingMode(.onlyEquations)
        .blockMode(.blockText)
        .processEscapes()
        .renderingStyle(.redactedOriginal)
        .errorMode(.original)
        .imageRenderingMode(.template)
        .lineSpacing(textSize * 0.42)
        .foregroundStyle(muted ? appTheme.textMuted : appTheme.textPrimary)
        .tint(appTheme.accent)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { proxy in
          proxy.size.height
        } action: { newHeight in
          guard !isStreaming, widthBucket > 0, newHeight > 1 else { return }
          MacTranscriptBlockHeightCache.shared.record(newHeight, for: heightKey)
        }
        .frame(minHeight: cachedHeight, alignment: .topLeading)
    } else if !isStreaming, MacSelectableMarkdownBuilder.canRenderNatively(segment.text) {
      MacSelectableMarkdownTextView(
        source: segment.text,
        textSize: textSize,
        muted: muted,
        findQuery: findQuery,
        activeFindOccurrence: localActiveOccurrence
      )
      .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      Markdown(segment.markdownContent ?? MarkdownContent(segment.text))
        .markdownImageProvider(MacMarkdownResponseImageProvider())
        .markdownTheme(
          Self.chatTheme(
            textSize: textSize,
            muted: muted,
            isDark: colorScheme == .dark,
            textPrimary: appTheme.textPrimary,
            textMuted: appTheme.textMuted,
            accent: appTheme.accent,
            codeSurface: appTheme.codeSurface,
            separator: appTheme.separator,
            columnAlignments: segment.columnAlignments
          )
        )
        .textSelection(.enabled)
        .tint(appTheme.accent)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  /// Keep an unfinished inline math tail from appearing as raw `$...` or
  /// `\(...` while a response is still streaming. The preceding Markdown is
  /// still rendered normally and the hidden tail is replaced by one ellipsis.
  private func stabilizedStreamingMarkdown(_ source: String) -> String {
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

  private static func textAlignment(for alignment: MacTableColumnAlignment) -> TextAlignment {
    switch alignment {
    case .leading: .leading
    case .center: .center
    case .trailing: .trailing
    }
  }

  private static func horizontalAlignment(for alignment: MacTableColumnAlignment) -> HorizontalAlignment {
    switch alignment {
    case .leading: .leading
    case .center: .center
    case .trailing: .trailing
    }
  }

  private struct ChatThemeKey: Hashable {
    let textSize: CGFloat
    let muted: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
    let columnAlignments: [MacTableColumnAlignment]
  }

  @MainActor
  private static var cachedThemes: [ChatThemeKey: MarkdownUI.Theme] = [:]

  @MainActor
  private static func chatTheme(
    textSize: CGFloat,
    muted: Bool = false,
    isDark: Bool,
    textPrimary: Color,
    textMuted: Color,
    accent: Color,
    codeSurface: Color,
    separator: Color,
    columnAlignments: [MacTableColumnAlignment] = []
  ) -> MarkdownUI.Theme {
    let themeID = MacThemeFoundation.store.effectiveThemeID(
      hasPro: MacPurchaseStore.manager.hasPro
    )
    let key = ChatThemeKey(
      textSize: textSize,
      muted: muted,
      isDark: isDark,
      themeID: themeID,
      columnAlignments: columnAlignments
    )
    if let existing = cachedThemes[key] {
      return existing
    }
    let theme = buildChatTheme(
      textSize: textSize,
      muted: muted,
      isDark: isDark,
      textPrimary: textPrimary,
      textMuted: textMuted,
      accent: accent,
      codeSurface: codeSurface,
      separator: separator,
      columnAlignments: columnAlignments
    )
    if cachedThemes.count >= 24 {
      cachedThemes.removeAll(keepingCapacity: true)
    }
    cachedThemes[key] = theme
    return theme
  }

  @MainActor
  private static func buildChatTheme(
    textSize: CGFloat,
    muted: Bool = false,
    isDark: Bool,
    textPrimary: Color,
    textMuted: Color,
    accent: Color,
    codeSurface: Color,
    separator: Color,
    columnAlignments: [MacTableColumnAlignment] = []
  ) -> MarkdownUI.Theme {
    let foreground = muted ? textMuted : textPrimary
    return MarkdownUI.Theme.basic
      .text {
        ForegroundColor(foreground)
        FontSize(textSize)
      }
      .code {
        FontFamilyVariant(.monospaced)
        FontSize(.em(0.86))
        ForegroundColor(foreground)
        BackgroundColor(textPrimary.opacity(isDark ? 0.09 : 0.055))
      }
      .strong {
        FontWeight(.semibold)
      }
      .link {
        ForegroundColor(accent)
      }
      .heading1 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.70), bottom: .em(0.63))
          .markdownTextStyle {
            FontWeight(.bold)
            FontSize(.em(1.52))
            ForegroundColor(foreground)
          }
      }
      .heading2 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.55), bottom: .em(0.58))
          .markdownTextStyle {
            FontWeight(.bold)
            FontSize(.em(1.32))
            ForegroundColor(foreground)
          }
      }
      .heading3 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.38), bottom: .em(0.54))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(1.18))
            ForegroundColor(foreground)
          }
      }
      .heading4 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.15), bottom: .em(0.46))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(1.05))
            ForegroundColor(foreground)
          }
      }
      .heading5 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.05), bottom: .em(0.40))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(0.95))
            ForegroundColor(textMuted)
          }
      }
      .heading6 { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.20))
          .markdownMargin(top: .em(1.00), bottom: .em(0.38))
          .markdownTextStyle {
            FontWeight(.semibold)
            FontSize(.em(0.88))
            ForegroundColor(muted ? textMuted : accent)
          }
      }
      .paragraph { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.42))
          .markdownMargin(top: .zero, bottom: .em(1.00))
      }
      .blockquote { configuration in
        HStack(spacing: 0) {
          RoundedRectangle(cornerRadius: 1.25, style: .continuous)
            .fill(textMuted.opacity(isDark ? 0.50 : 0.42))
            .frame(width: 2.5)
            .padding(.vertical, 2)
          configuration.label
            .markdownTextStyle { ForegroundColor(textMuted) }
            .relativeLineSpacing(.em(0.42))
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .padding(.vertical, 2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .markdownMargin(top: .em(0.35), bottom: .em(1.00))
      }
      .listItem { configuration in
        configuration.label
          .fixedSize(horizontal: false, vertical: true)
          .relativeLineSpacing(.em(0.40))
          .markdownMargin(top: .em(0.12), bottom: .em(0.58))
      }
      .bulletedListMarker { configuration in
        let level = max(0, configuration.listLevel - 1)
        let bullet = MacSelectableMarkdownBuilder.unorderedBulletMarker(forIndentLevel: level)
        let bulletSize = MacSelectableMarkdownBuilder.bulletFontSize(for: textSize, indentLevel: level)
        let bulletWeight = MacSelectableMarkdownBuilder.bulletSwiftUIWeight(forIndentLevel: level)
        let baseColor = muted ? textMuted : textPrimary
        let opacity = MacSelectableMarkdownBuilder.bulletOpacity(forIndentLevel: level, muted: muted)
        let baseline = MacSelectableMarkdownBuilder.bulletBaselineOffset(for: textSize, indentLevel: level)
        Text(bullet)
          .font(.system(size: bulletSize, weight: bulletWeight))
          .baselineOffset(baseline)
          .foregroundStyle(baseColor.opacity(opacity))
          .relativeFrame(minWidth: .em(1.5), alignment: .trailing)
      }
      .numberedListMarker { configuration in
        Text("\(configuration.itemNumber).")
          .font(.system(size: textSize, weight: .medium).monospacedDigit())
          .foregroundStyle((muted ? textMuted : textPrimary).opacity(muted ? 0.78 : 0.56))
          .relativeFrame(minWidth: .em(1.6), alignment: .trailing)
      }
      .taskListMarker { configuration in
        Image(systemName: configuration.isCompleted ? "checkmark.circle.fill" : "circle")
          .font(.system(size: max(11, textSize * 0.88), weight: .semibold))
          .foregroundStyle(configuration.isCompleted ? accent : textMuted)
          .relativeFrame(minWidth: .em(1.4), alignment: .trailing)
      }
      .table { configuration in
        MacHorizontalPassthroughScrollView {
          configuration.label
            .fixedSize(horizontal: false, vertical: true)
            .markdownTableBorderStyle(.init(.horizontalBorders, color: separator.opacity(0.55)))
            .markdownTableBackgroundStyle(.alternatingRows(Color.clear, Color.clear))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .markdownMargin(top: .em(0.25), bottom: .em(1.05))
      }
      .tableCell { configuration in
        let columnAlignment = configuration.column < columnAlignments.count
          ? columnAlignments[configuration.column] : .leading
        configuration.label
          .markdownTextStyle {
            FontSize(.em(0.9))
            if configuration.row == 0 { FontWeight(.semibold) }
            BackgroundColor(nil)
          }
          .multilineTextAlignment(Self.textAlignment(for: columnAlignment))
          .fixedSize(horizontal: false, vertical: true)
          .frame(
            maxWidth: .infinity,
            alignment: Alignment(
              horizontal: Self.horizontalAlignment(for: columnAlignment),
              vertical: .top
            )
          )
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
          .relativeLineSpacing(.em(0.24))
      }
      .thematicBreak {
        Rectangle()
          .fill(separator.opacity(0.45))
          .frame(height: 1)
          .markdownMargin(top: .em(1.15), bottom: .em(1.15))
      }
  }
}

// MARK: - Custom Markdown Tables

private struct MacMarkdownTablePalette: Sendable {
  let isDark: Bool
  let themeID: MacAppThemeID
  let cardBackground: Color
  let utilityBarBackground: Color
  let headerRowBackground: Color
  let evenRowBackground: Color
  let oddRowBackground: Color
  let codeChipBackground: Color
  let headerDivider: Color
  let rowDivider: Color
  let edgeFadeColor: Color
  let borderColor: Color
  let primaryForeground: Color
  let secondaryForeground: Color
  let accentColor: Color

  @MainActor
  init(colorScheme: ColorScheme) {
    let hasPro = MacPurchaseStore.manager.hasPro
    let resolvedThemeID = MacThemeFoundation.store.effectiveThemeID(hasPro: hasPro)
    let palette = MacThemeFoundation.store
      .currentTheme(hasPro: hasPro)
      .palette
    let canvas = palette.canvas
    let surface = palette.surface
    let separator = palette.separator
    let codeSurface = palette.codeSurface

    isDark = colorScheme == .dark
    themeID = resolvedThemeID
    borderColor = separator
    primaryForeground = palette.textPrimary
    secondaryForeground = palette.textMuted
    accentColor = palette.accent

    if colorScheme == .dark {
      cardBackground = surface
      utilityBarBackground = codeSurface.opacity(0.48)
      headerRowBackground = codeSurface.opacity(0.76)
      evenRowBackground = surface
      oddRowBackground = surface
      codeChipBackground = canvas.opacity(0.72)
      headerDivider = separator.opacity(0.85)
      rowDivider = separator.opacity(0.48)
      edgeFadeColor = surface
    } else {
      cardBackground = surface
      utilityBarBackground = canvas.opacity(0.45)
      headerRowBackground = codeSurface.opacity(0.65)
      evenRowBackground = surface
      oddRowBackground = surface
      codeChipBackground = codeSurface
      headerDivider = separator.opacity(0.85)
      rowDivider = separator.opacity(0.50)
      edgeFadeColor = surface
    }
  }
}

struct MacMarkdownTableView: View {
  static let collapseRowThreshold = 12

  private struct TableContentKey: Hashable {
    let rawMarkdown: String
    let rowLimit: Int?
    let columnWidthTenths: [Int]
    let totalWidthTenths: Int
    let fontSizeTenths: Int
    let isDark: Bool
    let themeID: MacAppThemeID
    let findQuery: String
    let activeFindOccurrence: Int?
    let activeFindScrollToken: UUID?
  }

  let table: MacParsedMarkdownTable
  var textSize: CGFloat = 15
  var fillsWidth = true
  var isComplete = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macTranscriptContentWidth) private var transcriptContentWidth
  @Environment(\.macTranscriptFind) private var findContext
  @State private var measuredWidth: CGFloat = 0
  @State private var isExpanded = false
  @State private var showFullScreen = false
  @State private var showCopyPopover = false
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0
  @State private var isCardHovered = false

  private var cellFontSize: CGFloat {
    max(12, textSize * 0.9)
  }

  private var effectiveAvailableWidth: CGFloat {
    if measuredWidth > 1 {
      return measuredWidth
    }
    if fillsWidth, transcriptContentWidth > 1 {
      return transcriptContentWidth
    }
    return fillsWidth ? 640 : 320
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
    let palette = MacMarkdownTablePalette(colorScheme: colorScheme)
    let availableWidth = effectiveAvailableWidth
    let metrics = MacMarkdownTableLayout.compute(
      for: table,
      availableWidth: availableWidth,
      fontSize: cellFontSize,
      fillsWidth: fillsWidth
    )

    let isLongTable = fillsWidth && table.rows.count > Self.collapseRowThreshold
    let autoExpandedForFind = isLongTable
      && !isExpanded
      && !findQuery.isEmpty
      && table.rows.dropFirst(Self.collapseRowThreshold).contains { row in
        row.contains { cell in
          MacTranscriptFindSupport.containsMatch(
            in: MacTranscriptFindSupport.visiblePlainText(fromInlineMarkdown: cell),
            query: findQuery
          )
        }
      }
    let rowLimit: Int? = (isLongTable && !isExpanded && !autoExpandedForFind)
      ? Self.collapseRowThreshold
      : nil
    let fontSizeTenths = Int((cellFontSize * 10).rounded())
    let tableContentKey = TableContentKey(
      rawMarkdown: table.rawMarkdown,
      rowLimit: rowLimit,
      columnWidthTenths: metrics.columnWidths.map { Int(($0 * 10).rounded()) },
      totalWidthTenths: Int((metrics.totalWidth * 10).rounded()),
      fontSizeTenths: fontSizeTenths,
      isDark: palette.isDark,
      themeID: palette.themeID,
      findQuery: findQuery,
      activeFindOccurrence: activeFindOccurrence,
      activeFindScrollToken: activeFindOccurrence != nil ? findContext.scrollToken : nil
    )
    let gridHeightKey = MacTranscriptBlockHeightCache.Key.table(
      rawMarkdown: table.rawMarkdown,
      widthBucket: Int((availableWidth / 4).rounded()),
      fontSizeTenths: fontSizeTenths,
      rowLimit: rowLimit
    )
    let cachedGridHeight: CGFloat? =
      isComplete ? MacTranscriptBlockHeightCache.shared.height(for: gridHeightKey) : nil

    VStack(spacing: 0) {
      if fillsWidth {
        utilityBar(palette: palette, overflowsViewport: metrics.overflowsViewport)

        Rectangle()
          .fill(palette.rowDivider)
          .frame(height: 0.5)
      }

      MacHorizontalPassthroughScrollView(contentKey: tableContentKey) {
        MacMarkdownTableGrid(
          table: table,
          rowLimit: rowLimit,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette,
          findQuery: findQuery,
          activeFindOccurrence: activeFindOccurrence
        )
      }
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.height
      } action: { newHeight in
        guard isComplete, newHeight > 1 else { return }
        MacTranscriptBlockHeightCache.shared.record(newHeight, for: gridHeightKey)
      }
      .frame(minHeight: cachedGridHeight, alignment: .topLeading)
      .overlay(alignment: .leading) {
        if metrics.overflowsViewport {
          LinearGradient(
            colors: [palette.edgeFadeColor.opacity(0.45), palette.edgeFadeColor.opacity(0)],
            startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 12)
          .allowsHitTesting(false)
        }
      }
      .overlay(alignment: .trailing) {
        if metrics.overflowsViewport {
          LinearGradient(
            colors: [palette.edgeFadeColor.opacity(0), palette.edgeFadeColor.opacity(0.92)],
            startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 24)
          .allowsHitTesting(false)
        }
      }

      if isLongTable && !autoExpandedForFind {
        Rectangle()
          .fill(palette.rowDivider)
          .frame(height: 0.5)

        Button {
          withAnimation(.easeOut(duration: 0.16)) {
            isExpanded.toggle()
          }
        } label: {
          Label(
            isExpanded ? "Show fewer rows" : "Show all \(table.rows.count) rows",
            systemImage: isExpanded ? "chevron.up" : "chevron.down"
          )
          .font(.caption.weight(.medium))
          .frame(maxWidth: .infinity)
          .frame(height: 34)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.secondaryForeground)
      }
    }
    .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    .background(palette.cardBackground)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(palette.borderColor.opacity(0.85), lineWidth: 0.75)
    }
    .onHover { isCardHovered = $0 }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { newWidth in
      if newWidth > 1, abs(newWidth - effectiveAvailableWidth) > 2 {
        measuredWidth = newWidth
      }
    }
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.18)) {
        isCopied = false
      }
    }
    .sheet(isPresented: $showFullScreen) {
      MacFullScreenTableView(table: table, textSize: textSize)
    }
  }

  private func utilityBar(
    palette: MacMarkdownTablePalette,
    overflowsViewport: Bool
  ) -> some View {
    let showSecondaryControls = isCardHovered || showCopyPopover
    return HStack(spacing: 8) {
      Label(dimensionsLabel, systemImage: "tablecells")
        .font(.system(size: 11, weight: .medium, design: .monospaced))
        .foregroundStyle(palette.secondaryForeground)
        .lineLimit(1)

      if overflowsViewport {
        Text("· Shift + Scroll")
          .font(.system(size: 10, weight: .medium))
          .foregroundStyle(palette.secondaryForeground.opacity(0.70))
          .lineLimit(1)
      }

      Spacer(minLength: 8)

      Button("Open Full Screen", systemImage: "arrow.up.left.and.arrow.down.right") {
        showFullScreen = true
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .opacity(showSecondaryControls ? 1 : 0)
      .allowsHitTesting(showSecondaryControls)
      .help("Open full screen")
      .disabled(!isComplete)

      Button {
        showCopyPopover.toggle()
      } label: {
        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 11.5, weight: .semibold))
          .foregroundStyle(isCopied ? palette.accentColor : palette.secondaryForeground)
      }
      .buttonStyle(MacIconButtonStyle())
      .opacity(showSecondaryControls || isCopied ? 1 : 0.78)
      .popover(isPresented: $showCopyPopover, arrowEdge: .bottom) {
        MacThemedActionPopoverContainer(minWidth: 196) {
          MacThemedPopoverActionRow(
            title: "Copy as Markdown",
            systemImage: "doc.plaintext"
          ) {
            showCopyPopover = false
            copyTable(table.markdownText)
          }
          MacThemedPopoverActionRow(
            title: "Copy for Spreadsheets",
            systemImage: "tablecells"
          ) {
            showCopyPopover = false
            copyTable(table.tsvText)
          }
        }
        .presentationBackground(MacDesignTokens.Colors.surface)
      }
      .help("Copy table")
      .accessibilityLabel("Copy Table")
    }
    .foregroundStyle(palette.secondaryForeground)
    .padding(.horizontal, 12)
    .frame(minHeight: 32)
    .background(palette.utilityBarBackground)
    .animation(.easeOut(duration: 0.14), value: showSecondaryControls)
  }

  private func copyTable(_ payload: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(payload, forType: .string)
    withAnimation(.easeOut(duration: 0.18)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

private struct MacMarkdownTableGrid: View {
  let table: MacParsedMarkdownTable
  var rowLimit: Int? = nil
  let columnWidths: [CGFloat]
  let totalWidth: CGFloat
  let fontSize: CGFloat
  let palette: MacMarkdownTablePalette
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  private var displayedRows: ArraySlice<[String]> {
    if let rowLimit {
      return table.rows.prefix(rowLimit)
    }
    return table.rows[...]
  }

  private func cellOffsets(
    for rows: ArraySlice<[String]>
  ) -> (headers: [(start: Int, count: Int)], rows: [[(start: Int, count: Int)]]) {
    guard !findQuery.isEmpty else {
      let emptyHeaders = Array(repeating: (0, 0), count: columnWidths.count)
      let emptyRows = rows.map { _ in Array(repeating: (0, 0), count: columnWidths.count) }
      return (emptyHeaders, emptyRows)
    }
    var running = 0
    var headerOffsets: [(start: Int, count: Int)] = []
    headerOffsets.reserveCapacity(columnWidths.count)
    for colIndex in 0..<columnWidths.count {
      let text = colIndex < table.headers.count ? table.headers[colIndex] : ""
      let plain = MacTranscriptFindSupport.visiblePlainText(fromInlineMarkdown: text)
      let count = MacTranscriptFindSupport.matchCount(in: plain, query: findQuery)
      headerOffsets.append((running, count))
      running += count
    }
    var rowOffsets: [[(start: Int, count: Int)]] = []
    rowOffsets.reserveCapacity(rows.count)
    for row in rows {
      var cols: [(start: Int, count: Int)] = []
      cols.reserveCapacity(columnWidths.count)
      for colIndex in 0..<columnWidths.count {
        let text = colIndex < row.count ? row[colIndex] : ""
        let plain = MacTranscriptFindSupport.visiblePlainText(fromInlineMarkdown: text)
        let count = MacTranscriptFindSupport.matchCount(in: plain, query: findQuery)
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
    let rows = displayedRows
    let offsets = cellOffsets(for: rows)
    VStack(alignment: .leading, spacing: 0) {
      rowView(
        cells: table.headers,
        offsets: offsets.headers,
        isHeader: true,
        background: palette.headerRowBackground
      )

      if !rows.isEmpty {
        Rectangle()
          .fill(palette.headerDivider)
          .frame(height: 0.75)

        ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
          rowView(
            cells: row,
            offsets: offsets.rows[rowIndex],
            isHeader: false,
            background: rowIndex.isMultiple(of: 2)
              ? palette.evenRowBackground
              : palette.oddRowBackground
          )

          if rowIndex < rows.count - 1 {
            Rectangle()
              .fill(palette.rowDivider)
              .frame(height: 0.5)
          }
        }
      }
    }
    .frame(width: totalWidth, alignment: .leading)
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

        MacMarkdownTableCellView(
          text: cellText,
          alignment: alignment,
          isHeader: isHeader,
          fontSize: isHeader ? max(11.5, fontSize * 0.96) : fontSize,
          columnWidth: columnWidth,
          palette: palette,
          findQuery: findQuery,
          activeFindOccurrence: localOccurrence(start: cellOffset.start, count: cellOffset.count)
        )
      }
    }
    .background(background)
  }
}

private struct MacMarkdownTableCellView: View {
  let text: String
  let alignment: MacTableColumnAlignment
  let isHeader: Bool
  let fontSize: CGFloat
  let columnWidth: CGFloat
  let palette: MacMarkdownTablePalette
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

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
      .padding(.horizontal, MacMarkdownTableLayout.cellHorizontalPadding)
      .padding(.vertical, MacMarkdownTableLayout.cellVerticalPadding)
      .frame(width: columnWidth, alignment: frameAlignment)
  }

  @ViewBuilder
  private var cellContent: some View {
    let hasFindMatch = !findQuery.isEmpty
      && MacTranscriptFindSupport.containsMatch(
        in: MacTranscriptFindSupport.visiblePlainText(fromInlineMarkdown: text),
        query: findQuery
      )

    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      Text(" ")
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .accessibilityHidden(true)
    } else if hasFindMatch {
      let sanitized = MacTranscriptFindSupport.stripMarkdownImages(text)
      let base = MacMarkdownTableCellFormatter.attributedString(
        for: sanitized,
        fontSize: fontSize,
        isHeader: isHeader,
        isDark: palette.isDark,
        themeID: palette.themeID,
        accentColor: palette.accentColor,
        codeChipBackground: palette.codeChipBackground
      ) ?? AttributedString(sanitized)
      let highlighted = MacTranscriptFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: palette.accentColor.opacity(palette.isDark ? 0.34 : 0.24),
        activeColor: palette.accentColor.opacity(palette.isDark ? 0.62 : 0.48),
        activeOccurrence: activeFindOccurrence
      )
      Text(highlighted)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(palette.primaryForeground)
        .lineSpacing(max(3, round(fontSize * 0.28)))
        .textSelection(.enabled)
        .tint(palette.accentColor)
        .macTranscriptFindScrollTarget(
          isActive: activeFindOccurrence != nil,
          scrollHorizontally: true
        )
    } else if text.contains("![") {
      Markdown(text)
        .markdownImageProvider(MacMarkdownResponseImageProvider())
        .markdownTheme(
          MarkdownUI.Theme.basic
            .text {
              ForegroundColor(palette.primaryForeground)
              FontSize(fontSize)
              if isHeader {
                FontWeight(.semibold)
              }
            }
            .link {
              ForegroundColor(palette.accentColor)
            }
        )
        .textSelection(.enabled)
        .tint(palette.accentColor)
    } else if MacAnswerContentParser.shouldRenderCellAsInlineMath(text) {
      LaTeX(text)
        .font(NSFont.systemFont(ofSize: fontSize, weight: isHeader ? .semibold : .regular))
        .parsingMode(.onlyEquations)
        .blockMode(.blockText)
        .processEscapes()
        .renderingStyle(.redactedOriginal)
        .errorMode(.original)
        .imageRenderingMode(.template)
        .foregroundStyle(palette.primaryForeground)
        .textSelection(.enabled)
    } else if let attributed = MacMarkdownTableCellFormatter.attributedString(
      for: text,
      fontSize: fontSize,
      isHeader: isHeader,
      isDark: palette.isDark,
      themeID: palette.themeID,
      accentColor: palette.accentColor,
      codeChipBackground: palette.codeChipBackground
    ) {
      Text(attributed)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(palette.primaryForeground)
        .lineSpacing(max(3, round(fontSize * 0.28)))
        .textSelection(.enabled)
        .tint(palette.accentColor)
    } else {
      Text(text)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(palette.primaryForeground)
        .lineSpacing(max(3, round(fontSize * 0.28)))
        .textSelection(.enabled)
    }
  }
}

@MainActor
private enum MacMarkdownTableCellFormatter {
  private struct CacheKey: Hashable {
    let text: String
    let fontSizeTenths: Int
    let isHeader: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
  }

  private enum CacheValue {
    case plain
    case rich(AttributedString)
  }

  private static var cache: [CacheKey: CacheValue] = [:]
  private static var cacheOrder: [CacheKey] = []
  private static let cacheLimit = 512
  private static let linkDetector = try? NSDataDetector(
    types: NSTextCheckingResult.CheckingType.link.rawValue
  )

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
    isDark: Bool,
    themeID: MacAppThemeID,
    accentColor: Color,
    codeChipBackground: Color
  ) -> AttributedString? {
    guard needsRichFormatting(text) else { return nil }

    let key = CacheKey(
      text: text,
      fontSizeTenths: Int((fontSize * 10).rounded()),
      isHeader: isHeader,
      isDark: isDark,
      themeID: themeID
    )
    if let cached = cache[key] {
      switch cached {
      case .plain: return nil
      case .rich(let value): return value
      }
    }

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
          size: max(11, fontSize * 0.86),
          weight: isBold ? .semibold : .regular,
          design: .monospaced
        )
        attributed[range].swiftUI.backgroundColor = codeChipBackground
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = accentColor
      }
    }

    let loweredText = text.lowercased()
    if loweredText.contains("http://") || loweredText.contains("https://"),
      let detector = linkDetector
    {
      let plain = String(attributed.characters)
      let fullRange = NSRange(plain.startIndex..<plain.endIndex, in: plain)
      for match in detector.matches(in: plain, range: fullRange) {
        guard let url = match.url,
          MacAnswerContentParser.isValidBrowsableURL(url),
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

    cache[key] = .rich(attributed)
    cacheOrder.append(key)
    if cacheOrder.count > cacheLimit {
      cache.removeValue(forKey: cacheOrder.removeFirst())
    }
    return attributed
  }
}

struct MacFullScreenTableView: View {
  let table: MacParsedMarkdownTable
  var textSize: CGFloat = 15

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @State private var sheetWidth: CGFloat = 760
  @State private var showCopyPopover = false
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0

  private var cellFontSize: CGFloat {
    max(12.5, textSize * 0.92)
  }

  private var titleLabel: String {
    table.rows.isEmpty ? "Table" : "Table (\(table.columnCount) × \(table.rows.count))"
  }

  var body: some View {
    let palette = MacMarkdownTablePalette(colorScheme: colorScheme)
    let metrics = MacMarkdownTableLayout.compute(
      for: table,
      availableWidth: max(360, sheetWidth - 36),
      fontSize: cellFontSize,
      fillsWidth: true,
      maxColumnWidthOverride: 360
    )

    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Label(titleLabel, systemImage: "tablecells")
          .font(.headline)

        Spacer()

        ShareLink(item: table.markdownText) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share table")

        Button {
          showCopyPopover.toggle()
        } label: {
          Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(isCopied ? palette.accentColor : palette.secondaryForeground)
        }
        .buttonStyle(MacIconButtonStyle())
        .popover(isPresented: $showCopyPopover, arrowEdge: .bottom) {
          MacThemedActionPopoverContainer(minWidth: 196) {
            MacThemedPopoverActionRow(
              title: "Copy as Markdown",
              systemImage: "doc.plaintext"
            ) {
              showCopyPopover = false
              copyTable(table.markdownText)
            }
            MacThemedPopoverActionRow(
              title: "Copy for Spreadsheets",
              systemImage: "tablecells"
            ) {
              showCopyPopover = false
              copyTable(table.tsvText)
            }
          }
          .presentationBackground(MacDesignTokens.Colors.surface)
        }
        .help("Copy table")
        .accessibilityLabel("Copy Table")

        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)

      Divider()

      ScrollView([.horizontal, .vertical]) {
        MacMarkdownTableGrid(
          table: table,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette
        )
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(palette.borderColor.opacity(0.85), lineWidth: 0.75)
        }
        .padding(18)
      }
      .background(MacDesignTokens.Colors.canvas)
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width
      } action: { newWidth in
        if newWidth > 1, abs(newWidth - sheetWidth) > 1 {
          sheetWidth = newWidth
        }
      }
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard MacAnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        NSWorkspace.shared.open(url)
        return .handled
      }
    )
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.18)) {
        isCopied = false
      }
    }
  }

  private func copyTable(_ payload: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(payload, forType: .string)
    withAnimation(.easeOut(duration: 0.18)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

// MARK: - Inline Response Image Provider

/// Limits concurrent chat image fetches and ImageIO decodes so opening a
/// conversation with dozens of images stays responsive instead of saturating
/// CPU and memory all at once.
actor MacImageWorkLimiter {
  static let shared = MacImageWorkLimiter(
    maxConcurrent: max(2, min(4, ProcessInfo.processInfo.activeProcessorCount - 1))
  )

  private let maxConcurrent: Int
  private var activeCount = 0
  private var waiters: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []

  init(maxConcurrent: Int) {
    self.maxConcurrent = max(1, maxConcurrent)
  }

  func run<T: Sendable>(
    _ operation: @Sendable () async -> T?
  ) async -> T? {
    guard await acquirePermit() else { return nil }
    defer { releasePermit() }
    guard !Task.isCancelled else { return nil }
    return await operation()
  }

  func acquirePermit() async -> Bool {
    if Task.isCancelled { return false }
    if activeCount < maxConcurrent {
      activeCount += 1
      return true
    }
    let waiterID = UUID()
    return await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        if Task.isCancelled {
          continuation.resume(returning: false)
        } else {
          waiters.append((id: waiterID, continuation: continuation))
        }
      }
    } onCancel: {
      Task { await self.cancelWaiter(id: waiterID) }
    }
  }

  private func cancelWaiter(id: UUID) {
    if let index = waiters.firstIndex(where: { $0.id == id }) {
      let waiter = waiters.remove(at: index)
      waiter.continuation.resume(returning: false)
    }
  }

  func releasePermit() {
    if !waiters.isEmpty {
      let next = waiters.removeFirst()
      next.continuation.resume(returning: true)
      return
    }
    activeCount = max(0, activeCount - 1)
  }
}

private struct MacLoadedMarkdownImage: Sendable {
  let data: Data
  let filename: String
  let mimeType: String
}

private actor MacMarkdownImageLoadCoordinator {
  static let shared = MacMarkdownImageLoadCoordinator()

  private var inFlight: [String: Task<MacLoadedMarkdownImage?, Never>] = [:]

  func load(
    key: String,
    operation: @escaping @Sendable () async -> MacLoadedMarkdownImage?
  ) async -> MacLoadedMarkdownImage? {
    if let existing = inFlight[key] {
      return await existing.value
    }
    let task = Task(priority: .utility) {
      await operation()
    }
    inFlight[key] = task
    let result = await task.value
    inFlight.removeValue(forKey: key)
    return result
  }
}

private nonisolated enum MacMarkdownImageDiskCache {
  private static let maxFileCount = 150
  private static let maxTotalBytes = 64 * 1_024 * 1_024
  private static let pruneWriteInterval = 32
  private static let writeCounter = OSAllocatedUnfairLock(initialState: 0)

  private static var directoryURL: URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
      .first?
      .appendingPathComponent("BYOKchat-MarkdownImages", isDirectory: true)
  }

  private static func fileURL(for key: String) -> URL? {
    guard let directory = directoryURL else { return nil }
    let digest = key.hasPrefix("mdimg::") ? String(key.dropFirst("mdimg::".count)) : key
    guard !digest.isEmpty,
      digest.unicodeScalars.allSatisfy({
        ($0.value >= 48 && $0.value <= 57) || ($0.value >= 97 && $0.value <= 102)
      })
    else {
      return nil
    }
    return directory.appendingPathComponent(digest, isDirectory: false)
  }

  static func read(for key: String) -> Data? {
    guard let url = fileURL(for: key),
      let data = try? Data(contentsOf: url, options: .mappedIfSafe),
      !data.isEmpty
    else {
      return nil
    }
    return data
  }

  static func write(_ data: Data, for key: String) {
    guard !data.isEmpty, data.count <= MacMarkdownImageSupport.maxByteCount,
      let directory = directoryURL,
      let url = fileURL(for: key)
    else {
      return
    }
    let shouldPrune = writeCounter.withLock { count -> Bool in
      count += 1
      if count >= pruneWriteInterval {
        count = 0
        return true
      }
      return false
    }
    Task.detached(priority: .background) {
      let fm = FileManager.default
      try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
      try? data.write(to: url, options: .atomic)
      if shouldPrune {
        prune(in: directory)
      }
    }
  }

  private static func prune(in directory: URL) {
    let fm = FileManager.default
    let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]
    guard let urls = try? fm.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: keys,
      options: [.skipsHiddenFiles]
    ) else {
      return
    }
    var entries: [(url: URL, date: Date, size: Int)] = []
    var totalBytes = 0
    for url in urls {
      guard let values = try? url.resourceValues(forKeys: Set(keys)),
        values.isRegularFile == true
      else { continue }
      let size = values.fileSize ?? 0
      totalBytes += size
      entries.append((url, values.contentModificationDate ?? .distantPast, size))
    }
    guard entries.count > maxFileCount || totalBytes > maxTotalBytes else { return }
    entries.sort { $0.date < $1.date }
    var remainingCount = entries.count
    for entry in entries {
      guard remainingCount > maxFileCount || totalBytes > maxTotalBytes else { break }
      try? fm.removeItem(at: entry.url)
      remainingCount -= 1
      totalBytes -= entry.size
    }
  }
}

nonisolated enum MacMarkdownImageSupport {
  static let maxByteCount = 20 * 1_024 * 1_024

  private final class RawByteCache: @unchecked Sendable {
    let storage: NSCache<NSString, NSData> = {
      let cache = NSCache<NSString, NSData>()
      cache.countLimit = 64
      cache.totalCostLimit = 48 * 1_024 * 1_024
      return cache
    }()
  }

  private static let rawByteCache = RawByteCache()

  static func hasDataImagePrefix(_ raw: String) -> Bool {
    raw.range(of: "data:image/", options: [.anchored, .caseInsensitive]) != nil
  }

  static func isSupportedURL(_ url: URL) -> Bool {
    if MacAnswerContentParser.isValidBrowsableURL(url) { return true }
    return hasDataImagePrefix(url.absoluteString)
  }

  static func cacheKey(for url: URL) -> String {
    let raw = url.absoluteString
    let keyPayload: Data
    if raw.utf8.count <= 2_048 {
      keyPayload = Data(raw.utf8)
    } else {
      // Avoid hashing multi-megabyte data:image/... URIs inside SwiftUI body.
      let utf8 = raw.utf8
      let count = utf8.count
      var sample = Data()
      sample.reserveCapacity(800)
      sample.append(contentsOf: "\(count):".utf8)
      sample.append(contentsOf: utf8.prefix(256))
      let midStart = utf8.index(utf8.startIndex, offsetBy: max(0, (count / 2) - 128))
      let midEnd = utf8.index(midStart, offsetBy: min(256, count - (count / 2) + 128))
      sample.append(contentsOf: utf8[midStart..<midEnd])
      sample.append(contentsOf: utf8.suffix(256))
      keyPayload = sample
    }
    let digest = SHA256.hash(data: keyPayload)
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
    guard hasDataImagePrefix(raw),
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
    guard payload.range(of: "base64,", options: [.anchored, .caseInsensitive]) != nil else {
      return nil
    }
    let encoded = String(payload.dropFirst("base64,".count))
    guard !encoded.isEmpty, encoded.count <= (maxByteCount * 4) / 3 + 4 else { return nil }
    guard let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters),
      !data.isEmpty,
      data.count <= maxByteCount
    else { return nil }
    return (data, meta.filename, meta.mimeType)
  }

  static func metadata(for url: URL) -> (filename: String, mimeType: String) {
    if let dataMeta = dataURIMetadata(for: url) {
      return dataMeta
    }
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_. "))
    let rawName = url.lastPathComponent
      .components(separatedBy: allowed.inverted)
      .joined()
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let filename: String
    if !rawName.isEmpty, rawName.contains(".") {
      filename = String(rawName.prefix(80))
    } else if !rawName.isEmpty {
      filename = "\(String(rawName.prefix(76))).jpg"
    } else {
      filename = "image.jpg"
    }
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

    let isDataURI = hasDataImagePrefix(url.absoluteString)
    let loaded = await MacMarkdownImageLoadCoordinator.shared.load(key: key) {
      if let cached = cachedRawBytes(for: key) {
        let meta = metadata(for: url)
        return MacLoadedMarkdownImage(data: cached, filename: meta.filename, mimeType: meta.mimeType)
      }

      if isDataURI {
        guard let decoded = decodeDataURI(url) else { return nil }
        rawByteCache.storage.setObject(
          decoded.data as NSData,
          forKey: key as NSString,
          cost: decoded.data.count
        )
        return MacLoadedMarkdownImage(
          data: decoded.data,
          filename: decoded.filename,
          mimeType: decoded.mimeType
        )
      }

      if let diskCached = MacMarkdownImageDiskCache.read(for: key) {
        rawByteCache.storage.setObject(
          diskCached as NSData,
          forKey: key as NSString,
          cost: diskCached.count
        )
        let meta = metadata(for: url)
        return MacLoadedMarkdownImage(data: diskCached, filename: meta.filename, mimeType: meta.mimeType)
      }

      guard MacAnswerContentParser.isValidBrowsableURL(url) else { return nil }
      var request = URLRequest(url: url)
      request.timeoutInterval = 15
      guard let (data, response) = try? await URLSession.shared.data(for: request),
        let http = response as? HTTPURLResponse,
        (200..<300).contains(http.statusCode),
        !data.isEmpty,
        data.count <= maxByteCount
      else { return nil }

      rawByteCache.storage.setObject(data as NSData, forKey: key as NSString, cost: data.count)
      MacMarkdownImageDiskCache.write(data, for: key)
      let meta = metadata(for: url)
      return MacLoadedMarkdownImage(data: data, filename: meta.filename, mimeType: meta.mimeType)
    }

    guard let loaded else { return nil }
    return (loaded.data, loaded.filename, loaded.mimeType)
  }

  static func decodeCGImage(from data: Data, maxPixelSize: CGFloat?) async -> CGImage? {
    await Task.detached(priority: .utility) {
      guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
      if let maxPixelSize {
        let options: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixelSize.rounded())),
          kCGImageSourceShouldCacheImmediately: true,
        ]
        if let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
          return thumb
        }
      }
      return CGImageSourceCreateImageAtIndex(
        source,
        0,
        [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
      )
    }.value
  }
}

@MainActor
private final class MacDecodedImageCache {
  static let shared = MacDecodedImageCache()

  private let storage: NSCache<NSString, NSImage> = {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 96
    cache.totalCostLimit = 96 * 1_024 * 1_024
    return cache
  }()

  func image(forKey key: String) -> NSImage? {
    storage.object(forKey: key as NSString)
  }

  func insert(_ image: NSImage, forKey key: String, byteCost: Int? = nil) {
    let cost = byteCost ?? max(1, Int(image.size.width * image.size.height * 4))
    storage.setObject(image, forKey: key as NSString, cost: max(1, cost))
  }
}

/// Remembers decoded image dimensions so placeholders keep their final height
/// when revisiting a conversation or scrolling back after cache eviction.
@MainActor
private final class MacImageGeometryCache {
  static let shared = MacImageGeometryCache()

  private var sizes: [String: CGSize] = [:]
  private var order: [String] = []
  private let limit = 512

  func size(forKey key: String) -> CGSize? {
    sizes[key]
  }

  func insert(_ size: CGSize, forKey key: String) {
    guard size.width > 0, size.height > 0 else { return }
    if sizes[key] == nil {
      order.append(key)
      if order.count > limit {
        sizes.removeValue(forKey: order.removeFirst())
      }
    }
    sizes[key] = size
  }
}

private struct MacDecodedResponseBitmap: @unchecked Sendable {
  let cgImage: CGImage?
  let pointSize: NSSize
  let byteCost: Int
  let fallbackData: Data?
}

struct MacMarkdownResponseImageProvider: ImageProvider {
  func makeImage(url: URL?) -> some View {
    MacMarkdownResponseImageView(url: url)
  }
}

private struct MacImageViewerPayload: Identifiable {
  let id = UUID()
  let title: String
  let image: NSImage
  let rawData: Data?
}

struct MacMarkdownResponseImageView: View {
  private struct LoadTaskKey: Equatable {
    let cacheKey: String?
    let isActive: Bool
  }

  let url: URL?
  private let baseCacheKey: String?

  @Environment(\.displayScale) private var displayScale
  @Environment(\.macTranscriptIsActive) private var isTranscriptActive
  @State private var image: NSImage?
  @State private var isFailed = false
  @State private var isOpeningPreview = false
  @State private var preview: MacImageViewerPayload?

  nonisolated init(url: URL?) {
    self.url = url
    self.baseCacheKey = url.map(MacMarkdownImageSupport.cacheKey(for:))
  }

  private static let maxDisplayHeight: CGFloat = 360

  private var displayPixelSize: CGFloat {
    min(1_200, max(360, 360 * displayScale))
  }

  private func decodedCacheKey(for baseKey: String) -> String {
    "\(baseKey)@\(Int(displayPixelSize.rounded()))"
  }

  private func fittedMaxWidth(forSize size: CGSize) -> CGFloat? {
    guard size.width > 0, size.height > 0 else { return nil }
    let aspectRatio = size.width / size.height
    let widthAtMaxHeight = Self.maxDisplayHeight * aspectRatio
    let wasDownsampled = max(size.width, size.height) >= displayPixelSize - 1
    if wasDownsampled {
      return widthAtMaxHeight
    }
    return min(size.width, widthAtMaxHeight)
  }

  private func fittedMaxWidth(for image: NSImage) -> CGFloat? {
    fittedMaxWidth(forSize: image.size)
  }

  private var placeholderDimensions: (maxWidth: CGFloat, height: CGFloat) {
    guard let baseCacheKey,
      let knownSize = MacImageGeometryCache.shared.size(forKey: baseCacheKey),
      let width = fittedMaxWidth(forSize: knownSize),
      width > 0
    else {
      return (320, 180)
    }
    let aspectRatio = knownSize.width / knownSize.height
    let height = min(Self.maxDisplayHeight, max(60, width / aspectRatio))
    return (width, height)
  }

  var body: some View {
    let resolvedImage = image ?? baseCacheKey.flatMap {
      MacDecodedImageCache.shared.image(forKey: decodedCacheKey(for: $0))
    }

    Group {
      if let resolvedImage {
        Button {
          openFullScreen(fallbackImage: resolvedImage)
        } label: {
          Image(nsImage: resolvedImage)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: fittedMaxWidth(for: resolvedImage), maxHeight: Self.maxDisplayHeight)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 0.85)
            }
        }
        .buttonStyle(.plain)
        .help("Click to view full screen")
        .accessibilityLabel("Image")
        .contextMenu {
          Button("Open Preview", systemImage: "arrow.up.left.and.arrow.down.right") {
            openFullScreen(fallbackImage: resolvedImage)
          }
          Button("Copy Image", systemImage: "doc.on.doc") {
            copyInlineImage(fallbackImage: resolvedImage)
          }
          Button("Save Image", systemImage: "square.and.arrow.down") {
            saveInlineImage(fallbackImage: resolvedImage)
          }
        }
      } else if isFailed || url == nil {
        HStack(spacing: 8) {
          Image(systemName: "photo.badge.exclamationmark")
          Text("Image unavailable")
            .font(.caption.weight(.medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
          MacDesignTokens.Colors.surface,
          in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 0.85)
        }
      } else {
        let placeholder = placeholderDimensions
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(MacDesignTokens.Colors.surface)
          .frame(maxWidth: placeholder.maxWidth)
          .frame(height: placeholder.height)
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 0.85)
          }
          .overlay {
            VStack(spacing: 8) {
              ProgressView()
                .controlSize(.small)
              Image(systemName: "photo")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.secondary.opacity(0.45))
            }
          }
      }
    }
    .task(id: LoadTaskKey(cacheKey: baseCacheKey, isActive: isTranscriptActive)) {
      guard isTranscriptActive else { return }
      await loadImage()
    }
    .onChange(of: isTranscriptActive) { _, active in
      // Release strong @State bitmap reference while hidden so NSCache can
      // evict under memory pressure; active switch-back hits cache synchronously.
      if !active {
        image = nil
      }
    }
    .sheet(item: $preview) { item in
      MacZoomableImageSheet(
        title: item.title,
        image: item.image,
        rawData: item.rawData
      )
    }
  }

  private func loadImage() async {
    guard let url, let baseCacheKey, MacMarkdownImageSupport.isSupportedURL(url) else {
      isFailed = true
      return
    }
    let key = decodedCacheKey(for: baseCacheKey)
    if let cached = MacDecodedImageCache.shared.image(forKey: key) {
      MacImageGeometryCache.shared.insert(cached.size, forKey: baseCacheKey)
      image = cached
      isFailed = false
      return
    }
    image = nil
    isFailed = false

    let targetPixelSize = displayPixelSize
    let decodedBitmap = await MacImageWorkLimiter.shared.run { () async -> MacDecodedResponseBitmap? in
      guard let loaded = await MacMarkdownImageSupport.loadBytes(for: url) else {
        return nil
      }
      guard !Task.isCancelled else { return nil }
      if let cgImage = await MacMarkdownImageSupport.decodeCGImage(
        from: loaded.data,
        maxPixelSize: targetPixelSize
      ) {
        return MacDecodedResponseBitmap(
          cgImage: cgImage,
          pointSize: NSSize(width: cgImage.width, height: cgImage.height),
          byteCost: cgImage.bytesPerRow * cgImage.height,
          fallbackData: nil
        )
      }
      return MacDecodedResponseBitmap(
        cgImage: nil,
        pointSize: .zero,
        byteCost: loaded.data.count,
        fallbackData: loaded.data
      )
    }

    guard !Task.isCancelled else { return }
    guard let decodedBitmap else {
      isFailed = true
      return
    }

    if let cgImage = decodedBitmap.cgImage {
      let decoded = NSImage(cgImage: cgImage, size: decodedBitmap.pointSize)
      MacDecodedImageCache.shared.insert(
        decoded,
        forKey: key,
        byteCost: decodedBitmap.byteCost
      )
      MacImageGeometryCache.shared.insert(decoded.size, forKey: baseCacheKey)
      image = decoded
    } else if let fallbackData = decodedBitmap.fallbackData,
      let direct = NSImage(data: fallbackData)
    {
      MacDecodedImageCache.shared.insert(direct, forKey: key)
      MacImageGeometryCache.shared.insert(direct.size, forKey: baseCacheKey)
      image = direct
    } else {
      isFailed = true
    }
  }

  private func openFullScreen(fallbackImage: NSImage) {
    guard !isOpeningPreview, let url else { return }
    isOpeningPreview = true
    Task { @MainActor in
      defer { isOpeningPreview = false }
      let loaded = await MacMarkdownImageSupport.loadBytes(for: url)
      let fallbackMeta = MacMarkdownImageSupport.metadata(for: url)
      let filename = loaded?.filename ?? fallbackMeta.filename
      let rawData = loaded?.data
      var fullImage = fallbackImage
      if let rawData {
        if let cgImage = await MacMarkdownImageSupport.decodeCGImage(
          from: rawData,
          maxPixelSize: nil
        ) {
          fullImage = NSImage(
            cgImage: cgImage,
            size: NSSize(width: cgImage.width, height: cgImage.height)
          )
        } else if let direct = NSImage(data: rawData) {
          fullImage = direct
        }
      }
      preview = MacImageViewerPayload(
        title: filename,
        image: fullImage,
        rawData: rawData
      )
    }
  }

  private func copyInlineImage(fallbackImage: NSImage) {
    Task { @MainActor in
      let loaded: (data: Data, filename: String, mimeType: String)? = if let url {
        await MacMarkdownImageSupport.loadBytes(for: url)
      } else {
        nil
      }
      let pasteboard = NSPasteboard.general
      pasteboard.clearContents()
      if let rawData = loaded?.data, let fullImage = NSImage(data: rawData) {
        pasteboard.writeObjects([fullImage])
      } else {
        pasteboard.writeObjects([fallbackImage])
      }
    }
  }

  private func saveInlineImage(fallbackImage: NSImage) {
    Task { @MainActor in
      let loaded: (data: Data, filename: String, mimeType: String)? = if let url {
        await MacMarkdownImageSupport.loadBytes(for: url)
      } else {
        nil
      }
      let fallbackMeta = url.map(MacMarkdownImageSupport.metadata(for:))
      let suggestedName = loaded?.filename ?? fallbackMeta?.filename ?? "image.png"
      let panel = NSSavePanel()
      panel.canCreateDirectories = true
      panel.nameFieldStringValue = suggestedName
      panel.allowedContentTypes = [.png, .jpeg, .webP, .gif]
      guard panel.runModal() == .OK, let destination = panel.url else { return }
      if let rawData = loaded?.data {
        try? rawData.write(to: destination, options: .atomic)
      } else if let tiff = fallbackImage.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
      {
        try? png.write(to: destination, options: .atomic)
      }
    }
  }
}

struct MacZoomableImageSheet: View {
  let title: String
  let image: NSImage
  var rawData: Data? = nil

  @Environment(\.dismiss) private var dismiss
  @State private var zoomScale: CGFloat = 1.0
  @State private var statusBanner: String?
  @State private var statusBannerRevision = 0
  @State private var saveErrorMessage: String?

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Text(title)
          .font(.headline)
          .lineLimit(1)

        Spacer()

        zoomControls

        Divider()
          .frame(height: 16)

        Button("Save Image…", systemImage: "square.and.arrow.down") {
          saveImage()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Save image…")

        Button("Copy Image", systemImage: "doc.on.doc") {
          copyImage()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Copy image")

        ShareLink(
          item: Image(nsImage: image),
          preview: SharePreview(title, image: Image(nsImage: image))
        ) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share image")

        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)

      Divider()

      ZStack(alignment: .bottom) {
        MacZoomableImageCanvas(image: image, zoomScale: $zoomScale)
          .background(MacDesignTokens.Colors.canvas)

        if let statusBanner {
          Label(statusBanner, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(MacDesignTokens.Colors.surface, in: Capsule())
            .overlay {
              Capsule()
                .stroke(MacDesignTokens.Colors.separator, lineWidth: 0.75)
            }
            .padding(.bottom, 18)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.18), value: statusBanner)
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .task(id: statusBannerRevision) {
      guard statusBannerRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.8))
      guard !Task.isCancelled else { return }
      statusBanner = nil
    }
    .alert(
      "Could Not Save Image",
      isPresented: Binding(
        get: { saveErrorMessage != nil },
        set: { if !$0 { saveErrorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { saveErrorMessage = nil }
    } message: {
      Text(saveErrorMessage ?? "Unknown error")
    }
  }

  private var zoomControls: some View {
    HStack(spacing: 4) {
      Button("Zoom Out", systemImage: "minus.magnifyingglass") {
        withAnimation(.easeOut(duration: 0.15)) {
          zoomScale = max(0.5, (zoomScale - 0.25).roundedToQuarter)
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help("Zoom out")
      .keyboardShortcut("-", modifiers: .command)

      Button {
        withAnimation(.easeOut(duration: 0.18)) {
          zoomScale = 1.0
        }
      } label: {
        Text("\(Int((zoomScale * 100).rounded()))%")
          .font(.system(size: 11, weight: .semibold, design: .monospaced))
          .frame(minWidth: 44)
      }
      .buttonStyle(MacSecondaryButtonStyle())
      .help("Reset zoom")
      .keyboardShortcut("0", modifiers: .command)

      Button("Zoom In", systemImage: "plus.magnifyingglass") {
        withAnimation(.easeOut(duration: 0.15)) {
          zoomScale = min(6.0, (zoomScale + 0.25).roundedToQuarter)
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help("Zoom in")
      .keyboardShortcut("+", modifiers: .command)
    }
  }

  private func copyImage() {
    NSPasteboard.general.clearContents()
    if NSPasteboard.general.writeObjects([image]) {
      showStatusBanner("Copied Image")
    }
  }

  private func saveImage() {
    let panel = NSSavePanel()
    panel.canCreateDirectories = true
    let ext = (title as NSString).pathExtension.lowercased()
    if let rawData, !rawData.isEmpty, let contentType = UTType(filenameExtension: ext),
      contentType.conforms(to: .image)
    {
      panel.allowedContentTypes = [contentType, .png]
      panel.nameFieldStringValue = title
    } else {
      panel.allowedContentTypes = [.png]
      let baseName = (title as NSString).deletingPathExtension
      panel.nameFieldStringValue = "\(baseName.isEmpty ? "image" : baseName).png"
    }

    guard panel.runModal() == .OK, let destination = panel.url else { return }
    do {
      let destinationExt = destination.pathExtension.lowercased()
      let payload: Data?
      if destinationExt == "png" {
        payload = MacMermaidDiagramSupport.pngData(from: image) ?? rawData
      } else {
        payload = rawData ?? MacMermaidDiagramSupport.pngData(from: image)
      }
      guard let payload else {
        throw CocoaError(.fileWriteUnknown)
      }
      try payload.write(to: destination, options: .atomic)
      showStatusBanner("Saved Image")
    } catch {
      saveErrorMessage = error.localizedDescription
    }
  }

  private func showStatusBanner(_ message: String) {
    statusBanner = message
    statusBannerRevision += 1
  }
}

private struct MacZoomableImageCanvas: View {
  let image: NSImage
  @Binding var zoomScale: CGFloat

  @State private var offset: CGSize = .zero
  @State private var dragStartOffset: CGSize = .zero
  @State private var pinchStartScale: CGFloat?

  var body: some View {
    GeometryReader { proxy in
      let canvasSize = proxy.size
      let effectiveScale = max(0.5, min(6.0, zoomScale))

      Image(nsImage: image)
        .resizable()
        .scaledToFit()
        .frame(maxWidth: max(1, canvasSize.width - 32), maxHeight: max(1, canvasSize.height - 32))
        .scaleEffect(effectiveScale)
        .offset(effectiveScale > 1.01 ? offset : .zero)
        .frame(width: canvasSize.width, height: canvasSize.height)
        .contentShape(Rectangle())
        .gesture(
          MagnifyGesture()
            .onChanged { value in
              let base = pinchStartScale ?? zoomScale
              if pinchStartScale == nil { pinchStartScale = base }
              let clamped = max(0.5, min(6.0, base * value.magnification))
              zoomScale = clamped
              if clamped <= 1.01 {
                offset = .zero
                dragStartOffset = .zero
              } else {
                offset = clampedOffset(offset, scale: clamped, canvasSize: canvasSize)
              }
            }
            .onEnded { _ in
              pinchStartScale = nil
              if zoomScale <= 1.01 {
                offset = .zero
                dragStartOffset = .zero
              } else {
                offset = clampedOffset(offset, scale: zoomScale, canvasSize: canvasSize)
                dragStartOffset = offset
              }
            }
        )
        .simultaneousGesture(
          DragGesture()
            .onChanged { value in
              guard zoomScale > 1.01 else { return }
              let proposed = CGSize(
                width: dragStartOffset.width + value.translation.width,
                height: dragStartOffset.height + value.translation.height
              )
              offset = clampedOffset(proposed, scale: zoomScale, canvasSize: canvasSize)
            }
            .onEnded { _ in
              guard zoomScale > 1.01 else {
                offset = .zero
                dragStartOffset = .zero
                return
              }
              dragStartOffset = offset
            }
        )
        .onTapGesture(count: 2) {
          withAnimation(.easeOut(duration: 0.2)) {
            if zoomScale > 1.05 {
              zoomScale = 1.0
              offset = .zero
              dragStartOffset = .zero
            } else {
              zoomScale = 2.5
            }
          }
        }
        .onChange(of: zoomScale) { _, newScale in
          if newScale <= 1.01 {
            offset = .zero
            dragStartOffset = .zero
          } else {
            offset = clampedOffset(offset, scale: newScale, canvasSize: canvasSize)
            dragStartOffset = offset
          }
        }
    }
    .clipped()
  }

  private func clampedOffset(
    _ proposed: CGSize,
    scale: CGFloat,
    canvasSize: CGSize
  ) -> CGSize {
    let maxX = max(0, (canvasSize.width * (scale - 1)) / 2 + 40)
    let maxY = max(0, (canvasSize.height * (scale - 1)) / 2 + 40)
    return CGSize(
      width: min(max(proposed.width, -maxX), maxX),
      height: min(max(proposed.height, -maxY), maxY)
    )
  }
}

private extension CGFloat {
  var roundedToQuarter: CGFloat {
    (self * 4).rounded() / 4
  }
}

// MARK: - Code Blocks

struct MacHighlightedCodeBlock: View {
  nonisolated static let collapseLineThreshold = 18
  nonisolated static let collapseCharacterThreshold = 1_800

  nonisolated struct Preview: Equatable, Sendable {
    let displayedContent: String
    let isLong: Bool
    let lineCount: Int
    let toggleLabel: String
  }

  nonisolated static func preview(
    for content: String,
    isExpanded: Bool,
    isStreaming: Bool = false
  ) -> Preview {
    let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > collapseLineThreshold
    let exceedsCharacters = content.count > collapseCharacterThreshold
    let isLong = exceedsLines || exceedsCharacters

    let displayedContent: String
    if isLong, !isExpanded, !isStreaming {
      let lineCapped = exceedsLines
        ? lines.prefix(collapseLineThreshold).joined(separator: "\n")
        : content
      displayedContent = lineCapped.count > collapseCharacterThreshold
        ? String(lineCapped.prefix(collapseCharacterThreshold))
        : lineCapped
    } else {
      displayedContent = content
    }

    let toggleLabel: String
    if isExpanded {
      toggleLabel = "Show less"
    } else if exceedsLines {
      toggleLabel = "Show all \(lines.count) lines"
    } else {
      toggleLabel = "Show all"
    }

    return Preview(
      displayedContent: displayedContent,
      isLong: isLong,
      lineCount: lines.count,
      toggleLabel: toggleLabel
    )
  }

  let language: String?
  let content: String
  var isStreaming = false
  var textSize: CGFloat = 15
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @Environment(\.macTranscriptFind) private var findContext
  @AppStorage("byokchat.codeBlock.wordWrap") private var wordWrap = false
  @AppStorage("byokchat.codeBlock.showLineNumbers") private var showLineNumbers = true
  @State private var isExpanded = false
  @State private var showPreview = false
  @State private var showFullScreen = false
  @State private var copied = false
  @State private var isCardHovered = false

  private var artifactKind: MacArtifactPreviewSupport.Kind? {
    guard !isStreaming else { return nil }
    return MacArtifactPreviewSupport.kind(for: language, content: content)
  }

  private var codeFontSize: CGFloat {
    max(11, textSize - 2)
  }

  private var languageLabel: String {
    let value = language?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return value.isEmpty ? "code" : value.lowercased()
  }

  private struct CodeContentKey: Hashable {
    let displayedContent: String
    let language: String?
    let isStreaming: Bool
    let fontSizeTenths: Int
    let displayLineNumbers: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
    let findQuery: String
    let activeFindOccurrence: Int?
    let activeFindScrollToken: UUID?
  }

  var body: some View {
    let autoExpandedForFind = !isExpanded
      && !isStreaming
      && !findQuery.isEmpty
      && MacTranscriptFindSupport.containsMatch(in: content, query: findQuery)
    let preview = Self.preview(
      for: content,
      isExpanded: isExpanded || autoExpandedForFind,
      isStreaming: isStreaming
    )
    let displayLineNumbers = showLineNumbers && preview.lineCount >= 2
    let themeID = MacThemeFoundation.store.effectiveThemeID(
      hasPro: MacPurchaseStore.manager.hasPro
    )
    let codeContentKey = CodeContentKey(
      displayedContent: preview.displayedContent,
      language: language,
      isStreaming: isStreaming,
      fontSizeTenths: Int((codeFontSize * 10).rounded()),
      displayLineNumbers: displayLineNumbers,
      isDark: colorScheme == .dark,
      themeID: themeID,
      findQuery: findQuery,
      activeFindOccurrence: activeFindOccurrence,
      activeFindScrollToken: activeFindOccurrence != nil ? findContext.scrollToken : nil
    )

    let isCollapsedLong = !showPreview && preview.isLong && !isExpanded && !isStreaming && !autoExpandedForFind
    let showSecondaryControls = isCardHovered

    VStack(spacing: 0) {
      HStack(spacing: 4) {
        Text(languageLabel)
          .font(.system(size: 11.5, weight: .medium, design: .monospaced))
          .foregroundStyle(theme.textMuted)
        if isStreaming {
          Text("· streaming")
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(theme.textMuted.opacity(0.70))
        } else if showPreview, artifactKind != nil {
          Text("· preview")
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(theme.accent)
        }
        Spacer(minLength: 8)
        if artifactKind != nil {
          Button {
            withAnimation(.easeOut(duration: 0.16)) {
              showPreview.toggle()
            }
          } label: {
            Image(systemName: showPreview ? "chevron.left.forwardslash.chevron.right" : "eye")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(showPreview ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(showPreview ? "Show code" : "Preview sandboxed artifact")
          .accessibilityLabel(showPreview ? "Show code" : "Preview artifact")
        }
        if !showPreview, preview.lineCount >= 2 {
          Button {
            showLineNumbers.toggle()
          } label: {
            Image(systemName: "number")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(showLineNumbers ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .opacity(showSecondaryControls ? 1 : 0)
          .allowsHitTesting(showSecondaryControls)
          .help(showLineNumbers ? "Hide line numbers" : "Show line numbers")
          .accessibilityLabel(showLineNumbers ? "Hide line numbers" : "Show line numbers")
        }
        if !showPreview {
          Button {
            wordWrap.toggle()
          } label: {
            Image(systemName: "arrow.turn.down.left")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(wordWrap ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .opacity(showSecondaryControls ? 1 : 0)
          .allowsHitTesting(showSecondaryControls)
          .help(wordWrap ? "Disable word wrap" : "Wrap long lines")
          .accessibilityLabel(wordWrap ? "Disable word wrap" : "Wrap long lines")
        }
        if !isStreaming {
          Button("Open", systemImage: "arrow.up.left.and.arrow.down.right") {
            showFullScreen = true
          }
          .labelStyle(.iconOnly)
          .font(.system(size: 11.5, weight: .semibold))
          .foregroundStyle(theme.textMuted)
          .buttonStyle(MacIconButtonStyle())
          .opacity(showSecondaryControls ? 1 : 0)
          .allowsHitTesting(showSecondaryControls)
          .help("Open code")
        }
        Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
          copyCode()
        }
        .labelStyle(.iconOnly)
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(copied ? theme.accent : theme.textMuted)
        .buttonStyle(MacIconButtonStyle())
        .opacity(isCardHovered || copied ? 1 : 0.78)
        .help(copied ? "Copied" : "Copy code")
      }
      .padding(.horizontal, 12)
      .frame(minHeight: 34)
      .background(theme.surface.opacity(colorScheme == .dark ? 0.55 : 0.65))
      .animation(.easeOut(duration: 0.14), value: isCardHovered)

      Rectangle()
        .fill(theme.separator.opacity(0.45))
        .frame(height: 0.5)

      if showPreview, let artifactKind {
        MacSandboxedArtifactWebView(
          content: content,
          kind: artifactKind,
          isInline: true
        )
        .frame(maxWidth: .infinity)
        .frame(height: artifactKind == .svg ? 240 : 320)
      } else {
        Group {
          if wordWrap {
            codeBody(preview: preview, displayLineNumbers: displayLineNumbers, wrapped: true)
              .frame(maxWidth: .infinity, alignment: .leading)
          } else {
            MacHorizontalPassthroughScrollView(
              showsHorizontalIndicator: true,
              contentKey: codeContentKey
            ) {
              codeBody(preview: preview, displayLineNumbers: displayLineNumbers, wrapped: false)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }
        .overlay(alignment: .bottom) {
          if isCollapsedLong {
            LinearGradient(
              colors: [theme.codeSurface.opacity(0), theme.codeSurface],
              startPoint: .top,
              endPoint: .bottom
            )
            .frame(height: 40)
            .allowsHitTesting(false)
          }
        }
      }

      if !showPreview, preview.isLong && !isStreaming && !autoExpandedForFind {
        Rectangle()
          .fill(theme.separator.opacity(0.45))
          .frame(height: 0.5)
        Button {
          isExpanded.toggle()
        } label: {
          Label(
            preview.toggleLabel,
            systemImage: isExpanded ? "chevron.up" : "chevron.down"
          )
          .font(.caption.weight(.medium))
          .frame(maxWidth: .infinity)
          .frame(height: 34)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.textMuted)
      }
    }
    .background(theme.codeSurface)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(theme.separator.opacity(0.85), lineWidth: 0.75)
    }
    .onHover { isCardHovered = $0 }
    .sheet(isPresented: $showFullScreen) {
      MacFullScreenCodeView(
        language: language,
        content: content,
        fontSize: codeFontSize
      )
    }
  }

  @ViewBuilder
  private func codeBody(
    preview: Preview,
    displayLineNumbers: Bool,
    wrapped: Bool
  ) -> some View {
    if isStreaming {
      MacPlainCodeLinesView(
        code: preview.displayedContent,
        fontSize: codeFontSize,
        showLineNumbers: displayLineNumbers,
        wrapped: wrapped,
        textColor: theme.textPrimary,
        gutterColor: theme.textMuted.opacity(0.38)
      )
      .padding(.horizontal, 14)
      .padding(.vertical, 13)
    } else {
      MacHighlightedCodeText(
        code: preview.displayedContent,
        language: language,
        colorScheme: colorScheme,
        fontSize: codeFontSize,
        showLineNumbers: displayLineNumbers,
        wrapped: wrapped,
        findQuery: findQuery,
        activeFindOccurrence: activeFindOccurrence,
        accentColor: theme.accent,
        textColor: theme.textPrimary,
        gutterColor: theme.textMuted.opacity(0.38)
      )
      .padding(.horizontal, 14)
      .padding(.vertical, 13)
    }
  }

  private func copyCode() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(content, forType: .string)
    copied = true
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(1.2))
      copied = false
    }
  }
}

private struct MacPlainCodeLinesView: View {
  let code: String
  let fontSize: CGFloat
  let showLineNumbers: Bool
  let wrapped: Bool
  let textColor: Color
  let gutterColor: Color

  var body: some View {
    let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
    let resolvedSize = CGFloat(Int(fontSize.rounded()))
    let codeLineSpacing = round(resolvedSize * 0.30)
    let gutterWidth = max(20, CGFloat(String(lines.count).count) * (resolvedSize * 0.65) + 4)
    let codeFont = Font.system(size: resolvedSize, design: .monospaced)

    if showLineNumbers && wrapped {
      VStack(alignment: .leading, spacing: codeLineSpacing) {
        ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
          HStack(alignment: .top, spacing: 0) {
            Text("\(idx + 1)")
              .font(codeFont)
              .monospacedDigit()
              .foregroundStyle(gutterColor)
              .frame(width: gutterWidth, alignment: .trailing)
              .padding(.trailing, 14)
              .textSelection(.disabled)
            Text(line.isEmpty ? " " : String(line))
              .font(codeFont)
              .lineSpacing(codeLineSpacing)
              .foregroundStyle(textColor)
              .fixedSize(horizontal: false, vertical: true)
              .frame(maxWidth: .infinity, alignment: .leading)
              .textSelection(.enabled)
          }
        }
      }
    } else if showLineNumbers {
      let gutter = (1...max(1, lines.count)).map(String.init).joined(separator: "\n")
      HStack(alignment: .top, spacing: 0) {
        Text(gutter)
          .font(codeFont)
          .monospacedDigit()
          .lineSpacing(codeLineSpacing)
          .multilineTextAlignment(.trailing)
          .foregroundStyle(gutterColor)
          .fixedSize(horizontal: true, vertical: true)
          .frame(minWidth: gutterWidth, alignment: .trailing)
          .padding(.trailing, 14)
          .textSelection(.disabled)

        Text(code)
          .font(codeFont)
          .lineSpacing(codeLineSpacing)
          .foregroundStyle(textColor)
          .fixedSize(horizontal: true, vertical: true)
          .textSelection(.enabled)
      }
    } else {
      Text(code)
        .font(codeFont)
        .lineSpacing(codeLineSpacing)
        .foregroundStyle(textColor)
        .fixedSize(horizontal: !wrapped, vertical: true)
        .textSelection(.enabled)
    }
  }
}

private struct MacHighlightedCodeText: View {
  private struct RenderKey: Equatable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
  }

  let code: String
  let language: String?
  let colorScheme: ColorScheme
  var fontSize: CGFloat = 13
  var showLineNumbers: Bool = false
  var wrapped: Bool = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil
  var accentColor: Color = .accentColor
  var textColor: Color = .primary
  var gutterColor: Color = .secondary

  @State private var highlighted: AttributedString?
  @State private var highlightedKey: RenderKey?

  var body: some View {
    let key = renderKey
    let resolvedSize = CGFloat(Int(fontSize.rounded()))
    let codeLineSpacing = round(resolvedSize * 0.30)
    let rawResolved = (highlightedKey == key ? highlighted : nil)
      ?? MacSyntaxHighlighting.shared.cached(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: resolvedSize
      )
    let baseAttributed: AttributedString = {
      var attr = rawResolved ?? {
        var plain = AttributedString(code)
        plain.font = .system(size: resolvedSize, design: .monospaced)
        plain.foregroundColor = textColor
        return plain
      }()
      if !findQuery.isEmpty {
        attr = MacTranscriptFindSupport.applyHighlights(
          to: attr,
          query: findQuery,
          highlightColor: accentColor.opacity(colorScheme == .dark ? 0.34 : 0.24),
          activeColor: accentColor.opacity(colorScheme == .dark ? 0.62 : 0.48),
          activeOccurrence: activeFindOccurrence
        )
      }
      return attr
    }()

    let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
    let gutterWidth = max(20, CGFloat(String(lines.count).count) * (resolvedSize * 0.65) + 4)
    let codeFont = Font.system(size: resolvedSize, design: .monospaced)

    let activeRelativeY: CGFloat = {
      guard let activeFindOccurrence, !findQuery.isEmpty else { return 0.5 }
      return MacTranscriptFindSupport.relativeVerticalOffset(
        forOccurrence: activeFindOccurrence,
        query: findQuery,
        in: code
      )
    }()

    Group {
      if showLineNumbers && wrapped {
        let attributedLines = splitAttributedLines(baseAttributed)
        VStack(alignment: .leading, spacing: codeLineSpacing) {
          ForEach(Array(attributedLines.enumerated()), id: \.offset) { idx, lineAttr in
            HStack(alignment: .top, spacing: 0) {
              Text("\(idx + 1)")
                .font(codeFont)
                .monospacedDigit()
                .foregroundStyle(gutterColor)
                .frame(width: gutterWidth, alignment: .trailing)
                .padding(.trailing, 14)
                .textSelection(.disabled)
              Text(lineAttr.characters.isEmpty ? AttributedString(" ") : lineAttr)
                .font(codeFont)
                .lineSpacing(codeLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            }
          }
        }
      } else if showLineNumbers {
        let gutter = (1...max(1, lines.count)).map(String.init).joined(separator: "\n")
        HStack(alignment: .top, spacing: 0) {
          Text(gutter)
            .font(codeFont)
            .monospacedDigit()
            .lineSpacing(codeLineSpacing)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(gutterColor)
            .fixedSize(horizontal: true, vertical: true)
            .frame(minWidth: gutterWidth, alignment: .trailing)
            .padding(.trailing, 14)
            .textSelection(.disabled)

          Text(baseAttributed)
            .lineSpacing(codeLineSpacing)
            .fixedSize(horizontal: true, vertical: true)
            .textSelection(.enabled)
        }
      } else {
        Text(baseAttributed)
          .lineSpacing(codeLineSpacing)
          .fixedSize(horizontal: !wrapped, vertical: true)
          .textSelection(.enabled)
      }
    }
    .macTranscriptFindScrollTarget(
      isActive: activeFindOccurrence != nil && !findQuery.isEmpty,
      relativeY: activeRelativeY
    )
    .task(id: key) {
      if let cached = MacSyntaxHighlighting.shared.cached(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: fontSize
      ) {
        highlighted = cached
        highlightedKey = key
        return
      }
      let rendered = await MacSyntaxHighlighting.shared.render(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: fontSize
      )
      guard !Task.isCancelled else { return }
      highlighted = rendered
      highlightedKey = rendered != nil ? key : nil
    }
  }

  private var renderKey: RenderKey {
    RenderKey(
      code: code,
      language: language,
      isDark: colorScheme == .dark,
      fontSize: Int(fontSize.rounded())
    )
  }

  private func splitAttributedLines(_ source: AttributedString) -> [AttributedString] {
    var result: [AttributedString] = []
    var start = source.startIndex
    var cursor = start
    while cursor < source.endIndex {
      if source.characters[cursor] == "\n" {
        result.append(AttributedString(source[start..<cursor]))
        start = source.index(afterCharacter: cursor)
        cursor = start
      } else {
        cursor = source.index(afterCharacter: cursor)
      }
    }
    result.append(AttributedString(source[start..<source.endIndex]))
    return result
  }
}

private final class MacSyntaxHighlightStorage: @unchecked Sendable {
  struct CacheKey: Hashable, Sendable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
  }

  private let lock = NSLock()
  private var cache: [CacheKey: AttributedString] = [:]
  private var order: [CacheKey] = []
  private let limit = 72

  func value(for key: CacheKey) -> AttributedString? {
    lock.lock()
    defer { lock.unlock() }
    return cache[key]
  }

  func insert(_ rendered: AttributedString, for key: CacheKey) {
    lock.lock()
    defer { lock.unlock() }
    if cache[key] == nil {
      order.append(key)
    }
    cache[key] = rendered
    if order.count > limit {
      cache.removeValue(forKey: order.removeFirst())
    }
  }
}

private actor MacSyntaxHighlighting {
  static let shared = MacSyntaxHighlighting()

  private nonisolated let storage = MacSyntaxHighlightStorage()
  private var highlighter: Highlighter?
  private var configuredTheme: String?
  private var configuredFontSize: Int?

  nonisolated func cached(
    code: String,
    language: String?,
    isDark: Bool,
    fontSize: CGFloat = 13
  ) -> AttributedString? {
    storage.value(
      for: MacSyntaxHighlightStorage.CacheKey(
        code: code,
        language: language,
        isDark: isDark,
        fontSize: Int(fontSize.rounded())
      )
    )
  }

  func render(
    code: String,
    language: String?,
    isDark: Bool,
    fontSize: CGFloat = 13
  ) -> AttributedString? {
    guard !Task.isCancelled else { return nil }
    let roundedSize = Int(fontSize.rounded())
    let key = MacSyntaxHighlightStorage.CacheKey(
      code: code,
      language: language,
      isDark: isDark,
      fontSize: roundedSize
    )
    if let cached = storage.value(for: key) { return cached }

    if highlighter == nil {
      highlighter = Highlighter()
    }
    guard let highlighter else { return nil }

    let themeName = isDark ? "github-dark" : "github"
    if configuredTheme != themeName || configuredFontSize != roundedSize {
      _ = highlighter.setTheme(
        themeName,
        withFont: "Menlo-Regular",
        ofSize: CGFloat(roundedSize)
      )
      configuredTheme = themeName
      configuredFontSize = roundedSize
    }

    guard !Task.isCancelled else { return nil }
    let normalizedLanguage = normalize(language)
    guard let value = highlighter.highlight(code, as: normalizedLanguage) else { return nil }

    let mutable = NSMutableAttributedString(attributedString: value)
    let fullRange = NSRange(location: 0, length: mutable.length)
    mutable.removeAttribute(.backgroundColor, range: fullRange)
    mutable.removeAttribute(.paragraphStyle, range: fullRange)
    applySystemMonospacedFont(to: mutable, size: CGFloat(roundedSize))
    if normalizedLanguage == "diff" {
      applyDiffLineTinting(to: mutable, isDark: isDark)
    }
    let rendered = AttributedString(mutable)
    storage.insert(rendered, for: key)
    return rendered
  }

  private func applySystemMonospacedFont(to attributed: NSMutableAttributedString, size: CGFloat) {
    let baseFont = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    let boldFont = NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
    let italicDescriptor = baseFont.fontDescriptor.withSymbolicTraits(.italic)
    let italicFont = NSFont(descriptor: italicDescriptor, size: size) ?? baseFont
    let boldItalicDescriptor = boldFont.fontDescriptor.withSymbolicTraits(.italic)
    let boldItalicFont = NSFont(descriptor: boldItalicDescriptor, size: size) ?? boldFont

    let fullRange = NSRange(location: 0, length: attributed.length)
    attributed.enumerateAttribute(.font, in: fullRange, options: []) { value, range, _ in
      let traits = (value as? NSFont)?.fontDescriptor.symbolicTraits ?? []
      let isBold = traits.contains(.bold)
      let isItalic = traits.contains(.italic)
      let replacement: NSFont = switch (isBold, isItalic) {
      case (true, true): boldItalicFont
      case (true, false): boldFont
      case (false, true): italicFont
      case (false, false): baseFont
      }
      attributed.addAttribute(.font, value: replacement, range: range)
    }
  }

  private func applyDiffLineTinting(to attributed: NSMutableAttributedString, isDark: Bool) {
    let nsString = attributed.string as NSString
    var location = 0
    while location < nsString.length {
      let lineRange = nsString.lineRange(for: NSRange(location: location, length: 0))
      let line = nsString.substring(with: lineRange)
      if line.hasPrefix("+") && !line.hasPrefix("+++") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemGreen.withAlphaComponent(isDark ? 0.18 : 0.13),
          range: lineRange
        )
      } else if line.hasPrefix("-") && !line.hasPrefix("---") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemRed.withAlphaComponent(isDark ? 0.18 : 0.13),
          range: lineRange
        )
      } else if line.hasPrefix("@@") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemBlue.withAlphaComponent(isDark ? 0.15 : 0.09),
          range: lineRange
        )
      }
      location = lineRange.location + lineRange.length
    }
  }

  private func normalize(_ language: String?) -> String? {
    guard let value = language?.lowercased(), !value.isEmpty else { return nil }
    switch value {
    case "text", "txt", "plaintext", "plain": return nil
    case "js": return "javascript"
    case "ts": return "typescript"
    case "py": return "python"
    case "rb": return "ruby"
    case "sh", "shell", "zsh": return "bash"
    case "objc", "objective-c": return "objectivec"
    case "c++", "cplusplus": return "cpp"
    case "c#": return "csharp"
    case "html": return "xml"
    case "patch": return "diff"
    default: return value
    }
  }
}

private struct MacFullScreenCodeView: View {
  let language: String?
  let content: String
  var fontSize: CGFloat = 13

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @AppStorage("byokchat.codeBlock.wordWrap") private var wordWrap = false
  @AppStorage("byokchat.codeBlock.showLineNumbers") private var showLineNumbers = true
  @State private var showPreview = false

  private var artifactKind: MacArtifactPreviewSupport.Kind? {
    MacArtifactPreviewSupport.kind(for: language, content: content)
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        Text(language?.uppercased() ?? "CODE")
          .font(.headline.monospaced())
          .foregroundStyle(theme.textPrimary)
        if showPreview, artifactKind != nil {
          Text("SANDBOXED PREVIEW")
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(theme.accent)
        }
        Spacer()
        if artifactKind != nil {
          Button {
            withAnimation(.easeOut(duration: 0.16)) {
              showPreview.toggle()
            }
          } label: {
            Image(systemName: showPreview ? "chevron.left.forwardslash.chevron.right" : "eye")
              .foregroundStyle(showPreview ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(showPreview ? "Show code" : "Preview sandboxed artifact")
        }
        if !showPreview {
          Button {
            showLineNumbers.toggle()
          } label: {
            Image(systemName: "number")
              .foregroundStyle(showLineNumbers ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(showLineNumbers ? "Hide line numbers" : "Show line numbers")
          Button {
            wordWrap.toggle()
          } label: {
            Image(systemName: "arrow.turn.down.left")
              .foregroundStyle(wordWrap ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(wordWrap ? "Disable word wrap" : "Wrap long lines")
        }
        ShareLink(item: content) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share code")
        Button("Copy", systemImage: "doc.on.doc") {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(content, forType: .string)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Copy code")
        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)
      .background(theme.surface)

      Rectangle()
        .fill(theme.separator)
        .frame(height: 0.75)

      if showPreview, let artifactKind {
        MacSandboxedArtifactWebView(
          content: content,
          kind: artifactKind,
          isInline: false
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas)
      } else {
        ScrollView(wordWrap ? [.vertical] : [.horizontal, .vertical]) {
          MacHighlightedCodeText(
            code: content,
            language: language,
            colorScheme: colorScheme,
            fontSize: fontSize,
            showLineNumbers: showLineNumbers,
            wrapped: wordWrap,
            accentColor: theme.accent,
            textColor: theme.textPrimary,
            gutterColor: theme.textMuted.opacity(0.38)
          )
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(18)
        }
        .background(theme.codeSurface)
      }
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
  }
}

// MARK: - Math

@MainActor
private final class MacTranscriptBlockHeightCache {
  enum Key: Hashable {
    case displayMath(expression: String, fontSizeTenths: Int)
    case inlineMath(text: String, fontSizeTenths: Int, widthBucket: Int)
    case table(rawMarkdown: String, widthBucket: Int, fontSizeTenths: Int, rowLimit: Int?)
  }

  static let shared = MacTranscriptBlockHeightCache()

  private var values: [Key: CGFloat] = [:]
  private var order: [Key] = []
  private let limit = 512

  func height(for key: Key) -> CGFloat? {
    values[key]
  }

  func record(_ height: CGFloat, for key: Key) {
    guard height.isFinite, height > 1 else { return }
    let rounded = ceil(height)
    if let existing = values[key], abs(existing - rounded) < 0.5 {
      return
    }
    if values[key] == nil {
      order.append(key)
    }
    values[key] = rounded
    if order.count > limit {
      values.removeValue(forKey: order.removeFirst())
    }
  }
}

struct MacMathAnswerView: View {
  private struct MathContentKey: Hashable {
    let expression: String
    let fontSizeTenths: Int
    let isDark: Bool
    let themeID: MacAppThemeID
  }

  let expression: String
  var textSize: CGFloat? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @Environment(\.macTranscriptFontSize) private var transcriptFontSize
  @State private var hoverState = MacMathHoverState()

  private var resolvedFontSize: CGFloat {
    textSize ?? transcriptFontSize
  }

  private nonisolated static let topLevelDisplayEnvironments: Set<String> = [
    "equation", "equation*",
    "align", "align*",
    "gather", "gather*",
    "multline", "multline*",
    "flalign", "flalign*",
    "alignat", "alignat*",
  ]

  /// Collapses line breaks inside multi-line display blocks (such as
  /// `\begin{aligned} ... \end{aligned}`) into spaces when there are no
  /// unescaped TeX `%` line comments, and avoids wrapping standalone top-level
  /// environments (`align`, `equation`, `gather`, etc.) in `$$...$$` so MathJax
  /// does not reject nested equation structures.
  nonisolated static func renderedDisplayInput(for expression: String) -> String {
    let normalized: String
    if (expression.contains("\n") || expression.contains("\r")),
      !hasUnescapedTeXComment(in: expression)
    {
      normalized = expression
        .split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
        .joined(separator: " ")
    } else {
      normalized = expression
    }
    if isStandaloneTopLevelDisplayEnvironment(normalized.trimmingCharacters(in: .whitespacesAndNewlines)) {
      return normalized.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return "$$\(normalized)$$"
  }

  private nonisolated static func isStandaloneTopLevelDisplayEnvironment(_ text: String) -> Bool {
    guard text.hasPrefix("\\begin{") else { return false }
    let nameStart = text.index(text.startIndex, offsetBy: 7)
    guard let closeBrace = text[nameStart...].firstIndex(of: "}") else { return false }
    let envName = String(text[nameStart..<closeBrace])
    guard topLevelDisplayEnvironments.contains(envName) else { return false }
    return text.hasSuffix("\\end{\(envName)}")
  }

  private nonisolated static func hasUnescapedTeXComment(in text: String) -> Bool {
    var backslashCount = 0
    for character in text {
      if character == "\\" {
        backslashCount += 1
        continue
      }
      if character == "%", backslashCount % 2 == 0 {
        return true
      }
      backslashCount = 0
    }
    return false
  }

  var body: some View {
    let fontSizeTenths = Int((resolvedFontSize * 10).rounded())
    let themeID = MacThemeFoundation.store.effectiveThemeID(
      hasPro: MacPurchaseStore.manager.hasPro
    )
    let contentKey = MathContentKey(
      expression: expression,
      fontSizeTenths: fontSizeTenths,
      isDark: colorScheme == .dark,
      themeID: themeID
    )
    let heightKey = MacTranscriptBlockHeightCache.Key.displayMath(
      expression: expression,
      fontSizeTenths: fontSizeTenths
    )
    let cachedHeight = MacTranscriptBlockHeightCache.shared.height(for: heightKey)

    MacHorizontalPassthroughScrollView(
      showsHorizontalIndicator: true,
      allowsContentHitTesting: false,
      contentKey: contentKey
    ) {
      LaTeX(Self.renderedDisplayInput(for: expression))
        .font(NSFont.systemFont(ofSize: resolvedFontSize * 1.15))
        .blockMode(.blockViews)
        .renderingStyle(.redactedOriginal)
        .errorMode(.original)
        .imageRenderingMode(.template)
        .foregroundStyle(theme.textPrimary)
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .center)
    }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.height
    } action: { newHeight in
      guard newHeight > 1 else { return }
      MacTranscriptBlockHeightCache.shared.record(newHeight, for: heightKey)
    }
    .frame(minHeight: cachedHeight, alignment: .center)
    .overlay(alignment: .topTrailing) {
      MacMathCopyOverlayButton(expression: expression, hoverState: hoverState)
    }
    .background(
      theme.textPrimary.opacity(colorScheme == .dark ? 0.03 : 0.022),
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
    .onHover { hoverState.isHovered = $0 }
  }
}

@Observable
@MainActor
private final class MacMathHoverState {
  var isHovered = false
}

/// Isolates hover and copy feedback from `MacMathAnswerView` so moving the
/// pointer across math cards while scrolling never re-evaluates `LaTeX`,
/// without placing a full-card hit-testing layer over horizontal scroll.
private struct MacMathCopyOverlayButton: View {
  let expression: String
  let hoverState: MacMathHoverState

  @Environment(\.macAppTheme) private var theme
  @State private var copied = false

  var body: some View {
    if hoverState.isHovered || copied {
      Button {
        copyExpression()
      } label: {
        Image(systemName: copied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(copied ? theme.accent : theme.textMuted)
          .frame(width: 24, height: 24)
          .background(theme.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
              .stroke(theme.separator.opacity(0.75), lineWidth: 0.6)
          }
      }
      .buttonStyle(.plain)
      .padding(7)
      .help(copied ? "Copied LaTeX" : "Copy LaTeX")
      .accessibilityLabel(copied ? "LaTeX copied" : "Copy LaTeX")
    }
  }

  private func copyExpression() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(expression, forType: .string)
    copied = true
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(1.2))
      copied = false
    }
  }
}

// MARK: - GFM Callouts & HTML Details

struct MacCalloutAnswerView: View {
  let kind: MacCalloutKind
  let bodyText: String
  var textSize: CGFloat = 15
  var muted: Bool = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme

  private var tintColor: Color {
    switch kind {
    case .note: theme.accent
    case .tip: Color.green
    case .important: Color.purple
    case .warning: Color.orange
    case .caution: theme.destructive
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Image(systemName: kind.systemImage)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(tintColor)
        Text(kind.title)
          .font(.system(size: max(12, textSize - 2), weight: .semibold))
          .foregroundStyle(tintColor)
      }

      MacMarkdownMessageContent(
        text: bodyText,
        textSize: textSize,
        muted: muted,
        findQuery: findQuery,
        activeFindOccurrence: activeFindOccurrence
      )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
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

struct MacDetailsAnswerView: View {
  let summary: String
  let bodyText: String
  var isComplete: Bool = true
  var textSize: CGFloat = 15
  var muted: Bool = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @State private var isExpanded = false
  @State private var isHeaderHovered = false

  private var autoExpandedForFind: Bool {
    !isExpanded
      && !findQuery.isEmpty
      && MacTranscriptFindSupport.assistantMarkdownContainsMatch(bodyText, query: findQuery)
  }

  var body: some View {
    let expanded = isExpanded || autoExpandedForFind
    let summaryMatches = findQuery.isEmpty
      ? 0
      : MacTranscriptFindSupport.matchCount(in: summary, query: findQuery)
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
      return MacTranscriptFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: theme.accent.opacity(colorScheme == .dark ? 0.34 : 0.24),
        activeColor: theme.accent.opacity(colorScheme == .dark ? 0.62 : 0.48),
        activeOccurrence: summaryActiveOccurrence
      )
    }()

    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(.easeOut(duration: 0.16)) {
          isExpanded.toggle()
        }
      } label: {
        HStack(spacing: 8) {
          Image(systemName: "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(theme.textMuted)
            .rotationEffect(.degrees(expanded ? 90 : 0))

          Text(summaryDisplay)
            .font(.system(size: max(12.5, textSize - 1.5), weight: .semibold))
            .foregroundStyle(theme.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .macTranscriptFindScrollTarget(isActive: summaryActiveOccurrence != nil)

          Spacer(minLength: 8)

          if !isComplete {
            Text("STREAMING")
              .font(.system(size: 9, weight: .semibold, design: .monospaced))
              .foregroundStyle(theme.textMuted.opacity(0.75))
          }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHeaderHovered ? theme.selection.opacity(0.42) : Color.clear)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .onHover { isHeaderHovered = $0 }
      .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHeaderHovered)

      if expanded, !bodyText.isEmpty {
        Rectangle()
          .fill(theme.separator.opacity(0.65))
          .frame(height: 0.5)

        MacMarkdownMessageContent(
          text: bodyText,
          textSize: textSize,
          muted: muted,
          findQuery: findQuery,
          activeFindOccurrence: bodyActiveOccurrence
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
      }
    }
    .background(theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(theme.separator.opacity(0.85), lineWidth: 0.75)
    }
  }
}

struct MacFootnotesAnswerView: View {
  let footnotes: [MacParsedFootnote]
  var textSize: CGFloat = 15
  var muted: Bool = false
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme

  private var bodyFontSize: CGFloat {
    max(11.5, textSize - 2)
  }

  private func footnoteOffsets() -> [(start: Int, count: Int)] {
    guard !findQuery.isEmpty else {
      return Array(repeating: (0, 0), count: footnotes.count)
    }
    var result: [(start: Int, count: Int)] = []
    result.reserveCapacity(footnotes.count)
    var running = 0
    for footnote in footnotes {
      let plain = MacTranscriptFindSupport.visiblePlainText(fromInlineMarkdown: footnote.body)
      let count = MacTranscriptFindSupport.matchCount(in: plain, query: findQuery)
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
    let badgeTint = muted ? theme.textMuted : theme.accent
    let offsets = footnoteOffsets()
    VStack(alignment: .leading, spacing: 8) {
      Rectangle()
        .fill(theme.separator.opacity(0.45))
        .frame(height: 0.5)

      VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(footnotes.enumerated()), id: \.offset) { index, footnote in
          let localActive = localOccurrence(start: offsets[index].start, count: offsets[index].count)
          HStack(alignment: .top, spacing: 8) {
            Text(footnote.label)
              .font(.system(size: max(9.5, bodyFontSize - 2.5), weight: .semibold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(badgeTint)
              .padding(.horizontal, footnote.label.count > 2 ? 6 : 0)
              .frame(minWidth: 18, minHeight: 18)
              .background(badgeTint.opacity(0.13), in: Capsule())
              .padding(.top, 1)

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
    .frame(maxWidth: .infinity, alignment: .leading)
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard MacAnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        NSWorkspace.shared.open(url)
        return .handled
      }
    )
  }

  private func footnoteBodyView(
    _ body: String,
    accentColor: Color,
    localActiveOccurrence: Int?
  ) -> some View {
    let base = MacFootnoteBodyFormatter.attributedString(
      for: body,
      fontSize: bodyFontSize,
      foregroundColor: theme.textMuted,
      accentColor: accentColor,
      codeBackground: theme.textPrimary.opacity(colorScheme == .dark ? 0.09 : 0.055)
    )
    let display = findQuery.isEmpty
      ? base
      : MacTranscriptFindSupport.applyHighlights(
        to: base,
        query: findQuery,
        highlightColor: theme.accent.opacity(colorScheme == .dark ? 0.34 : 0.24),
        activeColor: theme.accent.opacity(colorScheme == .dark ? 0.62 : 0.48),
        activeOccurrence: localActiveOccurrence
      )

    return Text(display)
      .font(.system(size: bodyFontSize))
      .foregroundStyle(theme.textMuted)
      .lineSpacing(bodyFontSize * 0.36)
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .tint(accentColor)
      .macTranscriptFindScrollTarget(isActive: localActiveOccurrence != nil)
  }
}

private enum MacFootnoteBodyFormatter {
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
        guard let stringRange = Range(match.range, in: plain) else { continue }
        let matchedText = String(plain[stringRange])
        let lowered = matchedText.lowercased()
        guard lowered.hasPrefix("http://") || lowered.hasPrefix("https://") else { continue }

        let trimmedText = MacUserMessageTextSupport.trimTrailingLinkPunctuation(matchedText)
        guard let url = URL(string: trimmedText),
          MacAnswerContentParser.isValidBrowsableURL(url)
        else { continue }

        let startOffset = plain.distance(from: plain.startIndex, to: stringRange.lowerBound)
        let endOffset = startOffset + trimmedText.count
        guard endOffset > startOffset, endOffset <= plain.count else { continue }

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

// MARK: - Mermaid Diagrams

enum MacMermaidDiagramSupport {
  enum CanvasRole {
    case inlineCard
    case fullScreen
  }

  struct Analysis: Equatable, Sendable {
    let renderSource: String
    let title: String?
    let kindLabel: String
    let displayTitle: String
    let unsupportedKindName: String?
    let isEmpty: Bool

    var headerLabel: String {
      if let title, !title.isEmpty {
        return "\(kindLabel) · \(title)"
      }
      return kindLabel
    }
  }

  private struct RenderedDiagramBitmap: Sendable {
    let cgImage: CGImage
    let pointSize: CGSize
  }

  static let defaultInlineHeight: CGFloat = 180
  static let minInlineHeight: CGFloat = 110
  static let maxInlineHeight: CGFloat = 420
  static let inlineVerticalPadding: CGFloat = 20

  private final class AnalysisCache: @unchecked Sendable {
    static let shared = AnalysisCache()

    private let lock = NSLock()
    private var values: [String: Analysis] = [:]
    private var order: [String] = []
    private let limit = 128

    func value(for source: String) -> Analysis? {
      lock.lock()
      defer { lock.unlock() }
      return values[source]
    }

    func insert(_ analysis: Analysis, for source: String) {
      lock.lock()
      defer { lock.unlock() }
      if values[source] == nil {
        order.append(source)
      }
      values[source] = analysis
      if order.count > limit {
        values.removeValue(forKey: order.removeFirst())
      }
    }
  }

  /// Analyzes Mermaid source to strip leading YAML frontmatter, extract an
  /// optional title, classify the diagram type, and flag unsupported Mermaid
  /// diagram types.
  static func analyze(_ source: String) -> Analysis {
    if let cached = AnalysisCache.shared.value(for: source) {
      return cached
    }
    let (strippedSource, frontmatterTitle) = stripLeadingFrontmatter(from: source)
    let trimmed = strippedSource.trimmingCharacters(in: .whitespacesAndNewlines)
    let result: Analysis
    if trimmed.isEmpty {
      result = Analysis(
        renderSource: "",
        title: frontmatterTitle,
        kindLabel: "DIAGRAM",
        displayTitle: "Diagram",
        unsupportedKindName: nil,
        isEmpty: true
      )
    } else {
      let firstDirective = firstDiagramDirectiveLine(in: strippedSource)
      let firstToken = firstDirective?
        .split(whereSeparator: { $0.isWhitespace || $0 == ":" || $0 == "{" })
        .first
        .map { String($0).lowercased() } ?? ""

      let classification = classify(token: firstToken, line: firstDirective?.lowercased() ?? "")
      result = Analysis(
        renderSource: strippedSource,
        title: frontmatterTitle,
        kindLabel: classification.kindLabel,
        displayTitle: classification.displayTitle,
        unsupportedKindName: classification.unsupportedKindName,
        isEmpty: false
      )
    }
    AnalysisCache.shared.insert(result, for: source)
    return result
  }

  static func inlineHeight(for diagramBounds: CGRect, availableWidth: CGFloat) -> CGFloat {
    guard diagramBounds.width > 0, diagramBounds.height > 0 else {
      return defaultInlineHeight
    }
    let usableWidth = max(160, availableWidth)
    let fitScale = min(1.0, usableWidth / diagramBounds.width)
    let fittedHeight = ceil(diagramBounds.height * fitScale) + inlineVerticalPadding
    return min(max(fittedHeight, minInlineHeight), maxInlineHeight)
  }

  static func renderScale(
    for diagramSize: CGSize,
    desiredScale: CGFloat = 3.0,
    maxPixelDimension: CGFloat = 4096
  ) -> CGFloat {
    let safeDesired = max(1.0, min(desiredScale, 3.0))
    let maxDim = max(diagramSize.width, diagramSize.height)
    guard maxDim > 0 else { return safeDesired }
    return max(1.0, min(safeDesired, maxPixelDimension / maxDim))
  }

  /// Builds a `DiagramTheme` matched to the active macOS app theme palette.
  @MainActor
  static func diagramTheme(
    colorScheme: ColorScheme,
    canvas: CanvasRole
  ) -> DiagramTheme {
    let palette = MacThemeFoundation.store
      .currentTheme(hasPro: MacPurchaseStore.manager.hasPro)
      .palette

    let canvasColor: Color
    let nodeSurfaceColor: Color

    switch (canvas, colorScheme) {
    case (.inlineCard, .dark):
      canvasColor = palette.surface
      nodeSurfaceColor = palette.codeSurface
    case (.inlineCard, _):
      canvasColor = palette.surface
      nodeSurfaceColor = palette.canvas
    case (.fullScreen, .dark):
      canvasColor = palette.canvas
      nodeSurfaceColor = palette.surface
    case (.fullScreen, _):
      canvasColor = palette.canvas
      nodeSurfaceColor = palette.codeSurface
    }

    return DiagramTheme(
      background: NSColor(canvasColor),
      foreground: NSColor(palette.textPrimary),
      line: nil,
      accent: NSColor(palette.accent),
      muted: NSColor(palette.textMuted),
      surface: NSColor(nodeSurfaceColor),
      border: NSColor(palette.separator)
    )
  }

  static func flippedBitmapTransform(pixelHeight: CGFloat, scale: CGFloat) -> CGAffineTransform {
    CGAffineTransform(translationX: 0, y: pixelHeight).scaledBy(x: scale, y: -scale)
  }

  @MainActor
  static func renderImage(
    source: String,
    theme: DiagramTheme,
    desiredScale: CGFloat = 3.0
  ) async throws -> NSImage? {
    let bitmap: RenderedDiagramBitmap? = try await Task.detached(priority: .userInitiated) {
      let positioned = try MermaidRenderer.layout(source)
      guard positioned.width.isFinite, positioned.height.isFinite else {
        return nil
      }
      let pointSize = CGSize(
        width: max(1, CGFloat(positioned.width)),
        height: max(1, CGFloat(positioned.height))
      )
      let scale = renderScale(for: pointSize, desiredScale: desiredScale)
      let pixelWidth = max(1, Int((pointSize.width * scale).rounded(.up)))
      let pixelHeight = max(1, Int((pointSize.height * scale).rounded(.up)))
      let bitmapInfo =
        CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
      guard let context = CGContext(
        data: nil,
        width: pixelWidth,
        height: pixelHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo
      ) else {
        return nil
      }

      if !theme.transparent {
        context.setFillColor(theme.background.cgColor)
        context.fill(
          CGRect(x: 0, y: 0, width: CGFloat(pixelWidth), height: CGFloat(pixelHeight))
        )
      }

      // DiagramRenderer assumes a top-left coordinate system (y=0 at top,
      // matching UIKit and BeautifulMermaid's macOS MermaidView).
      // BeautifulMermaid 1.0.4's macOS MermaidImageRenderer renders into an
      // unflipped CGBitmapContext, mirroring diagrams vertically.
      context.concatenate(
        flippedBitmapTransform(pixelHeight: CGFloat(pixelHeight), scale: scale)
      )

      let renderer = DiagramRenderer(theme: theme)
      renderer.render(positioned, in: context, bounds: CGRect(origin: .zero, size: pointSize))

      guard let cgImage = context.makeImage() else {
        return nil
      }
      return RenderedDiagramBitmap(cgImage: cgImage, pointSize: pointSize)
    }.value

    guard let bitmap else { return nil }
    return NSImage(cgImage: bitmap.cgImage, size: bitmap.pointSize)
  }

  @MainActor
  static func pngData(from image: NSImage) -> Data? {
    var proposedRect = CGRect(origin: .zero, size: image.size)
    if let cgImage = image.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) {
      let rep = NSBitmapImageRep(cgImage: cgImage)
      return rep.representation(using: .png, properties: [:])
    }
    guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff)
    else { return nil }
    return rep.representation(using: .png, properties: [:])
  }

  static func suggestedFilename(for title: String) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
    let cleaned = title
      .components(separatedBy: allowed.inverted)
      .joined()
      .split(whereSeparator: \.isWhitespace)
      .joined(separator: "-")
    let base = cleaned.isEmpty ? "diagram" : String(cleaned.prefix(64))
    return "\(base).png"
  }

  private struct Classification {
    let kindLabel: String
    let displayTitle: String
    let unsupportedKindName: String?
  }

  private static func classify(token: String, line: String) -> Classification {
    if token == "graph" || token.hasPrefix("flowchart") {
      return Classification(kindLabel: "FLOWCHART", displayTitle: "Flowchart", unsupportedKindName: nil)
    }
    if token.hasPrefix("sequencediagram") {
      return Classification(
        kindLabel: "SEQUENCE",
        displayTitle: "Sequence Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("statediagram") {
      return Classification(
        kindLabel: "STATE",
        displayTitle: "State Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("classdiagram") {
      return Classification(
        kindLabel: "CLASS",
        displayTitle: "Class Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("erdiagram") {
      return Classification(
        kindLabel: "ER DIAGRAM",
        displayTitle: "ER Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("xychart") {
      return Classification(kindLabel: "XY CHART", displayTitle: "XY Chart", unsupportedKindName: nil)
    }

    // Known Mermaid diagram types not supported by BeautifulMermaid 1.0.4.
    switch token {
    case "pie":
      return Classification(kindLabel: "PIE CHART", displayTitle: "Pie Chart", unsupportedKindName: "Pie charts")
    case "gantt":
      return Classification(kindLabel: "GANTT", displayTitle: "Gantt Chart", unsupportedKindName: "Gantt charts")
    case "mindmap":
      return Classification(kindLabel: "MINDMAP", displayTitle: "Mindmap", unsupportedKindName: "Mindmaps")
    case "timeline":
      return Classification(kindLabel: "TIMELINE", displayTitle: "Timeline", unsupportedKindName: "Timelines")
    case "gitgraph":
      return Classification(kindLabel: "GIT GRAPH", displayTitle: "Git Graph", unsupportedKindName: "Git graphs")
    case "journey":
      return Classification(
        kindLabel: "JOURNEY",
        displayTitle: "User Journey",
        unsupportedKindName: "User journey diagrams"
      )
    case "quadrantchart":
      return Classification(
        kindLabel: "QUADRANT",
        displayTitle: "Quadrant Chart",
        unsupportedKindName: "Quadrant charts"
      )
    case "sankey", "sankey-beta":
      return Classification(
        kindLabel: "SANKEY",
        displayTitle: "Sankey Diagram",
        unsupportedKindName: "Sankey diagrams"
      )
    case "requirementdiagram":
      return Classification(
        kindLabel: "REQUIREMENT",
        displayTitle: "Requirement Diagram",
        unsupportedKindName: "Requirement diagrams"
      )
    case "block", "block-beta":
      return Classification(
        kindLabel: "BLOCK",
        displayTitle: "Block Diagram",
        unsupportedKindName: "Block diagrams"
      )
    case "architecture", "architecture-beta":
      return Classification(
        kindLabel: "ARCHITECTURE",
        displayTitle: "Architecture Diagram",
        unsupportedKindName: "Architecture diagrams"
      )
    case "kanban":
      return Classification(
        kindLabel: "KANBAN",
        displayTitle: "Kanban Board",
        unsupportedKindName: "Kanban boards"
      )
    case "packet", "packet-beta":
      return Classification(
        kindLabel: "PACKET",
        displayTitle: "Packet Diagram",
        unsupportedKindName: "Packet diagrams"
      )
    case "radar", "radar-beta":
      return Classification(
        kindLabel: "RADAR",
        displayTitle: "Radar Chart",
        unsupportedKindName: "Radar charts"
      )
    default:
      if token.hasPrefix("c4") || line.hasPrefix("c4") {
        return Classification(
          kindLabel: "C4 DIAGRAM",
          displayTitle: "C4 Diagram",
          unsupportedKindName: "C4 diagrams"
        )
      }
      return Classification(kindLabel: "DIAGRAM", displayTitle: "Diagram", unsupportedKindName: nil)
    }
  }

  private static func stripLeadingFrontmatter(from source: String) -> (String, String?) {
    let lines = source.components(separatedBy: .newlines)
    guard let firstNonEmptyIndex = lines.firstIndex(where: {
      !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }) else {
      return (source, nil)
    }

    guard lines[firstNonEmptyIndex].trimmingCharacters(in: .whitespacesAndNewlines) == "---" else {
      return (source, nil)
    }

    var closingIndex: Int?
    var title: String?
    for index in (firstNonEmptyIndex + 1)..<lines.count {
      let trimmed = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed == "---" || trimmed == "..." {
        closingIndex = index
        break
      }
      if title == nil, trimmed.lowercased().hasPrefix("title:") {
        let rawTitle = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
        let unquoted = stripMatchingQuotes(rawTitle)
        if !unquoted.isEmpty {
          title = unquoted
        }
      }
    }

    guard let closingIndex else {
      return (source, nil)
    }

    let remainder = lines[(closingIndex + 1)...].joined(separator: "\n")
    return (remainder, title)
  }

  private static func stripMatchingQuotes(_ value: String) -> String {
    guard value.count >= 2 else { return value }
    if (value.hasPrefix("\"") && value.hasSuffix("\""))
      || (value.hasPrefix("'") && value.hasSuffix("'"))
    {
      return String(value.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return value
  }

  private static func firstDiagramDirectiveLine(in source: String) -> String? {
    var inInitDirective = false
    for rawLine in source.components(separatedBy: .newlines) {
      let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty { continue }
      if inInitDirective {
        if trimmed.contains("}%%") {
          inInitDirective = false
        }
        continue
      }
      if trimmed.hasPrefix("%%{") {
        if !trimmed.contains("}%%") {
          inInitDirective = true
        }
        continue
      }
      if trimmed.hasPrefix("%%") { continue }
      return trimmed
    }
    return nil
  }
}

private final class MacCachedMermaidRender {
  let image: NSImage
  let intrinsicSize: CGSize

  init(image: NSImage, intrinsicSize: CGSize) {
    self.image = image
    self.intrinsicSize = intrinsicSize
  }
}

@MainActor
private final class MacMermaidRasterCache {
  static let shared = MacMermaidRasterCache()

  private let storage: NSCache<NSString, MacCachedMermaidRender> = {
    let cache = NSCache<NSString, MacCachedMermaidRender>()
    cache.countLimit = 24
    cache.totalCostLimit = 32 * 1_024 * 1_024
    return cache
  }()

  func value(forKey key: String) -> MacCachedMermaidRender? {
    storage.object(forKey: key as NSString)
  }

  func insert(_ render: MacCachedMermaidRender, forKey key: String, byteCost: Int) {
    storage.setObject(render, forKey: key as NSString, cost: max(1, byteCost))
  }
}

struct MacMermaidAnswerView: View {
  let source: String
  var isComplete: Bool = true

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale
  @Environment(\.macTranscriptContentWidth) private var transcriptContentWidth
  @State private var parseError: Error?
  @State private var renderedDiagram: MacCachedMermaidRender?
  @State private var renderedCacheKey: String?
  @State private var measuredCardWidth: CGFloat = 0
  @State private var showFullScreen = false
  @State private var showSource = false
  @State private var isSourceExpanded = false
  @State private var copied = false

  private var effectiveCardWidth: CGFloat {
    if measuredCardWidth > 1 { return measuredCardWidth }
    if transcriptContentWidth > 1 { return transcriptContentWidth }
    return 560
  }

  private let collapsedLineLimit = 14
  private let collapsedCharacterLimit = 1_800

  private struct RenderTaskKey: Equatable {
    let renderSource: String
    let isComplete: Bool
    let isDark: Bool
    let themeID: String
    let scaleBucket: Int
  }

  var body: some View {
    let analysis = MacMermaidDiagramSupport.analyze(source)
    let activeThemeID = MacThemeFoundation.store
      .currentTheme(hasPro: MacPurchaseStore.manager.hasPro)
      .id.rawValue
    let scaleBucket = Int(min(2.0, max(1.0, displayScale)).rounded())
    let taskKey = RenderTaskKey(
      renderSource: analysis.renderSource,
      isComplete: isComplete,
      isDark: colorScheme == .dark,
      themeID: activeThemeID,
      scaleBucket: scaleBucket
    )
    let cacheKey = "\(activeThemeID)|\(colorScheme == .dark ? 1 : 0)|\(scaleBucket)|\(analysis.renderSource)"
    let resolvedRender = (renderedCacheKey == cacheKey ? renderedDiagram : nil)
      ?? MacMermaidRasterCache.shared.value(forKey: cacheKey)
    let canRenderDiagram = isComplete
      && !analysis.isEmpty
      && analysis.unsupportedKindName == nil
      && parseError == nil
    let availableDiagramWidth = max(160, effectiveCardWidth - 16)
    let diagramBounds = resolvedRender.map {
      CGRect(origin: .zero, size: $0.intrinsicSize)
    } ?? .zero
    let diagramHeight = MacMermaidDiagramSupport.inlineHeight(
      for: diagramBounds,
      availableWidth: availableDiagramWidth
    )
    let isScaledDown = diagramBounds.width > availableDiagramWidth * 1.15

    VStack(spacing: 0) {
      header(analysis: analysis, canRenderDiagram: canRenderDiagram)

      Divider()

      if !isComplete {
        streamingBody
      } else if analysis.isEmpty {
        Text("Empty diagram block.")
          .font(.footnote)
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(14)
      } else if let unsupportedKindName = analysis.unsupportedKindName {
        unsupportedBody(kindName: unsupportedKindName)
      } else if let parseError {
        errorBody(error: parseError)
      } else if showSource {
        collapsibleSourceBody(content: source)
      } else {
        ZStack(alignment: .bottomTrailing) {
          Group {
            if let resolvedRender {
              Image(nsImage: resolvedRender.image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
              HStack(spacing: 8) {
                ProgressView()
                  .controlSize(.small)
                Text("Rendering diagram…")
                  .font(.caption.weight(.medium))
                  .foregroundStyle(.secondary)
              }
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
          }
          .frame(height: diagramHeight)
          .padding(8)

          if isScaledDown {
            Label("Click to zoom", systemImage: "plus.magnifyingglass")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(MacDesignTokens.Colors.textMuted)
              .padding(.horizontal, 9)
              .padding(.vertical, 5)
              .background(
                MacDesignTokens.Colors.codeSurface.opacity(0.92),
                in: Capsule()
              )
              .overlay {
                Capsule()
                  .stroke(MacDesignTokens.Colors.separator, lineWidth: 0.6)
              }
              .padding(10)
              .allowsHitTesting(false)
          }
        }
        .contentShape(Rectangle())
        .onTapGesture {
          showFullScreen = true
        }
        .help("Click to open full screen and zoom")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(analysis.displayTitle). Click to open full screen and zoom.")
      }
    }
    .background(MacDesignTokens.Colors.surface)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(
          parseError != nil ? Color.red.opacity(0.45) : MacDesignTokens.Colors.separator.opacity(0.85),
          lineWidth: 0.75
        )
    }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { newWidth in
      if newWidth > 1, abs(newWidth - effectiveCardWidth) > 1 {
        measuredCardWidth = newWidth
      }
    }
    .task(id: taskKey) {
      guard isComplete, !analysis.isEmpty, analysis.unsupportedKindName == nil else { return }
      if let cached = MacMermaidRasterCache.shared.value(forKey: cacheKey) {
        renderedDiagram = cached
        renderedCacheKey = cacheKey
        parseError = nil
        return
      }
      parseError = nil
      let inlineTheme = MacMermaidDiagramSupport.diagramTheme(
        colorScheme: colorScheme,
        canvas: .inlineCard
      )
      do {
        let image = try await MacMermaidDiagramSupport.renderImage(
          source: analysis.renderSource,
          theme: inlineTheme,
          desiredScale: min(2.0, max(1.0, displayScale))
        )
        guard !Task.isCancelled else { return }
        if let image {
          let byteCost = Int(image.size.width * image.size.height * 4) * max(1, scaleBucket * scaleBucket)
          let entry = MacCachedMermaidRender(image: image, intrinsicSize: image.size)
          MacMermaidRasterCache.shared.insert(entry, forKey: cacheKey, byteCost: byteCost)
          renderedDiagram = entry
          renderedCacheKey = cacheKey
        }
      } catch {
        guard !Task.isCancelled else { return }
        parseError = error
      }
    }
    .onChange(of: source) { _, _ in
      parseError = nil
      showSource = false
      isSourceExpanded = false
    }
    .sheet(isPresented: $showFullScreen) {
      MacFullScreenMermaidView(source: source, analysis: analysis)
    }
  }

  private func header(
    analysis: MacMermaidDiagramSupport.Analysis,
    canRenderDiagram: Bool
  ) -> some View {
    HStack(spacing: 6) {
      Image(systemName: "point.3.connected.trianglepath.dotted")
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(MacDesignTokens.Colors.accent)
        .accessibilityHidden(true)

      Text(analysis.headerLabel)
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .lineLimit(1)

      if !isComplete {
        Text("STREAMING")
          .font(.system(size: 9, weight: .semibold, design: .monospaced))
          .foregroundStyle(.tertiary)
      }

      Spacer(minLength: 8)

      if canRenderDiagram {
        Button(
          showSource ? "Show Diagram" : "Show Source",
          systemImage: showSource ? "eye" : "chevron.left.forwardslash.chevron.right"
        ) {
          withAnimation(.easeOut(duration: 0.18)) {
            showSource.toggle()
          }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help(showSource ? "Show diagram" : "Show Mermaid source")
      }

      Button("Open", systemImage: "arrow.up.left.and.arrow.down.right") {
        showFullScreen = true
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help("Open full screen")
      .disabled(!canRenderDiagram)

      Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
        copySource()
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help(copied ? "Copied" : "Copy Mermaid source")
    }
    .foregroundStyle(MacDesignTokens.Colors.textMuted)
    .padding(.horizontal, 11)
    .frame(minHeight: 38)
    .background(MacDesignTokens.Colors.codeSurface.opacity(0.65))
  }

  private var streamingBody: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Rendering diagram…")
          .font(.caption.weight(.medium))
          .foregroundStyle(.secondary)
      }
      if !source.isEmpty {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
        let streamingPreview = lines.count > 8
          ? "…\n" + lines.suffix(8).joined(separator: "\n")
          : source
        MacHorizontalPassthroughScrollView(
          showsHorizontalIndicator: true,
          contentKey: streamingPreview
        ) {
          Text(streamingPreview)
            .font(.system(size: 12.5, design: .monospaced))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: true, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 8)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(14)
  }

  private func unsupportedBody(kindName: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 8) {
        Image(systemName: "info.circle.fill")
          .font(.subheadline)
          .foregroundStyle(MacDesignTokens.Colors.accent)
        VStack(alignment: .leading, spacing: 2) {
          Text("\(kindName) aren’t supported for preview yet")
            .font(.subheadline.weight(.semibold))
          Text("You can still copy or inspect the Mermaid source below.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(14)

      Divider()

      collapsibleSourceBody(content: source)
    }
  }

  private func errorBody(error: Error) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 8) {
          Image(systemName: "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(Color.red)
          Text("Could not render this diagram")
            .font(.subheadline.weight(.semibold))
        }
        Text(error.localizedDescription)
          .font(.caption)
          .foregroundStyle(.secondary)
          .textSelection(.enabled)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(14)

      Divider()

      collapsibleSourceBody(content: source)
    }
  }

  @ViewBuilder
  private func collapsibleSourceBody(content: String) -> some View {
    let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > collapsedLineLimit
    let exceedsCharacters = content.count > collapsedCharacterLimit
    let isLong = exceedsLines || exceedsCharacters

    let displayedContent: String = {
      guard isLong, !isSourceExpanded else { return content }
      let lineCapped = exceedsLines ? lines.prefix(collapsedLineLimit).joined(separator: "\n") : content
      let capped = lineCapped.count > collapsedCharacterLimit
        ? String(lineCapped.prefix(collapsedCharacterLimit))
        : lineCapped
      return capped + "\n…"
    }()

    let toggleLabel: String = {
      if isSourceExpanded { return "Collapse source" }
      if exceedsLines { return "Show all \(lines.count) lines" }
      return "Show full source"
    }()

    VStack(spacing: 0) {
      MacHorizontalPassthroughScrollView(
        showsHorizontalIndicator: true,
        contentKey: displayedContent
      ) {
        Text(displayedContent)
          .font(.system(size: 13, design: .monospaced))
          .textSelection(.enabled)
          .fixedSize(horizontal: true, vertical: true)
          .padding(13)
          .frame(maxWidth: .infinity, alignment: .leading)
      }

      if isLong {
        Divider()
        Button {
          withAnimation(.easeOut(duration: 0.18)) {
            isSourceExpanded.toggle()
          }
        } label: {
          Label(
            toggleLabel,
            systemImage: isSourceExpanded ? "chevron.up" : "chevron.down"
          )
          .font(.caption.weight(.medium))
          .frame(maxWidth: .infinity)
          .frame(height: 34)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
      }
    }
  }

  private func copySource() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(source, forType: .string)
    copied = true
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(1.2))
      copied = false
    }
  }
}

private struct MacFullScreenMermaidView: View {
  private enum ViewMode {
    case diagram
    case source
  }

  private struct RenderKey: Equatable {
    let source: String
    let themeID: String
    let isDark: Bool
    let scale: Int
  }

  let source: String
  let analysis: MacMermaidDiagramSupport.Analysis

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale

  @State private var viewMode: ViewMode = .diagram
  @State private var renderedImage: NSImage?
  @State private var renderError: Error?
  @State private var isRendering = false
  @State private var zoomScale: CGFloat = 1.0
  @State private var statusBanner: String?
  @State private var statusBannerRevision = 0
  @State private var saveErrorMessage: String?
  @State private var showSharePopover = false

  private var title: String {
    if let title = analysis.title, !title.isEmpty {
      return title
    }
    return analysis.displayTitle
  }

  private var activeThemeID: String {
    MacThemeFoundation.store
      .currentTheme(hasPro: MacPurchaseStore.manager.hasPro)
      .id
      .rawValue
  }

  private var renderKey: RenderKey {
    RenderKey(
      source: analysis.renderSource,
      themeID: activeThemeID,
      isDark: colorScheme == .dark,
      scale: Int(max(displayScale, 3.0).rounded())
    )
  }

  var body: some View {
    VStack(spacing: 0) {
      toolbarBar

      Divider()

      ZStack(alignment: .bottom) {
        Group {
          if viewMode == .source {
            sourceView
          } else if let renderedImage {
            MacZoomableImageCanvas(image: renderedImage, zoomScale: $zoomScale)
          } else if let renderError {
            ContentUnavailableView {
              Label("Diagram Error", systemImage: "exclamationmark.triangle")
            } description: {
              Text(renderError.localizedDescription)
            } actions: {
              Button("View Mermaid Source") {
                viewMode = .source
              }
              .buttonStyle(MacActionButtonStyle(.primary))
            }
            .padding()
          } else if isRendering {
            VStack(spacing: 10) {
              ProgressView()
              Text("Preparing diagram…")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          } else {
            MermaidDiagramView(
              source: analysis.renderSource,
              theme: MacMermaidDiagramSupport.diagramTheme(
                colorScheme: colorScheme,
                canvas: .fullScreen
              )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(16)
          }
        }
        .background(MacDesignTokens.Colors.canvas)

        if let statusBanner {
          Label(statusBanner, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(MacDesignTokens.Colors.surface, in: Capsule())
            .overlay {
              Capsule()
                .stroke(MacDesignTokens.Colors.separator, lineWidth: 0.75)
            }
            .padding(.bottom, 18)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.18), value: statusBanner)
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .task(id: renderKey) {
      await renderDiagram()
    }
    .task(id: statusBannerRevision) {
      guard statusBannerRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.8))
      guard !Task.isCancelled else { return }
      statusBanner = nil
    }
    .alert(
      "Could Not Save Image",
      isPresented: Binding(
        get: { saveErrorMessage != nil },
        set: { if !$0 { saveErrorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { saveErrorMessage = nil }
    } message: {
      Text(saveErrorMessage ?? "Unknown error")
    }
  }

  private var toolbarBar: some View {
    HStack(spacing: 8) {
      Label(title, systemImage: "point.3.connected.trianglepath.dotted")
        .font(.headline)
        .lineLimit(1)

      Spacer()

      if viewMode == .diagram, renderedImage != nil {
        HStack(spacing: 4) {
          Button("Zoom Out", systemImage: "minus.magnifyingglass") {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = max(0.5, (zoomScale - 0.25).roundedToQuarter)
            }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(MacIconButtonStyle())
          .help("Zoom out")
          .keyboardShortcut("-", modifiers: .command)

          Button {
            withAnimation(.easeOut(duration: 0.18)) {
              zoomScale = 1.0
            }
          } label: {
            Text("\(Int((zoomScale * 100).rounded()))%")
              .font(.system(size: 11, weight: .semibold, design: .monospaced))
              .frame(minWidth: 44)
          }
          .buttonStyle(MacSecondaryButtonStyle())
          .help("Reset zoom")
          .keyboardShortcut("0", modifiers: .command)

          Button("Zoom In", systemImage: "plus.magnifyingglass") {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = min(6.0, (zoomScale + 0.25).roundedToQuarter)
            }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(MacIconButtonStyle())
          .help("Zoom in")
          .keyboardShortcut("+", modifiers: .command)
        }

        Divider()
          .frame(height: 16)
      }

      Button(
        viewMode == .diagram ? "View Source" : "View Diagram",
        systemImage: viewMode == .diagram ? "chevron.left.forwardslash.chevron.right" : "eye"
      ) {
        withAnimation(.easeOut(duration: 0.18)) {
          viewMode = viewMode == .diagram ? .source : .diagram
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help(viewMode == .diagram ? "View Mermaid source" : "View rendered diagram")

      if viewMode == .diagram, let renderedImage {
        Button("Save Image…", systemImage: "square.and.arrow.down") {
          savePNG(renderedImage)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Save image…")
      }

      Button {
        showSharePopover.toggle()
      } label: {
        Image(systemName: "square.and.arrow.up")
          .font(.system(size: 12.5, weight: .semibold))
      }
      .buttonStyle(MacIconButtonStyle())
      .popover(isPresented: $showSharePopover, arrowEdge: .bottom) {
        MacThemedActionPopoverContainer(minWidth: 200) {
          if let renderedImage {
            ShareLink(
              item: Image(nsImage: renderedImage),
              preview: SharePreview(title, image: Image(nsImage: renderedImage))
            ) {
              MacThemedPopoverActionRowLabel(
                title: "Share Image",
                systemImage: "photo"
              )
            }
            .buttonStyle(.plain)
          }
          ShareLink(item: source) {
            MacThemedPopoverActionRowLabel(
              title: "Share Mermaid Source",
              systemImage: "doc.plaintext"
            )
          }
          .buttonStyle(.plain)
          MacThemedPopoverDivider()
          MacThemedPopoverActionRow(
            title: "Copy Mermaid Source",
            systemImage: "doc.on.doc"
          ) {
            showSharePopover = false
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(source, forType: .string)
            showStatusBanner("Copied Mermaid Source")
          }
        }
        .presentationBackground(MacDesignTokens.Colors.surface)
      }
      .help("Share or copy diagram")
      .accessibilityLabel("Share or Copy Diagram")

      Button("Done") { dismiss() }
        .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
        .keyboardShortcut(.cancelAction)
    }
    .padding(14)
  }

  private var sourceView: some View {
    ScrollView([.horizontal, .vertical]) {
      Text(source)
        .font(.system(size: 13.5, design: .monospaced))
        .textSelection(.enabled)
        .fixedSize(horizontal: true, vertical: true)
        .padding(20)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func renderDiagram() async {
    renderError = nil
    isRendering = true
    let diagramTheme = MacMermaidDiagramSupport.diagramTheme(
      colorScheme: colorScheme,
      canvas: .fullScreen
    )
    let desiredScale = max(displayScale, 3.0)
    do {
      let image = try await MacMermaidDiagramSupport.renderImage(
        source: analysis.renderSource,
        theme: diagramTheme,
        desiredScale: desiredScale
      )
      guard !Task.isCancelled else { return }
      renderedImage = image
      isRendering = false
    } catch {
      guard !Task.isCancelled else { return }
      renderedImage = nil
      renderError = error
      isRendering = false
    }
  }

  private func savePNG(_ image: NSImage) {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.png]
    panel.canCreateDirectories = true
    panel.nameFieldStringValue = MacMermaidDiagramSupport.suggestedFilename(for: title)
    guard panel.runModal() == .OK, let destination = panel.url else { return }
    do {
      guard let data = MacMermaidDiagramSupport.pngData(from: image) else {
        throw CocoaError(.fileWriteUnknown)
      }
      try data.write(to: destination, options: .atomic)
      showStatusBanner("Saved PNG Image")
    } catch {
      saveErrorMessage = error.localizedDescription
    }
  }

  private func showStatusBanner(_ message: String) {
    statusBanner = message
    statusBannerRevision += 1
  }
}
