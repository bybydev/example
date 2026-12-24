#if canImport(AppKit)
import AppKit
import QuartzCore

/// Pure AppKit horizontal passthrough scroll container (zero `NSHostingView`) for wide
/// code blocks, tables, and display math inside an `NSTableView`.
///
/// Vertical scroll gestures pass cleanly up the responder chain to the enclosing
/// transcript `NSScrollView`; horizontal trackpad swipes, horizontal mice, and
/// `Shift + Scroll` pan horizontally with a subtle auto-fading thumb indicator.
@MainActor
final class MacPassthroughHorizontalScrollView: NSView {
  private enum Axis {
    case horizontal
    case vertical
  }

  private enum RouteDecision {
    case passthrough
    case consume
    case horizontal(delta: CGFloat)
  }

  private static let discreteWheelPointsPerLine: CGFloat = 12
  private static let horizontalAxisBias: CGFloat = 1.15

  private let contentView: NSView
  private let indicatorLayer = CALayer()
  private var contentSize: CGSize = .zero
  private var horizontalOffset: CGFloat = 0
  private var lockedAxis: Axis?
  private var isIndicatorHighlighted = false
  private var indicatorFadeTask: Task<Void, Never>?

  var onScrollOffsetChanged: ((_ offset: CGFloat, _ maxOffset: CGFloat) -> Void)?

  override var isFlipped: Bool { true }

  init(contentView: NSView) {
    self.contentView = contentView
    super.init(frame: .zero)
    wantsLayer = true
    layer?.masksToBounds = true
    addSubview(contentView)

    indicatorLayer.cornerRadius = 1.75
    indicatorLayer.zPosition = 10
    indicatorLayer.isHidden = true
    layer?.addSublayer(indicatorLayer)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func setContentSize(_ size: CGSize) {
    contentSize = size
    let maxOffset = max(contentSize.width - bounds.width, 0)
    horizontalOffset = min(max(horizontalOffset, 0), maxOffset)
    layoutContent()
  }

  func resetScrollPosition() {
    horizontalOffset = 0
    lockedAxis = nil
    indicatorFadeTask?.cancel()
    indicatorFadeTask = nil
    isIndicatorHighlighted = false
    layoutContent()
  }

  override func layout() {
    super.layout()
    let maxOffset = max(contentSize.width - bounds.width, 0)
    horizontalOffset = min(max(horizontalOffset, 0), maxOffset)
    layoutContent()
  }

  override func viewWillMove(toWindow newWindow: NSWindow?) {
    super.viewWillMove(toWindow: newWindow)
    if newWindow == nil {
      indicatorFadeTask?.cancel()
      indicatorFadeTask = nil
      lockedAxis = nil
    }
  }

  override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    updateIndicatorColor()
  }

  override func scrollWheel(with event: NSEvent) {
    let maxOffset = max(contentSize.width - bounds.width, 0)
    let decision = routeWheel(
      deltaX: event.scrollingDeltaX,
      deltaY: event.scrollingDeltaY,
      hasPreciseDeltas: event.hasPreciseScrollingDeltas,
      modifierFlags: event.modifierFlags,
      phase: event.phase,
      momentumPhase: event.momentumPhase,
      canScrollHorizontally: maxOffset > 0.5
    )

    switch decision {
    case .passthrough:
      super.scrollWheel(with: event)
    case .consume:
      break
    case .horizontal(let delta):
      guard delta != 0, maxOffset > 0.5 else { return }
      let nextOffset = min(max(horizontalOffset - delta, 0), maxOffset)
      if abs(nextOffset - horizontalOffset) > 0.1 {
        horizontalOffset = nextOffset
        layoutContent()
      }
      highlightIndicatorTemporarily()
    }
  }

  private func layoutContent() {
    let width = max(contentSize.width, bounds.width, 1)
    let height = max(contentSize.height, bounds.height, 1)
    let targetFrame = NSRect(x: -horizontalOffset, y: 0, width: width, height: height)
    if contentView.frame != targetFrame {
      contentView.frame = targetFrame
    }
    updateIndicatorLayer()
    let maxOffset = max(contentSize.width - bounds.width, 0)
    onScrollOffsetChanged?(horizontalOffset, maxOffset)
  }

  private func routeWheel(
    deltaX: CGFloat,
    deltaY: CGFloat,
    hasPreciseDeltas: Bool,
    modifierFlags: NSEvent.ModifierFlags,
    phase: NSEvent.Phase,
    momentumPhase: NSEvent.Phase,
    canScrollHorizontally: Bool
  ) -> RouteDecision {
    if phase == .mayBegin || phase == .began {
      lockedAxis = nil
    }
    if phase == .cancelled || momentumPhase == .cancelled {
      let wasHorizontal = lockedAxis == .horizontal
      lockedAxis = nil
      return wasHorizontal ? .consume : .passthrough
    }

    let isDiscreteEvent = phase.isEmpty && momentumPhase.isEmpty
    if isDiscreteEvent {
      lockedAxis = nil
    }

    let scale: CGFloat = hasPreciseDeltas ? 1 : Self.discreteWheelPointsPerLine
    guard canScrollHorizontally else {
      if momentumPhase == .ended { lockedAxis = nil }
      return .passthrough
    }

    if modifierFlags.contains(.shift) {
      let rawDelta = abs(deltaY) >= abs(deltaX) ? deltaY : deltaX
      if !isDiscreteEvent && phase != .mayBegin {
        lockedAxis = .horizontal
      }
      if momentumPhase == .ended { lockedAxis = nil }
      if rawDelta != 0 {
        return .horizontal(delta: rawDelta * scale)
      }
      return phase == .mayBegin ? .passthrough : .consume
    }

    if phase == .mayBegin {
      return .passthrough
    }

    if phase.isEmpty && !momentumPhase.isEmpty {
      let wasHorizontal = lockedAxis == .horizontal
      if momentumPhase == .ended { lockedAxis = nil }
      guard wasHorizontal else { return .passthrough }
      return deltaX != 0 ? .horizontal(delta: deltaX * scale) : .consume
    }

    if isDiscreteEvent {
      if deltaX != 0 && abs(deltaX) > abs(deltaY) {
        return .horizontal(delta: deltaX * scale)
      }
      return .passthrough
    }

    if lockedAxis == nil {
      if deltaX == 0 && deltaY == 0 {
        return .consume
      }
      if abs(deltaX) > abs(deltaY) * Self.horizontalAxisBias {
        lockedAxis = .horizontal
      } else {
        lockedAxis = .vertical
      }
    }

    switch lockedAxis {
    case .horizontal:
      return deltaX != 0 ? .horizontal(delta: deltaX * scale) : .consume
    case .vertical, .none:
      return .passthrough
    }
  }

  private func updateIndicatorLayer() {
    if indicatorLayer.superlayer == nil, let backingLayer = layer {
      backingLayer.addSublayer(indicatorLayer)
    }
    let maxOffset = max(contentSize.width - bounds.width, 0)
    guard maxOffset > 0.5, bounds.width > 24, bounds.height > 10 else {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      indicatorLayer.isHidden = true
      CATransaction.commit()
      return
    }

    let horizontalInset: CGFloat = 6
    let indicatorHeight: CGFloat = 3.5
    let bottomInset: CGFloat = 3
    let trackWidth = max(bounds.width - horizontalInset * 2, 0)
    let visibleRatio = bounds.width / max(contentSize.width, 1)
    let thumbWidth = min(trackWidth, max(28, trackWidth * visibleRatio))
    let progress = min(max(horizontalOffset / maxOffset, 0), 1)
    let thumbX = horizontalInset + progress * max(trackWidth - thumbWidth, 0)
    let thumbY = max(bounds.height - indicatorHeight - bottomInset, 0)

    CATransaction.begin()
    CATransaction.setDisableActions(true)
    indicatorLayer.isHidden = false
    indicatorLayer.frame = CGRect(
      x: thumbX,
      y: thumbY,
      width: thumbWidth,
      height: indicatorHeight
    )
    CATransaction.commit()
    updateIndicatorColor()
  }

  private func updateIndicatorColor() {
    effectiveAppearance.performAsCurrentDrawingAppearance {
      indicatorLayer.backgroundColor = NSColor.labelColor
        .withAlphaComponent(isIndicatorHighlighted ? 0.36 : 0.16)
        .cgColor
    }
  }

  private func highlightIndicatorTemporarily() {
    if !isIndicatorHighlighted {
      isIndicatorHighlighted = true
      updateIndicatorColor()
    }
    indicatorFadeTask?.cancel()
    indicatorFadeTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(900))
      guard let self, !Task.isCancelled else { return }
      self.isIndicatorHighlighted = false
      self.updateIndicatorColor()
    }
  }
}
#endif
