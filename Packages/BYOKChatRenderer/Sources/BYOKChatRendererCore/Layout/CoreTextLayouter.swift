import CoreGraphics
import CoreText
import Foundation

/// Pure off-main CoreText & CoreGraphics layout calculator shared across iOS and macOS.
public enum CoreTextLayouter {
  /// Line threshold above which a code block starts collapsed unless explicitly expanded.
  public static let codeCollapseThresholdLines = 24
  /// Number of preview lines displayed when a long code block is collapsed.
  public static let codeCollapsedVisibleLines = 18

  private static let inlineCodeKey = NSAttributedString.Key("byok.inlineCode")
  private static let strikethroughKey = NSAttributedString.Key("byok.strikethrough")
  private static let linkURLKey = NSAttributedString.Key("byok.linkURL")
  private static let footnoteIDKey = NSAttributedString.Key("byok.footnoteID")
  private static let footnoteIndexKey = NSAttributedString.Key("byok.footnoteIndex")
  private static let inlineCitationIndexKey = NSAttributedString.Key("byok.inlineCitationIndex")
  private static let inlineCitationURLKey = NSAttributedString.Key("byok.inlineCitationURL")
  private static let inlineMathIndexKey = NSAttributedString.Key("byok.inlineMathIndex")
  private static let blockquoteKey = NSAttributedString.Key("byok.blockquote")
  private static let thematicBreakKey = NSAttributedString.Key("byok.thematicBreak")
  private static let expandDetailActionKey = NSAttributedString.Key("byok.expandDetailAction")

  // MARK: - Top-Level Entry Point

  public static func layout(
    block: TranscriptBlock,
    containerWidth: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    displayState: BlockDisplayState = .default,
    highlightTokens: [HighlightToken]? = nil,
    renderedDiagram: RenderedDiagramImage? = nil,
    renderedInlineImage: RenderedImageAsset? = nil,
    inlineImageAspectRatio: CGFloat? = nil,
    inlineImageDidFail: Bool = false,
    attachmentThumbnails: [String: RenderedImageAsset] = [:]
  ) -> BlockLayoutSnapshot {
    let clampedWidth = max(containerWidth, 120)
    let key = LayoutKey(
      contentHash: block.contentHash,
      kindTag: block.kind.kindTag,
      containerWidth: clampedWidth,
      fontScalePermille: theme.fontScalePermille,
      themeRevision: theme.revision,
      expandedStateHash: displayState.stateHash
    )
    let bottomSpacing: CGFloat = block.isMessageEnd ? 20 : 15

    switch block.kind {
    case .userBubble(let text):
      return layoutUserBubble(
        text: text,
        displayState: displayState,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .activityTimeline(let payload):
      return layoutActivityTimeline(
        payload: payload,
        displayState: displayState,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: block.isMessageEnd ? 14 : 8,
        theme: theme
      )

    case .prose(let payload):
      return layoutProse(
        payload: payload,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .callout(let kind, let body):
      return layoutCallout(
        kind: kind,
        body: body,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .details(let summary, let body, let isClosed):
      return layoutDetails(
        summary: summary,
        body: body,
        isExpanded: displayState.isExpanded || !isClosed,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .footnotes(let items):
      return layoutFootnotes(
        items: items,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .codeBlock(let language, let code):
      return layoutCodeBlock(
        language: language,
        code: code,
        displayState: displayState,
        highlightTokens: highlightTokens,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .mermaidDiagram(let source):
      return layoutMermaidDiagram(
        source: source,
        displayState: displayState,
        isStreaming: block.isStreamingTail,
        renderedDiagram: renderedDiagram,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .table(let payload):
      return TableLayouter.layoutTable(
        payload: payload,
        displayState: displayState,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .displayMath(let latex):
      return layoutDisplayMath(
        latex: latex,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme,
        mathProvider: mathProvider
      )

    case .inlineImage(let payload):
      return layoutInlineImage(
        payload: payload,
        renderedImage: renderedInlineImage,
        cachedAspectRatio: inlineImageAspectRatio,
        didFail: inlineImageDidFail,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .attachmentStrip(let payload):
      return layoutAttachmentStrip(
        payload: payload,
        thumbnails: attachmentThumbnails,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: block.isMessageEnd ? 14 : 8,
        theme: theme
      )

    case .interactiveCard(let descriptor):
      return layoutInteractiveCard(
        descriptor: descriptor,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: block.isMessageEnd ? 14 : 8
      )

    case .messageError(let text):
      return layoutStatusNotice(
        payload: TranscriptStatusBannerPayload(kind: .failed, text: text),
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .statusNotice(let payload):
      return layoutStatusNotice(
        payload: payload,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: bottomSpacing,
        theme: theme
      )

    case .messageActions(let payload):
      return layoutMessageActions(
        payload: payload,
        key: key,
        containerWidth: clampedWidth,
        bottomSpacing: block.isMessageEnd ? 14 : 8
      )
    }
  }

  // MARK: - Fonts & Paragraph Styles

  /// Additional manual tracking offset for proportional CoreText runs.
  /// `CTFontCreateUIFontForLanguage(.system, ...)` already applies SF Pro's native optical
  /// tracking table (`trak`), so returning `0` (and omitting `kCTKernAttributeName`) preserves
  /// natural kerning pairs without double-tightening letter spacing.
  public static func opticalTracking(forSize size: CGFloat) -> CGFloat {
    0
  }

  /// Returns `true` when `text` contains Arabic/Syriac cursive shaping scalars where applying
  /// explicit non-zero kerning in CoreText could break connected glyph ligatures.
  public static func containsCursiveScript(_ text: String) -> Bool {
    for scalar in text.unicodeScalars {
      let v = scalar.value
      if (0x0600...0x06FF).contains(v)
        || (0x0700...0x077F).contains(v)
        || (0x08A0...0x08FF).contains(v)
        || (0xFB50...0xFDFF).contains(v)
        || (0xFE70...0xFEFF).contains(v)
      {
        return true
      }
    }
    return false
  }

  public static func semiboldSystemFont(size: CGFloat) -> CTFont {
    let base =
      CTFontCreateUIFontForLanguage(.system, size, nil)
      ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
    let traits: [CFString: Any] = [kCTFontWeightTrait: 0.23]
    let attrs: [CFString: Any] = [kCTFontTraitsAttribute: traits]
    let descriptor = CTFontDescriptorCreateCopyWithAttributes(
      CTFontCopyFontDescriptor(base),
      attrs as CFDictionary
    )
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
  }

  public static func systemFont(size: CGFloat, style: InlineTextStyle = []) -> CTFont {
    // Use refined Semibold (weight 0.23) for bold prose/headings instead of heavy 700 Bold
    // so inline emphasis reads cleanly alongside regular SF Pro body copy.
    if style.contains(.bold) {
      let semibold = semiboldSystemFont(size: size)
      guard style.contains(.italic) else { return semibold }
      return CTFontCreateCopyWithSymbolicTraits(
        semibold,
        size,
        nil,
        .traitItalic,
        .traitItalic
      ) ?? semibold
    }

    let base =
      CTFontCreateUIFontForLanguage(.system, size, nil)
      ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)

    guard style.contains(.italic) else { return base }
    return CTFontCreateCopyWithSymbolicTraits(
      base,
      size,
      nil,
      .traitItalic,
      .traitItalic
    ) ?? base
  }

  public static func tabularSystemFont(size: CGFloat) -> CTFont {
    let base =
      CTFontCreateUIFontForLanguage(.system, size, nil)
      ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
    let featureSettings: [[CFString: Any]] = [[
      kCTFontFeatureTypeIdentifierKey: kNumberSpacingType,
      kCTFontFeatureSelectorIdentifierKey: kMonospacedNumbersSelector,
    ]]
    let attrs: [CFString: Any] = [kCTFontFeatureSettingsAttribute: featureSettings]
    let descriptor = CTFontDescriptorCreateCopyWithAttributes(
      CTFontCopyFontDescriptor(base),
      attrs as CFDictionary
    )
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
  }

  public static func monospaceFont(size: CGFloat, style: InlineTextStyle = []) -> CTFont {
    let base =
      CTFontCreateUIFontForLanguage(.userFixedPitch, size, nil)
      ?? CTFontCreateWithName("Menlo-Regular" as CFString, size, nil)
    var traits: CTFontSymbolicTraits = []
    if style.contains(.bold) {
      traits.insert(.traitBold)
    }
    if style.contains(.italic) {
      traits.insert(.traitItalic)
    }
    guard !traits.isEmpty else { return base }
    return CTFontCreateCopyWithSymbolicTraits(base, size, nil, traits, traits) ?? base
  }

  /// Returns `true` when the first strong Unicode directional character in `text` belongs to
  /// a right-to-left script (Arabic, Hebrew, Syriac, Thaana, NKo, Samaritan, Mandaic, etc.).
  public static func isStronglyRTL(_ text: String) -> Bool {
    for scalar in text.unicodeScalars {
      let v = scalar.value
      // Strong RTL ranges (Hebrew, Arabic, Syriac, Thaana, NKo, Samaritan, Mandaic,
      // Arabic Presentation Forms, Hebrew/Arabic mathematical/supplement blocks).
      if (0x0590...0x05FF).contains(v)
        || (0x0600...0x06FF).contains(v)
        || (0x0700...0x074F).contains(v)
        || (0x0750...0x077F).contains(v)
        || (0x0780...0x07BF).contains(v)
        || (0x07C0...0x07FF).contains(v)
        || (0x0800...0x08FF).contains(v)
        || (0xFB1D...0xFDFF).contains(v)
        || (0xFE70...0xFEFF).contains(v)
        || (0x10800...0x10FFF).contains(v)
        || (0x1EE00...0x1EEFF).contains(v)
      {
        return true
      }
      // Strong LTR letters stop the search immediately (UBA P2/P3 rule).
      if (0x0041...0x005A).contains(v)
        || (0x0061...0x007A).contains(v)
        || (0x00C0...0x02AF).contains(v)
        || (0x0370...0x052F).contains(v)
        || (0x0900...0x1FFF).contains(v)
        || (0x3040...0xA4CF).contains(v)
        || (0xAC00...0xD7AF).contains(v)
      {
        return false
      }
    }
    return false
  }

  /// Clamps a UTF-16 range onto valid composed character boundaries inside `string` so
  /// attribute application never splits a UTF-16 surrogate pair (e.g. emoji or math symbols).
  public static func safeComposedNSRange(
    location: Int,
    length: Int,
    in string: NSString
  ) -> NSRange? {
    let total = string.length
    guard total > 0, location >= 0, length > 0, location < total else { return nil }
    let clampedEnd = min(location + length, total)
    let raw = NSRange(location: location, length: clampedEnd - location)
    let composed = string.rangeOfComposedCharacterSequences(for: raw)
    guard composed.location >= 0,
      composed.length > 0,
      composed.location + composed.length <= total
    else { return nil }
    return composed
  }

  public static func makeParagraphStyle(
    lineSpacing: CGFloat = 3,
    paragraphSpacing: CGFloat = 8,
    paragraphSpacingBefore: CGFloat = 0,
    alignment: CTTextAlignment = .natural,
    writingDirection: CTWritingDirection = .natural,
    headIndent: CGFloat = 0,
    firstLineHeadIndent: CGFloat = 0,
    lineBreakMode: CTLineBreakMode = .byWordWrapping,
    tabStopLocations: [CGFloat] = [],
    tabAlignment: CTTextAlignment = .left,
    tabStops: [(alignment: CTTextAlignment, location: CGFloat)] = []
  ) -> CTParagraphStyle {
    var lineSpacingVal = lineSpacing
    var paragraphSpacingVal = paragraphSpacing
    var paragraphSpacingBeforeVal = paragraphSpacingBefore
    var alignmentVal = alignment
    var writingDirectionVal = writingDirection
    var headIndentVal = headIndent
    var firstLineHeadIndentVal = firstLineHeadIndent
    var lineBreakVal = lineBreakMode
    let tabs: [CTTextTab] =
      if !tabStops.isEmpty {
        tabStops.map { stop in
          CTTextTabCreate(stop.alignment, Double(stop.location), nil)
        }
      } else {
        tabStopLocations.map { loc in
          CTTextTabCreate(tabAlignment, Double(loc), nil)
        }
      }
    var cfTabs: CFArray = tabs as CFArray

    return withUnsafePointer(to: &lineSpacingVal) { lsPtr in
      withUnsafePointer(to: &paragraphSpacingVal) { psPtr in
        withUnsafePointer(to: &paragraphSpacingBeforeVal) { psbPtr in
          withUnsafePointer(to: &alignmentVal) { alPtr in
            withUnsafePointer(to: &writingDirectionVal) { wdPtr in
              withUnsafePointer(to: &headIndentVal) { hiPtr in
                withUnsafePointer(to: &firstLineHeadIndentVal) { flPtr in
                  withUnsafePointer(to: &lineBreakVal) { lbPtr in
                    withUnsafePointer(to: &cfTabs) { tabsPtr in
                      var settings: [CTParagraphStyleSetting] = [
                        CTParagraphStyleSetting(
                          spec: .lineSpacingAdjustment,
                          valueSize: MemoryLayout<CGFloat>.size,
                          value: lsPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .paragraphSpacing,
                          valueSize: MemoryLayout<CGFloat>.size,
                          value: psPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .paragraphSpacingBefore,
                          valueSize: MemoryLayout<CGFloat>.size,
                          value: psbPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .alignment,
                          valueSize: MemoryLayout<CTTextAlignment>.size,
                          value: alPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .baseWritingDirection,
                          valueSize: MemoryLayout<CTWritingDirection>.size,
                          value: wdPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .headIndent,
                          valueSize: MemoryLayout<CGFloat>.size,
                          value: hiPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .firstLineHeadIndent,
                          valueSize: MemoryLayout<CGFloat>.size,
                          value: flPtr
                        ),
                        CTParagraphStyleSetting(
                          spec: .lineBreakMode,
                          valueSize: MemoryLayout<CTLineBreakMode>.size,
                          value: lbPtr
                        ),
                      ]
                      if !tabs.isEmpty {
                        settings.append(
                          CTParagraphStyleSetting(
                            spec: .tabStops,
                            valueSize: MemoryLayout<CFArray>.size,
                            value: tabsPtr
                          )
                        )
                      }
                      return CTParagraphStyleCreate(settings, settings.count)
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  public static func buildCTFrame(
    for attributedString: NSAttributedString,
    constrainedToWidth maxWidth: CGFloat
  ) -> (SendableCTFrame, CGSize) {
    let safeWidth = max(maxWidth, 1)
    guard attributedString.length > 0 else {
      let empty = NSAttributedString(string: " ")
      let framesetter = CTFramesetterCreateWithAttributedString(empty as CFAttributedString)
      let path = CGPath(rect: CGRect(x: 0, y: 0, width: safeWidth, height: 18), transform: nil)
      let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
      return (
        SendableCTFrame(frame: frame, size: CGSize(width: safeWidth, height: 18)),
        CGSize(width: safeWidth, height: 18)
      )
    }

    let framesetter = CTFramesetterCreateWithAttributedString(attributedString as CFAttributedString)
    var fitRange = CFRange(location: 0, length: 0)
    let suggested = CTFramesetterSuggestFrameSizeWithConstraints(
      framesetter,
      CFRange(location: 0, length: attributedString.length),
      nil,
      CGSize(width: safeWidth, height: CGFloat.greatestFiniteMagnitude),
      &fitRange
    )

    let frameWidth = max(ceil(suggested.width), 1)
    let fullLength = attributedString.length
    let targetLength = fitRange.length > 0
      ? min(fullLength, fitRange.location + fitRange.length)
      : fullLength

    var bestHeight = max(ceil(suggested.height) + 2, 18)
    let initialPath = CGPath(
      rect: CGRect(x: 0, y: 0, width: safeWidth, height: bestHeight),
      transform: nil
    )
    var bestFrame = CTFramesetterCreateFrame(
      framesetter,
      CFRange(location: 0, length: fullLength),
      initialPath,
      nil
    )
    let bestVisibleRange = CTFrameGetVisibleStringRange(bestFrame)
    var bestVisibleEnd = bestVisibleRange.location + bestVisibleRange.length

    // Defensive retry: CoreText's `CTFramesetterSuggestFrameSizeWithConstraints` can occasionally
    // underestimate height by a few points when tall `CTRunDelegate` attachments (inline math /
    // citation chips) or paragraph spacing sit on the final line, causing `CTFramesetterCreateFrame`
    // to drop trailing lines. Expand the frame height only while it reveals additional characters.
    if bestVisibleEnd < targetLength {
      let step = max(12, ceil(suggested.height * 0.08))
      var candidateHeight = bestHeight
      for _ in 0..<8 {
        candidateHeight += step
        let path = CGPath(
          rect: CGRect(x: 0, y: 0, width: safeWidth, height: candidateHeight),
          transform: nil
        )
        let candidateFrame = CTFramesetterCreateFrame(
          framesetter,
          CFRange(location: 0, length: fullLength),
          path,
          nil
        )
        let visible = CTFrameGetVisibleStringRange(candidateFrame)
        let visibleEnd = visible.location + visible.length
        if visibleEnd > bestVisibleEnd {
          bestFrame = candidateFrame
          bestHeight = candidateHeight
          bestVisibleEnd = visibleEnd
          if bestVisibleEnd >= targetLength {
            break
          }
        } else {
          break
        }
      }
    }

    let boxSize = CGSize(width: safeWidth, height: bestHeight)
    return (SendableCTFrame(frame: bestFrame, size: boxSize), CGSize(width: frameWidth, height: bestHeight))
  }

  // MARK: - Inline Run Builder (Shared by Prose, Callouts, Details, Footnotes & Tables)

  public static func appendInlineRuns(
    _ runs: [InlineRun],
    to target: NSMutableAttributedString,
    baseFontSize: CGFloat,
    defaultStyle: InlineTextStyle,
    paragraphStyle: CTParagraphStyle,
    textColor: CGColor,
    theme: TranscriptTheme,
    extraAttributes: [NSAttributedString.Key: Any] = [:],
    mathProvider: (any MathRendererProvider)? = nil,
    inlineMathLayouts: inout [RenderedMathLayout]
  ) {
    let monoFont = monospaceFont(size: max(11, baseFontSize * 0.85))
    let accentColor = theme.accentRGBA.cgColor
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
    let kernKey = NSAttributedString.Key(kCTKernAttributeName as String)
    let underlineKey = NSAttributedString.Key(kCTUnderlineStyleAttributeName as String)
    let superscriptKey = NSAttributedString.Key(kCTSuperscriptAttributeName as String)
    let runDelegateKey = NSAttributedString.Key(kCTRunDelegateAttributeName as String)
    let tracking = opticalTracking(forSize: baseFontSize)
    let trackingValue: NSNumber? = tracking != 0 ? NSNumber(value: Double(tracking)) : nil

    for run in runs {
      switch run {
      case .text(let string, let style, let linkURL):
        guard !string.isEmpty else { continue }
        let mergedStyle = defaultStyle.union(style)
        var attrs: [NSAttributedString.Key: Any] = extraAttributes
        attrs[fontKey] = systemFont(size: baseFontSize, style: mergedStyle)
        attrs[colorKey] = linkURL != nil ? accentColor : textColor
        attrs[paragraphKey] = paragraphStyle
        if let trackingValue, !containsCursiveScript(string) {
          attrs[kernKey] = trackingValue
        }
        if let linkURL {
          attrs[linkURLKey] = linkURL as NSString
          attrs[underlineKey] = NSNumber(value: CTUnderlineStyle.single.rawValue)
        }
        if mergedStyle.contains(.strikethrough) {
          attrs[strikethroughKey] = NSNumber(value: true)
        }
        target.append(NSAttributedString(string: string, attributes: attrs))

      case .inlineCode(let code, let linkURL):
        guard !code.isEmpty else { continue }
        // Keep exact code string without literal padding spaces so future text selection / copy
        // extracts clean code; horizontal pill padding is applied visually in `InlinePillRect`.
        var attrs: [NSAttributedString.Key: Any] = extraAttributes
        attrs[fontKey] = monoFont
        attrs[colorKey] = linkURL != nil ? accentColor : textColor
        attrs[paragraphKey] = paragraphStyle
        attrs[inlineCodeKey] = NSNumber(value: true)
        if let linkURL {
          attrs[linkURLKey] = linkURL as NSString
        }
        target.append(NSAttributedString(string: code, attributes: attrs))

      case .inlineMath(let latex):
        if let mathProvider,
          let math = mathProvider.layout(
            latex: latex,
            style: .inline,
            fontSize: baseFontSize * 1.04,
            color: theme.textPrimaryRGBA
          ),
          let delegate = makeInlineMathRunDelegate(
            width: math.width + 2,
            ascent: math.ascent,
            descent: math.descent
          )
        {
          let mathIndex = inlineMathLayouts.count
          inlineMathLayouts.append(math)
          var attrs: [NSAttributedString.Key: Any] = extraAttributes
          attrs[fontKey] = systemFont(size: baseFontSize, style: defaultStyle)
          attrs[colorKey] = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0)
          attrs[paragraphKey] = paragraphStyle
          attrs[runDelegateKey] = delegate
          attrs[inlineMathIndexKey] = NSNumber(value: mathIndex)
          target.append(NSAttributedString(string: "\u{FFFC}", attributes: attrs))
        } else {
          var attrs: [NSAttributedString.Key: Any] = extraAttributes
          attrs[fontKey] = monoFont
          attrs[colorKey] = theme.textSecondaryRGBA.cgColor
          attrs[paragraphKey] = paragraphStyle
          attrs[inlineCodeKey] = NSNumber(value: true)
          target.append(NSAttributedString(string: latex, attributes: attrs))
        }

      case .footnoteRef(let identifier, let displayIndex):
        var attrs: [NSAttributedString.Key: Any] = extraAttributes
        attrs[fontKey] = systemFont(size: max(9.5, baseFontSize * 0.72), style: [.bold])
        attrs[colorKey] = accentColor
        attrs[paragraphKey] = paragraphStyle
        attrs[superscriptKey] = NSNumber(value: 1)
        attrs[footnoteIDKey] = identifier as NSString
        attrs[footnoteIndexKey] = NSNumber(value: displayIndex)
        target.append(NSAttributedString(string: "[\(displayIndex)]", attributes: attrs))

      case .inlineCitation(let index, let url):
        let chipFont = systemFont(size: max(9.5, baseFontSize * 0.66), style: [.bold])
        let measureAttr = NSAttributedString(
          string: "\(index)",
          attributes: [fontKey: chipFont]
        )
        let measureLine = CTLineCreateWithAttributedString(measureAttr as CFAttributedString)
        let labelWidth = CGFloat(CTLineGetTypographicBounds(measureLine, nil, nil, nil))
        let pillHeight = max(16, ceil(baseFontSize * 0.96))
        // Keep single-digit badges circular (`width >= height`), expanding gracefully for 2+ digits.
        let pillWidth = max(pillHeight, ceil(labelWidth) + 8)
        let ascent = pillHeight * 0.78
        let descent = pillHeight * 0.22
        if let delegate = makeInlineMathRunDelegate(
          width: pillWidth + 3,
          ascent: ascent,
          descent: descent
        ) {
          var attrs: [NSAttributedString.Key: Any] = extraAttributes
          attrs[fontKey] = systemFont(size: baseFontSize, style: defaultStyle)
          attrs[colorKey] = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0)
          attrs[paragraphKey] = paragraphStyle
          attrs[runDelegateKey] = delegate
          attrs[inlineCitationIndexKey] = NSNumber(value: index)
          attrs[inlineCitationURLKey] = url as NSString
          target.append(NSAttributedString(string: "\u{FFFC}", attributes: attrs))
        } else {
          var attrs: [NSAttributedString.Key: Any] = extraAttributes
          attrs[fontKey] = chipFont
          attrs[colorKey] = accentColor
          attrs[paragraphKey] = paragraphStyle
          attrs[linkURLKey] = url as NSString
          target.append(NSAttributedString(string: "[\(index)]", attributes: attrs))
        }

      case .lineBreak:
        var attrs: [NSAttributedString.Key: Any] = extraAttributes
        attrs[fontKey] = systemFont(size: baseFontSize, style: defaultStyle)
        attrs[colorKey] = textColor
        attrs[paragraphKey] = paragraphStyle
        target.append(NSAttributedString(string: "\n", attributes: attrs))
      }
    }
  }

  // MARK: - Shared Prose Data Builder

  private static func buildProseData(
    payload: ProsePayload,
    textOrigin: CGPoint,
    textWidth: CGFloat,
    baseFontSize: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> ProseLayoutData {
    let mutable = NSMutableAttributedString()
    var inlineMathLayouts: [RenderedMathLayout] = []
    let primaryColor = theme.textPrimaryRGBA.cgColor
    let secondaryColor = theme.textSecondaryRGBA.cgColor
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)

    // Precompute consistent marker metrics per contiguous list run at each indent level so
    // ordered items (`1.`..`10.`..`100.`) right-align on their `.` with tabular digits and
    // share one crisp vertical text column (even when long lists span prose chunks).
    let listMarkerFont = systemFont(size: baseFontSize)
    let unorderedBulletFont: CTFont = {
      let bulletSize = baseFontSize * 1.12
      let base =
        CTFontCreateUIFontForLanguage(.system, bulletSize, nil)
        ?? CTFontCreateWithName("Helvetica" as CFString, bulletSize, nil)
      return CTFontCreateCopyWithSymbolicTraits(
        base,
        bulletSize,
        nil,
        .traitBold,
        .traitBold
      ) ?? semiboldSystemFont(size: bulletSize)
    }()
    func isBulletMarker(_ marker: String) -> Bool {
      marker == "•" || marker == "◦" || marker == "▪"
    }
    let orderedMarkerFont = tabularSystemFont(size: baseFontSize)
    let twoDigitProbeLine = CTLineCreateWithAttributedString(
      NSAttributedString(string: "00.", attributes: [fontKey: orderedMarkerFont]) as CFAttributedString
    )
    let minOrderedMarkerWidth = max(20, ceil(CGFloat(CTLineGetTypographicBounds(twoDigitProbeLine, nil, nil, nil))))
    let orderedMarkerGap: CGFloat = 7
    let unorderedMarkerGap: CGFloat = 8

    struct ListLevelMetrics {
      let isOrdered: Bool
      let orderedMarkerWidth: CGFloat
      let unorderedGutter: CGFloat
    }
    var listMetricsByIndex: [Int: ListLevelMetrics] = [:]
    var runStart = 0
    while runStart < payload.elements.count {
      guard case .listItem = payload.elements[runStart] else {
        runStart += 1
        continue
      }
      var runEnd = runStart
      while runEnd < payload.elements.count {
        if case .listItem = payload.elements[runEnd] {
          runEnd += 1
        } else {
          break
        }
      }
      var levelHasOrdered: [Int: Bool] = [:]
      var maxOrderedWidthByLevel: [Int: CGFloat] = [:]
      var maxUnorderedGutterByLevel: [Int: CGFloat] = [:]
      for i in runStart..<runEnd {
        if case .listItem(let marker, let level, _) = payload.elements[i], !marker.isEmpty {
          let isOrdered = marker.hasSuffix(".")
          if isOrdered {
            levelHasOrdered[level] = true
            let attr = NSAttributedString(
              string: marker,
              attributes: [fontKey: orderedMarkerFont]
            )
            let line = CTLineCreateWithAttributedString(attr as CFAttributedString)
            let measured = ceil(CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
            let needed = max(minOrderedMarkerWidth, measured)
            maxOrderedWidthByLevel[level] = max(maxOrderedWidthByLevel[level] ?? minOrderedMarkerWidth, needed)
          } else {
            let markerFont = isBulletMarker(marker) ? unorderedBulletFont : listMarkerFont
            let attr = NSAttributedString(
              string: marker,
              attributes: [fontKey: markerFont]
            )
            let line = CTLineCreateWithAttributedString(attr as CFAttributedString)
            let measured = ceil(CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
            let needed = max(16, measured + unorderedMarkerGap)
            maxUnorderedGutterByLevel[level] = max(maxUnorderedGutterByLevel[level] ?? 16, needed)
          }
        }
      }
      for i in runStart..<runEnd {
        if case .listItem(let marker, let level, _) = payload.elements[i] {
          let isOrdered = marker.isEmpty ? (levelHasOrdered[level] ?? false) : marker.hasSuffix(".")
          listMetricsByIndex[i] = ListLevelMetrics(
            isOrdered: isOrdered,
            orderedMarkerWidth: maxOrderedWidthByLevel[level] ?? minOrderedMarkerWidth,
            unorderedGutter: maxUnorderedGutterByLevel[level] ?? 16
          )
        }
      }
      runStart = runEnd
    }

    for (index, element) in payload.elements.enumerated() {
      let isLast = index == payload.elements.count - 1
      let nextElement: ProseElement? = isLast ? nil : payload.elements[index + 1]
      let afterSpacing: CGFloat = isLast ? 0 : 15
      let bodyLineSpacing: CGFloat = max(6.0, baseFontSize * 0.40)
      let listLineSpacing: CGFloat = max(5.6, baseFontSize * 0.37)
      let newlineFont: CTFont
      let newlineParagraphStyle: CTParagraphStyle

      switch element {
      case .heading(let level, let runs):
        let multiplier: CGFloat = switch level {
        case 1: 1.40
        case 2: 1.22
        case 3: 1.10
        default: 1.04
        }
        let headingSize = baseFontSize * multiplier
        let pStyle = makeParagraphStyle(
          lineSpacing: 3.5,
          paragraphSpacing: isLast ? 0 : 10,
          paragraphSpacingBefore: index == 0 ? 0 : 14
        )
        newlineFont = systemFont(size: headingSize, style: [.bold])
        newlineParagraphStyle = pStyle
        appendInlineRuns(
          runs,
          to: mutable,
          baseFontSize: headingSize,
          defaultStyle: [.bold],
          paragraphStyle: pStyle,
          textColor: primaryColor,
          theme: theme,
          mathProvider: mathProvider,
          inlineMathLayouts: &inlineMathLayouts
        )

      case .paragraph(let runs):
        let pStyle = makeParagraphStyle(
          lineSpacing: bodyLineSpacing,
          paragraphSpacing: afterSpacing
        )
        newlineFont = systemFont(size: baseFontSize)
        newlineParagraphStyle = pStyle
        appendInlineRuns(
          runs,
          to: mutable,
          baseFontSize: baseFontSize,
          defaultStyle: [],
          paragraphStyle: pStyle,
          textColor: primaryColor,
          theme: theme,
          mathProvider: mathProvider,
          inlineMathLayouts: &inlineMathLayouts
        )

      case .listItem(let marker, let indentLevel, let runs):
        let clampedLevel = min(max(indentLevel, 0), 6)
        let indentStep: CGFloat = 20
        let metrics = listMetricsByIndex[index]
        let isOrderedItem = metrics?.isOrdered ?? marker.hasSuffix(".")

        let nextIsListItem: Bool = {
          if case .listItem = nextElement { return true }
          return false
        }()
        let itemSpacingAfter: CGFloat = isLast ? 0 : (nextIsListItem ? 11.5 : 15)
        let itemPreviewText: String = runs.compactMap {
          if case .text(let s, _, _) = $0 { return s }
          if case .inlineCode(let c, _) = $0 { return c }
          return nil
        }.joined()
        let itemIsRTL = isStronglyRTL(itemPreviewText)

        let pStyle: CTParagraphStyle
        let markerString: String
        let activeMarkerFont: CTFont

        if isOrderedItem {
          let markerWidth = metrics?.orderedMarkerWidth ?? minOrderedMarkerWidth
          if !itemIsRTL {
            let baseIndent = CGFloat(clampedLevel) * indentStep
            let markerRightEdge = baseIndent + markerWidth
            let textIndent = markerRightEdge + orderedMarkerGap
            // Two tab stops: right-aligned at `markerRightEdge` for the number + period,
            // then left-aligned at `textIndent` so every `.` sits on one vertical axis with
            // a uniform gap before the item text and wrapped continuation lines.
            pStyle = makeParagraphStyle(
              lineSpacing: listLineSpacing,
              paragraphSpacing: itemSpacingAfter,
              writingDirection: .natural,
              headIndent: textIndent,
              firstLineHeadIndent: marker.isEmpty ? textIndent : baseIndent,
              tabStops: marker.isEmpty
                ? []
                : [
                  (alignment: .right, location: markerRightEdge),
                  (alignment: .left, location: textIndent),
                ]
            )
            markerString = marker.isEmpty ? "" : "\t\(marker)\t"
          } else {
            let baseIndent: CGFloat = 4 + CGFloat(clampedLevel) * indentStep
            let textIndent = baseIndent + markerWidth + orderedMarkerGap
            pStyle = makeParagraphStyle(
              lineSpacing: listLineSpacing,
              paragraphSpacing: itemSpacingAfter,
              writingDirection: .rightToLeft,
              headIndent: textIndent,
              firstLineHeadIndent: marker.isEmpty ? textIndent : baseIndent,
              tabStopLocations: marker.isEmpty ? [] : [textIndent],
              tabAlignment: .right
            )
            markerString = marker.isEmpty ? "" : "\(marker)\t"
          }
          activeMarkerFont = orderedMarkerFont
        } else {
          let leadingInset: CGFloat = 6
          let baseIndent = leadingInset + CGFloat(clampedLevel) * indentStep
          let markerGutter = metrics?.unorderedGutter ?? 16
          let textIndent = baseIndent + markerGutter
          pStyle = makeParagraphStyle(
            lineSpacing: listLineSpacing,
            paragraphSpacing: itemSpacingAfter,
            writingDirection: itemIsRTL ? .rightToLeft : .natural,
            headIndent: textIndent,
            firstLineHeadIndent: marker.isEmpty ? textIndent : baseIndent,
            tabStopLocations: marker.isEmpty ? [] : [textIndent],
            tabAlignment: itemIsRTL ? .right : .left
          )
          markerString = marker.isEmpty ? "" : "\(marker)\t"
          activeMarkerFont = isBulletMarker(marker) ? unorderedBulletFont : listMarkerFont
        }

        newlineFont = systemFont(size: baseFontSize)
        newlineParagraphStyle = pStyle
        if !markerString.isEmpty {
          let markerColor: CGColor
          if marker == "☑" {
            markerColor = theme.accentRGBA.cgColor
          } else if isBulletMarker(marker) {
            markerColor = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.78 : 0.74).cgColor
          } else {
            markerColor = secondaryColor
          }
          let markerAttrs: [NSAttributedString.Key: Any] = [
            fontKey: activeMarkerFont,
            colorKey: markerColor,
            paragraphKey: pStyle,
          ]
          mutable.append(NSAttributedString(string: markerString, attributes: markerAttrs))
        }
        appendInlineRuns(
          runs,
          to: mutable,
          baseFontSize: baseFontSize,
          defaultStyle: [],
          paragraphStyle: pStyle,
          textColor: primaryColor,
          theme: theme,
          mathProvider: mathProvider,
          inlineMathLayouts: &inlineMathLayouts
        )

      case .blockquote(let runs):
        let pStyle = makeParagraphStyle(
          lineSpacing: listLineSpacing,
          paragraphSpacing: afterSpacing,
          headIndent: 14,
          firstLineHeadIndent: 14
        )
        newlineFont = systemFont(size: baseFontSize)
        newlineParagraphStyle = pStyle
        appendInlineRuns(
          runs,
          to: mutable,
          baseFontSize: baseFontSize,
          defaultStyle: [],
          paragraphStyle: pStyle,
          textColor: secondaryColor,
          theme: theme,
          extraAttributes: [blockquoteKey: NSNumber(value: true)],
          mathProvider: mathProvider,
          inlineMathLayouts: &inlineMathLayouts
        )

      case .thematicBreak:
        let pStyle = makeParagraphStyle(lineSpacing: 2, paragraphSpacing: afterSpacing)
        newlineFont = systemFont(size: 8)
        newlineParagraphStyle = pStyle
        let ruleAttrs: [NSAttributedString.Key: Any] = [
          fontKey: newlineFont,
          colorKey: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0),
          paragraphKey: pStyle,
          thematicBreakKey: NSNumber(value: true),
        ]
        mutable.append(NSAttributedString(string: " ", attributes: ruleAttrs))
      }

      if !isLast {
        mutable.append(
          NSAttributedString(
            string: "\n",
            attributes: [
              fontKey: newlineFont,
              paragraphKey: newlineParagraphStyle,
            ]
          )
        )
      }
    }

    let (ctFrame, _) = buildCTFrame(for: mutable, constrainedToWidth: textWidth)
    let decorations = extractDecorations(
      from: ctFrame,
      textOrigin: textOrigin,
      contentWidth: textWidth,
      inlineMathLayouts: inlineMathLayouts
    )

    let isHeadingOnly: Bool = {
      guard payload.elements.count == 1, case .heading = payload.elements[0] else { return false }
      return true
    }()
    let hasRTLText = isStronglyRTL(mutable.string)

    return ProseLayoutData(
      plainText: mutable.string,
      textOrigin: textOrigin,
      frame: ctFrame,
      inlineCodePills: decorations.inlineCodePills,
      strikethroughSegments: decorations.strikethroughSegments,
      quoteBars: decorations.quoteBars,
      thematicRules: decorations.thematicRules,
      linkHitRects: decorations.linkHitRects,
      footnoteHitRects: decorations.footnoteHitRects,
      inlineCitationChips: decorations.inlineCitationChips,
      inlineMathPlacements: decorations.inlineMathPlacements,
      isHeadingOnly: isHeadingOnly,
      hasRTLText: hasRTLText
    )
  }

  // MARK: - Prose Layout

  private static func layoutProse(
    payload: ProsePayload,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> BlockLayoutSnapshot {
    let insets = TranscriptEdgeInsets(top: 4, leading: 18, bottom: bottomSpacing, trailing: 18)
    let textWidth = max(containerWidth - insets.leading - insets.trailing, 80)
    let textOrigin = CGPoint(x: insets.leading, y: insets.top)

    let data = buildProseData(
      payload: payload,
      textOrigin: textOrigin,
      textWidth: textWidth,
      baseFontSize: theme.baseFontSize,
      theme: theme,
      mathProvider: mathProvider
    )

    let totalHeight = insets.top + data.frame.size.height + insets.bottom
    return BlockLayoutSnapshot(
      key: key,
      totalHeight: totalHeight,
      contentInsets: insets,
      containerWidth: containerWidth,
      payload: .prose(data)
    )
  }

  // MARK: - GFM Callout Layout

  private static func layoutCallout(
    kind: CalloutKind,
    body: ProsePayload,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let padTop: CGFloat = 10
    let padBottom: CGFloat = 10
    let padLeading: CGFloat = 14
    let padTrailing: CGFloat = 12
    let innerWidth = max(cardWidth - padLeading - padTrailing, 60)

    let accentColor = kind.accentRGBA(isDark: theme.isDark).cgColor
    let titleStyle = makeParagraphStyle(lineSpacing: 2, paragraphSpacing: 0)
    let titleAttrs: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): systemFont(
        size: max(12, theme.baseFontSize * 0.90),
        style: [.bold]
      ),
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): accentColor,
      NSAttributedString.Key(kCTParagraphStyleAttributeName as String): titleStyle,
    ]
    let (titleFrame, _) = buildCTFrame(
      for: NSAttributedString(string: kind.displayTitle, attributes: titleAttrs),
      constrainedToWidth: innerWidth
    )

    let titleOrigin = CGPoint(
      x: outerInsets.leading + padLeading,
      y: outerInsets.top + padTop
    )

    var contentBottomY = titleOrigin.y + titleFrame.size.height
    var bodyData: ProseLayoutData?
    if !body.elements.isEmpty {
      let bodyOrigin = CGPoint(
        x: outerInsets.leading + padLeading,
        y: contentBottomY + 4
      )
      let built = buildProseData(
        payload: body,
        textOrigin: bodyOrigin,
        textWidth: innerWidth,
        baseFontSize: max(12.5, theme.baseFontSize * 0.96),
        theme: theme,
        mathProvider: mathProvider
      )
      bodyData = built
      contentBottomY = bodyOrigin.y + built.frame.size.height
    }

    let cardHeight = (contentBottomY - outerInsets.top) + padBottom
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )
    let accentBarRect = CGRect(
      x: cardRect.minX,
      y: cardRect.minY,
      width: 3.5,
      height: cardRect.height
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .callout(
        CalloutLayoutData(
          kind: kind,
          cardRect: cardRect,
          accentBarRect: accentBarRect,
          titleOrigin: titleOrigin,
          titleFrame: titleFrame,
          body: bodyData
        )
      )
    )
  }

  // MARK: - Collapsible `<details>` Layout

  private static func layoutDetails(
    summary: String,
    body: ProsePayload,
    isExpanded: Bool,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let padX: CGFloat = 12
    let headerPadY: CGFloat = 10
    let innerWidth = max(cardWidth - padX * 2, 60)

    let chevron = isExpanded ? "▾" : "▸"
    let summaryText = "\(chevron)  \(summary)"
    let summaryStyle = makeParagraphStyle(lineSpacing: 2, paragraphSpacing: 0)
    let summaryAttrs: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): systemFont(
        size: max(12.5, theme.baseFontSize * 0.94),
        style: [.bold]
      ),
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textPrimaryRGBA.cgColor,
      NSAttributedString.Key(kCTParagraphStyleAttributeName as String): summaryStyle,
    ]
    let (summaryFrame, _) = buildCTFrame(
      for: NSAttributedString(string: summaryText, attributes: summaryAttrs),
      constrainedToWidth: innerWidth
    )

    let headerHeight = max(38, summaryFrame.size.height + headerPadY * 2)
    let headerRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: headerHeight
    )
    let summaryOrigin = CGPoint(
      x: headerRect.minX + padX,
      y: headerRect.minY + (headerHeight - summaryFrame.size.height) * 0.5
    )

    var cardHeight = headerHeight
    var dividerY: CGFloat?
    var bodyData: ProseLayoutData?

    if isExpanded, !body.elements.isEmpty {
      dividerY = headerRect.maxY
      let bodyOrigin = CGPoint(x: outerInsets.leading + padX, y: headerRect.maxY + 10)
      let built = buildProseData(
        payload: body,
        textOrigin: bodyOrigin,
        textWidth: innerWidth,
        baseFontSize: max(12.5, theme.baseFontSize * 0.94),
        theme: theme,
        mathProvider: mathProvider
      )
      bodyData = built
      cardHeight = (bodyOrigin.y + built.frame.size.height + 10) - outerInsets.top
    }

    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .details(
        DetailsLayoutData(
          summary: summary,
          isExpanded: isExpanded,
          cardRect: cardRect,
          headerRect: headerRect,
          summaryOrigin: summaryOrigin,
          summaryFrame: summaryFrame,
          bodyDividerY: dividerY,
          body: bodyData
        )
      )
    )
  }

  // MARK: - Footnotes Layout

  private static func layoutFootnotes(
    items: [FootnoteItem],
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 10, leading: 16, bottom: bottomSpacing, trailing: 16)
    let contentWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 80)

    let ruleRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: contentWidth,
      height: 0.5
    )

    let elements: [ProseElement] = items.map { item in
      .listItem(marker: "\(item.displayIndex).", indentLevel: 0, runs: item.runs)
    }
    let payload = ProsePayload(elements: elements, plainTextLength: items.count * 24)
    let textOrigin = CGPoint(x: outerInsets.leading, y: ruleRect.maxY + 10)
    let proseData = buildProseData(
      payload: payload,
      textOrigin: textOrigin,
      textWidth: contentWidth,
      baseFontSize: max(11.5, theme.baseFontSize * 0.86),
      theme: theme,
      mathProvider: mathProvider
    )

    let totalHeight = (textOrigin.y + proseData.frame.size.height) + outerInsets.bottom
    return BlockLayoutSnapshot(
      key: key,
      totalHeight: totalHeight,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .footnotes(
        FootnotesLayoutData(
          ruleRect: ruleRect,
          prose: proseData
        )
      )
    )
  }

  // MARK: - Decoration Extraction

  private struct ExtractedDecorations {
    var inlineCodePills: [InlinePillRect] = []
    var strikethroughSegments: [StrikethroughSegment] = []
    var quoteBars: [QuoteBarRect] = []
    var thematicRules: [ThematicRuleRect] = []
    var linkHitRects: [LinkHitRect] = []
    var footnoteHitRects: [FootnoteHitRect] = []
    var inlineCitationChips: [InlineCitationChip] = []
    var inlineMathPlacements: [InlineMathPlacement] = []
  }

  private static func extractDecorations(
    from sendableFrame: SendableCTFrame,
    textOrigin: CGPoint,
    contentWidth: CGFloat,
    inlineMathLayouts: [RenderedMathLayout]
  ) -> ExtractedDecorations {
    var result = ExtractedDecorations()
    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else { return result }

    var lineOrigins = Array(repeating: CGPoint.zero, count: lineCount)
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: lineCount), &lineOrigins)

    var activeQuoteTop: CGFloat?
    var activeQuoteBottom: CGFloat = 0
    var activeQuoteIsRTL = false

    func flushActiveQuote() {
      if let top = activeQuoteTop, activeQuoteBottom > top {
        let barX = activeQuoteIsRTL ? (textOrigin.x + contentWidth - 5) : (textOrigin.x + 2)
        result.quoteBars.append(
          QuoteBarRect(
            rect: CGRect(
              x: barX,
              y: top,
              width: 3,
              height: activeQuoteBottom - top
            )
          )
        )
      }
      activeQuoteTop = nil
      activeQuoteIsRTL = false
    }

    for lineIndex in 0..<lineCount {
      let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, lineIndex), to: CTLine.self)
      let origin = lineOrigins[lineIndex]
      var lineAscent: CGFloat = 0
      var lineDescent: CGFloat = 0
      var lineLeading: CGFloat = 0
      _ = CTLineGetTypographicBounds(line, &lineAscent, &lineDescent, &lineLeading)

      let baselineY = textOrigin.y + (frameHeight - origin.y)
      let lineTop = baselineY - lineAscent
      let lineBottom = baselineY + lineDescent

      let cfRuns = CTLineGetGlyphRuns(line)
      let runCount = CFArrayGetCount(cfRuns)
      var lineIsBlockquote = false
      var lineHasRTLRun = false

      for runIndex in 0..<runCount {
        let run = unsafeBitCast(CFArrayGetValueAtIndex(cfRuns, runIndex), to: CTRun.self)
        let attrs = CTRunGetAttributes(run) as NSDictionary
        let runRange = CTRunGetStringRange(run)
        let isRTLRun = CTRunGetStatus(run).contains(.rightToLeft)
        if isRTLRun {
          lineHasRTLRun = true
        }
        var secondaryOffset: CGFloat = 0
        let xStart = CTLineGetOffsetForStringIndex(line, runRange.location, &secondaryOffset)
        var runAscent: CGFloat = 0
        var runDescent: CGFloat = 0
        var runLeading: CGFloat = 0
        let runWidth = CGFloat(
          CTRunGetTypographicBounds(
            run,
            CFRange(location: 0, length: 0),
            &runAscent,
            &runDescent,
            &runLeading
          )
        )
        // For RTL glyph runs, `runRange.location` sits at the visual RIGHT edge of the run,
        // so subtracting `runWidth` places decorative pills/links/chips on the exact glyphs.
        let visualStartOffset = isRTLRun ? (xStart - runWidth) : xStart
        let runX = textOrigin.x + origin.x + visualStartOffset

        if (attrs[blockquoteKey.rawValue] as? NSNumber)?.boolValue == true {
          lineIsBlockquote = true
        }

        if (attrs[thematicBreakKey.rawValue] as? NSNumber)?.boolValue == true {
          result.thematicRules.append(
            ThematicRuleRect(
              rect: CGRect(
                x: textOrigin.x,
                y: (lineTop + lineBottom) * 0.5,
                width: contentWidth,
                height: 1
              )
            )
          )
        }

        if (attrs[inlineCodeKey.rawValue] as? NSNumber)?.boolValue == true, runWidth > 0.5 {
          // Draw-time horizontal pill padding without injecting literal spaces into the string.
          let padX: CGFloat = 3.5
          let pillX = max(textOrigin.x, runX - padX)
          let pillWidth = runWidth + (runX - pillX) + padX
          result.inlineCodePills.append(
            InlinePillRect(
              rect: CGRect(
                x: pillX,
                y: baselineY - runAscent - 2.0,
                width: pillWidth,
                height: runAscent + runDescent + 4.0
              )
            )
          )
        }

        if (attrs[strikethroughKey.rawValue] as? NSNumber)?.boolValue == true, runWidth > 0.5 {
          let strikeY = baselineY - runAscent * 0.34
          result.strikethroughSegments.append(
            StrikethroughSegment(
              start: CGPoint(x: runX, y: strikeY),
              end: CGPoint(x: runX + runWidth, y: strikeY)
            )
          )
        }

        if let urlString = attrs[linkURLKey.rawValue] as? String, runWidth > 0.5 {
          result.linkHitRects.append(
            LinkHitRect(
              rect: CGRect(
                x: runX,
                y: baselineY - runAscent - 2,
                width: runWidth,
                height: runAscent + runDescent + 4
              ),
              urlString: urlString
            )
          )
        }

        if let footnoteID = attrs[footnoteIDKey.rawValue] as? String,
          let footnoteNum = attrs[footnoteIndexKey.rawValue] as? NSNumber,
          runWidth > 0.5
        {
          result.footnoteHitRects.append(
            FootnoteHitRect(
              rect: CGRect(
                x: runX - 2,
                y: baselineY - runAscent - 4,
                width: runWidth + 4,
                height: runAscent + runDescent + 6
              ),
              identifier: footnoteID,
              displayIndex: footnoteNum.intValue
            )
          )
        }

        if let citationNum = attrs[inlineCitationIndexKey.rawValue] as? NSNumber,
          let citationURL = attrs[inlineCitationURLKey.rawValue] as? String,
          runWidth > 0.5
        {
          let chipWidth = max(14, runWidth - 3)
          let chipHeight = max(14, runAscent + runDescent)
          result.inlineCitationChips.append(
            InlineCitationChip(
              rect: CGRect(
                x: runX + 1.5,
                y: baselineY - runAscent,
                width: chipWidth,
                height: chipHeight
              ),
              index: citationNum.intValue,
              urlString: citationURL
            )
          )
        }

        if let mathNumber = attrs[inlineMathIndexKey.rawValue] as? NSNumber {
          let mathIdx = mathNumber.intValue
          if mathIdx >= 0 && mathIdx < inlineMathLayouts.count {
            let math = inlineMathLayouts[mathIdx]
            let mathOrigin = CGPoint(
              x: runX + 1,
              y: baselineY - math.ascent
            )
            result.inlineMathPlacements.append(
              InlineMathPlacement(origin: mathOrigin, math: math)
            )
          }
        }
      }

      if lineIsBlockquote {
        if activeQuoteTop == nil {
          activeQuoteTop = lineTop - 1
          activeQuoteIsRTL = lineHasRTLRun
        }
        activeQuoteBottom = lineBottom + 1
      } else {
        flushActiveQuote()
      }
    }

    flushActiveQuote()
    return result
  }

  /// Extracts positioned inline math overlays from a `SendableCTFrame` (shared with `TableLayouter`).
  public static func extractInlineMathPlacements(
    from sendableFrame: SendableCTFrame,
    textOrigin: CGPoint,
    inlineMathLayouts: [RenderedMathLayout]
  ) -> [InlineMathPlacement] {
    guard !inlineMathLayouts.isEmpty else { return [] }
    let decorations = extractDecorations(
      from: sendableFrame,
      textOrigin: textOrigin,
      contentWidth: sendableFrame.size.width,
      inlineMathLayouts: inlineMathLayouts
    )
    return decorations.inlineMathPlacements
  }

  // MARK: - User Bubble Layout

  public static let userBubbleCollapsedLineLimit = 12
  public static let userBubbleCollapsedCharLimit = 900

  public static func userBubblePreview(
    for text: String,
    isExpanded: Bool
  ) -> (displayedText: String, isLong: Bool, toggleLabel: String) {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > userBubbleCollapsedLineLimit
    let exceedsChars = text.count > userBubbleCollapsedCharLimit
    let isLong = exceedsLines || exceedsChars

    let displayedText: String
    if isLong && !isExpanded {
      let lineCapped = exceedsLines
        ? lines.prefix(userBubbleCollapsedLineLimit).joined(separator: "\n")
        : text
      let charCapped = lineCapped.count > userBubbleCollapsedCharLimit
        ? String(lineCapped.prefix(userBubbleCollapsedCharLimit))
        : lineCapped
      let trimmedTail = charCapped.replacingOccurrences(
        of: #"[ \t\r\n]+$"#,
        with: "",
        options: .regularExpression
      )
      displayedText = trimmedTail + "…"
    } else {
      displayedText = text
    }

    return (
      displayedText: displayedText,
      isLong: isLong,
      toggleLabel: isExpanded ? "Show less ▴" : "Show more ▾"
    )
  }

  private static func detectUserLinks(in text: String) -> [(range: NSRange, urlString: String)] {
    guard text.contains("http://")
      || text.contains("https://")
      || text.localizedCaseInsensitiveContains("www.")
    else { return [] }
    guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    else { return [] }

    let fullRange = NSRange(location: 0, length: (text as NSString).length)
    var results: [(NSRange, String)] = []
    for match in detector.matches(in: text, options: [], range: fullRange) {
      guard let url = match.url,
        let scheme = url.scheme?.lowercased(),
        scheme == "http" || scheme == "https",
        let host = url.host,
        !host.isEmpty
      else { continue }
      results.append((match.range, url.absoluteString))
    }
    return results
  }

  private static func layoutUserBubble(
    text: String,
    displayState: BlockDisplayState,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let bubblePaddingX: CGFloat = 15
    let bubblePaddingY: CGFloat = 10
    let availableWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let maxBubbleWidth = min(availableWidth * 0.82, 620)
    let maxTextWidth = max(maxBubbleWidth - bubblePaddingX * 2, 60)

    let preview = userBubblePreview(for: text, isExpanded: displayState.isExpanded)
    let pStyle = makeParagraphStyle(
      lineSpacing: max(4.5, theme.baseFontSize * 0.30),
      paragraphSpacing: 0
    )
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
    let kernKey = NSAttributedString.Key(kCTKernAttributeName as String)
    let underlineKey = NSAttributedString.Key(kCTUnderlineStyleAttributeName as String)

    var bubbleAttrs: [NSAttributedString.Key: Any] = [
      fontKey: systemFont(size: theme.baseFontSize),
      colorKey: theme.textPrimaryRGBA.cgColor,
      paragraphKey: pStyle,
    ]
    let bubbleTracking = opticalTracking(forSize: theme.baseFontSize)
    if bubbleTracking != 0, !containsCursiveScript(preview.displayedText) {
      bubbleAttrs[kernKey] = NSNumber(value: Double(bubbleTracking))
    }
    let mutable = NSMutableAttributedString(
      string: preview.displayedText,
      attributes: bubbleAttrs
    )

    let detectedLinks = detectUserLinks(in: preview.displayedText)
    for link in detectedLinks {
      guard link.range.location >= 0,
        link.range.length > 0,
        link.range.location + link.range.length <= mutable.length
      else { continue }
      mutable.addAttributes(
        [
          colorKey: theme.accentRGBA.cgColor,
          underlineKey: NSNumber(value: CTUnderlineStyle.single.rawValue),
          linkURLKey: link.urlString as NSString,
        ],
        range: link.range
      )
    }

    let (_, tightSize) = buildCTFrame(for: mutable, constrainedToWidth: maxTextWidth)
    let minWidthForToggle: CGFloat = preview.isLong ? 110 : 24
    let clampedTextWidth = min(max(ceil(tightSize.width) + 2, minWidthForToggle), maxTextWidth)
    let (finalFrame, _) = buildCTFrame(for: mutable, constrainedToWidth: clampedTextWidth)

    var toggleFrame: SendableCTFrame?
    var toggleSize: CGSize = .zero
    let toggleTopGap: CGFloat = 8
    if preview.isLong {
      let built = buildSingleLineFrame(
        text: preview.toggleLabel,
        font: systemFont(size: max(12, theme.baseFontSize * 0.82), style: [.bold]),
        color: theme.accentRGBA.cgColor,
        maxWidth: clampedTextWidth
      )
      toggleFrame = built.0
      toggleSize = built.1
    }

    let bubbleWidth = min(clampedTextWidth + bubblePaddingX * 2, maxBubbleWidth)
    let contentHeight = finalFrame.size.height + (preview.isLong ? (toggleTopGap + toggleSize.height) : 0)
    let bubbleHeight = contentHeight + bubblePaddingY * 2
    let bubbleX = containerWidth - outerInsets.trailing - bubbleWidth
    let bubbleRect = CGRect(
      x: max(outerInsets.leading, bubbleX),
      y: outerInsets.top,
      width: bubbleWidth,
      height: bubbleHeight
    )
    let textOrigin = CGPoint(
      x: bubbleRect.minX + bubblePaddingX,
      y: bubbleRect.minY + bubblePaddingY
    )

    var toggleOrigin: CGPoint?
    var toggleRect: CGRect?
    if preview.isLong {
      let origin = CGPoint(
        x: textOrigin.x,
        y: textOrigin.y + finalFrame.size.height + toggleTopGap
      )
      toggleOrigin = origin
      toggleRect = CGRect(
        x: origin.x - 4,
        y: origin.y - 4,
        width: min(clampedTextWidth + 8, toggleSize.width + 16),
        height: toggleSize.height + 8
      )
    }

    let linkHitRects: [LinkHitRect] = detectedLinks.isEmpty
      ? []
      : extractDecorations(
        from: finalFrame,
        textOrigin: textOrigin,
        contentWidth: clampedTextWidth,
        inlineMathLayouts: []
      ).linkHitRects

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + bubbleHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .userBubble(
        UserBubbleLayoutData(
          plainText: text,
          bubbleRect: bubbleRect,
          textOrigin: textOrigin,
          frame: finalFrame,
          cornerRadius: 20,
          isLong: preview.isLong,
          isExpanded: displayState.isExpanded,
          toggleRect: toggleRect,
          toggleOrigin: toggleOrigin,
          toggleFrame: toggleFrame,
          linkHitRects: linkHitRects
        )
      )
    )
  }

  // MARK: - Code Block Layout (Highlighting, Line Numbers, Soft Wrap, Diff Tint, Collapse)

  public static func displayedCodeSlice(
    code: String,
    isExpanded: Bool
  ) -> (displayedCode: String, totalLineCount: Int, isCollapsible: Bool) {
    let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
    let totalCount = max(lines.count, 1)
    let isCollapsible = totalCount > codeCollapseThresholdLines
    if isCollapsible && !isExpanded {
      let prefix = lines.prefix(codeCollapsedVisibleLines).joined(separator: "\n")
      return (prefix, totalCount, true)
    }
    return (code, totalCount, isCollapsible)
  }

  private static func layoutCodeBlock(
    language: String?,
    code: String,
    displayState: BlockDisplayState,
    highlightTokens: [HighlightToken]?,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 4, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let headerHeight: CGFloat = 34
    let artifactKind = ArtifactPreviewSupport.kind(for: language, content: code)
    let isShowingPreview = displayState.isShowingPreview && artifactKind != nil
    let (slicedCode, totalLineCount, rawIsCollapsible) = displayedCodeSlice(
      code: code,
      isExpanded: displayState.isExpanded
    )
    let isCollapsible = !isShowingPreview && rawIsCollapsible
    let footerHeight: CGFloat = isCollapsible ? 30 : 0

    let codeFontSize = max(11.5, theme.baseFontSize * 0.87)
    let showLineNumbers = displayState.showLineNumbers

    if isShowingPreview, let artifactKind {
      let previewHeight = ArtifactPreviewSupport.inlineHeight(for: artifactKind)
      let cardHeight = headerHeight + previewHeight
      let cardRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top,
        width: cardWidth,
        height: cardHeight
      )
      let previewRect = CGRect(
        x: cardRect.minX,
        y: cardRect.minY + headerHeight,
        width: cardRect.width,
        height: previewHeight
      )
      let (placeholderFrame, _) = buildCTFrame(
        for: NSAttributedString(string: " "),
        constrainedToWidth: max(cardWidth, 60)
      )
      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .codeBlock(
          CodeBlockLayoutData(
            language: language,
            code: code,
            totalLineCount: totalLineCount,
            isCollapsible: false,
            isExpanded: displayState.isExpanded,
            isSoftWrapped: displayState.isSoftWrapped,
            showLineNumbers: showLineNumbers,
            artifactKind: artifactKind,
            isShowingPreview: true,
            previewRect: previewRect,
            cardRect: cardRect,
            headerHeight: headerHeight,
            footerHeight: 0,
            contentViewportRect: previewRect,
            horizontalContentWidth: cardRect.width,
            contentHeight: previewHeight,
            gutterWidth: 0,
            textInsets: TranscriptEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0),
            codeFontSize: codeFontSize,
            lineNumbers: [],
            diffLineTints: [],
            frame: placeholderFrame
          )
        )
      )
    }

    let displayCode = slicedCode.isEmpty ? " " : slicedCode
    let digits = max(2, String(totalLineCount).count)
    let gutterWidth: CGFloat = showLineNumbers ? (CGFloat(digits) * (codeFontSize * 0.65) + 18) : 0
    let textInsets = TranscriptEdgeInsets(
      top: 12,
      leading: gutterWidth + 12,
      bottom: 12,
      trailing: 14
    )

    let baseFont = monospaceFont(size: codeFontSize)
    let pStyle = makeParagraphStyle(
      lineSpacing: 3.5,
      paragraphSpacing: 0,
      writingDirection: .leftToRight,
      lineBreakMode: displayState.isSoftWrapped ? .byWordWrapping : .byClipping
    )
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)

    let mutable = NSMutableAttributedString(
      string: displayCode,
      attributes: [
        fontKey: baseFont,
        colorKey: theme.textPrimaryRGBA.cgColor,
        paragraphKey: pStyle,
      ]
    )

    let tokens = highlightTokens ?? StreamingCodeHighlighter.tokenize(
      code: displayCode,
      language: language,
      theme: theme
    )
    let nsDisplayCode = displayCode as NSString
    for token in tokens {
      guard let range = safeComposedNSRange(
        location: token.utf16Location,
        length: token.utf16Length,
        in: nsDisplayCode
      ) else { continue }
      mutable.addAttribute(colorKey, value: token.color.cgColor, range: range)
      if !token.style.isEmpty {
        mutable.addAttribute(
          fontKey,
          value: monospaceFont(size: codeFontSize, style: token.style),
          range: range
        )
      }
    }

    let framesetter = CTFramesetterCreateWithAttributedString(mutable as CFAttributedString)
    let innerViewportWidth = max(cardWidth - textInsets.leading - textInsets.trailing, 60)

    let textCanvasWidth: CGFloat
    let textCanvasHeight: CGFloat
    if displayState.isSoftWrapped {
      var fitRange = CFRange(location: 0, length: 0)
      let wrapped = CTFramesetterSuggestFrameSizeWithConstraints(
        framesetter,
        CFRange(location: 0, length: mutable.length),
        nil,
        CGSize(width: innerViewportWidth, height: CGFloat.greatestFiniteMagnitude),
        &fitRange
      )
      textCanvasWidth = innerViewportWidth
      textCanvasHeight = max(ceil(wrapped.height) + 4, 20)
    } else {
      var fitRange = CFRange(location: 0, length: 0)
      let unwrapped = CTFramesetterSuggestFrameSizeWithConstraints(
        framesetter,
        CFRange(location: 0, length: mutable.length),
        nil,
        CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
        &fitRange
      )
      textCanvasWidth = max(innerViewportWidth, ceil(unwrapped.width) + 4)
      textCanvasHeight = max(ceil(unwrapped.height) + 4, 20)
    }

    let horizontalContentWidth = displayState.isSoftWrapped
      ? cardWidth
      : (textCanvasWidth + textInsets.leading + textInsets.trailing)

    let path = CGPath(
      rect: CGRect(x: 0, y: 0, width: textCanvasWidth, height: textCanvasHeight),
      transform: nil
    )
    let ctFrame = CTFramesetterCreateFrame(
      framesetter,
      CFRange(location: 0, length: mutable.length),
      path,
      nil
    )
    let sendableFrame = SendableCTFrame(
      frame: ctFrame,
      size: CGSize(width: textCanvasWidth, height: textCanvasHeight)
    )

    // Extract line-number baselines & diff line tints from the laid-out CTFrame.
    let (lineNumbers, diffTints) = extractCodeLineMetrics(
      frame: sendableFrame,
      code: displayCode,
      language: language,
      textInsets: textInsets,
      canvasWidth: horizontalContentWidth,
      gutterWidth: gutterWidth,
      collectLineNumbers: showLineNumbers
    )

    let contentHeight = textInsets.top + textCanvasHeight + textInsets.bottom
    let cardHeight = headerHeight + contentHeight + footerHeight
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )
    let contentViewportRect = CGRect(
      x: cardRect.minX,
      y: cardRect.minY + headerHeight,
      width: cardRect.width,
      height: contentHeight
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .codeBlock(
        CodeBlockLayoutData(
          language: language,
          code: code,
          totalLineCount: totalLineCount,
          isCollapsible: isCollapsible,
          isExpanded: displayState.isExpanded,
          isSoftWrapped: displayState.isSoftWrapped,
          showLineNumbers: showLineNumbers,
          artifactKind: artifactKind,
          isShowingPreview: false,
          previewRect: .zero,
          cardRect: cardRect,
          headerHeight: headerHeight,
          footerHeight: footerHeight,
          contentViewportRect: contentViewportRect,
          horizontalContentWidth: horizontalContentWidth,
          contentHeight: contentHeight,
          gutterWidth: gutterWidth,
          textInsets: textInsets,
          codeFontSize: codeFontSize,
          lineNumbers: lineNumbers,
          diffLineTints: diffTints,
          frame: sendableFrame
        )
      )
    )
  }

  private static func layoutInteractiveCard(
    descriptor: TranscriptInteractiveCardDescriptor,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let cardHeight = max(60, descriptor.estimatedHeight)
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )
    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .interactiveCard(
        InteractiveCardLayoutData(
          cardID: descriptor.id,
          cardRect: cardRect,
          revision: descriptor.revision
        )
      )
    )
  }

  private static func extractCodeLineMetrics(
    frame sendableFrame: SendableCTFrame,
    code: String,
    language: String?,
    textInsets: TranscriptEdgeInsets,
    canvasWidth: CGFloat,
    gutterWidth: CGFloat,
    collectLineNumbers: Bool
  ) -> ([CodeLineNumberEntry], [DiffLineTintRect]) {
    let normalizedLang = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let isDiff = normalizedLang == "diff" || normalizedLang == "patch"
    guard collectLineNumbers || isDiff else { return ([], []) }

    let cfLines = CTFrameGetLines(sendableFrame.frame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else { return ([], []) }

    var lineOrigins = Array(repeating: CGPoint.zero, count: lineCount)
    CTFrameGetLineOrigins(sendableFrame.frame, CFRange(location: 0, length: lineCount), &lineOrigins)

    let utf16 = Array(code.utf16)
    let frameHeight = sendableFrame.size.height

    var lineNumbers: [CodeLineNumberEntry] = []
    var diffTints: [DiffLineTintRect] = []
    var logicalLine = 0
    var activeDiffState: Bool? = nil  // true = added, false = removed, nil = neutral

    for i in 0..<lineCount {
      let ctLine = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, i), to: CTLine.self)
      let range = CTLineGetStringRange(ctLine)
      let loc = range.location
      let startsLogicalLine = (loc == 0) || (loc > 0 && loc <= utf16.count && utf16[loc - 1] == 0x0A)

      var ascent: CGFloat = 0
      var descent: CGFloat = 0
      var leading: CGFloat = 0
      _ = CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading)

      let baselineY = textInsets.top + (frameHeight - lineOrigins[i].y)

      if startsLogicalLine {
        logicalLine += 1
        if collectLineNumbers {
          lineNumbers.append(CodeLineNumberEntry(number: logicalLine, baselineY: baselineY))
        }
        if isDiff {
          if loc < utf16.count {
            let first = utf16[loc]
            let isHeaderPlus = first == 0x2B && loc + 2 < utf16.count && utf16[loc + 1] == 0x2B && utf16[loc + 2] == 0x2B
            let isHeaderMinus = first == 0x2D && loc + 2 < utf16.count && utf16[loc + 1] == 0x2D && utf16[loc + 2] == 0x2D
            if first == 0x2B && !isHeaderPlus {
              activeDiffState = true
            } else if first == 0x2D && !isHeaderMinus {
              activeDiffState = false
            } else {
              activeDiffState = nil
            }
          } else {
            activeDiffState = nil
          }
        }
      }

      if isDiff, let isAdded = activeDiffState {
        let bandRect = CGRect(
          x: gutterWidth,
          y: baselineY - ascent - 1.5,
          width: max(canvasWidth - gutterWidth, 0),
          height: ascent + descent + 3.5
        )
        diffTints.append(DiffLineTintRect(rect: bandRect, isAdded: isAdded))
      }
    }

    return (lineNumbers, diffTints)
  }

  // MARK: - Display Math Layout (`SwaTex`)

  private static func layoutDisplayMath(
    latex: String,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme,
    mathProvider: any MathRendererProvider
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 8, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let padX: CGFloat = 4
    let padY: CGFloat = 10

    if let rendered = mathProvider.layout(
      latex: latex,
      style: .display,
      fontSize: theme.baseFontSize * 1.25,
      color: theme.textPrimaryRGBA
    ) {
      let contentWidth = max(cardWidth, ceil(rendered.width) + padX * 2)
      let contentHeight = max(ceil(rendered.height) + padY * 2, 36)
      let cardRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top,
        width: cardWidth,
        height: contentHeight
      )
      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + contentHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .displayMath(
          DisplayMathLayoutData(
            latex: latex,
            cardRect: cardRect,
            contentViewportRect: cardRect,
            horizontalContentWidth: contentWidth,
            contentHeight: contentHeight,
            math: rendered,
            fallbackFrame: nil
          )
        )
      )
    }

    let pStyle = makeParagraphStyle(lineSpacing: 3, paragraphSpacing: 0, alignment: .center)
    let attrs: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): monospaceFont(
        size: max(12, theme.baseFontSize * 0.9)
      ),
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textSecondaryRGBA.cgColor,
      NSAttributedString.Key(kCTParagraphStyleAttributeName as String): pStyle,
    ]
    let attrString = NSAttributedString(string: latex, attributes: attrs)
    let (fallbackFrame, _) = buildCTFrame(
      for: attrString,
      constrainedToWidth: max(cardWidth - padX * 2, 80)
    )
    let contentHeight = max(fallbackFrame.size.height + padY * 2, 36)
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: contentHeight
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + contentHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .displayMath(
        DisplayMathLayoutData(
          latex: latex,
          cardRect: cardRect,
          contentViewportRect: cardRect,
          horizontalContentWidth: cardWidth,
          contentHeight: contentHeight,
          math: nil,
          fallbackFrame: fallbackFrame
        )
      )
    )
  }

  // MARK: - Status & Error Notice Layout

  private static func layoutStatusNotice(
    payload: TranscriptStatusBannerPayload,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 4, leading: 16, bottom: bottomSpacing, trailing: 16)
    let availableWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 80)

    switch payload.kind {
    case .failed:
      let barWidth: CGFloat = 2.5
      let barGap: CGFloat = 8.5
      let textWidth = max(availableWidth - barWidth - barGap, 80)

      let bodyStyle = makeParagraphStyle(lineSpacing: 3, paragraphSpacing: 0)
      let bodyAttrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): systemFont(
          size: max(12.5, min(14.5, theme.baseFontSize * 0.90))
        ),
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textPrimaryRGBA.cgColor,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): bodyStyle,
      ]
      let (bodyFrame, _) = buildCTFrame(
        for: NSAttributedString(string: payload.text, attributes: bodyAttrs),
        constrainedToWidth: textWidth
      )

      let textOrigin = CGPoint(
        x: outerInsets.leading + barWidth + barGap,
        y: outerInsets.top + 1
      )
      var contentBottomY = textOrigin.y + bodyFrame.size.height

      var contextOrigin: CGPoint?
      var contextFrame: SendableCTFrame?
      if let contextText = payload.context?.trimmingCharacters(in: .whitespacesAndNewlines),
        !contextText.isEmpty
      {
        let contextFont = systemFont(
          size: max(11, min(12.5, theme.baseFontSize * 0.77)),
          style: []
        )
        let (builtContext, contextSize) = buildSingleLineFrame(
          text: contextText,
          font: contextFont,
          color: theme.textSecondaryRGBA.cgColor,
          maxWidth: textWidth
        )
        let origin = CGPoint(x: textOrigin.x, y: contentBottomY + 2)
        contextOrigin = origin
        contextFrame = builtContext
        contentBottomY = origin.y + contextSize.height
      }

      let contentHeight = max(contentBottomY - outerInsets.top, 18)
      let barRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top + 2,
        width: barWidth,
        height: max(contentHeight - 4, 14)
      )

      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + contentHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .messageError(
          ErrorBannerLayoutData(
            kind: .failed,
            text: payload.text,
            context: payload.context,
            barRect: barRect,
            textOrigin: textOrigin,
            frame: bodyFrame,
            contextOrigin: contextOrigin,
            contextFrame: contextFrame
          )
        )
      )

    case .cancelled, .interrupted:
      let padX: CGFloat = 9
      let padY: CGFloat = 4
      let iconSize: CGFloat = 11
      let iconGap: CGFloat = 5
      let labelFont = systemFont(size: 11.5)
      let labelColor =
        payload.kind == .interrupted
        ? theme.textPrimaryRGBA.cgColor
        : theme.textSecondaryRGBA.cgColor
      let maxLabelWidth = max(40, availableWidth - padX * 2 - iconSize - iconGap)
      let (labelFrame, labelSize) = buildSingleLineFrame(
        text: payload.text,
        font: labelFont,
        color: labelColor,
        maxWidth: maxLabelWidth
      )

      let capsuleHeight = max(24, labelSize.height + padY * 2)
      let capsuleWidth = min(availableWidth, padX * 2 + iconSize + iconGap + labelSize.width)
      let capsuleRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top,
        width: capsuleWidth,
        height: capsuleHeight
      )
      let iconRect = CGRect(
        x: capsuleRect.minX + padX,
        y: capsuleRect.midY - iconSize * 0.5,
        width: iconSize,
        height: iconSize
      )
      let textOrigin = CGPoint(
        x: iconRect.maxX + iconGap,
        y: capsuleRect.midY - labelSize.height * 0.5
      )

      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + capsuleHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .messageError(
          ErrorBannerLayoutData(
            kind: payload.kind,
            text: payload.text,
            context: payload.context,
            barRect: .zero,
            capsuleRect: capsuleRect,
            iconRect: iconRect,
            textOrigin: textOrigin,
            frame: labelFrame
          )
        )
      )

    case .streamingPlaceholder:
      let iconSize: CGFloat = 14
      let iconGap: CGFloat = 6.5
      let labelFont = semiboldSystemFont(size: 13)
      let maxLabelWidth = max(60, availableWidth - 2 - iconSize - iconGap)
      let (labelFrame, labelSize) = buildSingleLineFrame(
        text: payload.text,
        font: labelFont,
        color: theme.textSecondaryRGBA.cgColor,
        maxWidth: maxLabelWidth
      )

      let rowHeight = max(26, labelSize.height + 6)
      let iconRect = CGRect(
        x: outerInsets.leading + 2,
        y: outerInsets.top + (rowHeight - iconSize) * 0.5,
        width: iconSize,
        height: iconSize
      )
      let textOrigin = CGPoint(
        x: iconRect.maxX + iconGap,
        y: iconRect.midY - singleLineVisualCenterY(in: labelFrame, font: labelFont)
      )

      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + rowHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .messageError(
          ErrorBannerLayoutData(
            kind: .streamingPlaceholder,
            text: payload.text,
            barRect: .zero,
            iconRect: iconRect,
            textOrigin: textOrigin,
            frame: labelFrame
          )
        )
      )
    }
  }

  // MARK: - Locked Reasoning & Tool-Call Activity Timeline Layout

  public static func timelineOrangeRGBA(isDark: Bool) -> RGBA {
    isDark
      ? RGBA(r: 0.98, g: 0.62, b: 0.22, a: 1.0)
      : RGBA(r: 0.88, g: 0.45, b: 0.08, a: 1.0)
  }

  private static func singleLineVisualCenterY(
    in sendableFrame: SendableCTFrame,
    font: CTFont
  ) -> CGFloat {
    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    guard CFArrayGetCount(cfLines) > 0 else { return frameHeight * 0.5 }
    var origin = CGPoint.zero
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: 1), &origin)
    let baselineYFromTop = frameHeight - origin.y
    let capHeight = CTFontGetCapHeight(font)
    return baselineYFromTop - capHeight * 0.5
  }

  private static func buildSingleLineFrame(
    text: String,
    font: CTFont,
    color: CGColor,
    maxWidth: CGFloat
  ) -> (SendableCTFrame, CGSize) {
    buildSingleLineFrame(
      title: text,
      subtitle: nil,
      titleFont: font,
      subtitleFont: font,
      titleColor: color,
      subtitleColor: color,
      maxWidth: maxWidth
    )
  }

  private static func buildSingleLineFrame(
    title: String,
    subtitle: String?,
    titleFont: CTFont,
    subtitleFont: CTFont,
    titleColor: CGColor,
    subtitleColor: CGColor,
    maxWidth: CGFloat
  ) -> (SendableCTFrame, CGSize) {
    let safeMaxWidth = max(maxWidth, 20)
    let pStyle = makeParagraphStyle(
      lineSpacing: 0,
      paragraphSpacing: 0,
      lineBreakMode: .byTruncatingTail
    )
    var titleAttrs: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): titleFont,
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): titleColor,
      NSAttributedString.Key(kCTParagraphStyleAttributeName as String): pStyle,
    ]
    if !containsCursiveScript(title) {
      let fontSize = CTFontGetSize(titleFont)
      let tracking = opticalTracking(forSize: fontSize)
      if tracking != 0 {
        titleAttrs[NSAttributedString.Key(kCTKernAttributeName as String)] = NSNumber(
          value: Double(tracking)
        )
      }
    }
    let mutable = NSMutableAttributedString(
      string: title.isEmpty ? " " : title,
      attributes: titleAttrs
    )
    if let subtitle, !subtitle.isEmpty {
      let suffix = " · \(subtitle)"
      var subAttrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): subtitleFont,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): subtitleColor,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): pStyle,
      ]
      if !containsCursiveScript(suffix) {
        let fontSize = CTFontGetSize(subtitleFont)
        let tracking = opticalTracking(forSize: fontSize)
        if tracking != 0 {
          subAttrs[NSAttributedString.Key(kCTKernAttributeName as String)] = NSNumber(
            value: Double(tracking)
          )
        }
      }
      mutable.append(NSAttributedString(string: suffix, attributes: subAttrs))
    }
    let attrString: NSAttributedString = mutable
    let rawLine = CTLineCreateWithAttributedString(attrString as CFAttributedString)
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    var leading: CGFloat = 0
    let rawWidth = CGFloat(CTLineGetTypographicBounds(rawLine, &ascent, &descent, &leading))
    let lineHeight = max(ceil(ascent + descent + max(leading, 0)) + 3, 16)

    let framesetter = CTFramesetterCreateWithAttributedString(attrString as CFAttributedString)
    let path = CGPath(
      rect: CGRect(x: 0, y: 0, width: safeMaxWidth, height: lineHeight),
      transform: nil
    )
    let ctFrame = CTFramesetterCreateFrame(
      framesetter,
      CFRange(location: 0, length: attrString.length),
      path,
      nil
    )
    let cfLines = CTFrameGetLines(ctFrame)
    var measuredWidth = min(safeMaxWidth, ceil(rawWidth) + 1)
    if CFArrayGetCount(cfLines) > 0 {
      let line0 = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, 0), to: CTLine.self)
      let line0Width = CGFloat(CTLineGetTypographicBounds(line0, nil, nil, nil))
      measuredWidth = min(safeMaxWidth, max(1, ceil(line0Width) + 1))
    }
    let sendable = SendableCTFrame(
      frame: ctFrame,
      size: CGSize(width: safeMaxWidth, height: lineHeight)
    )
    return (sendable, CGSize(width: measuredWidth, height: lineHeight))
  }

  private static func layoutActivityTimeline(
    payload: TranscriptActivityTimelinePayload,
    displayState: BlockDisplayState,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 2, leading: 18, bottom: bottomSpacing, trailing: 18)
    let maxRightX = max(outerInsets.leading + 80, containerWidth - outerInsets.trailing)
    let headerFontSize = max(12.5, min(13.0, theme.baseFontSize * 0.78))
    let headerFont = semiboldSystemFont(size: headerFontSize)
    let orangeColor = timelineOrangeRGBA(isDark: theme.isDark).cgColor
    let primaryColor = theme.textPrimaryRGBA.cgColor
    let secondaryColor = theme.textSecondaryRGBA.cgColor
    let iconSize: CGFloat = 14
    let iconGap: CGFloat = 6.5
    let chevronGap: CGFloat = 5.5
    let chevronWidth: CGFloat = 11

    var cursorY = outerInsets.top

    // Case 1: Single-step timeline renders that step directly without an extra wrapper row.
    if !payload.usesSummaryWrapper, let onlyStep = payload.steps.first {
      let stepExpanded = displayState.isExpanded || displayState.expandedStepIDs.contains(onlyStep.id)
      let (stepLayout, nextY) = layoutActivityStep(
        step: onlyStep,
        overrideTitle: singleStepTitle(for: onlyStep, payload: payload),
        isExpanded: stepExpanded,
        isStreamingTimeline: payload.isStreaming,
        startX: outerInsets.leading,
        startY: cursorY,
        maxRightX: maxRightX,
        headerFontSize: headerFontSize,
        theme: theme
      )
      cursorY = nextY
      var standaloneRailRect: CGRect?
      if stepExpanded, let stepIcon = stepLayout.iconRect, stepLayout.detailFrame != nil {
        let railTop = stepIcon.maxY + 4
        let railBottom = stepLayout.contentMaxY - 2
        if railBottom > railTop {
          standaloneRailRect = CGRect(
            x: stepIcon.midX - 0.5,
            y: railTop,
            width: 1,
            height: railBottom - railTop
          )
        }
      }
      return BlockLayoutSnapshot(
        key: key,
        totalHeight: cursorY + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .activityTimeline(
          ActivityTimelineLayoutData(
            usesSummaryWrapper: false,
            isWrapperExpanded: stepExpanded,
            isStreaming: payload.isStreaming,
            isOrangeTinted: payload.isOrangeTinted,
            primaryIcon: payload.primaryIcon,
            summaryText: stepLayout.titleText,
            failureNote: stepLayout.statusText,
            outerGuideBarRect: standaloneRailRect,
            steps: [stepLayout]
          )
        )
      )
    }

    // Case 2: Multi-step timeline collapses behind one compact summary line.
    let summary = payload.summaryParts()
    var failureFrame: SendableCTFrame?
    var failureSize: CGSize = .zero
    let failureFont = systemFont(size: max(12, headerFontSize - 0.5))
    let failureGap: CGFloat = 6
    let failureIconSize: CGFloat = 12
    let failureIconGap: CGFloat = 3.5
    if let failureNote = summary.failureNote, !failureNote.isEmpty {
      let built = buildSingleLineFrame(
        text: failureNote,
        font: failureFont,
        color: orangeColor,
        maxWidth: 110
      )
      failureFrame = built.0
      failureSize = built.1
    }

    let failureBlockWidth: CGFloat =
      failureFrame != nil ? (failureGap + failureIconSize + failureIconGap + failureSize.width) : 0
    let reservedRight =
      iconSize + iconGap
      + failureBlockWidth
      + chevronGap + chevronWidth
    let maxTitleWidth = max(40, (maxRightX - outerInsets.leading) - reservedRight)
    let titleColor: CGColor =
      (payload.isStreaming && payload.waitingApprovalCount > 0)
      ? orangeColor
      : (displayState.isExpanded ? primaryColor : secondaryColor)
    let (titleFrame, titleSize) = buildSingleLineFrame(
      text: summary.primary,
      font: headerFont,
      color: titleColor,
      maxWidth: maxTitleWidth
    )

    let rowHeight = max(30, max(titleSize.height, failureSize.height) + 8)
    let rowMidY = cursorY + rowHeight * 0.5
    let iconRect = CGRect(
      x: outerInsets.leading,
      y: rowMidY - iconSize * 0.5,
      width: iconSize,
      height: iconSize
    )
    let titleOrigin = CGPoint(
      x: iconRect.maxX + iconGap,
      y: rowMidY - singleLineVisualCenterY(in: titleFrame, font: headerFont)
    )

    var nextX = titleOrigin.x + titleSize.width
    var failureIconRect: CGRect?
    var failureOrigin: CGPoint?
    if let failureFrame {
      let iconX = nextX + failureGap
      failureIconRect = CGRect(
        x: iconX,
        y: rowMidY - failureIconSize * 0.5,
        width: failureIconSize,
        height: failureIconSize
      )
      failureOrigin = CGPoint(
        x: iconX + failureIconSize + failureIconGap,
        y: rowMidY - singleLineVisualCenterY(in: failureFrame, font: failureFont)
      )
      nextX = iconX + failureIconSize + failureIconGap + failureSize.width
    }

    // Invariant #1: Trailing chevron sits right next to title/status text (never far right).
    let chevronOrigin = CGPoint(x: nextX + chevronGap, y: rowMidY - chevronWidth * 0.5)
    let headerRect = CGRect(
      x: outerInsets.leading - 2,
      y: cursorY,
      width: min(maxRightX - outerInsets.leading + 4, (chevronOrigin.x + chevronWidth + 6) - (outerInsets.leading - 2)),
      height: rowHeight
    )
    cursorY = headerRect.maxY

    var stepLayouts: [ActivityTimelineStepLayout] = []
    var foldRowLayouts: [ActivityTimelineFoldRowLayout] = []
    var outerGuideBarRect: CGRect?

    if displayState.isExpanded, !payload.steps.isEmpty {
      cursorY += 4

      let displayItems = timelineDisplayItems(for: payload, displayState: displayState)
      let foldFont = systemFont(size: headerFontSize)
      let foldMaxLabelWidth = max(60, maxRightX - (outerInsets.leading + iconSize + iconGap) - 6)

      for (idx, item) in displayItems.enumerated() {
        switch item {
        case .step(let step):
          let isStepExpanded = displayState.expandedStepIDs.contains(step.id)
          let (stepLayout, nextY) = layoutActivityStep(
            step: step,
            overrideTitle: nil,
            isExpanded: isStepExpanded,
            isStreamingTimeline: payload.isStreaming,
            startX: outerInsets.leading,
            embedded: true,
            startY: cursorY,
            maxRightX: maxRightX,
            headerFontSize: headerFontSize,
            theme: theme
          )
          stepLayouts.append(stepLayout)
          cursorY = nextY

        case .fold(let hiddenCount, let isLeading):
          let labelText = isLeading
            ? "Show \(hiddenCount) earlier steps"
            : "Show \(hiddenCount) hidden steps"
          let (labelFrame, labelSize) = buildSingleLineFrame(
            text: labelText,
            font: foldFont,
            color: secondaryColor,
            maxWidth: foldMaxLabelWidth
          )
          let foldRowHeight = max(timelineStepHeight, labelSize.height + 6)
          let foldMidY = cursorY + foldRowHeight * 0.5
          let markerRect = CGRect(
            x: iconRect.midX - 1.5,
            y: foldMidY - 5,
            width: 3,
            height: 10
          )
          let labelOrigin = CGPoint(
            x: iconRect.maxX + iconGap,
            y: foldMidY - singleLineVisualCenterY(in: labelFrame, font: foldFont)
          )
          let foldEndX = min(maxRightX, labelOrigin.x + labelSize.width + 6)
          let foldHeaderRect = CGRect(
            x: outerInsets.leading - 2,
            y: cursorY,
            width: max(24, foldEndX - (outerInsets.leading - 2)),
            height: foldRowHeight
          )
          foldRowLayouts.append(
            ActivityTimelineFoldRowLayout(
              hiddenCount: hiddenCount,
              labelText: labelText,
              headerRect: foldHeaderRect,
              markerRect: markerRect,
              labelOrigin: labelOrigin,
              labelFrame: labelFrame
            )
          )
          cursorY = foldHeaderRect.maxY
        }

        if idx < displayItems.count - 1 {
          cursorY += 2
        }
      }

      // The rail shares the sparkle's center, stops at the last collapsed node,
      // and extends down beside the last step's expanded content when open.
      if let lastNodeStep = stepLayouts.last(where: { $0.iconRect != nil }),
        let lastNode = lastNodeStep.iconRect
      {
        let railTop = iconRect.maxY + 4
        let railBottom: CGFloat = lastNodeStep.isExpanded
          ? max(lastNode.midY, lastNodeStep.contentMaxY - 2)
          : lastNode.midY
        outerGuideBarRect = CGRect(
          x: iconRect.midX - 0.5, y: railTop, width: 1, height: max(0, railBottom - railTop)
        )
      }
    }

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: cursorY + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .activityTimeline(
        ActivityTimelineLayoutData(
          usesSummaryWrapper: true,
          isWrapperExpanded: displayState.isExpanded,
          isStreaming: payload.isStreaming,
          isOrangeTinted: payload.isOrangeTinted,
          primaryIcon: payload.primaryIcon,
          summaryText: summary.primary,
          failureNote: summary.failureNote,
          headerRect: headerRect,
          iconRect: iconRect,
          titleOrigin: titleOrigin,
          titleFrame: titleFrame,
          failureIconRect: failureIconRect,
          failureOrigin: failureOrigin,
          failureFrame: failureFrame,
          chevronOrigin: chevronOrigin,
          outerGuideBarRect: outerGuideBarRect,
          steps: stepLayouts,
          foldRows: foldRowLayouts
        )
      )
    )
  }

  /// Step count above which an expanded multi-step timeline folds earlier completed steps.
  public static let timelineFoldThreshold = 10
  /// Number of trailing steps always kept visible when a long timeline is folded.
  public static let timelineFoldVisibleTailCount = 4
  /// Maximum inline lines per payload section (`ARGUMENTS` / `RESULT` / `ERROR`) before clipping.
  public static let timelinePayloadMaxLines = 24
  /// Maximum inline characters per payload section before clipping.
  public static let timelinePayloadMaxCharacters = 1_600
  /// Maximum inline lines for an expanded reasoning step before showing `Open full view`.
  public static let timelineReasoningMaxLines = 10
  /// Maximum inline characters for an expanded reasoning step before showing `Open full view`.
  public static let timelineReasoningMaxCharacters = 600

  enum TimelineDisplayItem {
    case step(TranscriptActivityStep)
    case fold(hiddenCount: Int, isLeading: Bool)
  }

  static func timelineDisplayItems(
    for payload: TranscriptActivityTimelinePayload,
    displayState: BlockDisplayState
  ) -> [TimelineDisplayItem] {
    let steps = payload.steps
    guard !displayState.isShowingAllTimelineSteps,
      steps.count > timelineFoldThreshold
    else {
      return steps.map { .step($0) }
    }

    var pinnedIndices = Set<Int>()
    let tailStart = max(0, steps.count - timelineFoldVisibleTailCount)
    for idx in tailStart..<steps.count {
      pinnedIndices.insert(idx)
    }

    // Ensure the rail always ends at an actual node when the run contains any non-narration step.
    if let lastNodeIdx = steps.lastIndex(where: {
      if case .narration = $0 { return false }
      return true
    }) {
      pinnedIndices.insert(lastNodeIdx)
    }

    for (idx, step) in steps.enumerated() {
      if step.isWarningOrFailure || displayState.expandedStepIDs.contains(step.id) {
        pinnedIndices.insert(idx)
        continue
      }
      switch step {
      case .activeToolCall:
        pinnedIndices.insert(idx)
      case .webSearch(_, _, .searching, _):
        pinnedIndices.insert(idx)
      case .reasoning(_, _, true) where payload.isStreaming:
        pinnedIndices.insert(idx)
      default:
        break
      }
    }

    var items: [TimelineDisplayItem] = []
    var idx = 0
    while idx < steps.count {
      if pinnedIndices.contains(idx) {
        items.append(.step(steps[idx]))
        idx += 1
      } else {
        let runStart = idx
        while idx < steps.count && !pinnedIndices.contains(idx) {
          idx += 1
        }
        let runCount = idx - runStart
        if runCount >= 2 {
          items.append(.fold(hiddenCount: runCount, isLeading: items.isEmpty))
        } else {
          items.append(.step(steps[runStart]))
        }
      }
    }
    return items
  }

  private static func singleStepTitle(
    for step: TranscriptActivityStep,
    payload: TranscriptActivityTimelinePayload
  ) -> String? {
    switch step {
    case .reasoning:
      return payload.summaryParts().primary
    case .webSearch(_, let label, _, _):
      return label.isEmpty ? payload.summaryParts().primary : label
    case .toolCall, .activeToolCall, .narration:
      return nil
    }
  }

  #if os(iOS)
  static let timelineStepHeight: CGFloat = 32
  #else
  static let timelineStepHeight: CGFloat = 26
  #endif

  private static func layoutActivityStep(
    step: TranscriptActivityStep,
    overrideTitle: String?,
    isExpanded: Bool,
    isStreamingTimeline: Bool,
    startX: CGFloat,
    embedded: Bool = false,
    startY: CGFloat,
    maxRightX: CGFloat,
    headerFontSize: CGFloat,
    theme: TranscriptTheme
  ) -> (ActivityTimelineStepLayout, CGFloat) {
    let headerFont = embedded && !isExpanded
      ? systemFont(size: headerFontSize) : semiboldSystemFont(size: headerFontSize)
    let statusFont = systemFont(size: max(12, headerFontSize - 0.5))
    let primaryColor = theme.textPrimaryRGBA.cgColor
    let secondaryColor = theme.textSecondaryRGBA.cgColor
    let orangeColor = timelineOrangeRGBA(isDark: theme.isDark).cgColor
    let iconSize: CGFloat = 14
    let iconGap: CGFloat = 6.5
    let statusGap: CGFloat = 6
    let statusIconSize: CGFloat = 12
    let statusIconGap: CGFloat = 3.5
    let chevronGap: CGFloat = 5.5
    let chevronWidth: CGFloat = 11
    let actionIconSize: CGFloat = 26
    let actionGap: CGFloat = 4
    let availableWidth = max(60, maxRightX - startX)

    // Standalone narration (only emitted when a round has no tool calls)
    if case .narration(let id, let text) = step {
      let indent = embedded ? iconSize + iconGap : 0
      let pStyle = makeParagraphStyle(lineSpacing: 3, paragraphSpacing: 0)
      let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): systemFont(
          size: max(12, theme.baseFontSize * 0.86)
        ),
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): secondaryColor,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): pStyle,
      ]
      let (frame, _) = buildCTFrame(
        for: NSAttributedString(string: text, attributes: attrs),
        constrainedToWidth: availableWidth - indent
      )
      let rect = CGRect(x: startX, y: startY, width: availableWidth, height: frame.size.height)
      let layout = ActivityTimelineStepLayout(
        stepID: id,
        titleText: text,
        statusText: nil,
        icon: nil,
        iconRect: nil,
        isExpandable: false,
        isExpanded: false,
        isOrangeTinted: false,
        isStreaming: false,
        headerRect: rect,
        titleOrigin: CGPoint(x: startX + indent, y: startY),
        titleFrame: frame
      )
      return (layout, rect.maxY)
    }

    // Embedded completed reasoning renders its excerpt directly without a redundant `Thought` label:
    // - Short 1-line thoughts render inline with no chevron.
    // - Multi-line thoughts collapse to a 1-line excerpt with `›`, and expand directly in place
    //   beside the filled `●` node and 1 pt rail (with `Open full view` only when long).
    if embedded, case .reasoning(let id, let text, let isFinal) = step {
      let stepIsStreaming = isStreamingTimeline && isFinal
      let displayText = reasoningDisplayText(text)
      if !stepIsStreaming, !displayText.isEmpty {
        let excerpt = reasoningExcerpt(text)
        let bodyFontSize = max(12.5, min(13.5, theme.baseFontSize * 0.80))
        let bodyFont = systemFont(size: bodyFontSize)
        let titleX = startX + iconSize + iconGap
        let headerPadding: CGFloat = 4

        let measureAttr = NSAttributedString(
          string: excerpt.isEmpty ? displayText : excerpt,
          attributes: [NSAttributedString.Key(kCTFontAttributeName as String): systemFont(size: headerFontSize)]
        )
        let measureLine = CTLineCreateWithAttributedString(measureAttr as CFAttributedString)
        let naturalWidth = ceil(CGFloat(CTLineGetTypographicBounds(measureLine, nil, nil, nil))) + 1
        let singleLineFitWidth = max(36, availableWidth - iconSize - iconGap - headerPadding)
        let fitsOnSingleLine = !displayText.contains("\n") && naturalWidth <= singleLineFitWidth

        if isExpanded && !fitsOnSingleLine {
          let bodyWidth = max(60, maxRightX - titleX)
          let bodyAttr = buildReasoningBodyAttributedString(text: text, theme: theme)
          let (bodyFrame, _) = buildCTFrame(for: bodyAttr, constrainedToWidth: bodyWidth)
          let bodyTopY = startY + 4
          let bodyOrigin = CGPoint(x: titleX, y: bodyTopY)
          let firstLineMidY = bodyTopY + singleLineVisualCenterY(in: bodyFrame, font: bodyFont)
          let iconRect = CGRect(
            x: startX,
            y: firstLineMidY - iconSize * 0.5,
            width: iconSize,
            height: iconSize
          )
          let expandHitRects = extractAttributeRects(
            key: expandDetailActionKey,
            from: bodyFrame,
            textOrigin: bodyOrigin
          )
          let bottomY = max(startY + timelineStepHeight, bodyTopY + bodyFrame.size.height + 4)
          let headerRect = CGRect(
            x: startX - 2,
            y: startY,
            width: max(24, maxRightX - (startX - 2)),
            height: bottomY - startY
          )
          let layout = ActivityTimelineStepLayout(
            stepID: id,
            titleText: excerpt.isEmpty ? "Thought" : excerpt,
            subtitleText: nil,
            statusText: nil,
            icon: .brain,
            iconRect: iconRect,
            isExpandable: true,
            isExpanded: true,
            isOrangeTinted: false,
            isStreaming: false,
            headerRect: headerRect,
            titleOrigin: bodyOrigin,
            titleFrame: bodyFrame,
            chevronOrigin: nil,
            expandTitle: "Reasoning",
            expandText: text,
            detailExpandHitRects: expandHitRects
          )
          return (layout, bottomY)
        }

        let expandable = !fitsOnSingleLine
        let reserved = iconSize + iconGap + (expandable ? (chevronGap + chevronWidth) : 0) + headerPadding
        let maxTitleWidth = max(36, availableWidth - reserved)
        let rowTitle = excerpt.isEmpty ? "Thought" : excerpt
        let rowFont = systemFont(size: headerFontSize)
        let (titleFrame, titleSize) = buildSingleLineFrame(
          text: rowTitle,
          font: rowFont,
          color: secondaryColor,
          maxWidth: maxTitleWidth
        )
        let rowHeight = max(timelineStepHeight, titleSize.height + 6)
        let rowMidY = startY + rowHeight * 0.5
        let iconRect = CGRect(
          x: startX,
          y: rowMidY - iconSize * 0.5,
          width: iconSize,
          height: iconSize
        )
        let titleOrigin = CGPoint(
          x: iconRect.maxX + iconGap,
          y: rowMidY - singleLineVisualCenterY(in: titleFrame, font: rowFont)
        )
        var nextX = titleOrigin.x + titleSize.width
        var chevronOrigin: CGPoint?
        if expandable {
          chevronOrigin = CGPoint(x: nextX + chevronGap, y: rowMidY - chevronWidth * 0.5)
          nextX = nextX + chevronGap + chevronWidth
        }
        let headerEndX = min(maxRightX, nextX + headerPadding)
        let headerRect = CGRect(
          x: startX - 2,
          y: startY,
          width: max(24, headerEndX - (startX - 2)),
          height: rowHeight
        )
        let layout = ActivityTimelineStepLayout(
          stepID: id,
          titleText: rowTitle,
          subtitleText: nil,
          statusText: nil,
          icon: .brain,
          iconRect: iconRect,
          isExpandable: expandable,
          isExpanded: false,
          isOrangeTinted: false,
          isStreaming: false,
          headerRect: headerRect,
          titleOrigin: titleOrigin,
          titleFrame: titleFrame,
          chevronOrigin: chevronOrigin
        )
        return (layout, headerRect.maxY)
      }
    }

    // Determine icon, title, optional inline hint/status, and orange tinting (NO capsule/pill badges!).
    let icon: TranscriptActivityTimelinePayload.SummaryIconKind
    let titleText: String
    var subtitleText: String?
    var statusText: String?
    var statusHasWarningIcon = false
    var statusIsOrange = false
    let isOrangeTinted = step.isWarningOrFailure
    var isExpandable = true
    var stepIsStreaming = false
    let copyText: String? = nil
    var expandTitle: String?
    var expandText: String?
    var showHeaderExpandButton = false

    switch step {
    case .reasoning(_, let text, let isFinal):
      icon = .brain
      stepIsStreaming = isStreamingTimeline && isFinal
      titleText = overrideTitle ?? (stepIsStreaming ? "Thinking…" : "Thought")
      isExpandable = !text.isEmpty
      if isExpanded && !text.isEmpty {
        expandTitle = "Reasoning"
        expandText = text
      }

    case .toolCall(_, let displayName, let argumentsJSON, let resultJSON, let isError, let roundNote):
      icon = .wrench
      titleText = displayName
      subtitleText = Self.toolArgumentHint(from: argumentsJSON, displayName: displayName)
      if isError {
        statusText = "Failed"
        statusHasWarningIcon = true
        statusIsOrange = true
      }
      if isExpanded {
        var sections: [String] = []
        let trimmedNote = roundNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty { sections.append(trimmedNote) }
        sections.append("ARGUMENTS\n\(argumentsJSON.trimmingCharacters(in: .whitespacesAndNewlines))")
        if let res = resultJSON?.trimmingCharacters(in: .whitespacesAndNewlines), !res.isEmpty {
          sections.append("\(isError ? "ERROR" : "RESULT")\n\(res)")
        }
        expandTitle = displayName
        expandText = sections.joined(separator: "\n\n")
        showHeaderExpandButton = true
      }

    case .activeToolCall(_, let displayName, let argumentsJSON, let waiting):
      icon = waiting ? .handRaised : .wrench
      titleText = displayName
      subtitleText = Self.toolArgumentHint(from: argumentsJSON, displayName: displayName)
      stepIsStreaming = isStreamingTimeline
      if waiting {
        statusText = "· Waiting for approval"
        statusIsOrange = true
      } else {
        statusText = "· Running…"
      }
      if isExpanded {
        let trimmedArgs = argumentsJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        expandTitle = displayName
        expandText = "ARGUMENTS\n\(trimmedArgs.isEmpty ? "{}" : trimmedArgs)"
        showHeaderExpandButton = true
      }

    case .webSearch(_, let label, let status, let results):
      icon = .globe
      titleText = overrideTitle ?? (label.isEmpty ? "Searched the web" : label)
      stepIsStreaming = isStreamingTimeline && status == .searching
      if status == .failed {
        statusText = "Failed"
        statusHasWarningIcon = true
        statusIsOrange = true
      } else if status == .completed && !results.isEmpty {
        statusText = "(\(results.count))"
      }
      isExpandable = !results.isEmpty || status == .failed

    case .narration:
      icon = .activity
      titleText = ""
    }

    var statusFrame: SendableCTFrame?
    var statusSize: CGSize = .zero
    if let statusText, !statusText.isEmpty {
      let built = buildSingleLineFrame(
        text: statusText,
        font: statusFont,
        color: statusIsOrange ? orangeColor : secondaryColor,
        maxWidth: min(170, availableWidth * 0.48)
      )
      statusFrame = built.0
      statusSize = built.1
    }

    let statusBlockWidth: CGFloat =
      statusFrame != nil
      ? (statusGap + (statusHasWarningIcon ? (statusIconSize + statusIconGap) : 0) + statusSize.width)
      : 0
    let headerPadding: CGFloat = 4
    let actionButtonsWidth: CGFloat =
      (copyText != nil ? (actionGap + actionIconSize) : 0)
      + (showHeaderExpandButton && expandText != nil ? (actionGap + actionIconSize) : 0)

    let reserved =
      iconSize + iconGap
      + statusBlockWidth
      + (isExpandable ? (chevronGap + chevronWidth) : 0)
      + actionButtonsWidth + headerPadding
    let maxTitleWidth = max(36, availableWidth - reserved)
    let titleColor: CGColor = isExpanded ? primaryColor : secondaryColor
    let subtitleColor = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.48 : 0.44).cgColor
    let subtitleFont = systemFont(size: headerFontSize)
    let (titleFrame, titleSize) = buildSingleLineFrame(
      title: titleText,
      subtitle: subtitleText,
      titleFont: headerFont,
      subtitleFont: subtitleFont,
      titleColor: titleColor,
      subtitleColor: subtitleColor,
      maxWidth: maxTitleWidth
    )

    let rowHeight = max(embedded ? timelineStepHeight : 30, max(titleSize.height, statusSize.height) + 6)
    let rowMidY = startY + rowHeight * 0.5
    let iconRect = CGRect(
      x: startX,
      y: rowMidY - iconSize * 0.5,
      width: iconSize,
      height: iconSize
    )
    let titleOrigin = CGPoint(
      x: iconRect.maxX + iconGap,
      y: rowMidY - singleLineVisualCenterY(in: titleFrame, font: headerFont)
    )

    var nextX = titleOrigin.x + titleSize.width
    var statusIconRect: CGRect?
    var statusOrigin: CGPoint?
    if let statusFrame {
      nextX += statusGap
      if statusHasWarningIcon {
        statusIconRect = CGRect(
          x: nextX,
          y: rowMidY - statusIconSize * 0.5,
          width: statusIconSize,
          height: statusIconSize
        )
        nextX += statusIconSize + statusIconGap
      }
      statusOrigin = CGPoint(
        x: nextX,
        y: rowMidY - singleLineVisualCenterY(in: statusFrame, font: statusFont)
      )
      nextX += statusSize.width
    }

    var chevronOrigin: CGPoint?
    if isExpandable {
      // Invariant #1: Trailing chevron sits immediately next to title/status text.
      chevronOrigin = CGPoint(x: nextX + chevronGap, y: rowMidY - chevronWidth * 0.5)
      nextX = nextX + chevronGap + chevronWidth
    }

    let headerEndX = min(maxRightX, nextX + headerPadding)
    let headerRect = CGRect(
      x: startX - 2,
      y: startY,
      width: max(24, headerEndX - (startX - 2)),
      height: rowHeight
    )

    var actionCursorX = headerRect.maxX + actionGap
    var copyButtonRect: CGRect?
    if copyText != nil, (actionCursorX + actionIconSize) <= maxRightX {
      copyButtonRect = CGRect(
        x: actionCursorX,
        y: rowMidY - actionIconSize * 0.5,
        width: actionIconSize,
        height: actionIconSize
      )
      actionCursorX += actionIconSize + actionGap
    }

    var expandButtonRect: CGRect?
    if showHeaderExpandButton, expandText != nil, (actionCursorX + actionIconSize) <= maxRightX {
      expandButtonRect = CGRect(
        x: actionCursorX,
        y: rowMidY - actionIconSize * 0.5,
        width: actionIconSize,
        height: actionIconSize
      )
    }

    var bottomY = headerRect.maxY
    let nestedGuideBarRect: CGRect? = nil
    var detailOrigin: CGPoint?
    var detailFrame: SendableCTFrame?
    var detailLinkHitRects: [LinkHitRect] = []
    var detailExpandHitRects: [CGRect] = []

    if isExpandable && isExpanded {
      let detailX = titleOrigin.x
      let detailWidth = max(60, maxRightX - detailX)
      let detailTopY = headerRect.maxY + 2
      if let detailAttr = buildActivityStepDetailAttributedString(
        step: step,
        theme: theme
      ) {
        let (builtFrame, _) = buildCTFrame(for: detailAttr, constrainedToWidth: detailWidth)
        let origin = CGPoint(x: detailX, y: detailTopY)
        detailOrigin = origin
        detailFrame = builtFrame
        if case .webSearch = step {
          let decorations = extractDecorations(
            from: builtFrame,
            textOrigin: origin,
            contentWidth: detailWidth,
            inlineMathLayouts: []
          )
          detailLinkHitRects = decorations.linkHitRects
        } else {
          detailExpandHitRects = extractAttributeRects(
            key: expandDetailActionKey,
            from: builtFrame,
            textOrigin: origin
          )
        }
        bottomY = detailTopY + builtFrame.size.height + 4
      }
    }

    let stepLayout = ActivityTimelineStepLayout(
      stepID: step.id,
      titleText: titleText,
      subtitleText: subtitleText,
      statusText: statusText,
      icon: embedded ? icon : (icon == .handRaised ? .handRaised : .activity),
      iconRect: iconRect,
      isExpandable: isExpandable,
      isExpanded: isExpanded,
      isOrangeTinted: isOrangeTinted,
      isStreaming: stepIsStreaming,
      headerRect: headerRect,
      titleOrigin: titleOrigin,
      titleFrame: titleFrame,
      statusIconRect: statusIconRect,
      statusOrigin: statusOrigin,
      statusFrame: statusFrame,
      chevronOrigin: chevronOrigin,
      copyButtonRect: copyButtonRect,
      copyButtonOrigin: nil,
      copyButtonFrame: nil,
      copyText: copyText,
      expandButtonRect: expandButtonRect,
      expandTitle: expandTitle,
      expandText: expandText,
      nestedGuideBarRect: nestedGuideBarRect,
      detailOrigin: detailOrigin,
      detailFrame: detailFrame,
      detailLinkHitRects: detailLinkHitRects,
      detailExpandHitRects: detailExpandHitRects
    )
    return (stepLayout, bottomY)
  }

  /// Extracts a concise single-line target hint (path, host, query, command, or identifier)
  /// from JSON tool arguments so repeated tool calls stay distinguishable without wrapping.
  static func toolArgumentHint(from argumentsJSON: String, displayName: String) -> String? {
    let trimmed = argumentsJSON.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.first == "{",
      let data = trimmed.data(using: .utf8),
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      !json.isEmpty
    else { return nil }

    var lowercased: [String: Any] = [:]
    lowercased.reserveCapacity(json.count)
    for (k, v) in json {
      lowercased[k.lowercased()] = v
    }

    func scalarString(for key: String) -> String? {
      guard let raw = lowercased[key] else { return nil }
      if let s = raw as? String { return s }
      if let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
        return n.stringValue
      }
      return nil
    }

    func clean(_ raw: String, maxLength: Int = 48) -> String? {
      let collapsed = raw
        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      guard !collapsed.isEmpty else { return nil }
      if collapsed.caseInsensitiveCompare(displayName) == .orderedSame { return nil }
      if collapsed.count <= maxLength { return collapsed }
      return String(collapsed.prefix(maxLength - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    let pathKeys = [
      "file_path", "filepath", "path", "file", "filename", "target_file",
      "directory", "dir", "folder",
    ]
    for key in pathKeys {
      if let raw = lowercased[key] as? String {
        let trimmedPath = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { continue }
        let components = trimmedPath.split(separator: "/").map(String.init)
        let formatted: String
        if components.count >= 2 {
          let lastTwo = "\(components[components.count - 2])/\(components[components.count - 1])"
          formatted = lastTwo.count <= 32 ? lastTwo : components[components.count - 1]
        } else {
          formatted = components.first ?? trimmedPath
        }
        if let result = clean(formatted) { return result }
      }
    }

    let urlKeys = ["url", "uri", "href", "endpoint", "link"]
    for key in urlKeys {
      if let raw = lowercased[key] as? String {
        let trimmedURL = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else { continue }
        if let comps = URLComponents(string: trimmedURL), let host = comps.host, !host.isEmpty {
          let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
          let path = comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
          let combined = (!path.isEmpty && (cleanHost.count + 1 + path.count) <= 36)
            ? "\(cleanHost)/\(path)"
            : cleanHost
          if let result = clean(combined) { return result }
        } else if let result = clean(trimmedURL) {
          return result
        }
      }
    }

    let queryKeys = [
      "query", "q", "search", "search_query", "pattern", "regex", "term", "keyword", "symbol",
    ]
    for key in queryKeys {
      if let raw = lowercased[key] as? String, let result = clean(raw) {
        return result
      }
    }

    let commandKeys = ["command", "cmd", "script", "expression", "code"]
    for key in commandKeys {
      if let raw = lowercased[key] as? String {
        let firstLine = raw
          .split(whereSeparator: \.isNewline)
          .map { $0.trimmingCharacters(in: .whitespaces) }
          .first(where: { !$0.isEmpty }) ?? ""
        if let result = clean(firstLine) { return result }
      }
    }

    let entityKeys = [
      "title", "name", "repo", "repository", "branch", "ref", "issue", "pr",
      "key", "id", "action", "operation", "method", "topic", "subject",
    ]
    for key in entityKeys {
      if let raw = scalarString(for: key), let result = clean(raw) {
        return result
      }
    }

    if json.count == 1, let onlyString = json.values.first as? String {
      let trimmedOnly = onlyString.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmedOnly.hasPrefix("{"), !trimmedOnly.hasPrefix("["), let result = clean(trimmedOnly) {
        return result
      }
    }

    return nil
  }

  /// Pretty-prints valid JSON objects/arrays for inline readability while leaving
  /// plain text or partial streaming payloads unchanged.
  static func prettyPrintedJSONIfValid(_ raw: String) -> String {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return "{}" }
    guard trimmed.first == "{" || trimmed.first == "[",
      let data = trimmed.data(using: .utf8),
      let json = try? JSONSerialization.jsonObject(with: data),
      let prettyData = try? JSONSerialization.data(
        withJSONObject: json,
        options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
      ),
      let pretty = String(data: prettyData, encoding: .utf8)
    else {
      return trimmed
    }
    return pretty
  }

  /// Caps inline JSON payload previews in expanded tool steps while keeping full content in `[expand]`.
  static func truncatedPayloadPreview(
    _ raw: String,
    maxLines: Int = timelinePayloadMaxLines,
    maxCharacters: Int = timelinePayloadMaxCharacters
  ) -> (preview: String, isTruncated: Bool, omittedLineCount: Int) {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return ("{}", false, 0) }

    let lines = trimmed.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline })
    let needsLineClip = lines.count > maxLines
    let needsCharClip = trimmed.count > maxCharacters
    guard needsLineClip || needsCharClip else {
      return (trimmed, false, 0)
    }

    var keptLines: [Substring] = []
    keptLines.reserveCapacity(min(lines.count, maxLines))
    var charCount = 0
    for line in lines.prefix(maxLines) {
      let separatorCost = keptLines.isEmpty ? 0 : 1
      if charCount + separatorCost + line.count > maxCharacters {
        let remaining = max(0, maxCharacters - charCount - separatorCost)
        if remaining > 0 {
          keptLines.append(line.prefix(remaining))
        }
        break
      }
      keptLines.append(line)
      charCount += separatorCost + line.count
    }

    let preview = keptLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    let omitted = max(0, lines.count - keptLines.count)
    return (preview.isEmpty ? String(trimmed.prefix(maxCharacters)) : preview, true, omitted)
  }

  /// Applies a muted JSON syntax palette (keys, strings, literals, punctuation) directly in UTF-16
  /// without JS overhead so expanded tool payloads stay scannable without competing with main code blocks.
  static func applyMutedJSONHighlighting(
    to attributed: NSMutableAttributedString,
    theme: TranscriptTheme
  ) {
    let string = attributed.string
    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.first == "{" || trimmed.first == "[" else { return }

    let utf16 = Array(string.utf16)
    let count = utf16.count
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let keyColor = (theme.isDark
      ? RGBA(r: 0.58, g: 0.76, b: 0.92, a: 0.90)
      : RGBA(r: 0.16, g: 0.38, b: 0.62, a: 0.90)).cgColor
    let stringColor = (theme.isDark
      ? RGBA(r: 0.64, g: 0.82, b: 0.66, a: 0.88)
      : RGBA(r: 0.18, g: 0.48, b: 0.28, a: 0.88)).cgColor
    let literalColor = (theme.isDark
      ? RGBA(r: 0.86, g: 0.72, b: 0.56, a: 0.90)
      : RGBA(r: 0.58, g: 0.36, b: 0.12, a: 0.90)).cgColor
    let punctuationColor = theme.textSecondaryRGBA.withAlpha(theme.isDark ? 0.70 : 0.75).cgColor

    var i = 0
    while i < count {
      let c = utf16[i]

      // Quoted JSON key or string value
      if c == 0x22 {
        let start = i
        i += 1
        while i < count {
          if utf16[i] == 0x5C && i + 1 < count {
            i += 2
            continue
          }
          if utf16[i] == 0x22 {
            i += 1
            break
          }
          i += 1
        }
        var lookahead = i
        while lookahead < count {
          let w = utf16[lookahead]
          if w == 0x20 || w == 0x09 || w == 0x0A || w == 0x0D {
            lookahead += 1
          } else {
            break
          }
        }
        let isKey = lookahead < count && utf16[lookahead] == 0x3A
        attributed.addAttribute(
          colorKey,
          value: isKey ? keyColor : stringColor,
          range: NSRange(location: start, length: i - start)
        )
        continue
      }

      // Structural punctuation: { } [ ] : ,
      if c == 0x7B || c == 0x7D || c == 0x5B || c == 0x5D || c == 0x3A || c == 0x2C {
        attributed.addAttribute(
          colorKey,
          value: punctuationColor,
          range: NSRange(location: i, length: 1)
        )
        i += 1
        continue
      }

      // Numeric literal
      if (c >= 0x30 && c <= 0x39)
        || (c == 0x2D && i + 1 < count && utf16[i + 1] >= 0x30 && utf16[i + 1] <= 0x39)
      {
        let start = i
        i += 1
        while i < count {
          let n = utf16[i]
          if (n >= 0x30 && n <= 0x39) || n == 0x2E || n == 0x65 || n == 0x45 || n == 0x2B || n == 0x2D {
            i += 1
          } else {
            break
          }
        }
        attributed.addAttribute(
          colorKey,
          value: literalColor,
          range: NSRange(location: start, length: i - start)
        )
        continue
      }

      // Boolean / null keywords
      if c == 0x74 || c == 0x66 || c == 0x6E {
        let start = i
        while i < count && utf16[i] >= 0x61 && utf16[i] <= 0x7A {
          i += 1
        }
        let len = i - start
        if (len == 4 && utf16[start] == 0x74 && utf16[start + 1] == 0x72 && utf16[start + 2] == 0x75 && utf16[start + 3] == 0x65)
          || (len == 5 && utf16[start] == 0x66 && utf16[start + 1] == 0x61 && utf16[start + 2] == 0x6C && utf16[start + 3] == 0x73 && utf16[start + 4] == 0x65)
          || (len == 4 && utf16[start] == 0x6E && utf16[start + 1] == 0x75 && utf16[start + 2] == 0x6C && utf16[start + 3] == 0x6C)
        {
          attributed.addAttribute(
            colorKey,
            value: literalColor,
            range: NSRange(location: start, length: len)
          )
        }
        continue
      }

      i += 1
    }
  }

  private static func extractAttributeRects(
    key: NSAttributedString.Key,
    from sendableFrame: SendableCTFrame,
    textOrigin: CGPoint
  ) -> [CGRect] {
    let ctFrame = sendableFrame.frame
    let frameHeight = sendableFrame.size.height
    let cfLines = CTFrameGetLines(ctFrame)
    let lineCount = CFArrayGetCount(cfLines)
    guard lineCount > 0 else { return [] }

    var lineOrigins = [CGPoint](repeating: .zero, count: lineCount)
    CTFrameGetLineOrigins(ctFrame, CFRange(location: 0, length: lineCount), &lineOrigins)

    var rects: [CGRect] = []
    for lineIndex in 0..<lineCount {
      let line = unsafeBitCast(CFArrayGetValueAtIndex(cfLines, lineIndex), to: CTLine.self)
      let lineOrigin = lineOrigins[lineIndex]
      let baselineY = textOrigin.y + (frameHeight - lineOrigin.y)
      let cfRuns = CTLineGetGlyphRuns(line)
      let runCount = CFArrayGetCount(cfRuns)
      var lineRect: CGRect?

      for runIndex in 0..<runCount {
        let run = unsafeBitCast(CFArrayGetValueAtIndex(cfRuns, runIndex), to: CTRun.self)
        let attrs = CTRunGetAttributes(run) as NSDictionary
        guard attrs[key] != nil else { continue }
        let runRange = CTRunGetStringRange(run)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = CGFloat(CTRunGetTypographicBounds(run, CFRange(location: 0, length: 0), &ascent, &descent, &leading))
        guard width > 0 else { continue }
        var secondaryOffset: CGFloat = 0
        let startX = textOrigin.x + lineOrigin.x + CTLineGetOffsetForStringIndex(line, runRange.location, &secondaryOffset)
        let runRect = CGRect(
          x: startX,
          y: baselineY - ascent,
          width: width,
          height: max(ascent + descent, 14)
        )
        lineRect = lineRect?.union(runRect) ?? runRect
      }

      if let lineRect {
        rects.append(lineRect)
      }
    }
    return rects
  }

  private static func truncationNotePrefix(omittedLineCount: Int) -> String {
    if omittedLineCount > 0 {
      let noun = omittedLineCount == 1 ? "line" : "lines"
      return "… \(omittedLineCount) more \(noun) · "
    }
    return "… truncated · "
  }

  /// Extracts a clean single-line excerpt for a collapsed embedded reasoning step.
  static func reasoningExcerpt(_ text: String) -> String {
    let display = reasoningDisplayText(text)
    guard !display.isEmpty else { return "" }
    let lines = display
      .split(whereSeparator: \.isNewline)
      .map { rawLine -> String in
        var line = rawLine.trimmingCharacters(in: .whitespaces)
        while let first = line.first, first == "#" || first == ">" || first == "-" || first == "*" {
          line.removeFirst()
          line = line.trimmingCharacters(in: .whitespaces)
        }
        line = line
          .replacingOccurrences(of: "**", with: "")
          .replacingOccurrences(of: "__", with: "")
          .replacingOccurrences(of: "`", with: "")
        return line.trimmingCharacters(in: .whitespaces)
      }
      .filter { !$0.isEmpty }
    let joined = lines.joined(separator: " ")
    return joined
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func buildReasoningBodyAttributedString(
    text: String,
    theme: TranscriptTheme
  ) -> NSAttributedString {
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
    let kernKey = NSAttributedString.Key(kCTKernAttributeName as String)

    let bodyFontSize = max(12.5, min(13.5, theme.baseFontSize * 0.80))
    let bodyFont = systemFont(size: bodyFontSize)
    let noteFont = systemFont(size: max(11, theme.baseFontSize * 0.75))
    let secondaryColor = theme.textSecondaryRGBA.cgColor
    let bodyStyle = makeParagraphStyle(lineSpacing: 4.5, paragraphSpacing: 8)

    let displayText = reasoningDisplayText(text)
    let clipped = truncatedPayloadPreview(
      displayText,
      maxLines: timelineReasoningMaxLines,
      maxCharacters: timelineReasoningMaxCharacters
    )

    var attrs: [NSAttributedString.Key: Any] = [
      fontKey: bodyFont,
      colorKey: secondaryColor,
      paragraphKey: bodyStyle,
    ]
    let bodyTracking = opticalTracking(forSize: bodyFontSize)
    if bodyTracking != 0, !containsCursiveScript(clipped.preview) {
      attrs[kernKey] = NSNumber(value: Double(bodyTracking))
    }

    let mutable = NSMutableAttributedString(string: clipped.preview, attributes: attrs)
    if clipped.isTruncated {
      mutable.append(
        NSAttributedString(
          string: "\n",
          attributes: [
            fontKey: noteFont,
            colorKey: secondaryColor,
            paragraphKey: bodyStyle,
          ]
        )
      )
      mutable.append(
        NSAttributedString(
          string: truncationNotePrefix(omittedLineCount: clipped.omittedLineCount),
          attributes: [
            fontKey: noteFont,
            colorKey: secondaryColor,
            paragraphKey: bodyStyle,
            expandDetailActionKey: NSNumber(value: true),
          ]
        )
      )
      mutable.append(
        NSAttributedString(
          string: "Open full view",
          attributes: [
            fontKey: noteFont,
            colorKey: theme.accentRGBA.withAlpha(0.90).cgColor,
            paragraphKey: bodyStyle,
            expandDetailActionKey: NSNumber(value: true),
          ]
        )
      )
    }
    return mutable
  }

  /// Core Text already adds paragraph spacing. Keep blank lines only inside code,
  /// including a fence whose closing delimiter has not streamed in yet.
  static func reasoningDisplayText(_ text: String) -> String {
    let lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline })
    var output: [Substring] = []
    var fence: (Character, Int)?
    var previousIndentedLine: Int?

    for (index, line) in lines.enumerated() {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if let (marker, length) = fence {
        output.append(line)
        if StreamingTailStabilizer.isClosingFence(trimmed, char: marker, minLength: length) {
          fence = nil
        }
        continue
      }
      guard !trimmed.isEmpty else { continue }

      if line.hasPrefix("    ") || line.hasPrefix("\t") {
        if let previousIndentedLine {
          output.append(contentsOf: lines[(previousIndentedLine + 1)..<index])
        }
        previousIndentedLine = index
      } else {
        previousIndentedLine = nil
        fence = StreamingTailStabilizer.openingFence(trimmed)
      }
      output.append(line)
    }
    return output.joined(separator: "\n")
  }

  private static func buildActivityStepDetailAttributedString(
    step: TranscriptActivityStep,
    theme: TranscriptTheme
  ) -> NSAttributedString? {
    let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
    let kernKey = NSAttributedString.Key(kCTKernAttributeName as String)
    let underlineKey = NSAttributedString.Key(kCTUnderlineStyleAttributeName as String)

    let bodyFontSize = max(12.5, min(13.5, theme.baseFontSize * 0.80))
    let bodyFont = systemFont(size: bodyFontSize)
    let sectionFont = systemFont(size: max(10, theme.baseFontSize * 0.70), style: [.bold])
    let monoFont = monospaceFont(size: max(11, theme.baseFontSize * 0.78))
    let noteFont = systemFont(size: max(11, theme.baseFontSize * 0.75))
    let secondaryColor = theme.textSecondaryRGBA.cgColor
    let primaryColor = theme.textPrimaryRGBA.cgColor
    let accentColor = theme.accentRGBA.cgColor
    let orangeColor = timelineOrangeRGBA(isDark: theme.isDark).cgColor
    let bodyStyle = makeParagraphStyle(lineSpacing: 4.5, paragraphSpacing: 8)
    let sectionStyle = makeParagraphStyle(lineSpacing: 1.5, paragraphSpacing: 2)
    let monoStyle = makeParagraphStyle(lineSpacing: 2.5, paragraphSpacing: 6)

    let mutable = NSMutableAttributedString()

    func appendTruncatedPayload(_ raw: String, color: CGColor, highlightJSON: Bool) {
      let formatted = prettyPrintedJSONIfValid(raw)
      let clipped = truncatedPayloadPreview(formatted)
      let payloadAttr = NSMutableAttributedString(
        string: clipped.preview,
        attributes: [
          fontKey: monoFont,
          colorKey: color,
          paragraphKey: monoStyle,
        ]
      )
      if highlightJSON {
        applyMutedJSONHighlighting(to: payloadAttr, theme: theme)
      }
      mutable.append(payloadAttr)
      if clipped.isTruncated {
        mutable.append(
          NSAttributedString(
            string: "\n",
            attributes: [
              fontKey: noteFont,
              colorKey: secondaryColor,
              paragraphKey: monoStyle,
            ]
          )
        )
        mutable.append(
          NSAttributedString(
            string: truncationNotePrefix(omittedLineCount: clipped.omittedLineCount),
            attributes: [
              fontKey: noteFont,
              colorKey: secondaryColor,
              paragraphKey: monoStyle,
              expandDetailActionKey: NSNumber(value: true),
            ]
          )
        )
        mutable.append(
          NSAttributedString(
            string: "Open full view",
            attributes: [
              fontKey: noteFont,
              colorKey: theme.accentRGBA.withAlpha(0.90).cgColor,
              paragraphKey: monoStyle,
              expandDetailActionKey: NSNumber(value: true),
            ]
          )
        )
      }
    }

    switch step {
    case .reasoning(_, let text, _):
      let displayText = reasoningDisplayText(text)
      guard !displayText.isEmpty else { return nil }
      return buildReasoningBodyAttributedString(text: text, theme: theme)

    case .toolCall(_, _, let argumentsJSON, let resultJSON, let isError, let roundNote):
      // Invariant #2: Attach round notes above ARGUMENTS inside the first tool call's details.
      let trimmedNote = roundNote.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmedNote.isEmpty {
        mutable.append(
          NSAttributedString(
            string: trimmedNote + "\n",
            attributes: [
              fontKey: bodyFont,
              colorKey: secondaryColor,
              paragraphKey: bodyStyle,
            ]
          )
        )
      }

      mutable.append(
        NSAttributedString(
          string: "ARGUMENTS\n",
          attributes: [
            fontKey: sectionFont,
            colorKey: secondaryColor,
            paragraphKey: sectionStyle,
          ]
        )
      )
      appendTruncatedPayload(argumentsJSON, color: primaryColor, highlightJSON: true)

      if let resultJSON {
        let trimmedResult = resultJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedResult.isEmpty {
          mutable.append(NSAttributedString(string: "\n"))
          mutable.append(
            NSAttributedString(
              string: (isError ? "ERROR\n" : "RESULT\n"),
              attributes: [
                fontKey: sectionFont,
                colorKey: isError ? orangeColor : secondaryColor,
                paragraphKey: sectionStyle,
              ]
            )
          )
          appendTruncatedPayload(
            trimmedResult,
            color: isError ? orangeColor : primaryColor,
            highlightJSON: !isError
          )
        }
      }
      return mutable

    case .activeToolCall(_, _, let argumentsJSON, _):
      mutable.append(
        NSAttributedString(
          string: "ARGUMENTS\n",
          attributes: [
            fontKey: sectionFont,
            colorKey: secondaryColor,
            paragraphKey: sectionStyle,
          ]
        )
      )
      appendTruncatedPayload(argumentsJSON, color: primaryColor, highlightJSON: true)
      return mutable

    case .webSearch(_, _, let status, let results):
      if results.isEmpty {
        guard status == .failed else { return nil }
        mutable.append(
          NSAttributedString(
            string: "Web search did not return results.",
            attributes: [
              fontKey: bodyFont,
              colorKey: orangeColor,
              paragraphKey: bodyStyle,
            ]
          )
        )
        return mutable
      }
      let itemStyle = makeParagraphStyle(lineSpacing: 3, paragraphSpacing: 4)
      for (idx, item) in results.enumerated() {
        let title = (item.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
          $0.isEmpty ? nil : $0
        } ?? item.domain
        mutable.append(
          NSAttributedString(
            string: "• ",
            attributes: [
              fontKey: bodyFont,
              colorKey: secondaryColor,
              paragraphKey: itemStyle,
            ]
          )
        )
        mutable.append(
          NSAttributedString(
            string: title,
            attributes: [
              fontKey: bodyFont,
              colorKey: accentColor,
              paragraphKey: itemStyle,
              underlineKey: NSNumber(value: CTUnderlineStyle.single.rawValue),
              linkURLKey: item.url as NSString,
            ]
          )
        )
        if !item.domain.isEmpty && item.domain != title {
          mutable.append(
            NSAttributedString(
              string: "  \(item.domain)",
              attributes: [
                fontKey: systemFont(size: max(11, theme.baseFontSize * 0.78)),
                colorKey: secondaryColor,
                paragraphKey: itemStyle,
              ]
            )
          )
        }
        if idx < results.count - 1 {
          mutable.append(NSAttributedString(string: "\n"))
        }
      }
      return mutable

    case .narration:
      return nil
    }
  }

  // MARK: - Message Actions Footer Layout

  private static func layoutMessageActions(
    payload: TranscriptMessageActionPayload,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 0, leading: 18, bottom: bottomSpacing, trailing: 18)
    let barWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 100)
    let barHeight: CGFloat = 34
    let barRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: barWidth,
      height: barHeight
    )
    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + barHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .messageActions(
        MessageActionsLayoutData(payload: payload, barRect: barRect)
      )
    )
  }

  // MARK: - Mermaid Diagram Layout

  private static func layoutMermaidDiagram(
    source: String,
    displayState: BlockDisplayState,
    isStreaming: Bool,
    renderedDiagram: RenderedDiagramImage?,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 120)
    let headerHeight: CGFloat = 34
    let padX: CGFloat = 14
    let padY: CGFloat = 12

    let showRendered = !displayState.isShowingSource && !isStreaming && renderedDiagram != nil
    let contentHeight: CGFloat
    var fallbackOrigin: CGPoint?
    var fallbackFrame: SendableCTFrame?

    if showRendered, let rendered = renderedDiagram {
      let availWidth = max(cardWidth - padX * 2, 80)
      let naturalHeight = availWidth / rendered.aspectRatio
      let clampedDiagramHeight = min(max(ceil(naturalHeight), 110), 420)
      contentHeight = clampedDiagramHeight + padY * 2
    } else {
      let textToDisplay: String
      if isStreaming && !displayState.isShowingSource {
        textToDisplay = source.isEmpty ? "Rendering diagram…" : source
      } else {
        textToDisplay = source.isEmpty ? "Empty mermaid diagram." : source
      }
      let monoFont = monospaceFont(size: max(11.5, theme.baseFontSize * 0.84))
      let pStyle = makeParagraphStyle(lineSpacing: 3, paragraphSpacing: 0)
      let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): monoFont,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textSecondaryRGBA.cgColor,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): pStyle,
      ]
      let (frame, _) = buildCTFrame(
        for: NSAttributedString(string: textToDisplay, attributes: attrs),
        constrainedToWidth: max(cardWidth - padX * 2, 80)
      )
      fallbackFrame = frame
      fallbackOrigin = CGPoint(x: padX, y: padY)
      contentHeight = max(frame.size.height + padY * 2, 56)
    }

    let cardHeight = headerHeight + contentHeight
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )
    let contentRect = CGRect(
      x: 0,
      y: 0,
      width: cardWidth,
      height: contentHeight
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .mermaidDiagram(
        MermaidDiagramLayoutData(
          source: source,
          cardRect: cardRect,
          headerHeight: headerHeight,
          contentRect: contentRect,
          renderedImage: showRendered ? renderedDiagram : nil,
          isShowingSource: displayState.isShowingSource,
          isStreaming: isStreaming,
          fallbackOrigin: fallbackOrigin,
          fallbackFrame: fallbackFrame
        )
      )
    )
  }

  // MARK: - Inline Image Layout (Remote & Base64 `data:image/`)

  private static func layoutInlineImage(
    payload: InlineImagePayload,
    renderedImage: RenderedImageAsset?,
    cachedAspectRatio: CGFloat?,
    didFail: Bool,
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let availableWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 120)
    let maxDisplayHeight: CGFloat = 360

    if let renderedImage {
      let ratio = renderedImage.aspectRatio
      let maxNaturalWidth = renderedImage.pixelSize.width > 0 ? renderedImage.pixelSize.width : availableWidth
      let widthAtMaxHeight = maxDisplayHeight * ratio
      let targetWidth = min(availableWidth, max(min(maxNaturalWidth, widthAtMaxHeight), 120))
      let cardWidth = min(availableWidth, max(targetWidth, 80))
      let cardHeight = min(maxDisplayHeight, max(64, (cardWidth / ratio).rounded(.up)))
      let cardRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top,
        width: cardWidth,
        height: cardHeight
      )
      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .inlineImage(
          InlineImageLayoutData(
            urlString: payload.urlString,
            altText: payload.altText,
            cardRect: cardRect,
            renderedImage: renderedImage,
            aspectRatio: ratio,
            isFailed: false
          )
        )
      )
    }

    if didFail {
      let labelText = "Image unavailable"
      let font = systemFont(size: max(12, theme.baseFontSize * 0.82), style: .bold)
      let attr = NSAttributedString(
        string: labelText,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String): font,
          NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textSecondaryRGBA.cgColor,
        ]
      )
      let (frame, _) = buildCTFrame(for: attr, constrainedToWidth: max(availableWidth - 52, 80))
      let cardWidth = min(availableWidth, frame.size.width + 44)
      let cardHeight = max(38, frame.size.height + 20)
      let cardRect = CGRect(
        x: outerInsets.leading,
        y: outerInsets.top,
        width: cardWidth,
        height: cardHeight
      )
      let fallbackOrigin = CGPoint(
        x: cardRect.minX + 32,
        y: cardRect.minY + (cardHeight - frame.size.height) * 0.5
      )
      return BlockLayoutSnapshot(
        key: key,
        totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
        contentInsets: outerInsets,
        containerWidth: containerWidth,
        payload: .inlineImage(
          InlineImageLayoutData(
            urlString: payload.urlString,
            altText: payload.altText,
            cardRect: cardRect,
            renderedImage: nil,
            aspectRatio: cachedAspectRatio ?? (16.0 / 9.0),
            isFailed: true,
            fallbackOrigin: fallbackOrigin,
            fallbackFrame: frame
          )
        )
      )
    }

    let ratio = cachedAspectRatio ?? (320.0 / 180.0)
    let cardWidth = min(availableWidth, max(min(availableWidth, maxDisplayHeight * ratio), 180))
    let cardHeight = cachedAspectRatio != nil
      ? min(maxDisplayHeight, max(80, (cardWidth / ratio).rounded(.up)))
      : 180
    let cardRect = CGRect(
      x: outerInsets.leading,
      y: outerInsets.top,
      width: cardWidth,
      height: cardHeight
    )
    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + cardHeight + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .inlineImage(
        InlineImageLayoutData(
          urlString: payload.urlString,
          altText: payload.altText,
          cardRect: cardRect,
          renderedImage: nil,
          aspectRatio: ratio,
          isFailed: false
        )
      )
    )
  }

  // MARK: - Attachment Strip Layout (User & Assistant Messages)

  public static let attachmentTileHeight: CGFloat = 104
  public static let attachmentImageTileWidth: CGFloat = 104
  public static let attachmentFileTileWidth: CGFloat = 152
  public static let attachmentTileSpacing: CGFloat = 10

  private static func layoutAttachmentStrip(
    payload: AttachmentStripPayload,
    thumbnails: [String: RenderedImageAsset],
    key: LayoutKey,
    containerWidth: CGFloat,
    bottomSpacing: CGFloat,
    theme: TranscriptTheme
  ) -> BlockLayoutSnapshot {
    let outerInsets = TranscriptEdgeInsets(top: 4, leading: 16, bottom: bottomSpacing, trailing: 16)
    let availableWidth = max(containerWidth - outerInsets.leading - outerInsets.trailing, 120)
    let tileH = attachmentTileHeight

    let titleFont = systemFont(size: 12, style: .bold)
    let subtitleFont = systemFont(size: 10, style: [])

    var tiles: [AttachmentTileLayout] = []
    tiles.reserveCapacity(payload.items.count)
    var cursorX: CGFloat = 0

    for (idx, item) in payload.items.enumerated() {
      if idx > 0 { cursorX += attachmentTileSpacing }
      let tileW = item.isImage ? attachmentImageTileWidth : attachmentFileTileWidth
      let tileFrame = CGRect(x: cursorX, y: 0, width: tileW, height: tileH)
      cursorX += tileW

      if item.isImage {
        tiles.append(
          AttachmentTileLayout(
            item: item,
            frame: tileFrame,
            thumbnail: thumbnails[item.id]
          )
        )
      } else {
        let innerW = max(tileW - 22, 40)
        let titleAttr = NSAttributedString(
          string: item.filename,
          attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): titleFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textPrimaryRGBA.cgColor,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): makeParagraphStyle(
              lineSpacing: 1.5,
              alignment: .left
            ),
          ]
        )
        let (titleFrame, _) = buildCTFrame(for: titleAttr, constrainedToWidth: innerW)
        let clampedTitleH = min(titleFrame.size.height, 30)

        let sizeString = ByteCountFormatter.string(
          fromByteCount: Int64(max(0, item.byteCount)),
          countStyle: .file
        )
        let subAttr = NSAttributedString(
          string: sizeString,
          attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): subtitleFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): theme.textSecondaryRGBA.cgColor,
          ]
        )
        let (subFrame, _) = buildCTFrame(for: subAttr, constrainedToWidth: innerW)

        let subtitleY = tileH - 11 - subFrame.size.height
        let titleY = max(42, subtitleY - 4 - clampedTitleH)

        tiles.append(
          AttachmentTileLayout(
            item: item,
            frame: tileFrame,
            thumbnail: nil,
            titleOrigin: CGPoint(x: tileFrame.minX + 11, y: titleY),
            titleFrame: titleFrame,
            subtitleOrigin: CGPoint(x: tileFrame.minX + 11, y: subtitleY),
            subtitleFrame: subFrame
          )
        )
      }
    }

    let contentWidth = max(cursorX, 1)
    let stripWidth = min(contentWidth, availableWidth)
    let stripX: CGFloat = payload.isUserMessage
      ? max(outerInsets.leading, containerWidth - outerInsets.trailing - stripWidth)
      : outerInsets.leading
    let stripRect = CGRect(
      x: stripX,
      y: outerInsets.top,
      width: stripWidth,
      height: tileH
    )

    return BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + tileH + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: containerWidth,
      payload: .attachmentStrip(
        AttachmentStripLayoutData(
          isUserMessage: payload.isUserMessage,
          stripRect: stripRect,
          contentWidth: contentWidth,
          contentHeight: tileH,
          tiles: tiles
        )
      )
    )
  }

  // MARK: - Inline Math `CTRunDelegate` Lifetime Box

  private final class InlineMathRunMetricsBox {
    let width: CGFloat
    let ascent: CGFloat
    let descent: CGFloat

    init(width: CGFloat, ascent: CGFloat, descent: CGFloat) {
      self.width = width
      self.ascent = ascent
      self.descent = descent
    }
  }

  private static func makeInlineMathRunDelegate(
    width: CGFloat,
    ascent: CGFloat,
    descent: CGFloat
  ) -> CTRunDelegate? {
    var callbacks = CTRunDelegateCallbacks(
      version: kCTRunDelegateCurrentVersion,
      dealloc: { refCon in
        Unmanaged<InlineMathRunMetricsBox>.fromOpaque(refCon).release()
      },
      getAscent: { refCon in
        Unmanaged<InlineMathRunMetricsBox>.fromOpaque(refCon).takeUnretainedValue().ascent
      },
      getDescent: { refCon in
        Unmanaged<InlineMathRunMetricsBox>.fromOpaque(refCon).takeUnretainedValue().descent
      },
      getWidth: { refCon in
        Unmanaged<InlineMathRunMetricsBox>.fromOpaque(refCon).takeUnretainedValue().width
      }
    )
    let box = InlineMathRunMetricsBox(width: width, ascent: ascent, descent: descent)
    let refCon = Unmanaged.passRetained(box).toOpaque()
    guard let delegate = CTRunDelegateCreate(&callbacks, refCon) else {
      Unmanaged<InlineMathRunMetricsBox>.fromOpaque(refCon).release()
      return nil
    }
    return delegate
  }
}
