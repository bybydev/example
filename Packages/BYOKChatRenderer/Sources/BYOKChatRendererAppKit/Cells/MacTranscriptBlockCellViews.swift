#if canImport(AppKit)
import AppKit
import BYOKChatRendererCore
import QuartzCore
import SwiftUI
import WebKit

private extension RGBA {
  var nsColor: NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
  }
}

/// Optional search-highlight update hook on searchable AppKit transcript cells so updating
/// in-conversation find matches redraws visible rows in O(visible) with zero layout work.
@MainActor
protocol MacTranscriptSearchHighlightableCell: AnyObject {
  func applySearchContext(_ context: TranscriptBlockSearchContext)
}

/// Base cell view that centers a `maxContentWidth` column inside a full-width `NSTableView` row.
@MainActor
class MacCenteredBlockCellView: NSTableCellView {
  let contentContainer = MacFlippedView()
  var maxContentWidth: CGFloat = 740 {
    didSet {
      if abs(maxContentWidth - oldValue) > 0.5 {
        needsLayout = true
      }
    }
  }

  override var isFlipped: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    addSubview(contentContainer)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    let width = min(bounds.width, maxContentWidth)
    let originX = max(0, ((bounds.width - width) * 0.5).rounded(.down))
    let target = NSRect(x: originX, y: 0, width: width, height: bounds.height)
    if contentContainer.frame != target {
      contentContainer.frame = target
    }
  }
}

@MainActor
final class MacFlippedView: NSView {
  override var isFlipped: Bool { true }
}

/// Base canvas view for macOS CoreText/CoreGraphics cells that pins layer placement to
/// `.topLeft` (preventing axis stretching) and redraws cleanly whenever frame size changes.
@MainActor
private class MacCrispCanvasView: NSView {
  override var isFlipped: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    layerContentsRedrawPolicy = .onSetNeedsDisplay
    layerContentsPlacement = .topLeft
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func setFrameSize(_ newSize: NSSize) {
    let changed = frame.size != newSize
    super.setFrameSize(newSize)
    if changed {
      needsDisplay = true
    }
  }
}

private extension Notification.Name {
  static let byokMacTranscriptSelectionDidBegin = Notification.Name(
    "byokchat.mac.transcriptSelectionDidBegin"
  )
}

/// Reusable direct CoreText selection state for macOS canvas views (Phase 1 Section 13.2).
/// Supports drag selection, double-click word selection, triple-click paragraph selection,
/// `⌘C` / `⌘A`, and right-click context menus with zero `NSTextView` overlay overhead.
@MainActor
private struct MacCoreTextSelectionState {
  var selectedRange = NSRange(location: 0, length: 0)
  var anchorIndex: Int?
  var isDragging = false

  var hasSelection: Bool { selectedRange.length > 0 }

  mutating func clear() {
    selectedRange = NSRange(location: 0, length: 0)
    anchorIndex = nil
    isDragging = false
  }

  mutating func begin(
    at point: CGPoint,
    clickCount: Int,
    frame: SendableCTFrame,
    textOrigin: CGPoint,
    plainText: String
  ) {
    guard let idx = CoreTextSelectionGeometry.characterIndex(
      at: point,
      in: frame,
      textOrigin: textOrigin
    ) else {
      clear()
      return
    }
    if clickCount >= 3 {
      selectedRange = CoreTextSelectionGeometry.paragraphRange(at: idx, in: plainText)
      anchorIndex = selectedRange.location
      isDragging = false
    } else if clickCount == 2 {
      selectedRange = CoreTextSelectionGeometry.wordRange(at: idx, in: plainText)
      anchorIndex = selectedRange.location
      isDragging = false
    } else {
      anchorIndex = idx
      selectedRange = NSRange(location: idx, length: 0)
      isDragging = true
    }
  }

  mutating func drag(
    to point: CGPoint,
    frame: SendableCTFrame,
    textOrigin: CGPoint
  ) {
    guard isDragging,
      let anchor = anchorIndex,
      let current = CoreTextSelectionGeometry.characterIndex(
        at: point,
        in: frame,
        textOrigin: textOrigin
      )
    else { return }
    let start = min(anchor, current)
    let end = max(anchor, current)
    selectedRange = NSRange(location: start, length: end - start)
  }

  mutating func endDrag() {
    isDragging = false
  }

  mutating func selectAll(in plainText: String) {
    selectedRange = NSRange(location: 0, length: (plainText as NSString).length)
    anchorIndex = 0
    isDragging = false
  }

  func rects(in frame: SendableCTFrame, textOrigin: CGPoint) -> [CGRect] {
    guard selectedRange.length > 0 else { return [] }
    return CoreTextSelectionGeometry.selectionRects(
      for: selectedRange,
      in: frame,
      textOrigin: textOrigin
    )
  }

  func selectedString(in plainText: String) -> String {
    CoreTextSelectionGeometry.substring(in: selectedRange, of: plainText)
  }
}

// MARK: - Prose Cell

@MainActor
final class MacProseCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacProseCell")

  private let canvasView = MacProseCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(data: nil, theme: .defaultLight, onOpenURL: nil, onSelectFootnote: nil)
  }

  func configure(
    data: ProseLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(
      data: data,
      theme: theme,
      onOpenURL: onOpenURL,
      onSelectFootnote: onSelectFootnote
    )
    needsLayout = true
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }
}

@MainActor
private final class MacProseCanvasView: MacCrispCanvasView {
  private var data: ProseLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: ProseLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    let cleanText = data?.plainText.replacingOccurrences(of: "\u{FFFC}", with: "") ?? ""
    setAccessibilityElement(!cleanText.isEmpty)
    setAccessibilityRole(.staticText)
    setAccessibilityTitle(data?.isHeadingOnly == true ? "Heading" : nil)
    setAccessibilityValue(cleanText)
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = selection.rects(in: data.frame, textOrigin: data.textOrigin)
    CoreTextBlockDrawer.drawProse(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: rects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let data else {
      super.mouseDown(with: event)
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    let point = convert(event.locationInWindow, from: nil)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: data.frame,
      textOrigin: data.textOrigin,
      plainText: data.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let data else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: data.frame, textOrigin: data.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    guard let data else {
      super.mouseUp(with: event)
      return
    }
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    for chip in data.inlineCitationChips where chip.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in data.footnoteHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      onSelectFootnote?(hit.identifier)
      return
    }
    for hit in data.linkHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let data else { return }
    let text = selection.hasSelection
      ? selection.selectedString(in: data.plainText)
      : data.plainText.replacingOccurrences(of: "\u{FFFC}", with: "")
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let data else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: data.plainText)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard data != nil else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Block Text",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let selectAllItem = NSMenuItem(
      title: "Select All",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - GFM Callout Cell

@MainActor
final class MacCalloutCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacCalloutCell")

  private let canvasView = MacCalloutCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(data: nil, theme: .defaultLight, onOpenURL: nil, onSelectFootnote: nil)
  }

  func configure(
    data: CalloutLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(
      data: data,
      theme: theme,
      onOpenURL: onOpenURL,
      onSelectFootnote: onSelectFootnote
    )
    needsLayout = true
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }
}

@MainActor
private final class MacCalloutCanvasView: MacCrispCanvasView {
  private var data: CalloutLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: CalloutLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    if let data {
      let bodyText = data.body?.plainText
        .replacingOccurrences(of: "\u{FFFC}", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      setAccessibilityElement(true)
      setAccessibilityRole(.staticText)
      setAccessibilityLabel(data.kind.displayTitle)
      setAccessibilityValue(bodyText.isEmpty ? data.kind.displayTitle : "\(data.kind.displayTitle): \(bodyText)")
    } else {
      setAccessibilityElement(false)
      setAccessibilityLabel(nil)
      setAccessibilityValue(nil)
    }
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = data.body.map { selection.rects(in: $0.frame, textOrigin: $0.textOrigin) } ?? []
    CoreTextBlockDrawer.drawCallout(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: rects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let body = data?.body else {
      super.mouseDown(with: event)
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    let point = convert(event.locationInWindow, from: nil)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: body.frame,
      textOrigin: body.textOrigin,
      plainText: body.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let body = data?.body else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: body.frame, textOrigin: body.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    guard let body = data?.body else {
      super.mouseUp(with: event)
      return
    }
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    for chip in body.inlineCitationChips where chip.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in body.footnoteHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      onSelectFootnote?(hit.identifier)
      return
    }
    for hit in body.linkHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let body = data?.body else { return }
    let text = selection.hasSelection
      ? selection.selectedString(in: body.plainText)
      : body.plainText.replacingOccurrences(of: "\u{FFFC}", with: "")
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let body = data?.body else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: body.plainText)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard data?.body != nil else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Callout Text",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let selectAllItem = NSMenuItem(
      title: "Select All",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - Collapsible `<details>` Cell

@MainActor
final class MacDetailsCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacDetailsCell")

  private let canvasView = MacDetailsCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(
      data: nil,
      theme: .defaultLight,
      onToggleExpand: nil,
      onOpenURL: nil,
      onSelectFootnote: nil
    )
  }

  func configure(
    data: DetailsLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onToggleExpand: (() -> Void)?,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)? = nil
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(
      data: data,
      theme: theme,
      onToggleExpand: onToggleExpand,
      onOpenURL: onOpenURL,
      onSelectFootnote: onSelectFootnote
    )
    needsLayout = true
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }
}

@MainActor
private final class MacDetailsCanvasView: MacCrispCanvasView {
  private var data: DetailsLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleExpand: (() -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onSelectFootnote: ((String) -> Void)?
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedSummaryHighlights: [TranscriptFindHighlight] = []
  private var cachedBodyHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: DetailsLayoutData?,
    theme: TranscriptTheme,
    onToggleExpand: (() -> Void)?,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?,
    onSelectFootnote: ((String) -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onToggleExpand = onToggleExpand
    self.onOpenURL = onOpenURL
    self.onSelectFootnote = onSelectFootnote
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    if let data {
      let bodyText = data.isExpanded
        ? (data.body?.plainText.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        : ""
      setAccessibilityElement(true)
      setAccessibilityRole(.button)
      setAccessibilityLabel("\(data.summary), \(data.isExpanded ? "expanded" : "collapsed")")
      setAccessibilityValue(bodyText)
    } else {
      setAccessibilityElement(false)
      setAccessibilityLabel(nil)
      setAccessibilityValue(nil)
    }
    window?.invalidateCursorRects(for: self)
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  override func accessibilityPerformPress() -> Bool {
    guard let onToggleExpand else { return false }
    onToggleExpand()
    return true
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    if let data {
      addCursorRect(data.headerRect, cursor: .pointingHand)
      if let body = data.body {
        let bodyRect = CGRect(
          x: data.cardRect.minX,
          y: data.headerRect.maxY,
          width: data.cardRect.width,
          height: max(0, data.cardRect.maxY - data.headerRect.maxY)
        )
        if !body.plainText.isEmpty && bodyRect.height > 1 {
          addCursorRect(bodyRect, cursor: .iBeam)
        }
      }
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = data.body.map { selection.rects(in: $0.frame, textOrigin: $0.textOrigin) } ?? []
    CoreTextBlockDrawer.drawDetails(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: rects,
      summaryFindHighlights: cachedSummaryHighlights,
      bodyFindHighlights: cachedBodyHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let data else {
      super.mouseDown(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    if data.headerRect.contains(point) {
      selection.clear()
      needsDisplay = true
      return
    }
    guard let body = data.body else { return }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: body.frame,
      textOrigin: body.textOrigin,
      plainText: body.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let body = data?.body else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: body.frame, textOrigin: body.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    guard let data else {
      super.mouseUp(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    if data.headerRect.contains(point) {
      onToggleExpand?()
      return
    }
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    if let body = data.body {
      for chip in body.inlineCitationChips where chip.rect.insetBy(dx: -3, dy: -3).contains(point) {
        if let url = URL(string: chip.urlString) {
          onOpenURL?(url)
          return
        }
      }
      for hit in body.footnoteHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
        onSelectFootnote?(hit.identifier)
        return
      }
      for hit in body.linkHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
        if let url = URL(string: hit.urlString) {
          onOpenURL?(url)
          return
        }
      }
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let data else { return }
    let text: String
    if let body = data.body, selection.hasSelection {
      text = selection.selectedString(in: body.plainText)
    } else if let body = data.body {
      text = body.plainText.replacingOccurrences(of: "\u{FFFC}", with: "")
    } else {
      text = data.summary
    }
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let body = data?.body else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: body.plainText)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard data != nil else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Details Text",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    if data?.body != nil {
      let selectAllItem = NSMenuItem(
        title: "Select All",
        action: #selector(selectAll(_:)),
        keyEquivalent: "a"
      )
      selectAllItem.target = self
      menu.addItem(selectAllItem)
    }
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - Footnotes Cell

@MainActor
final class MacFootnotesCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacFootnotesCell")

  private let canvasView = MacFootnotesCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(data: nil, theme: .defaultLight, onOpenURL: nil)
  }

  func configure(
    data: FootnotesLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(data: data, theme: theme, onOpenURL: onOpenURL)
    needsLayout = true
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }
}

@MainActor
private final class MacFootnotesCanvasView: MacCrispCanvasView {
  private var data: FootnotesLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: FootnotesLayoutData?,
    theme: TranscriptTheme,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onOpenURL = onOpenURL
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    let cleanText = data?.prose.plainText
      .replacingOccurrences(of: "\u{FFFC}", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    setAccessibilityElement(!cleanText.isEmpty)
    setAccessibilityRole(.staticText)
    setAccessibilityLabel(cleanText.isEmpty ? nil : "Footnotes")
    setAccessibilityValue(cleanText)
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = selection.rects(in: data.prose.frame, textOrigin: data.prose.textOrigin)
    CoreTextBlockDrawer.drawFootnotes(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: rects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let prose = data?.prose else {
      super.mouseDown(with: event)
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    let point = convert(event.locationInWindow, from: nil)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: prose.frame,
      textOrigin: prose.textOrigin,
      plainText: prose.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let prose = data?.prose else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: prose.frame, textOrigin: prose.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    guard let prose = data?.prose else {
      super.mouseUp(with: event)
      return
    }
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    for chip in prose.inlineCitationChips where chip.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: chip.urlString) {
        onOpenURL?(url)
        return
      }
    }
    for hit in prose.linkHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: hit.urlString) {
        onOpenURL?(url)
        return
      }
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let prose = data?.prose else { return }
    let text = selection.hasSelection
      ? selection.selectedString(in: prose.plainText)
      : prose.plainText.replacingOccurrences(of: "\u{FFFC}", with: "")
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let prose = data?.prose else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: prose.plainText)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard data != nil else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Footnotes",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let selectAllItem = NSMenuItem(
      title: "Select All",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - User Bubble Cell

@MainActor
final class MacUserBubbleCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacUserBubbleCell")

  private let canvasView = MacUserBubbleCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(
      data: nil,
      messageID: "",
      canEdit: false,
      canExportMarkdown: false,
      theme: .defaultLight,
      interaction: .none,
      onToggleExpand: nil
    )
  }

  func configure(
    data: UserBubbleLayoutData?,
    messageID: String = "",
    canEdit: Bool = false,
    canExportMarkdown: Bool = false,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    interaction: TranscriptInteraction = .none,
    onToggleExpand: (() -> Void)? = nil
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(
      data: data,
      messageID: messageID,
      canEdit: canEdit,
      canExportMarkdown: canExportMarkdown,
      theme: theme,
      interaction: interaction,
      onToggleExpand: onToggleExpand
    )
    needsLayout = true
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    canvasView.updateSearchContext(context)
  }
}

@MainActor
private final class MacUserBubbleCanvasView: MacCrispCanvasView {
  private var data: UserBubbleLayoutData?
  private var messageID: String = ""
  private var canEdit: Bool = false
  private var canExportMarkdown: Bool = false
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var onToggleExpand: (() -> Void)?
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: UserBubbleLayoutData?,
    messageID: String,
    canEdit: Bool,
    canExportMarkdown: Bool,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction,
    onToggleExpand: (() -> Void)? = nil
  ) {
    self.data = data
    self.messageID = messageID
    self.canEdit = canEdit
    self.canExportMarkdown = canExportMarkdown
    self.theme = theme
    self.interaction = interaction
    self.onToggleExpand = onToggleExpand
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    let cleanText = data?.plainText ?? ""
    setAccessibilityElement(!cleanText.isEmpty)
    setAccessibilityRole(.staticText)
    setAccessibilityValue(cleanText)
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = selection.rects(in: data.frame, textOrigin: data.textOrigin)
    CoreTextBlockDrawer.drawUserBubble(
      data,
      in: context,
      theme: theme,
      selectionRects: rects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let data else {
      super.mouseDown(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    if let toggleRect = data.toggleRect,
      toggleRect.insetBy(dx: -4, dy: -4).contains(point)
    {
      selection.clear()
      needsDisplay = true
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: data.frame,
      textOrigin: data.textOrigin,
      plainText: data.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let data else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: data.frame, textOrigin: data.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    guard let data else {
      needsDisplay = true
      return
    }
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    if let toggleRect = data.toggleRect,
      toggleRect.insetBy(dx: -4, dy: -4).contains(point)
    {
      onToggleExpand?()
      return
    }
    for hit in data.linkHitRects where hit.rect.insetBy(dx: -3, dy: -3).contains(point) {
      if let url = URL(string: hit.urlString) {
        interaction.onOpenURL?(url)
        return
      }
    }
    needsDisplay = true
  }

  @objc func copy(_ sender: Any?) {
    guard let data else { return }
    let text = selection.hasSelection
      ? selection.selectedString(in: data.plainText)
      : data.plainText
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let data else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: data.plainText)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard let data else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Message",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let selectAllItem = NSMenuItem(
      title: "Select All",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)

    let hasText = !data.plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if hasText {
      let shareItem = NSMenuItem(
        title: "Share…",
        action: #selector(handleShareMessage),
        keyEquivalent: ""
      )
      shareItem.target = self
      menu.addItem(shareItem)

      if canExportMarkdown, interaction.onExportMessageMarkdown != nil {
        let exportItem = NSMenuItem(
          title: "Export as Markdown…",
          action: #selector(handleExportMarkdown),
          keyEquivalent: ""
        )
        exportItem.target = self
        menu.addItem(exportItem)
      }
    }

    if canEdit, interaction.onEditMessage != nil {
      menu.addItem(.separator())
      let editItem = NSMenuItem(
        title: "Edit & Resend",
        action: #selector(handleEditMessage),
        keyEquivalent: ""
      )
      editItem.target = self
      menu.addItem(editItem)
    }

    if interaction.onShowMessageInfo != nil {
      menu.addItem(.separator())
      let detailsItem = NSMenuItem(
        title: "Message Details",
        action: #selector(handleShowDetails),
        keyEquivalent: ""
      )
      detailsItem.target = self
      menu.addItem(detailsItem)
    }

    return menu
  }

  @objc private func handleEditMessage() {
    guard !messageID.isEmpty else { return }
    interaction.onEditMessage?(messageID)
  }

  @objc private func handleExportMarkdown() {
    guard !messageID.isEmpty else { return }
    interaction.onExportMessageMarkdown?(messageID)
  }

  @objc private func handleShareMessage() {
    guard let text = data?.plainText, !text.isEmpty else { return }
    if let onShare = interaction.onShareMessage {
      onShare(messageID, text)
    } else {
      let picker = NSSharingServicePicker(items: [text])
      picker.show(relativeTo: bounds, of: self, preferredEdge: .minY)
    }
  }

  @objc private func handleShowDetails() {
    guard !messageID.isEmpty else { return }
    interaction.onShowMessageInfo?(messageID)
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

/// Native AppKit icon button matching `MacIconButtonStyle` hover/press pill feedback
/// with macOS 14+ SF Symbol `.replace` transitions for copy checkmarks.
@MainActor
private final class MacHoverIconButton: NSView {
  var onTap: (() -> Void)?
  var isEnabled: Bool = true {
    didSet {
      if !isEnabled {
        isHovered = false
        isPressed = false
      }
      updateAppearance()
      window?.invalidateCursorRects(for: self)
    }
  }

  private let symbolView = NSImageView()
  private var theme: TranscriptTheme = .defaultLight
  private var normalTintColor: NSColor?
  private var hoverTintColor: NSColor?
  private var isActiveTint = false
  private var baseBackgroundColor: CGColor?
  private var isHovered = false
  private var isPressed = false
  private var trackingArea: NSTrackingArea?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.cornerRadius = 7
    layer?.cornerCurve = .continuous
    symbolView.imageScaling = .scaleNone
    symbolView.imageAlignment = .alignCenter
    addSubview(symbolView)
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    symbolView.frame = bounds
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = trackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    trackingArea = area
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    if isEnabled {
      addCursorRect(bounds, cursor: .pointingHand)
    }
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil {
      resetInteractionState()
    }
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    guard isEnabled else { return }
    isHovered = true
    updateAppearance()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    isPressed = false
    updateAppearance()
  }

  override func mouseDown(with event: NSEvent) {
    guard isEnabled else { return }
    isPressed = true
    updateAppearance()
  }

  override func mouseUp(with event: NSEvent) {
    guard isEnabled else { return }
    let point = convert(event.locationInWindow, from: nil)
    let inside = bounds.contains(point)
    isPressed = false
    isHovered = inside
    updateAppearance()
    if inside {
      onTap?()
    }
  }

  override func accessibilityPerformPress() -> Bool {
    guard isEnabled else { return false }
    onTap?()
    return true
  }

  func resetInteractionState() {
    isHovered = false
    isPressed = false
    updateAppearance()
  }

  func configure(
    symbol: NSImage?,
    theme: TranscriptTheme,
    isActiveTint: Bool = false,
    baseBackgroundColor: CGColor? = nil,
    cornerRadius: CGFloat = 7,
    animated: Bool = false
  ) {
    self.theme = theme
    self.isActiveTint = isActiveTint
    self.baseBackgroundColor = baseBackgroundColor
    self.normalTintColor = isActiveTint ? theme.accentRGBA.nsColor : theme.textSecondaryRGBA.nsColor
    self.hoverTintColor = isActiveTint ? theme.accentRGBA.nsColor : theme.textPrimaryRGBA.nsColor
    layer?.cornerRadius = cornerRadius
    if animated, let symbol {
      symbolView.setSymbolImage(symbol, contentTransition: .replace)
    } else {
      symbolView.image = symbol
    }
    updateAppearance()
  }

  func setSymbol(_ symbol: NSImage?, isActiveTint: Bool, animated: Bool) {
    self.isActiveTint = isActiveTint
    self.normalTintColor = isActiveTint ? theme.accentRGBA.nsColor : theme.textSecondaryRGBA.nsColor
    self.hoverTintColor = isActiveTint ? theme.accentRGBA.nsColor : theme.textPrimaryRGBA.nsColor
    if animated, let symbol {
      symbolView.setSymbolImage(symbol, contentTransition: .replace)
    } else {
      symbolView.image = symbol
    }
    updateAppearance()
  }

  private func updateAppearance() {
    let tint = (isHovered || isPressed)
      ? (hoverTintColor ?? theme.textPrimaryRGBA.nsColor)
      : (normalTintColor ?? theme.textSecondaryRGBA.nsColor)
    symbolView.contentTintColor = tint
    alphaValue = isEnabled ? 1.0 : 0.35

    let fillColor: CGColor
    if isEnabled && isPressed {
      fillColor = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.16 : 0.11).cgColor
    } else if isEnabled && isHovered {
      fillColor = theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.10 : 0.065).cgColor
    } else {
      fillColor = baseBackgroundColor ?? NSColor.clear.cgColor
    }
    layer?.backgroundColor = fillColor
  }
}

/// Borderless `NSButton` with rounded macOS hover pill and pointing-hand cursor.
@MainActor
private final class MacHoverButton: NSButton {
  var hoverTheme: TranscriptTheme = .defaultLight {
    didSet { updateHoverAppearance() }
  }
  var baseBackgroundColor: CGColor? {
    didSet { updateHoverAppearance() }
  }
  var hoverCornerRadius: CGFloat = 7 {
    didSet { layer?.cornerRadius = hoverCornerRadius }
  }

  private var isHovered = false
  private var trackingArea: NSTrackingArea?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.cornerRadius = hoverCornerRadius
    layer?.cornerCurve = .continuous
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = trackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    trackingArea = area
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    if isEnabled {
      addCursorRect(bounds, cursor: .pointingHand)
    }
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil {
      resetHoverState()
    }
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    guard isEnabled else { return }
    isHovered = true
    updateHoverAppearance()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    updateHoverAppearance()
  }

  func resetHoverState() {
    isHovered = false
    updateHoverAppearance()
  }

  private func updateHoverAppearance() {
    if isEnabled && isHovered {
      layer?.backgroundColor = hoverTheme.textPrimaryRGBA
        .withAlpha(hoverTheme.isDark ? 0.10 : 0.065).cgColor
    } else {
      layer?.backgroundColor = baseBackgroundColor ?? NSColor.clear.cgColor
    }
  }
}

// MARK: - Code Block Cell (Highlighting, Line Numbers, Wrap, Full Screen, Copy, Collapse)

@MainActor
final class MacCodeBlockCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacCodeBlockCell")

  private let cardView = MacFlippedView()
  private let headerView = MacFlippedView()
  private let headerSeparator = NSView()
  private let languageLabel = NSTextField(labelWithString: "code")
  private let previewButton = MacHoverIconButton()
  private let lineNumbersButton = MacHoverIconButton()
  private let wrapButton = MacHoverIconButton()
  private let expandButton = MacHoverIconButton()
  private let copyButton = MacHoverIconButton()
  private let codeCanvas = MacCodeCanvasView()
  private lazy var horizontalScrollView = MacPassthroughHorizontalScrollView(contentView: codeCanvas)
  private var previewWebView: MacInlineSandboxedArtifactWebView?
  private let footerSeparator = NSView()
  private let footerButton = MacHoverButton(title: "Show all lines", target: nil, action: nil)

  private var data: CodeBlockLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onCopyCode: (@Sendable @MainActor (String) -> Void)?
  private var onExpandCode: (@Sendable @MainActor (String?, String) -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var onTogglePreview: (() -> Void)?
  private var onToggleWrap: (() -> Void)?
  private var onToggleLineNumbers: (() -> Void)?
  private var onToggleExpand: (() -> Void)?
  private var copiedResetTask: Task<Void, Never>?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    cardView.wantsLayer = true
    cardView.layer?.cornerRadius = 12
    cardView.layer?.borderWidth = 0.5
    cardView.layer?.masksToBounds = true
    contentContainer.addSubview(cardView)

    headerView.wantsLayer = true
    cardView.addSubview(headerView)

    headerSeparator.wantsLayer = true
    cardView.addSubview(headerSeparator)

    languageLabel.font = .monospacedSystemFont(ofSize: 11.5, weight: .medium)
    languageLabel.lineBreakMode = .byTruncatingTail
    headerView.addSubview(languageLabel)

    configureIconButton(
      previewButton,
      tooltip: "Preview sandboxed artifact"
    ) { [weak self] in
      self?.handleTogglePreview()
    }
    previewButton.isHidden = true

    configureIconButton(
      lineNumbersButton,
      tooltip: "Toggle line numbers"
    ) { [weak self] in
      self?.handleToggleLineNumbers()
    }
    configureIconButton(
      wrapButton,
      tooltip: "Toggle word wrap"
    ) { [weak self] in
      self?.handleToggleWrap()
    }
    configureIconButton(
      expandButton,
      tooltip: "View full screen"
    ) { [weak self] in
      self?.handleExpand()
    }
    configureIconButton(
      copyButton,
      tooltip: "Copy code"
    ) { [weak self] in
      self?.handleCopy()
    }

    cardView.addSubview(horizontalScrollView)

    footerSeparator.wantsLayer = true
    cardView.addSubview(footerSeparator)

    footerButton.bezelStyle = .inline
    footerButton.isBordered = false
    footerButton.hoverCornerRadius = 0
    footerButton.target = self
    footerButton.action = #selector(handleToggleExpand)
    cardView.addSubview(footerButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func symbolImage(_ name: String, pointSize: CGFloat = 11.5) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
    image?.isTemplate = true
    return image
  }

  private func configureIconButton(
    _ button: MacHoverIconButton,
    tooltip: String,
    onTap: @escaping @MainActor () -> Void
  ) {
    button.toolTip = tooltip
    button.setAccessibilityLabel(tooltip)
    button.onTap = onTap
    headerView.addSubview(button)
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    cardView.frame = data.cardRect
    let width = data.cardRect.width
    headerView.frame = NSRect(x: 0, y: 0, width: width, height: data.headerHeight)
    headerSeparator.frame = NSRect(
      x: 0,
      y: data.headerHeight - 0.5,
      width: width,
      height: 0.5
    )

    let btnW: CGFloat = 24
    let btnH: CGFloat = 22
    let spacing: CGFloat = 4
    let btnY = (data.headerHeight - btnH) * 0.5
    var rightX = width - 8

    let orderedButtons: [NSView] = [
      copyButton,
      expandButton,
      wrapButton,
      lineNumbersButton,
      previewButton,
    ]
    for button in orderedButtons where !button.isHidden {
      rightX -= btnW
      button.frame = NSRect(x: rightX, y: btnY, width: btnW, height: btnH)
      rightX -= spacing
    }

    languageLabel.frame = NSRect(
      x: 12,
      y: (data.headerHeight - 16) * 0.5,
      width: max(rightX - 18, 40),
      height: 16
    )

    if data.isShowingPreview, data.artifactKind != nil {
      horizontalScrollView.isHidden = true
      if let previewWebView {
        previewWebView.isHidden = false
        previewWebView.frame = NSRect(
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
      horizontalScrollView.isHidden = false
      horizontalScrollView.frame = NSRect(
        x: 0,
        y: data.headerHeight,
        width: width,
        height: data.contentHeight
      )
      horizontalScrollView.setContentSize(
        CGSize(width: data.horizontalContentWidth, height: data.contentHeight)
      )

      if data.isCollapsible && data.footerHeight > 0 {
        let footerY = data.headerHeight + data.contentHeight
        footerSeparator.isHidden = false
        footerButton.isHidden = false
        footerSeparator.frame = NSRect(x: 0, y: footerY, width: width, height: 0.5)
        footerButton.frame = NSRect(x: 0, y: footerY + 0.5, width: width, height: data.footerHeight - 0.5)
      } else {
        footerSeparator.isHidden = true
        footerButton.isHidden = true
      }
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    onCopyCode = nil
    onExpandCode = nil
    onOpenURL = nil
    onTogglePreview = nil
    onToggleWrap = nil
    onToggleLineNumbers = nil
    onToggleExpand = nil
    previewButton.resetInteractionState()
    lineNumbersButton.resetInteractionState()
    wrapButton.resetInteractionState()
    expandButton.resetInteractionState()
    copyButton.resetInteractionState()
    footerButton.resetHoverState()
    horizontalScrollView.resetScrollPosition()
    codeCanvas.update(data: nil, theme: .defaultLight)
    previewWebView?.resetForReuse()
    previewWebView?.isHidden = true
  }

  func configure(
    data: CodeBlockLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onCopyCode: (@Sendable @MainActor (String) -> Void)?,
    onExpandCode: (@Sendable @MainActor (String?, String) -> Void)? = nil,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)? = nil,
    onTogglePreview: (() -> Void)? = nil,
    onToggleWrap: (() -> Void)? = nil,
    onToggleLineNumbers: (() -> Void)? = nil,
    onToggleExpand: (() -> Void)? = nil
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.theme = theme
    self.onCopyCode = onCopyCode
    self.onExpandCode = onExpandCode
    self.onOpenURL = onOpenURL
    self.onTogglePreview = onTogglePreview
    self.onToggleWrap = onToggleWrap
    self.onToggleLineNumbers = onToggleLineNumbers
    self.onToggleExpand = onToggleExpand

    cardView.layer?.backgroundColor = theme.codeBackgroundRGBA.cgColor
    cardView.layer?.borderColor = theme.borderRGBA.withAlpha(0.75).cgColor
    headerView.layer?.backgroundColor = theme.surfaceRGBA.cgColor
    headerSeparator.layer?.backgroundColor = theme.borderRGBA.withAlpha(0.6).cgColor

    let activeColor = theme.accentRGBA.nsColor
    let inactiveColor = theme.textSecondaryRGBA.nsColor
    let langText = (data?.language?.isEmpty == false) ? (data?.language ?? "code") : "code"
    let isShowingPreview = (data?.isShowingPreview == true) && (data?.artifactKind != nil)

    if isShowingPreview {
      let attributed = NSMutableAttributedString(
        string: langText,
        attributes: [
          .font: NSFont.monospacedSystemFont(ofSize: 11.5, weight: .medium),
          .foregroundColor: inactiveColor,
        ]
      )
      attributed.append(
        NSAttributedString(
          string: " · preview",
          attributes: [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: activeColor,
          ]
        )
      )
      languageLabel.attributedStringValue = attributed
    } else {
      languageLabel.textColor = inactiveColor
      languageLabel.stringValue = langText
    }

    let hasArtifact = (data?.artifactKind != nil) && (onTogglePreview != nil)
    previewButton.isHidden = !hasArtifact
    previewButton.configure(
      symbol: symbolImage(
        isShowingPreview ? "chevron.left.forwardslash.chevron.right" : "eye"
      ),
      theme: theme,
      isActiveTint: isShowingPreview,
      cornerRadius: 5
    )
    let previewLabel = isShowingPreview ? "Show code" : "Preview sandboxed artifact"
    previewButton.toolTip = previewLabel
    previewButton.setAccessibilityLabel(previewLabel)

    lineNumbersButton.isHidden = isShowingPreview || (data?.totalLineCount ?? 0) < 2
    lineNumbersButton.configure(
      symbol: symbolImage("number"),
      theme: theme,
      isActiveTint: data?.showLineNumbers == true,
      cornerRadius: 5
    )
    let lineNumLabel = (data?.showLineNumbers == true) ? "Hide line numbers" : "Show line numbers"
    lineNumbersButton.toolTip = lineNumLabel
    lineNumbersButton.setAccessibilityLabel(lineNumLabel)

    wrapButton.isHidden = isShowingPreview
    wrapButton.configure(
      symbol: symbolImage("arrow.turn.down.left"),
      theme: theme,
      isActiveTint: data?.isSoftWrapped == true,
      cornerRadius: 5
    )
    let wrapLabel = (data?.isSoftWrapped == true) ? "Disable word wrap" : "Wrap long lines"
    wrapButton.toolTip = wrapLabel
    wrapButton.setAccessibilityLabel(wrapLabel)

    expandButton.isHidden = (onExpandCode == nil)
    expandButton.configure(
      symbol: symbolImage("arrow.up.left.and.arrow.down.right"),
      theme: theme,
      cornerRadius: 5
    )
    copyButton.configure(
      symbol: symbolImage("doc.on.doc"),
      theme: theme,
      cornerRadius: 5
    )

    footerSeparator.layer?.backgroundColor = theme.borderRGBA.withAlpha(0.6).cgColor
    footerButton.hoverTheme = theme
    footerButton.baseBackgroundColor = theme.surfaceRGBA.cgColor
    if let data, data.isCollapsible, !isShowingPreview {
      let title = data.isExpanded
        ? "Show less"
        : "Show all \(data.totalLineCount) lines"
      footerButton.attributedTitle = NSAttributedString(
        string: title,
        attributes: [
          .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
          .foregroundColor: activeColor,
        ]
      )
      footerButton.setAccessibilityLabel(title)
    }

    if let data, isShowingPreview, let artifactKind = data.artifactKind {
      let webViewContainer: MacInlineSandboxedArtifactWebView
      if let existing = previewWebView {
        webViewContainer = existing
      } else {
        let created = MacInlineSandboxedArtifactWebView(frame: .zero)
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
      codeCanvas.update(data: nil, theme: theme)
    } else {
      previewWebView?.stopLoadingIfNeeded()
      previewWebView?.isHidden = true
      codeCanvas.update(data: data, theme: theme)
    }
    needsLayout = true
  }

  @objc private func handleCopy() {
    guard let code = data?.code else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(code, forType: .string)
    onCopyCode?(code)
    copyButton.setSymbol(symbolImage("checkmark"), isActiveTint: true, animated: true)
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copyButton.setSymbol(self.symbolImage("doc.on.doc"), isActiveTint: false, animated: true)
    }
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
    codeCanvas.updateSearchContext(context)
  }

  @objc private func handleToggleExpand() {
    onToggleExpand?()
  }
}

@MainActor
private final class MacCodeCanvasView: MacCrispCanvasView {
  private var data: CodeBlockLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private var selection = MacCoreTextSelectionState()

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(data: CodeBlockLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    if let data, !data.isShowingPreview {
      let lang = (data.language?.isEmpty == false) ? data.language! : "code"
      setAccessibilityElement(true)
      setAccessibilityRole(.staticText)
      setAccessibilityLabel("\(lang) code block, \(data.totalLineCount) \(data.totalLineCount == 1 ? "line" : "lines")")
      setAccessibilityValue(data.code)
    } else {
      setAccessibilityElement(false)
      setAccessibilityLabel(nil)
      setAccessibilityValue(nil)
    }
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  private func textOrigin(for data: CodeBlockLayoutData) -> CGPoint {
    CGPoint(x: data.textInsets.leading, y: data.textInsets.top)
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let rects = selection.rects(in: data.frame, textOrigin: textOrigin(for: data))
    CoreTextBlockDrawer.drawCodeBody(
      data,
      in: context,
      theme: theme,
      selectionRects: rects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard let data, !data.isShowingPreview else {
      super.mouseDown(with: event)
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    let point = convert(event.locationInWindow, from: nil)
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: data.frame,
      textOrigin: textOrigin(for: data),
      plainText: data.code
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let data, !data.isShowingPreview else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: data.frame, textOrigin: textOrigin(for: data))
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let data else { return }
    let text = selection.hasSelection
      ? selection.selectedString(in: data.code)
      : data.code
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let data, !data.isShowingPreview else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selection.selectAll(in: data.code)
    needsDisplay = true
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard let data, !data.isShowingPreview else { return nil }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Code",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let selectAllItem = NSMenuItem(
      title: "Select All",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - Table Block Cell (Utility Header, Copy Menu, Full-Screen, Edge Fades, Collapse Footer)

@MainActor
final class MacTableBlockCellView: MacCenteredBlockCellView, MacTranscriptSearchHighlightableCell {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacTableBlockCell")

  private let cardView = MacFlippedView()
  private let hoverActionsView = MacFlippedView()
  private let expandButton = MacHoverIconButton()
  private let copyButton = MacHoverIconButton()
  private let tableCanvas = MacTableCanvasView()
  private lazy var horizontalScrollView = MacPassthroughHorizontalScrollView(contentView: tableCanvas)
  private let leadingFadeLayer = CAGradientLayer()
  private let trailingFadeLayer = CAGradientLayer()
  private let footerSeparator = NSView()
  private let footerButton = MacHoverButton(title: "Show all rows", target: nil, action: nil)

  private var data: TableLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleExpand: (() -> Void)?
  private var onCopyTable: (@Sendable @MainActor (String) -> Void)?
  private var onExpandTable: (@Sendable @MainActor (String) -> Void)?
  private var copiedResetTask: Task<Void, Never>?
  private var isHovered = false
  private var hoverTrackingArea: NSTrackingArea?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    cardView.wantsLayer = true
    cardView.layer?.cornerRadius = 12
    cardView.layer?.borderWidth = 0.5
    cardView.layer?.masksToBounds = true
    contentContainer.addSubview(cardView)

    horizontalScrollView.onScrollOffsetChanged = { [weak self] offset, maxOffset in
      self?.updateEdgeFades(offset: offset, maxOffset: maxOffset)
    }
    cardView.addSubview(horizontalScrollView)

    leadingFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
    leadingFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
    leadingFadeLayer.zPosition = 5
    leadingFadeLayer.isHidden = true
    cardView.layer?.addSublayer(leadingFadeLayer)

    trailingFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
    trailingFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
    trailingFadeLayer.zPosition = 5
    trailingFadeLayer.isHidden = true
    cardView.layer?.addSublayer(trailingFadeLayer)

    footerSeparator.wantsLayer = true
    cardView.addSubview(footerSeparator)

    footerButton.bezelStyle = .inline
    footerButton.isBordered = false
    footerButton.hoverCornerRadius = 0
    footerButton.target = self
    footerButton.action = #selector(handleToggleExpand)
    cardView.addSubview(footerButton)

    hoverActionsView.wantsLayer = true
    hoverActionsView.layer?.cornerRadius = 7
    hoverActionsView.layer?.borderWidth = 0.5
    hoverActionsView.layer?.zPosition = 10
    hoverActionsView.isHidden = true
    cardView.addSubview(hoverActionsView)

    configureIconButton(
      expandButton,
      tooltip: "Expand table"
    ) { [weak self] in
      self?.handleExpand()
    }
    configureIconButton(
      copyButton,
      tooltip: "Copy table"
    ) { [weak self] in
      self?.handleCopyMenu()
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func symbolImage(_ name: String, pointSize: CGFloat = 11.5) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
    image?.isTemplate = true
    return image
  }

  private func configureIconButton(
    _ button: MacHoverIconButton,
    tooltip: String,
    onTap: @escaping @MainActor () -> Void
  ) {
    button.toolTip = tooltip
    button.setAccessibilityLabel(tooltip)
    button.onTap = onTap
    hoverActionsView.addSubview(button)
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = hoverTrackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    hoverTrackingArea = area
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    isHovered = true
    updateHoverActionsVisibility()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    updateHoverActionsVisibility()
  }

  private func updateHoverActionsVisibility() {
    let shouldShow = (data != nil) && (isHovered || copiedResetTask != nil)
    hoverActionsView.isHidden = !shouldShow
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    cardView.frame = data.cardRect
    let width = data.cardRect.width

    let gridFrame = NSRect(x: 0, y: data.headerHeight, width: width, height: data.totalGridHeight)
    horizontalScrollView.frame = gridFrame
    horizontalScrollView.setContentSize(
      CGSize(width: data.totalGridWidth, height: data.totalGridHeight)
    )

    let btnW: CGFloat = 24
    let btnH: CGFloat = 22
    let innerPadX: CGFloat = 3
    let innerPadY: CGFloat = 2
    let spacing: CGFloat = 2
    let showExpand = !expandButton.isHidden
    let pillW = innerPadX * 2 + btnW + (showExpand ? (spacing + btnW) : 0)
    let pillH = btnH + innerPadY * 2
    hoverActionsView.frame = NSRect(
      x: max(6, width - pillW - 6),
      y: 6,
      width: pillW,
      height: pillH
    )
    var btnX = innerPadX
    if showExpand {
      expandButton.frame = NSRect(x: btnX, y: innerPadY, width: btnW, height: btnH)
      btnX += btnW + spacing
    }
    copyButton.frame = NSRect(x: btnX, y: innerPadY, width: btnW, height: btnH)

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

    if data.isCollapsible && data.footerHeight > 0 {
      let footerY = data.headerHeight + data.totalGridHeight
      footerSeparator.isHidden = false
      footerButton.isHidden = false
      footerSeparator.frame = NSRect(x: 0, y: footerY, width: width, height: 0.5)
      footerButton.frame = NSRect(x: 0, y: footerY + 0.5, width: width, height: data.footerHeight - 0.5)
    } else {
      footerSeparator.isHidden = true
      footerButton.isHidden = true
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    onToggleExpand = nil
    onCopyTable = nil
    onExpandTable = nil
    expandButton.resetInteractionState()
    copyButton.resetInteractionState()
    footerButton.resetHoverState()
    isHovered = false
    hoverActionsView.isHidden = true
    leadingFadeLayer.isHidden = true
    trailingFadeLayer.isHidden = true
    horizontalScrollView.resetScrollPosition()
    tableCanvas.update(data: nil, theme: .defaultLight, onCopyTable: nil, onExpandTable: nil)
  }

  func configure(
    data: TableLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onToggleExpand: (() -> Void)? = nil,
    onCopyTable: (@Sendable @MainActor (String) -> Void)? = nil,
    onExpandTable: (@Sendable @MainActor (String) -> Void)? = nil
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.theme = theme
    self.onToggleExpand = onToggleExpand
    self.onCopyTable = onCopyTable
    self.onExpandTable = onExpandTable

    cardView.layer?.backgroundColor = theme.surfaceRGBA.cgColor
    cardView.layer?.borderColor = theme.borderRGBA.withAlpha(0.8).cgColor
    hoverActionsView.layer?.backgroundColor = theme.surfaceRGBA.withAlpha(0.94).cgColor
    hoverActionsView.layer?.borderColor = theme.borderRGBA.withAlpha(0.85).cgColor

    let accent = theme.accentRGBA.nsColor

    expandButton.isHidden = (onExpandTable == nil || data?.markdownText.isEmpty != false)
    expandButton.configure(
      symbol: symbolImage("arrow.up.left.and.arrow.down.right"),
      theme: theme,
      cornerRadius: 5
    )
    expandButton.setAccessibilityLabel("Expand table")
    copyButton.configure(
      symbol: symbolImage("doc.on.doc"),
      theme: theme,
      cornerRadius: 5
    )
    copyButton.setAccessibilityLabel("Copy table")

    let edgeOpaque = theme.surfaceRGBA.withAlpha(0.92).cgColor
    let edgeClear = theme.surfaceRGBA.withAlpha(0.0).cgColor
    leadingFadeLayer.colors = [edgeOpaque, edgeClear]
    trailingFadeLayer.colors = [edgeClear, edgeOpaque]

    footerSeparator.layer?.backgroundColor = theme.borderRGBA.withAlpha(0.6).cgColor
    footerButton.hoverTheme = theme
    footerButton.baseBackgroundColor = theme.surfaceRGBA.cgColor
    if let data, data.isCollapsible {
      let title = data.isExpanded
        ? "Show fewer rows"
        : "Show all \(data.totalRowCount) rows"
      footerButton.attributedTitle = NSAttributedString(
        string: title,
        attributes: [
          .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
          .foregroundColor: accent,
        ]
      )
      footerButton.setAccessibilityLabel(title)
    }

    tableCanvas.update(
      data: data,
      theme: theme,
      onCopyTable: { [weak self] text in
        self?.performCopy(text)
      },
      onExpandTable: (onExpandTable != nil) ? { [weak self] in self?.handleExpand() } : nil
    )
    if let data {
      let headers = data.headerTitles.filter { !$0.isEmpty }.joined(separator: ", ")
      let summary = headers.isEmpty
        ? "Table, \(data.columnCount) columns by \(data.totalRowCount) rows"
        : "Table, \(data.columnCount) columns by \(data.totalRowCount) rows. Columns: \(headers)"
      tableCanvas.setAccessibilityElement(true)
      tableCanvas.setAccessibilityRole(.staticText)
      tableCanvas.setAccessibilityLabel(summary)
      tableCanvas.setAccessibilityValue(data.markdownText)
    } else {
      tableCanvas.setAccessibilityElement(false)
      tableCanvas.setAccessibilityLabel(nil)
      tableCanvas.setAccessibilityValue(nil)
    }
    updateHoverActionsVisibility()
    needsLayout = true
  }

  private func updateEdgeFades(offset: CGFloat, maxOffset: CGFloat) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if maxOffset <= 1 {
      leadingFadeLayer.isHidden = true
      trailingFadeLayer.isHidden = true
    } else {
      leadingFadeLayer.isHidden = offset <= 2
      trailingFadeLayer.isHidden = offset >= maxOffset - 2
    }
    CATransaction.commit()
  }

  @objc private func handleCopyMenu() {
    guard data != nil else { return }
    let menu = NSMenu()
    let mdItem = NSMenuItem(
      title: "Copy as Markdown",
      action: #selector(handleCopyMarkdown),
      keyEquivalent: ""
    )
    mdItem.target = self
    mdItem.image = symbolImage("doc.plaintext", pointSize: 12)
    menu.addItem(mdItem)

    let tsvItem = NSMenuItem(
      title: "Copy for Spreadsheets",
      action: #selector(handleCopyTSV),
      keyEquivalent: ""
    )
    tsvItem.target = self
    tsvItem.image = symbolImage("tablecells", pointSize: 12)
    menu.addItem(tsvItem)

    menu.popUp(
      positioning: nil,
      at: NSPoint(x: 0, y: copyButton.bounds.height + 4),
      in: copyButton
    )
  }

  @objc private func handleCopyMarkdown() {
    guard let text = data?.markdownText, !text.isEmpty else { return }
    performCopy(text)
  }

  @objc private func handleCopyTSV() {
    guard let text = data?.tsvText, !text.isEmpty else { return }
    performCopy(text)
  }

  private func performCopy(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    onCopyTable?(text)
    copyButton.setSymbol(symbolImage("checkmark"), isActiveTint: true, animated: true)
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copiedResetTask = nil
      self.copyButton.setSymbol(self.symbolImage("doc.on.doc"), isActiveTint: false, animated: true)
      self.updateHoverActionsVisibility()
    }
    updateHoverActionsVisibility()
  }

  @objc private func handleExpand() {
    guard let markdown = data?.markdownText, !markdown.isEmpty else { return }
    onExpandTable?(markdown)
  }

  func applySearchContext(_ context: TranscriptBlockSearchContext) {
    tableCanvas.updateSearchContext(context)
  }

  @objc private func handleToggleExpand() {
    onToggleExpand?()
  }
}

@MainActor
private final class MacTableCanvasView: MacCrispCanvasView {
  private struct CellLocation: Equatable {
    let isHeader: Bool
    let row: Int
    let col: Int
  }

  private var data: TableLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var searchContext: TranscriptBlockSearchContext = .empty
  private var cachedFindHighlights: [TranscriptFindHighlight] = []
  private let mathProvider = SwaTexMathRendererProvider()
  private var selectedCell: CellLocation?
  private var selection = MacCoreTextSelectionState()
  private var onCopyTable: ((String) -> Void)?
  private var onExpandTable: (() -> Void)?

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOtherSelectionDidBegin(_:)),
      name: .byokMacTranscriptSelectionDidBegin,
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

  func update(
    data: TableLayoutData?,
    theme: TranscriptTheme,
    onCopyTable: ((String) -> Void)? = nil,
    onExpandTable: (() -> Void)? = nil
  ) {
    self.data = data
    self.theme = theme
    self.onCopyTable = onCopyTable
    self.onExpandTable = onExpandTable
    selectedCell = nil
    selection.clear()
    if data == nil { searchContext = .empty }
    recomputeFindHighlights()
    needsDisplay = true
  }

  func updateSearchContext(_ context: TranscriptBlockSearchContext) {
    guard searchContext != context else { return }
    searchContext = context
    recomputeFindHighlights()
    needsDisplay = true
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

  private func cell(at location: CellLocation) -> TableCellLayout? {
    guard let data else { return nil }
    if location.isHeader {
      guard location.col >= 0, location.col < data.headerCells.count else { return nil }
      return data.headerCells[location.col]
    }
    guard location.row >= 0, location.row < data.bodyRows.count,
      location.col >= 0, location.col < data.bodyRows[location.row].count
    else { return nil }
    return data.bodyRows[location.row][location.col]
  }

  private func hitTestCell(at point: CGPoint) -> (CellLocation, TableCellLayout)? {
    guard let data else { return nil }
    for (col, cell) in data.headerCells.enumerated() where cell.frameRect.contains(point) {
      return (CellLocation(isHeader: true, row: 0, col: col), cell)
    }
    for (rowIdx, row) in data.bodyRows.enumerated() {
      for (col, cell) in row.enumerated() where cell.frameRect.contains(point) {
        return (CellLocation(isHeader: false, row: rowIdx, col: col), cell)
      }
    }
    return nil
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .iBeam)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    let selRects: [CGRect]
    if let loc = selectedCell, let activeCell = cell(at: loc), selection.hasSelection {
      selRects = selection.rects(in: activeCell.textFrame, textOrigin: activeCell.textOrigin)
    } else {
      selRects = []
    }
    TableBlockDrawer.drawTable(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider,
      selectionRects: selRects,
      findHighlights: cachedFindHighlights
    )
  }

  override func mouseDown(with event: NSEvent) {
    let point = convert(event.locationInWindow, from: nil)
    guard let (loc, hitCell) = hitTestCell(at: point) else {
      selectedCell = nil
      selection.clear()
      needsDisplay = true
      super.mouseDown(with: event)
      return
    }
    window?.makeFirstResponder(self)
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selectedCell = loc
    selection.begin(
      at: point,
      clickCount: event.clickCount,
      frame: hitCell.textFrame,
      textOrigin: hitCell.textOrigin,
      plainText: hitCell.plainText
    )
    needsDisplay = true
  }

  override func mouseDragged(with event: NSEvent) {
    guard let loc = selectedCell, let activeCell = cell(at: loc) else {
      super.mouseDragged(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    selection.drag(to: point, frame: activeCell.textFrame, textOrigin: activeCell.textOrigin)
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    selection.endDrag()
    if selection.hasSelection {
      needsDisplay = true
      return
    }
    super.mouseUp(with: event)
  }

  @objc func copy(_ sender: Any?) {
    guard let data else { return }
    let text: String
    if let loc = selectedCell, let activeCell = cell(at: loc), selection.hasSelection {
      text = selection.selectedString(in: activeCell.plainText)
    } else if let loc = selectedCell, let activeCell = cell(at: loc), !activeCell.plainText.isEmpty {
      text = activeCell.plainText.replacingOccurrences(of: "\u{FFFC}", with: "")
    } else {
      text = data.markdownText
    }
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  @objc override func selectAll(_ sender: Any?) {
    guard let data else { return }
    let targetLoc: CellLocation?
    if let existing = selectedCell {
      targetLoc = existing
    } else if !data.headerCells.isEmpty {
      targetLoc = CellLocation(isHeader: true, row: 0, col: 0)
    } else if let firstRow = data.bodyRows.first, !firstRow.isEmpty {
      targetLoc = CellLocation(isHeader: false, row: 0, col: 0)
    } else {
      targetLoc = nil
    }
    guard let targetLoc, let activeCell = cell(at: targetLoc) else { return }
    NotificationCenter.default.post(name: .byokMacTranscriptSelectionDidBegin, object: self)
    selectedCell = targetLoc
    selection.selectAll(in: activeCell.plainText)
    needsDisplay = true
  }

  @objc private func handleCopyMarkdown() {
    guard let text = data?.markdownText, !text.isEmpty else { return }
    if let onCopyTable {
      onCopyTable(text)
    } else {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
  }

  @objc private func handleCopyTSV() {
    guard let text = data?.tsvText, !text.isEmpty else { return }
    if let onCopyTable {
      onCopyTable(text)
    } else {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
  }

  @objc private func handleExpandTable() {
    onExpandTable?()
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard data != nil else { return nil }
    let point = convert(event.locationInWindow, from: nil)
    if !selection.hasSelection, let (loc, _) = hitTestCell(at: point) {
      selectedCell = loc
    }
    let menu = NSMenu()
    let copyItem = NSMenuItem(
      title: selection.hasSelection ? "Copy" : "Copy Cell",
      action: #selector(copy(_:)),
      keyEquivalent: "c"
    )
    copyItem.target = self
    menu.addItem(copyItem)

    let mdItem = NSMenuItem(
      title: "Copy Table as Markdown",
      action: #selector(handleCopyMarkdown),
      keyEquivalent: ""
    )
    mdItem.target = self
    menu.addItem(mdItem)

    let tsvItem = NSMenuItem(
      title: "Copy for Spreadsheets",
      action: #selector(handleCopyTSV),
      keyEquivalent: ""
    )
    tsvItem.target = self
    menu.addItem(tsvItem)

    if onExpandTable != nil {
      menu.addItem(.separator())
      let expandItem = NSMenuItem(
        title: "Expand Table",
        action: #selector(handleExpandTable),
        keyEquivalent: ""
      )
      expandItem.target = self
      menu.addItem(expandItem)
    }

    menu.addItem(.separator())
    let selectAllItem = NSMenuItem(
      title: "Select Cell Text",
      action: #selector(selectAll(_:)),
      keyEquivalent: "a"
    )
    selectAllItem.target = self
    menu.addItem(selectAllItem)
    return menu
  }

  @objc private func handleOtherSelectionDidBegin(_ notification: Notification) {
    guard (notification.object as AnyObject?) !== self, selection.hasSelection else { return }
    selectedCell = nil
    selection.clear()
    needsDisplay = true
  }
}

// MARK: - Display Math Cell (`SwaTex`)

@MainActor
final class MacDisplayMathCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacDisplayMathCell")

  private let containerView = MacFlippedView()
  private let mathCanvas = MacDisplayMathCanvasView()
  private lazy var horizontalScrollView = MacPassthroughHorizontalScrollView(contentView: mathCanvas)
  private let copyButton = MacHoverIconButton()
  private var data: DisplayMathLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onCopyMath: (@Sendable @MainActor (String) -> Void)?
  private var copiedResetTask: Task<Void, Never>?
  private var isHovered = false
  private var hoverTrackingArea: NSTrackingArea?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    containerView.wantsLayer = true
    containerView.layer?.masksToBounds = true
    contentContainer.addSubview(containerView)
    containerView.addSubview(horizontalScrollView)

    copyButton.layer?.borderWidth = 0.5
    copyButton.onTap = { [weak self] in
      self?.handleCopy()
    }
    copyButton.isHidden = true
    copyButton.toolTip = "Copy LaTeX"
    copyButton.setAccessibilityLabel("Copy LaTeX")
    containerView.addSubview(copyButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = hoverTrackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    hoverTrackingArea = area
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    isHovered = true
    updateCopyButtonVisibility()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    updateCopyButtonVisibility()
  }

  private func updateCopyButtonVisibility() {
    let shouldShow = (data != nil) && (isHovered || copiedResetTask != nil)
    copyButton.isHidden = !shouldShow
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    containerView.frame = data.cardRect
    horizontalScrollView.frame = containerView.bounds
    horizontalScrollView.setContentSize(
      CGSize(width: data.horizontalContentWidth, height: data.contentHeight)
    )
    let btnSize: CGFloat = 24
    copyButton.frame = NSRect(
      x: max(4, containerView.bounds.width - btnSize - 2),
      y: max(2, (containerView.bounds.height - btnSize) * 0.5),
      width: btnSize,
      height: btnSize
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    onCopyMath = nil
    isHovered = false
    copyButton.isHidden = true
    copyButton.resetInteractionState()
    horizontalScrollView.resetScrollPosition()
    mathCanvas.update(data: nil, theme: .defaultLight, onCopyLatex: nil)
  }

  func configure(
    data: DisplayMathLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onCopyMath: (@Sendable @MainActor (String) -> Void)? = nil
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.theme = theme
    self.onCopyMath = onCopyMath
    copyButton.layer?.borderColor = theme.borderRGBA.withAlpha(0.7).cgColor
    applyCopyButtonSymbol(copied: false, animated: false)
    mathCanvas.update(
      data: data,
      theme: theme,
      onCopyLatex: { [weak self] in
        self?.handleCopy()
      }
    )
    updateCopyButtonVisibility()
    needsLayout = true
  }

  private func applyCopyButtonSymbol(copied: Bool, animated: Bool) {
    let config = NSImage.SymbolConfiguration(pointSize: 11.5, weight: .medium)
    let symbol = NSImage(
      systemSymbolName: copied ? "checkmark" : "doc.on.doc",
      accessibilityDescription: copied ? "Copied" : "Copy LaTeX"
    )?.withSymbolConfiguration(config)
    symbol?.isTemplate = true
    copyButton.configure(
      symbol: symbol,
      theme: theme,
      isActiveTint: copied,
      baseBackgroundColor: theme.surfaceRGBA.withAlpha(0.92).cgColor,
      cornerRadius: 6,
      animated: animated
    )
    copyButton.toolTip = copied ? "Copied LaTeX" : "Copy LaTeX"
  }

  @objc private func handleCopy() {
    guard let latex = data?.latex, !latex.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(latex, forType: .string)
    onCopyMath?(latex)
    applyCopyButtonSymbol(copied: true, animated: true)
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copiedResetTask = nil
      self.applyCopyButtonSymbol(copied: false, animated: true)
      self.updateCopyButtonVisibility()
    }
    updateCopyButtonVisibility()
  }
}

@MainActor
private final class MacDisplayMathCanvasView: MacCrispCanvasView {
  private var data: DisplayMathLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onCopyLatex: (() -> Void)?
  private let mathProvider = SwaTexMathRendererProvider()

  override var isFlipped: Bool { true }

  func update(
    data: DisplayMathLayoutData?,
    theme: TranscriptTheme,
    onCopyLatex: (() -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onCopyLatex = onCopyLatex
    setAccessibilityElement(data != nil)
    setAccessibilityRole(.staticText)
    setAccessibilityValue(data.map { "Math equation: \($0.latex)" } ?? "")
    needsDisplay = true
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    CoreTextBlockDrawer.drawDisplayMathBody(
      data,
      in: context,
      theme: theme,
      mathProvider: mathProvider
    )
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard let latex = data?.latex, !latex.isEmpty else { return nil }
    let menu = NSMenu()
    let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
    let item = NSMenuItem(
      title: "Copy LaTeX",
      action: #selector(handleCopyContextMenu),
      keyEquivalent: ""
    )
    item.target = self
    item.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
    menu.addItem(item)
    return menu
  }

  @objc private func handleCopyContextMenu() {
    onCopyLatex?()
  }
}

// MARK: - Error Banner Cell

@MainActor
final class MacErrorBannerCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacErrorBannerCell")

  private let canvasView = MacErrorBannerCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(data: nil, theme: .defaultLight)
  }

  func configure(data: ErrorBannerLayoutData?, theme: TranscriptTheme, maxContentWidth: CGFloat) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(data: data, theme: theme)
    needsLayout = true
  }
}

@MainActor
private class MacActivityCanvasView: MacCrispCanvasView {
  let motionLayers = TimelineMotionLayers()
  var motion: TimelineMotion? {
    didSet { refreshMotion() }
  }

  private static let activityMask: CGImage? = {
    guard let image = NSImage(named: "timeline.activity") else { return nil }
    let px = 42
    guard let ctx = CGContext(
      data: nil,
      width: px,
      height: px,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
      return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    image.draw(
      in: NSRect(x: 0, y: 0, width: px, height: px),
      from: .zero,
      operation: .sourceOver,
      fraction: 1.0,
      respectFlipped: true,
      hints: nil
    )
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()
  }()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    let center = NSWorkspace.shared.notificationCenter
    let name = NSWorkspace.accessibilityDisplayOptionsDidChangeNotification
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
    let enabled = window != nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    motionLayers.update(enabled ? motion : nil, on: layer, image: Self.activityMask)
    needsDisplay = true
  }
}

@MainActor
private final class MacErrorBannerCanvasView: MacActivityCanvasView {
  private var data: ErrorBannerLayoutData?
  private var theme: TranscriptTheme = .defaultLight

  override var isFlipped: Bool { true }

  func update(data: ErrorBannerLayoutData?, theme: TranscriptTheme) {
    self.data = data
    self.theme = theme
    motion = TimelineMotion(placeholder: data, theme: theme)
    if let data {
      let prefix: String
      switch data.kind {
      case .failed: prefix = "Error: "
      case .cancelled: prefix = ""
      case .interrupted: prefix = "Interrupted: "
      case .streamingPlaceholder: prefix = ""
      }
      let fullText = (data.context?.isEmpty == false)
        ? "\(prefix)\(data.text). \(data.context!)"
        : "\(prefix)\(data.text)"
      setAccessibilityElement(true)
      setAccessibilityRole(.staticText)
      setAccessibilityValue(fullText)
    } else {
      setAccessibilityElement(false)
      setAccessibilityValue(nil)
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    CoreTextBlockDrawer.drawErrorBanner(data, in: context, theme: theme, motionActive: motionLayers.isActive)
  }
}

// MARK: - Activity Timeline Cell (Locked Reasoning, Tool-Call & Web Search Timeline)

@MainActor
final class MacActivityTimelineCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacActivityTimelineCell")

  private let canvasView = MacActivityTimelineCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(
      data: nil,
      theme: .defaultLight,
      onToggleWrapper: nil,
      onToggleStep: nil,
      onExpandFold: nil,
      onCopyReasoning: nil,
      onExpandReasoning: nil,
      onOpenURL: nil
    )
  }

  func configure(
    data: ActivityTimelineLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onToggleWrapper: (() -> Void)?,
    onToggleStep: ((String) -> Void)?,
    onExpandFold: (() -> Void)? = nil,
    onCopyReasoning: (@Sendable @MainActor (String) -> Void)?,
    onExpandReasoning: (@Sendable @MainActor (String, String) -> Void)? = nil,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(
      data: data,
      theme: theme,
      onToggleWrapper: onToggleWrapper,
      onToggleStep: onToggleStep,
      onExpandFold: onExpandFold,
      onCopyReasoning: onCopyReasoning,
      onExpandReasoning: onExpandReasoning,
      onOpenURL: onOpenURL
    )
    needsLayout = true
  }
}

@MainActor
private final class MacActivityTimelineCanvasView: MacActivityCanvasView {
  private var data: ActivityTimelineLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleWrapper: (() -> Void)?
  private var onToggleStep: ((String) -> Void)?
  private var onExpandFold: (() -> Void)?
  private var onCopyReasoning: (@Sendable @MainActor (String) -> Void)?
  private var onExpandReasoning: (@Sendable @MainActor (String, String) -> Void)?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  private var hoveredRect: CGRect?
  private var hoverTrackingArea: NSTrackingArea?

  override var isFlipped: Bool { true }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = hoverTrackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    hoverTrackingArea = area
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil && hoveredRect != nil {
      hoveredRect = nil
      needsDisplay = true
    }
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    updateHover(for: event)
  }

  override func mouseMoved(with event: NSEvent) {
    super.mouseMoved(with: event)
    updateHover(for: event)
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    if hoveredRect != nil {
      hoveredRect = nil
      needsDisplay = true
    }
  }

  private func updateHover(for event: NSEvent) {
    let point = convert(event.locationInWindow, from: nil)
    let target = hoverTargetRect(at: point)
    if target != hoveredRect {
      hoveredRect = target
      needsDisplay = true
    }
  }

  private func hoverTargetRect(at point: CGPoint) -> CGRect? {
    guard let data else { return nil }
    if data.usesSummaryWrapper,
      let headerRect = data.headerRect,
      headerRect.insetBy(dx: -3, dy: -2).contains(point)
    {
      return headerRect.insetBy(dx: -4, dy: -1)
    }
    for foldRow in data.foldRows where foldRow.headerRect.insetBy(dx: -3, dy: -2).contains(point) {
      return foldRow.headerRect.insetBy(dx: -4, dy: -1)
    }
    for step in data.steps {
      if let expandRect = step.expandButtonRect,
        step.expandText != nil,
        expandRect.insetBy(dx: -3, dy: -3).contains(point)
      {
        return expandRect
      }
      if step.expandText != nil,
        let expandHit = step.detailExpandHitRects.first(where: { $0.insetBy(dx: -3, dy: -3).contains(point) })
      {
        return expandHit.insetBy(dx: -4, dy: -2)
      }
      if let linkHit = step.detailLinkHitRects.first(where: { $0.rect.insetBy(dx: -3, dy: -3).contains(point) }) {
        return linkHit.rect.insetBy(dx: -3, dy: -1)
      }
      if step.isExpandable, step.headerRect.insetBy(dx: -3, dy: -2).contains(point) {
        return step.headerRect.insetBy(dx: -4, dy: -1)
      }
    }
    return nil
  }

  func update(
    data: ActivityTimelineLayoutData?,
    theme: TranscriptTheme,
    onToggleWrapper: (() -> Void)?,
    onToggleStep: ((String) -> Void)?,
    onExpandFold: (() -> Void)? = nil,
    onCopyReasoning: (@Sendable @MainActor (String) -> Void)?,
    onExpandReasoning: (@Sendable @MainActor (String, String) -> Void)? = nil,
    onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  ) {
    self.data = data
    self.theme = theme
    motion = TimelineMotion(timeline: data, theme: theme)
    self.onToggleWrapper = onToggleWrapper
    self.onToggleStep = onToggleStep
    self.onExpandFold = onExpandFold
    self.onCopyReasoning = onCopyReasoning
    self.onExpandReasoning = onExpandReasoning
    self.onOpenURL = onOpenURL
    if let data {
      let summary = data.summaryText ?? data.steps.first?.titleText ?? "Activity"
      let failureSuffix = data.failureNote.map { " \($0)" } ?? ""
      let state = data.isWrapperExpanded ? "expanded" : "collapsed"
      setAccessibilityElement(true)
      setAccessibilityRole(.button)
      setAccessibilityLabel("\(summary)\(failureSuffix), \(state)")
      if data.isWrapperExpanded && data.usesSummaryWrapper {
        var valueParts: [String] = []
        if data.hiddenStepCount > 0 {
          valueParts.append("\(data.hiddenStepCount) earlier steps hidden")
        }
        let stepDetails = data.steps.map { step in
          let subtitle = step.subtitleText.map { ", \($0)" } ?? ""
          let status = step.statusText.map { " (\($0))" } ?? ""
          return "\(step.titleText)\(subtitle)\(status)"
        }.joined(separator: ", ")
        if !stepDetails.isEmpty {
          valueParts.append(stepDetails)
        }
        setAccessibilityValue(valueParts.isEmpty ? nil : valueParts.joined(separator: ". "))
      } else {
        setAccessibilityValue(nil)
      }
    } else {
      hoveredRect = nil
      setAccessibilityElement(false)
      setAccessibilityLabel(nil)
      setAccessibilityValue(nil)
    }
    window?.invalidateCursorRects(for: self)
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    guard let data else { return }
    if data.usesSummaryWrapper, let headerRect = data.headerRect {
      addCursorRect(headerRect, cursor: .pointingHand)
    }
    for foldRow in data.foldRows {
      addCursorRect(foldRow.headerRect, cursor: .pointingHand)
    }
    for step in data.steps {
      if step.isExpandable {
        addCursorRect(step.headerRect, cursor: .pointingHand)
      }
      if let copyRect = step.copyButtonRect {
        addCursorRect(copyRect, cursor: .pointingHand)
      }
      if let expandRect = step.expandButtonRect {
        addCursorRect(expandRect, cursor: .pointingHand)
      }
      for expandHit in step.detailExpandHitRects {
        addCursorRect(expandHit, cursor: .pointingHand)
      }
      for linkHit in step.detailLinkHitRects {
        addCursorRect(linkHit.rect, cursor: .pointingHand)
      }
    }
  }

  override func accessibilityPerformPress() -> Bool {
    guard let data else { return false }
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

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    if let hoverRect = hoveredRect {
      context.saveGState()
      context.setFillColor(
        theme.textPrimaryRGBA.withAlpha(theme.isDark ? 0.08 : 0.055).cgColor
      )
      let hoverPath = CGPath(
        roundedRect: hoverRect,
        cornerWidth: 6,
        cornerHeight: 6,
        transform: nil
      )
      context.addPath(hoverPath)
      context.fillPath()
      context.restoreGState()
    }
    CoreTextBlockDrawer.drawActivityTimeline(
      data, in: context, theme: theme, motionActive: motionLayers.isActive
    ) {
      assetName, symbolRect, rgba, _, _ in
      let isRotatedChevron = (assetName == "timeline.chevron.down")
      let resolvedName = isRotatedChevron ? "timeline.chevron.right" : assetName
      guard let base = NSImage(named: resolvedName) else { return }
      context.saveGState()
      if isRotatedChevron {
        context.translateBy(x: symbolRect.midX, y: symbolRect.midY)
        context.rotate(by: .pi * 0.5)
        let localRect = NSRect(
          x: -symbolRect.width * 0.5,
          y: -symbolRect.height * 0.5,
          width: symbolRect.width,
          height: symbolRect.height
        )
        context.beginTransparencyLayer(in: localRect, auxiliaryInfo: nil)
        base.draw(
          in: localRect,
          from: .zero,
          operation: .sourceOver,
          fraction: 1.0,
          respectFlipped: true,
          hints: nil
        )
        context.setBlendMode(.sourceIn)
        context.setFillColor(rgba.cgColor)
        context.fill(localRect)
        context.endTransparencyLayer()
      } else {
        context.beginTransparencyLayer(in: symbolRect, auxiliaryInfo: nil)
        base.draw(
          in: symbolRect,
          from: .zero,
          operation: .sourceOver,
          fraction: 1.0,
          respectFlipped: true,
          hints: nil
        )
        context.setBlendMode(.sourceIn)
        context.setFillColor(rgba.cgColor)
        context.fill(symbolRect)
        context.endTransparencyLayer()
      }
      context.restoreGState()
    }
  }

  override func mouseDown(with event: NSEvent) {
    // Claim mouseDown so enclosing NSTableView's tracking loop does not swallow mouseUp.
    guard data != nil else {
      super.mouseDown(with: event)
      return
    }
  }

  override func mouseUp(with event: NSEvent) {
    guard let data else {
      super.mouseUp(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)

    if data.usesSummaryWrapper,
      let headerRect = data.headerRect,
      headerRect.insetBy(dx: -3, dy: -3).contains(point)
    {
      onToggleWrapper?()
      return
    }

    for foldRow in data.foldRows where foldRow.headerRect.insetBy(dx: -3, dy: -3).contains(point) {
      onExpandFold?()
      return
    }

    for step in data.steps {
      if let copyRect = step.copyButtonRect,
        let copyText = step.copyText,
        copyRect.insetBy(dx: -3, dy: -3).contains(point)
      {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(copyText, forType: .string)
        onCopyReasoning?(copyText)
        return
      }
      if let expandRect = step.expandButtonRect,
        let expandText = step.expandText,
        expandRect.insetBy(dx: -3, dy: -3).contains(point)
      {
        onExpandReasoning?(step.expandTitle ?? "Reasoning", expandText)
        return
      }
      if let expandText = step.expandText,
        step.detailExpandHitRects.contains(where: { $0.insetBy(dx: -3, dy: -3).contains(point) })
      {
        onExpandReasoning?(step.expandTitle ?? "Reasoning", expandText)
        return
      }
      for linkHit in step.detailLinkHitRects where linkHit.rect.insetBy(dx: -3, dy: -3).contains(point) {
        if let url = URL(string: linkHit.urlString) {
          onOpenURL?(url)
          return
        }
      }
      if step.isExpandable, step.headerRect.insetBy(dx: -3, dy: -3).contains(point) {
        onToggleStep?(step.stepID)
        return
      }
    }

    super.mouseUp(with: event)
  }
}

// MARK: - Message Actions Footer Cell

@MainActor
final class MacMessageActionsCellView: MacCenteredBlockCellView, NSPopoverDelegate {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacMessageActionsCell")

  private let copyButton = MacHoverIconButton()
  private let retryButton = MacHoverButton(title: "", target: nil, action: nil)
  private let editButton = MacHoverIconButton()
  private let sourcesButton = MacSourcesPillButton()
  private let moreButton = MacHoverIconButton()

  private var data: MessageActionsLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var copiedResetTask: Task<Void, Never>?
  private var morePopover: NSPopover?
  private var isHovered = false
  private var hoverTrackingArea: NSTrackingArea?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    copyButton.onTap = { [weak self] in self?.handleCopy() }
    contentContainer.addSubview(copyButton)

    retryButton.bezelStyle = .inline
    retryButton.isBordered = false
    retryButton.imagePosition = .imageOnly
    retryButton.target = self
    retryButton.action = #selector(handleRetry)
    contentContainer.addSubview(retryButton)

    editButton.onTap = { [weak self] in self?.handleEdit() }
    contentContainer.addSubview(editButton)

    moreButton.onTap = { [weak self] in self?.handleMore() }
    contentContainer.addSubview(moreButton)

    sourcesButton.onTap = { [weak self] in
      self?.handleSources()
    }
    contentContainer.addSubview(sourcesButton)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = hoverTrackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    hoverTrackingArea = area
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    isHovered = true
    updateRowHoverOpacity()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    updateRowHoverOpacity()
  }

  private func updateRowHoverOpacity() {
    guard let payload = data?.payload else { return }
    if payload.role == .user {
      let targetAlpha: CGFloat = (isHovered || copiedResetTask != nil || morePopover?.isShown == true) ? 1.0 : 0.45
      contentContainer.alphaValue = targetAlpha
    } else {
      contentContainer.alphaValue = 1.0
    }
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil {
      dismissMorePopover()
    }
  }

  private func dismissMorePopover() {
    guard let popover = morePopover else { return }
    morePopover = nil
    if popover.isShown {
      popover.performClose(nil)
    }
    updateRowHoverOpacity()
  }

  func popoverDidClose(_ notification: Notification) {
    if let closed = notification.object as? NSPopover, closed === morePopover {
      morePopover = nil
      updateRowHoverOpacity()
    }
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    let bar = data.barRect
    let iconW: CGFloat = 28
    let iconH: CGFloat = 26
    let btnY = bar.midY - iconH * 0.5

    if data.payload.role == .user {
      // Right-aligned user action bar (matches `MacUserMessageActions`: Copy, Edit, More).
      var cursorX = bar.maxX
      if !moreButton.isHidden {
        cursorX -= iconW
        moreButton.frame = NSRect(x: cursorX, y: btnY, width: iconW, height: iconH)
        cursorX -= 2
      }
      if !editButton.isHidden {
        cursorX -= iconW
        editButton.frame = NSRect(x: cursorX, y: btnY, width: iconW, height: iconH)
        cursorX -= 2
      }
      if !copyButton.isHidden {
        cursorX -= iconW
        copyButton.frame = NSRect(x: cursorX, y: btnY, width: iconW, height: iconH)
      }
      return
    }

    // Left-aligned assistant action bar (matches `MacAssistantMessageActions`).
    // Pull leading glyph back by 6pt so its visual edge aligns with the message text above.
    var cursorX = max(4, bar.minX - 6)

    if !copyButton.isHidden {
      copyButton.frame = NSRect(x: cursorX, y: btnY, width: iconW, height: iconH)
      cursorX = copyButton.frame.maxX + 2
    }

    if !retryButton.isHidden {
      let retryWidth: CGFloat = data.payload.isFailed
        ? max(62, retryButton.fittingSize.width + 14)
        : iconW
      retryButton.frame = NSRect(x: cursorX, y: btnY, width: retryWidth, height: iconH)
      cursorX = retryButton.frame.maxX + 2
    }

    if !sourcesButton.isHidden {
      let pillH: CGFloat = 24
      let pillW = sourcesButton.requiredWidth
      sourcesButton.frame = NSRect(
        x: cursorX + 4,
        y: bar.midY - pillH * 0.5,
        width: pillW,
        height: pillH
      )
      cursorX = sourcesButton.frame.maxX + 4
    }

    if !moreButton.isHidden {
      moreButton.frame = NSRect(x: cursorX, y: btnY, width: iconW, height: iconH)
    }
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    copiedResetTask?.cancel()
    copiedResetTask = nil
    dismissMorePopover()
    data = nil
    interaction = .none
    isHovered = false
    contentContainer.alphaValue = 1.0
    copyButton.isHidden = true
    copyButton.resetInteractionState()
    retryButton.isHidden = true
    retryButton.resetHoverState()
    editButton.isHidden = true
    editButton.resetInteractionState()
    sourcesButton.isHidden = true
    sourcesButton.resetInteractionState()
    moreButton.isHidden = true
    moreButton.resetInteractionState()
  }

  func configure(
    data: MessageActionsLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    interaction: TranscriptInteraction
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.theme = theme
    self.interaction = interaction

    guard let payload = data?.payload else {
      copyButton.isHidden = true
      retryButton.isHidden = true
      editButton.isHidden = true
      sourcesButton.isHidden = true
      moreButton.isHidden = true
      return
    }

    let secondaryColor = theme.textSecondaryRGBA.nsColor
    let accentColor = theme.accentRGBA.nsColor
    let hasCopyableText = !payload.copyableMarkdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let iconPointSize: CGFloat = payload.role == .user ? 12.5 : 13

    // 1. Copy button
    copyButton.isHidden = false
    copyButton.configure(
      symbol: symbolImage("square.on.square", pointSize: iconPointSize, weight: .medium),
      theme: theme
    )
    copyButton.isEnabled = hasCopyableText
    copyButton.toolTip = hasCopyableText
      ? (payload.role == .user ? "Copy message" : "Copy response")
      : "No text to copy"
    copyButton.setAccessibilityLabel(copyButton.toolTip)

    if payload.role == .user {
      retryButton.isHidden = true
      sourcesButton.isHidden = true

      editButton.isHidden = false
      editButton.configure(
        symbol: symbolImage("pencil", pointSize: 12.5, weight: .medium),
        theme: theme
      )
      editButton.isEnabled = payload.canEdit
      editButton.toolTip = payload.canEdit
        ? "Edit & Resend"
        : (hasCopyableText ? "Wait for the current response to finish before editing" : "Attachment-only messages can't be edited")
      editButton.setAccessibilityLabel("Edit and resend")

      moreButton.isHidden = false
      moreButton.configure(
        symbol: symbolImage("ellipsis", pointSize: 12.5, weight: .medium),
        theme: theme
      )
      moreButton.isEnabled = true
      moreButton.toolTip = "More actions"
      moreButton.setAccessibilityLabel("More actions")
    } else {
      editButton.isHidden = true

      // 2. Retry button
      if payload.showRetry {
        retryButton.isHidden = false
        retryButton.hoverTheme = theme
        if payload.isFailed {
          retryButton.imagePosition = .imageLeading
          retryButton.image = symbolImage("arrow.clockwise", pointSize: 11.5, weight: .semibold)
          retryButton.contentTintColor = accentColor
          retryButton.attributedTitle = NSAttributedString(
            string: " Retry",
            attributes: [
              .font: NSFont.systemFont(ofSize: 12.5, weight: .semibold),
              .foregroundColor: accentColor,
            ]
          )
        } else {
          retryButton.imagePosition = .imageOnly
          retryButton.title = ""
          retryButton.image = symbolImage("arrow.clockwise", pointSize: 13, weight: .medium)
          retryButton.contentTintColor = secondaryColor
        }
        retryButton.isEnabled = payload.canRegenerate
        retryButton.alphaValue = payload.canRegenerate ? 1.0 : 0.35
        retryButton.toolTip = payload.canRegenerate ? "Retry response" : "Wait for generation to finish before retrying"
        retryButton.setAccessibilityLabel("Retry response")
      } else {
        retryButton.isHidden = true
      }

      // 3. Sources capsule
      let sourceCount = payload.sources.count
      if sourceCount > 0 {
        sourcesButton.isHidden = false
        let label = "\(sourceCount) \(sourceCount == 1 ? "Source" : "Sources")"
        let accessibilityLabel = "\(sourceCount) \(sourceCount == 1 ? "source" : "sources")"
        sourcesButton.configure(
          title: label,
          symbol: symbolImage("globe", pointSize: 11.5, weight: .medium),
          theme: theme,
          toolTip: accessibilityLabel
        )
      } else {
        sourcesButton.isHidden = true
      }

      // 4. More (`ellipsis`) button
      moreButton.isHidden = false
      moreButton.configure(
        symbol: symbolImage("ellipsis", pointSize: 13, weight: .medium),
        theme: theme
      )
      moreButton.isEnabled = true
      moreButton.toolTip = "More actions"
      moreButton.setAccessibilityLabel("More actions")
    }

    updateRowHoverOpacity()
    needsLayout = true
  }

  private func symbolImage(_ name: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
    image?.isTemplate = true
    return image
  }

  @objc private func handleCopy() {
    guard let payload = data?.payload, !payload.copyableMarkdown.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(payload.copyableMarkdown, forType: .string)
    interaction.onCopyMessage?(payload.messageID, payload.copyableMarkdown)

    let pointSize: CGFloat = payload.role == .user ? 12.5 : 13
    copyButton.setSymbol(
      symbolImage("checkmark", pointSize: pointSize, weight: .medium),
      isActiveTint: true,
      animated: true
    )
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copiedResetTask = nil
      self.copyButton.setSymbol(
        self.symbolImage("square.on.square", pointSize: pointSize, weight: .medium),
        isActiveTint: false,
        animated: true
      )
      self.updateRowHoverOpacity()
    }
    updateRowHoverOpacity()
  }

  @objc private func handleRetry() {
    guard let payload = data?.payload, payload.canRegenerate else { return }
    interaction.onRegenerateMessage?(payload.messageID)
  }

  @objc private func handleEdit() {
    guard let payload = data?.payload, payload.canEdit else { return }
    interaction.onEditMessage?(payload.messageID)
  }

  @objc private func handleSources() {
    guard let payload = data?.payload, !payload.sources.isEmpty else { return }
    interaction.onOpenSources?(payload.messageID, payload.sources)
  }

  @objc private func handleMore() {
    if morePopover?.isShown == true {
      dismissMorePopover()
      return
    }
    guard let payload = data?.payload else { return }
    let hasCopyableText = !payload.copyableMarkdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    var primaryItems: [MacMessageMoreActionItem] = []
    var footerItems: [MacMessageMoreActionItem] = []

    func addPrimary(id: String, title: String, symbol: String, action: @escaping @MainActor () -> Void) {
      primaryItems.append(MacMessageMoreActionItem(id: id, title: title, systemImage: symbol, action: action))
    }

    if payload.role == .assistant {
      if let reasoning = payload.copyableReasoning?.trimmingCharacters(in: .whitespacesAndNewlines),
        !reasoning.isEmpty
      {
        addPrimary(id: "copy-reasoning", title: "Copy Reasoning", symbol: "brain") { [weak self] in
          self?.handleCopyReasoning()
        }
      }
      if payload.canSaveImages, interaction.onSaveMessageImages != nil {
        addPrimary(id: "save-images", title: "Save Images", symbol: "photo.on.rectangle.angled") { [weak self] in
          self?.handleSaveImages()
        }
      }
      if payload.canSaveToLibrary, hasCopyableText, interaction.onSaveMessageToLibrary != nil {
        addPrimary(id: "save-library", title: "Save Response to Library", symbol: "books.vertical") { [weak self] in
          self?.handleSaveToLibrary()
        }
      }
      if payload.attachmentCount > 0, interaction.onSaveMessageAttachments != nil {
        let title = payload.attachmentCount == 1
          ? "Save Attachment to Library"
          : "Save Attachments to Library (\(payload.attachmentCount))"
        addPrimary(id: "save-attachments", title: title, symbol: "paperclip") { [weak self] in
          self?.handleSaveAttachments()
        }
      }
      if payload.canExportMarkdown, hasCopyableText, interaction.onExportMessageMarkdown != nil {
        addPrimary(id: "export-md", title: "Export as Markdown…", symbol: "square.and.arrow.down") { [weak self] in
          self?.handleExportMarkdown()
        }
      }
      if hasCopyableText {
        addPrimary(id: "share", title: "Share…", symbol: "square.and.arrow.up") { [weak self] in
          self?.handleShare()
        }
      }
    } else {
      if payload.canExportMarkdown, hasCopyableText, interaction.onExportMessageMarkdown != nil {
        addPrimary(id: "export-md", title: "Export as Markdown…", symbol: "square.and.arrow.down") { [weak self] in
          self?.handleExportMarkdown()
        }
      }
      if hasCopyableText {
        addPrimary(id: "share", title: "Share…", symbol: "square.and.arrow.up") { [weak self] in
          self?.handleShare()
        }
      }
      if payload.attachmentCount > 0, interaction.onSaveMessageAttachments != nil {
        let title = payload.attachmentCount == 1
          ? "Save Attachment to Library"
          : "Save Attachments to Library (\(payload.attachmentCount))"
        addPrimary(id: "save-attachments", title: title, symbol: "books.vertical") { [weak self] in
          self?.handleSaveAttachments()
        }
      }
    }

    if payload.canShowInfo, interaction.onShowMessageInfo != nil {
      footerItems.append(
        MacMessageMoreActionItem(
          id: "details",
          title: "Message Details",
          subtitle: payload.timestampLabel,
          systemImage: "info.circle"
        ) { [weak self] in
          self?.handleShowDetails()
        }
      )
    }

    guard !primaryItems.isEmpty || !footerItems.isEmpty else { return }

    let popover = NSPopover()
    popover.behavior = .transient
    popover.animates = true
    popover.delegate = self
    popover.appearance = NSAppearance(named: theme.isDark ? .darkAqua : .aqua)

    let rootView = MacMessageMorePopoverView(
      primaryItems: primaryItems,
      footerItems: footerItems,
      theme: theme,
      onInvoke: { [weak self] action in
        self?.dismissMorePopover()
        action()
      }
    )
    let hosting = NSHostingController(rootView: rootView)
    hosting.sizingOptions = .preferredContentSize
    popover.contentViewController = hosting

    morePopover = popover
    updateRowHoverOpacity()
    popover.show(relativeTo: moreButton.bounds, of: moreButton, preferredEdge: .maxY)
  }

  @objc private func handleCopyReasoning() {
    guard let reasoning = data?.payload.copyableReasoning, !reasoning.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(reasoning, forType: .string)
    interaction.onCopyReasoning?(reasoning)
  }

  @objc private func handleSaveImages() {
    guard let payload = data?.payload else { return }
    interaction.onSaveMessageImages?(payload.messageID)
  }

  @objc private func handleSaveToLibrary() {
    guard let payload = data?.payload else { return }
    interaction.onSaveMessageToLibrary?(payload.messageID)
  }

  @objc private func handleSaveAttachments() {
    guard let payload = data?.payload else { return }
    interaction.onSaveMessageAttachments?(payload.messageID)
  }

  @objc private func handleExportMarkdown() {
    guard let payload = data?.payload else { return }
    interaction.onExportMessageMarkdown?(payload.messageID)
  }

  @objc private func handleShare() {
    guard let payload = data?.payload, !payload.copyableMarkdown.isEmpty else { return }
    let markdown = payload.copyableMarkdown
    if let onShare = interaction.onShareMessage {
      onShare(payload.messageID, markdown)
    } else {
      DispatchQueue.main.async { [weak self] in
        guard let self, self.window != nil else { return }
        let picker = NSSharingServicePicker(items: [markdown])
        picker.show(relativeTo: self.moreButton.bounds, of: self.moreButton, preferredEdge: .maxY)
      }
    }
  }

  @objc private func handleShowDetails() {
    guard let payload = data?.payload else { return }
    interaction.onShowMessageInfo?(payload.messageID)
  }
}

private struct MacMessageMoreActionItem: Identifiable {
  let id: String
  let title: String
  var subtitle: String? = nil
  let systemImage: String
  let action: @MainActor () -> Void
}

private struct MacMessageMorePopoverView: View {
  let primaryItems: [MacMessageMoreActionItem]
  let footerItems: [MacMessageMoreActionItem]
  let theme: TranscriptTheme
  let onInvoke: @MainActor (@escaping @MainActor () -> Void) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      ForEach(primaryItems) { item in
        MacMessageMorePopoverRow(
          title: item.title,
          subtitle: item.subtitle,
          systemImage: item.systemImage,
          theme: theme
        ) {
          onInvoke(item.action)
        }
      }
      if !primaryItems.isEmpty && !footerItems.isEmpty {
        Rectangle()
          .fill(Color(nsColor: theme.borderRGBA.nsColor).opacity(0.75))
          .frame(height: 1)
          .padding(.horizontal, 6)
          .padding(.vertical, 4)
      }
      ForEach(footerItems) { item in
        MacMessageMorePopoverRow(
          title: item.title,
          subtitle: item.subtitle,
          systemImage: item.systemImage,
          theme: theme
        ) {
          onInvoke(item.action)
        }
      }
    }
    .padding(6)
    .frame(minWidth: 214, alignment: .leading)
    .background(Color(nsColor: theme.surfaceRGBA.nsColor))
    .environment(\.colorScheme, theme.isDark ? .dark : .light)
  }
}

private struct MacMessageMorePopoverRow: View {
  let title: String
  var subtitle: String? = nil
  let systemImage: String
  let theme: TranscriptTheme
  let action: () -> Void

  @State private var isHovered = false

  private var hasSubtitle: Bool {
    guard let subtitle else { return false }
    return !subtitle.isEmpty
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: systemImage)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(
            isHovered
              ? Color(nsColor: theme.accentRGBA.nsColor)
              : Color(nsColor: theme.textSecondaryRGBA.nsColor)
          )
          .frame(width: 16, alignment: .center)

        VStack(alignment: .leading, spacing: 1) {
          Text(title)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Color(nsColor: theme.textPrimaryRGBA.nsColor))
            .lineLimit(1)
            .truncationMode(.tail)

          if let subtitle, !subtitle.isEmpty {
            Text(subtitle)
              .font(.system(size: 10.5, weight: .regular))
              .foregroundStyle(Color(nsColor: theme.textSecondaryRGBA.nsColor))
              .lineLimit(1)
              .truncationMode(.tail)
          }
        }

        Spacer(minLength: 4)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, hasSubtitle ? 5 : 0)
      .frame(minHeight: hasSubtitle ? 36 : 28)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        isHovered
          ? Color(nsColor: theme.accentRGBA.nsColor).opacity(theme.isDark ? 0.20 : 0.12)
          : Color.clear,
        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: 0.12), value: isHovered)
  }
}

/// Custom AppKit capsule pill for the bottom message actions Sources button so horizontal
/// padding, icon-to-label spacing, vertical centering, and hover styling are exact.
@MainActor
private final class MacSourcesPillButton: NSView {
  var onTap: (() -> Void)?

  private let iconView = NSImageView()
  private var title: String = ""
  private var theme: TranscriptTheme = .defaultLight
  private var isHovered = false
  private var isPressed = false
  private var hoverTrackingArea: NSTrackingArea?

  private let horizontalPadding: CGFloat = 10
  private let iconTextSpacing: CGFloat = 5
  private let titleFont = NSFont.systemFont(ofSize: 11.5, weight: .medium)

  override var isFlipped: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.borderWidth = 0.6

    iconView.imageScaling = .scaleNone
    iconView.imageAlignment = .alignCenter
    addSubview(iconView)

    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  var requiredWidth: CGFloat {
    let iconW = resolvedIconSize.width
    let textW = ceil(measuredTitleSize.width)
    return ceil(horizontalPadding + iconW + iconTextSpacing + textW + horizontalPadding)
  }

  private var resolvedIconSize: NSSize {
    if let size = iconView.image?.size, size.width > 0, size.height > 0 {
      return NSSize(width: ceil(size.width), height: ceil(size.height))
    }
    return NSSize(width: 12, height: 12)
  }

  private var measuredTitleSize: NSSize {
    (title as NSString).size(withAttributes: [.font: titleFont])
  }

  func configure(
    title: String,
    symbol: NSImage?,
    theme: TranscriptTheme,
    toolTip: String
  ) {
    self.title = title
    self.theme = theme
    iconView.image = symbol
    self.toolTip = toolTip
    setAccessibilityLabel(toolTip)
    applyVisualState()
    needsLayout = true
    needsDisplay = true
  }

  func resetInteractionState() {
    isHovered = false
    isPressed = false
    applyVisualState()
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard !isHidden, alphaValue > 0.01 else { return nil }
    let local = convert(point, from: superview)
    return bounds.contains(local) ? self : nil
  }

  override func layout() {
    super.layout()
    layer?.cornerRadius = bounds.height * 0.5
    let iconSize = resolvedIconSize
    iconView.frame = NSRect(
      x: horizontalPadding,
      y: round((bounds.height - iconSize.height) * 0.5),
      width: iconSize.width,
      height: iconSize.height
    )
  }

  override func draw(_ dirtyRect: NSRect) {
    guard !title.isEmpty else { return }
    let textColor = (isHovered || isPressed)
      ? theme.textPrimaryRGBA.nsColor
      : theme.textSecondaryRGBA.nsColor
    let attrs: [NSAttributedString.Key: Any] = [
      .font: titleFont,
      .foregroundColor: textColor,
    ]
    let textSize = (title as NSString).size(withAttributes: attrs)
    let textOrigin = NSPoint(
      x: horizontalPadding + resolvedIconSize.width + iconTextSpacing,
      y: floor((bounds.height - textSize.height) * 0.5)
    )
    (title as NSString).draw(at: textOrigin, withAttributes: attrs)
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .pointingHand)
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = hoverTrackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self,
      userInfo: nil
    )
    addTrackingArea(area)
    hoverTrackingArea = area
  }

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)
    isHovered = true
    applyVisualState()
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)
    isHovered = false
    isPressed = false
    applyVisualState()
  }

  override func mouseDown(with event: NSEvent) {
    isPressed = true
    applyVisualState()
  }

  override func mouseUp(with event: NSEvent) {
    let wasPressed = isPressed
    isPressed = false
    applyVisualState()
    let point = convert(event.locationInWindow, from: nil)
    if wasPressed && bounds.contains(point) {
      onTap?()
    }
  }

  override func accessibilityPerformPress() -> Bool {
    onTap?()
    return onTap != nil
  }

  private func applyVisualState() {
    let tint = (isHovered || isPressed)
      ? theme.textPrimaryRGBA.nsColor
      : theme.textSecondaryRGBA.nsColor
    iconView.contentTintColor = tint
    if isPressed {
      layer?.backgroundColor = theme.inlineCodeBackgroundRGBA.cgColor
      layer?.borderColor = theme.borderRGBA.withAlpha(0.95).cgColor
    } else if isHovered {
      layer?.backgroundColor = theme.codeBackgroundRGBA.cgColor
      layer?.borderColor = theme.borderRGBA.withAlpha(0.95).cgColor
    } else {
      layer?.backgroundColor = theme.surfaceRGBA.cgColor
      layer?.borderColor = theme.borderRGBA.cgColor
    }
    needsDisplay = true
  }
}

// MARK: - Mermaid Diagram Cell

@MainActor
final class MacMermaidDiagramCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacMermaidDiagramCell")

  private let cardView = MacFlippedView()
  private let headerView = MacFlippedView()
  private let headerSeparator = NSView()
  private let titleLabel = NSTextField(labelWithString: "mermaid")
  private let sourceToggleButton = MacHoverButton(title: "Source", target: nil, action: nil)
  private let expandButton = MacHoverButton(title: "Zoom", target: nil, action: nil)
  private let copyButton = MacHoverButton(title: "Copy", target: nil, action: nil)
  private let canvasView = MacMermaidDiagramCanvasView()

  private var data: MermaidDiagramLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onToggleSource: (() -> Void)?
  private var onExpand: (@Sendable @MainActor (String) -> Void)?
  private var onCopyCode: (@Sendable @MainActor (String) -> Void)?
  private var copiedResetTask: Task<Void, Never>?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    cardView.wantsLayer = true
    cardView.layer?.cornerRadius = 11
    cardView.layer?.borderWidth = 0.5
    cardView.layer?.masksToBounds = true
    contentContainer.addSubview(cardView)

    headerView.wantsLayer = true
    cardView.addSubview(headerView)

    headerSeparator.wantsLayer = true
    cardView.addSubview(headerSeparator)

    titleLabel.font = .monospacedSystemFont(ofSize: 11.5, weight: .medium)
    titleLabel.lineBreakMode = .byTruncatingTail
    headerView.addSubview(titleLabel)

    configureHeaderButton(sourceToggleButton, action: #selector(handleToggleSource))
    configureHeaderButton(expandButton, action: #selector(handleExpand))
    configureHeaderButton(copyButton, action: #selector(handleCopy))

    cardView.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func configureHeaderButton(_ button: MacHoverButton, action: Selector) {
    button.bezelStyle = .inline
    button.isBordered = false
    button.hoverCornerRadius = 5
    button.target = self
    button.action = action
    headerView.addSubview(button)
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    cardView.frame = data.cardRect
    let width = data.cardRect.width
    headerView.frame = NSRect(x: 0, y: 0, width: width, height: data.headerHeight)
    headerSeparator.frame = NSRect(x: 0, y: data.headerHeight - 0.5, width: width, height: 0.5)

    let copyW: CGFloat = 46
    let zoomW: CGFloat = 44
    let srcW: CGFloat = 56
    let rightPad: CGFloat = 8
    let btnY = (data.headerHeight - 20) * 0.5

    copyButton.frame = NSRect(x: width - rightPad - copyW, y: btnY, width: copyW, height: 20)
    expandButton.frame = NSRect(x: copyButton.frame.minX - zoomW - 4, y: btnY, width: zoomW, height: 20)
    sourceToggleButton.frame = NSRect(x: expandButton.frame.minX - srcW - 4, y: btnY, width: srcW, height: 20)
    titleLabel.frame = NSRect(
      x: 12,
      y: (data.headerHeight - 16) * 0.5,
      width: max(sourceToggleButton.frame.minX - 18, 40),
      height: 16
    )

    canvasView.frame = NSRect(
      x: 0,
      y: data.headerHeight,
      width: width,
      height: data.contentRect.height
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    copiedResetTask?.cancel()
    copiedResetTask = nil
    data = nil
    onToggleSource = nil
    onExpand = nil
    onCopyCode = nil
    sourceToggleButton.resetHoverState()
    expandButton.resetHoverState()
    copyButton.resetHoverState()
    canvasView.update(data: nil, theme: .defaultLight, onClickExpand: nil)
  }

  func configure(
    data: MermaidDiagramLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    onToggleSource: (() -> Void)?,
    onExpand: (@Sendable @MainActor (String) -> Void)?,
    onCopyCode: (@Sendable @MainActor (String) -> Void)?
  ) {
    copiedResetTask?.cancel()
    copiedResetTask = nil
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.theme = theme
    self.onToggleSource = onToggleSource
    self.onExpand = onExpand
    self.onCopyCode = onCopyCode

    cardView.layer?.backgroundColor = theme.surfaceRGBA.cgColor
    cardView.layer?.borderColor = theme.borderRGBA.withAlpha(0.75).cgColor
    headerView.layer?.backgroundColor = theme.surfaceRGBA.cgColor
    headerSeparator.layer?.backgroundColor = theme.borderRGBA.withAlpha(0.6).cgColor
    titleLabel.textColor = theme.textSecondaryRGBA.nsColor

    let activeColor = theme.accentRGBA.nsColor
    let mutedColor = theme.textSecondaryRGBA.nsColor
    let buttonFont = NSFont.systemFont(ofSize: 11.5, weight: .medium)
    let showingSource = data?.isShowingSource ?? false
    sourceToggleButton.hoverTheme = theme
    expandButton.hoverTheme = theme
    copyButton.hoverTheme = theme

    sourceToggleButton.attributedTitle = NSAttributedString(
      string: showingSource ? "Diagram" : "Source",
      attributes: [.font: buttonFont, .foregroundColor: showingSource ? activeColor : mutedColor]
    )
    sourceToggleButton.setAccessibilityLabel(showingSource ? "Show Mermaid diagram" : "Show Mermaid source")
    expandButton.attributedTitle = NSAttributedString(
      string: "Zoom",
      attributes: [.font: buttonFont, .foregroundColor: mutedColor]
    )
    expandButton.setAccessibilityLabel("Zoom Mermaid diagram")
    copyButton.attributedTitle = NSAttributedString(
      string: "Copy",
      attributes: [.font: buttonFont, .foregroundColor: mutedColor]
    )
    copyButton.setAccessibilityLabel("Copy Mermaid source")

    canvasView.update(
      data: data,
      theme: theme,
      onClickExpand: { [weak self] in
        self?.handleExpand()
      }
    )
    needsLayout = true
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
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(source, forType: .string)
    onCopyCode?(source)

    let buttonFont = NSFont.systemFont(ofSize: 11.5, weight: .medium)
    copyButton.attributedTitle = NSAttributedString(
      string: "Copied",
      attributes: [.font: buttonFont, .foregroundColor: theme.accentRGBA.nsColor]
    )
    copiedResetTask?.cancel()
    copiedResetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(1500))
      guard let self, !Task.isCancelled else { return }
      self.copyButton.attributedTitle = NSAttributedString(
        string: "Copy",
        attributes: [
          .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
          .foregroundColor: self.theme.textSecondaryRGBA.nsColor,
        ]
      )
    }
  }
}

@MainActor
private final class MacMermaidDiagramCanvasView: MacCrispCanvasView {
  private var data: MermaidDiagramLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var onClickExpand: (() -> Void)?

  override var isFlipped: Bool { true }

  func update(
    data: MermaidDiagramLayoutData?,
    theme: TranscriptTheme,
    onClickExpand: (() -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.onClickExpand = onClickExpand
    setAccessibilityElement(data != nil)
    setAccessibilityRole(.image)
    setAccessibilityLabel("Mermaid diagram")
    needsDisplay = true
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    CoreTextBlockDrawer.drawMermaidDiagramBody(data, in: context, theme: theme)
  }

  override func mouseDown(with event: NSEvent) {
    guard data != nil else {
      super.mouseDown(with: event)
      return
    }
  }

  override func mouseUp(with event: NSEvent) {
    if event.clickCount == 1 {
      onClickExpand?()
      return
    }
    super.mouseUp(with: event)
  }
}

// MARK: - Inline Image Cell (Remote URL & Base64 `data:image/`)

@MainActor
final class MacInlineImageCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacInlineImageCell")

  private let canvasView = MacInlineImageCanvasView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(canvasView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    canvasView.frame = contentContainer.bounds
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    canvasView.update(data: nil, theme: .defaultLight, interaction: .none, onRetry: nil)
  }

  func configure(
    data: InlineImageLayoutData?,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    interaction: TranscriptInteraction,
    onRetry: (() -> Void)? = nil
  ) {
    self.maxContentWidth = maxContentWidth
    canvasView.update(data: data, theme: theme, interaction: interaction, onRetry: onRetry)
    needsLayout = true
  }
}

@MainActor
private final class MacInlineImageCanvasView: MacCrispCanvasView {
  private var data: InlineImageLayoutData?
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var onRetry: (() -> Void)?

  override var isFlipped: Bool { true }

  func update(
    data: InlineImageLayoutData?,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction,
    onRetry: (() -> Void)?
  ) {
    self.data = data
    self.theme = theme
    self.interaction = interaction
    self.onRetry = onRetry
    setAccessibilityElement(data != nil)
    setAccessibilityRole(.image)
    setAccessibilityLabel(data?.altText ?? (data?.isFailed == true ? "Image unavailable" : "Image"))
    window?.invalidateCursorRects(for: self)
    needsDisplay = true
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    if let data, data.renderedImage != nil || data.isFailed {
      addCursorRect(data.cardRect, cursor: .pointingHand)
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    CoreTextBlockDrawer.drawInlineImage(data, in: context, theme: theme)
  }

  override func mouseDown(with event: NSEvent) {
    guard data != nil else {
      super.mouseDown(with: event)
      return
    }
  }

  override func mouseUp(with event: NSEvent) {
    guard event.clickCount == 1, let data else {
      super.mouseUp(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    if data.cardRect.contains(point) {
      if data.renderedImage != nil {
        interaction.onOpenInlineImage?(data.urlString, data.altText)
        return
      }
      if data.isFailed {
        onRetry?()
        return
      }
    }
    super.mouseUp(with: event)
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard let data, data.renderedImage != nil else { return nil }
    let point = convert(event.locationInWindow, from: nil)
    guard data.cardRect.contains(point) else { return nil }

    let menu = NSMenu()
    let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
    if interaction.onOpenInlineImage != nil {
      let item = NSMenuItem(title: "Open Preview", action: #selector(handleOpenPreview), keyEquivalent: "")
      item.target = self
      item.image = NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
      menu.addItem(item)
    }
    if interaction.onCopyInlineImage != nil {
      let item = NSMenuItem(title: "Copy Image", action: #selector(handleCopyImage), keyEquivalent: "")
      item.target = self
      item.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
      menu.addItem(item)
    }
    if interaction.onSaveInlineImage != nil {
      let item = NSMenuItem(title: "Save Image…", action: #selector(handleSaveImage), keyEquivalent: "")
      item.target = self
      item.image = NSImage(systemSymbolName: "square.and.arrow.down", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
      menu.addItem(item)
    }
    return menu.items.isEmpty ? nil : menu
  }

  @objc private func handleOpenPreview() {
    guard let data else { return }
    interaction.onOpenInlineImage?(data.urlString, data.altText)
  }

  @objc private func handleCopyImage() {
    guard let data else { return }
    interaction.onCopyInlineImage?(data.urlString)
  }

  @objc private func handleSaveImage() {
    guard let data else { return }
    interaction.onSaveInlineImage?(data.urlString)
  }
}

// MARK: - Attachment Strip Cell (User & Assistant Messages)

@MainActor
final class MacAttachmentStripCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacAttachmentStripCell")

  private let stripCanvas = MacAttachmentStripCanvasView()
  private lazy var horizontalScrollView = MacPassthroughHorizontalScrollView(contentView: stripCanvas)
  private var data: AttachmentStripLayoutData?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    contentContainer.addSubview(horizontalScrollView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    guard let data else { return }
    horizontalScrollView.frame = data.stripRect
    horizontalScrollView.setContentSize(
      CGSize(width: data.contentWidth, height: data.contentHeight)
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    data = nil
    horizontalScrollView.resetScrollPosition()
    stripCanvas.update(data: nil, messageID: "", theme: .defaultLight, interaction: .none)
  }

  func configure(
    data: AttachmentStripLayoutData?,
    messageID: String,
    theme: TranscriptTheme,
    maxContentWidth: CGFloat,
    interaction: TranscriptInteraction
  ) {
    self.maxContentWidth = maxContentWidth
    self.data = data
    stripCanvas.update(
      data: data,
      messageID: messageID,
      theme: theme,
      interaction: interaction
    )
    needsLayout = true
  }
}

@MainActor
private final class MacAttachmentStripCanvasView: MacCrispCanvasView {
  private var data: AttachmentStripLayoutData?
  private var messageID: String = ""
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var contextAttachmentID: String?

  override var isFlipped: Bool { true }

  func update(
    data: AttachmentStripLayoutData?,
    messageID: String,
    theme: TranscriptTheme,
    interaction: TranscriptInteraction
  ) {
    self.data = data
    self.messageID = messageID
    self.theme = theme
    self.interaction = interaction
    self.contextAttachmentID = nil
    if let data, !data.tiles.isEmpty {
      let names = data.tiles.map { "\($0.item.filename) (\($0.item.isImage ? "Image" : "File"))" }
        .joined(separator: ", ")
      setAccessibilityElement(true)
      setAccessibilityRole(.button)
      setAccessibilityLabel("Attachments: \(names)")
    } else {
      setAccessibilityElement(false)
      setAccessibilityLabel(nil)
    }
    window?.invalidateCursorRects(for: self)
    needsDisplay = true
  }

  override func accessibilityPerformPress() -> Bool {
    guard let first = data?.tiles.first, let open = interaction.onOpenAttachment else {
      return false
    }
    open(messageID, first.item.id)
    return true
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    guard let data else { return }
    for tile in data.tiles {
      addCursorRect(tile.frame, cursor: .pointingHand)
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let data, let context = NSGraphicsContext.current?.cgContext else { return }
    CoreTextBlockDrawer.drawAttachmentStrip(data, in: context, theme: theme)
  }

  override func mouseDown(with event: NSEvent) {
    guard data != nil else {
      super.mouseDown(with: event)
      return
    }
  }

  override func mouseUp(with event: NSEvent) {
    guard event.clickCount == 1, let data else {
      super.mouseUp(with: event)
      return
    }
    let point = convert(event.locationInWindow, from: nil)
    for tile in data.tiles where tile.frame.contains(point) {
      interaction.onOpenAttachment?(messageID, tile.item.id)
      return
    }
    super.mouseUp(with: event)
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    guard let data else { return nil }
    let point = convert(event.locationInWindow, from: nil)
    guard let tile = data.tiles.first(where: { $0.frame.contains(point) }) else { return nil }
    contextAttachmentID = tile.item.id

    let menu = NSMenu()
    let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
    if interaction.onOpenAttachment != nil {
      let previewItem = NSMenuItem(title: "Preview", action: #selector(handlePreview), keyEquivalent: "")
      previewItem.target = self
      previewItem.image = NSImage(systemSymbolName: "eye", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
      menu.addItem(previewItem)
    }
    if interaction.onSaveAttachmentToLibrary != nil {
      let saveItem = NSMenuItem(
        title: "Save to Library",
        action: #selector(handleSaveToLibrary),
        keyEquivalent: ""
      )
      saveItem.target = self
      saveItem.image = NSImage(systemSymbolName: "books.vertical", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
      menu.addItem(saveItem)
    }
    return menu.items.isEmpty ? nil : menu
  }

  @objc private func handlePreview() {
    guard let attachmentID = contextAttachmentID else { return }
    interaction.onOpenAttachment?(messageID, attachmentID)
  }

  @objc private func handleSaveToLibrary() {
    guard let attachmentID = contextAttachmentID else { return }
    interaction.onSaveAttachmentToLibrary?(messageID, attachmentID)
  }
}

// MARK: - Sandboxed HTML/SVG Artifact WebView (Lazy, Non-Persistent, Strict CSP, Scroll Passthrough)

@MainActor
private final class MacPassthroughWKWebView: WKWebView {
  var forwardsVerticalScroll: Bool = true

  override func scrollWheel(with event: NSEvent) {
    if forwardsVerticalScroll, !event.modifierFlags.contains(.shift) {
      nextResponder?.scrollWheel(with: event)
      return
    }
    super.scrollWheel(with: event)
  }
}

@MainActor
private final class MacInlineSandboxedArtifactWebView: NSView, WKNavigationDelegate {
  private struct LoadKey: Equatable {
    let content: String
    let kind: ArtifactPreviewKind
    let isDark: Bool
  }

  private var webView: MacPassthroughWKWebView?
  private var activeKind: ArtifactPreviewKind?
  private var lastKey: LoadKey?
  private var onOpenURL: (@Sendable @MainActor (URL) -> Void)?

  override var isFlipped: Bool { true }

  override func layout() {
    super.layout()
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

      let created = MacPassthroughWKWebView(frame: bounds, configuration: config)
      created.forwardsVerticalScroll = true
      created.navigationDelegate = self
      created.setValue(false, forKey: "drawsBackground")
      created.setAccessibilityLabel(kind == .svg ? "SVG preview" : "HTML preview")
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
        NSWorkspace.shared.open(url)
      }
    }
    return .cancel
  }
}

// MARK: - Hosted Interactive SwiftUI Card Cell (MCP Approvals & Elicitations)

@MainActor
final class MacInteractiveCardCellView: MacCenteredBlockCellView {
  static let reuseIdentifier = NSUserInterfaceItemIdentifier("BYOKMacInteractiveCardCell")

  private var hostingView: NSHostingView<AnyView>?
  private var data: InteractiveCardLayoutData?
  private var configuredCardID: String?
  private var configuredRevision: UInt64?
  private var lastReportedHeight: CGFloat = 0
  private var onMeasuredHeight: ((String, CGFloat) -> Void)?

  override func layout() {
    super.layout()
    guard let data, let hostingView else { return }
    hostingView.frame = data.cardRect
    measureAndReportHeightIfNeeded(for: data)
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    data = nil
    configuredCardID = nil
    configuredRevision = nil
    lastReportedHeight = 0
    onMeasuredHeight = nil
    hostingView?.rootView = AnyView(EmptyView())
    hostingView?.isHidden = true
  }

  func configure(
    data: InteractiveCardLayoutData?,
    cardView: AnyView?,
    maxContentWidth: CGFloat,
    onMeasuredHeight: ((String, CGFloat) -> Void)?
  ) {
    self.maxContentWidth = maxContentWidth
    self.data = data
    self.onMeasuredHeight = onMeasuredHeight

    guard let data, let cardView else {
      configuredCardID = nil
      configuredRevision = nil
      hostingView?.rootView = AnyView(EmptyView())
      hostingView?.isHidden = true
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

    if let existing = hostingView {
      if configuredCardID != data.cardID || configuredRevision != data.revision {
        existing.rootView = wrapped
        configuredCardID = data.cardID
        configuredRevision = data.revision
        lastReportedHeight = data.cardRect.height
      }
      existing.isHidden = false
    } else {
      let host = NSHostingView(rootView: wrapped)
      contentContainer.addSubview(host)
      hostingView = host
      configuredCardID = data.cardID
      configuredRevision = data.revision
      lastReportedHeight = data.cardRect.height
    }

    needsLayout = true
  }

  private func measureAndReportHeightIfNeeded(for data: InteractiveCardLayoutData) {
    guard let host = hostingView, data.cardRect.width > 40 else { return }
    let fitting = host.fittingSize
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
