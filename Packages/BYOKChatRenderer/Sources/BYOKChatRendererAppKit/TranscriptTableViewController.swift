#if canImport(AppKit)
import AppKit
import BYOKChatRendererCore
import QuartzCore
import SwiftUI

/// Native AppKit transcript host backed by `NSScrollView` + single-column `NSTableView`
/// (`usesAutomaticRowHeights = false`) with O(1) `tableView(_:heightOfRow:)`, Tier 1/2/3
/// off-main layout, atomic above-viewport anchor preservation, and resize anchoring.
@MainActor
public final class TranscriptTableViewController: NSViewController,
  NSTableViewDataSource,
  NSTableViewDelegate
{
  private let scrollView = NSScrollView()
  private let tableView = NSTableView()
  private let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("BYOKTranscriptColumn"))
  private let layoutEngine: TranscriptLayoutEngine

  private var heightIndex = FenwickHeightIndex()
  private var messages: [TranscriptInputMessage] = []
  private var interactiveCards: [TranscriptInteractiveCardDescriptor] = []
  private var interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)?
  private var measuredInteractiveCardHeights: [String: CGFloat] = [:]
  private var inputMessageByID: [String: TranscriptInputMessage] = [:]
  private var blocks: [TranscriptBlock] = []
  private var targetBlocks: [TranscriptBlock]?
  private var flattener = IncrementalTranscriptFlattener()
  private var snapshotsByBlockID: [TranscriptBlock.ID: BlockLayoutSnapshot] = [:]
  private var displayStatesByBlockID: [TranscriptBlock.ID: BlockDisplayState] = [:]
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var searchState: TranscriptSearchState = .empty
  private var searchIndex: TranscriptSearchIndex = .empty
  private var searchIndexTask: Task<Void, Never>?
  private var searchIndexGeneration: UInt64 = 0
  private var pendingScrollTarget: TranscriptScrollTarget?
  private var lastHandledScrollTargetToken: String?
  private var scrollTargetTask: Task<Void, Never>?
  private var maxContentWidth: CGFloat = 740
  private var bottomInset: CGFloat = 120
  private var topInset: CGFloat = 24
  private var isActive = true
  private var lastEffectiveContentWidth: CGFloat = 0

  private var hasCompletedInitialBottomAnchor = false
  private var isPinnedToBottom = true
  private var isUserScrolling = false
  private var isApplyingProgrammaticScroll = false
  private var lastReportedNearBottom = true
  private var scrollToBottomGeneration: UInt64 = 0

  private var tier1Task: Task<Void, Never>?
  private var prefetchTask: Task<Void, Never>?
  private var incrementalUpdateTask: Task<Void, Never>?
  private var tailUpdateTask: Task<Void, Never>?
  private var inlineImageLoadTasks: [TranscriptBlock.ID: Task<Void, Never>] = [:]
  private var layoutGeneration: UInt64 = 0

  public var onScrollStateChange: ((_ isNearBottom: Bool, _ userDidScroll: Bool) -> Void)?
  public var onInitialLayoutReady: (() -> Void)?

  public init(layoutEngine: TranscriptLayoutEngine = TranscriptLayoutEngine()) {
    self.layoutEngine = layoutEngine
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  public override func loadView() {
    let root = NSView(frame: NSRect(x: 0, y: 0, width: 740, height: 600))
    root.wantsLayer = true
    view = root
  }

  public override func viewDidLoad() {
    super.viewDidLoad()

    scrollView.drawsBackground = false
    scrollView.hasVerticalScroller = true
    scrollView.hasHorizontalScroller = false
    scrollView.autohidesScrollers = true
    scrollView.automaticallyAdjustsContentInsets = false
    scrollView.contentInsets = NSEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0)
    scrollView.scrollerInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    scrollView.contentView.postsBoundsChangedNotifications = true
    scrollView.contentView.drawsBackground = false

    tableView.headerView = nil
    tableView.backgroundColor = .clear
    tableView.usesAutomaticRowHeights = false
    tableView.selectionHighlightStyle = .none
    tableView.intercellSpacing = .zero
    tableView.rowSizeStyle = .custom
    tableView.style = .plain
    tableView.focusRingType = .none
    tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

    column.resizingMask = .autoresizingMask
    column.minWidth = 200
    tableView.addTableColumn(column)
    tableView.dataSource = self
    tableView.delegate = self

    scrollView.documentView = tableView
    view.addSubview(scrollView)

    NSLayoutConstraint.activate([
      scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      scrollView.topAnchor.constraint(equalTo: view.topAnchor),
      scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])

    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(handleClipBoundsChanged(_:)),
      name: NSView.boundsDidChangeNotification,
      object: scrollView.contentView
    )
    center.addObserver(
      self,
      selector: #selector(handleWillStartLiveScroll(_:)),
      name: NSScrollView.willStartLiveScrollNotification,
      object: scrollView
    )
    center.addObserver(
      self,
      selector: #selector(handleDidEndLiveScroll(_:)),
      name: NSScrollView.didEndLiveScrollNotification,
      object: scrollView
    )
  }

  public override func viewDidLayout() {
    super.viewDidLayout()
    let viewportWidth = max(scrollView.contentSize.width, view.bounds.width)
    guard viewportWidth > 1 else { return }

    if abs(column.width - viewportWidth) > 0.5 {
      column.width = viewportWidth
    }

    let effectiveWidth = min(viewportWidth, maxContentWidth)
    if abs(effectiveWidth - lastEffectiveContentWidth) > 0.5 {
      let anchor = captureReadingAnchor()
      lastEffectiveContentWidth = effectiveWidth
      if let pending = targetBlocks {
        incrementalUpdateTask?.cancel()
        incrementalUpdateTask = nil
        tailUpdateTask?.cancel()
        tailUpdateTask = nil
        blocks = pending
        targetBlocks = nil
      }
      if !blocks.isEmpty {
        relayoutForGeometryOrThemeChange(preserving: anchor)
      }
    }
  }

  // MARK: - Public Updates

  public func update(
    messages newMessages: [TranscriptInputMessage],
    interactiveCards newInteractiveCards: [TranscriptInteractiveCardDescriptor] = [],
    interactiveCardViewBuilder newInteractiveCardViewBuilder: (@MainActor (String) -> AnyView?)? = nil,
    theme newTheme: TranscriptTheme,
    bottomInset newBottomInset: CGFloat,
    maxContentWidth newMaxWidth: CGFloat,
    isActive newIsActive: Bool,
    searchState newSearchState: TranscriptSearchState = .empty,
    scrollTarget newScrollTarget: TranscriptScrollTarget? = nil,
    interaction newInteraction: TranscriptInteraction
  ) {
    interaction = newInteraction
    interactiveCardViewBuilder = newInteractiveCardViewBuilder

    let activeChanged = newIsActive != isActive
    isActive = newIsActive
    if !isActive {
      prefetchTask?.cancel()
      prefetchTask = nil
    }

    if abs(newBottomInset - bottomInset) > 0.5 {
      bottomInset = max(0, newBottomInset)
      scrollView.contentInsets = NSEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0)
      if isPinnedToBottom && !isUserScrolling && hasCompletedInitialBottomAnchor {
        scrollToBottomImmediate()
      }
    }

    let widthCapChanged = abs(newMaxWidth - maxContentWidth) > 0.5
    if widthCapChanged {
      maxContentWidth = max(240, newMaxWidth)
    }

    let resolvedCards = newInteractiveCards.map { card -> TranscriptInteractiveCardDescriptor in
      if let measured = measuredInteractiveCardHeights[card.id] {
        return TranscriptInteractiveCardDescriptor(
          id: card.id,
          estimatedHeight: measured,
          revision: card.revision
        )
      }
      return card
    }
    let activeCardIDs = Set(resolvedCards.map(\.id))
    measuredInteractiveCardHeights = measuredInteractiveCardHeights.filter { activeCardIDs.contains($0.key) }

    let searchChanged = newSearchState != searchState
    let queryChanged = newSearchState.normalizedQuery != searchState.normalizedQuery
    if searchChanged {
      searchState = newSearchState
    }

    let hasNewScrollTarget: Bool = {
      guard let target = newScrollTarget, target.token != lastHandledScrollTargetToken else {
        return false
      }
      pendingScrollTarget = target
      return true
    }()

    let themeChanged = newTheme != theme
    let messagesChanged = newMessages != messages
    let cardsChanged = resolvedCards != interactiveCards

    if !themeChanged && !messagesChanged && !cardsChanged && !widthCapChanged {
      if searchChanged {
        if queryChanged {
          rebuildSearchIndex()
        }
        refreshSearchHighlightsOnVisibleRows()
      }
      if hasNewScrollTarget, hasCompletedInitialBottomAnchor {
        executePendingScrollTargetIfNeeded()
      }
      if activeChanged && isActive && !blocks.isEmpty {
        scheduleVisiblePrefetchWindow()
      }
      return
    }

    theme = newTheme
    messages = newMessages
    interactiveCards = resolvedCards

    let newBlocks: [TranscriptBlock]
    if messagesChanged || cardsChanged {
      if messagesChanged {
        inputMessageByID = Dictionary(
          newMessages.map { ($0.id, $0) },
          uniquingKeysWith: { _, latest in latest }
        )
      }
      newBlocks = flattener.flatten(newMessages, interactiveCards: resolvedCards)
    } else {
      newBlocks = targetBlocks ?? blocks
    }

    let effectiveWidth = resolvedContentWidth()
    lastEffectiveContentWidth = effectiveWidth

    if themeChanged || widthCapChanged {
      let anchor = captureReadingAnchor()
      incrementalUpdateTask?.cancel()
      incrementalUpdateTask = nil
      tailUpdateTask?.cancel()
      tailUpdateTask = nil
      cancelAllInlineImageLoads()
      targetBlocks = nil
      blocks = newBlocks
      rebuildSearchIndex()
      snapshotsByBlockID.removeAll(keepingCapacity: true)
      relayoutForGeometryOrThemeChange(preserving: anchor)
      return
    }

    let isColdOpen = blocks.isEmpty || (blocks.first?.messageID != newBlocks.first?.messageID)

    // Same-conversation live updates: avoid `tableView.reloadData()` so streaming block
    // transitions, stream completion, and interactive MCP cards commit atomically with zero flash.
    if !isColdOpen, (messagesChanged || cardsChanged) {
      let sameIDPrefix = Self.commonSameIDPrefixCount(blocks, newBlocks)

      // Fast path 1: single streaming tail text update (same row count & IDs, only last block changed).
      if incrementalUpdateTask == nil,
        targetBlocks == nil,
        blocks.count == newBlocks.count,
        sameIDPrefix == blocks.count,
        !blocks.isEmpty,
        blocks.dropLast().elementsEqual(newBlocks.dropLast(), by: { $0.contentHash == $1.contentHash })
      {
        let lastIndex = blocks.count - 1
        blocks[lastIndex] = newBlocks[lastIndex]
        updateStreamingTailBlock(at: lastIndex, width: effectiveWidth)
        return
      }

      // Fast path 2: staged incremental diff (pre-measure changed visible/tail + inserted rows off-main,
      // then apply `removeRows`/`insertRows`/`noteHeightOfRows`/`reconfigureCellView` in one frame).
      if sameIDPrefix > 0 {
        let visibleRows = tableView.rows(in: scrollView.contentView.bounds)
        let visibleLower = visibleRows.length > 0 ? max(0, visibleRows.location - 4) : 0
        let visibleUpper = visibleRows.length > 0
          ? min(newBlocks.count, visibleRows.location + visibleRows.length + 6)
          : min(newBlocks.count, 24)
        let tailStart = max(0, newBlocks.count - 12)

        var priorityIndices: [Int] = []
        var offscreenDirtyIDs: Set<TranscriptBlock.ID> = []

        for idx in 0..<sameIDPrefix {
          let block = newBlocks[idx]
          let snapshotStale = snapshotsByBlockID[block.id]?.key.contentHash != block.contentHash
          if blocks[idx].contentHash != block.contentHash || snapshotStale {
            if (idx >= visibleLower && idx < visibleUpper) || idx >= tailStart {
              priorityIndices.append(idx)
            } else {
              offscreenDirtyIDs.insert(block.id)
            }
          }
        }
        if sameIDPrefix < newBlocks.count {
          for idx in sameIDPrefix..<newBlocks.count {
            priorityIndices.append(idx)
          }
        }

        if priorityIndices.isEmpty {
          if !offscreenDirtyIDs.isEmpty || blocks.count != newBlocks.count {
            incrementalUpdateTask?.cancel()
            incrementalUpdateTask = nil
            tailUpdateTask?.cancel()
            tailUpdateTask = nil
            commitIncrementalUpdate(
              to: newBlocks,
              measured: [:],
              offscreenDirtyIDs: offscreenDirtyIDs
            )
          }
          return
        }

        if priorityIndices.count <= 24 {
          scheduleIncrementalUpdate(
            to: newBlocks,
            priorityIndices: priorityIndices,
            offscreenDirtyIDs: offscreenDirtyIDs,
            width: effectiveWidth
          )
          return
        }
      }
    }

    incrementalUpdateTask?.cancel()
    incrementalUpdateTask = nil
    tailUpdateTask?.cancel()
    tailUpdateTask = nil
    targetBlocks = nil
    blocks = newBlocks

    if isColdOpen {
      hasCompletedInitialBottomAnchor = false
      isPinnedToBottom = (pendingScrollTarget == nil)
      cancelAllInlineImageLoads()
      snapshotsByBlockID.removeAll(keepingCapacity: true)
      displayStatesByBlockID.removeAll(keepingCapacity: true)
      scrollTargetTask?.cancel()
      scrollTargetTask = nil
    } else {
      let validIDs = Set(blocks.map(\.id))
      pruneInlineImageLoads(validIDs: validIDs)
      snapshotsByBlockID = snapshotsByBlockID.filter { validIDs.contains($0.key) }
      displayStatesByBlockID = displayStatesByBlockID.filter { validIDs.contains($0.key) }
    }
    rebuildSearchIndex()

    let initialHeights = blocks.map { block -> CGFloat in
      if let cached = snapshotsByBlockID[block.id], cached.key.contentHash == block.contentHash {
        return normalizedRowHeight(cached.totalHeight)
      }
      return normalizedRowHeight(
        TranscriptLayoutEngine.estimatedHeight(
          for: block,
          containerWidth: effectiveWidth,
          theme: theme,
          displayState: displayStatesByBlockID[block.id] ?? .default
        )
      )
    }
    heightIndex.rebuild(with: initialHeights)
    tableView.reloadData()

    let shouldAnchorToBottom = (isColdOpen && pendingScrollTarget == nil) || isPinnedToBottom
    if shouldAnchorToBottom {
      tableView.layoutSubtreeIfNeeded()
      scrollToBottomImmediate()
    } else if let target = pendingScrollTarget,
      let targetIdx = resolveBlockIndex(for: target.kind)
    {
      tableView.layoutSubtreeIfNeeded()
      scrollCoarsely(toRow: targetIdx)
    }

    scheduleTier1AndTier2Layout(
      anchorToBottom: shouldAnchorToBottom,
      preserveAnchor: nil
    )
  }

  public func scrollToBottom(animated: Bool) {
    isPinnedToBottom = true
    isUserScrolling = false
    scrollTargetTask?.cancel()
    scrollTargetTask = nil
    pendingScrollTarget = nil
    scrollToBottomGeneration &+= 1
    let scrollGen = scrollToBottomGeneration

    guard !blocks.isEmpty else { return }
    tableView.layoutSubtreeIfNeeded()

    let shouldAnimate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    if shouldAnimate {
      isApplyingProgrammaticScroll = true
      // Defer to the next main-queue turn so the AppKit scroll animation runs outside
      // SwiftUI's `updateNSViewController` CATransaction (which suppresses implicit actions).
      DispatchQueue.main.async { [weak self] in
        Task { @MainActor in
          guard let self, self.scrollToBottomGeneration == scrollGen else { return }
          guard self.isPinnedToBottom, !self.isUserScrolling, !self.blocks.isEmpty else {
            self.isApplyingProgrammaticScroll = false
            return
          }
          self.tableView.layoutSubtreeIfNeeded()
          // Stop any active trackpad momentum before beginning the programmatic scroll.
          self.scrollView.contentView.scroll(to: self.scrollView.contentView.bounds.origin)

          let rawTargetY = self.bottomScrollOffsetY()
          let constrainedOrigin = self.scrollView.contentView.constrainBoundsRect(
            NSRect(
              origin: NSPoint(x: 0, y: rawTargetY),
              size: self.scrollView.contentView.bounds.size
            )
          ).origin

          if abs(self.scrollView.contentView.bounds.origin.y - constrainedOrigin.y) < 1 {
            self.scrollToBottomImmediate()
            self.isApplyingProgrammaticScroll = false
            self.notifyScrollStateIfNeeded(userDidScroll: false, force: true)
            if self.isActive {
              self.scheduleVisiblePrefetchWindow()
            }
            return
          }

          NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.scrollView.contentView.animator().setBoundsOrigin(constrainedOrigin)
          } completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
              guard let self, self.scrollToBottomGeneration == scrollGen else { return }
              if self.isPinnedToBottom && !self.isUserScrolling {
                self.tableView.layoutSubtreeIfNeeded()
                self.scrollToBottomImmediate()
              } else {
                self.scrollView.reflectScrolledClipView(self.scrollView.contentView)
              }
              self.isApplyingProgrammaticScroll = false
              self.notifyScrollStateIfNeeded(userDidScroll: false, force: true)
              if self.isActive {
                self.scheduleVisiblePrefetchWindow()
              }
            }
          }
        }
      }
    } else {
      scrollToBottomImmediate()
      notifyScrollStateIfNeeded(userDidScroll: false, force: true)
      if isActive {
        scheduleVisiblePrefetchWindow()
      }
    }
  }

  // MARK: - NSTableViewDataSource & NSTableViewDelegate

  public func numberOfRows(in tableView: NSTableView) -> Int {
    blocks.count
  }

  public func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
    guard row >= 0, row < heightIndex.count else { return 1 }
    return normalizedRowHeight(heightIndex.height(at: row))
  }

  public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    guard row >= 0, row < blocks.count else { return nil }
    let block = blocks[row]
    let snapshot = snapshotsByBlockID[block.id]
    if snapshot == nil {
      requestSingleBlockLayout(at: row, block: block)
    }

    let blockID = block.id
    let messageID = block.messageID

    switch block.kind {
    case .prose:
      let cell = (tableView.makeView(
        withIdentifier: MacProseCellView.reuseIdentifier,
        owner: self
      ) as? MacProseCellView) ?? {
        let view = MacProseCellView()
        view.identifier = MacProseCellView.reuseIdentifier
        return view
      }()
      if case .prose(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .callout:
      let cell = (tableView.makeView(
        withIdentifier: MacCalloutCellView.reuseIdentifier,
        owner: self
      ) as? MacCalloutCellView) ?? {
        let view = MacCalloutCellView()
        view.identifier = MacCalloutCellView.reuseIdentifier
        return view
      }()
      if case .callout(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .details:
      let cell = (tableView.makeView(
        withIdentifier: MacDetailsCellView.reuseIdentifier,
        owner: self
      ) as? MacDetailsCellView) ?? {
        let view = MacDetailsCellView()
        view.identifier = MacDetailsCellView.reuseIdentifier
        return view
      }()
      if case .details(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          },
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleExpand: nil,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .footnotes:
      let cell = (tableView.makeView(
        withIdentifier: MacFootnotesCellView.reuseIdentifier,
        owner: self
      ) as? MacFootnotesCellView) ?? {
        let view = MacFootnotesCellView()
        view.identifier = MacFootnotesCellView.reuseIdentifier
        return view
      }()
      if case .footnotes(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .userBubble:
      let cell = (tableView.makeView(
        withIdentifier: MacUserBubbleCellView.reuseIdentifier,
        owner: self
      ) as? MacUserBubbleCellView) ?? {
        let view = MacUserBubbleCellView()
        view.identifier = MacUserBubbleCellView.reuseIdentifier
        return view
      }()
      let inputMsg = inputMessageByID[messageID]
      if case .userBubble(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          messageID: messageID,
          canEdit: inputMsg?.canEdit ?? false,
          canExportMarkdown: inputMsg?.canExportMarkdown ?? false,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          }
        )
      } else {
        cell.configure(
          data: nil,
          messageID: messageID,
          canEdit: inputMsg?.canEdit ?? false,
          canExportMarkdown: inputMsg?.canExportMarkdown ?? false,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction,
          onToggleExpand: nil
        )
      }
      return cell

    case .activityTimeline(let timelinePayload):
      let cell = (tableView.makeView(
        withIdentifier: MacActivityTimelineCellView.reuseIdentifier,
        owner: self
      ) as? MacActivityTimelineCellView) ?? {
        let view = MacActivityTimelineCellView()
        view.identifier = MacActivityTimelineCellView.reuseIdentifier
        return view
      }()
      let usesWrapper = timelinePayload.usesSummaryWrapper
      if case .activityTimeline(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleWrapper: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { state in
              state.isExpanded.toggle()
              if !state.isExpanded {
                state.isShowingAllTimelineSteps = false
              }
            }
          },
          onToggleStep: { [weak self] stepID in
            self?.toggleBlockDisplayState(for: blockID) { state in
              if !usesWrapper {
                state.isExpanded.toggle()
                if state.isExpanded {
                  state.expandedStepIDs.insert(stepID)
                } else {
                  state.expandedStepIDs.remove(stepID)
                }
              } else if state.expandedStepIDs.contains(stepID) {
                state.expandedStepIDs.remove(stepID)
              } else {
                state.expandedStepIDs.insert(stepID)
              }
            }
          },
          onExpandFold: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isShowingAllTimelineSteps = true }
          },
          onCopyReasoning: interaction.onCopyReasoning,
          onExpandReasoning: interaction.onExpandReasoning,
          onOpenURL: interaction.onOpenURL
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleWrapper: nil,
          onToggleStep: nil,
          onCopyReasoning: interaction.onCopyReasoning,
          onExpandReasoning: interaction.onExpandReasoning,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .codeBlock:
      let cell = (tableView.makeView(
        withIdentifier: MacCodeBlockCellView.reuseIdentifier,
        owner: self
      ) as? MacCodeBlockCellView) ?? {
        let view = MacCodeBlockCellView()
        view.identifier = MacCodeBlockCellView.reuseIdentifier
        return view
      }()
      if case .codeBlock(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onCopyCode: interaction.onCopyCode,
          onExpandCode: interaction.onExpandCode,
          onOpenURL: interaction.onOpenURL,
          onTogglePreview: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isShowingPreview.toggle() }
          },
          onToggleWrap: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isSoftWrapped.toggle() }
          },
          onToggleLineNumbers: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.showLineNumbers.toggle() }
          },
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          }
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onCopyCode: interaction.onCopyCode,
          onExpandCode: interaction.onExpandCode
        )
      }
      return cell

    case .mermaidDiagram:
      let cell = (tableView.makeView(
        withIdentifier: MacMermaidDiagramCellView.reuseIdentifier,
        owner: self
      ) as? MacMermaidDiagramCellView) ?? {
        let view = MacMermaidDiagramCellView()
        view.identifier = MacMermaidDiagramCellView.reuseIdentifier
        return view
      }()
      if case .mermaidDiagram(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleSource: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isShowingSource.toggle() }
          },
          onExpand: interaction.onExpandMermaid,
          onCopyCode: interaction.onCopyCode
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleSource: nil,
          onExpand: interaction.onExpandMermaid,
          onCopyCode: interaction.onCopyCode
        )
      }
      return cell

    case .table:
      let cell = (tableView.makeView(
        withIdentifier: MacTableBlockCellView.reuseIdentifier,
        owner: self
      ) as? MacTableBlockCellView) ?? {
        let view = MacTableBlockCellView()
        view.identifier = MacTableBlockCellView.reuseIdentifier
        return view
      }()
      if case .table(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          },
          onCopyTable: interaction.onCopyTable,
          onExpandTable: interaction.onExpandTable
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onToggleExpand: nil,
          onCopyTable: interaction.onCopyTable,
          onExpandTable: interaction.onExpandTable
        )
      }
      return cell

    case .displayMath:
      let cell = (tableView.makeView(
        withIdentifier: MacDisplayMathCellView.reuseIdentifier,
        owner: self
      ) as? MacDisplayMathCellView) ?? {
        let view = MacDisplayMathCellView()
        view.identifier = MacDisplayMathCellView.reuseIdentifier
        return view
      }()
      if case .displayMath(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onCopyMath: interaction.onCopyMath
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          onCopyMath: interaction.onCopyMath
        )
      }
      return cell

    case .inlineImage:
      let cell = (tableView.makeView(
        withIdentifier: MacInlineImageCellView.reuseIdentifier,
        owner: self
      ) as? MacInlineImageCellView) ?? {
        let view = MacInlineImageCellView()
        view.identifier = MacInlineImageCellView.reuseIdentifier
        return view
      }()
      if let snapshot, case .inlineImage(let data) = snapshot.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction,
          onRetry: { [weak self] in
            self?.retryInlineImage(for: blockID)
          }
        )
        scheduleInlineImageLoadIfNeeded(for: block, snapshot: snapshot)
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction
        )
      }
      return cell

    case .attachmentStrip:
      let cell = (tableView.makeView(
        withIdentifier: MacAttachmentStripCellView.reuseIdentifier,
        owner: self
      ) as? MacAttachmentStripCellView) ?? {
        let view = MacAttachmentStripCellView()
        view.identifier = MacAttachmentStripCellView.reuseIdentifier
        return view
      }()
      if case .attachmentStrip(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          messageID: messageID,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction
        )
      } else {
        cell.configure(
          data: nil,
          messageID: messageID,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction
        )
      }
      return cell

    case .interactiveCard(let descriptor):
      let cell = (tableView.makeView(
        withIdentifier: MacInteractiveCardCellView.reuseIdentifier,
        owner: self
      ) as? MacInteractiveCardCellView) ?? {
        let view = MacInteractiveCardCellView()
        view.identifier = MacInteractiveCardCellView.reuseIdentifier
        return view
      }()
      let cardView = interactiveCardViewBuilder?(descriptor.id)
      if case .interactiveCard(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          cardView: cardView,
          maxContentWidth: maxContentWidth,
          onMeasuredHeight: { [weak self] cardID, measuredHeight in
            self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
          }
        )
      } else {
        let width = resolvedContentWidth()
        let fallbackHeight = measuredInteractiveCardHeights[descriptor.id] ?? descriptor.estimatedHeight
        let fallbackData = InteractiveCardLayoutData(
          cardID: descriptor.id,
          cardRect: CGRect(x: 16, y: 6, width: max(width - 32, 100), height: fallbackHeight),
          revision: descriptor.revision
        )
        cell.configure(
          data: fallbackData,
          cardView: cardView,
          maxContentWidth: maxContentWidth,
          onMeasuredHeight: { [weak self] cardID, measuredHeight in
            self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
          }
        )
      }
      return cell

    case .messageError, .statusNotice:
      let cell = (tableView.makeView(
        withIdentifier: MacErrorBannerCellView.reuseIdentifier,
        owner: self
      ) as? MacErrorBannerCellView) ?? {
        let view = MacErrorBannerCellView()
        view.identifier = MacErrorBannerCellView.reuseIdentifier
        return view
      }()
      if case .messageError(let data) = snapshot?.payload {
        cell.configure(data: data, theme: theme, maxContentWidth: maxContentWidth)
      } else {
        cell.configure(data: nil, theme: theme, maxContentWidth: maxContentWidth)
      }
      return cell

    case .messageActions:
      let cell = (tableView.makeView(
        withIdentifier: MacMessageActionsCellView.reuseIdentifier,
        owner: self
      ) as? MacMessageActionsCellView) ?? {
        let view = MacMessageActionsCellView()
        view.identifier = MacMessageActionsCellView.reuseIdentifier
        return view
      }()
      if case .messageActions(let data) = snapshot?.payload {
        cell.configure(
          data: data,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction
        )
      } else {
        cell.configure(
          data: nil,
          theme: theme,
          maxContentWidth: maxContentWidth,
          interaction: interaction
        )
      }
      return cell
    }
  }

  public func tableView(
    _ tableView: NSTableView,
    didAdd rowView: NSTableRowView,
    forRow row: Int
  ) {
    guard row >= 0, row < blocks.count,
      let highlightable = rowView.view(atColumn: 0) as? MacTranscriptSearchHighlightableCell
    else { return }
    highlightable.applySearchContext(searchIndex.blockContext(for: blocks[row], state: searchState))
  }

  // MARK: - Search & Scroll Target Navigation

  private func rebuildSearchIndex() {
    searchIndexGeneration &+= 1
    searchIndexTask?.cancel()
    searchIndexTask = nil

    guard searchState.isActive, !blocks.isEmpty else {
      searchIndex = .empty
      return
    }

    let query = searchState.normalizedQuery
    let currentBlocks = blocks
    let generation = searchIndexGeneration
    searchIndexTask = Task.detached(priority: .userInitiated) { [weak self] in
      let built = TranscriptSearchEngine.index(query: query, in: currentBlocks)
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.searchIndexGeneration == generation else { return }
        self.searchIndexTask = nil
        self.searchIndex = built
        self.refreshSearchHighlightsOnVisibleRows()
        if self.pendingScrollTarget != nil, self.hasCompletedInitialBottomAnchor {
          self.executePendingScrollTargetIfNeeded()
        }
      }
    }
  }

  private func refreshSearchHighlightsOnVisibleRows() {
    let visible = tableView.rows(in: scrollView.contentView.bounds)
    guard visible.length > 0 else { return }
    let upper = min(blocks.count, visible.location + visible.length)
    for row in max(0, visible.location)..<upper {
      guard let cellView = tableView.view(atColumn: 0, row: row, makeIfNecessary: false)
        as? MacTranscriptSearchHighlightableCell
      else { continue }
      cellView.applySearchContext(searchIndex.blockContext(for: blocks[row], state: searchState))
    }
  }

  private func resolveBlockIndex(for kind: TranscriptScrollTargetKind) -> Int? {
    switch kind {
    case .message(let messageID):
      return blocks.firstIndex(where: { $0.messageID == messageID })
    case .findMatch(let messageID, let query, let occurrenceInMessage):
      let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
      let indexToUse: TranscriptSearchIndex
      if !normalized.isEmpty, searchIndex.query != normalized {
        indexToUse = TranscriptSearchEngine.index(query: normalized, in: blocks)
      } else {
        indexToUse = searchIndex
      }
      if let match = indexToUse.resolveMatch(
        messageID: messageID,
        occurrenceInMessage: occurrenceInMessage
      ), match.blockIndex >= 0, match.blockIndex < blocks.count {
        return match.blockIndex
      }
      return blocks.firstIndex(where: { $0.messageID == messageID })
    }
  }

  private func scrollCoarsely(toRow row: Int) {
    guard row >= 0, row < heightIndex.count else { return }
    let blockTop = heightIndex.offset(for: row)
    let blockHeight = heightIndex.height(at: row)
    let visibleHeight = max(120, scrollView.contentView.bounds.height - topInset - bottomInset)
    let desiredCenterY = blockTop + min(blockHeight * 0.5, visibleHeight * 0.35)
    let rawOffsetY = desiredCenterY - topInset - visibleHeight * 0.42
    setScrollOffsetImmediate(clampOffsetY(rawOffsetY))
    notifyScrollStateIfNeeded(userDidScroll: false, force: true)
  }

  private func executePendingScrollTargetIfNeeded() {
    guard let target = pendingScrollTarget,
      target.token != lastHandledScrollTargetToken,
      !blocks.isEmpty
    else { return }
    if case .findMatch(_, let query, _) = target.kind {
      let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
      if !normalized.isEmpty, searchIndex.query != normalized, searchIndexTask != nil {
        return
      }
    }
    guard let targetRow = resolveBlockIndex(for: target.kind),
      targetRow >= 0,
      targetRow < blocks.count
    else { return }

    lastHandledScrollTargetToken = target.token
    pendingScrollTarget = nil
    isPinnedToBottom = false
    isUserScrolling = false

    let targetBlock = blocks[targetRow]
    if case .findMatch = target.kind {
      switch targetBlock.kind {
      case .details, .userBubble, .codeBlock, .table:
        var state = displayStatesByBlockID[targetBlock.id] ?? .default
        if !state.isExpanded {
          state.isExpanded = true
          displayStatesByBlockID[targetBlock.id] = state
          snapshotsByBlockID.removeValue(forKey: targetBlock.id)
        }
      default:
        break
      }
    }

    scrollCoarsely(toRow: targetRow)

    let currentBlocks = blocks
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let width = resolvedContentWidth()
    let rangeStart = max(0, targetRow - 6)
    let rangeEnd = min(currentBlocks.count, targetRow + 10)
    let range = rangeStart..<rangeEnd
    let generation = layoutGeneration
    let engine = layoutEngine
    let targetBlockID = targetBlock.id

    scrollTargetTask?.cancel()
    scrollTargetTask = Task { [weak self] in
      let measured = await engine.layoutRange(
        currentBlocks,
        range: range,
        containerWidth: width,
        theme: currentTheme,
        displayStates: currentStates,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation else { return }
        self.applyMeasuredSnapshots(measured, anchorToBottom: false, preserveAnchor: nil)
        guard let resolvedRow = self.blocks.firstIndex(where: { $0.id == targetBlockID }),
          resolvedRow < self.heightIndex.count
        else { return }

        let blockTop = self.heightIndex.offset(for: resolvedRow)
        let blockHeight = self.heightIndex.height(at: resolvedRow)
        var innerY = min(blockHeight * 0.25, 80)

        if case .findMatch(let msgID, let query, let occ) = target.kind,
          let snap = self.snapshotsByBlockID[targetBlockID]
        {
          let tempState = TranscriptSearchState(
            query: query,
            activeMessageID: msgID,
            activeOccurrenceInMessage: occ
          )
          let ctx = self.searchIndex.blockContext(for: self.blocks[resolvedRow], state: tempState)
          if let exactMatchY = TranscriptSearchEngine.verticalOffset(for: ctx, in: snap.payload) {
            innerY = exactMatchY
          }
        }

        let visibleHeight = max(
          120,
          self.scrollView.contentView.bounds.height - self.topInset - self.bottomInset
        )
        let rawOffsetY = (blockTop + innerY) - self.topInset - visibleHeight * 0.42
        let clampedY = self.clampOffsetY(rawOffsetY)
        if target.animated {
          self.isApplyingProgrammaticScroll = true
          NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.allowsImplicitAnimation = true
            self.scrollView.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: clampedY))
          } completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
              guard let self else { return }
              self.scrollView.reflectScrolledClipView(self.scrollView.contentView)
              self.isApplyingProgrammaticScroll = false
              self.refreshSearchHighlightsOnVisibleRows()
              self.notifyScrollStateIfNeeded(userDidScroll: false, force: true)
            }
          }
        } else {
          self.setScrollOffsetImmediate(clampedY)
          self.refreshSearchHighlightsOnVisibleRows()
          self.notifyScrollStateIfNeeded(userDidScroll: false, force: true)
        }
        if self.isActive {
          self.scheduleVisiblePrefetchWindow()
        }
      }
    }
  }

  // MARK: - Interactive Block State & Footnote Navigation

  private func toggleBlockDisplayState(
    for blockID: TranscriptBlock.ID,
    mutate: (inout BlockDisplayState) -> Void
  ) {
    guard let index = blocks.firstIndex(where: { $0.id == blockID }) else { return }
    var state = displayStatesByBlockID[blockID] ?? .default
    mutate(&state)
    displayStatesByBlockID[blockID] = state

    let block = blocks[index]
    let generation = layoutGeneration
    let currentTheme = theme
    let width = resolvedContentWidth()
    let engine = layoutEngine

    Task { [weak self] in
      let snapshot = await engine.layoutBlock(
        block,
        containerWidth: width,
        theme: currentTheme,
        displayState: state,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation,
          let row = self.blocks.firstIndex(where: { $0.id == blockID })
        else { return }
        self.snapshotsByBlockID[blockID] = snapshot
        let delta = self.heightIndex.setHeight(self.normalizedRowHeight(snapshot.totalHeight), at: row)

        NSAnimationContext.runAnimationGroup { context in
          context.duration = 0.16
          context.allowsImplicitAnimation = true
          if abs(delta) > 0.25 {
            self.tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: row))
          }
          if let view = self.tableView.view(atColumn: 0, row: row, makeIfNecessary: false) {
            self.reconfigureCellView(view, with: self.blocks[row], snapshot: snapshot)
          }
        }
      }
    }
  }

  private func scrollToFootnotes(inMessageID messageID: String) {
    guard let targetRow = blocks.firstIndex(where: {
      $0.messageID == messageID && $0.id.localKey == "footnotes"
    }) else { return }
    isPinnedToBottom = false
    let targetY = clampOffsetY(heightIndex.offset(for: targetRow) - topInset - 16)
    isApplyingProgrammaticScroll = true
    NSAnimationContext.runAnimationGroup { context in
      context.duration = 0.2
      context.allowsImplicitAnimation = true
      scrollView.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: targetY))
    } completionHandler: { [weak self] in
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.scrollView.reflectScrolledClipView(self.scrollView.contentView)
        self.isApplyingProgrammaticScroll = false
        self.notifyScrollStateIfNeeded(userDidScroll: true, force: true)
      }
    }
  }

  // MARK: - Tier 1 / Tier 2 Layout & Anchor Preservation

  private struct ReadingAnchor {
    let blockID: TranscriptBlock.ID
    let offsetWithinBlock: CGFloat
  }

  private func resolvedContentWidth() -> CGFloat {
    let viewportWidth = max(scrollView.contentSize.width, view.bounds.width, 320)
    return min(viewportWidth, maxContentWidth)
  }

  private func captureReadingAnchor() -> ReadingAnchor? {
    guard !blocks.isEmpty, hasCompletedInitialBottomAnchor, !isPinnedToBottom else { return nil }
    let visibleTopY = max(0, scrollView.contentView.bounds.origin.y + topInset)
    guard let idx = heightIndex.index(atY: visibleTopY), idx < blocks.count else {
      return nil
    }
    let blockTop = heightIndex.offset(for: idx)
    return ReadingAnchor(
      blockID: blocks[idx].id,
      offsetWithinBlock: max(0, visibleTopY - blockTop)
    )
  }

  private func relayoutForGeometryOrThemeChange(preserving anchor: ReadingAnchor?) {
    guard !blocks.isEmpty else { return }
    let width = resolvedContentWidth()
    snapshotsByBlockID.removeAll(keepingCapacity: true)

    let estimated = blocks.map {
      normalizedRowHeight(
        TranscriptLayoutEngine.estimatedHeight(
          for: $0,
          containerWidth: width,
          theme: theme,
          displayState: displayStatesByBlockID[$0.id] ?? .default
        )
      )
    }
    heightIndex.rebuild(with: estimated)
    tableView.reloadData()
    tableView.layoutSubtreeIfNeeded()

    if let anchor, let anchorIdx = blocks.firstIndex(where: { $0.id == anchor.blockID }) {
      let y = heightIndex.offset(for: anchorIdx) + anchor.offsetWithinBlock - topInset
      setScrollOffsetImmediate(clampOffsetY(y))
    } else if isPinnedToBottom {
      scrollToBottomImmediate()
    }

    scheduleTier1AndTier2Layout(
      anchorToBottom: isPinnedToBottom && anchor == nil,
      preserveAnchor: anchor
    )
  }

  private func scheduleTier1AndTier2Layout(
    anchorToBottom: Bool,
    preserveAnchor: ReadingAnchor?
  ) {
    tier1Task?.cancel()
    prefetchTask?.cancel()
    incrementalUpdateTask?.cancel()
    incrementalUpdateTask = nil
    tailUpdateTask?.cancel()
    tailUpdateTask = nil
    layoutGeneration &+= 1
    let generation = layoutGeneration

    guard !blocks.isEmpty else {
      if !hasCompletedInitialBottomAnchor {
        hasCompletedInitialBottomAnchor = true
        onInitialLayoutReady?()
      }
      return
    }

    let currentBlocks = blocks
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let width = resolvedContentWidth()
    let viewportHeight = max(scrollView.contentView.bounds.height, view.bounds.height, 640)

    let tier1Range: Range<Int>
    if let target = pendingScrollTarget,
      let targetIdx = resolveBlockIndex(for: target.kind)
    {
      let startIdx = max(0, targetIdx - 10)
      let endIdx = min(currentBlocks.count, targetIdx + 16)
      tier1Range = startIdx..<endIdx
    } else if anchorToBottom {
      let targetStartY = max(0, heightIndex.totalHeight - viewportHeight * 2.2)
      let startIdx = heightIndex.index(atY: targetStartY) ?? max(0, currentBlocks.count - 36)
      tier1Range = startIdx..<currentBlocks.count
    } else {
      let originY = scrollView.contentView.bounds.origin.y
      let range = heightIndex.visibleRange(
        in: originY - viewportHeight,
        maxY: originY + viewportHeight * 2.0
      )
      tier1Range = range.isEmpty ? 0..<min(currentBlocks.count, 32) : range
    }

    let engine = layoutEngine
    tier1Task = Task { [weak self] in
      let measured = await engine.layoutRange(
        currentBlocks,
        range: tier1Range,
        containerWidth: width,
        theme: currentTheme,
        displayStates: currentStates,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation else { return }
        self.applyMeasuredSnapshots(
          measured,
          anchorToBottom: anchorToBottom && self.pendingScrollTarget == nil,
          preserveAnchor: preserveAnchor
        )
        if !self.hasCompletedInitialBottomAnchor {
          self.hasCompletedInitialBottomAnchor = true
          self.onInitialLayoutReady?()
        }
        if self.pendingScrollTarget != nil {
          self.executePendingScrollTargetIfNeeded()
        } else if self.isActive {
          self.scheduleVisiblePrefetchWindow()
        }
      }
    }
  }

  private func scheduleVisiblePrefetchWindow() {
    guard isActive, !blocks.isEmpty else { return }
    let viewportHeight = max(scrollView.contentView.bounds.height, 640)
    let originY = scrollView.contentView.bounds.origin.y
    let range = heightIndex.visibleRange(
      in: originY - viewportHeight * 3.0,
      maxY: originY + viewportHeight * 4.0
    )
    guard !range.isEmpty else { return }

    let needsMeasurement = range.contains { idx in
      idx < blocks.count && snapshotsByBlockID[blocks[idx].id] == nil
    }
    guard needsMeasurement else { return }

    let generation = layoutGeneration
    let currentBlocks = blocks
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let width = resolvedContentWidth()
    let engine = layoutEngine

    prefetchTask?.cancel()
    prefetchTask = Task(priority: .utility) { [weak self] in
      let measured = await engine.layoutRange(
        currentBlocks,
        range: range,
        containerWidth: width,
        theme: currentTheme,
        displayStates: currentStates,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.isActive, self.layoutGeneration == generation else { return }
        self.applyMeasuredSnapshots(measured, anchorToBottom: false, preserveAnchor: nil)
      }
    }
  }

  private func requestSingleBlockLayout(at row: Int, block: TranscriptBlock) {
    let generation = layoutGeneration
    let currentTheme = theme
    let state = displayStatesByBlockID[block.id] ?? .default
    let width = resolvedContentWidth()
    let engine = layoutEngine

    Task { [weak self] in
      let snapshot = await engine.layoutBlock(
        block,
        containerWidth: width,
        theme: currentTheme,
        displayState: state,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation else { return }
        self.applyMeasuredSnapshots([block.id: snapshot], anchorToBottom: false, preserveAnchor: nil)
      }
    }
  }

  private static func commonSameIDPrefixCount(
    _ lhs: [TranscriptBlock],
    _ rhs: [TranscriptBlock]
  ) -> Int {
    let limit = min(lhs.count, rhs.count)
    var count = 0
    while count < limit,
      lhs[count].id == rhs[count].id,
      lhs[count].kind.kindTag == rhs[count].kind.kindTag
    {
      count += 1
    }
    return count
  }

  private func scheduleIncrementalUpdate(
    to newBlocks: [TranscriptBlock],
    priorityIndices: [Int],
    offscreenDirtyIDs: Set<TranscriptBlock.ID>,
    width: CGFloat
  ) {
    tier1Task?.cancel()
    prefetchTask?.cancel()
    incrementalUpdateTask?.cancel()
    tailUpdateTask?.cancel()
    tailUpdateTask = nil
    targetBlocks = newBlocks
    layoutGeneration &+= 1
    let generation = layoutGeneration
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let engine = layoutEngine
    let blocksToMeasure: [TranscriptBlock] = priorityIndices.compactMap { idx in
      guard idx >= 0, idx < newBlocks.count else { return nil }
      return newBlocks[idx]
    }

    incrementalUpdateTask = Task { [weak self] in
      let measured: [TranscriptBlock.ID: BlockLayoutSnapshot] = await withTaskGroup(
        of: (TranscriptBlock.ID, BlockLayoutSnapshot)?.self
      ) { group in
        for block in blocksToMeasure {
          let state = currentStates[block.id] ?? .default
          group.addTask {
            guard !Task.isCancelled else { return nil }
            let snapshot = await engine.layoutBlock(
              block,
              containerWidth: width,
              theme: currentTheme,
              displayState: state,
              deferRemoteImages: true
            )
            return (block.id, snapshot)
          }
        }
        var results: [TranscriptBlock.ID: BlockLayoutSnapshot] = [:]
        results.reserveCapacity(blocksToMeasure.count)
        for await pair in group {
          if let (id, snapshot) = pair {
            results[id] = snapshot
          }
        }
        return results
      }
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation else { return }
        self.incrementalUpdateTask = nil
        self.commitIncrementalUpdate(
          to: newBlocks,
          measured: measured,
          offscreenDirtyIDs: offscreenDirtyIDs
        )
      }
    }
  }

  private func commitIncrementalUpdate(
    to newBlocks: [TranscriptBlock],
    measured: [TranscriptBlock.ID: BlockLayoutSnapshot],
    offscreenDirtyIDs: Set<TranscriptBlock.ID>
  ) {
    let previousBlocks = blocks
    let sameIDPrefix = Self.commonSameIDPrefixCount(previousBlocks, newBlocks)
    let visibleRect = scrollView.contentView.bounds
    let visibleRows = tableView.rows(in: visibleRect)
    let firstVisibleRow = visibleRows.length > 0
      ? visibleRows.location
      : (heightIndex.index(atY: max(0, visibleRect.origin.y)) ?? 0)

    let validIDs = Set(newBlocks.map(\.id))
    pruneInlineImageLoads(validIDs: validIDs)
    snapshotsByBlockID = snapshotsByBlockID.filter { id, _ in
      validIDs.contains(id) && !offscreenDirtyIDs.contains(id)
    }
    displayStatesByBlockID = displayStatesByBlockID.filter { validIDs.contains($0.key) }

    for (blockID, snapshot) in measured {
      snapshotsByBlockID[blockID] = snapshot
    }

    let effectiveWidth = resolvedContentWidth()
    var changedHeightRows = IndexSet()
    var reconfigureRows: [Int] = []
    var aboveViewportDelta: CGFloat = 0
    var nextHeights: [CGFloat] = []
    nextHeights.reserveCapacity(newBlocks.count)

    for idx in 0..<sameIDPrefix {
      let block = newBlocks[idx]
      let oldHeight = idx < heightIndex.count ? heightIndex.height(at: idx) : 1
      if let updatedSnapshot = measured[block.id] {
        let newHeight = normalizedRowHeight(updatedSnapshot.totalHeight)
        nextHeights.append(newHeight)
        reconfigureRows.append(idx)
        let delta = newHeight - oldHeight
        if abs(delta) > 0.25 {
          changedHeightRows.insert(idx)
          aboveViewportDelta += FenwickHeightIndex.anchorOffsetDelta(
            updatedIndex: idx,
            heightDelta: delta,
            firstVisibleIndex: firstVisibleRow
          )
        }
      } else {
        nextHeights.append(oldHeight)
      }
    }

    for idx in sameIDPrefix..<newBlocks.count {
      let block = newBlocks[idx]
      if let snapshot = snapshotsByBlockID[block.id] {
        nextHeights.append(normalizedRowHeight(snapshot.totalHeight))
      } else {
        nextHeights.append(
          normalizedRowHeight(
            TranscriptLayoutEngine.estimatedHeight(
              for: block,
              containerWidth: effectiveWidth,
              theme: theme,
              displayState: displayStatesByBlockID[block.id] ?? .default
            )
          )
        )
      }
    }

    let removedCount = previousBlocks.count - sameIDPrefix
    let insertedCount = newBlocks.count - sameIDPrefix
    blocks = newBlocks
    targetBlocks = nil

    if removedCount == 0 && insertedCount == 0 {
      for row in changedHeightRows {
        _ = heightIndex.setHeight(nextHeights[row], at: row)
      }
    } else {
      heightIndex.rebuild(with: nextHeights)
    }

    NSAnimationContext.runAnimationGroup { context in
      context.duration = 0
      context.allowsImplicitAnimation = false

      if removedCount > 0 || insertedCount > 0 {
        tableView.beginUpdates()
        if removedCount > 0 {
          tableView.removeRows(
            at: IndexSet(integersIn: sameIDPrefix..<previousBlocks.count),
            withAnimation: []
          )
        }
        if insertedCount > 0 {
          tableView.insertRows(
            at: IndexSet(integersIn: sameIDPrefix..<newBlocks.count),
            withAnimation: []
          )
        }
        tableView.endUpdates()
      }

      if !changedHeightRows.isEmpty {
        tableView.noteHeightOfRows(withIndexesChanged: changedHeightRows)
      }

      for row in reconfigureRows {
        if let cellView = tableView.view(atColumn: 0, row: row, makeIfNecessary: false),
          let snapshot = snapshotsByBlockID[blocks[row].id]
        {
          reconfigureCellView(cellView, with: blocks[row], snapshot: snapshot)
        }
      }

      if removedCount > 0 || insertedCount > 0 || !changedHeightRows.isEmpty {
        tableView.layoutSubtreeIfNeeded()
      }

      if isPinnedToBottom && !isUserScrolling {
        scrollToBottomImmediate()
      } else if abs(aboveViewportDelta) > 0.25 {
        let adjustedY = clampOffsetY(scrollView.contentView.bounds.origin.y + aboveViewportDelta)
        setScrollOffsetImmediate(adjustedY)
      }
    }

    if !offscreenDirtyIDs.isEmpty && isActive {
      scheduleVisiblePrefetchWindow()
    }

    for (index, block) in blocks.enumerated() {
      if let snapshot = measured[block.id] {
        scheduleInlineImageLoadIfNeeded(for: blocks[index], snapshot: snapshot)
      }
    }
  }

  private func updateStreamingTailBlock(at row: Int, width: CGFloat) {
    guard row >= 0, row < blocks.count else { return }
    let block = blocks[row]
    let generation = layoutGeneration
    let currentTheme = theme
    let state = displayStatesByBlockID[block.id] ?? .default
    let engine = layoutEngine

    tailUpdateTask?.cancel()
    tailUpdateTask = Task { [weak self] in
      let snapshot = await engine.layoutBlock(
        block,
        containerWidth: width,
        theme: currentTheme,
        displayState: state,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation, row < self.blocks.count,
          self.blocks[row].id == block.id,
          self.blocks[row].contentHash == block.contentHash
        else { return }
        self.tailUpdateTask = nil
        self.snapshotsByBlockID[block.id] = snapshot
        let delta = self.heightIndex.setHeight(self.normalizedRowHeight(snapshot.totalHeight), at: row)

        NSAnimationContext.runAnimationGroup { context in
          context.duration = 0
          context.allowsImplicitAnimation = false
          if abs(delta) > 0.25 {
            self.tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: row))
          }
          if let view = self.tableView.view(atColumn: 0, row: row, makeIfNecessary: false) {
            self.reconfigureCellView(view, with: block, snapshot: snapshot)
          }
          if self.isPinnedToBottom && !self.isUserScrolling && delta != 0 {
            self.tableView.layoutSubtreeIfNeeded()
            self.scrollToBottomImmediate()
          }
        }
        self.scheduleInlineImageLoadIfNeeded(for: block, snapshot: snapshot)
      }
    }
  }

  private func cancelAllInlineImageLoads() {
    for task in inlineImageLoadTasks.values {
      task.cancel()
    }
    inlineImageLoadTasks.removeAll(keepingCapacity: true)
  }

  private func pruneInlineImageLoads(validIDs: Set<TranscriptBlock.ID>) {
    guard !inlineImageLoadTasks.isEmpty else { return }
    let staleIDs = inlineImageLoadTasks.keys.filter { !validIDs.contains($0) }
    for id in staleIDs {
      inlineImageLoadTasks.removeValue(forKey: id)?.cancel()
    }
  }

  private func scheduleInlineImageLoadIfNeeded(
    for block: TranscriptBlock,
    snapshot: BlockLayoutSnapshot
  ) {
    guard case .inlineImage(let data) = snapshot.payload,
      data.renderedImage == nil,
      !data.isFailed,
      !block.isStreamingTail,
      inlineImageLoadTasks[block.id] == nil
    else { return }

    let blockID = block.id
    let expectedHash = block.contentHash
    let currentTheme = theme
    let width = resolvedContentWidth()
    let state = displayStatesByBlockID[blockID] ?? .default
    let engine = layoutEngine

    inlineImageLoadTasks[blockID] = Task(priority: .utility) { [weak self] in
      let loadedSnapshot = await engine.layoutBlock(
        block,
        containerWidth: width,
        theme: currentTheme,
        displayState: state,
        deferRemoteImages: false
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self else { return }
        self.inlineImageLoadTasks.removeValue(forKey: blockID)
        guard self.theme == currentTheme,
          let row = self.blocks.firstIndex(where: { $0.id == blockID })
        else { return }
        let latestBlock = self.blocks[row]
        let currentWidth = self.resolvedContentWidth()
        let widthMatches = abs(loadedSnapshot.containerWidth - currentWidth) <= 1.0
        if latestBlock.contentHash == expectedHash && widthMatches {
          self.applyMeasuredSnapshots(
            [blockID: loadedSnapshot],
            anchorToBottom: false,
            preserveAnchor: nil
          )
        } else {
          self.snapshotsByBlockID.removeValue(forKey: blockID)
          self.requestSingleBlockLayout(at: row, block: latestBlock)
        }
      }
    }
  }

  private func retryInlineImage(for blockID: TranscriptBlock.ID) {
    guard let row = blocks.firstIndex(where: { $0.id == blockID }) else { return }
    let block = blocks[row]
    guard case .inlineImage = block.kind else { return }
    inlineImageLoadTasks.removeValue(forKey: blockID)?.cancel()
    snapshotsByBlockID.removeValue(forKey: blockID)
    let width = resolvedContentWidth()
    let state = displayStatesByBlockID[blockID] ?? .default
    let placeholder = CoreTextLayouter.layout(
      block: block,
      containerWidth: width,
      theme: theme,
      mathProvider: SwaTexMathRendererProvider(),
      displayState: state,
      renderedInlineImage: nil,
      inlineImageAspectRatio: nil,
      inlineImageDidFail: false
    )
    applyMeasuredSnapshots([blockID: placeholder], anchorToBottom: false, preserveAnchor: nil)
  }

  private func applyMeasuredSnapshots(
    _ measured: [TranscriptBlock.ID: BlockLayoutSnapshot],
    anchorToBottom: Bool,
    preserveAnchor: ReadingAnchor?
  ) {
    guard !measured.isEmpty, !blocks.isEmpty else { return }

    let visibleRect = scrollView.contentView.bounds
    let visibleRows = tableView.rows(in: visibleRect)
    let firstVisibleRow = visibleRows.length > 0
      ? visibleRows.location
      : (heightIndex.index(atY: max(0, visibleRect.origin.y)) ?? 0)

    var changedRows = IndexSet()
    var aboveViewportDelta: CGFloat = 0
    var updatedRows: [Int] = []

    for (index, block) in blocks.enumerated() {
      guard let snapshot = measured[block.id] else { continue }
      snapshotsByBlockID[block.id] = snapshot
      updatedRows.append(index)
      scheduleInlineImageLoadIfNeeded(for: block, snapshot: snapshot)

      let delta = heightIndex.setHeight(normalizedRowHeight(snapshot.totalHeight), at: index)
      if abs(delta) > 0.25 {
        changedRows.insert(index)
        aboveViewportDelta += FenwickHeightIndex.anchorOffsetDelta(
          updatedIndex: index,
          heightDelta: delta,
          firstVisibleIndex: firstVisibleRow
        )
      }
    }

    NSAnimationContext.runAnimationGroup { context in
      context.duration = 0
      context.allowsImplicitAnimation = false

      if !changedRows.isEmpty {
        tableView.noteHeightOfRows(withIndexesChanged: changedRows)
        tableView.layoutSubtreeIfNeeded()
      }

      if let preserveAnchor,
        let anchorIdx = blocks.firstIndex(where: { $0.id == preserveAnchor.blockID })
      {
        let y = heightIndex.offset(for: anchorIdx) + preserveAnchor.offsetWithinBlock - topInset
        setScrollOffsetImmediate(clampOffsetY(y))
      } else if anchorToBottom || (isPinnedToBottom && !isUserScrolling) {
        scrollToBottomImmediate()
      } else if abs(aboveViewportDelta) > 0.25 {
        let adjustedY = clampOffsetY(scrollView.contentView.bounds.origin.y + aboveViewportDelta)
        setScrollOffsetImmediate(adjustedY)
      }

      for row in updatedRows {
        if let cellView = tableView.view(atColumn: 0, row: row, makeIfNecessary: false),
          let snapshot = snapshotsByBlockID[blocks[row].id]
        {
          reconfigureCellView(cellView, with: blocks[row], snapshot: snapshot)
        }
      }
    }
  }

  private func reconfigureCellView(
    _ view: NSView,
    with block: TranscriptBlock,
    snapshot: BlockLayoutSnapshot
  ) {
    let blockID = block.id
    let messageID = block.messageID
    switch (view, snapshot.payload) {
    case (let prose as MacProseCellView, .prose(let data)):
      prose.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let callout as MacCalloutCellView, .callout(let data)):
      callout.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let details as MacDetailsCellView, .details(let data)):
      details.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        },
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let footnotes as MacFootnotesCellView, .footnotes(let data)):
      footnotes.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onOpenURL: interaction.onOpenURL
      )
    case (let bubble as MacUserBubbleCellView, .userBubble(let data)):
      let inputMsg = inputMessageByID[messageID]
      bubble.configure(
        data: data,
        messageID: messageID,
        canEdit: inputMsg?.canEdit ?? false,
        canExportMarkdown: inputMsg?.canExportMarkdown ?? false,
        theme: theme,
        maxContentWidth: maxContentWidth,
        interaction: interaction,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        }
      )
    case (let code as MacCodeBlockCellView, .codeBlock(let data)):
      code.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onCopyCode: interaction.onCopyCode,
        onExpandCode: interaction.onExpandCode,
        onOpenURL: interaction.onOpenURL,
        onTogglePreview: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isShowingPreview.toggle() }
        },
        onToggleWrap: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isSoftWrapped.toggle() }
        },
        onToggleLineNumbers: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.showLineNumbers.toggle() }
        },
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        }
      )
    case (let table as MacTableBlockCellView, .table(let data)):
      table.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        },
        onCopyTable: interaction.onCopyTable,
        onExpandTable: interaction.onExpandTable
      )
    case (let math as MacDisplayMathCellView, .displayMath(let data)):
      math.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onCopyMath: interaction.onCopyMath
      )
    case (let imageCell as MacInlineImageCellView, .inlineImage(let data)):
      imageCell.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        interaction: interaction,
        onRetry: { [weak self] in
          self?.retryInlineImage(for: blockID)
        }
      )
    case (let stripCell as MacAttachmentStripCellView, .attachmentStrip(let data)):
      stripCell.configure(
        data: data,
        messageID: messageID,
        theme: theme,
        maxContentWidth: maxContentWidth,
        interaction: interaction
      )
    case (let mermaid as MacMermaidDiagramCellView, .mermaidDiagram(let data)):
      mermaid.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onToggleSource: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isShowingSource.toggle() }
        },
        onExpand: interaction.onExpandMermaid,
        onCopyCode: interaction.onCopyCode
      )
    case (let error as MacErrorBannerCellView, .messageError(let data)):
      error.configure(data: data, theme: theme, maxContentWidth: maxContentWidth)
    case (let timeline as MacActivityTimelineCellView, .activityTimeline(let data)):
      let usesWrapper = data.usesSummaryWrapper
      timeline.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        onToggleWrapper: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { state in
            state.isExpanded.toggle()
            if !state.isExpanded {
              state.isShowingAllTimelineSteps = false
            }
          }
        },
        onToggleStep: { [weak self] stepID in
          self?.toggleBlockDisplayState(for: blockID) { state in
            if !usesWrapper {
              state.isExpanded.toggle()
              if state.isExpanded {
                state.expandedStepIDs.insert(stepID)
              } else {
                state.expandedStepIDs.remove(stepID)
              }
            } else if state.expandedStepIDs.contains(stepID) {
              state.expandedStepIDs.remove(stepID)
            } else {
              state.expandedStepIDs.insert(stepID)
            }
          }
        },
        onExpandFold: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isShowingAllTimelineSteps = true }
        },
        onCopyReasoning: interaction.onCopyReasoning,
        onExpandReasoning: interaction.onExpandReasoning,
        onOpenURL: interaction.onOpenURL
      )
    case (let actions as MacMessageActionsCellView, .messageActions(let data)):
      actions.configure(
        data: data,
        theme: theme,
        maxContentWidth: maxContentWidth,
        interaction: interaction
      )
    case (let card as MacInteractiveCardCellView, .interactiveCard(let data)):
      card.configure(
        data: data,
        cardView: interactiveCardViewBuilder?(data.cardID),
        maxContentWidth: maxContentWidth,
        onMeasuredHeight: { [weak self] cardID, measuredHeight in
          self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
        }
      )
    default:
      break
    }
    if let highlightable = view as? MacTranscriptSearchHighlightableCell {
      highlightable.applySearchContext(searchIndex.blockContext(for: block, state: searchState))
    }
  }

  private func handleMeasuredInteractiveCardHeight(cardID: String, height: CGFloat) {
    let clamped = max(60, ceil(height))
    if let existing = measuredInteractiveCardHeights[cardID], abs(existing - clamped) <= 1.5 {
      return
    }
    measuredInteractiveCardHeights[cardID] = clamped

    let targetID = TranscriptBlock.ID(messageID: "__interactive__", localKey: "card-\(cardID)")
    guard let index = blocks.firstIndex(where: { $0.id == targetID }),
      case .interactiveCard(let oldDescriptor) = blocks[index].kind
    else { return }

    let updatedDescriptor = TranscriptInteractiveCardDescriptor(
      id: oldDescriptor.id,
      estimatedHeight: clamped,
      revision: oldDescriptor.revision
    )
    let isLast = blocks[index].isMessageEnd
    let newKind: BlockKind = .interactiveCard(updatedDescriptor)
    let newHash = TranscriptFlattener.computeContentHash(
      role: .system,
      kind: newKind,
      isMessageEnd: isLast
    )
    let updatedBlock = TranscriptBlock(
      id: targetID,
      messageID: "__interactive__",
      role: .system,
      kind: newKind,
      contentHash: newHash,
      isStreamingTail: false,
      isMessageEnd: isLast
    )
    blocks[index] = updatedBlock

    if let cardIdx = interactiveCards.firstIndex(where: { $0.id == cardID }) {
      interactiveCards[cardIdx] = updatedDescriptor
    }

    let width = resolvedContentWidth()
    let bottomSpacing: CGFloat = isLast ? 14 : 8
    let outerInsets = TranscriptEdgeInsets(top: 6, leading: 16, bottom: bottomSpacing, trailing: 16)
    let cardWidth = max(width - outerInsets.leading - outerInsets.trailing, 100)
    let cardRect = CGRect(x: outerInsets.leading, y: outerInsets.top, width: cardWidth, height: clamped)
    let key = TranscriptLayoutEngine.makeLayoutKey(
      for: updatedBlock,
      containerWidth: width,
      theme: theme
    )
    let snapshot = BlockLayoutSnapshot(
      key: key,
      totalHeight: outerInsets.top + clamped + outerInsets.bottom,
      contentInsets: outerInsets,
      containerWidth: width,
      payload: .interactiveCard(
        InteractiveCardLayoutData(
          cardID: cardID,
          cardRect: cardRect,
          revision: updatedDescriptor.revision
        )
      )
    )
    snapshotsByBlockID[targetID] = snapshot

    let wasNearBottom = isPinnedToBottom && !isUserScrolling
    _ = heightIndex.setHeight(normalizedRowHeight(snapshot.totalHeight), at: index)
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = 0
      tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: index))
    }
    if let cellView = tableView.view(atColumn: 0, row: index, makeIfNecessary: false) {
      reconfigureCellView(cellView, with: updatedBlock, snapshot: snapshot)
    }
    tableView.layoutSubtreeIfNeeded()
    if wasNearBottom {
      scrollToBottomImmediate()
    }
  }

  // MARK: - Scroll Notifications & Helpers

  private func normalizedRowHeight(_ raw: CGFloat) -> CGFloat {
    max(1, ceil(raw))
  }

  private func bottomScrollOffsetY() -> CGFloat {
    let clipHeight = scrollView.contentView.bounds.height
    let documentHeight: CGFloat
    if !blocks.isEmpty, tableView.numberOfRows == blocks.count {
      let lastRowMaxY = tableView.rect(ofRow: blocks.count - 1).maxY
      documentHeight = lastRowMaxY > 0 ? lastRowMaxY : tableView.frame.height
    } else {
      documentHeight = heightIndex.totalHeight
    }
    return max(-topInset, documentHeight + bottomInset - clipHeight)
  }

  private func clampOffsetY(_ y: CGFloat) -> CGFloat {
    min(max(y, -topInset), bottomScrollOffsetY())
  }

  private func setScrollOffsetImmediate(_ y: CGFloat) {
    isApplyingProgrammaticScroll = true
    let constrained = scrollView.contentView.constrainBoundsRect(
      NSRect(origin: NSPoint(x: 0, y: y), size: scrollView.contentView.bounds.size)
    ).origin
    scrollView.contentView.scroll(to: constrained)
    scrollView.reflectScrolledClipView(scrollView.contentView)
    isApplyingProgrammaticScroll = false
  }

  private func scrollToBottomImmediate() {
    setScrollOffsetImmediate(bottomScrollOffsetY())
  }

  private func isCurrentlyNearBottom() -> Bool {
    let distance = bottomScrollOffsetY() - scrollView.contentView.bounds.origin.y
    return distance <= 36
  }

  private func notifyScrollStateIfNeeded(userDidScroll: Bool, force: Bool) {
    let nearBottom = isCurrentlyNearBottom()
    if force || nearBottom != lastReportedNearBottom || userDidScroll {
      lastReportedNearBottom = nearBottom
      onScrollStateChange?(nearBottom, userDidScroll)
    }
  }

  @objc private func handleWillStartLiveScroll(_ notification: Notification) {
    scrollToBottomGeneration &+= 1
    isApplyingProgrammaticScroll = false
    isUserScrolling = true
    if !isCurrentlyNearBottom() {
      isPinnedToBottom = false
    }
    notifyScrollStateIfNeeded(userDidScroll: true, force: true)
  }

  @objc private func handleDidEndLiveScroll(_ notification: Notification) {
    isUserScrolling = false
    if isApplyingProgrammaticScroll {
      return
    }
    let nearBottom = isCurrentlyNearBottom()
    isPinnedToBottom = nearBottom
    notifyScrollStateIfNeeded(userDidScroll: true, force: true)
    if isActive {
      scheduleVisiblePrefetchWindow()
    }
  }

  @objc private func handleClipBoundsChanged(_ notification: Notification) {
    guard !isApplyingProgrammaticScroll else { return }
    let nearBottom = isCurrentlyNearBottom()
    if nearBottom {
      isPinnedToBottom = true
    } else if isUserScrolling {
      isPinnedToBottom = false
    }
    notifyScrollStateIfNeeded(userDidScroll: isUserScrolling, force: false)
    if isActive {
      scheduleVisiblePrefetchWindow()
    }
  }
}
#endif
