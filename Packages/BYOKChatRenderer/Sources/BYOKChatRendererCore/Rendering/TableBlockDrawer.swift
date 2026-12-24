import CoreGraphics
import Foundation

/// Shared CoreGraphics/CoreText table canvas painter eliminating `rows × cols` nested views.
/// Expects a **flipped** (top-left origin, y-down) `CGContext`.
public enum TableBlockDrawer {
  public static func drawTable(
    _ data: TableLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    let fullRect = CGRect(
      x: 0,
      y: 0,
      width: data.totalGridWidth,
      height: data.totalGridHeight
    )

    context.saveGState()
    // Base surface
    context.setFillColor(theme.surfaceRGBA.cgColor)
    context.fill(fullRect)

    // Header row background
    if let headerHeight = data.rowHeights.first, headerHeight > 0 {
      context.setFillColor(theme.codeBackgroundRGBA.cgColor)
      context.fill(CGRect(x: 0, y: 0, width: data.totalGridWidth, height: headerHeight))
    }

    // Subtle alternating row shading on odd body rows
    let altTint = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.035 : 0.025).cgColor
    for (bodyIndex, _) in data.bodyRows.enumerated() where bodyIndex % 2 == 1 {
      let rowIndex = bodyIndex + 1
      guard rowIndex < data.rowOriginsY.count, rowIndex < data.rowHeights.count else { continue }
      context.setFillColor(altTint)
      context.fill(
        CGRect(
          x: 0,
          y: data.rowOriginsY[rowIndex],
          width: data.totalGridWidth,
          height: data.rowHeights[rowIndex]
        )
      )
    }

    // Horizontal grid lines
    context.setStrokeColor(theme.borderRGBA.withAlpha(0.75).cgColor)
    context.setLineWidth(0.5)
    for rowIndex in 1..<data.rowOriginsY.count {
      let y = data.rowOriginsY[rowIndex]
      context.move(to: CGPoint(x: 0, y: y))
      context.addLine(to: CGPoint(x: data.totalGridWidth, y: y))
    }

    // Vertical column dividers
    var xCursor: CGFloat = 0
    for colIndex in 0..<max(data.columnWidths.count - 1, 0) {
      xCursor += data.columnWidths[colIndex]
      context.move(to: CGPoint(x: xCursor, y: 0))
      context.addLine(to: CGPoint(x: xCursor, y: data.totalGridHeight))
    }
    context.strokePath()
    context.restoreGState()

    // Optional in-conversation find & selection highlights across header & body cells
    if !findHighlights.isEmpty {
      CoreTextBlockDrawer.drawFindHighlights(findHighlights, in: context, theme: theme)
    }
    if !selectionRects.isEmpty {
      CoreTextBlockDrawer.drawSelectionHighlights(selectionRects, in: context, theme: theme)
    }

    // Draw header cell CoreText frames & inline math
    for cell in data.headerCells {
      CoreTextBlockDrawer.drawFrame(cell.textFrame, in: context, at: cell.textOrigin)
      for placement in cell.inlineMathPlacements {
        mathProvider.draw(placement.math, in: context, at: placement.origin)
      }
    }

    // Draw body cell CoreText frames & inline math
    for row in data.bodyRows {
      for cell in row {
        CoreTextBlockDrawer.drawFrame(cell.textFrame, in: context, at: cell.textOrigin)
        for placement in cell.inlineMathPlacements {
          mathProvider.draw(placement.math, in: context, at: placement.origin)
        }
      }
    }
  }
}
