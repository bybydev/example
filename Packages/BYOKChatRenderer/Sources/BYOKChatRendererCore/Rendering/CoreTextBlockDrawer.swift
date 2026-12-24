import CoreGraphics
import CoreText
import Foundation

/// Shared CoreGraphics/CoreText painter consumed identically by UIKit (`UIView`, top-left y-down)
/// and AppKit (`NSView` with `isFlipped == true`, top-left y-down).
public enum CoreTextBlockDrawer {
  /// Draws a `SendableCTFrame` inside a **flipped** (top-left origin, y-down) `CGContext`.
  public static func drawFrame(
    _ sendableFrame: SendableCTFrame,
    in context: CGContext,
    at origin: CGPoint
  ) {
    context.saveGState()
    context.textMatrix = .identity
    context.translateBy(x: origin.x, y: origin.y + sendableFrame.size.height)
    context.scaleBy(x: 1, y: -1)
    CTFrameDraw(sendableFrame.frame, context)
    context.restoreGState()
  }

  /// Paints translucent selection highlight bands behind CoreText glyphs in flipped coordinates.
  public static func drawSelectionHighlights(
    _ rects: [CGRect],
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    guard !rects.isEmpty else { return }
    context.saveGState()
    context.setFillColor(theme.accentRGBA.withAlpha(theme.isDark ? 0.34 : 0.24).cgColor)
    for rect in rects {
      let path = CGPath(roundedRect: rect, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil)
      context.addPath(path)
      context.fillPath()
    }
    context.restoreGState()
  }

  /// Paints in-conversation find highlight bands behind CoreText glyphs in flipped coordinates.
  /// Inactive matches use soft amber; the active match uses vivid orange with a crisp border.
  public static func drawFindHighlights(
    _ highlights: [TranscriptFindHighlight],
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    guard !highlights.isEmpty else { return }
    let inactiveFill = (theme.isDark
      ? RGBA(r: 0.98, g: 0.80, b: 0.18, a: 0.30)
      : RGBA(r: 0.99, g: 0.85, b: 0.20, a: 0.42)).cgColor
    let activeFill = (theme.isDark
      ? RGBA(r: 1.0, g: 0.56, b: 0.08, a: 0.62)
      : RGBA(r: 1.0, g: 0.56, b: 0.06, a: 0.56)).cgColor
    let activeStroke = (theme.isDark
      ? RGBA(r: 1.0, g: 0.72, b: 0.24, a: 0.92)
      : RGBA(r: 0.90, g: 0.42, b: 0.02, a: 0.85)).cgColor

    context.saveGState()
    for item in highlights {
      let path = CGPath(roundedRect: item.rect, cornerWidth: 3.0, cornerHeight: 3.0, transform: nil)
      context.setFillColor(item.isActive ? activeFill : inactiveFill)
      context.addPath(path)
      context.fillPath()
      if item.isActive {
        context.setStrokeColor(activeStroke)
        context.setLineWidth(1.0)
        context.addPath(path)
        context.strokePath()
      }
    }
    context.restoreGState()
  }

  /// Paints a `.prose` block (quote bars, inline code pills, thematic rules, CoreText glyphs,
  /// strikethroughs, and baseline-aligned inline `SwaTex` math) in flipped coordinates.
  public static func drawProse(
    _ data: ProseLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    // 1. Blockquote left bars
    if !data.quoteBars.isEmpty {
      context.saveGState()
      context.setFillColor(theme.borderRGBA.withAlpha(0.95).cgColor)
      for bar in data.quoteBars {
        let path = CGPath(
          roundedRect: bar.rect,
          cornerWidth: 1.5,
          cornerHeight: 1.5,
          transform: nil
        )
        context.addPath(path)
        context.fillPath()
      }
      context.restoreGState()
    }

    // 2. Thematic break horizontal rules
    if !data.thematicRules.isEmpty {
      context.saveGState()
      context.setFillColor(theme.borderRGBA.withAlpha(0.75).cgColor)
      for rule in data.thematicRules {
        context.fill(rule.rect)
      }
      context.restoreGState()
    }

    // 3. Inline code pill backgrounds + subtle hairline border
    if !data.inlineCodePills.isEmpty {
      context.saveGState()
      let fillColor = theme.inlineCodeBackgroundRGBA.cgColor
      let strokeColor = theme.borderRGBA.withAlpha(theme.isDark ? 0.55 : 0.72).cgColor
      context.setFillColor(fillColor)
      context.setStrokeColor(strokeColor)
      context.setLineWidth(0.5)
      for pill in data.inlineCodePills {
        let radius = min(5.5, pill.rect.height * 0.28)
        let path = CGPath(
          roundedRect: pill.rect,
          cornerWidth: radius,
          cornerHeight: radius,
          transform: nil
        )
        context.addPath(path)
        context.fillPath()
        let strokeRect = pill.rect.insetBy(dx: 0.25, dy: 0.25)
        let strokePath = CGPath(
          roundedRect: strokeRect,
          cornerWidth: max(0, radius - 0.25),
          cornerHeight: max(0, radius - 0.25),
          transform: nil
        )
        context.addPath(strokePath)
        context.strokePath()
      }
      context.restoreGState()
    }

    // 3.4. Optional in-conversation find highlights
    if !findHighlights.isEmpty {
      drawFindHighlights(findHighlights, in: context, theme: theme)
    }

    // 3.5. Optional CoreText selection highlight bands
    if !selectionRects.isEmpty {
      drawSelectionHighlights(selectionRects, in: context, theme: theme)
    }

    // 4. CoreText text frame
    drawFrame(data.frame, in: context, at: data.textOrigin)

    // 5. Strikethrough segments
    if !data.strikethroughSegments.isEmpty {
      context.saveGState()
      context.setStrokeColor(theme.textSecondaryRGBA.cgColor)
      context.setLineWidth(1.0)
      for seg in data.strikethroughSegments {
        context.move(to: seg.start)
        context.addLine(to: seg.end)
      }
      context.strokePath()
      context.restoreGState()
    }

    // 6. Inline SwaTex math vector overlays
    for placement in data.inlineMathPlacements {
      mathProvider.draw(placement.math, in: context, at: placement.origin)
    }

    // 7. Inline `[1]` citation chips (centered neutral circular/capsule pills matching production)
    if !data.inlineCitationChips.isEmpty {
      let chipFont = CoreTextLayouter.systemFont(
        size: max(9.5, theme.baseFontSize * 0.66),
        style: [.bold]
      )
      let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
      let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
      let fillColor = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.14 : 0.09).cgColor
      let textColor = theme.textSecondaryRGBA.cgColor

      for chip in data.inlineCitationChips {
        let radius = chip.rect.height * 0.5
        let path = CGPath(
          roundedRect: chip.rect,
          cornerWidth: radius,
          cornerHeight: radius,
          transform: nil
        )
        context.saveGState()
        context.setFillColor(fillColor)
        context.addPath(path)
        context.fillPath()
        context.restoreGState()

        let attr = NSAttributedString(
          string: "\(chip.index)",
          attributes: [fontKey: chipFont, colorKey: textColor]
        )
        let line = CTLineCreateWithAttributedString(attr as CFAttributedString)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let textX = chip.rect.midX - width * 0.5
        let baselineY = chip.rect.midY + (ascent - descent) * 0.5

        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: textX, y: baselineY)
        context.scaleBy(x: 1, y: -1)
        CTLineDraw(line, context)
        context.restoreGState()
      }
    }
  }

  /// Paints a GFM callout/alert block (`> [!NOTE]`, `[!WARNING]`, etc.) in flipped coordinates.
  public static func drawCallout(
    _ data: CalloutLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    let accent = data.kind.accentRGBA(isDark: theme.isDark)
    let cardPath = CGPath(
      roundedRect: data.cardRect,
      cornerWidth: 10,
      cornerHeight: 10,
      transform: nil
    )

    context.saveGState()
    context.addPath(cardPath)
    context.clip()

    // Subtle tinted card background
    context.setFillColor(accent.withAlpha(theme.isDark ? 0.11 : 0.065).cgColor)
    context.fill(data.cardRect)

    // Left accent bar
    context.setFillColor(accent.cgColor)
    context.fill(data.accentBarRect)
    context.restoreGState()

    // Subtle card border
    context.saveGState()
    context.setStrokeColor(accent.withAlpha(theme.isDark ? 0.30 : 0.22).cgColor)
    context.setLineWidth(0.5)
    context.addPath(cardPath)
    context.strokePath()
    context.restoreGState()

    drawFrame(data.titleFrame, in: context, at: data.titleOrigin)
    if let body = data.body {
      drawProse(
        body,
        in: context,
        theme: theme,
        mathProvider: mathProvider,
        selectionRects: selectionRects,
        findHighlights: findHighlights
      )
    }
  }

  /// Paints a collapsible `<details><summary>` disclosure block in flipped coordinates.
  public static func drawDetails(
    _ data: DetailsLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    selectionRects: [CGRect] = [],
    summaryFindHighlights: [TranscriptFindHighlight] = [],
    bodyFindHighlights: [TranscriptFindHighlight] = []
  ) {
    let cardPath = CGPath(
      roundedRect: data.cardRect,
      cornerWidth: 10,
      cornerHeight: 10,
      transform: nil
    )

    context.saveGState()
    context.setFillColor(theme.surfaceRGBA.cgColor)
    context.addPath(cardPath)
    context.fillPath()

    context.setStrokeColor(theme.borderRGBA.withAlpha(0.75).cgColor)
    context.setLineWidth(0.5)
    context.addPath(cardPath)
    context.strokePath()

    if let dividerY = data.bodyDividerY {
      context.setFillColor(theme.borderRGBA.withAlpha(0.55).cgColor)
      context.fill(
        CGRect(
          x: data.cardRect.minX,
          y: dividerY,
          width: data.cardRect.width,
          height: 0.5
        )
      )
    }
    context.restoreGState()

    if !summaryFindHighlights.isEmpty {
      drawFindHighlights(summaryFindHighlights, in: context, theme: theme)
    }
    drawFrame(data.summaryFrame, in: context, at: data.summaryOrigin)
    if let body = data.body {
      drawProse(
        body,
        in: context,
        theme: theme,
        mathProvider: mathProvider,
        selectionRects: selectionRects,
        findHighlights: bodyFindHighlights
      )
    }
  }

  /// Paints a message-bottom `.footnotes` section in flipped coordinates.
  public static func drawFootnotes(
    _ data: FootnotesLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    context.saveGState()
    context.setFillColor(theme.borderRGBA.withAlpha(0.65).cgColor)
    context.fill(data.ruleRect)
    context.restoreGState()

    drawProse(
      data.prose,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: selectionRects,
      findHighlights: findHighlights
    )
  }

  /// Paints a right-aligned `.userBubble` block in flipped coordinates.
  public static func drawUserBubble(
    _ data: UserBubbleLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    let radius = min(data.cornerRadius, data.bubbleRect.height * 0.5)
    let bubblePath = CGPath(
      roundedRect: data.bubbleRect,
      cornerWidth: radius,
      cornerHeight: radius,
      transform: nil
    )

    context.saveGState()
    context.setFillColor(theme.userBubbleBackgroundRGBA.cgColor)
    context.addPath(bubblePath)
    context.fillPath()

    context.setStrokeColor(theme.borderRGBA.withAlpha(0.65).cgColor)
    context.setLineWidth(0.5)
    context.addPath(bubblePath)
    context.strokePath()
    context.restoreGState()

    if !findHighlights.isEmpty {
      drawFindHighlights(findHighlights, in: context, theme: theme)
    }
    if !selectionRects.isEmpty {
      drawSelectionHighlights(selectionRects, in: context, theme: theme)
    }
    drawFrame(data.frame, in: context, at: data.textOrigin)
    if let toggleFrame = data.toggleFrame, let toggleOrigin = data.toggleOrigin {
      drawFrame(toggleFrame, in: context, at: toggleOrigin)
    }
  }

  /// Paints a `.mermaidDiagram` card body (aspect-fit `CGImage` or monospace source fallback)
  /// in flipped coordinates.
  public static func drawMermaidDiagramBody(
    _ data: MermaidDiagramLayoutData,
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    context.saveGState()
    context.setFillColor(
      (data.renderedImage != nil ? theme.surfaceRGBA : theme.codeBackgroundRGBA).cgColor
    )
    context.fill(data.contentRect)
    context.restoreGState()

    if let rendered = data.renderedImage {
      let padX: CGFloat = 14
      let padY: CGFloat = 12
      let availW = max(data.contentRect.width - padX * 2, 10)
      let availH = max(data.contentRect.height - padY * 2, 10)
      let scale = min(availW / max(rendered.pointSize.width, 1), availH / max(rendered.pointSize.height, 1), 1.0)
      let drawW = rendered.pointSize.width * scale
      let drawH = rendered.pointSize.height * scale
      let drawRect = CGRect(
        x: data.contentRect.minX + (data.contentRect.width - drawW) * 0.5,
        y: data.contentRect.minY + (data.contentRect.height - drawH) * 0.5,
        width: drawW,
        height: drawH
      )
      context.saveGState()
      context.interpolationQuality = .high
      context.translateBy(x: drawRect.minX, y: drawRect.maxY)
      context.scaleBy(x: 1, y: -1)
      context.draw(rendered.image.image, in: CGRect(origin: .zero, size: drawRect.size))
      context.restoreGState()
    } else if let fallbackFrame = data.fallbackFrame, let origin = data.fallbackOrigin {
      drawFrame(fallbackFrame, in: context, at: origin)
    }
  }

  /// Paints an `.inlineImage` block (decoded CGImage, loading placeholder, or unavailable badge)
  /// in flipped coordinates.
  public static func drawInlineImage(
    _ data: InlineImageLayoutData,
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    let radius: CGFloat = data.isFailed ? 12 : 14
    let path = CGPath(
      roundedRect: data.cardRect,
      cornerWidth: radius,
      cornerHeight: radius,
      transform: nil
    )

    if let rendered = data.renderedImage {
      context.saveGState()
      context.addPath(path)
      context.clip()
      context.setFillColor(theme.surfaceRGBA.cgColor)
      context.fill(data.cardRect)
      context.interpolationQuality = .high
      context.translateBy(x: data.cardRect.minX, y: data.cardRect.maxY)
      context.scaleBy(x: 1, y: -1)
      context.draw(
        rendered.image.image,
        in: CGRect(origin: .zero, size: data.cardRect.size)
      )
      context.restoreGState()

      context.saveGState()
      context.setStrokeColor(theme.borderRGBA.withAlpha(0.8).cgColor)
      context.setLineWidth(0.75)
      context.addPath(path)
      context.strokePath()
      context.restoreGState()
      return
    }

    context.saveGState()
    context.setFillColor(theme.surfaceRGBA.cgColor)
    context.addPath(path)
    context.fillPath()
    context.setStrokeColor(theme.borderRGBA.withAlpha(0.8).cgColor)
    context.setLineWidth(0.75)
    context.addPath(path)
    context.strokePath()
    context.restoreGState()

    if data.isFailed {
      // Compact photo-unavailable glyph + label
      let iconRect = CGRect(
        x: data.cardRect.minX + 12,
        y: data.cardRect.midY - 7,
        width: 14,
        height: 14
      )
      drawPhotoGlyph(in: context, rect: iconRect, color: theme.textSecondaryRGBA.cgColor)
      if let frame = data.fallbackFrame, let origin = data.fallbackOrigin {
        drawFrame(frame, in: context, at: origin)
      }
    } else {
      let iconSize: CGFloat = 24
      let iconRect = CGRect(
        x: data.cardRect.midX - iconSize * 0.5,
        y: data.cardRect.midY - iconSize * 0.5,
        width: iconSize,
        height: iconSize
      )
      drawPhotoGlyph(
        in: context,
        rect: iconRect,
        color: theme.textSecondaryRGBA.withAlpha(0.35).cgColor
      )
    }
  }

  /// Paints a horizontal `.attachmentStrip` canvas (image thumbnails & file cards)
  /// in scroll-content flipped coordinates.
  public static func drawAttachmentStrip(
    _ data: AttachmentStripLayoutData,
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    let radius: CGFloat = 14
    for tile in data.tiles {
      let rect = tile.frame
      let path = CGPath(
        roundedRect: rect,
        cornerWidth: radius,
        cornerHeight: radius,
        transform: nil
      )

      if tile.item.isImage {
        if let thumb = tile.thumbnail {
          let imgW = max(CGFloat(thumb.image.image.width), 1)
          let imgH = max(CGFloat(thumb.image.image.height), 1)
          let fillScale = max(rect.width / imgW, rect.height / imgH)
          let drawW = imgW * fillScale
          let drawH = imgH * fillScale
          let drawRect = CGRect(
            x: rect.midX - drawW * 0.5,
            y: rect.midY - drawH * 0.5,
            width: drawW,
            height: drawH
          )

          context.saveGState()
          context.addPath(path)
          context.clip()
          context.interpolationQuality = .high
          context.translateBy(x: drawRect.minX, y: drawRect.maxY)
          context.scaleBy(x: 1, y: -1)
          context.draw(thumb.image.image, in: CGRect(origin: .zero, size: drawRect.size))
          context.restoreGState()
        } else {
          context.saveGState()
          context.setFillColor(theme.surfaceRGBA.cgColor)
          context.addPath(path)
          context.fillPath()
          context.restoreGState()

          let iconRect = CGRect(
            x: rect.midX - 11,
            y: rect.midY - 11,
            width: 22,
            height: 22
          )
          drawPhotoGlyph(
            in: context,
            rect: iconRect,
            color: theme.textSecondaryRGBA.withAlpha(0.42).cgColor
          )
        }

        context.saveGState()
        context.setStrokeColor(theme.borderRGBA.withAlpha(0.8).cgColor)
        context.setLineWidth(0.75)
        context.addPath(path)
        context.strokePath()
        context.restoreGState()
      } else {
        // File attachment tile
        context.saveGState()
        context.setFillColor(theme.surfaceRGBA.cgColor)
        context.addPath(path)
        context.fillPath()
        context.setStrokeColor(theme.borderRGBA.withAlpha(0.85).cgColor)
        context.setLineWidth(0.75)
        context.addPath(path)
        context.strokePath()
        context.restoreGState()

        let docRect = CGRect(x: rect.minX + 11, y: rect.minY + 11, width: 18, height: 22)
        drawDocumentGlyph(in: context, rect: docRect, color: theme.accentRGBA.cgColor)

        if let titleFrame = tile.titleFrame, let titleOrigin = tile.titleOrigin {
          context.saveGState()
          context.clip(
            to: CGRect(
              x: rect.minX + 10,
              y: titleOrigin.y,
              width: max(rect.width - 20, 20),
              height: 31
            )
          )
          drawFrame(titleFrame, in: context, at: titleOrigin)
          context.restoreGState()
        }
        if let subFrame = tile.subtitleFrame, let subOrigin = tile.subtitleOrigin {
          drawFrame(subFrame, in: context, at: subOrigin)
        }
      }
    }
  }

  private static func drawPhotoGlyph(in context: CGContext, rect: CGRect, color: CGColor) {
    context.saveGState()
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setLineWidth(1.25)
    context.setLineCap(.round)
    context.setLineJoin(.round)

    let outer = rect.insetBy(dx: 1, dy: 2)
    let box = CGPath(roundedRect: outer, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil)
    context.addPath(box)
    context.strokePath()

    // Sun dot
    let sunSize = max(2.2, outer.width * 0.16)
    context.fillEllipse(
      in: CGRect(
        x: outer.minX + outer.width * 0.22,
        y: outer.minY + outer.height * 0.22,
        width: sunSize,
        height: sunSize
      )
    )
    // Mountain peaks
    context.move(to: CGPoint(x: outer.minX + 1.5, y: outer.maxY - 2))
    context.addLine(to: CGPoint(x: outer.minX + outer.width * 0.36, y: outer.minY + outer.height * 0.54))
    context.addLine(to: CGPoint(x: outer.minX + outer.width * 0.56, y: outer.minY + outer.height * 0.72))
    context.addLine(to: CGPoint(x: outer.minX + outer.width * 0.74, y: outer.minY + outer.height * 0.44))
    context.addLine(to: CGPoint(x: outer.maxX - 1.5, y: outer.maxY - 2))
    context.strokePath()
    context.restoreGState()
  }

  private static func drawDocumentGlyph(in context: CGContext, rect: CGRect, color: CGColor) {
    context.saveGState()
    context.setStrokeColor(color)
    context.setLineWidth(1.4)
    context.setLineCap(.round)
    context.setLineJoin(.round)

    let fold: CGFloat = 5.5
    let path = CGMutablePath()
    path.move(to: CGPoint(x: rect.minX + 2, y: rect.minY))
    path.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 2))
    path.addLine(to: CGPoint(x: rect.minX + 2, y: rect.maxY - 2))
    path.closeSubpath()
    context.addPath(path)
    context.strokePath()

    context.move(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
    context.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY + fold))
    context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
    context.strokePath()

    let lineLeft = rect.minX + 5
    let lineRight = rect.maxX - 4
    context.move(to: CGPoint(x: lineLeft, y: rect.minY + 11))
    context.addLine(to: CGPoint(x: lineRight, y: rect.minY + 11))
    context.move(to: CGPoint(x: lineLeft, y: rect.minY + 15))
    context.addLine(to: CGPoint(x: lineRight - 3, y: rect.minY + 15))
    context.strokePath()
    context.restoreGState()
  }

  /// Paints the scrollable/wrapped code text body, optional line-number gutter, and diff
  /// line tints inside a code block's canvas view in flipped coordinates.
  public static func drawCodeBody(
    _ data: CodeBlockLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    selectionRects: [CGRect] = [],
    findHighlights: [TranscriptFindHighlight] = []
  ) {
    context.saveGState()
    context.setFillColor(theme.codeBackgroundRGBA.cgColor)
    context.fill(
      CGRect(
        x: 0,
        y: 0,
        width: data.horizontalContentWidth,
        height: data.contentHeight
      )
    )

    // 1. Diff line background tints (+ green / - red)
    if !data.diffLineTints.isEmpty {
      let addedTint = theme.isDark
        ? RGBA(r: 0.18, g: 0.55, b: 0.28, a: 0.22).cgColor
        : RGBA(r: 0.14, g: 0.65, b: 0.28, a: 0.13).cgColor
      let removedTint = theme.isDark
        ? RGBA(r: 0.72, g: 0.22, b: 0.22, a: 0.24).cgColor
        : RGBA(r: 0.85, g: 0.20, b: 0.20, a: 0.13).cgColor
      for tint in data.diffLineTints {
        context.setFillColor(tint.isAdded ? addedTint : removedTint)
        context.fill(tint.rect)
      }
    }

    // 2. Optional line-number gutter separator & right-aligned line numbers
    if data.showLineNumbers && data.gutterWidth > 0 {
      context.setFillColor(theme.borderRGBA.withAlpha(0.35).cgColor)
      context.fill(
        CGRect(
          x: data.gutterWidth - 0.5,
          y: 0,
          width: 0.5,
          height: data.contentHeight
        )
      )

      let gutterFont = CoreTextLayouter.monospaceFont(size: max(10, data.codeFontSize * 0.88))
      let gutterColor = theme.textSecondaryRGBA.withAlpha(0.65).cgColor
      let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
      let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)

      for entry in data.lineNumbers {
        let attr = NSAttributedString(
          string: "\(entry.number)",
          attributes: [fontKey: gutterFont, colorKey: gutterColor]
        )
        let line = CTLineCreateWithAttributedString(attr as CFAttributedString)
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let x = max(4, data.gutterWidth - 8 - width)

        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: x, y: entry.baselineY)
        context.scaleBy(x: 1, y: -1)
        CTLineDraw(line, context)
        context.restoreGState()
      }
    }
    context.restoreGState()

    // 2.5. Optional in-conversation find highlights & selection highlights
    if !findHighlights.isEmpty {
      drawFindHighlights(findHighlights, in: context, theme: theme)
    }
    if !selectionRects.isEmpty {
      drawSelectionHighlights(selectionRects, in: context, theme: theme)
    }

    // 3. Syntax-highlighted code CoreText frame
    drawFrame(
      data.frame,
      in: context,
      at: CGPoint(x: data.textInsets.leading, y: data.textInsets.top)
    )
  }

  /// Paints a `.displayMath` block's vector `SwaTex` display list (or raw fallback) centered
  /// without a box inside its horizontal scroll canvas in flipped coordinates.
  public static func drawDisplayMathBody(
    _ data: DisplayMathLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider()
  ) {
    if let math = data.math {
      let originX = max(4, (data.horizontalContentWidth - math.width) * 0.5)
      let originY = max(6, (data.contentHeight - math.height) * 0.5)
      mathProvider.draw(math, in: context, at: CGPoint(x: originX, y: originY))
    } else if let fallbackFrame = data.fallbackFrame {
      let originX = max(4, (data.horizontalContentWidth - fallbackFrame.size.width) * 0.5)
      let originY = max(6, (data.contentHeight - fallbackFrame.size.height) * 0.5)
      drawFrame(fallbackFrame, in: context, at: CGPoint(x: originX, y: originY))
    }
  }

  /// Paints a message status/error notice in flipped coordinates:
  /// - `.failed`: red `2.5pt` rounded left bar + primary error text + optional muted context subtitle
  /// - `.cancelled`: neutral rounded capsule with stop icon + "Stopped"
  /// - `.interrupted`: orange-bordered capsule with bolt-slash icon + label
  /// - `.streamingPlaceholder`: subtle muted activity ring + "Thinking…" / "Generating…"
  public static func drawErrorBanner(
    _ data: ErrorBannerLayoutData,
    in context: CGContext,
    theme: TranscriptTheme
  ) {
    switch data.kind {
    case .failed:
      context.saveGState()
      context.setFillColor(theme.errorAccentRGBA.withAlpha(0.72).cgColor)
      let barPath = CGPath(
        roundedRect: data.barRect,
        cornerWidth: 1.5,
        cornerHeight: 1.5,
        transform: nil
      )
      context.addPath(barPath)
      context.fillPath()
      context.restoreGState()

      drawFrame(data.frame, in: context, at: data.textOrigin)
      if let contextFrame = data.contextFrame, let contextOrigin = data.contextOrigin {
        drawFrame(contextFrame, in: context, at: contextOrigin)
      }

    case .cancelled:
      if let capsule = data.capsuleRect {
        let radius = capsule.height * 0.5
        let path = CGPath(
          roundedRect: capsule,
          cornerWidth: radius,
          cornerHeight: radius,
          transform: nil
        )
        context.saveGState()
        context.setFillColor(theme.surfaceRGBA.cgColor)
        context.addPath(path)
        context.fillPath()
        context.setStrokeColor(theme.borderRGBA.withAlpha(0.75).cgColor)
        context.setLineWidth(0.6)
        context.addPath(path)
        context.strokePath()
        context.restoreGState()
      }

      if let iconRect = data.iconRect {
        context.saveGState()
        context.setFillColor(theme.textSecondaryRGBA.cgColor)
        context.fillEllipse(in: iconRect)
        let inset = iconRect.width * 0.30
        let stopSquare = iconRect.insetBy(dx: inset, dy: inset)
        context.setFillColor(theme.surfaceRGBA.cgColor)
        context.fill(stopSquare)
        context.restoreGState()
      }

      drawFrame(data.frame, in: context, at: data.textOrigin)

    case .interrupted:
      let orange = CoreTextLayouter.timelineOrangeRGBA(isDark: theme.isDark)
      if let capsule = data.capsuleRect {
        let radius = capsule.height * 0.5
        let path = CGPath(
          roundedRect: capsule,
          cornerWidth: radius,
          cornerHeight: radius,
          transform: nil
        )
        context.saveGState()
        context.setFillColor(theme.surfaceRGBA.cgColor)
        context.addPath(path)
        context.fillPath()
        context.setStrokeColor(orange.withAlpha(0.45).cgColor)
        context.setLineWidth(0.7)
        context.addPath(path)
        context.strokePath()
        context.restoreGState()
      }

      if let iconRect = data.iconRect {
        context.saveGState()
        context.setStrokeColor(orange.cgColor)
        context.setLineWidth(1.25)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        // Compact lightning bolt + slash
        let x = iconRect.minX
        let y = iconRect.minY
        let w = iconRect.width
        let h = iconRect.height
        context.move(to: CGPoint(x: x + w * 0.58, y: y + h * 0.08))
        context.addLine(to: CGPoint(x: x + w * 0.25, y: y + h * 0.54))
        context.addLine(to: CGPoint(x: x + w * 0.52, y: y + h * 0.54))
        context.addLine(to: CGPoint(x: x + w * 0.40, y: y + h * 0.92))
        context.strokePath()
        context.move(to: CGPoint(x: x + w * 0.14, y: y + h * 0.14))
        context.addLine(to: CGPoint(x: x + w * 0.86, y: y + h * 0.86))
        context.strokePath()
        context.restoreGState()
      }

      drawFrame(data.frame, in: context, at: data.textOrigin)

    case .streamingPlaceholder:
      if let iconRect = data.iconRect {
        context.saveGState()
        context.setStrokeColor(theme.textSecondaryRGBA.withAlpha(0.35).cgColor)
        context.setLineWidth(1.5)
        context.strokeEllipse(in: iconRect.insetBy(dx: 1, dy: 1))
        context.setStrokeColor(theme.textSecondaryRGBA.withAlpha(0.85).cgColor)
        context.setLineCap(.round)
        context.addArc(
          center: CGPoint(x: iconRect.midX, y: iconRect.midY),
          radius: (iconRect.width - 2) * 0.5,
          startAngle: -.pi * 0.5,
          endAngle: .pi * 0.35,
          clockwise: false
        )
        context.strokePath()
        context.restoreGState()
      }

      drawFrame(data.frame, in: context, at: data.textOrigin)
    }
  }

  /// Paints the locked reasoning, tool-call, and web-search activity timeline in flipped coordinates
  /// (`docs/reasoning-timeline-design.md`). Pass a platform `symbolDrawer` from UIKit/AppKit to
  /// paint crisp native SF Symbols (`brain`, `wrench.and.screwdriver`, `globe`, `hand.raised`,
  /// `chevron.right`/`chevron.down`, `exclamationmark.triangle`, `doc.on.doc`,
  /// `arrow.up.left.and.arrow.down.right`).
  public static func drawActivityTimeline(
    _ data: ActivityTimelineLayoutData,
    in context: CGContext,
    theme: TranscriptTheme,
    symbolDrawer: ((_ symbolName: String, _ rect: CGRect, _ rgba: RGBA, _ pointSize: CGFloat, _ isSemibold: Bool) -> Void)? = nil
  ) {
    let orange = CoreTextLayouter.timelineOrangeRGBA(isDark: theme.isDark)
    let primaryRGBA = theme.textPrimaryRGBA
    let mutedRGBA = theme.textSecondaryRGBA
    let mutedGuide = theme.borderRGBA.withAlpha(0.85).cgColor
    let orangeGuide = orange.withAlpha(0.45).cgColor

    // 1. Optional multi-step summary header row
    if data.usesSummaryWrapper {
      let headerRGBA = data.isWrapperExpanded ? primaryRGBA : mutedRGBA
      let iconRGBA = data.isOrangeTinted ? orange : headerRGBA
      if let iconRect = data.iconRect {
        if data.isStreaming && data.primaryIcon != .handRaised {
          drawStreamingSpinnerRing(in: context, rect: iconRect, color: iconRGBA)
        } else if let symbolDrawer {
          symbolDrawer(data.primaryIcon.assetName, iconRect, iconRGBA, 14, true)
        } else {
          drawTimelineIcon(data.primaryIcon, in: context, rect: iconRect, color: iconRGBA.cgColor)
        }
      }
      if let titleFrame = data.titleFrame, let titleOrigin = data.titleOrigin {
        drawFrame(titleFrame, in: context, at: titleOrigin)
      }
      if let failureIconRect = data.failureIconRect {
        if let symbolDrawer {
          symbolDrawer("timeline.warning", failureIconRect, orange, 12, true)
        } else {
          drawWarningTriangleFallback(in: context, rect: failureIconRect, color: orange.cgColor)
        }
      }
      if let failureFrame = data.failureFrame, let failureOrigin = data.failureOrigin {
        drawFrame(failureFrame, in: context, at: failureOrigin)
      }
      if let chevronOrigin = data.chevronOrigin {
        let chevronRGBA = data.isOrangeTinted ? orange : headerRGBA
        if let symbolDrawer {
          let chevronRect = CGRect(x: chevronOrigin.x, y: chevronOrigin.y, width: 11, height: 11)
          symbolDrawer(
            data.isWrapperExpanded ? "timeline.chevron.down" : "timeline.chevron.right",
            chevronRect,
            chevronRGBA,
            11,
            true
          )
        } else {
          drawTimelineChevron(
            in: context,
            at: chevronOrigin,
            expanded: data.isWrapperExpanded,
            color: chevronRGBA.cgColor
          )
        }
      }

      // Outer 2pt rounded vertical left guide line (Invariant #3)
      if let outerGuide = data.outerGuideBarRect {
        drawRoundedGuideBar(
          outerGuide,
          in: context,
          color: data.isOrangeTinted ? orangeGuide : mutedGuide
        )
      }
    }

    // 2. Steps (all steps when wrapper expanded, or the single direct step when !usesSummaryWrapper)
    for step in data.steps {
      let stepHeaderRGBA = step.isExpanded ? primaryRGBA : mutedRGBA
      let stepIconRGBA = step.isOrangeTinted ? orange : stepHeaderRGBA

      if let icon = step.icon, let iconRect = step.iconRect {
        if step.isStreaming && icon != .handRaised {
          drawStreamingSpinnerRing(in: context, rect: iconRect, color: stepIconRGBA)
        } else if let symbolDrawer {
          symbolDrawer(icon.assetName, iconRect, stepIconRGBA, 13.5, true)
        } else {
          drawTimelineIcon(icon, in: context, rect: iconRect, color: stepIconRGBA.cgColor)
        }
      }
      drawFrame(step.titleFrame, in: context, at: step.titleOrigin)
      if let statusIconRect = step.statusIconRect {
        if let symbolDrawer {
          symbolDrawer("timeline.warning", statusIconRect, orange, 12, true)
        } else {
          drawWarningTriangleFallback(in: context, rect: statusIconRect, color: orange.cgColor)
        }
      }
      if let statusFrame = step.statusFrame, let statusOrigin = step.statusOrigin {
        drawFrame(statusFrame, in: context, at: statusOrigin)
      }
      if let chevronOrigin = step.chevronOrigin {
        let chevronRGBA = step.isOrangeTinted ? orange : stepHeaderRGBA
        if let symbolDrawer {
          let chevronRect = CGRect(x: chevronOrigin.x, y: chevronOrigin.y, width: 11, height: 11)
          symbolDrawer(
            step.isExpanded ? "timeline.chevron.down" : "timeline.chevron.right",
            chevronRect,
            chevronRGBA,
            11,
            true
          )
        } else {
          drawTimelineChevron(
            in: context,
            at: chevronOrigin,
            expanded: step.isExpanded,
            color: chevronRGBA.cgColor
          )
        }
      }
      if let copyRect = step.copyButtonRect {
        if let symbolDrawer {
          symbolDrawer("timeline.copy", copyRect.insetBy(dx: 6.5, dy: 6.5), mutedRGBA, 13, false)
        } else if let copyFrame = step.copyButtonFrame, let copyOrigin = step.copyButtonOrigin {
          drawFrame(copyFrame, in: context, at: copyOrigin)
        }
      }
      if let expandRect = step.expandButtonRect {
        if let symbolDrawer {
          symbolDrawer(
            "timeline.expand",
            expandRect.insetBy(dx: 6.5, dy: 6.5),
            mutedRGBA,
            13,
            true
          )
        }
      }

      // Nested 2pt rounded vertical left guide line on every expanded sub-item (Invariant #3)
      if let nestedGuide = step.nestedGuideBarRect {
        drawRoundedGuideBar(
          nestedGuide,
          in: context,
          color: step.isOrangeTinted ? orangeGuide : mutedGuide
        )
      }
      if let detailFrame = step.detailFrame, let detailOrigin = step.detailOrigin {
        drawFrame(detailFrame, in: context, at: detailOrigin)
      }
    }
  }

  private static func drawStreamingSpinnerRing(
    in context: CGContext,
    rect: CGRect,
    color: RGBA
  ) {
    let inset = rect.insetBy(dx: 1.5, dy: 1.5)
    context.saveGState()
    context.setStrokeColor(color.withAlpha(0.28).cgColor)
    context.setLineWidth(1.5)
    context.strokeEllipse(in: inset)
    context.setStrokeColor(color.withAlpha(0.85).cgColor)
    context.setLineCap(.round)
    context.addArc(
      center: CGPoint(x: inset.midX, y: inset.midY),
      radius: inset.width * 0.5,
      startAngle: -.pi * 0.5,
      endAngle: .pi * 0.35,
      clockwise: false
    )
    context.strokePath()
    context.restoreGState()
  }

  private static func drawWarningTriangleFallback(
    in context: CGContext,
    rect: CGRect,
    color: CGColor
  ) {
    context.saveGState()
    context.setStrokeColor(color)
    context.setLineWidth(1.15)
    context.setLineJoin(.round)
    context.move(to: CGPoint(x: rect.midX, y: rect.minY + 1))
    context.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.maxY - 1))
    context.addLine(to: CGPoint(x: rect.minX + 1, y: rect.maxY - 1))
    context.closePath()
    context.strokePath()
    context.restoreGState()
  }

  private static func drawRoundedGuideBar(
    _ rect: CGRect,
    in context: CGContext,
    color: CGColor
  ) {
    context.saveGState()
    context.setFillColor(color)
    let path = CGPath(
      roundedRect: rect,
      cornerWidth: 1.5,
      cornerHeight: 1.5,
      transform: nil
    )
    context.addPath(path)
    context.fillPath()
    context.restoreGState()
  }

  private static func drawTimelineChevron(
    in context: CGContext,
    at origin: CGPoint,
    expanded: Bool,
    color: CGColor
  ) {
    context.saveGState()
    context.setStrokeColor(color)
    context.setLineWidth(1.35)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    if expanded {
      // Downward chevron `v`
      context.move(to: CGPoint(x: origin.x + 1, y: origin.y + 2.5))
      context.addLine(to: CGPoint(x: origin.x + 4.5, y: origin.y + 6))
      context.addLine(to: CGPoint(x: origin.x + 8, y: origin.y + 2.5))
    } else {
      // Rightward chevron `>`
      context.move(to: CGPoint(x: origin.x + 2.5, y: origin.y + 1))
      context.addLine(to: CGPoint(x: origin.x + 6, y: origin.y + 4.5))
      context.addLine(to: CGPoint(x: origin.x + 2.5, y: origin.y + 8))
    }
    context.strokePath()
    context.restoreGState()
  }

  private static func drawTimelineIcon(
    _ kind: TranscriptActivityTimelinePayload.SummaryIconKind,
    in context: CGContext,
    rect: CGRect,
    color: CGColor
  ) {
    context.saveGState()
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setLineWidth(1.15)
    context.setLineCap(.round)
    context.setLineJoin(.round)

    let x = rect.minX
    let y = rect.minY
    let w = rect.width
    let h = rect.height

    switch kind {
    case .brain:
      // Left & right rounded lobes + vertical center sulcus
      let leftLobe = CGRect(x: x + w * 0.10, y: y + h * 0.14, width: w * 0.42, height: h * 0.72)
      let rightLobe = CGRect(x: x + w * 0.48, y: y + h * 0.14, width: w * 0.42, height: h * 0.72)
      let lPath = CGPath(roundedRect: leftLobe, cornerWidth: w * 0.21, cornerHeight: w * 0.21, transform: nil)
      let rPath = CGPath(roundedRect: rightLobe, cornerWidth: w * 0.21, cornerHeight: w * 0.21, transform: nil)
      context.addPath(lPath)
      context.addPath(rPath)
      context.strokePath()

    case .wrench:
      // Compact diagonal wrench
      context.move(to: CGPoint(x: x + w * 0.22, y: y + h * 0.80))
      context.addLine(to: CGPoint(x: x + w * 0.62, y: y + h * 0.40))
      context.strokePath()
      context.addArc(
        center: CGPoint(x: x + w * 0.72, y: y + h * 0.30),
        radius: w * 0.22,
        startAngle: 0.4,
        endAngle: 5.0,
        clockwise: false
      )
      context.strokePath()

    case .globe:
      let circle = CGRect(x: x + 1, y: y + 1, width: w - 2, height: h - 2)
      context.strokeEllipse(in: circle)
      let meridian = CGRect(x: x + w * 0.30, y: y + 1, width: w * 0.40, height: h - 2)
      context.strokeEllipse(in: meridian)
      context.move(to: CGPoint(x: x + 1.2, y: y + h * 0.5))
      context.addLine(to: CGPoint(x: x + w - 1.2, y: y + h * 0.5))
      context.strokePath()

    case .handRaised:
      // Compact raised hand / approval icon
      let palm = CGRect(x: x + w * 0.24, y: y + h * 0.44, width: w * 0.52, height: h * 0.44)
      let palmPath = CGPath(roundedRect: palm, cornerWidth: 2, cornerHeight: 2, transform: nil)
      context.addPath(palmPath)
      context.move(to: CGPoint(x: x + w * 0.34, y: y + h * 0.44))
      context.addLine(to: CGPoint(x: x + w * 0.34, y: y + h * 0.16))
      context.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.44))
      context.addLine(to: CGPoint(x: x + w * 0.50, y: y + h * 0.12))
      context.move(to: CGPoint(x: x + w * 0.66, y: y + h * 0.44))
      context.addLine(to: CGPoint(x: x + w * 0.66, y: y + h * 0.18))
      context.strokePath()

    case .activity:
      context.move(to: CGPoint(x: x + w * 0.08, y: y + h * 0.52))
      context.addLine(to: CGPoint(x: x + w * 0.32, y: y + h * 0.52))
      context.addLine(to: CGPoint(x: x + w * 0.46, y: y + h * 0.18))
      context.addLine(to: CGPoint(x: x + w * 0.62, y: y + h * 0.84))
      context.addLine(to: CGPoint(x: x + w * 0.76, y: y + h * 0.52))
      context.addLine(to: CGPoint(x: x + w * 0.92, y: y + h * 0.52))
      context.strokePath()
    }

    context.restoreGState()
  }
}
