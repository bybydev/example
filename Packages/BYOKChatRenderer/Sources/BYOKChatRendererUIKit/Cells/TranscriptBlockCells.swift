#if canImport(UIKit)
import BYOKChatRendererCore
import QuartzCore
import SwiftUI
import UIKit
import WebKit

private extension RGBA {
  var uiColor: UIColor {
    UIColor(red: r, green: g, blue: b, alpha: a)
  }
}

/// Shared state contract on every UIKit transcript cell so `TranscriptCollectionViewController`
/// can verify in O(1) inside `willDisplay` and `applyMeasuredSnapshots` that the cell holds
/// the current `LayoutKey` and that its subview/canvas geometry matches `bounds`.
@MainActor
protocol TranscriptBlockCellState: AnyObject {
  var configuredLayoutKey: LayoutKey? { get set }
  func ensureLayoutMatchesBounds()
}

/// Optional search-highlight update hook on searchable UIKit transcript cells so updating
/// in-conversation find matches redraws visible cells in O(visible) with zero layout work.
@MainActor
protocol TranscriptSearchHighlightableCell: AnyObject {
  func applySearchContext(_ context: TranscriptBlockSearchContext)
}

/// Base canvas view for CoreText/CoreGraphics cells that uses `.redraw` so UIKit always
/// invalidates the backing store on size changes, pins `contentsGravity` to `.topLeft`
/// (preventing `.scaleToFill` stretching on transitional frames), and explicitly triggers
/// `setNeedsDisplay()` whenever `frame.size` or `bounds.size` changes during cell reuse,
/// Tier 1/2 height arrival, expand/collapse, or rotation.
@MainActor
class CrispCanvasView: UIView {
  override init(frame: CGRect) {
    super.init(frame: frame)
    contentMode = .redraw
    layer.contentsGravity = .topLeft
    layer.needsDisplayOnBoundsChange = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var frame: CGRect {
    didSet {
      if abs(oldValue.size.width - frame.size.width) > 0.1
        || abs(oldValue.size.height - frame.size.height) > 0.1
      {
        setNeedsDisplay()
      }
    }
  }

  override var bounds: CGRect {
    didSet {
      if abs(oldValue.size.width - bounds.size.width) > 0.1
        || abs(oldValue.size.height - bounds.size.height) > 0.1
      {
        setNeedsDisplay()
      }
    }
  }
}

extension Notification.Name {
  static let byokIOSTranscriptSelectionDidBegin = Notification.Name(
    "BYOKIOSTranscriptSelectionDidBegin"
  )
}

private final class CoreTextPosition: UITextPosition {
  let utf16Offset: Int

  init(utf16Offset: Int) {
    self.utf16Offset = utf16Offset
    super.init()
  }
}

private final class CoreTextRange: UITextRange {
  let nsRange: NSRange
  private let startPos: CoreTextPosition
  private let endPos: CoreTextPosition

  init(nsRange: NSRange) {
    let safeLoc = max(0, nsRange.location)
    let safeLen = max(0, nsRange.length)
    self.nsRange = NSRange(location: safeLoc, length: safeLen)
    self.startPos = CoreTextPosition(utf16Offset: safeLoc)
    self.endPos = CoreTextPosition(utf16Offset: safeLoc + safeLen)
    super.init()
  }

  override var start: UITextPosition { startPos }
  override var end: UITextPosition { endPos }
  override var isEmpty: Bool { nsRange.length == 0 }
}

private final class CoreTextSelectionRect: UITextSelectionRect {
  private let _rect: CGRect
  private let _writingDirection: NSWritingDirection
  private let _containsStart: Bool
  private let _containsEnd: Bool

  init(
    rect: CGRect,
    writingDirection: NSWritingDirection,
    containsStart: Bool,
    containsEnd: Bool
  ) {
    self._rect = rect
    self._writingDirection = writingDirection
    self._containsStart = containsStart
    self._containsEnd = containsEnd
    super.init()
  }

  override var rect: CGRect { _rect }
  override var writingDirection: NSWritingDirection { _writingDirection }
  override var containsStart: Bool { _containsStart }
  override var containsEnd: Bool { _containsEnd }
  override var isVertical: Bool { false }
}

/// Base CoreText canvas supporting true in-place native iOS text selection via
/// `UITextInput` + `UITextInteraction(for: .nonEditable)`.
///
/// The rendered CoreText stays completely untouched (zero font/style/layout change),
/// while UIKit draws native selection highlights, draggable start/end grabbers,
/// the magnifying loupe, and the Copy / Look Up / Translate / Share edit menu directly
/// against `SendableCTFrame` geometry.
@MainActor
class CoreTextSelectableCanvasView: CrispCanvasView, UITextInput, UITextInteractionDelegate {
  private static let emptyInputView = UIView(frame: .zero)

  private var selectableFrame: SendableCTFrame?
  private var selectablePlainText: String = ""
  private var selectableTextOrigin: CGPoint = .zero
  private var selectableHasRTL: Bool = false
  private var selectableHitTestRect: CGRect?
  private var selectedUTF16Range: NSRange?

  private lazy var textInteraction: UITextInteraction = {
    let interaction = UITextInteraction(for: .nonEditable)
    interaction.textInput = self
    interaction.delegate = self
    return interaction
  }()

  private lazy var editMenuInteraction = UIEditMenuInteraction(delegate: nil)

  /// Set `false` on cells where direct long-press is owned by `UIContextMenuInteraction`
  /// (e.g. `UserBubbleBlockCell`), activating selection via `beginSelection(at:)` instead.
  var allowsDirectLongPressSelection: Bool = true

  var hasSelectableText: Bool {
    selectableFrame != nil && !selectablePlainText.isEmpty
  }

  var hasActiveSelection: Bool {
    if let range = selectedUTF16Range {
      return range.length > 0
    }
    return false
  }

  private var utf16Length: Int {
    (selectablePlainText as NSString).length
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = true
    inputAssistantItem.leadingBarButtonGroups = []
    inputAssistantItem.trailingBarButtonGroups = []
    addInteraction(textInteraction)
    addInteraction(editMenuInteraction)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokIOSTranscriptSelectionDidBegin,
      object: nil
    )
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  func updateSelectableContent(
    frame: SendableCTFrame?,
    plainText: String,
    textOrigin: CGPoint,
    accentColor: UIColor,
    hasRTLText: Bool = false,
    hitTestRect: CGRect? = nil
  ) {
    tintColor = accentColor
    let contentChanged = plainText != selectablePlainText || frame == nil
    selectableFrame = frame
    selectablePlainText = plainText
    selectableTextOrigin = textOrigin
    selectableHasRTL = hasRTLText
    selectableHitTestRect = hitTestRect
    if contentChanged && hasActiveSelection {
      clearSelection()
    }
  }

  func beginSelection(at point: CGPoint, presentMenu: Bool = true) {
    guard let frame = selectableFrame, !selectablePlainText.isEmpty else { return }
    let charIdx = CoreTextSelectionGeometry.characterIndex(
      at: point,
      in: frame,
      textOrigin: selectableTextOrigin
    ) ?? 0
    let wordRange = CoreTextSelectionGeometry.wordRange(at: charIdx, in: selectablePlainText)
    guard wordRange.length > 0 else { return }

    NotificationCenter.default.post(name: .byokIOSTranscriptSelectionDidBegin, object: self)
    _ = becomeFirstResponder()
    inputDelegate?.selectionWillChange(self)
    selectedUTF16Range = wordRange
    inputDelegate?.selectionDidChange(self)

    if presentMenu {
      let rects = CoreTextSelectionGeometry.selectionRects(
        for: wordRange,
        in: frame,
        textOrigin: selectableTextOrigin
      )
      let anchorRect = rects.first ?? CGRect(origin: point, size: CGSize(width: 2, height: 18))
      let sourcePoint = CGPoint(x: anchorRect.midX, y: anchorRect.minY)
      editMenuInteraction.presentEditMenu(
        with: UIEditMenuConfiguration(identifier: nil, sourcePoint: sourcePoint)
      )
    }
  }

  func clearSelection() {
    guard selectedUTF16Range != nil || isFirstResponder else { return }
    editMenuInteraction.dismissMenu()
    if selectedUTF16Range != nil {
      inputDelegate?.selectionWillChange(self)
      selectedUTF16Range = nil
      inputDelegate?.selectionDidChange(self)
    }
    if isFirstResponder {
      resignFirstResponder()
    }
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    if let sender = notification.object as AnyObject?, sender === self {
      return
    }
    clearSelection()
  }

  // MARK: - UIResponder & Edit Actions

  override var canBecomeFirstResponder: Bool {
    hasSelectableText
  }

  /// Returning an empty `inputView` prevents the software keyboard from appearing when
  /// this non-editable `UITextInput` becomes first responder for text selection.
  override var inputView: UIView? {
    Self.emptyInputView
  }

  override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
    switch action {
    case #selector(UIResponderStandardEditActions.copy(_:)):
      return hasActiveSelection
    case #selector(UIResponderStandardEditActions.selectAll(_:)):
      return hasSelectableText
    case #selector(UIResponderStandardEditActions.cut(_:)),
      #selector(UIResponderStandardEditActions.paste(_:)),
      #selector(UIResponderStandardEditActions.delete(_:)),
      #selector(UIResponderStandardEditActions.select(_:)),
      #selector(UIResponderStandardEditActions.pasteAndMatchStyle(_:)),
      #selector(UIResponderStandardEditActions.pasteAndGo(_:)),
      #selector(UIResponderStandardEditActions.pasteAndSearch(_:)):
      return false
    default:
      return hasActiveSelection && super.canPerformAction(action, withSender: sender)
    }
  }

  override func copy(_ sender: Any?) {
    guard let range = selectedUTF16Range, range.length > 0 else { return }
    let copied = CoreTextSelectionGeometry.substring(in: range, of: selectablePlainText)
    guard !copied.isEmpty else { return }
    UIPasteboard.general.string = copied
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
  }

  override func selectAll(_ sender: Any?) {
    let total = utf16Length
    guard total > 0 else { return }
    NotificationCenter.default.post(name: .byokIOSTranscriptSelectionDidBegin, object: self)
    if !isFirstResponder {
      _ = becomeFirstResponder()
    }
    inputDelegate?.selectionWillChange(self)
    selectedUTF16Range = NSRange(location: 0, length: total)
    inputDelegate?.selectionDidChange(self)
  }

  // MARK: - UITextInteractionDelegate

  func interactionShouldBegin(_ interaction: UITextInteraction, at point: CGPoint) -> Bool {
    guard hasSelectableText else { return false }
    if !allowsDirectLongPressSelection && !hasActiveSelection {
      return false
    }
    if let hitRect = selectableHitTestRect, !hitRect.insetBy(dx: -6, dy: -6).contains(point) {
      return false
    }
    return true
  }

  func interactionWillBegin(_ interaction: UITextInteraction) {
    NotificationCenter.default.post(name: .byokIOSTranscriptSelectionDidBegin, object: self)
  }

  func interactionDidEnd(_ interaction: UITextInteraction) {}

  // MARK: - UIKeyInput (non-editable)

  var hasText: Bool {
    !selectablePlainText.isEmpty
  }

  func insertText(_ text: String) {}

  func deleteBackward() {}

  // MARK: - UITextInput

  weak var inputDelegate: (any UITextInputDelegate)?

  lazy var tokenizer: any UITextInputTokenizer = UITextInputStringTokenizer(textInput: self)

  var textInputView: UIView { self }

  var selectedTextRange: UITextRange? {
    get {
      guard let range = selectedUTF16Range else { return nil }
      return CoreTextRange(nsRange: range)
    }
    set {
      let wasActive = hasActiveSelection
      guard let coreRange = newValue as? CoreTextRange else {
        selectedUTF16Range = nil
        return
      }
      let clamped = clampedNSRange(coreRange.nsRange)
      if clamped.length > 0 {
        let snapped = CoreTextSelectionGeometry.snapToComposedCharacterBoundaries(
          clamped,
          in: selectablePlainText
        )
        selectedUTF16Range = snapped
        if !wasActive {
          NotificationCenter.default.post(name: .byokIOSTranscriptSelectionDidBegin, object: self)
        }
      } else {
        selectedUTF16Range = nil
      }
    }
  }

  var markedTextRange: UITextRange? { nil }

  var markedTextStyle: [NSAttributedString.Key: Any]? {
    get { nil }
    set {}
  }

  func setMarkedText(_ markedText: String?, selectedRange: NSRange) {}

  func unmarkText() {}

  var beginningOfDocument: UITextPosition {
    CoreTextPosition(utf16Offset: 0)
  }

  var endOfDocument: UITextPosition {
    CoreTextPosition(utf16Offset: utf16Length)
  }

  func text(in range: UITextRange) -> String? {
    guard let coreRange = range as? CoreTextRange else { return nil }
    let clamped = clampedNSRange(coreRange.nsRange)
    guard clamped.length > 0 else { return "" }
    // Keep exact 1:1 UTF-16 length with `selectablePlainText` for `UITextInputStringTokenizer`
    // by mapping `\u{FFFC}` inline-attachment placeholders to a single space.
    return (selectablePlainText as NSString)
      .substring(with: clamped)
      .replacingOccurrences(of: "\u{FFFC}", with: " ")
  }

  func replace(_ range: UITextRange, withText text: String) {}

  func textRange(from fromPosition: UITextPosition, to toPosition: UITextPosition) -> UITextRange? {
    guard let from = fromPosition as? CoreTextPosition,
      let to = toPosition as? CoreTextPosition
    else { return nil }
    let lo = clampOffset(min(from.utf16Offset, to.utf16Offset))
    let hi = clampOffset(max(from.utf16Offset, to.utf16Offset))
    return CoreTextRange(nsRange: NSRange(location: lo, length: hi - lo))
  }

  func position(from position: UITextPosition, offset: Int) -> UITextPosition? {
    guard let pos = position as? CoreTextPosition else { return nil }
    let target = pos.utf16Offset + offset
    guard target >= 0, target <= utf16Length else { return nil }
    return CoreTextPosition(utf16Offset: target)
  }

  func position(
    from position: UITextPosition,
    in direction: UITextLayoutDirection,
    offset: Int
  ) -> UITextPosition? {
    guard let pos = position as? CoreTextPosition else { return nil }
    switch direction {
    case .left:
      return self.position(from: pos, offset: -offset)
    case .right:
      return self.position(from: pos, offset: offset)
    case .up, .down:
      guard let frame = selectableFrame else { return nil }
      let rect = CoreTextSelectionGeometry.caretRect(
        at: pos.utf16Offset,
        in: frame,
        textOrigin: selectableTextOrigin
      )
      let deltaY = (direction == .up ? -1 : 1) * CGFloat(offset) * max(rect.height, 16)
      let probePoint = CGPoint(x: rect.midX, y: rect.midY + deltaY)
      guard let targetIndex = CoreTextSelectionGeometry.characterIndex(
        at: probePoint,
        in: frame,
        textOrigin: selectableTextOrigin
      ) else { return nil }
      return CoreTextPosition(utf16Offset: clampOffset(targetIndex))
    @unknown default:
      return nil
    }
  }

  func compare(_ position: UITextPosition, to other: UITextPosition) -> ComparisonResult {
    guard let lhs = position as? CoreTextPosition,
      let rhs = other as? CoreTextPosition
    else { return .orderedSame }
    if lhs.utf16Offset < rhs.utf16Offset { return .orderedAscending }
    if lhs.utf16Offset > rhs.utf16Offset { return .orderedDescending }
    return .orderedSame
  }

  func offset(from: UITextPosition, to toPosition: UITextPosition) -> Int {
    guard let lhs = from as? CoreTextPosition,
      let rhs = toPosition as? CoreTextPosition
    else { return 0 }
    return rhs.utf16Offset - lhs.utf16Offset
  }

  func position(within range: UITextRange, farthestIn direction: UITextLayoutDirection) -> UITextPosition? {
    guard let coreRange = range as? CoreTextRange else { return nil }
    switch direction {
    case .left, .up:
      return coreRange.start
    case .right, .down:
      return coreRange.end
    @unknown default:
      return coreRange.start
    }
  }

  func characterRange(
    byExtending position: UITextPosition,
    in direction: UITextLayoutDirection
  ) -> UITextRange? {
    guard let pos = position as? CoreTextPosition else { return nil }
    let offset = clampOffset(pos.utf16Offset)
    switch direction {
    case .left, .up:
      return CoreTextRange(nsRange: NSRange(location: 0, length: offset))
    case .right, .down:
      return CoreTextRange(nsRange: NSRange(location: offset, length: utf16Length - offset))
    @unknown default:
      return CoreTextRange(nsRange: NSRange(location: offset, length: 0))
    }
  }

  func baseWritingDirection(
    for position: UITextPosition,
    in direction: UITextStorageDirection
  ) -> NSWritingDirection {
    selectableHasRTL ? .rightToLeft : .leftToRight
  }

  func setBaseWritingDirection(_ writingDirection: NSWritingDirection, for range: UITextRange) {}

  func firstRect(for range: UITextRange) -> CGRect {
    guard let frame = selectableFrame, let coreRange = range as? CoreTextRange else { return .zero }
    let clamped = clampedNSRange(coreRange.nsRange)
    if clamped.length > 0 {
      let rects = CoreTextSelectionGeometry.selectionRects(
        for: clamped,
        in: frame,
        textOrigin: selectableTextOrigin
      )
      if let first = rects.first {
        return first
      }
    }
    return CoreTextSelectionGeometry.caretRect(
      at: clamped.location,
      in: frame,
      textOrigin: selectableTextOrigin
    )
  }

  func caretRect(for position: UITextPosition) -> CGRect {
    guard let frame = selectableFrame, let pos = position as? CoreTextPosition else { return .zero }
    return CoreTextSelectionGeometry.caretRect(
      at: clampOffset(pos.utf16Offset),
      in: frame,
      textOrigin: selectableTextOrigin
    )
  }

  func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
    guard let frame = selectableFrame, let coreRange = range as? CoreTextRange else { return [] }
    let clamped = clampedNSRange(coreRange.nsRange)
    guard clamped.length > 0 else { return [] }
    let rects = CoreTextSelectionGeometry.selectionRects(
      for: clamped,
      in: frame,
      textOrigin: selectableTextOrigin
    )
    let writingDir: NSWritingDirection = selectableHasRTL ? .rightToLeft : .leftToRight
    return rects.enumerated().map { idx, rect in
      CoreTextSelectionRect(
        rect: rect,
        writingDirection: writingDir,
        containsStart: idx == 0,
        containsEnd: idx == rects.count - 1
      )
    }
  }

  func closestPosition(to point: CGPoint) -> UITextPosition? {
    guard let frame = selectableFrame else { return nil }
    let idx = CoreTextSelectionGeometry.characterIndex(
      at: point,
      in: frame,
      textOrigin: selectableTextOrigin
    ) ?? 0
    return CoreTextPosition(utf16Offset: clampOffset(idx))
  }

  func closestPosition(to point: CGPoint, within range: UITextRange) -> UITextPosition? {
    guard let frame = selectableFrame, let coreRange = range as? CoreTextRange else { return nil }
    let idx = CoreTextSelectionGeometry.characterIndex(
      at: point,
      in: frame,
      textOrigin: selectableTextOrigin
    ) ?? coreRange.nsRange.location
    let lo = clampOffset(coreRange.nsRange.location)
    let hi = clampOffset(coreRange.nsRange.location + coreRange.nsRange.length)
    return CoreTextPosition(utf16Offset: min(max(idx, lo), hi))
  }

  func characterRange(at point: CGPoint) -> UITextRange? {
    guard let frame = selectableFrame, utf16Length > 0 else { return nil }
    let idx = CoreTextSelectionGeometry.characterIndex(
      at: point,
      in: frame,
      textOrigin: selectableTextOrigin
    ) ?? 0
    let safeIdx = min(max(idx, 0), utf16Length - 1)
    let composed = (selectablePlainText as NSString).rangeOfComposedCharacterSequence(at: safeIdx)
    return CoreTextRange(nsRange: composed)
  }

  private func clampOffset(_ offset: Int) -> Int {
    min(max(offset, 0), utf16Length)
  }

  private func clampedNSRange(_ range: NSRange) -> NSRange {
    let total = utf16Length
    let lo = min(max(range.location, 0), total)
    let hi = min(max(range.location + range.length, lo), total)
    return NSRange(location: lo, length: hi - lo)
  }
}

// MARK: - Prose Cell

@MainActor
final class ProseBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell {
  static let reuseIdentifier = "BYOKProseBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = ProseCanvasView()
  private var theme: TranscriptTheme = .defaultLight
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.clearSelection()
    canvasView.update(data: nil, theme: .defaultLight)
    onOpenURL = nil
    onSelectFootnote = nil
    accessibilityLabel = nil
  }

  func configure(
    data: ProseLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.theme = theme
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    let cleanText = data?.plainText.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    isAccessibilityElement = !(cleanText?.isEmpty ?? true)
    accessibilityLabel = cleanText
    accessibilityTraits = (data?.isHeadingOnly == true) ? [.header] : [.staticText]
    if let data, let onOpenURL {
      var seenURLs: Set<String> = []
      var actions: [UIAccessibilityCustomAction] = []
      for hit in data.linkHitRects where seenURLs.insert(hit.urlString).inserted {
        if let url = URL(string: hit.urlString) {
          let label = url.host ?? hit.urlString
          actions.append(
            UIAccessibilityCustomAction(name: "Open link \(label)") { _ in
              onOpenURL(url)
              return true
            }
          )
        }
      }
      for chip in data.inlineCitationChips where seenURLs.insert(chip.urlString).inserted {
        if let url = URL(string: chip.urlString) {
          actions.append(
            UIAccessibilityCustomAction(name: "Open citation \(chip.index)") { _ in
              onOpenURL(url)
              return true
            }
          )
        }
      }
      accessibilityCustomActions = actions.isEmpty ? nil : actions
    } else {
      accessibilityCustomActions = nil
    }
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    if canvasView.hasActiveSelection {
      canvasView.clearSelection()
      return
    }
    guard recognizer.state == .ended,
      let data = canvasView.data
    else { return }
    let point = recognizer.location(in: canvasView)
    for chip in data.inlineCitationChips where chip.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in data.footnoteHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      onSelectFootnote?(hit.identifier)
      return
    }
    for hit in data.linkHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
  }
}

@MainActor
private final class ProseCanvasView: CoreTextSelectableCanvasView {
  private(set) var data: ProseLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: ProseLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    updateSelectableContent(
      frame: data?.frame,
      plainText: data?.plainText ?? "",
      textOrigin: data?.textOrigin ?? .zero,
      accentColor: theme.accentRGBA.uiColor,
      hasRTLText: data?.hasRTLText ?? false
    )
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let data, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.highlightRects(
      for: searchContext,
      in: data.frame,
      plainText: data.plainText,
      textOrigin: data.textOrigin
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawProse(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      findHighlights: cachedFindHighlights
    )
  }
}

// MARK: - GFM Callout Cell

@MainActor
final class CalloutBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell {
  static let reuseIdentifier = "BYOKCalloutBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = CalloutCanvasView()
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.update(data: nil, theme: .defaultLight)
    onOpenURL = nil
    onSelectFootnote = nil
    accessibilityLabel = nil
    accessibilityCustomActions = nil
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  func configure(
    data: CalloutLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    if let data {
      let bodyText = data.body?.plainText
        .replacingOccurrences(of: "\u{FFFC}", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      isAccessibilityElement = true
      accessibilityLabel = bodyText.isEmpty
        ? data.kind.displayTitle
        : "\(data.kind.displayTitle): \(bodyText)"
      accessibilityTraits = [.staticText]
      if let body = data.body, let onOpenURL {
        var seen: Set<String> = []
        let actions = body.linkHitRects.compactMap { hit -> UIAccessibilityCustomAction? in
          guard seen.insert(hit.urlString).inserted, let url = URL(string: hit.urlString) else {
            return nil
          }
          return UIAccessibilityCustomAction(name: "Open link \(url.host ?? hit.urlString)") { _ in
            onOpenURL(url)
            return true
          }
        }
        accessibilityCustomActions = actions.isEmpty ? nil : actions
      } else {
        accessibilityCustomActions = nil
      }
    } else {
      isAccessibilityElement = false
      accessibilityLabel = nil
      accessibilityCustomActions = nil
    }
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    if canvasView.hasActiveSelection {
      canvasView.clearSelection()
      return
    }
    guard recognizer.state == .ended,
      let body = canvasView.data?.body
    else { return }
    let point = recognizer.location(in: canvasView)
    for chip in body.inlineCitationChips where chip.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in body.footnoteHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      onSelectFootnote?(hit.identifier)
      return
    }
    for hit in body.linkHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
  }
}

@MainActor
private final class CalloutCanvasView: CoreTextSelectableCanvasView {
  private(set) var data: CalloutLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: CalloutLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    updateSelectableContent(
      frame: data?.body?.frame,
      plainText: data?.body?.plainText ?? "",
      textOrigin: data?.body?.textOrigin ?? .zero,
      accentColor: theme.accentRGBA.uiColor,
      hasRTLText: data?.body?.hasRTLText ?? false
    )
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let body = data?.body, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.highlightRects(
      for: searchContext,
      in: body.frame,
      plainText: body.plainText,
      textOrigin: body.textOrigin
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawCallout(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      findHighlights: cachedFindHighlights
    )
  }
}

// MARK: - Collapsible `<details>` Cell

@MainActor
final class DetailsBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell {
  static let reuseIdentifier = "BYOKDetailsBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = DetailsCanvasView()
  private var onToggleExpand: (() -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.update(data: nil, theme: .defaultLight)
    onToggleExpand = nil
    onOpenURL = nil
    onSelectFootnote = nil
    accessibilityLabel = nil
    accessibilityValue = nil
    accessibilityHint = nil
    accessibilityCustomActions = nil
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  func configure(
    data: DetailsLayoutData?,
    theme: TranscriptTheme,
    onToggleExpand: (() -> Void)?,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.onToggleExpand = onToggleExpand
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    if let data {
      isAccessibilityElement = true
      accessibilityTraits = [.button]
      let bodyText = data.isExpanded
        ? (data.body?.plainText.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        : ""
      accessibilityLabel = bodyText.isEmpty ? data.summary : "\(data.summary). \(bodyText)"
      accessibilityValue = data.isExpanded ? "Expanded" : "Collapsed"
      accessibilityHint = data.isExpanded ? "Double tap to collapse" : "Double tap to expand"
      var actions: [UIAccessibilityCustomAction] = []
      if let onToggleExpand {
        actions.append(
          UIAccessibilityCustomAction(name: data.isExpanded ? "Collapse" : "Expand") { _ in
            onToggleExpand()
            return true
          }
        )
      }
      if let body = data.body, data.isExpanded, let onOpenURL {
        var seen: Set<String> = []
        for hit in body.linkHitRects where seen.insert(hit.urlString).inserted {
          if let url = URL(string: hit.urlString) {
            actions.append(
              UIAccessibilityCustomAction(name: "Open link \(url.host ?? hit.urlString)") { _ in
                onOpenURL(url)
                return true
              }
            )
          }
        }
      }
      accessibilityCustomActions = actions.isEmpty ? nil : actions
    } else {
      isAccessibilityElement = false
      accessibilityLabel = nil
      accessibilityValue = nil
      accessibilityHint = nil
      accessibilityCustomActions = nil
    }
  }

  override func accessibilityActivate() -> Bool {
    guard let onToggleExpand else { return false }
    onToggleExpand()
    return true
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    if canvasView.hasActiveSelection {
      canvasView.clearSelection()
      return
    }
    guard recognizer.state == .ended,
      let data = canvasView.data
    else { return }
    let point = recognizer.location(in: canvasView)
    if data.headerRect.contains(point) {
      onToggleExpand?()
      return
    }
    if let body = data.body {
      for chip in body.inlineCitationChips where chip.rect.insetBy(dx: -4, dy: -4).contains(point) {
        if let url = URL(string: chip.urlString) {
          onOpenURL?(url)
          return
        }
      }
      for hit in body.footnoteHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
        onSelectFootnote?(hit.identifier)
        return
      }
      for hit in body.linkHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
        if let url = URL(string: hit.urlString) {
          onOpenURL?(url)
          return
        }
      }
    }
  }
}

@MainActor
private final class DetailsCanvasView: CoreTextSelectableCanvasView {
  private(set) var data: DetailsLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedSummaryHighlights: [TranscriptFindHighlight] = []
  private var cachedBodyHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: DetailsLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    if let data, data.isExpanded, let body = data.body {
      updateSelectableContent(
        frame: body.frame,
        plainText: body.plainText,
        textOrigin: body.textOrigin,
        accentColor: theme.accentRGBA.uiColor,
        hasRTLText: body.hasRTLText,
        hitTestRect: CGRect(origin: body.textOrigin, size: body.frame.size)
      )
    } else {
      updateSelectableContent(
        frame: nil,
        plainText: "",
        textOrigin: .zero,
        accentColor: theme.accentRGBA.uiColor
      )
    }
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let data, searchContext.isActive else {
      cachedSummaryHighlights = []
      cachedBodyHighlights = []
      return
    }
    let result = TranscriptSearchEngine.detailsHighlightRects(for: searchContext, in: data)
    cachedSummaryHighlights = result.summary
    cachedBodyHighlights = result.body
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawDetails(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      summaryFindHighlights: cachedSummaryHighlights,
      bodyFindHighlights: cachedBodyHighlights
    )
  }
}

// MARK: - Footnotes Cell

@MainActor
final class FootnotesBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell {
  static let reuseIdentifier = "BYOKFootnotesBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = FootnotesCanvasView()
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.update(data: nil, theme: .defaultLight)
    onOpenURL = nil
    accessibilityLabel = nil
    accessibilityCustomActions = nil
  }

  func configure(
    data: FootnotesLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.onOpenURL = onOpenURL
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    let cleanText = data?.prose.plainText
      .replacingOccurrences(of: "\u{FFFC}", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    isAccessibilityElement = !cleanText.isEmpty
    accessibilityLabel = cleanText.isEmpty ? nil : "Footnotes. \(cleanText)"
    accessibilityTraits = [.staticText]
    if let prose = data?.prose, let onOpenURL {
      var seen: Set<String> = []
      let actions = prose.linkHitRects.compactMap { hit -> UIAccessibilityCustomAction? in
        guard seen.insert(hit.urlString).inserted, let url = URL(string: hit.urlString) else {
          return nil
        }
        return UIAccessibilityCustomAction(name: "Open link \(url.host ?? hit.urlString)") { _ in
          onOpenURL(url)
          return true
        }
      }
      accessibilityCustomActions = actions.isEmpty ? nil : actions
    } else {
      accessibilityCustomActions = nil
    }
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    if canvasView.hasActiveSelection {
      canvasView.clearSelection()
      return
    }
    guard recognizer.state == .ended,
      let prose = canvasView.data?.prose
    else { return }
    let point = recognizer.location(in: canvasView)
    for chip in prose.inlineCitationChips where chip.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in prose.linkHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
  }
}

@MainActor
private final class FootnotesCanvasView: CoreTextSelectableCanvasView {
  private(set) var data: FootnotesLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: FootnotesLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    updateSelectableContent(
      frame: data?.prose.frame,
      plainText: data?.prose.plainText ?? "",
      textOrigin: data?.prose.textOrigin ?? .zero,
      accentColor: theme.accentRGBA.uiColor,
      hasRTLText: data?.prose.hasRTLText ?? false
    )
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let prose = data?.prose, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.highlightRects(
      for: searchContext,
      in: prose.frame,
      plainText: prose.plainText,
      textOrigin: prose.textOrigin
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawFootnotes(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      findHighlights: cachedFindHighlights
    )
  }
}

// MARK: - User Bubble Cell

@MainActor
final class UserBubbleBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell, UIContextMenuInteractionDelegate {
  static let reuseIdentifier = "BYOKUserBubbleBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = UserBubbleCanvasView()
  private var theme: TranscriptTheme = .defaultLight
  private var messageID: String = ""
  private var canEdit: Bool = false
  private var interaction: TranscriptInteraction = .none
  private var onToggleExpand: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.allowsDirectLongPressSelection = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)

    let contextMenu = UIContextMenuInteraction(delegate: self)
    canvasView.addInteraction(contextMenu)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.clearSelection()
    canvasView.update(data: nil, theme: .defaultLight)
    messageID = ""
    canEdit = false
    interaction = .none
    onToggleExpand = nil
    accessibilityLabel = nil
  }

  func configure(
    data: UserBubbleLayoutData?,
    messageID: String = "",
    canEdit: Bool = false,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction = .none,
    onToggleExpand: (() -> Void)? = nil
  ) {
    self.theme = theme
    self.messageID = messageID
    self.canEdit = canEdit
    self.interaction = interaction
    self.onToggleExpand = onToggleExpand
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    let cleanText = data?.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
    isAccessibilityElement = !(cleanText?.isEmpty ?? true)
    accessibilityLabel = cleanText.map { "You: \($0)" }
    accessibilityTraits = [.staticText]
    var actions: [UIAccessibilityCustomAction] = []
    if let data, data.isLong, let onToggleExpand {
      actions.append(
        UIAccessibilityCustomAction(name: data.isExpanded ? "Collapse message" : "Expand message") { _ in
          onToggleExpand()
          return true
        }
      )
    }
    if let data, let onOpenURL = interaction.onOpenURL {
      var seen: Set<String> = []
      for hit in data.linkHitRects where seen.insert(hit.urlString).inserted {
        if let url = URL(string: hit.urlString) {
          actions.append(
            UIAccessibilityCustomAction(name: "Open link \(url.host ?? hit.urlString)") { _ in
              onOpenURL(url)
              return true
            }
          )
        }
      }
    }
    accessibilityCustomActions = actions.isEmpty ? nil : actions
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    if canvasView.hasActiveSelection {
      canvasView.clearSelection()
      return
    }
    guard recognizer.state == .ended,
      let data = canvasView.data
    else { return }
    let point = recognizer.location(in: canvasView)
    if let toggleRect = data.toggleRect,
      toggleRect.insetBy(dx: -8, dy: -6).contains(point)
    {
      onToggleExpand?()
      return
    }
    for hit in data.linkHitRects where hit.rect.insetBy(dx: -4, dy: -4).contains(point) {
      if let url = URL(string: hit.urlString) {
        interaction.onOpenURL?(url)
        return
      }
    }
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard let data = canvasView.data,
      data.bubbleRect.insetBy(dx: -8, dy: -8).contains(location)
    else { return nil }
    let text = data.plainText
    let hasText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    guard hasText || canEdit else { return nil }

    let currentMessageID = messageID
    let allowEdit = canEdit
    let callbacks = self.interaction

    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      var actions: [UIAction] = []

      if hasText {
        actions.append(
          UIAction(title: "Copy", image: UIImage(systemName: "square.on.square")) { _ in
            UIPasteboard.general.string = text
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            callbacks.onCopyMessage?(currentMessageID, text)
          }
        )
        actions.append(
          UIAction(title: "Select Text", image: UIImage(systemName: "selection.pin.in.out")) { _ in
            Task { @MainActor [weak self] in
              try? await Task.sleep(for: .milliseconds(220))
              self?.canvasView.beginSelection(at: location, presentMenu: true)
            }
          }
        )
        if callbacks.onShareMessage != nil {
          actions.append(
            UIAction(title: "Share", image: UIImage(systemName: "square.and.arrow.up")) { _ in
              callbacks.onShareMessage?(currentMessageID, text)
            }
          )
        }
      }

      if allowEdit, callbacks.onEditMessage != nil {
        actions.append(
          UIAction(title: "Edit and Resend", image: UIImage(systemName: "pencil")) { _ in
            callbacks.onEditMessage?(currentMessageID)
          }
        )
      }

      return UIMenu(title: "", children: actions)
    }
  }
}

@MainActor
private final class UserBubbleCanvasView: CoreTextSelectableCanvasView {
  private(set) var data: UserBubbleLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []

  func update(data: UserBubbleLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    updateSelectableContent(
      frame: data?.frame,
      plainText: data?.plainText ?? "",
      textOrigin: data?.textOrigin ?? .zero,
      accentColor: theme.accentRGBA.uiColor,
      hasRTLText: false
    )
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let data, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.highlightRects(
      for: searchContext,
      in: data.frame,
      plainText: data.plainText,
      textOrigin: data.textOrigin
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawUserBubble(
      data,
      in: context,
      theme: theme,
      findHighlights: cachedFindHighlights
    )
  }
}

@MainActor
private final class AnimatedCopySymbolButton: UIControl {
  private let symbolImageView = UIImageView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    isAccessibilityElement = true
    accessibilityTraits = .button
    symbolImageView.contentMode = .center
    symbolImageView.isUserInteractionEnabled = false
    addSubview(symbolImageView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    symbolImageView.frame = bounds
  }

  override var isHighlighted: Bool {
    didSet {
      UIView.animate(withDuration: 0.12) {
        self.symbolImageView.alpha = self.isHighlighted ? 0.45 : 1.0
      }
    }
  }

  func setSymbolImage(_ image: UIImage?, tintColor: UIColor, animated: Bool = false) {
    if animated, let image {
      symbolImageView.setSymbolImage(image, contentTransition: .replace)
      UIView.animate(withDuration: 0.2) {
        self.symbolImageView.tintColor = tintColor
      }
    } else {
      symbolImageView.image = image
      symbolImageView.tintColor = tintColor
    }
  }
}

// MARK: - Code Block Cell (Highlighting, Line Numbers, Wrap, Full Screen, Share, Copy, Collapse)

@MainActor
final class CodeBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell {
  static let reuseIdentifier = "BYOKCodeBlockCell"

  private static let headerSymbolConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)

  var configuredLayoutKey: LayoutKey?
  private let cardView = UIView()
  private let headerView = UIView()
  private let headerSeparator = UIView()
  private let languageLabel = UILabel()
  private let previewButton = UIButton(type: .system)
  private let lineNumbersButton = UIButton(type: .system)
  private let wrapButton = UIButton(type: .system)
  private let expandButton = UIButton(type: .system)
  private let shareButton = UIButton(type: .system)
  private let copyButton = AnimatedCopySymbolButton()
  private let scrollView = UIScrollView()
  private let canvasView = CodeCanvasView()
  private var previewWebView: IOSSandboxedArtifactWebView?
  private let footerSeparator = UIView()
  private let footerButton = UIButton(type: .system)

  private var data: CodeBlockLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onCopyCode: (@Sendable @MainActor (String) -> Void)?
  private var onShareCode: (@Sendable @MainActor (String) -> Void)?
  private var onExpandCode: (@Sendable @MainActor (String?, String) -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onTogglePreview: (() -> Void)?
  private var onToggleWrap: (() -> Void)?
  private var onToggleLineNumbers: (() -> Void)?
  private var onToggleExpand: (() -> Void)?
  private var copiedResetTask: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    cardView.layer.cornerRadius = 12
    cardView.layer.cornerCurve = .continuous
    cardView.layer.borderWidth = 0.5
    cardView.clipsToBounds = true
    contentView.addSubview(cardView)

    cardView.addSubview(headerView)
    headerView.addSubview(languageLabel)
    headerView.addSubview(previewButton)
    headerView.addSubview(lineNumbersButton)
    headerView.addSubview(wrapButton)
    headerView.addSubview(expandButton)
    headerView.addSubview(shareButton)
    headerView.addSubview(copyButton)
    cardView.addSubview(headerSeparator)

    languageLabel.font = .monospacedSystemFont(ofSize: 11.5, weight: .medium)

    previewButton.setImage(
      UIImage(systemName: "eye", withConfiguration: Self.headerSymbolConfig),
      for: .normal
    )
    previewButton.accessibilityLabel = "Preview artifact"
    previewButton.addTarget(self, action: #selector(handleTogglePreview), for: .touchUpInside)
    previewButton.isHidden = true

    lineNumbersButton.setImage(
      UIImage(systemName: "number", withConfiguration: Self.headerSymbolConfig),
      for: .normal
    )
    lineNumbersButton.accessibilityLabel = "Toggle line numbers"
    lineNumbersButton.addTarget(self, action: #selector(handleToggleLineNumbers), for: .touchUpInside)

    wrapButton.setImage(
      UIImage(systemName: "arrow.turn.down.left", withConfiguration: Self.headerSymbolConfig),
      for: .normal
    )
    wrapButton.accessibilityLabel = "Toggle word wrap"
    wrapButton.addTarget(self, action: #selector(handleToggleWrap), for: .touchUpInside)

    expandButton.setImage(
      UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: Self.headerSymbolConfig),
      for: .normal
    )
    expandButton.accessibilityLabel = "View full screen"
    expandButton.addTarget(self, action: #selector(handleExpand), for: .touchUpInside)

    shareButton.setImage(
      UIImage(systemName: "square.and.arrow.up", withConfiguration: Self.headerSymbolConfig),
      for: .normal
    )
    shareButton.accessibilityLabel = "Share code"
    shareButton.addTarget(self, action: #selector(handleShare), for: .touchUpInside)

    copyButton.setSymbolImage(
      UIImage(systemName: "doc.on.doc", withConfiguration: Self.headerSymbolConfig),
      tintColor: .secondaryLabel
    )
    copyButton.accessibilityLabel = "Copy code"
    copyButton.addTarget(self, action: #selector(handleCopy), for: .touchUpInside)

    scrollView.showsHorizontalScrollIndicator = true
    scrollView.showsVerticalScrollIndicator = false
    scrollView.alwaysBounceVertical = false
    scrollView.alwaysBounceHorizontal = false
    scrollView.isDirectionalLockEnabled = true
    cardView.addSubview(scrollView)

    canvasView.isOpaque = true
    scrollView.addSubview(canvasView)

    cardView.addSubview(footerSeparator)
    footerButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
    footerButton.addTarget(self, action: #selector(handleToggleExpand), for: .touchUpInside)
    cardView.addSubview(footerButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }

    cardView.frame = data.cardRect
    let width = data.cardRect.width
    headerView.frame = CGRect(x: 0, y: 0, width: width, height: data.headerHeight)
    headerSeparator.frame = CGRect(x: 0, y: data.headerHeight - 0.5, width: width, height: 0.5)

    let btnW: CGFloat = 28
    let spacing: CGFloat = 2
    var rightX = width - 8

    let orderedButtons: [UIControl] = [
      copyButton,
      shareButton,
      expandButton,
      wrapButton,
      lineNumbersButton,
      previewButton,
    ]
    for button in orderedButtons where !button.isHidden {
      rightX -= btnW
      button.frame = CGRect(x: rightX, y: 0, width: btnW, height: data.headerHeight)
      rightX -= spacing
    }

    languageLabel.frame = CGRect(
      x: 12,
      y: 0,
      width: max(rightX - 18, 40),
      height: data.headerHeight
    )

    if data.isShowingPreview, data.artifactKind != nil {
      scrollView.isHidden = true
      if let previewWebView {
        previewWebView.isHidden = false
        previewWebView.frame = CGRect(
          x: 0,
          y: data.headerHeight,
          width: width,
          height: max(data.previewRect.height, 120)
        )
      }
      footerSeparator.isHidden = true
      footerButton.isHidden = true
    } else {
      previewWebView?.isHidden = true
      scrollView.isHidden = false
      scrollView.frame = CGRect(
        x: 0,
        y: data.headerHeight,
        width: width,
        height: data.contentHeight
      )
      scrollView.isScrollEnabled = !data.isSoftWrapped && data.horizontalContentWidth > width + 1
      scrollView.contentSize = CGSize(
        width: data.horizontalContentWidth,
        height: data.contentHeight
      )
      canvasView.frame = CGRect(
        x: 0,
        y: 0,
        width: data.horizontalContentWidth,
        height: data.contentHeight
      )

      if data.isCollapsible && data.footerHeight > 0 {
        let footerY = data.headerHeight + data.contentHeight
        footerSeparator.isHidden = false
        footerButton.isHidden = false
        footerSeparator.frame = CGRect(x: 0, y: footerY, width: width, height: 0.5)
        footerButton.frame = CGRect(x: 0, y: footerY + 0.5, width: width, height: data.footerHeight - 0.5)
      } else {
        footerSeparator.isHidden = true
        footerButton.isHidden = true
      }
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    cardView.isHidden = true
    onCopyCode = nil
    onShareCode = nil
    onExpandCode = nil
    onOpenURL = nil
    onTogglePreview = nil
    onToggleWrap = nil
    onToggleLineNumbers = nil
    onToggleExpand = nil
    scrollView.contentOffset = .zero
    canvasView.update(data: nil, theme: .defaultLight)
    previewWebView?.resetForReuse()
    previewWebView?.isHidden = true
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: CodeBlockLayoutData?,
    theme: TranscriptTheme,
    onCopyCode: (@Sendable @MainActor (String) -> Void)?,
    onShareCode: (@Sendable @MainActor (String) -> Void)? = nil,
    onExpandCode: (@Sendable @MainActor (String?, String) -> Void)? = nil,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)? = nil,
    onTogglePreview: (() -> Void)? = nil,
    onToggleWrap: (() -> Void)? = nil,
    onToggleLineNumbers: (() -> Void)? = nil,
    onToggleExpand: (() -> Void)? = nil
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.data = data
    self.theme = theme
    self.onCopyCode = onCopyCode
    self.onShareCode = onShareCode
    self.onExpandCode = onExpandCode
    self.onOpenURL = onOpenURL
    self.onTogglePreview = onTogglePreview
    self.onToggleWrap = onToggleWrap
    self.onToggleLineNumbers = onToggleLineNumbers
    self.onToggleExpand = onToggleExpand

    cardView.isHidden = (data == nil)

    cardView.backgroundColor = theme.codeBackgroundRGBA.uiColor
    cardView.layer.borderColor = theme.borderRGBA.withAlpha(0.75).cgColor
    headerView.backgroundColor = theme.surfaceRGBA.uiColor
    headerSeparator.backgroundColor = theme.borderRGBA.withAlpha(0.6).uiColor

    let activeColor = theme.accentRGBA.uiColor
    let inactiveColor = theme.textSecondaryRGBA.uiColor
    let langText = (data?.language?.isEmpty == false) ? (data?.language ?? "code") : "code"
    let isShowingPreview = (data?.isShowingPreview == true) && (data?.artifactKind != nil)

    if isShowingPreview {
      let attributed = NSMutableAttributedString(
        string: langText,
        attributes: [
          .font: UIFont.monospacedSystemFont(ofSize: 11.5, weight: .medium),
          .foregroundColor: inactiveColor,
        ]
      )
      attributed.append(
        NSAttributedString(
          string: " · preview",
          attributes: [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: activeColor,
          ]
        )
      )
      languageLabel.attributedText = attributed
    } else {
      languageLabel.attributedText = nil
      languageLabel.textColor = inactiveColor
      languageLabel.text = langText
    }

    let hasArtifact = (data?.artifactKind != nil) && (onTogglePreview != nil)
    previewButton.isHidden = !hasArtifact
    previewButton.setImage(
      UIImage(
        systemName: isShowingPreview ? "chevron.left.forwardslash.chevron.right" : "eye",
        withConfiguration: Self.headerSymbolConfig
      ),
      for: .normal
    )
    previewButton.tintColor = isShowingPreview ? activeColor : inactiveColor
    previewButton.accessibilityLabel = isShowingPreview ? "Show code" : "Preview artifact"

    lineNumbersButton.isHidden = isShowingPreview || (data?.totalLineCount ?? 0) < 2
    lineNumbersButton.tintColor = (data?.showLineNumbers == true) ? activeColor : inactiveColor
    lineNumbersButton.accessibilityLabel = (data?.showLineNumbers == true)
      ? "Hide line numbers" : "Show line numbers"
    wrapButton.isHidden = isShowingPreview
    wrapButton.tintColor = (data?.isSoftWrapped == true) ? activeColor : inactiveColor
    wrapButton.accessibilityLabel = (data?.isSoftWrapped == true)
      ? "Disable word wrap" : "Enable word wrap"
    expandButton.isHidden = (onExpandCode == nil)
    expandButton.tintColor = inactiveColor
    shareButton.isHidden = (onShareCode == nil)
    shareButton.tintColor = inactiveColor
    copyButton.setSymbolImage(
      UIImage(systemName: "doc.on.doc", withConfiguration: Self.headerSymbolConfig),
      tintColor: inactiveColor
    )

    scrollView.backgroundColor = theme.codeBackgroundRGBA.uiColor
    footerSeparator.backgroundColor = theme.borderRGBA.withAlpha(0.6).uiColor
    footerButton.backgroundColor = theme.surfaceRGBA.uiColor
    footerButton.setTitleColor(activeColor, for: .normal)
    if let data, data.isCollapsible, !isShowingPreview {
      let title = data.isExpanded
        ? "Show less"
        : "Show all \(data.totalLineCount) lines"
      footerButton.setTitle(title, for: .normal)
    }

    if let data, isShowingPreview, let artifactKind = data.artifactKind {
      let webViewContainer: IOSSandboxedArtifactWebView
      if let existing = previewWebView {
        webViewContainer = existing
      } else {
        let created = IOSSandboxedArtifactWebView()
        cardView.addSubview(created)
        previewWebView = created
        webViewContainer = created
      }
      webViewContainer.isHidden = false
      webViewContainer.load(
        content: data.code,
        kind: artifactKind,
        isDark: theme.isDark,
        onOpenURL: onOpenURL
      )
      canvasView.update(data: nil, theme: theme)
    } else {
      previewWebView?.stopLoadingIfNeeded()
      previewWebView?.isHidden = true
      canvasView.update(data: data, theme: theme)
    }
    if let data, !isShowingPreview {
      let lang = (data.language?.isEmpty == false) ? data.language! : "code"
      canvasView.isAccessibilityElement = true
      canvasView.accessibilityLabel = "\(lang) code block, \(data.totalLineCount) \(data.totalLineCount == 1 ? "line" : "lines")"
      canvasView.accessibilityValue = data.code
      canvasView.accessibilityTraits = [.staticText]
    } else {
      canvasView.isAccessibilityElement = false
      canvasView.accessibilityLabel = nil
      canvasView.accessibilityValue = nil
    }
    setNeedsLayout()
  }

  @objc private func handleCopy() {
    guard let code = data?.code else { return }
    UIPasteboard.general.string = code
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    onCopyCode?(code)
    copyButton.setSymbolImage(
      UIImage(systemName: "checkmark", withConfiguration: Self.headerSymbolConfig),
      tintColor: theme.accentRGBA.uiColor,
      animated: true
    )
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copyButton.setSymbolImage(
        UIImage(systemName: "doc.on.doc", withConfiguration: Self.headerSymbolConfig),
        tintColor: self.theme.textSecondaryRGBA.uiColor,
        animated: true
      )
    }
  }

  @objc private func handleShare() {
    guard let code = data?.code, !code.isEmpty else { return }
    onShareCode?(code)
  }

  @objc private func handleExpand() {
    guard let data else { return }
    onExpandCode?(data.language, data.code)
  }

  @objc private func handleTogglePreview() {
    onTogglePreview?()
  }

  @objc private func handleToggleWrap() {
    onToggleWrap?()
  }

  @objc private func handleToggleLineNumbers() {
    onToggleLineNumbers?()
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  @objc private func handleToggleExpand() {
    onToggleExpand?()
  }
}

@MainActor
private final class CodeCanvasView: CoreTextSelectableCanvasView {
  private var data: CodeBlockLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []

  func update(data: CodeBlockLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    if let data, !data.isShowingPreview {
      updateSelectableContent(
        frame: data.frame,
        plainText: data.code,
        textOrigin: CGPoint(x: data.textInsets.leading, y: data.textInsets.top),
        accentColor: theme.accentRGBA.uiColor,
        hasRTLText: false
      )
    } else {
      updateSelectableContent(
        frame: nil,
        plainText: "",
        textOrigin: .zero,
        accentColor: theme.accentRGBA.uiColor
      )
    }
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let data, !data.isShowingPreview, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.highlightRects(
      for: searchContext,
      in: data.frame,
      plainText: data.code,
      textOrigin: CGPoint(x: data.textInsets.leading, y: data.textInsets.top)
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawCodeBody(
      data,
      in: context,
      theme: theme,
      findHighlights: cachedFindHighlights
    )
  }
}

// MARK: - Table Block Cell (Utility Header, Copy Menu, Full-Screen, Edge Fades, Collapse Footer)

@MainActor
final class TableBlockCell: UICollectionViewCell, TranscriptBlockCellState, TranscriptSearchHighlightableCell, UIScrollViewDelegate, UIContextMenuInteractionDelegate {
  static let reuseIdentifier = "BYOKTableBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let cardView = UIView()
  private let scrollView = UIScrollView()
  private let canvasView = TableCanvasView()
  private let leadingFadeLayer = CAGradientLayer()
  private let trailingFadeLayer = CAGradientLayer()
  private let footerSeparator = UIView()
  private let footerButton = UIButton(type: .system)

  private var data: TableLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleExpand: (() -> Void)?
  private var onCopyTable: (@Sendable @MainActor (String) -> Void)?
  private var onExpandTable: (@Sendable @MainActor (String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    cardView.layer.cornerRadius = 12
    cardView.layer.cornerCurve = .continuous
    cardView.layer.borderWidth = 0.5
    cardView.clipsToBounds = true
    contentView.addSubview(cardView)

    scrollView.showsHorizontalScrollIndicator = true
    scrollView.showsVerticalScrollIndicator = false
    scrollView.alwaysBounceVertical = false
    scrollView.alwaysBounceHorizontal = false
    scrollView.isDirectionalLockEnabled = true
    scrollView.delegate = self
    cardView.addSubview(scrollView)

    canvasView.isOpaque = true
    scrollView.addSubview(canvasView)

    let contextMenu = UIContextMenuInteraction(delegate: self)
    canvasView.addInteraction(contextMenu)

    leadingFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
    leadingFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
    leadingFadeLayer.zPosition = 5
    leadingFadeLayer.isHidden = true
    cardView.layer.addSublayer(leadingFadeLayer)

    trailingFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
    trailingFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
    trailingFadeLayer.zPosition = 5
    trailingFadeLayer.isHidden = true
    cardView.layer.addSublayer(trailingFadeLayer)

    cardView.addSubview(footerSeparator)
    footerButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
    footerButton.addTarget(self, action: #selector(handleToggleExpand), for: .touchUpInside)
    cardView.addSubview(footerButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }
    cardView.frame = data.cardRect
    let width = data.cardRect.width

    let gridFrame = CGRect(x: 0, y: data.headerHeight, width: width, height: data.totalGridHeight)
    scrollView.frame = gridFrame
    scrollView.isScrollEnabled = data.totalGridWidth > width + 1
    scrollView.contentSize = CGSize(width: data.totalGridWidth, height: data.totalGridHeight)
    canvasView.frame = CGRect(
      x: 0,
      y: 0,
      width: data.totalGridWidth,
      height: data.totalGridHeight
    )

    let fadeWidth: CGFloat = 18
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    leadingFadeLayer.frame = CGRect(x: 0, y: gridFrame.minY, width: fadeWidth, height: gridFrame.height)
    trailingFadeLayer.frame = CGRect(
      x: max(0, width - fadeWidth),
      y: gridFrame.minY,
      width: fadeWidth,
      height: gridFrame.height
    )
    CATransaction.commit()
    updateEdgeFades()

    if data.isCollapsible && data.footerHeight > 0 {
      let footerY = data.headerHeight + data.totalGridHeight
      footerSeparator.isHidden = false
      footerButton.isHidden = false
      footerSeparator.frame = CGRect(x: 0, y: footerY, width: width, height: 0.5)
      footerButton.frame = CGRect(x: 0, y: footerY + 0.5, width: width, height: data.footerHeight - 0.5)
    } else {
      footerSeparator.isHidden = true
      footerButton.isHidden = true
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    data = nil
    cardView.isHidden = true
    onToggleExpand = nil
    onCopyTable = nil
    onExpandTable = nil
    scrollView.contentOffset = .zero
    leadingFadeLayer.isHidden = true
    trailingFadeLayer.isHidden = true
    canvasView.update(data: nil, theme: .defaultLight)
    canvasView.accessibilityCustomActions = nil
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: TableLayoutData?,
    theme: TranscriptTheme,
    onToggleExpand: (() -> Void)? = nil,
    onCopyTable: (@Sendable @MainActor (String) -> Void)? = nil,
    onExpandTable: (@Sendable @MainActor (String) -> Void)? = nil
  ) {
    self.data = data
    self.theme = theme
    self.onToggleExpand = onToggleExpand
    self.onCopyTable = onCopyTable
    self.onExpandTable = onExpandTable

    cardView.isHidden = (data == nil)
    cardView.backgroundColor = theme.surfaceRGBA.uiColor
    cardView.layer.borderColor = theme.borderRGBA.withAlpha(0.8).cgColor
    scrollView.backgroundColor = theme.surfaceRGBA.uiColor

    let accent = theme.accentRGBA.uiColor

    let edgeOpaque = theme.surfaceRGBA.withAlpha(0.92).cgColor
    let edgeClear = theme.surfaceRGBA.withAlpha(0.0).cgColor
    leadingFadeLayer.colors = [edgeOpaque, edgeClear]
    trailingFadeLayer.colors = [edgeClear, edgeOpaque]

    footerSeparator.backgroundColor = theme.borderRGBA.withAlpha(0.6).uiColor
    footerButton.backgroundColor = theme.surfaceRGBA.uiColor
    footerButton.setTitleColor(accent, for: .normal)
    if let data, data.isCollapsible {
      footerButton.setTitle(
        data.isExpanded ? "Show fewer rows" : "Show all \(data.totalRowCount) rows",
        for: .normal
      )
    }

    canvasView.update(data: data, theme: theme)
    if let data {
      let headers = data.headerTitles.filter { !$0.isEmpty }.joined(separator: ", ")
      let summary = headers.isEmpty
        ? "Table, \(data.columnCount) columns by \(data.totalRowCount) rows"
        : "Table, \(data.columnCount) columns by \(data.totalRowCount) rows. Columns: \(headers)"
      canvasView.isAccessibilityElement = true
      canvasView.accessibilityLabel = summary
      canvasView.accessibilityTraits = [.staticText]

      var customActions: [UIAccessibilityCustomAction] = []
      if onExpandTable != nil, !data.markdownText.isEmpty {
        customActions.append(UIAccessibilityCustomAction(name: "Expand Table") { [weak self] _ in
          self?.handleExpand()
          return true
        })
      }
      if !data.markdownText.isEmpty {
        let md = data.markdownText
        customActions.append(UIAccessibilityCustomAction(name: "Copy as Markdown") { [weak self] _ in
          self?.performCopy(md)
          return true
        })
      }
      if !data.tsvText.isEmpty {
        let tsv = data.tsvText
        customActions.append(UIAccessibilityCustomAction(name: "Copy for Spreadsheets") { [weak self] _ in
          self?.performCopy(tsv)
          return true
        })
      }
      canvasView.accessibilityCustomActions = customActions.isEmpty ? nil : customActions
    } else {
      canvasView.isAccessibilityElement = false
      canvasView.accessibilityLabel = nil
      canvasView.accessibilityCustomActions = nil
    }
    setNeedsLayout()
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    updateEdgeFades()
  }

  private func updateEdgeFades() {
    guard let data else {
      leadingFadeLayer.isHidden = true
      trailingFadeLayer.isHidden = true
      return
    }
    let maxOffset = data.totalGridWidth - scrollView.bounds.width
    guard maxOffset > 1 else {
      leadingFadeLayer.isHidden = true
      trailingFadeLayer.isHidden = true
      return
    }
    let offsetX = scrollView.contentOffset.x
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    leadingFadeLayer.isHidden = offsetX <= 2
    trailingFadeLayer.isHidden = offsetX >= maxOffset - 2
    CATransaction.commit()
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard let data else { return nil }
    let markdown = data.markdownText
    let tsv = data.tsvText
    let canExpand = (onExpandTable != nil && !markdown.isEmpty)

    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      var actions: [UIAction] = []
      if canExpand {
        actions.append(
          UIAction(
            title: "Expand Table",
            image: UIImage(systemName: "arrow.up.left.and.arrow.down.right")
          ) { _ in
            self?.handleExpand()
          }
        )
      }
      if !markdown.isEmpty {
        actions.append(
          UIAction(
            title: "Copy as Markdown",
            image: UIImage(systemName: "doc.plaintext")
          ) { _ in
            self?.performCopy(markdown)
          }
        )
      }
      if !tsv.isEmpty {
        actions.append(
          UIAction(
            title: "Copy for Spreadsheets",
            image: UIImage(systemName: "tablecells")
          ) { _ in
            self?.performCopy(tsv)
          }
        )
      }
      return actions.isEmpty ? nil : UIMenu(title: "", children: actions)
    }
  }

  private func performCopy(_ text: String) {
    guard !text.isEmpty else { return }
    UIPasteboard.general.string = text
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    onCopyTable?(text)
  }

  private func handleExpand() {
    guard let markdown = data?.markdownText, !markdown.isEmpty else { return }
    onExpandTable?(markdown)
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }

  @objc private func handleToggleExpand() {
    onToggleExpand?()
  }
}

@MainActor
private final class TableCanvasView: CrispCanvasView {
  private var data: TableLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: TableLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    setNeedsDisplay()
  }

  private func recomputeFindHighlights() {
    guard let data, searchContext.isActive else {
      cachedFindHighlights = []
      return
    }
    cachedFindHighlights = TranscriptSearchEngine.tableHighlightRects(
      for: searchContext,
      in: data
    )
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    TableBlockDrawer.drawTable(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      findHighlights: cachedFindHighlights
    )
  }
}

// MARK: - Display Math Cell (`SwaTex`)

@MainActor
final class DisplayMathBlockCell: UICollectionViewCell, TranscriptBlockCellState, UIContextMenuInteractionDelegate {
  static let reuseIdentifier = "BYOKDisplayMathBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let containerView = UIView()
  private let scrollView = UIScrollView()
  private let canvasView = DisplayMathCanvasView()
  private var data: DisplayMathLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onCopyMath: (@Sendable @MainActor (String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    containerView.backgroundColor = .clear
    containerView.clipsToBounds = true
    contentView.addSubview(containerView)

    scrollView.backgroundColor = .clear
    scrollView.showsHorizontalScrollIndicator = true
    scrollView.showsVerticalScrollIndicator = false
    scrollView.alwaysBounceVertical = false
    scrollView.isDirectionalLockEnabled = true
    containerView.addSubview(scrollView)

    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    scrollView.addSubview(canvasView)

    let contextMenu = UIContextMenuInteraction(delegate: self)
    canvasView.addInteraction(contextMenu)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }
    containerView.frame = data.cardRect
    scrollView.frame = containerView.bounds
    scrollView.isScrollEnabled = data.horizontalContentWidth > containerView.bounds.width + 1
    scrollView.contentSize = CGSize(
      width: data.horizontalContentWidth,
      height: data.contentHeight
    )
    canvasView.frame = CGRect(
      x: 0,
      y: 0,
      width: data.horizontalContentWidth,
      height: data.contentHeight
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    data = nil
    containerView.isHidden = true
    onCopyMath = nil
    scrollView.contentOffset = .zero
    canvasView.update(data: nil, theme: .defaultLight)
    canvasView.accessibilityCustomActions = nil
    accessibilityLabel = nil
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: DisplayMathLayoutData?,
    theme: TranscriptTheme,
    onCopyMath: (@Sendable @MainActor (String) -> Void)? = nil
  ) {
    self.data = data
    self.theme = theme
    self.onCopyMath = onCopyMath
    containerView.isHidden = (data == nil)
    canvasView.update(data: data, theme: theme)
    isAccessibilityElement = false
    canvasView.isAccessibilityElement = data != nil
    canvasView.accessibilityLabel = data.map { "Math equation: \($0.latex)" }
    canvasView.accessibilityTraits = [.staticText]
    if data != nil {
      canvasView.accessibilityCustomActions = [
        UIAccessibilityCustomAction(name: "Copy LaTeX") { [weak self] _ in
          self?.handleCopy()
          return true
        }
      ]
    } else {
      canvasView.accessibilityCustomActions = nil
    }
    setNeedsLayout()
  }

  private func handleCopy() {
    guard let latex = data?.latex, !latex.isEmpty else { return }
    UIPasteboard.general.string = latex
    onCopyMath?(latex)
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard let latex = data?.latex, !latex.isEmpty else { return nil }
    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      let copyAction = UIAction(
        title: "Copy LaTeX",
        image: UIImage(systemName: "doc.on.doc")
      ) { _ in
        self?.handleCopy()
      }
      return UIMenu(title: "", children: [copyAction])
    }
  }
}

@MainActor
private final class DisplayMathCanvasView: CrispCanvasView {
  private var data: DisplayMathLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private let mathProvider = SwaTexMathRendererProvider()

  func update(data: DisplayMathLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawDisplayMathBody(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider
    )
  }
}

// MARK: - Error Banner Cell

@MainActor
final class ErrorBannerBlockCell: UICollectionViewCell, TranscriptBlockCellState {
  static let reuseIdentifier = "BYOKErrorBannerBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = ErrorBannerCanvasView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.update(data: nil, theme: .defaultLight)
    isAccessibilityElement = false
    accessibilityLabel = nil
    accessibilityTraits = []
  }

  func configure(data: ErrorBannerLayoutData?, theme: TranscriptTheme) {
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    if let data {
      isAccessibilityElement = true
      let prefix: String
      switch data.kind {
      case .failed:
        prefix = "Error: "
        accessibilityTraits = [.staticText]
      case .cancelled:
        prefix = ""
        accessibilityTraits = [.staticText]
      case .interrupted:
        prefix = "Interrupted: "
        accessibilityTraits = [.staticText]
      case .streamingPlaceholder:
        prefix = ""
        accessibilityTraits = [.staticText, .updatesFrequently]
      }
      if let context = data.context, !context.isEmpty {
        accessibilityLabel = "\(prefix)\(data.text). \(context)"
      } else {
        accessibilityLabel = "\(prefix)\(data.text)"
      }
    } else {
      isAccessibilityElement = false
      accessibilityLabel = nil
      accessibilityTraits = []
    }
    setNeedsLayout()
  }
}

@MainActor
private class ActivityCanvasView: CrispCanvasView {
  let motionLayers = TimelineMotionLayers()
  var motion: TimelineMotion? {
    didSet { refreshMotion() }
  }

  private static let activityMask: CGImage? = {
    guard let image = UIImage(named: "timeline.activity") else { return nil }
    let size = CGSize(width: 14, height: 14)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }.cgImage
  }()

  override func didMoveToWindow() {
    super.didMoveToWindow()
    let center = NotificationCenter.default
    let name = UIAccessibility.reduceMotionStatusDidChangeNotification
    center.removeObserver(self, name: name, object: nil)
    if window != nil {
      center.addObserver(self, selector: #selector(motionChanged(_:)), name: name, object: nil)
    }
    refreshMotion()
  }

  @objc private func motionChanged(_ notification: Notification) {
    refreshMotion()
  }

  private func refreshMotion() {
    let enabled = window != nil && !UIAccessibility.isReduceMotionEnabled
    motionLayers.update(enabled ? motion : nil, on: layer, image: Self.activityMask)
    setNeedsDisplay()
  }
}

@MainActor
private final class ErrorBannerCanvasView: ActivityCanvasView {
  private var data: ErrorBannerLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  func update(data: ErrorBannerLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    motion = TimelineMotion(placeholder: data, theme: theme)
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawErrorBanner(data, in: context, theme: theme, motionActive: motionLayers.isActive)
  }
}

// MARK: - Activity Timeline Cell (Locked Reasoning, Tool-Call & Web Search Timeline)

@MainActor
final class ActivityTimelineBlockCell: UICollectionViewCell, TranscriptBlockCellState {
  static let reuseIdentifier = "BYOKActivityTimelineBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = ActivityTimelineCanvasView()
  private var onToggleWrapper: (() -> Void)?
  private var onToggleStep: ((String) -> Void)?
  private var onExpandFold: (() -> Void)?
  private var onCopyReasoning: (@Sendable @MainActor (String) -> Void)?
  private var onExpandReasoning: (@Sendable @MainActor (String, String) -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    canvasView.update(data: nil, theme: .defaultLight)
    onToggleWrapper = nil
    onToggleStep = nil
    onExpandFold = nil
    onCopyReasoning = nil
    onExpandReasoning = nil
    onOpenURL = nil
    isAccessibilityElement = false
    accessibilityLabel = nil
    accessibilityValue = nil
    accessibilityHint = nil
    accessibilityCustomActions = nil
  }

  func configure(
    data: ActivityTimelineLayoutData?,
    theme: TranscriptTheme,
    onToggleWrapper: (() -> Void)?,
    onToggleStep: ((String) -> Void)?,
    onExpandFold: (() -> Void)? = nil,
    onCopyReasoning: (@Sendable @MainActor (String) -> Void)?,
    onExpandReasoning: (@Sendable @MainActor (String, String) -> Void)? = nil,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.onToggleWrapper = onToggleWrapper
    self.onToggleStep = onToggleStep
    self.onExpandFold = onExpandFold
    self.onCopyReasoning = onCopyReasoning
    self.onExpandReasoning = onExpandReasoning
    self.onOpenURL = onOpenURL
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    updateAccessibility(for: data)
    setNeedsLayout()
  }

  private func updateAccessibility(for data: ActivityTimelineLayoutData?) {
    guard let data else {
      isAccessibilityElement = false
      accessibilityLabel = nil
      accessibilityValue = nil
      accessibilityHint = nil
      accessibilityCustomActions = nil
      return
    }

    isAccessibilityElement = true
    accessibilityTraits = data.isStreaming ? [.button, .updatesFrequently] : [.button]
    let summary = data.summaryText ?? data.steps.first?.titleText ?? "Activity"
    let failureSuffix = data.failureNote.map { " \($0)" } ?? ""
    var labelParts = ["\(summary)\(failureSuffix)"]
    if data.isWrapperExpanded && data.usesSummaryWrapper {
      if data.hiddenStepCount > 0 {
        labelParts.append("\(data.hiddenStepCount) earlier steps hidden")
      }
      let stepSummaries = data.steps.map { step in
        let subtitle = step.subtitleText.map { ", \($0)" } ?? ""
        let status = step.statusText.map { " (\($0))" } ?? ""
        return "\(step.titleText)\(subtitle)\(status)"
      }
      if !stepSummaries.isEmpty {
        labelParts.append(stepSummaries.joined(separator: ", "))
      }
    }
    accessibilityLabel = labelParts.joined(separator: ". ")
    accessibilityValue = data.isWrapperExpanded ? "Expanded" : "Collapsed"
    accessibilityHint = data.isWrapperExpanded ? "Double tap to collapse" : "Double tap to expand"

    var actions: [UIAccessibilityCustomAction] = []
    if data.usesSummaryWrapper, let onToggleWrapper {
      actions.append(
        UIAccessibilityCustomAction(
          name: data.isWrapperExpanded ? "Collapse activity" : "Expand activity"
        ) { _ in
          onToggleWrapper()
          return true
        }
      )
    }
    if data.hiddenStepCount > 0, let onExpandFold {
      actions.append(
        UIAccessibilityCustomAction(name: "Show \(data.hiddenStepCount) hidden steps") { _ in
          onExpandFold()
          return true
        }
      )
    }
    for step in data.steps {
      if step.isExpandable, let onToggleStep {
        let verb = step.isExpanded ? "Collapse" : "Expand"
        let stepID = step.stepID
        actions.append(
          UIAccessibilityCustomAction(name: "\(verb) \(step.titleText)") { _ in
            onToggleStep(stepID)
            return true
          }
        )
      }
      if let copyText = step.copyText, let onCopyReasoning {
        actions.append(
          UIAccessibilityCustomAction(name: "Copy \(step.titleText)") { _ in
            UIPasteboard.general.string = copyText
            onCopyReasoning(copyText)
            return true
          }
        )
      }
      if let expandText = step.expandText, let onExpandReasoning {
        let title = step.expandTitle ?? "Reasoning"
        actions.append(
          UIAccessibilityCustomAction(name: "View \(title) full screen") { _ in
            onExpandReasoning(title, expandText)
            return true
          }
        )
      }
    }
    accessibilityCustomActions = actions.isEmpty ? nil : actions
  }

  override func accessibilityActivate() -> Bool {
    guard let data = canvasView.data else { return false }
    if data.usesSummaryWrapper {
      onToggleWrapper?()
      return true
    }
    if let first = data.steps.first, first.isExpandable {
      onToggleStep?(first.stepID)
      return true
    }
    return false
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    guard recognizer.state == .ended,
      let data = canvasView.data
    else { return }
    let point = recognizer.location(in: canvasView)

    if data.usesSummaryWrapper,
      let headerRect = data.headerRect,
      headerRect.insetBy(dx: -4, dy: -4).contains(point)
    {
      onToggleWrapper?()
      return
    }

    for foldRow in data.foldRows where foldRow.headerRect.insetBy(dx: -4, dy: -3).contains(point) {
      onExpandFold?()
      return
    }

    for step in data.steps {
      if let copyRect = step.copyButtonRect,
        let copyText = step.copyText,
        copyRect.insetBy(dx: -4, dy: -4).contains(point)
      {
        UIPasteboard.general.string = copyText
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onCopyReasoning?(copyText)
        return
      }
      if let expandRect = step.expandButtonRect,
        let expandText = step.expandText,
        expandRect.insetBy(dx: -4, dy: -4).contains(point)
      {
        onExpandReasoning?(step.expandTitle ?? "Reasoning", expandText)
        return
      }
      if let expandText = step.expandText,
        step.detailExpandHitRects.contains(where: { $0.insetBy(dx: -4, dy: -4).contains(point) })
      {
        onExpandReasoning?(step.expandTitle ?? "Reasoning", expandText)
        return
      }
      for linkHit in step.detailLinkHitRects where linkHit.rect.insetBy(dx: -4, dy: -4).contains(point) {
        if let url = URL(string: linkHit.urlString) {
          onOpenURL?(url)
          return
        }
      }
      if step.isExpandable, step.headerRect.insetBy(dx: -4, dy: -3).contains(point) {
        onToggleStep?(step.stepID)
        return
      }
    }
  }
}

@MainActor
private final class ActivityTimelineCanvasView: ActivityCanvasView {
  private(set) var data: ActivityTimelineLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  func update(data: ActivityTimelineLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    motion = TimelineMotion(timeline: data, theme: theme)
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawActivityTimeline(
      data, in: context, theme: theme, motionActive: motionLayers.isActive
    ) {
      assetName, symbolRect, rgba, _, _ in
      let isRotatedChevron = (assetName == "timeline.chevron.down")
      let resolvedName = isRotatedChevron ? "timeline.chevron.right" : assetName
      guard let img = UIImage(named: resolvedName)?
        .withTintColor(rgba.uiColor, renderingMode: .alwaysOriginal)
      else { return }
      if isRotatedChevron {
        context.saveGState()
        context.translateBy(x: symbolRect.midX, y: symbolRect.midY)
        context.rotate(by: .pi * 0.5)
        img.draw(
          in: CGRect(
            x: -symbolRect.width * 0.5,
            y: -symbolRect.height * 0.5,
            width: symbolRect.width,
            height: symbolRect.height
          )
        )
        context.restoreGState()
      } else {
        img.draw(in: symbolRect)
      }
    }
  }
}

// MARK: - Message Actions Footer Cell

@MainActor
final class MessageActionsBlockCell: UICollectionViewCell, TranscriptBlockCellState {
  static let reuseIdentifier = "BYOKMessageActionsBlockCell"

  private static let iconSymbolConfig = UIImage.SymbolConfiguration(
    pointSize: 15,
    weight: .medium,
    scale: .medium
  )
  private static let failedRetrySymbolConfig = UIImage.SymbolConfiguration(
    pointSize: 12.5,
    weight: .semibold,
    scale: .medium
  )
  private static let sourcesSymbolConfig = UIImage.SymbolConfiguration(
    pointSize: 12,
    weight: .medium,
    scale: .medium
  )

  var configuredLayoutKey: LayoutKey?
  private let copyButton = AnimatedCopySymbolButton()
  private let retryButton = UIButton(type: .system)
  private let shareButton = UIButton(type: .system)
  private let sourcesButton = UIButton(type: .system)
  private let moreButton = UIButton(type: .system)

  private var data: MessageActionsLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var copiedResetTask: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    copyButton.addTarget(self, action: #selector(handleCopy), for: .touchUpInside)
    copyButton.accessibilityLabel = "Copy"
    contentView.addSubview(copyButton)

    retryButton.addTarget(self, action: #selector(handleRetry), for: .touchUpInside)
    retryButton.accessibilityLabel = "Retry"
    contentView.addSubview(retryButton)

    shareButton.addTarget(self, action: #selector(handleShare), for: .touchUpInside)
    shareButton.accessibilityLabel = "Share"
    contentView.addSubview(shareButton)

    sourcesButton.layer.cornerRadius = 14
    sourcesButton.layer.cornerCurve = .continuous
    sourcesButton.layer.borderWidth = 0.6
    sourcesButton.addTarget(self, action: #selector(handleSources), for: .touchUpInside)
    contentView.addSubview(sourcesButton)

    moreButton.showsMenuAsPrimaryAction = true
    moreButton.accessibilityLabel = "More"
    contentView.addSubview(moreButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }
    let bar = data.barRect
    let iconW: CGFloat = 34
    let iconH: CGFloat = 34
    let itemSpacing: CGFloat = 4
    let btnY = bar.midY - iconH * 0.5
    // Pull leading icon back so the SF Symbol glyph aligns with the message text edge above
    // (matching production `ChatComponents.assistantActions` `.padding(.leading, -9)`).
    var cursorX = max(4, bar.minX - 9)

    copyButton.frame = CGRect(x: cursorX, y: btnY, width: iconW, height: iconH)
    cursorX = copyButton.frame.maxX + itemSpacing

    if !retryButton.isHidden {
      let retryWidth: CGFloat = data.payload.isFailed
        ? max(58, ceil(retryButton.intrinsicContentSize.width))
        : iconW
      retryButton.frame = CGRect(x: cursorX, y: btnY, width: retryWidth, height: iconH)
      cursorX = retryButton.frame.maxX + itemSpacing
    }

    if !shareButton.isHidden {
      shareButton.frame = CGRect(x: cursorX, y: btnY, width: iconW, height: iconH)
      cursorX = shareButton.frame.maxX + itemSpacing
    }

    if !sourcesButton.isHidden {
      let pillHeight: CGFloat = 28
      let pillWidth = max(72, ceil(sourcesButton.intrinsicContentSize.width))
      sourcesButton.frame = CGRect(
        x: cursorX,
        y: bar.midY - pillHeight * 0.5,
        width: pillWidth,
        height: pillHeight
      )
      cursorX = sourcesButton.frame.maxX + itemSpacing
    }

    if !moreButton.isHidden {
      moreButton.frame = CGRect(x: cursorX, y: btnY, width: iconW, height: iconH)
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    interaction = .none
    copyButton.isHidden = true
    retryButton.isHidden = true
    shareButton.isHidden = true
    sourcesButton.isHidden = true
    moreButton.isHidden = true
    moreButton.menu = nil
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: MessageActionsLayoutData?,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.data = data
    self.theme = theme
    self.interaction = interaction

    guard let payload = data?.payload else {
      copyButton.isHidden = true
      retryButton.isHidden = true
      shareButton.isHidden = true
      sourcesButton.isHidden = true
      moreButton.isHidden = true
      moreButton.menu = nil
      return
    }

    let secondaryColor = theme.textSecondaryRGBA.uiColor
    let accentColor = theme.accentRGBA.uiColor
    let hasCopyableText = !payload.copyableMarkdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

    // 1. Copy icon button
    copyButton.isHidden = false
    copyButton.setSymbolImage(
      UIImage(systemName: "square.on.square", withConfiguration: Self.iconSymbolConfig),
      tintColor: secondaryColor
    )
    copyButton.isEnabled = hasCopyableText
    copyButton.alpha = hasCopyableText ? 1 : 0.35

    // 2. Retry button (accented "↻ Retry" on failed messages; icon-only otherwise)
    if payload.showRetry {
      retryButton.isHidden = false
      if payload.isFailed {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "arrow.clockwise", withConfiguration: Self.failedRetrySymbolConfig)
        config.imagePadding = 5
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        config.baseForegroundColor = accentColor
        var titleAttr = AttributedString("Retry")
        titleAttr.font = .systemFont(ofSize: 13.5, weight: .semibold)
        config.attributedTitle = titleAttr
        retryButton.configuration = config
      } else {
        retryButton.configuration = nil
        retryButton.setTitle(nil, for: .normal)
        retryButton.setImage(
          UIImage(systemName: "arrow.clockwise", withConfiguration: Self.iconSymbolConfig),
          for: .normal
        )
        retryButton.tintColor = secondaryColor
      }
      retryButton.isEnabled = payload.canRegenerate
      retryButton.alpha = payload.canRegenerate ? 1 : 0.35
    } else {
      retryButton.isHidden = true
    }

    // 3. Share icon button
    shareButton.isHidden = false
    shareButton.setTitle(nil, for: .normal)
    shareButton.setImage(
      UIImage(systemName: "square.and.arrow.up", withConfiguration: Self.iconSymbolConfig),
      for: .normal
    )
    shareButton.tintColor = secondaryColor
    shareButton.isEnabled = hasCopyableText
    shareButton.alpha = hasCopyableText ? 1 : 0.35

    // 4. Sources capsule (`globe` + `N Source(s)`)
    let sourceCount = payload.sources.count
    if sourceCount > 0 {
      sourcesButton.isHidden = false
      let label = "\(sourceCount) \(sourceCount == 1 ? "Source" : "Sources")"
      var config = UIButton.Configuration.plain()
      config.image = UIImage(systemName: "globe", withConfiguration: Self.sourcesSymbolConfig)
      config.imagePadding = 4
      config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10)
      config.baseForegroundColor = secondaryColor
      var titleAttr = AttributedString(label)
      titleAttr.font = .systemFont(ofSize: 12.5, weight: .medium)
      config.attributedTitle = titleAttr
      sourcesButton.configuration = config
      sourcesButton.backgroundColor = theme.surfaceRGBA.uiColor
      sourcesButton.layer.borderColor = theme.borderRGBA.cgColor
      sourcesButton.accessibilityLabel = "\(sourceCount) \(sourceCount == 1 ? "source" : "sources")"
    } else {
      sourcesButton.isHidden = true
    }

    // 5. More (`ellipsis`) native UIMenu
    let menuActions = buildMoreMenuActions(for: payload, hasCopyableText: hasCopyableText)
    if !menuActions.isEmpty {
      moreButton.isHidden = false
      moreButton.setImage(
        UIImage(systemName: "ellipsis", withConfiguration: Self.iconSymbolConfig),
        for: .normal
      )
      moreButton.tintColor = secondaryColor
      moreButton.menu = UIMenu(title: payload.timestampLabel ?? "", children: menuActions)
    } else {
      moreButton.isHidden = true
      moreButton.menu = nil
    }

    setNeedsLayout()
  }

  private func buildMoreMenuActions(
    for payload: TranscriptMessageActionPayload,
    hasCopyableText: Bool
  ) -> [UIAction] {
    var actions: [UIAction] = []
    let callbacks = interaction
    let messageID = payload.messageID

    if payload.canShowInfo, callbacks.onShowMessageInfo != nil {
      actions.append(
        UIAction(title: "Message Info", image: UIImage(systemName: "info.circle")) { _ in
          callbacks.onShowMessageInfo?(messageID)
        }
      )
    }

    if let reasoning = payload.copyableReasoning?.trimmingCharacters(in: .whitespacesAndNewlines),
      !reasoning.isEmpty
    {
      actions.append(
        UIAction(title: "Copy Reasoning", image: UIImage(systemName: "square.on.square")) { _ in
          UIPasteboard.general.string = reasoning
          UIImpactFeedbackGenerator(style: .light).impactOccurred()
          callbacks.onCopyReasoning?(reasoning)
        }
      )
    }

    if payload.canSaveToLibrary, callbacks.onSaveMessageToLibrary != nil {
      let saveAction = UIAction(
        title: "Save to Library",
        image: UIImage(systemName: "books.vertical"),
        attributes: hasCopyableText ? [] : [.disabled]
      ) { _ in
        callbacks.onSaveMessageToLibrary?(messageID)
      }
      actions.append(saveAction)
    }

    if payload.canSaveImages, callbacks.onSaveMessageImages != nil {
      actions.append(
        UIAction(title: "Save Images…", image: UIImage(systemName: "photo.on.rectangle")) { _ in
          callbacks.onSaveMessageImages?(messageID)
        }
      )
    }

    if payload.attachmentCount > 0, callbacks.onSaveMessageAttachments != nil {
      let title = payload.attachmentCount == 1
        ? "Save Attachment to Library"
        : "Save Attachments to Library (\(payload.attachmentCount))"
      actions.append(
        UIAction(title: title, image: UIImage(systemName: "paperclip")) { _ in
          callbacks.onSaveMessageAttachments?(messageID)
        }
      )
    }

    return actions
  }

  @objc private func handleCopy() {
    guard let payload = data?.payload, !payload.copyableMarkdown.isEmpty else { return }
    UIPasteboard.general.string = payload.copyableMarkdown
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    interaction.onCopyMessage?(payload.messageID, payload.copyableMarkdown)

    copyButton.setSymbolImage(
      UIImage(systemName: "checkmark", withConfiguration: Self.iconSymbolConfig),
      tintColor: theme.accentRGBA.uiColor,
      animated: true
    )
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copyButton.setSymbolImage(
        UIImage(systemName: "square.on.square", withConfiguration: Self.iconSymbolConfig),
        tintColor: self.theme.textSecondaryRGBA.uiColor,
        animated: true
      )
    }
  }

  @objc private func handleRetry() {
    guard let payload = data?.payload, payload.canRegenerate else { return }
    interaction.onRegenerateMessage?(payload.messageID)
  }

  @objc private func handleShare() {
    guard let payload = data?.payload, !payload.copyableMarkdown.isEmpty else { return }
    interaction.onShareMessage?(payload.messageID, payload.copyableMarkdown)
  }

  @objc private func handleSources() {
    guard let payload = data?.payload, !payload.sources.isEmpty else { return }
    interaction.onOpenSources?(payload.messageID, payload.sources)
  }
}

// MARK: - Mermaid Diagram Cell

@MainActor
final class MermaidDiagramBlockCell: UICollectionViewCell, TranscriptBlockCellState {
  static let reuseIdentifier = "BYOKMermaidDiagramBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let cardView = UIView()
  private let headerView = UIView()
  private let headerSeparator = UIView()
  private let titleLabel = UILabel()
  private let sourceToggleButton = UIButton(type: .system)
  private let expandButton = UIButton(type: .system)
  private let copyButton = UIButton(type: .system)
  private let canvasView = MermaidDiagramCanvasView()

  private var data: MermaidDiagramLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleSource: (() -> Void)?
  private var onExpand: (@Sendable @MainActor (String) -> Void)?
  private var onCopyCode: (@Sendable @MainActor (String) -> Void)?
  private var copiedResetTask: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    cardView.layer.cornerRadius = 11
    cardView.layer.cornerCurve = .continuous
    cardView.layer.borderWidth = 0.5
    cardView.clipsToBounds = true
    contentView.addSubview(cardView)

    cardView.addSubview(headerView)
    headerView.addSubview(titleLabel)
    headerView.addSubview(sourceToggleButton)
    headerView.addSubview(expandButton)
    headerView.addSubview(copyButton)
    cardView.addSubview(headerSeparator)

    titleLabel.font = .monospacedSystemFont(ofSize: 11.5, weight: .medium)
    titleLabel.text = "mermaid"

    sourceToggleButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
    sourceToggleButton.addTarget(self, action: #selector(handleToggleSource), for: .touchUpInside)

    expandButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
    expandButton.setTitle("Zoom", for: .normal)
    expandButton.addTarget(self, action: #selector(handleExpand), for: .touchUpInside)

    copyButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
    copyButton.setTitle("Copy", for: .normal)
    copyButton.addTarget(self, action: #selector(handleCopy), for: .touchUpInside)

    canvasView.isOpaque = true
    let tap = UITapGestureRecognizer(target: self, action: #selector(handleExpand))
    canvasView.addGestureRecognizer(tap)
    cardView.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }
    cardView.frame = data.cardRect
    let width = data.cardRect.width
    headerView.frame = CGRect(x: 0, y: 0, width: width, height: data.headerHeight)
    headerSeparator.frame = CGRect(x: 0, y: data.headerHeight - 0.5, width: width, height: 0.5)

    let copyW: CGFloat = 48
    let zoomW: CGFloat = 46
    let srcW: CGFloat = 56
    let rightPad: CGFloat = 8
    copyButton.frame = CGRect(x: width - rightPad - copyW, y: 0, width: copyW, height: data.headerHeight)
    expandButton.frame = CGRect(x: copyButton.frame.minX - zoomW - 2, y: 0, width: zoomW, height: data.headerHeight)
    sourceToggleButton.frame = CGRect(x: expandButton.frame.minX - srcW - 2, y: 0, width: srcW, height: data.headerHeight)
    titleLabel.frame = CGRect(
      x: 12,
      y: 0,
      width: max(sourceToggleButton.frame.minX - 18, 40),
      height: data.headerHeight
    )

    canvasView.frame = CGRect(
      x: 0,
      y: data.headerHeight,
      width: width,
      height: data.contentRect.height
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    cardView.isHidden = true
    onToggleSource = nil
    onExpand = nil
    onCopyCode = nil
    copyButton.setTitle("Copy", for: .normal)
    canvasView.update(data: nil, theme: .defaultLight)
    accessibilityLabel = nil
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: MermaidDiagramLayoutData?,
    theme: TranscriptTheme,
    onToggleSource: (() -> Void)?,
    onExpand: (@Sendable @MainActor (String) -> Void)?,
    onCopyCode: (@Sendable @MainActor (String) -> Void)?
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.data = data
    self.theme = theme
    self.onToggleSource = onToggleSource
    self.onExpand = onExpand
    self.onCopyCode = onCopyCode
    cardView.isHidden = (data == nil)

    cardView.backgroundColor = theme.surfaceRGBA.uiColor
    cardView.layer.borderColor = theme.borderRGBA.withAlpha(0.75).cgColor
    headerView.backgroundColor = theme.surfaceRGBA.uiColor
    headerSeparator.backgroundColor = theme.borderRGBA.withAlpha(0.6).uiColor
    titleLabel.textColor = theme.textSecondaryRGBA.uiColor

    let activeColor = theme.accentRGBA.uiColor
    let mutedColor = theme.textSecondaryRGBA.uiColor
    let showingSource = data?.isShowingSource ?? false
    sourceToggleButton.setTitle(showingSource ? "Diagram" : "Source", for: .normal)
    sourceToggleButton.setTitleColor(showingSource ? activeColor : mutedColor, for: .normal)
    expandButton.setTitleColor(mutedColor, for: .normal)
    copyButton.setTitle("Copy", for: .normal)
    copyButton.setTitleColor(mutedColor, for: .normal)

    canvasView.update(data: data, theme: theme)
    isAccessibilityElement = false
    canvasView.isAccessibilityElement = data != nil
    canvasView.accessibilityLabel = "Mermaid diagram. Double tap to zoom."
    setNeedsLayout()
  }

  @objc private func handleToggleSource() {
    onToggleSource?()
  }

  @objc private func handleExpand() {
    guard let source = data?.source, !source.isEmpty else { return }
    onExpand?(source)
  }

  @objc private func handleCopy() {
    guard let source = data?.source else { return }
    UIPasteboard.general.string = source
    onCopyCode?(source)
    UIView.transition(with: copyButton, duration: 0.18, options: .transitionCrossDissolve) {
      self.copyButton.setTitle("Copied", for: .normal)
      self.copyButton.setTitleColor(self.theme.accentRGBA.uiColor, for: .normal)
    }
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      UIView.transition(with: self.copyButton, duration: 0.18, options: .transitionCrossDissolve) {
        self.copyButton.setTitle("Copy", for: .normal)
        self.copyButton.setTitleColor(self.theme.textSecondaryRGBA.uiColor, for: .normal)
      }
    }
  }
}

@MainActor
private final class MermaidDiagramCanvasView: CrispCanvasView {
  private var data: MermaidDiagramLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  func update(data: MermaidDiagramLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawMermaidDiagramBody(data, in: context, theme: theme)
  }
}

// MARK: - Inline Image Cell (Remote URL & Base64 `data:image/`)

@MainActor
final class InlineImageBlockCell: UICollectionViewCell, TranscriptBlockCellState, UIContextMenuInteractionDelegate {
  static let reuseIdentifier = "BYOKInlineImageBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let canvasView = InlineImageCanvasView()
  private var interaction: TranscriptInteraction = .none
  private var onRetry: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    canvasView.frame = contentView.bounds
    canvasView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)

    let contextMenu = UIContextMenuInteraction(delegate: self)
    canvasView.addInteraction(contextMenu)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    let target = contentView.bounds
    if canvasView.frame != target {
      canvasView.frame = target
      canvasView.setNeedsDisplay()
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    interaction = .none
    onRetry = nil
    canvasView.update(data: nil, theme: .defaultLight)
    accessibilityLabel = nil
    accessibilityHint = nil
  }

  func configure(
    data: InlineImageLayoutData?,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction,
    onRetry: (() -> Void)? = nil
  ) {
    self.interaction = interaction
    self.onRetry = onRetry
    ensureLayoutMatchesBounds()
    canvasView.update(data: data, theme: theme)
    setNeedsLayout()
    isAccessibilityElement = data != nil
    accessibilityLabel = data?.altText ?? (data?.isFailed == true ? "Image unavailable" : "Image")
    if data?.renderedImage != nil {
      accessibilityHint = "Double tap to view full screen"
    } else if data?.isFailed == true {
      accessibilityHint = "Double tap to retry"
    } else {
      accessibilityHint = nil
    }
    accessibilityTraits = [.image]
    if let data, data.renderedImage != nil {
      let urlString = data.urlString
      let altText = data.altText
      let callbacks = interaction
      var actions: [UIAccessibilityCustomAction] = []
      if let open = callbacks.onOpenInlineImage {
        actions.append(UIAccessibilityCustomAction(name: "Open Preview") { _ in
          open(urlString, altText)
          return true
        })
      }
      if let copy = callbacks.onCopyInlineImage {
        actions.append(UIAccessibilityCustomAction(name: "Copy Image") { _ in
          copy(urlString)
          return true
        })
      }
      if let save = callbacks.onSaveInlineImage {
        actions.append(UIAccessibilityCustomAction(name: "Save Image") { _ in
          save(urlString)
          return true
        })
      }
      accessibilityCustomActions = actions.isEmpty ? nil : actions
    } else {
      accessibilityCustomActions = nil
    }
  }

  override func accessibilityActivate() -> Bool {
    guard let data = canvasView.data else { return false }
    if data.renderedImage != nil, let open = interaction.onOpenInlineImage {
      open(data.urlString, data.altText)
      return true
    }
    if data.isFailed, let onRetry {
      onRetry()
      return true
    }
    return false
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    guard recognizer.state == .ended, let data = canvasView.data else { return }
    let point = recognizer.location(in: canvasView)
    guard data.cardRect.contains(point) else { return }
    if data.renderedImage != nil {
      interaction.onOpenInlineImage?(data.urlString, data.altText)
    } else if data.isFailed {
      onRetry?()
    }
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard let data = canvasView.data,
      data.renderedImage != nil,
      data.cardRect.contains(location)
    else { return nil }
    let urlString = data.urlString
    let altText = data.altText
    let callbacks = self.interaction

    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
      var actions: [UIAction] = []
      if callbacks.onOpenInlineImage != nil {
        actions.append(
          UIAction(
            title: "Open Preview",
            image: UIImage(systemName: "arrow.up.left.and.arrow.down.right")
          ) { _ in
            callbacks.onOpenInlineImage?(urlString, altText)
          }
        )
      }
      if callbacks.onCopyInlineImage != nil {
        actions.append(
          UIAction(title: "Copy Image", image: UIImage(systemName: "doc.on.doc")) { _ in
            callbacks.onCopyInlineImage?(urlString)
          }
        )
      }
      if callbacks.onSaveInlineImage != nil {
        actions.append(
          UIAction(title: "Save Image", image: UIImage(systemName: "square.and.arrow.down")) { _ in
            callbacks.onSaveInlineImage?(urlString)
          }
        )
      }
      return actions.isEmpty ? nil : UIMenu(title: "", children: actions)
    }
  }
}

@MainActor
private final class InlineImageCanvasView: CrispCanvasView {
  private(set) var data: InlineImageLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  func update(data: InlineImageLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawInlineImage(data, in: context, theme: theme)
  }
}

// MARK: - Attachment Strip Cell (User & Assistant Messages)

@MainActor
final class AttachmentStripBlockCell: UICollectionViewCell, TranscriptBlockCellState, UIContextMenuInteractionDelegate {
  static let reuseIdentifier = "BYOKAttachmentStripBlockCell"

  var configuredLayoutKey: LayoutKey?
  private let scrollView = UIScrollView()
  private let canvasView = AttachmentStripCanvasView()
  private var data: AttachmentStripLayoutData?
  private var messageID: String = ""
  private var interaction: TranscriptInteraction = .none

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear

    scrollView.backgroundColor = .clear
    scrollView.showsHorizontalScrollIndicator = false
    scrollView.showsVerticalScrollIndicator = false
    scrollView.alwaysBounceVertical = false
    scrollView.alwaysBounceHorizontal = false
    scrollView.isDirectionalLockEnabled = true
    scrollView.clipsToBounds = true
    contentView.addSubview(scrollView)

    canvasView.backgroundColor = .clear
    canvasView.isOpaque = false
    scrollView.addSubview(canvasView)

    let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    tap.cancelsTouchesInView = false
    canvasView.addGestureRecognizer(tap)

    let contextMenu = UIContextMenuInteraction(delegate: self)
    canvasView.addInteraction(contextMenu)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data else { return }
    scrollView.frame = data.stripRect
    scrollView.isScrollEnabled = data.contentWidth > data.stripRect.width + 1
    scrollView.contentSize = CGSize(width: data.contentWidth, height: data.contentHeight)
    canvasView.frame = CGRect(
      x: 0,
      y: 0,
      width: data.contentWidth,
      height: data.contentHeight
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    data = nil
    messageID = ""
    interaction = .none
    scrollView.isHidden = true
    scrollView.contentOffset = .zero
    canvasView.update(data: nil, theme: .defaultLight)
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: AttachmentStripLayoutData?,
    messageID: String,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction
  ) {
    self.data = data
    self.messageID = messageID
    self.interaction = interaction
    scrollView.isHidden = (data == nil)
    canvasView.update(data: data, theme: theme)
    if let data, !data.tiles.isEmpty {
      let names = data.tiles.map { tile in
        let kind = tile.item.isImage ? "Image" : "File"
        return "\(tile.item.filename) (\(kind))"
      }.joined(separator: ", ")
      isAccessibilityElement = true
      accessibilityLabel = "Attachments: \(names)"
      accessibilityTraits = [.button]
      let currentMsgID = messageID
      let callbacks = interaction
      var actions: [UIAccessibilityCustomAction] = []
      for tile in data.tiles {
        let attachmentID = tile.item.id
        if let open = callbacks.onOpenAttachment {
          actions.append(
            UIAccessibilityCustomAction(name: "Preview \(tile.item.filename)") { _ in
              open(currentMsgID, attachmentID)
              return true
            }
          )
        }
        if let save = callbacks.onSaveAttachmentToLibrary {
          actions.append(
            UIAccessibilityCustomAction(name: "Save \(tile.item.filename) to Library") { _ in
              save(currentMsgID, attachmentID)
              return true
            }
          )
        }
      }
      accessibilityCustomActions = actions.isEmpty ? nil : actions
    } else {
      isAccessibilityElement = false
      accessibilityLabel = nil
      accessibilityCustomActions = nil
    }
    setNeedsLayout()
  }

  override func accessibilityActivate() -> Bool {
    guard let first = data?.tiles.first, let open = interaction.onOpenAttachment else {
      return false
    }
    open(messageID, first.item.id)
    return true
  }

  @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
    guard recognizer.state == .ended,
      let data
    else { return }
    let point = recognizer.location(in: canvasView)
    for tile in data.tiles where tile.frame.contains(point) {
      interaction.onOpenAttachment?(messageID, tile.item.id)
      return
    }
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard let data,
      let tile = data.tiles.first(where: { $0.frame.contains(location) })
    else { return nil }
    let currentMessageID = messageID
    let attachmentID = tile.item.id
    let callbacks = self.interaction

    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
      var actions: [UIAction] = []
      if callbacks.onOpenAttachment != nil {
        actions.append(
          UIAction(title: "Preview", image: UIImage(systemName: "eye")) { _ in
            callbacks.onOpenAttachment?(currentMessageID, attachmentID)
          }
        )
      }
      if callbacks.onSaveAttachmentToLibrary != nil {
        actions.append(
          UIAction(title: "Save to Library", image: UIImage(systemName: "books.vertical")) { _ in
            callbacks.onSaveAttachmentToLibrary?(currentMessageID, attachmentID)
          }
        )
      }
      return actions.isEmpty ? nil : UIMenu(title: "", children: actions)
    }
  }
}

@MainActor
private final class AttachmentStripCanvasView: CrispCanvasView {
  private var data: AttachmentStripLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  func update(data: AttachmentStripLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let data, let context = UIGraphicsGetCurrentContext() else { return }
    CoreTextBlockDrawer.drawAttachmentStrip(data, in: context, theme: theme)
  }
}

// MARK: - Sandboxed HTML/SVG Artifact WebView (Lazy, Non-Persistent, Strict CSP)

@MainActor
private final class IOSSandboxedArtifactWebView: UIView, WKNavigationDelegate {
  private struct LoadKey: Equatable {
    let content: String
    let kind: ArtifactPreviewKind
    let isDark: Bool
  }

  private var webView: WKWebView?
  private var activeKind: ArtifactPreviewKind?
  private var lastKey: LoadKey?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    clipsToBounds = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    webView?.frame = bounds
  }

  func load(
    content: String,
    kind: ArtifactPreviewKind,
    isDark: Bool,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.onOpenURL = onOpenURL
    if webView == nil || activeKind != kind {
      webView?.stopLoading()
      webView?.navigationDelegate = nil
      webView?.removeFromSuperview()

      let config = WKWebViewConfiguration()
      config.websiteDataStore = .nonPersistent()
      config.preferences.javaScriptCanOpenWindowsAutomatically = false
      config.defaultWebpagePreferences.allowsContentJavaScript = (kind == .html)

      let created = WKWebView(frame: bounds, configuration: config)
      created.navigationDelegate = self
      created.isOpaque = false
      created.backgroundColor = .clear
      created.scrollView.backgroundColor = .clear
      // Disable vertical scrolling inline so `UICollectionView` touch flings stay uninterrupted.
      created.scrollView.isScrollEnabled = false
      created.scrollView.bounces = false
      created.accessibilityLabel = kind == .svg ? "SVG preview" : "HTML preview"
      addSubview(created)
      webView = created
      activeKind = kind
      lastKey = nil
    }

    let key = LoadKey(content: content, kind: kind, isDark: isDark)
    guard lastKey != key, let webView else { return }
    lastKey = key
    let html = ArtifactPreviewSupport.sandboxedDocument(for: content, kind: kind, isDark: isDark)
    webView.loadHTMLString(html, baseURL: nil)
  }

  func stopLoadingIfNeeded() {
    webView?.stopLoading()
  }

  func resetForReuse() {
    webView?.stopLoading()
    lastKey = nil
    onOpenURL = nil
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction
  ) async -> WKNavigationActionPolicy {
    if navigationAction.navigationType == .other,
      navigationAction.request.url?.absoluteString == "about:blank"
    {
      return .allow
    }
    if navigationAction.navigationType == .linkActivated,
      let url = navigationAction.request.url,
      ArtifactPreviewSupport.isValidBrowsableURL(url)
    {
      if let onOpenURL {
        onOpenURL(url)
      } else {
        _ = await UIApplication.shared.open(url)
      }
    }
    return .cancel
  }
}

// MARK: - Hosted Interactive SwiftUI Card Cell (MCP Approvals & Elicitations)

@MainActor
final class InteractiveCardBlockCell: UICollectionViewCell, TranscriptBlockCellState {
  static let reuseIdentifier = "BYOKInteractiveCardBlockCell"

  var configuredLayoutKey: LayoutKey?
  private var hostingController: UIHostingController<AnyView>?
  private var data: InteractiveCardLayoutData?
  private var configuredCardID: String?
  private var configuredRevision: UInt64?
  private var lastReportedHeight: CGFloat = 0
  private var onMeasuredHeight: ((String, CGFloat) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let data, let hostView = hostingController?.view else { return }
    hostView.frame = data.cardRect
    measureAndReportHeightIfNeeded(for: data)
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    configuredLayoutKey = nil
    data = nil
    configuredCardID = nil
    configuredRevision = nil
    lastReportedHeight = 0
    onMeasuredHeight = nil
    hostingController?.rootView = AnyView(EmptyView())
    hostingController?.view.isHidden = true
  }

  func isTouchInsideHostedContent(_ touch: UITouch) -> Bool {
    guard let hostView = hostingController?.view, !hostView.isHidden else { return false }
    return touch.view?.isDescendant(of: hostView) == true
  }

  func ensureLayoutMatchesBounds() {
    if contentView.frame != bounds {
      contentView.frame = bounds
    }
    if data != nil {
      setNeedsLayout()
      layoutIfNeeded()
    }
  }

  func configure(
    data: InteractiveCardLayoutData?,
    cardView: AnyView?,
    parentController: UIViewController?,
    onMeasuredHeight: ((String, CGFloat) -> Void)?
  ) {
    self.data = data
    self.onMeasuredHeight = onMeasuredHeight

    guard let data, let cardView else {
      configuredCardID = nil
      configuredRevision = nil
      hostingController?.rootView = AnyView(EmptyView())
      hostingController?.view.isHidden = true
      return
    }

    let cardID = data.cardID
    let wrapped = AnyView(
      cardView
        .id(cardID)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { proxy in
          proxy.size.height
        } action: { [weak self] newHeight in
          guard let self, newHeight > 10, newHeight.isFinite else { return }
          let rounded = ceil(newHeight)
          guard abs(rounded - self.lastReportedHeight) > 1.5 else { return }
          self.lastReportedHeight = rounded
          self.onMeasuredHeight?(cardID, rounded)
        }
    )

    if let existing = hostingController {
      if configuredCardID != data.cardID || configuredRevision != data.revision {
        existing.rootView = wrapped
        configuredCardID = data.cardID
        configuredRevision = data.revision
        lastReportedHeight = data.cardRect.height
      }
      existing.view.isHidden = false
    } else {
      let host = UIHostingController(rootView: wrapped)
      host.view.backgroundColor = .clear
      host.sizingOptions = []
      if let parentController {
        parentController.addChild(host)
        contentView.addSubview(host.view)
        host.didMove(toParent: parentController)
      } else {
        contentView.addSubview(host.view)
      }
      hostingController = host
      configuredCardID = data.cardID
      configuredRevision = data.revision
      lastReportedHeight = data.cardRect.height
    }

    setNeedsLayout()
  }

  private func measureAndReportHeightIfNeeded(for data: InteractiveCardLayoutData) {
    guard let host = hostingController, data.cardRect.width > 40 else { return }
    let fitting = host.sizeThatFits(
      in: CGSize(width: data.cardRect.width, height: UIView.layoutFittingExpandedSize.height)
    )
    let measured = ceil(fitting.height)
    guard measured > 10, measured.isFinite,
      abs(measured - data.cardRect.height) > 1.5,
      abs(measured - lastReportedHeight) > 1.5
    else { return }
    lastReportedHeight = measured
    let cardID = data.cardID
    Task { @MainActor [weak self] in
      self?.onMeasuredHeight?(cardID, measured)
    }
  }
}
#endif
