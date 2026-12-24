import CoreGraphics
import Foundation
import SwaTex
import SwaTexRender

/// Whether a LaTeX expression is laid out inline with prose or as a standalone display block.
public enum MathDisplayStyle: Hashable, Sendable {
  case display
  case inline
}

/// Pure `Sendable` layout artifact for one LaTeX expression rendered via `SwaTex`.
public struct RenderedMathLayout: Sendable {
  public let latex: String
  public let displayList: DisplayList
  public let width: CGFloat
  public let height: CGFloat
  /// Distance from top edge to baseline in points (ascent for CoreText `CTRunDelegate`).
  public let ascent: CGFloat
  /// Distance from baseline to bottom edge in points (descent for CoreText `CTRunDelegate`).
  public let descent: CGFloat
  public let fontSize: CGFloat
  public let padding: CGFloat

  public init(
    latex: String,
    displayList: DisplayList,
    width: CGFloat,
    height: CGFloat,
    ascent: CGFloat,
    descent: CGFloat,
    fontSize: CGFloat,
    padding: CGFloat
  ) {
    self.latex = latex
    self.displayList = displayList
    self.width = width
    self.height = height
    self.ascent = ascent
    self.descent = descent
    self.fontSize = fontSize
    self.padding = padding
  }
}

/// Protocol boundary for off-main LaTeX math layout and vector drawing.
///
/// Phase 0 uses `SwaTexMathRendererProvider` (`PhraseHQ/SwaTex`); keeping this behind
/// a protocol allows swapping engines cleanly without touching layout or cell code.
public protocol MathRendererProvider: Sendable {
  func layout(
    latex: String,
    style: MathDisplayStyle,
    fontSize: CGFloat,
    color: RGBA
  ) -> RenderedMathLayout?

  /// Draws `layout` into a **flipped** (top-left origin, y-down) `CGContext` at `origin`.
  func draw(
    _ layout: RenderedMathLayout,
    in context: CGContext,
    at origin: CGPoint
  )
}

/// Pure Swift 6 + CoreGraphics/CoreText LaTeX renderer backed by `SwaTex` 0.6.0.
public struct SwaTexMathRendererProvider: MathRendererProvider, Sendable {
  private let cache: FormulaCache

  public init(cache: FormulaCache = .shared) {
    self.cache = cache
  }

  public func layout(
    latex: String,
    style: MathDisplayStyle,
    fontSize: CGFloat,
    color: RGBA
  ) -> RenderedMathLayout? {
    let trimmed = latex.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    let swaStyle: MathStyle = style == .display ? .display : .text
    let swaColor = SwaTex.Color(
      r: Float(color.r),
      g: Float(color.g),
      b: Float(color.b),
      a: Float(color.a)
    )

    guard
      let displayList = try? SwaTexEngine.displayList(
        for: trimmed,
        style: swaStyle,
        color: swaColor,
        cache: cache
      )
    else {
      return nil
    }

    let padding: CGFloat = style == .display ? 6 : 1
    let options = RenderOptions(
      fontSize: fontSize,
      padding: padding,
      backgroundColor: nil
    )
    let metrics = DisplayListRenderer.metrics(for: displayList, options: options)
    let ascent = max(metrics.baseline, 1)
    let descent = max(metrics.height - metrics.baseline, 0)

    return RenderedMathLayout(
      latex: trimmed,
      displayList: displayList,
      width: max(metrics.width, 1),
      height: max(metrics.height, 1),
      ascent: ascent,
      descent: descent,
      fontSize: fontSize,
      padding: padding
    )
  }

  public func draw(
    _ layout: RenderedMathLayout,
    in context: CGContext,
    at origin: CGPoint
  ) {
    let options = RenderOptions(
      fontSize: layout.fontSize,
      padding: layout.padding,
      backgroundColor: nil
    )
    // `DisplayListRenderer.draw` expects a standard CG bottom-left (y-up) context
    // of size `(layout.width, layout.height)`. Both UIKit (`UIView`) and flipped
    // AppKit (`NSView.isFlipped == true`) host contexts are top-left y-down, so
    // translating to the box's bottom-left and flipping y restores standard CG
    // orientation for vector drawing with upright glyphs on both platforms.
    context.saveGState()
    context.translateBy(x: origin.x, y: origin.y + layout.height)
    context.scaleBy(x: 1, y: -1)
    DisplayListRenderer.draw(layout.displayList, in: context, options: options)
    context.restoreGState()
  }
}
