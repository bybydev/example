import CoreGraphics
import CoreText
import Foundation

/// Pure cross-platform CoreText hit-testing and selection geometry operating in flipped
/// (top-left origin, y-down) coordinates. Supports bidirectional RTL/LTR runs and Unicode
/// grapheme/emoji cluster boundaries without splitting UTF-16 surrogate pairs.
public enum CoreTextSelectionGeometry {
  /// Maps a point in flipped block coordinates to the closest UTF-16 character index
  /// inside `sendableFrame`.
  public static func characterIndex(
    at point: CGPoint,
    in sendableFrame: SendableCTFrame,
    textOrigin: CGPoint
  ) -> Int? {
    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else { return nil }

    var lineOrigins = Array(repeating: CGPoint.zero, count: lineCount)
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: lineCount), &lineOrigins)

    var bestLineIndex = 0
    var bestVerticalDistance = CGFloat.greatestFiniteMagnitude

    for i in 0..<lineCount {
      let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, i), to: CTLine.self)
      var ascent: CGFloat = 0
      var descent: CGFloat = 0
      var leading: CGFloat = 0
      _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)

      let baselineY = textOrigin.y + (frameHeight - lineOrigins[i].y)
      let lineTop = baselineY - ascent
      let lineBottom = baselineY + descent

      if point.y >= lineTop && point.y <= lineBottom {
        bestLineIndex = i
        bestVerticalDistance = 0
        break
      }

      let dist = point.y < lineTop ? (lineTop - point.y) : (point.y - lineBottom)
      if dist < bestVerticalDistance {
        bestVerticalDistance = dist
        bestLineIndex = i
      }
    }

    let chosenLine = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, bestLineIndex), to: CTLine.self)
    let localX = point.x - textOrigin.x - lineOrigins[bestLineIndex].x
    let rawIndex = CTLineGetStringIndexForPosition(chosenLine, CGPoint(x: localX, y: 0))
    guard rawIndex != kCFNotFound else { return nil }
    return max(0, rawIndex)
  }

  /// Computes a vertical caret rectangle in flipped block coordinates for `utf16Index`
  /// inside `sendableFrame`. Used by UIKit's `UITextInput.caretRect(for:)` so native
  /// selection grabbers and the magnifying loupe align pixel-for-pixel with CoreText lines.
  public static func caretRect(
    at utf16Index: Int,
    in sendableFrame: SendableCTFrame,
    textOrigin: CGPoint
  ) -> CGRect {
    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else {
      return CGRect(x: textOrigin.x, y: textOrigin.y, width: 2, height: 18)
    }

    var lineOrigins = Array(repeating: CGPoint.zero, count: lineCount)
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: lineCount), &lineOrigins)

    let target = max(0, utf16Index)
    var chosenIndex = lineCount - 1
    for i in 0..<lineCount {
      let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, i), to: CTLine.self)
      let cfRange = CTLineGetStringRange(line)
      let lineStart = cfRange.location
      let lineEnd = cfRange.location + cfRange.length
      if target >= lineStart && (target < lineEnd || (i == lineCount - 1 && target <= lineEnd)) {
        chosenIndex = i
        break
      }
      if target < lineStart {
        chosenIndex = max(0, i - 1)
        break
      }
    }

    let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, chosenIndex), to: CTLine.self)
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    var leading: CGFloat = 0
    _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)

    var secondaryOffset: CGFloat = 0
    let primaryOffset = CTLineGetOffsetForStringIndex(line, target, &secondaryOffset)
    let baselineY = textOrigin.y + (frameHeight - lineOrigins[chosenIndex].y)
    let x = textOrigin.x + lineOrigins[chosenIndex].x + primaryOffset
    let topY = baselineY - ascent - 1
    let height = max(ascent + descent + 2, 14)
    return CGRect(x: x, y: topY, width: 2, height: height)
  }

  /// Computes per-line selection highlight rectangles in flipped block coordinates for `utf16Range`.
  /// Iterates `CTLineGetGlyphRuns` so mixed RTL/LTR bidirectional lines highlight each visual run
  /// cleanly without inverted or dropped segments.
  public static func selectionRects(
    for utf16Range: NSRange,
    in sendableFrame: SendableCTFrame,
    textOrigin: CGPoint
  ) -> [CGRect] {
    guard utf16Range.length > 0 else { return [] }
    let selStart = utf16Range.location
    let selEnd = utf16Range.location + utf16Range.length

    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else { return [] }

    var lineOrigins = Array(repeating: CGPoint.zero, count: lineCount)
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: lineCount), &lineOrigins)

    var rects: [CGRect] = []
    for i in 0..<lineCount {
      let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, i), to: CTLine.self)
      let cfRange = CTLineGetStringRange(line)
      let lineStart = cfRange.location
      let lineEnd = cfRange.location + cfRange.length

      let overlapStart = max(selStart, lineStart)
      let overlapEnd = min(selEnd, lineEnd)
      guard overlapEnd > overlapStart else { continue }

      var ascent: CGFloat = 0
      var descent: CGFloat = 0
      var leading: CGFloat = 0
      _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)

      let baselineY = textOrigin.y + (frameHeight - lineOrigins[i].y)
      let rectY = baselineY - ascent - 1
      let rectHeight = ascent + descent + 2
      let lineBaseX = textOrigin.x + lineOrigins[i].x

      let cfRuns = CTLineGetGlyphRuns(line)
      let runCount = CFArrayGetCount(cfRuns)
      var lineSegments: [(minX: CGFloat, maxX: CGFloat)] = []

      for r in 0..<runCount {
        let run = unsafeBitCast(CFArrayGetValueAtIndex(cfRuns, r), to: CTRun.self)
        let runRange = CTRunGetStringRange(run)
        let runStart = runRange.location
        let runEnd = runRange.location + runRange.length
        let segStart = max(overlapStart, runStart)
        let segEnd = min(overlapEnd, runEnd)
        guard segEnd > segStart else { continue }

        var secStart: CGFloat = 0
        var secEnd: CGFloat = 0
        let x1 = CTLineGetOffsetForStringIndex(line, segStart, &secStart)
        let x2 = CTLineGetOffsetForStringIndex(line, segEnd, &secEnd)
        let lo = min(x1, x2)
        let hi = max(x1, x2)
        if hi > lo {
          lineSegments.append((lo, hi))
        }
      }

      if lineSegments.isEmpty {
        var secStart: CGFloat = 0
        var secEnd: CGFloat = 0
        let x1 = CTLineGetOffsetForStringIndex(line, overlapStart, &secStart)
        let x2 = CTLineGetOffsetForStringIndex(line, overlapEnd, &secEnd)
        let minX = min(x1, x2)
        let maxX = max(x1, x2)
        rects.append(
          CGRect(
            x: lineBaseX + minX,
            y: rectY,
            width: max(maxX - minX, 3),
            height: rectHeight
          )
        )
      } else {
        lineSegments.sort { $0.minX < $1.minX }
        var merged: [(minX: CGFloat, maxX: CGFloat)] = []
        for seg in lineSegments {
          if let last = merged.last, seg.minX <= last.maxX + 1.0 {
            merged[merged.count - 1].maxX = max(last.maxX, seg.maxX)
          } else {
            merged.append(seg)
          }
        }
        for seg in merged {
          rects.append(
            CGRect(
              x: lineBaseX + seg.minX,
              y: rectY,
              width: max(seg.maxX - seg.minX, 3),
              height: rectHeight
            )
          )
        }
      }
    }
    return rects
  }

  /// Expands/clamps a UTF-16 `NSRange` onto valid composed grapheme boundaries inside `text`
  /// so multi-code-unit emoji (ZWJ families, flags, skin-tone modifiers) and combining marks
  /// are never split mid-sequence.
  public static func snapToComposedCharacterBoundaries(
    _ utf16Range: NSRange,
    in text: String
  ) -> NSRange {
    let ns = text as NSString
    guard ns.length > 0, utf16Range.length > 0 else {
      return NSRange(location: 0, length: 0)
    }
    let start = min(max(utf16Range.location, 0), ns.length)
    let end = min(max(utf16Range.location + utf16Range.length, start), ns.length)
    guard end > start else { return NSRange(location: start, length: 0) }
    return ns.rangeOfComposedCharacterSequences(
      for: NSRange(location: start, length: end - start)
    )
  }

  /// Returns a UTF-16 word range surrounding `utf16Index` for double-click selection using
  /// Unicode UAX #29 word segmentation (safe for emoji, combining marks, Arabic/Hebrew, and CJK).
  public static func wordRange(at utf16Index: Int, in text: String) -> NSRange {
    let ns = text as NSString
    guard ns.length > 0 else { return NSRange(location: 0, length: 0) }
    let clamped = min(max(utf16Index, 0), ns.length - 1)
    let composed = ns.rangeOfComposedCharacterSequence(at: clamped)

    var matchedWord: NSRange?
    ns.enumerateSubstrings(
      in: NSRange(location: 0, length: ns.length),
      options: [.byWords, .substringNotRequired]
    ) { _, substringRange, _, stop in
      if NSLocationInRange(composed.location, substringRange) {
        matchedWord = substringRange
        stop.pointee = true
      } else if substringRange.location > composed.location {
        stop.pointee = true
      }
    }

    if let matchedWord, matchedWord.length > 0 {
      return ns.rangeOfComposedCharacterSequences(for: matchedWord)
    }
    return composed
  }

  /// Returns the UTF-16 paragraph range surrounding `utf16Index` for triple-click selection.
  public static func paragraphRange(at utf16Index: Int, in text: String) -> NSRange {
    let ns = text as NSString
    guard ns.length > 0 else { return NSRange(location: 0, length: 0) }
    let clamped = min(max(utf16Index, 0), ns.length - 1)
    let composed = ns.rangeOfComposedCharacterSequence(at: clamped)
    return ns.paragraphRange(for: composed)
  }

  /// Safely extracts a substring for a UTF-16 `NSRange` aligned to composed grapheme boundaries
  /// (stripping object replacement placeholders).
  public static func substring(in utf16Range: NSRange, of text: String) -> String {
    let snapped = snapToComposedCharacterBoundaries(utf16Range, in: text)
    guard snapped.length > 0 else { return "" }
    return (text as NSString)
      .substring(with: snapped)
      .replacingOccurrences(of: "\u{FFFC}", with: "")
  }
}
