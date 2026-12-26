import CoreGraphics
import Foundation

/// Immutable cache key uniquely identifying a block's layout under a given container width,
/// theme, and interactive display state.
public struct LayoutKey: Hashable, Sendable {
  public let contentHash: UInt64
  public let kindTag: UInt8
  /// Container width quantized to 0.5pt increments (`Int((width * 2).rounded())`).
  public let containerWidthHalfPoints: Int
  public let fontScalePermille: Int
  public let themeRevision: UInt64
  public let expandedStateHash: UInt64

  public init(
    contentHash: UInt64,
    kindTag: UInt8,
    containerWidth: CGFloat,
    fontScalePermille: Int,
    themeRevision: UInt64,
    expandedStateHash: UInt64 = 0
  ) {
    self.contentHash = contentHash
    self.kindTag = kindTag
    self.containerWidthHalfPoints = max(1, Int((containerWidth * 2.0).rounded()))
    self.fontScalePermille = fontScalePermille
    self.themeRevision = themeRevision
    self.expandedStateHash = expandedStateHash
  }
}

/// Decorative pill background rect for an inline code run (in flipped block coordinates).
public struct InlinePillRect: Hashable, Sendable {
  public let rect: CGRect

  public init(rect: CGRect) {
    self.rect = rect
  }
}

/// Decorative strikethrough stroke segment (in flipped block coordinates).
public struct StrikethroughSegment: Hashable, Sendable {
  public let start: CGPoint
  public let end: CGPoint

  public init(start: CGPoint, end: CGPoint) {
    self.start = start
    self.end = end
  }
}

/// Vertical left bar for a blockquote section (in flipped block coordinates).
public struct QuoteBarRect: Hashable, Sendable {
  public let rect: CGRect

  public init(rect: CGRect) {
    self.rect = rect
  }
}

/// Horizontal divider rule for a Markdown thematic break (in flipped block coordinates).
public struct ThematicRuleRect: Hashable, Sendable {
  public let rect: CGRect

  public init(rect: CGRect) {
    self.rect = rect
  }
}

/// Clickable / tappable hyperlink hit rect (in flipped block coordinates).
public struct LinkHitRect: Hashable, Sendable {
  public let rect: CGRect
  public let urlString: String

  public init(rect: CGRect, urlString: String) {
    self.rect = rect
    self.urlString = urlString
  }
}

/// Clickable / tappable inline footnote reference (`[^1]`) hit rect.
public struct FootnoteHitRect: Hashable, Sendable {
  public let rect: CGRect
  public let identifier: String
  public let displayIndex: Int

  public init(rect: CGRect, identifier: String, displayIndex: Int) {
    self.rect = rect
    self.identifier = identifier
    self.displayIndex = displayIndex
  }
}

/// Compact clickable inline `[1]` citation chip positioned on the prose baseline.
public struct InlineCitationChip: Hashable, Sendable {
  public let rect: CGRect
  public let index: Int
  public let urlString: String

  public init(rect: CGRect, index: Int, urlString: String) {
    self.rect = rect
    self.index = index
    self.urlString = urlString
  }
}

/// Positioned inline LaTeX math attachment rendered via `SwaTex` inside a prose `CTFrame`.
public struct InlineMathPlacement: Sendable {
  public let origin: CGPoint
  public let math: RenderedMathLayout

  public init(origin: CGPoint, math: RenderedMathLayout) {
    self.origin = origin
    self.math = math
  }
}

/// Precomputed CoreText & CoreGraphics geometry for a `.prose` block.
public struct ProseLayoutData: Sendable {
  public let plainText: String
  public let textOrigin: CGPoint
  public let frame: SendableCTFrame
  public let inlineCodePills: [InlinePillRect]
  public let strikethroughSegments: [StrikethroughSegment]
  public let quoteBars: [QuoteBarRect]
  public let thematicRules: [ThematicRuleRect]
  public let linkHitRects: [LinkHitRect]
  public let footnoteHitRects: [FootnoteHitRect]
  public let inlineCitationChips: [InlineCitationChip]
  public let inlineMathPlacements: [InlineMathPlacement]
  public let isHeadingOnly: Bool
  public let hasRTLText: Bool

  public init(
    plainText: String = "",
    textOrigin: CGPoint,
    frame: SendableCTFrame,
    inlineCodePills: [InlinePillRect],
    strikethroughSegments: [StrikethroughSegment],
    quoteBars: [QuoteBarRect],
    thematicRules: [ThematicRuleRect],
    linkHitRects: [LinkHitRect],
    footnoteHitRects: [FootnoteHitRect] = [],
    inlineCitationChips: [InlineCitationChip] = [],
    inlineMathPlacements: [InlineMathPlacement],
    isHeadingOnly: Bool = false,
    hasRTLText: Bool = false
  ) {
    self.plainText = plainText
    self.textOrigin = textOrigin
    self.frame = frame
    self.inlineCodePills = inlineCodePills
    self.strikethroughSegments = strikethroughSegments
    self.quoteBars = quoteBars
    self.thematicRules = thematicRules
    self.linkHitRects = linkHitRects
    self.footnoteHitRects = footnoteHitRects
    self.inlineCitationChips = inlineCitationChips
    self.inlineMathPlacements = inlineMathPlacements
    self.isHeadingOnly = isHeadingOnly
    self.hasRTLText = hasRTLText
  }
}

/// Precomputed geometry for a GFM callout/alert block (`> [!NOTE]`, etc.).
public struct CalloutLayoutData: Sendable {
  public let kind: CalloutKind
  public let cardRect: CGRect
  public let accentBarRect: CGRect
  public let titleOrigin: CGPoint
  public let titleFrame: SendableCTFrame
  public let body: ProseLayoutData?

  public init(
    kind: CalloutKind,
    cardRect: CGRect,
    accentBarRect: CGRect,
    titleOrigin: CGPoint,
    titleFrame: SendableCTFrame,
    body: ProseLayoutData?
  ) {
    self.kind = kind
    self.cardRect = cardRect
    self.accentBarRect = accentBarRect
    self.titleOrigin = titleOrigin
    self.titleFrame = titleFrame
    self.body = body
  }
}

/// Precomputed geometry for a collapsible `<details><summary>` disclosure block.
public struct DetailsLayoutData: Sendable {
  public let summary: String
  public let isExpanded: Bool
  public let cardRect: CGRect
  public let headerRect: CGRect
  public let summaryOrigin: CGPoint
  public let summaryFrame: SendableCTFrame
  public let bodyDividerY: CGFloat?
  public let body: ProseLayoutData?

  public init(
    summary: String,
    isExpanded: Bool,
    cardRect: CGRect,
    headerRect: CGRect,
    summaryOrigin: CGPoint,
    summaryFrame: SendableCTFrame,
    bodyDividerY: CGFloat?,
    body: ProseLayoutData?
  ) {
    self.summary = summary
    self.isExpanded = isExpanded
    self.cardRect = cardRect
    self.headerRect = headerRect
    self.summaryOrigin = summaryOrigin
    self.summaryFrame = summaryFrame
    self.bodyDividerY = bodyDividerY
    self.body = body
  }
}

/// Precomputed geometry for a message-bottom `.footnotes` section.
public struct FootnotesLayoutData: Sendable {
  public let ruleRect: CGRect
  public let prose: ProseLayoutData

  public init(ruleRect: CGRect, prose: ProseLayoutData) {
    self.ruleRect = ruleRect
    self.prose = prose
  }
}

/// Precomputed geometry for a `.userBubble` block (with optional long-message collapse toggle
/// and off-main detected URL hit rects).
public struct UserBubbleLayoutData: Sendable {
  public let plainText: String
  public let bubbleRect: CGRect
  public let textOrigin: CGPoint
  public let frame: SendableCTFrame
  public let cornerRadius: CGFloat
  public let isLong: Bool
  public let isExpanded: Bool
  public let toggleRect: CGRect?
  public let toggleOrigin: CGPoint?
  public let toggleFrame: SendableCTFrame?
  public let linkHitRects: [LinkHitRect]

  public init(
    plainText: String = "",
    bubbleRect: CGRect,
    textOrigin: CGPoint,
    frame: SendableCTFrame,
    cornerRadius: CGFloat,
    isLong: Bool = false,
    isExpanded: Bool = false,
    toggleRect: CGRect? = nil,
    toggleOrigin: CGPoint? = nil,
    toggleFrame: SendableCTFrame? = nil,
    linkHitRects: [LinkHitRect] = []
  ) {
    self.plainText = plainText
    self.bubbleRect = bubbleRect
    self.textOrigin = textOrigin
    self.frame = frame
    self.cornerRadius = cornerRadius
    self.isLong = isLong
    self.isExpanded = isExpanded
    self.toggleRect = toggleRect
    self.toggleOrigin = toggleOrigin
    self.toggleFrame = toggleFrame
    self.linkHitRects = linkHitRects
  }
}

/// One line number positioned in the code gutter (aligned with logical lines even under soft-wrap).
public struct CodeLineNumberEntry: Hashable, Sendable {
  public let number: Int
  public let baselineY: CGFloat

  public init(number: Int, baselineY: CGFloat) {
    self.number = number
    self.baselineY = baselineY
  }
}

/// Diff background tint band for `+` (added) and `-` (removed) lines in `diff` code blocks.
public struct DiffLineTintRect: Hashable, Sendable {
  public let rect: CGRect
  public let isAdded: Bool

  public init(rect: CGRect, isAdded: Bool) {
    self.rect = rect
    self.isAdded = isAdded
  }
}

/// Precomputed geometry for a `.codeBlock` block with syntax highlighting, optional line
/// numbers, soft-wrap toggle, diff line tinting, and long-block collapse footer.
public struct CodeBlockLayoutData: Sendable {
  public let language: String?
  public let code: String
  public let totalLineCount: Int
  public let isCollapsible: Bool
  public let isExpanded: Bool
  public let isSoftWrapped: Bool
  public let showLineNumbers: Bool
  public let artifactKind: ArtifactPreviewKind?
  public let isShowingPreview: Bool
  public let previewRect: CGRect
  public let cardRect: CGRect
  public let headerHeight: CGFloat
  public let footerHeight: CGFloat
  public let contentViewportRect: CGRect
  public let horizontalContentWidth: CGFloat
  public let contentHeight: CGFloat
  public let gutterWidth: CGFloat
  public let textInsets: TranscriptEdgeInsets
  public let codeFontSize: CGFloat
  public let lineNumbers: [CodeLineNumberEntry]
  public let diffLineTints: [DiffLineTintRect]
  public let frame: SendableCTFrame

  public init(
    language: String?,
    code: String,
    totalLineCount: Int,
    isCollapsible: Bool,
    isExpanded: Bool,
    isSoftWrapped: Bool,
    showLineNumbers: Bool,
    artifactKind: ArtifactPreviewKind? = nil,
    isShowingPreview: Bool = false,
    previewRect: CGRect = .zero,
    cardRect: CGRect,
    headerHeight: CGFloat,
    footerHeight: CGFloat,
    contentViewportRect: CGRect,
    horizontalContentWidth: CGFloat,
    contentHeight: CGFloat,
    gutterWidth: CGFloat,
    textInsets: TranscriptEdgeInsets,
    codeFontSize: CGFloat,
    lineNumbers: [CodeLineNumberEntry],
    diffLineTints: [DiffLineTintRect],
    frame: SendableCTFrame
  ) {
    self.language = language
    self.code = code
    self.totalLineCount = totalLineCount
    self.isCollapsible = isCollapsible
    self.isExpanded = isExpanded
    self.isSoftWrapped = isSoftWrapped
    self.showLineNumbers = showLineNumbers
    self.artifactKind = artifactKind
    self.isShowingPreview = isShowingPreview
    self.previewRect = previewRect
    self.cardRect = cardRect
    self.headerHeight = headerHeight
    self.footerHeight = footerHeight
    self.contentViewportRect = contentViewportRect
    self.horizontalContentWidth = horizontalContentWidth
    self.contentHeight = contentHeight
    self.gutterWidth = gutterWidth
    self.textInsets = textInsets
    self.codeFontSize = codeFontSize
    self.lineNumbers = lineNumbers
    self.diffLineTints = diffLineTints
    self.frame = frame
  }
}

/// Precomputed geometry for one cell inside a Markdown table.
public struct TableCellLayout: Sendable {
  public let frameRect: CGRect
  public let textOrigin: CGPoint
  public let textFrame: SendableCTFrame
  public let alignment: TableColumnAlignment
  public let inlineMathPlacements: [InlineMathPlacement]
  public let plainText: String

  public init(
    frameRect: CGRect,
    textOrigin: CGPoint,
    textFrame: SendableCTFrame,
    alignment: TableColumnAlignment,
    inlineMathPlacements: [InlineMathPlacement] = [],
    plainText: String = ""
  ) {
    self.frameRect = frameRect
    self.textOrigin = textOrigin
    self.textFrame = textFrame
    self.alignment = alignment
    self.inlineMathPlacements = inlineMathPlacements
    self.plainText = plainText
  }
}

/// Precomputed geometry for a `.table` block painted on a single CoreGraphics canvas
/// with utility header bar, optional >12-row collapse footer, and Markdown/TSV export payloads.
public struct TableLayoutData: Sendable {
  public let cardRect: CGRect
  public let columnWidths: [CGFloat]
  public let rowHeights: [CGFloat]
  public let rowOriginsY: [CGFloat]
  public let totalGridWidth: CGFloat
  public let totalGridHeight: CGFloat
  public let headerCells: [TableCellLayout]
  public let bodyRows: [[TableCellLayout]]
  public let columnCount: Int
  public let totalRowCount: Int
  public let displayedRowCount: Int
  public let isCollapsible: Bool
  public let isExpanded: Bool
  public let headerHeight: CGFloat
  public let footerHeight: CGFloat
  public let markdownText: String
  public let tsvText: String
  public let headerTitles: [String]

  public init(
    cardRect: CGRect,
    columnWidths: [CGFloat],
    rowHeights: [CGFloat],
    rowOriginsY: [CGFloat],
    totalGridWidth: CGFloat,
    totalGridHeight: CGFloat,
    headerCells: [TableCellLayout],
    bodyRows: [[TableCellLayout]],
    columnCount: Int = 0,
    totalRowCount: Int = 0,
    displayedRowCount: Int = 0,
    isCollapsible: Bool = false,
    isExpanded: Bool = false,
    headerHeight: CGFloat = 0,
    footerHeight: CGFloat = 0,
    markdownText: String = "",
    tsvText: String = "",
    headerTitles: [String] = []
  ) {
    self.cardRect = cardRect
    self.columnWidths = columnWidths
    self.rowHeights = rowHeights
    self.rowOriginsY = rowOriginsY
    self.totalGridWidth = totalGridWidth
    self.totalGridHeight = totalGridHeight
    self.headerCells = headerCells
    self.bodyRows = bodyRows
    self.columnCount = columnCount > 0 ? columnCount : columnWidths.count
    self.totalRowCount = totalRowCount > 0 ? totalRowCount : bodyRows.count
    self.displayedRowCount = displayedRowCount > 0 ? displayedRowCount : bodyRows.count
    self.isCollapsible = isCollapsible
    self.isExpanded = isExpanded
    self.headerHeight = headerHeight
    self.footerHeight = footerHeight
    self.markdownText = markdownText
    self.tsvText = tsvText
    self.headerTitles = headerTitles
  }
}

/// Precomputed geometry for a `.displayMath` block rendered with `SwaTex` (or raw fallback).
public struct DisplayMathLayoutData: Sendable {
  public let latex: String
  public let cardRect: CGRect
  public let contentViewportRect: CGRect
  public let horizontalContentWidth: CGFloat
  public let contentHeight: CGFloat
  public let math: RenderedMathLayout?
  public let fallbackFrame: SendableCTFrame?

  public init(
    latex: String,
    cardRect: CGRect,
    contentViewportRect: CGRect,
    horizontalContentWidth: CGFloat,
    contentHeight: CGFloat,
    math: RenderedMathLayout?,
    fallbackFrame: SendableCTFrame?
  ) {
    self.latex = latex
    self.cardRect = cardRect
    self.contentViewportRect = contentViewportRect
    self.horizontalContentWidth = horizontalContentWidth
    self.contentHeight = contentHeight
    self.math = math
    self.fallbackFrame = fallbackFrame
  }
}

/// Precomputed geometry for one step inside the locked reasoning & tool-call timeline.
public struct ActivityTimelineStepLayout: Sendable {
  public let stepID: String
  public let titleText: String
  public let subtitleText: String?
  public let statusText: String?
  public let icon: TranscriptActivityTimelinePayload.SummaryIconKind?
  public let iconRect: CGRect?
  public let isExpandable: Bool
  public let isExpanded: Bool
  public let isOrangeTinted: Bool
  public let isStreaming: Bool
  public let headerRect: CGRect
  public let titleOrigin: CGPoint
  public let titleFrame: SendableCTFrame
  public let statusIconRect: CGRect?
  public let statusOrigin: CGPoint?
  public let statusFrame: SendableCTFrame?
  public let chevronOrigin: CGPoint?
  public let copyButtonRect: CGRect?
  public let copyButtonOrigin: CGPoint?
  public let copyButtonFrame: SendableCTFrame?
  public let copyText: String?
  public let expandButtonRect: CGRect?
  public let expandTitle: String?
  public let expandText: String?
  public let nestedGuideBarRect: CGRect?
  public let detailOrigin: CGPoint?
  public let detailFrame: SendableCTFrame?
  public let detailLinkHitRects: [LinkHitRect]
  public let detailExpandHitRects: [CGRect]

  /// Embedded steps use the icon slot as a stable center, including during expansion.
  var nodeRect: CGRect? {
    guard let slot = iconRect else { return nil }
    let diameter: CGFloat = isStreaming || isOrangeTinted ? 8 : 6
    return slot.insetBy(dx: (slot.width - diameter) / 2, dy: (slot.height - diameter) / 2)
  }

  var nodeCenterRect: CGRect? {
    nodeRect?.insetBy(dx: 2.5, dy: 2.5)
  }

  var contentMaxY: CGFloat {
    if let detailOrigin, let detailFrame {
      return detailOrigin.y + detailFrame.size.height
    }
    return titleOrigin.y + titleFrame.size.height
  }

  public init(
    stepID: String,
    titleText: String = "",
    subtitleText: String? = nil,
    statusText: String? = nil,
    icon: TranscriptActivityTimelinePayload.SummaryIconKind?,
    iconRect: CGRect?,
    isExpandable: Bool,
    isExpanded: Bool,
    isOrangeTinted: Bool,
    isStreaming: Bool,
    headerRect: CGRect,
    titleOrigin: CGPoint,
    titleFrame: SendableCTFrame,
    statusIconRect: CGRect? = nil,
    statusOrigin: CGPoint? = nil,
    statusFrame: SendableCTFrame? = nil,
    chevronOrigin: CGPoint? = nil,
    copyButtonRect: CGRect? = nil,
    copyButtonOrigin: CGPoint? = nil,
    copyButtonFrame: SendableCTFrame? = nil,
    copyText: String? = nil,
    expandButtonRect: CGRect? = nil,
    expandTitle: String? = nil,
    expandText: String? = nil,
    nestedGuideBarRect: CGRect? = nil,
    detailOrigin: CGPoint? = nil,
    detailFrame: SendableCTFrame? = nil,
    detailLinkHitRects: [LinkHitRect] = [],
    detailExpandHitRects: [CGRect] = []
  ) {
    self.stepID = stepID
    self.titleText = titleText
    self.subtitleText = subtitleText
    self.statusText = statusText
    self.icon = icon
    self.iconRect = iconRect
    self.isExpandable = isExpandable
    self.isExpanded = isExpanded
    self.isOrangeTinted = isOrangeTinted
    self.isStreaming = isStreaming
    self.headerRect = headerRect
    self.titleOrigin = titleOrigin
    self.titleFrame = titleFrame
    self.statusIconRect = statusIconRect
    self.statusOrigin = statusOrigin
    self.statusFrame = statusFrame
    self.chevronOrigin = chevronOrigin
    self.copyButtonRect = copyButtonRect
    self.copyButtonOrigin = copyButtonOrigin
    self.copyButtonFrame = copyButtonFrame
    self.copyText = copyText
    self.expandButtonRect = expandButtonRect
    self.expandTitle = expandTitle
    self.expandText = expandText
    self.nestedGuideBarRect = nestedGuideBarRect
    self.detailOrigin = detailOrigin
    self.detailFrame = detailFrame
    self.detailLinkHitRects = detailLinkHitRects
    self.detailExpandHitRects = detailExpandHitRects
  }
}

/// Precomputed geometry for an inline fold toggle row collapsing long runs of earlier steps.
public struct ActivityTimelineFoldRowLayout: Sendable {
  public let hiddenCount: Int
  public let labelText: String
  public let headerRect: CGRect
  public let markerRect: CGRect
  public let labelOrigin: CGPoint
  public let labelFrame: SendableCTFrame

  public init(
    hiddenCount: Int,
    labelText: String,
    headerRect: CGRect,
    markerRect: CGRect,
    labelOrigin: CGPoint,
    labelFrame: SendableCTFrame
  ) {
    self.hiddenCount = hiddenCount
    self.labelText = labelText
    self.headerRect = headerRect
    self.markerRect = markerRect
    self.labelOrigin = labelOrigin
    self.labelFrame = labelFrame
  }
}

/// Precomputed geometry for the reasoning, tool-call, and web-search activity timeline
/// (`docs/reasoning-timeline-design.md`).
public struct ActivityTimelineLayoutData: Sendable {
  public let usesSummaryWrapper: Bool
  public let isWrapperExpanded: Bool
  public let isStreaming: Bool
  public let isOrangeTinted: Bool
  public let primaryIcon: TranscriptActivityTimelinePayload.SummaryIconKind
  public let summaryText: String?
  public let failureNote: String?
  public let headerRect: CGRect?
  public let iconRect: CGRect?
  public let titleOrigin: CGPoint?
  public let titleFrame: SendableCTFrame?
  public let failureIconRect: CGRect?
  public let failureOrigin: CGPoint?
  public let failureFrame: SendableCTFrame?
  public let chevronOrigin: CGPoint?
  public let outerGuideBarRect: CGRect?
  public let steps: [ActivityTimelineStepLayout]
  public let foldRows: [ActivityTimelineFoldRowLayout]

  public var hiddenStepCount: Int {
    foldRows.reduce(0) { $0 + $1.hiddenCount }
  }

  var headerIconRect: CGRect? {
    usesSummaryWrapper ? iconRect : steps.first?.iconRect
  }

  /// Separate segments leave transparent gaps even on nonuniform message backgrounds.
  var connectingSegments: [CGRect] {
    guard let line = outerGuideBarRect else { return [] }
    if !usesSummaryWrapper {
      return line.height > 0 ? [line] : []
    }
    var gaps: [CGRect] = steps.compactMap(\.nodeRect)
    gaps.append(contentsOf: foldRows.map(\.markerRect))
    gaps.sort { $0.minY < $1.minY }

    var top = line.minY
    var segments: [CGRect] = []
    for gap in gaps {
      let bottom = gap.minY - 2
      if bottom > top {
        segments.append(CGRect(x: line.minX, y: top, width: line.width, height: bottom - top))
      }
      top = max(top, gap.maxY + 2)
    }
    if line.maxY > top {
      segments.append(CGRect(x: line.minX, y: top, width: line.width, height: line.maxY - top))
    }
    return segments
  }

  func headerTint(_ theme: TranscriptTheme) -> RGBA {
    if isOrangeTinted { return CoreTextLayouter.timelineOrangeRGBA(isDark: theme.isDark) }
    return isWrapperExpanded ? theme.textPrimaryRGBA : theme.textSecondaryRGBA
  }

  public init(
    usesSummaryWrapper: Bool,
    isWrapperExpanded: Bool,
    isStreaming: Bool,
    isOrangeTinted: Bool,
    primaryIcon: TranscriptActivityTimelinePayload.SummaryIconKind,
    summaryText: String? = nil,
    failureNote: String? = nil,
    headerRect: CGRect? = nil,
    iconRect: CGRect? = nil,
    titleOrigin: CGPoint? = nil,
    titleFrame: SendableCTFrame? = nil,
    failureIconRect: CGRect? = nil,
    failureOrigin: CGPoint? = nil,
    failureFrame: SendableCTFrame? = nil,
    chevronOrigin: CGPoint? = nil,
    outerGuideBarRect: CGRect? = nil,
    steps: [ActivityTimelineStepLayout] = [],
    foldRows: [ActivityTimelineFoldRowLayout] = []
  ) {
    self.usesSummaryWrapper = usesSummaryWrapper
    self.isWrapperExpanded = isWrapperExpanded
    self.isStreaming = isStreaming
    self.isOrangeTinted = isOrangeTinted
    self.primaryIcon = primaryIcon
    self.summaryText = summaryText
    self.failureNote = failureNote
    self.headerRect = headerRect
    self.iconRect = iconRect
    self.titleOrigin = titleOrigin
    self.titleFrame = titleFrame
    self.failureIconRect = failureIconRect
    self.failureOrigin = failureOrigin
    self.failureFrame = failureFrame
    self.chevronOrigin = chevronOrigin
    self.outerGuideBarRect = outerGuideBarRect
    self.steps = steps
    self.foldRows = foldRows
  }
}

/// Precomputed geometry for the recycled message action footer bar.
public struct MessageActionsLayoutData: Sendable {
  public let payload: TranscriptMessageActionPayload
  public let barRect: CGRect

  public init(payload: TranscriptMessageActionPayload, barRect: CGRect) {
    self.payload = payload
    self.barRect = barRect
  }
}

/// Precomputed geometry for a `.messageError` / `.statusNotice` block (red left-bar failure
/// notice with optional context subtitle, neutral Stopped capsule, orange Interrupted capsule,
/// or live Thinking… streaming placeholder).
public struct ErrorBannerLayoutData: Sendable {
  public let kind: TranscriptStatusBannerKind
  public let text: String
  public let context: String?
  public let barRect: CGRect
  public let capsuleRect: CGRect?
  public let iconRect: CGRect?
  public let textOrigin: CGPoint
  public let frame: SendableCTFrame
  public let contextOrigin: CGPoint?
  public let contextFrame: SendableCTFrame?

  public init(
    kind: TranscriptStatusBannerKind = .failed,
    text: String = "",
    context: String? = nil,
    barRect: CGRect,
    capsuleRect: CGRect? = nil,
    iconRect: CGRect? = nil,
    textOrigin: CGPoint,
    frame: SendableCTFrame,
    contextOrigin: CGPoint? = nil,
    contextFrame: SendableCTFrame? = nil
  ) {
    self.kind = kind
    self.text = text
    self.context = context
    self.barRect = barRect
    self.capsuleRect = capsuleRect
    self.iconRect = iconRect
    self.textOrigin = textOrigin
    self.frame = frame
    self.contextOrigin = contextOrigin
    self.contextFrame = contextFrame
  }
}

/// Precomputed geometry for a `.mermaidDiagram` block with cached aspect ratio, optional
/// off-main rendered `CGImage`, and source/streaming fallback frame.
public struct MermaidDiagramLayoutData: Sendable {
  public let source: String
  public let cardRect: CGRect
  public let headerHeight: CGFloat
  public let contentRect: CGRect
  public let renderedImage: RenderedDiagramImage?
  public let isShowingSource: Bool
  public let isStreaming: Bool
  public let fallbackOrigin: CGPoint?
  public let fallbackFrame: SendableCTFrame?

  public init(
    source: String,
    cardRect: CGRect,
    headerHeight: CGFloat,
    contentRect: CGRect,
    renderedImage: RenderedDiagramImage?,
    isShowingSource: Bool,
    isStreaming: Bool,
    fallbackOrigin: CGPoint?,
    fallbackFrame: SendableCTFrame?
  ) {
    self.source = source
    self.cardRect = cardRect
    self.headerHeight = headerHeight
    self.contentRect = contentRect
    self.renderedImage = renderedImage
    self.isShowingSource = isShowingSource
    self.isStreaming = isStreaming
    self.fallbackOrigin = fallbackOrigin
    self.fallbackFrame = fallbackFrame
  }
}

/// Precomputed geometry for an `.inlineImage` block (remote URL or `data:image/` URI)
/// with deterministic aspect-ratio reservation, optional off-main decoded `CGImage`, and
/// graceful unavailable/loading fallback.
public struct InlineImageLayoutData: Sendable {
  public let urlString: String
  public let altText: String?
  public let cardRect: CGRect
  public let renderedImage: RenderedImageAsset?
  public let aspectRatio: CGFloat
  public let isFailed: Bool
  public let fallbackOrigin: CGPoint?
  public let fallbackFrame: SendableCTFrame?

  public init(
    urlString: String,
    altText: String?,
    cardRect: CGRect,
    renderedImage: RenderedImageAsset?,
    aspectRatio: CGFloat,
    isFailed: Bool,
    fallbackOrigin: CGPoint? = nil,
    fallbackFrame: SendableCTFrame? = nil
  ) {
    self.urlString = urlString
    self.altText = altText
    self.cardRect = cardRect
    self.renderedImage = renderedImage
    self.aspectRatio = aspectRatio
    self.isFailed = isFailed
    self.fallbackOrigin = fallbackOrigin
    self.fallbackFrame = fallbackFrame
  }
}

/// Precomputed geometry for a single tile inside a horizontal `.attachmentStrip`.
public struct AttachmentTileLayout: Sendable {
  public let item: TranscriptAttachmentItem
  public let frame: CGRect
  public let thumbnail: RenderedImageAsset?
  public let titleOrigin: CGPoint?
  public let titleFrame: SendableCTFrame?
  public let subtitleOrigin: CGPoint?
  public let subtitleFrame: SendableCTFrame?

  public init(
    item: TranscriptAttachmentItem,
    frame: CGRect,
    thumbnail: RenderedImageAsset? = nil,
    titleOrigin: CGPoint? = nil,
    titleFrame: SendableCTFrame? = nil,
    subtitleOrigin: CGPoint? = nil,
    subtitleFrame: SendableCTFrame? = nil
  ) {
    self.item = item
    self.frame = frame
    self.thumbnail = thumbnail
    self.titleOrigin = titleOrigin
    self.titleFrame = titleFrame
    self.subtitleOrigin = subtitleOrigin
    self.subtitleFrame = subtitleFrame
  }
}

/// Precomputed geometry for a horizontal `.attachmentStrip` block (right-aligned for user
/// messages, left-aligned for assistant messages).
public struct AttachmentStripLayoutData: Sendable {
  public let isUserMessage: Bool
  public let stripRect: CGRect
  public let contentWidth: CGFloat
  public let contentHeight: CGFloat
  public let tiles: [AttachmentTileLayout]

  public init(
    isUserMessage: Bool,
    stripRect: CGRect,
    contentWidth: CGFloat,
    contentHeight: CGFloat,
    tiles: [AttachmentTileLayout]
  ) {
    self.isUserMessage = isUserMessage
    self.stripRect = stripRect
    self.contentWidth = contentWidth
    self.contentHeight = contentHeight
    self.tiles = tiles
  }
}

/// Precomputed frame container for a hosted SwiftUI interactive card block (such as
/// interactive MCP tool-approval or elicitation forms).
public struct InteractiveCardLayoutData: Sendable {
  public let cardID: String
  public let cardRect: CGRect
  public let revision: UInt64

  public init(cardID: String, cardRect: CGRect, revision: UInt64) {
    self.cardID = cardID
    self.cardRect = cardRect
    self.revision = revision
  }
}

/// Block-kind-specific precomputed layout payload.
public enum BlockLayoutPayload: Sendable {
  case prose(ProseLayoutData)
  case callout(CalloutLayoutData)
  case details(DetailsLayoutData)
  case footnotes(FootnotesLayoutData)
  case userBubble(UserBubbleLayoutData)
  case activityTimeline(ActivityTimelineLayoutData)
  case codeBlock(CodeBlockLayoutData)
  case mermaidDiagram(MermaidDiagramLayoutData)
  case table(TableLayoutData)
  case displayMath(DisplayMathLayoutData)
  case inlineImage(InlineImageLayoutData)
  case attachmentStrip(AttachmentStripLayoutData)
  case interactiveCard(InteractiveCardLayoutData)
  case messageError(ErrorBannerLayoutData)
  case messageActions(MessageActionsLayoutData)
}

/// Pure immutable `Sendable` layout result cached by `TranscriptLayoutEngine` and consumed
/// directly by UIKit and AppKit cells during scrolling with zero main-thread re-measurement.
public struct BlockLayoutSnapshot: Sendable {
  public let key: LayoutKey
  public let totalHeight: CGFloat
  public let contentInsets: TranscriptEdgeInsets
  public let containerWidth: CGFloat
  public let payload: BlockLayoutPayload

  public init(
    key: LayoutKey,
    totalHeight: CGFloat,
    contentInsets: TranscriptEdgeInsets,
    containerWidth: CGFloat,
    payload: BlockLayoutPayload
  ) {
    self.key = key
    self.totalHeight = totalHeight
    self.contentInsets = contentInsets
    self.containerWidth = containerWidth
    self.payload = payload
  }
}
