import CoreGraphics
import CoreText
import Foundation

/// Pure off-main CoreText table layout engine computing column widths, row heights,
/// and per-cell `CTFrame`s once per `(contentHash, width, fontScale, themeRevision)`.
public enum TableLayouter {
  public static let collapseRowThreshold = 12
  private static let minColumnWidth: CGFloat = 76
  private static let maxColumnWidth: CGFloat = 250
  private static let cellPaddingX: CGFloat = 12
  private static let cellPaddingY: CGFloat = 8
  public static let headerBarHeight: CGFloat = 0
  public static let footerBarHeight: CGFloat = 34

  public static func layoutTable(
    payload: TablePayload,
    displayState: BlockDisplayState = .default,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: (any MathRendererProvider)? = nil
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let columnCount = max(payload.columnCount, 1)

    let totalRowCount = payload.rows.count
    let isCollapsible = totalRowCount > collapseRowThreshold
    let displayedRows: [[[InlineRun]]] =
      (isCollapsible && !displayState.isExpanded)
      ? Array(payload.rows.prefix(collapseRowThreshold))
      : payload.rows

    let alignments: [TableColumnAlignment] = (0..<columnCount).map { col in
      col < payload.alignments.count ? payload.alignments[col] : .left
    }

    let fontSize = max(12, theme.baseFontSize * 0.90)

    // Pass 1: Measure intrinsic natural width per column so compact columns stay compact
    // while dense columns wrap cleanly and wide tables scroll horizontally.
    var columnWidths = Array(repeating: minColumnWidth, count: columnCount)

    func measureCellNaturalWidth(runs: [InlineRun], isHeader: Bool) -> CGFloat {
      let (attributed, _) = buildCellAttributedString(
        runs: runs,
        fontSize: fontSize,
        isHeader: isHeader,
        alignment: .left,
        theme: theme,
        mathProvider: mathProvider
      )
      guard attributed.length > 0 else { return minColumnWidth }
      let framesetter = CTFramesetterCreateWithAttributedString(attributed as CFAttributedString)
      var fitRange = CFRange(location: 0, length: 0)
      let natural = CTFramesetterSuggestFrameSizeWithConstraints(
        framesetter,
        CFRange(location: 0, length: attributed.length),
        nil,
        CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
        &fitRange
      )
      return ceil(natural.width) + cellPaddingX * 2 + 4
    }

    for col in 0..<columnCount {
      if col < payload.headers.count {
        let w = measureCellNaturalWidth(runs: payload.headers[col], isHeader: true)
        columnWidths[col] = max(columnWidths[col], min(w, maxColumnWidth))
      }
      for row in displayedRows where col < row.count {
        let w = measureCellNaturalWidth(runs: row[col], isHeader: false)
        columnWidths[col] = max(columnWidths[col], min(w, maxColumnWidth))
      }
    }

    // If the natural grid fits inside the card with spare room, expand columns proportionally
    // so narrow 2–3 column tables fill the card cleanly.
    var totalGridWidth = columnWidths.reduce(0, +)
    if totalGridWidth < cardWidth && totalGridWidth > 0 {
      let scale = cardWidth / totalGridWidth
      columnWidths = columnWidths.map { ($0 * scale).rounded(.down) }
      let remainder = cardWidth - columnWidths.reduce(0, +)
      columnWidths[columnCount - 1] += remainder
      totalGridWidth = cardWidth
    }

    // Compute x-origin per column.
    var colOriginsX: [CGFloat] = []
    colOriginsX.reserveCapacity(columnCount)
    var cursorX: CGFloat = 0
    for width in columnWidths {
      colOriginsX.append(cursorX)
      cursorX += width
    }

    // Pass 2: Build per-cell `CTFrame`s and compute exact row heights & y-offsets.
    var rowHeights: [CGFloat] = []
    var rowOriginsY: [CGFloat] = []
    var cursorY: CGFloat = 0

    // Header row
    let (headerCells, headerHeight) = layoutRow(
      cells: payload.headers,
      columnCount: columnCount,
      columnWidths: columnWidths,
      colOriginsX: colOriginsX,
      rowOriginY: cursorY,
      alignments: alignments,
      fontSize: fontSize,
      isHeader: true,
      theme: theme,
      mathProvider: mathProvider
    )
    rowOriginsY.append(cursorY)
    rowHeights.append(headerHeight)
    cursorY += headerHeight

    // Body rows
    var bodyRows: [[TableCellLayout]] = []
    bodyRows.reserveCapacity(displayedRows.count)
    for row in displayedRows {
      let (cells, rowHeight) = layoutRow(
        cells: row,
        columnCount: columnCount,
        columnWidths: columnWidths,
        colOriginsX: colOriginsX,
        rowOriginY: cursorY,
        alignments: alignments,
        fontSize: fontSize,
        isHeader: false,
        theme: theme,
        mathProvider: mathProvider
      )
      rowOriginsY.append(cursorY)
      rowHeights.append(rowHeight)
      bodyRows.append(cells)
      cursorY += rowHeight
    }

    let totalGridHeight = max(cursorY, 36)
    let footerHeight: CGFloat = isCollapsible ? footerBarHeight : 0
    let cardHeight = headerBarHeight + totalGridHeight + footerHeight
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )

    let headerTitles: [String] = (0..<columnCount).map { col -> String in
      guard col < payload.headers.count else { return "" }
      return payload.headers[col].map { run -> String in
        switch run {
        case .text(let s, _, _): s
        case .inlineCode(let c, _): c
        case .inlineMath(let latex): latex
        case .footnoteRef(_, let idx): "[\(idx)]"
        case .inlineCitation(let idx, _): "[\(idx)]"
        case .lineBreak: " "
        }
      }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .table(
        TableLayoutData(
          cardRect: cardRect,
          columnWidths: columnWidths,
          rowHeights: rowHeights,
          rowOriginsY: rowOriginsY,
          totalGridWidth: totalGridWidth,
          totalGridHeight: totalGridHeight,
          headerCells: headerCells,
          bodyRows: bodyRows,
          columnCount: columnCount,
          totalRowCount: totalRowCount,
          displayedRowCount: displayedRows.count,
          isCollapsible: isCollapsible,
          isExpanded: displayState.isExpanded,
          headerHeight: headerBarHeight,
          footerHeight: footerHeight,
          markdownText: payload.markdownText,
          tsvText: payload.tsvText,
          headerTitles: headerTitles
        )
      )
    )
  }

  private static func layoutRow(
    cells: [[InlineRun]],
    columnCount: Int,
    columnWidths: [CGFloat],
    colOriginsX: [CGFloat],
    rowOriginY: CGFloat,
    alignments: [TableColumnAlignment],
    fontSize: CGFloat,
    isHeader: Bool,
    theme: TranscriptTheme,
    mathProvider: (any MathRendererProvider)?
  ) -> ([TableCellLayout], CGFloat) {
    var builtFrames: [(SendableCTFrame, [RenderedMathLayout], String)] = []
    builtFrames.reserveCapacity(columnCount)
    var maxCellHeight: CGFloat = 34

    for col in 0..<columnCount {
      let runs = col < cells.count ? cells[col] : []
      let alignment = alignments[col]
      let (attributed, mathLayouts) = buildCellAttributedString(
        runs: runs,
        fontSize: fontSize,
        isHeader: isHeader,
        alignment: alignment,
        theme: theme,
        mathProvider: mathProvider
      )
      let innerWidth = max(columnWidths[col] - cellPaddingX * 2, 24)
      let (frame, _) = CoreTextLayouter.buildCTFrame(
        for: attributed,
        constrainedToWidth: innerWidth
      )
      builtFrames.append((frame, mathLayouts, attributed.string))
      maxCellHeight = max(maxCellHeight, frame.size.height + cellPaddingY * 2)
    }

    var layouts: [TableCellLayout] = []
    layouts.reserveCapacity(columnCount)
    for col in 0..<columnCount {
      let rect = CGRect(
        x: colOriginsX[col],
        y: rowOriginY,
        width: columnWidths[col],
        height: maxCellHeight
      )
      let textOrigin = CGPoint(
        x: rect.minX + cellPaddingX,
        y: rect.minY + cellPaddingY
      )
      let (frame, mathLayouts, plainText) = builtFrames[col]
      let placements = CoreTextLayouter.extractInlineMathPlacements(
        from: frame,
        textOrigin: textOrigin,
        inlineMathLayouts: mathLayouts
      )
      layouts.append(
        TableCellLayout(
          frameRect: rect,
          textOrigin: textOrigin,
          textFrame: frame,
          alignment: alignments[col],
          inlineMathPlacements: placements,
          plainText: plainText
        )
      )
    }

    return (layouts, maxCellHeight)
  }

  private static func buildCellAttributedString(
    runs: [InlineRun],
    fontSize: CGFloat,
    isHeader: Bool,
    alignment: TableColumnAlignment,
    theme: TranscriptTheme,
    mathProvider: (any MathRendererProvider)?
  ) -> (NSAttributedString, [RenderedMathLayout]) {
    let ctAlignment: CTTextAlignment = switch alignment {
    case .left: .left
    case .center: .center
    case .right: .right
    }
    let pStyle = CoreTextLayouter.makeParagraphStyle(
      lineSpacing: 2.5,
      paragraphSpacing: 0,
      alignment: ctAlignment
    )
    let mutable = NSMutableAttributedString()
    var mathLayouts: [RenderedMathLayout] = []
    CoreTextLayouter.appendInlineRuns(
      runs,
      to: mutable,
      baseFontSize: fontSize,
      defaultStyle: isHeader ? [.bold] : [],
      paragraphStyle: pStyle,
      textColor: theme.textPrimaryRGBA.cgColor,
      theme: theme,
      mathProvider: mathProvider,
      inlineMathLayouts: &mathLayouts
    )
    return (mutable, mathLayouts)
  }
}
