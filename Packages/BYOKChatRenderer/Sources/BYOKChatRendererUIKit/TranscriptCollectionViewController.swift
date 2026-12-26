#if canImport(UIKit)
import BYOKChatRendererCore
import QuartzCore
import SwiftUI
import UIKit
import WebKit

/// Native UIKit transcript host powered by `UICollectionView`, `TranscriptCollectionViewLayout`,
/// and `TranscriptLayoutEngine` with Tier 1/2/3 viewport-first measurement and anchor preservation.
@MainActor
public final class TranscriptCollectionViewController: UIViewController,
  UICollectionViewDataSource,
  UICollectionViewDelegate,
  UIGestureRecognizerDelegate
{
  private let layout = TranscriptCollectionViewLayout()
  private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
  private lazy var backgroundTapGesture: UITapGestureRecognizer = {
    let tap = UITapGestureRecognizer(target: self, action: #selector(handleBackgroundTap))
    tap.cancelsTouchesInView = false
    tap.delegate = self
    return tap
  }()
  private let layoutEngine: TranscriptLayoutEngine

  private var messages: [TranscriptInputMessage] = []
  private var interactiveCards: [TranscriptInteractiveCardDescriptor] = []
  private var interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)?
  private var measuredInteractiveCardHeights: [String: CGFloat] = [:]
  private var inputMessageByID: [String: TranscriptInputMessage] = [:]
  private var blocks: [TranscriptBlock] = []
  private var targetBlocks: [TranscriptBlock]?
  private var blockIndexByID: [TranscriptBlock.ID: Int] = [:]
  private var flattener = IncrementalTranscriptFlattener()
  private var snapshotsByBlockID: [TranscriptBlock.ID: BlockLayoutSnapshot] = [:]
  private var displayStatesByBlockID: [TranscriptBlock.ID: BlockDisplayState] = [:]
  private var inFlightSingleBlockIDs: Set<TranscriptBlock.ID> = []
  private var activePrefetchRange: Range<Int>?
  private var theme: TranscriptTheme = .defaultLight
  private var interaction: TranscriptInteraction = .none
  private var searchState: TranscriptSearchState = .empty
  private var searchIndex: TranscriptSearchIndex = .empty
  private var searchIndexTask: Task<Void, Never>?
  private var searchIndexGeneration: UInt64 = 0
  private var pendingScrollTarget: TranscriptScrollTarget?
  private var lastHandledScrollTargetToken: String?
  private var scrollTargetTask: Task<Void, Never>?
  private var lastKnownWidth: CGFloat = 0
  private var topSafeAreaInset: CGFloat = 0
  private var bottomSafeAreaInset: CGFloat = 0
  private var bottomInset: CGFloat = 0

  private var hasCompletedInitialBottomAnchor = false
  private var isPinnedToBottom = true
  private var isUserDragging = false
  private var lastReportedNearBottom = true

  private var tier1Task: Task<Void, Never>?
  private var prefetchTask: Task<Void, Never>?
  private var incrementalUpdateTask: Task<Void, Never>?
  private var tailUpdateTask: Task<Void, Never>?
  private var inlineImageLoadTasks: [TranscriptBlock.ID: Task<Void, Never>] = [:]
  private var layoutGeneration: UInt64 = 0

  public var onScrollStateChange: ((_ isNearBottom: Bool, _ isUserDragging: Bool) -> Void)?
  public var onInitialLayoutReady: (() -> Void)?
  public var onTapBackground: (() -> Void)?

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

  public override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .clear

    collectionView.backgroundColor = .clear
    collectionView.alwaysBounceVertical = true
    collectionView.keyboardDismissMode = .interactive
    collectionView.contentInsetAdjustmentBehavior = .automatic
    // Disable UIKit's cell pre-warming buffer: our custom `TranscriptCollectionViewLayout`
    // updates heights asynchronously as off-main snapshots arrive, and UIKit's hidden
    // prefetched-cell cache is invisible to `cellForItem(at:)` (causing prefetched cells
    // to enter the viewport unconfigured/blank or with stale bounds). Off-main Tier 2
    // layout prefetching is driven directly by `scheduleVisiblePrefetchWindow()`.
    collectionView.isPrefetchingEnabled = false
    collectionView.dataSource = self
    collectionView.delegate = self

    collectionView.register(
      ProseBlockCell.self,
      forCellWithReuseIdentifier: ProseBlockCell.reuseIdentifier
    )
    collectionView.register(
      CalloutBlockCell.self,
      forCellWithReuseIdentifier: CalloutBlockCell.reuseIdentifier
    )
    collectionView.register(
      DetailsBlockCell.self,
      forCellWithReuseIdentifier: DetailsBlockCell.reuseIdentifier
    )
    collectionView.register(
      FootnotesBlockCell.self,
      forCellWithReuseIdentifier: FootnotesBlockCell.reuseIdentifier
    )
    collectionView.register(
      UserBubbleBlockCell.self,
      forCellWithReuseIdentifier: UserBubbleBlockCell.reuseIdentifier
    )
    collectionView.register(
      CodeBlockCell.self,
      forCellWithReuseIdentifier: CodeBlockCell.reuseIdentifier
    )
    collectionView.register(
      TableBlockCell.self,
      forCellWithReuseIdentifier: TableBlockCell.reuseIdentifier
    )
    collectionView.register(
      DisplayMathBlockCell.self,
      forCellWithReuseIdentifier: DisplayMathBlockCell.reuseIdentifier
    )
    collectionView.register(
      ErrorBannerBlockCell.self,
      forCellWithReuseIdentifier: ErrorBannerBlockCell.reuseIdentifier
    )
    collectionView.register(
      ActivityTimelineBlockCell.self,
      forCellWithReuseIdentifier: ActivityTimelineBlockCell.reuseIdentifier
    )
    collectionView.register(
      MessageActionsBlockCell.self,
      forCellWithReuseIdentifier: MessageActionsBlockCell.reuseIdentifier
    )
    collectionView.register(
      MermaidDiagramBlockCell.self,
      forCellWithReuseIdentifier: MermaidDiagramBlockCell.reuseIdentifier
    )
    collectionView.register(
      InlineImageBlockCell.self,
      forCellWithReuseIdentifier: InlineImageBlockCell.reuseIdentifier
    )
    collectionView.register(
      AttachmentStripBlockCell.self,
      forCellWithReuseIdentifier: AttachmentStripBlockCell.reuseIdentifier
    )
    collectionView.register(
      InteractiveCardBlockCell.self,
      forCellWithReuseIdentifier: InteractiveCardBlockCell.reuseIdentifier
    )

    collectionView.addGestureRecognizer(backgroundTapGesture)

    view.addSubview(collectionView)
    setContentScrollView(collectionView, for: .top)
    setContentScrollView(collectionView, for: .bottom)

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleContentSizeCategoryChanged),
      name: UIContentSizeCategory.didChangeNotification,
      object: nil
    )
  }

  public override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    collectionView.frame = view.bounds
    applySafeAreaAndContentInsetsIfNeeded()

    let currentWidth = collectionView.bounds.width
    guard currentWidth > 1 else { return }

    if abs(currentWidth - lastKnownWidth) > 0.5 {
      let anchor = captureReadingAnchor()
      lastKnownWidth = currentWidth
      if let pending = targetBlocks {
        incrementalUpdateTask?.cancel()
        incrementalUpdateTask = nil
        tailUpdateTask?.cancel()
        tailUpdateTask = nil
        blocks = pending
        targetBlocks = nil
        rebuildBlockIndex()
      }
      relayoutForGeometryOrThemeChange(preserving: anchor)
    }
  }

  public override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    applySafeAreaAndContentInsetsIfNeeded()
  }

  // MARK: - Public Updates

  public func update(
    messages newMessages: [TranscriptInputMessage],
    interactiveCards newInteractiveCards: [TranscriptInteractiveCardDescriptor] = [],
    interactiveCardViewBuilder newInteractiveCardViewBuilder: (@MainActor (String) -> AnyView?)? = nil,
    theme newTheme: TranscriptTheme,
    topSafeAreaInset newTopSafeAreaInset: CGFloat = 0,
    bottomSafeAreaInset newBottomSafeAreaInset: CGFloat = 0,
    bottomInset newBottomInset: CGFloat,
    searchState newSearchState: TranscriptSearchState = .empty,
    scrollTarget newScrollTarget: TranscriptScrollTarget? = nil,
    interaction newInteraction: TranscriptInteraction
  ) {
    interaction = newInteraction
    interactiveCardViewBuilder = newInteractiveCardViewBuilder

    let clampedTopSafeArea = max(0, newTopSafeAreaInset)
    let clampedBottomSafeArea = max(0, newBottomSafeAreaInset)
    let insetChanged =
      abs(clampedTopSafeArea - topSafeAreaInset) > 0.5
      || abs(clampedBottomSafeArea - bottomSafeAreaInset) > 0.5
      || abs(newBottomInset - bottomInset) > 0.5
    if insetChanged {
      topSafeAreaInset = clampedTopSafeArea
      bottomSafeAreaInset = clampedBottomSafeArea
      bottomInset = newBottomInset
      if isViewLoaded {
        applySafeAreaAndContentInsetsIfNeeded()
      }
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
    guard themeChanged || messagesChanged || cardsChanged else {
      if searchChanged {
        if queryChanged {
          rebuildSearchIndex()
        }
        refreshSearchHighlightsOnVisibleCells()
      }
      if hasNewScrollTarget, isViewLoaded, hasCompletedInitialBottomAnchor {
        executePendingScrollTargetIfNeeded()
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

    let currentViewWidth = max(collectionView.bounds.width, view.bounds.width)
    let width = currentViewWidth > 1 ? currentViewWidth : 320

    if themeChanged {
      let anchor = captureReadingAnchor()
      incrementalUpdateTask?.cancel()
      incrementalUpdateTask = nil
      tailUpdateTask?.cancel()
      tailUpdateTask = nil
      cancelAllInlineImageLoads()
      targetBlocks = nil
      blocks = newBlocks
      rebuildBlockIndex()
      snapshotsByBlockID.removeAll(keepingCapacity: true)
      relayoutForGeometryOrThemeChange(preserving: anchor)
      return
    }

    let isColdOpen = blocks.isEmpty || (blocks.first?.messageID != newBlocks.first?.messageID)

    // Same-conversation live updates: avoid `collectionView.reloadData()` so streaming block
    // transitions and stream completion (appending `.messageActions`, flipping `isMessageEnd`,
    // `isStreamingTail`, timeline `isStreaming`, or interactive MCP cards) commit atomically
    // in one frame with zero flash.
    if !isColdOpen, (messagesChanged || cardsChanged), currentViewWidth > 1 {
      let sameIDPrefix = Self.commonSameIDPrefixCount(blocks, newBlocks)

      // Fast path 1: single streaming tail text update (same count & IDs, only last block changed).
      if incrementalUpdateTask == nil,
        targetBlocks == nil,
        blocks.count == newBlocks.count,
        sameIDPrefix == blocks.count,
        !blocks.isEmpty,
        blocks.dropLast().elementsEqual(newBlocks.dropLast(), by: { $0.contentHash == $1.contentHash })
      {
        let lastIndex = blocks.count - 1
        blocks[lastIndex] = newBlocks[lastIndex]
        updateStreamingTailBlock(at: lastIndex, width: width)
        return
      }

      // Fast path 2: staged incremental diff (pre-measure changed visible/tail + inserted rows
      // off-main, then commit `deleteItems`/`insertItems` + in-place reconfigure without animation).
      if sameIDPrefix > 0 {
        let visibleItems = collectionView.indexPathsForVisibleItems.map(\.item)
        let visibleLower = max(0, (visibleItems.min() ?? 0) - 4)
        let visibleUpper = min(newBlocks.count, (visibleItems.max() ?? min(newBlocks.count, 24)) + 6)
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
            width: width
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
    rebuildBlockIndex()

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

    let initialHeights = blocks.map { block -> CGFloat in
      if let cached = snapshotsByBlockID[block.id], cached.key.contentHash == block.contentHash {
        return cached.totalHeight
      }
      return TranscriptLayoutEngine.estimatedHeight(
        for: block,
        containerWidth: width,
        theme: theme,
        displayState: displayStatesByBlockID[block.id] ?? .default
      )
    }
    layout.heightIndex.rebuild(with: initialHeights)
    collectionView.reloadData()
    layout.invalidateLayout()

    let shouldAnchorToBottom = (isColdOpen && pendingScrollTarget == nil) || isPinnedToBottom
    if shouldAnchorToBottom {
      scrollToBottomImmediate()
    } else if let target = pendingScrollTarget,
      let targetIdx = resolveBlockIndex(for: target.kind)
    {
      scrollCoarsely(toBlockIndex: targetIdx, animated: false)
    }
    collectionView.layoutIfNeeded()

    // Defer Tier 1/2 layout until `viewDidLayoutSubviews` provides a real viewport width
    // so we don't compute and immediately discard a 320pt layout pass on initial mount.
    if currentViewWidth > 1 {
      lastKnownWidth = currentViewWidth
      scheduleTier1AndTier2Layout(anchorToBottom: shouldAnchorToBottom, preserveAnchor: nil)
    }
  }

  private func rebuildBlockIndex() {
    blockIndexByID.removeAll(keepingCapacity: true)
    blockIndexByID.reserveCapacity(blocks.count)
    for (index, block) in blocks.enumerated() {
      blockIndexByID[block.id] = index
    }
    rebuildSearchIndex()
  }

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
        self.refreshSearchHighlightsOnVisibleCells()
        if self.pendingScrollTarget != nil, self.isViewLoaded, self.hasCompletedInitialBottomAnchor {
          self.executePendingScrollTargetIfNeeded()
        }
      }
    }
  }

  private func refreshSearchHighlightsOnVisibleCells() {
    for indexPath in collectionView.indexPathsForVisibleItems {
      guard indexPath.item >= 0, indexPath.item < blocks.count,
        let cell = collectionView.cellForItem(at: indexPath) as? TranscriptSearchHighlightableCell
      else { continue }
      let block = blocks[indexPath.item]
      cell.applySearchContext(searchIndex.blockContext(for: block, state: searchState))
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

  private func scrollCoarsely(toBlockIndex index: Int, animated: Bool) {
    guard index >= 0, index < layout.heightIndex.count else { return }
    let blockTop = layout.contentTopPadding + layout.heightIndex.offset(for: index)
    let blockHeight = layout.heightIndex.height(at: index)
    let visibleHeight = max(
      120,
      collectionView.bounds.height
        - collectionView.adjustedContentInset.top
        - collectionView.adjustedContentInset.bottom
    )
    let desiredCenterY = blockTop + min(blockHeight * 0.5, visibleHeight * 0.35)
    let rawOffsetY = desiredCenterY - collectionView.adjustedContentInset.top - visibleHeight * 0.42
    let targetY = clampOffsetY(rawOffsetY)
    collectionView.setContentOffset(CGPoint(x: 0, y: targetY), animated: animated)
    notifyScrollStateIfNeeded(force: true)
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
    guard let targetIndex = resolveBlockIndex(for: target.kind),
      targetIndex >= 0,
      targetIndex < blocks.count
    else { return }

    lastHandledScrollTargetToken = target.token
    pendingScrollTarget = nil
    isPinnedToBottom = false
    isUserDragging = false

    let targetBlock = blocks[targetIndex]
    // Auto-expand collapsed blocks when jumping directly to a find match inside them.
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

    scrollCoarsely(toBlockIndex: targetIndex, animated: false)

    let currentBlocks = blocks
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let width = max(collectionView.bounds.width, view.bounds.width, 320)
    let rangeStart = max(0, targetIndex - 6)
    let rangeEnd = min(currentBlocks.count, targetIndex + 10)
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
        guard let resolvedIdx = self.blockIndexByID[targetBlockID],
          resolvedIdx < self.layout.heightIndex.count
        else { return }

        let blockTop = self.layout.contentTopPadding + self.layout.heightIndex.offset(for: resolvedIdx)
        let blockHeight = self.layout.heightIndex.height(at: resolvedIdx)
        var innerY = min(blockHeight * 0.25, 80)

        if case .findMatch(let msgID, let query, let occ) = target.kind,
          let snap = self.snapshotsByBlockID[targetBlockID]
        {
          let tempState = TranscriptSearchState(
            query: query,
            activeMessageID: msgID,
            activeOccurrenceInMessage: occ
          )
          let ctx = self.searchIndex.blockContext(for: self.blocks[resolvedIdx], state: tempState)
          if let exactMatchY = TranscriptSearchEngine.verticalOffset(for: ctx, in: snap.payload) {
            innerY = exactMatchY
          }
        }

        let visibleHeight = max(
          120,
          self.collectionView.bounds.height
            - self.collectionView.adjustedContentInset.top
            - self.collectionView.adjustedContentInset.bottom
        )
        let rawOffsetY = (blockTop + innerY) - self.collectionView.adjustedContentInset.top - visibleHeight * 0.42
        let clampedY = self.clampOffsetY(rawOffsetY)
        self.collectionView.setContentOffset(CGPoint(x: 0, y: clampedY), animated: target.animated)
        self.refreshSearchHighlightsOnVisibleCells()
        self.notifyScrollStateIfNeeded(force: true)
        self.scheduleVisiblePrefetchWindow()
      }
    }
  }

  public func scrollToBottom(animated: Bool) {
    isPinnedToBottom = true
    isUserDragging = false
    guard !blocks.isEmpty else { return }
    let targetY = bottomScrollOffsetY()
    collectionView.setContentOffset(CGPoint(x: 0, y: targetY), animated: animated)
    notifyScrollStateIfNeeded(force: true)
  }

  // MARK: - UICollectionViewDataSource

  public func collectionView(
    _ collectionView: UICollectionView,
    numberOfItemsInSection section: Int
  ) -> Int {
    blocks.count
  }

  public func collectionView(
    _ collectionView: UICollectionView,
    cellForItemAt indexPath: IndexPath
  ) -> UICollectionViewCell {
    let block = blocks[indexPath.item]
    let snapshot = snapshotsByBlockID[block.id]
    if snapshot == nil {
      requestSingleBlockLayout(at: indexPath.item, block: block)
    }

    let blockID = block.id
    let messageID = block.messageID

    switch block.kind {
    case .prose:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: ProseBlockCell.reuseIdentifier,
        for: indexPath
      ) as! ProseBlockCell
      if case .prose(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, onOpenURL: interaction.onOpenURL)
      }
      return cell

    case .callout:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: CalloutBlockCell.reuseIdentifier,
        for: indexPath
      ) as! CalloutBlockCell
      if case .callout(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, onOpenURL: interaction.onOpenURL)
      }
      return cell

    case .details:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: DetailsBlockCell.reuseIdentifier,
        for: indexPath
      ) as! DetailsBlockCell
      if case .details(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          },
          onOpenURL: interaction.onOpenURL,
          onSelectFootnote: { [weak self] _ in
            self?.scrollToFootnotes(inMessageID: messageID)
          }
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          theme: theme,
          onToggleExpand: nil,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .footnotes:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: FootnotesBlockCell.reuseIdentifier,
        for: indexPath
      ) as! FootnotesBlockCell
      if case .footnotes(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(data: data, theme: theme, onOpenURL: interaction.onOpenURL)
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, onOpenURL: interaction.onOpenURL)
      }
      return cell

    case .userBubble:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: UserBubbleBlockCell.reuseIdentifier,
        for: indexPath
      ) as! UserBubbleBlockCell
      let inputMsg = inputMessageByID[messageID]
      if case .userBubble(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          messageID: messageID,
          canEdit: inputMsg?.canEdit ?? false,
          theme: theme,
          interaction: interaction,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          }
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          messageID: messageID,
          canEdit: inputMsg?.canEdit ?? false,
          theme: theme,
          interaction: interaction,
          onToggleExpand: nil
        )
      }
      return cell

    case .activityTimeline(let timelinePayload):
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: ActivityTimelineBlockCell.reuseIdentifier,
        for: indexPath
      ) as! ActivityTimelineBlockCell
      let usesWrapper = timelinePayload.usesSummaryWrapper
      if case .activityTimeline(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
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
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          theme: theme,
          onToggleWrapper: nil,
          onToggleStep: nil,
          onCopyReasoning: interaction.onCopyReasoning,
          onExpandReasoning: interaction.onExpandReasoning,
          onOpenURL: interaction.onOpenURL
        )
      }
      return cell

    case .codeBlock:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: CodeBlockCell.reuseIdentifier,
        for: indexPath
      ) as! CodeBlockCell
      if case .codeBlock(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onCopyCode: interaction.onCopyCode,
          onShareCode: interaction.onShareCode,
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
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          theme: theme,
          onCopyCode: interaction.onCopyCode,
          onShareCode: interaction.onShareCode,
          onExpandCode: interaction.onExpandCode
        )
      }
      return cell

    case .mermaidDiagram:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: MermaidDiagramBlockCell.reuseIdentifier,
        for: indexPath
      ) as! MermaidDiagramBlockCell
      if case .mermaidDiagram(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onToggleSource: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isShowingSource.toggle() }
          },
          onExpand: interaction.onExpandMermaid,
          onCopyCode: interaction.onCopyCode
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          theme: theme,
          onToggleSource: nil,
          onExpand: interaction.onExpandMermaid,
          onCopyCode: interaction.onCopyCode
        )
      }
      return cell

    case .table:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: TableBlockCell.reuseIdentifier,
        for: indexPath
      ) as! TableBlockCell
      if case .table(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          theme: theme,
          onToggleExpand: { [weak self] in
            self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
          },
          onCopyTable: interaction.onCopyTable,
          onExpandTable: interaction.onExpandTable
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          theme: theme,
          onToggleExpand: nil,
          onCopyTable: interaction.onCopyTable,
          onExpandTable: interaction.onExpandTable
        )
      }
      return cell

    case .displayMath:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: DisplayMathBlockCell.reuseIdentifier,
        for: indexPath
      ) as! DisplayMathBlockCell
      if case .displayMath(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(data: data, theme: theme, onCopyMath: interaction.onCopyMath)
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, onCopyMath: interaction.onCopyMath)
      }
      return cell

    case .inlineImage:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: InlineImageBlockCell.reuseIdentifier,
        for: indexPath
      ) as! InlineImageBlockCell
      if let snapshot, case .inlineImage(let data) = snapshot.payload {
        cell.configuredLayoutKey = snapshot.key
        cell.configure(
          data: data,
          theme: theme,
          interaction: interaction,
          onRetry: { [weak self] in
            self?.retryInlineImage(for: blockID)
          }
        )
        scheduleInlineImageLoadIfNeeded(for: block, snapshot: snapshot)
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, interaction: interaction)
      }
      return cell

    case .attachmentStrip:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: AttachmentStripBlockCell.reuseIdentifier,
        for: indexPath
      ) as! AttachmentStripBlockCell
      if case .attachmentStrip(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          messageID: messageID,
          theme: theme,
          interaction: interaction
        )
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(
          data: nil,
          messageID: messageID,
          theme: theme,
          interaction: interaction
        )
      }
      return cell

    case .interactiveCard(let descriptor):
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: InteractiveCardBlockCell.reuseIdentifier,
        for: indexPath
      ) as! InteractiveCardBlockCell
      let cardView = interactiveCardViewBuilder?(descriptor.id)
      if case .interactiveCard(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(
          data: data,
          cardView: cardView,
          parentController: self,
          onMeasuredHeight: { [weak self] cardID, measuredHeight in
            self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
          }
        )
      } else {
        cell.configuredLayoutKey = nil
        let width = max(collectionView.bounds.width, view.bounds.width, 320)
        let fallbackHeight = measuredInteractiveCardHeights[descriptor.id] ?? descriptor.estimatedHeight
        let fallbackData = InteractiveCardLayoutData(
          cardID: descriptor.id,
          cardRect: CGRect(x: 16, y: 6, width: max(width - 32, 100), height: fallbackHeight),
          revision: descriptor.revision
        )
        cell.configure(
          data: fallbackData,
          cardView: cardView,
          parentController: self,
          onMeasuredHeight: { [weak self] cardID, measuredHeight in
            self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
          }
        )
      }
      return cell

    case .messageError, .statusNotice:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: ErrorBannerBlockCell.reuseIdentifier,
        for: indexPath
      ) as! ErrorBannerBlockCell
      if case .messageError(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(data: data, theme: theme)
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme)
      }
      return cell

    case .messageActions:
      let cell = collectionView.dequeueReusableCell(
        withReuseIdentifier: MessageActionsBlockCell.reuseIdentifier,
        for: indexPath
      ) as! MessageActionsBlockCell
      if case .messageActions(let data) = snapshot?.payload {
        cell.configuredLayoutKey = snapshot?.key
        cell.configure(data: data, theme: theme, interaction: interaction)
      } else {
        cell.configuredLayoutKey = nil
        cell.configure(data: nil, theme: theme, interaction: interaction)
      }
      return cell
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
    let width = max(collectionView.bounds.width, view.bounds.width, 320)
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
        guard let self,
          self.layoutGeneration == generation,
          (self.displayStatesByBlockID[blockID] ?? .default) == state,
          let currentIndex = self.blocks.firstIndex(where: { $0.id == blockID })
        else { return }

        let previousOffsetY = self.collectionView.contentOffset.y
        self.snapshotsByBlockID[blockID] = snapshot
        let delta = self.layout.heightIndex.setHeight(snapshot.totalHeight, at: currentIndex)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        UIView.performWithoutAnimation {
          if abs(delta) > 0.25 {
            self.layout.invalidateLayout()
          }
          // Pin the tapped header at its exact screen Y; only clamp when collapsing shrinks
          // contentSize below the current scroll offset.
          let targetOffsetY = self.clampOffsetY(previousOffsetY)
          if abs(targetOffsetY - self.collectionView.contentOffset.y) > 0.25 {
            self.collectionView.contentOffset = CGPoint(x: 0, y: targetOffsetY)
          }
          self.collectionView.layoutIfNeeded()

          let indexPath = IndexPath(item: currentIndex, section: 0)
          if let cell = self.collectionView.cellForItem(at: indexPath) {
            self.reconfigureCell(cell, with: self.blocks[currentIndex], snapshot: snapshot)
            (cell as? TranscriptBlockCellState)?.ensureLayoutMatchesBounds()
          }

          // Refresh any newly revealed visible cells (e.g. pulled into view on collapse).
          for visibleIP in self.collectionView.indexPathsForVisibleItems {
            let idx = visibleIP.item
            guard idx >= 0, idx < self.blocks.count,
              let visibleCell = self.collectionView.cellForItem(at: visibleIP)
            else { continue }
            let visibleBlock = self.blocks[idx]
            if let visibleSnap = self.snapshotsByBlockID[visibleBlock.id] {
              let cellState = visibleCell as? TranscriptBlockCellState
              if cellState?.configuredLayoutKey != visibleSnap.key {
                self.reconfigureCell(visibleCell, with: visibleBlock, snapshot: visibleSnap)
              }
              cellState?.ensureLayoutMatchesBounds()
            } else if !self.inFlightSingleBlockIDs.contains(visibleBlock.id) {
              self.requestSingleBlockLayout(at: idx, block: visibleBlock)
            }
          }
        }
        CATransaction.commit()

        self.isPinnedToBottom = self.isCurrentlyNearBottom()
        self.notifyScrollStateIfNeeded(force: true)
      }
    }
  }

  private func scrollToFootnotes(inMessageID messageID: String) {
    guard let targetIndex = blocks.firstIndex(where: {
      $0.messageID == messageID && $0.id.localKey == "footnotes"
    }) else { return }
    isPinnedToBottom = false
    let targetY = layout.contentTopPadding + layout.heightIndex.offset(for: targetIndex) - collectionView.adjustedContentInset.top - 16
    collectionView.setContentOffset(CGPoint(x: 0, y: clampOffsetY(targetY)), animated: true)
  }

  // MARK: - UICollectionViewDelegate

  public func collectionView(
    _ collectionView: UICollectionView,
    willDisplay cell: UICollectionViewCell,
    forItemAt indexPath: IndexPath
  ) {
    guard indexPath.item >= 0, indexPath.item < blocks.count else { return }
    let block = blocks[indexPath.item]
    if let snapshot = snapshotsByBlockID[block.id] {
      if (cell as? TranscriptBlockCellState)?.configuredLayoutKey != snapshot.key {
        reconfigureCell(cell, with: block, snapshot: snapshot)
      }
      (cell as? TranscriptBlockCellState)?.ensureLayoutMatchesBounds()
    } else {
      requestSingleBlockLayout(at: indexPath.item, block: block)
    }
    if let highlightable = cell as? TranscriptSearchHighlightableCell {
      highlightable.applySearchContext(searchIndex.blockContext(for: block, state: searchState))
    }
  }

  // MARK: - UIScrollViewDelegate

  public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
    isUserDragging = true
    if !isCurrentlyNearBottom() {
      isPinnedToBottom = false
    }
    notifyScrollStateIfNeeded(force: true)
  }

  public func scrollViewDidScroll(_ scrollView: UIScrollView) {
    let nearBottom = isCurrentlyNearBottom()
    if nearBottom {
      isPinnedToBottom = true
    } else if isUserDragging {
      isPinnedToBottom = false
    }
    notifyScrollStateIfNeeded(force: false)
    if hasCompletedInitialBottomAnchor && !blocks.isEmpty {
      scheduleVisiblePrefetchWindowIfNeeded()
    }
  }

  public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
    if !decelerate {
      isUserDragging = false
      isPinnedToBottom = isCurrentlyNearBottom()
      notifyScrollStateIfNeeded(force: true)
      scheduleVisiblePrefetchWindow()
    }
  }

  public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
    isUserDragging = false
    isPinnedToBottom = isCurrentlyNearBottom()
    notifyScrollStateIfNeeded(force: true)
    scheduleVisiblePrefetchWindow()
  }

  public func scrollViewDidChangeAdjustedContentInset(_ scrollView: UIScrollView) {
    guard !blocks.isEmpty else { return }
    if isPinnedToBottom && !isUserDragging {
      scrollToBottomImmediate()
    } else {
      let clamped = clampOffsetY(collectionView.contentOffset.y)
      if abs(clamped - collectionView.contentOffset.y) > 0.5 {
        collectionView.contentOffset = CGPoint(x: 0, y: clamped)
      }
    }
    notifyScrollStateIfNeeded(force: false)
  }

  // MARK: - Tier 1 / Tier 2 Layout Scheduling & Anchor Preservation

  private struct ReadingAnchor {
    let blockID: TranscriptBlock.ID
    let offsetWithinBlock: CGFloat
  }

  private func captureReadingAnchor() -> ReadingAnchor? {
    guard !blocks.isEmpty, hasCompletedInitialBottomAnchor, !isPinnedToBottom else { return nil }
    let visibleTopY = collectionView.contentOffset.y + collectionView.adjustedContentInset.top - layout.contentTopPadding
    guard let idx = layout.heightIndex.index(atY: max(0, visibleTopY)), idx < blocks.count else {
      return nil
    }
    let blockTop = layout.heightIndex.offset(for: idx)
    return ReadingAnchor(
      blockID: blocks[idx].id,
      offsetWithinBlock: max(0, visibleTopY - blockTop)
    )
  }

  private func relayoutForGeometryOrThemeChange(preserving anchor: ReadingAnchor?) {
    guard !blocks.isEmpty else { return }
    let width = max(collectionView.bounds.width, 320)
    snapshotsByBlockID.removeAll(keepingCapacity: true)

    let estimated = blocks.map {
      TranscriptLayoutEngine.estimatedHeight(
        for: $0,
        containerWidth: width,
        theme: theme,
        displayState: displayStatesByBlockID[$0.id] ?? .default
      )
    }
    layout.heightIndex.rebuild(with: estimated)
    collectionView.reloadData()
    layout.invalidateLayout()

    if let anchor, let anchorIndex = blockIndexByID[anchor.blockID] {
      let y = layout.contentTopPadding + layout.heightIndex.offset(for: anchorIndex) + anchor.offsetWithinBlock - collectionView.adjustedContentInset.top
      collectionView.setContentOffset(CGPoint(x: 0, y: clampOffsetY(y)), animated: false)
    } else if isPinnedToBottom {
      scrollToBottomImmediate()
    }
    collectionView.layoutIfNeeded()

    scheduleTier1AndTier2Layout(anchorToBottom: isPinnedToBottom && anchor == nil, preserveAnchor: anchor)
  }

  private func scheduleTier1AndTier2Layout(
    anchorToBottom: Bool,
    preserveAnchor: ReadingAnchor?
  ) {
    tier1Task?.cancel()
    prefetchTask?.cancel()
    prefetchTask = nil
    activePrefetchRange = nil
    incrementalUpdateTask?.cancel()
    incrementalUpdateTask = nil
    tailUpdateTask?.cancel()
    tailUpdateTask = nil
    inFlightSingleBlockIDs.removeAll(keepingCapacity: true)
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
    let width = max(collectionView.bounds.width, view.bounds.width, 320)
    let viewportHeight = max(collectionView.bounds.height, view.bounds.height, 700)

    let tier1Range: Range<Int>
    if let target = pendingScrollTarget,
      let targetIdx = resolveBlockIndex(for: target.kind)
    {
      let startIdx = max(0, targetIdx - 10)
      let endIdx = min(currentBlocks.count, targetIdx + 16)
      tier1Range = startIdx..<endIdx
    } else if anchorToBottom {
      let targetStartY = max(0, layout.heightIndex.totalHeight - viewportHeight * 2.2)
      let startIdx = layout.heightIndex.index(atY: targetStartY) ?? max(0, currentBlocks.count - 36)
      tier1Range = startIdx..<currentBlocks.count
    } else {
      let minY = collectionView.contentOffset.y - viewportHeight - layout.contentTopPadding
      let maxY = collectionView.contentOffset.y + viewportHeight * 2.0 - layout.contentTopPadding
      let visible = layout.heightIndex.visibleRange(in: minY, maxY: maxY)
      tier1Range = visible.isEmpty ? 0..<min(currentBlocks.count, 32) : visible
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
        } else {
          self.scheduleVisiblePrefetchWindow()
        }
      }
    }
  }

  private func scheduleVisiblePrefetchWindowIfNeeded() {
    guard !blocks.isEmpty else { return }
    let viewportHeight = max(collectionView.bounds.height, 700)
    let visibleMinY = collectionView.contentOffset.y - viewportHeight * 0.5 - layout.contentTopPadding
    let visibleMaxY = collectionView.contentOffset.y + viewportHeight * 1.5 - layout.contentTopPadding
    let nearRange = layout.heightIndex.visibleRange(in: visibleMinY, maxY: visibleMaxY)
    guard !nearRange.isEmpty else { return }

    // If an active prefetch batch already covers the near-viewport window, let it finish
    // rather than cancelling and restarting on every scroll tick.
    if prefetchTask != nil, let active = activePrefetchRange,
      active.lowerBound <= nearRange.lowerBound && active.upperBound >= nearRange.upperBound
    {
      return
    }

    let minY = collectionView.contentOffset.y - viewportHeight * 2.5 - layout.contentTopPadding
    let maxY = collectionView.contentOffset.y + viewportHeight * 3.5 - layout.contentTopPadding
    let range = layout.heightIndex.visibleRange(in: minY, maxY: maxY)
    guard !range.isEmpty else { return }
    schedulePrefetch(range: range)
  }

  private func scheduleVisiblePrefetchWindow() {
    guard !blocks.isEmpty else { return }
    let viewportHeight = max(collectionView.bounds.height, 700)
    let minY = collectionView.contentOffset.y - viewportHeight * 3.0 - layout.contentTopPadding
    let maxY = collectionView.contentOffset.y + viewportHeight * 4.0 - layout.contentTopPadding
    let range = layout.heightIndex.visibleRange(in: minY, maxY: maxY)
    guard !range.isEmpty else { return }
    schedulePrefetch(range: range)
  }

  private func schedulePrefetch(range: Range<Int>) {
    guard !blocks.isEmpty, !range.isEmpty else { return }
    let generation = layoutGeneration
    let currentBlocks = blocks
    let currentTheme = theme
    let currentStates = displayStatesByBlockID
    let width = max(collectionView.bounds.width, view.bounds.width, 320)
    let engine = layoutEngine

    let needsMeasurement = range.contains { idx in
      idx < currentBlocks.count && snapshotsByBlockID[currentBlocks[idx].id] == nil
    }
    guard needsMeasurement else { return }

    prefetchTask?.cancel()
    activePrefetchRange = range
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
        guard let self, self.layoutGeneration == generation else { return }
        self.prefetchTask = nil
        self.activePrefetchRange = nil
        self.applyMeasuredSnapshots(measured, anchorToBottom: false, preserveAnchor: nil)
      }
    }
  }

  private func requestSingleBlockLayout(at index: Int, block: TranscriptBlock) {
    guard !inFlightSingleBlockIDs.contains(block.id) else { return }
    let currentWidth = max(collectionView.bounds.width, view.bounds.width)
    guard currentWidth > 1 else { return }

    inFlightSingleBlockIDs.insert(block.id)
    let generation = layoutGeneration
    let currentTheme = theme
    let state = displayStatesByBlockID[block.id] ?? .default
    let engine = layoutEngine

    Task { [weak self] in
      let snapshot = await engine.layoutBlock(
        block,
        containerWidth: currentWidth,
        theme: currentTheme,
        displayState: state,
        deferRemoteImages: true
      )
      guard !Task.isCancelled else { return }
      await MainActor.run {
        guard let self, self.layoutGeneration == generation else { return }
        self.inFlightSingleBlockIDs.remove(block.id)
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
    prefetchTask = nil
    activePrefetchRange = nil
    incrementalUpdateTask?.cancel()
    tailUpdateTask?.cancel()
    tailUpdateTask = nil
    inFlightSingleBlockIDs.removeAll(keepingCapacity: true)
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
    let visibleTopY = collectionView.contentOffset.y + collectionView.adjustedContentInset.top - layout.contentTopPadding
    let visibleRange = layout.heightIndex.visibleRange(
      in: max(0, visibleTopY),
      maxY: max(0, visibleTopY + collectionView.bounds.height)
    )
    let firstVisibleIndex =
      collectionView.indexPathsForVisibleItems.map(\.item).min()
      ?? visibleRange.lowerBound

    let validIDs = Set(newBlocks.map(\.id))
    pruneInlineImageLoads(validIDs: validIDs)
    snapshotsByBlockID = snapshotsByBlockID.filter { id, _ in
      validIDs.contains(id) && !offscreenDirtyIDs.contains(id)
    }
    displayStatesByBlockID = displayStatesByBlockID.filter { validIDs.contains($0.key) }

    for (blockID, snapshot) in measured {
      snapshotsByBlockID[blockID] = snapshot
    }

    let width = max(collectionView.bounds.width, view.bounds.width, 320)
    var anyHeightChanged = false
    var changedHeightIndices: [Int] = []
    var reconfigureIndices: [Int] = []
    var aboveViewportDelta: CGFloat = 0
    var nextHeights: [CGFloat] = []
    nextHeights.reserveCapacity(newBlocks.count)

    for idx in 0..<sameIDPrefix {
      let block = newBlocks[idx]
      let oldHeight = idx < layout.heightIndex.count ? layout.heightIndex.height(at: idx) : 1
      if let updatedSnapshot = measured[block.id] {
        let newHeight = updatedSnapshot.totalHeight
        nextHeights.append(newHeight)
        reconfigureIndices.append(idx)
        let delta = newHeight - oldHeight
        if abs(delta) > 0.25 {
          anyHeightChanged = true
          changedHeightIndices.append(idx)
          aboveViewportDelta += FenwickHeightIndex.anchorOffsetDelta(
            updatedIndex: idx,
            heightDelta: delta,
            firstVisibleIndex: firstVisibleIndex
          )
        }
      } else {
        nextHeights.append(oldHeight)
      }
    }

    for idx in sameIDPrefix..<newBlocks.count {
      let block = newBlocks[idx]
      if let snapshot = snapshotsByBlockID[block.id] {
        nextHeights.append(snapshot.totalHeight)
      } else {
        nextHeights.append(
          TranscriptLayoutEngine.estimatedHeight(
            for: block,
            containerWidth: width,
            theme: theme,
            displayState: displayStatesByBlockID[block.id] ?? .default
          )
        )
      }
    }

    let removedCount = previousBlocks.count - sameIDPrefix
    let insertedCount = newBlocks.count - sameIDPrefix

    CATransaction.begin()
    CATransaction.setDisableActions(true)
    UIView.performWithoutAnimation {
      if removedCount > 0 || insertedCount > 0 {
        collectionView.performBatchUpdates({
          self.blocks = newBlocks
          self.targetBlocks = nil
          self.rebuildBlockIndex()
          self.layout.heightIndex.rebuild(with: nextHeights)
          if removedCount > 0 {
            let deletes = (sameIDPrefix..<previousBlocks.count).map { IndexPath(item: $0, section: 0) }
            self.collectionView.deleteItems(at: deletes)
          }
          if insertedCount > 0 {
            let inserts = (sameIDPrefix..<newBlocks.count).map { IndexPath(item: $0, section: 0) }
            self.collectionView.insertItems(at: inserts)
          }
        }, completion: nil)
      } else {
        self.blocks = newBlocks
        self.targetBlocks = nil
        self.rebuildBlockIndex()
        for idx in changedHeightIndices {
          _ = self.layout.heightIndex.setHeight(nextHeights[idx], at: idx)
        }
        if anyHeightChanged {
          self.layout.invalidateLayout()
        }
      }

      if isPinnedToBottom && !isUserDragging {
        scrollToBottomImmediate()
      } else if abs(aboveViewportDelta) > 0.25 {
        let currentY = collectionView.contentOffset.y
        let targetY = isUserDragging
          ? (currentY + aboveViewportDelta)
          : clampOffsetY(currentY + aboveViewportDelta)
        collectionView.contentOffset = CGPoint(x: 0, y: targetY)
      }

      collectionView.layoutIfNeeded()

      for idx in reconfigureIndices {
        guard idx < blocks.count,
          let cell = collectionView.cellForItem(at: IndexPath(item: idx, section: 0)),
          let snapshot = snapshotsByBlockID[blocks[idx].id]
        else { continue }
        reconfigureCell(cell, with: blocks[idx], snapshot: snapshot)
        (cell as? TranscriptBlockCellState)?.ensureLayoutMatchesBounds()
      }
    }
    CATransaction.commit()

    if !offscreenDirtyIDs.isEmpty {
      scheduleVisiblePrefetchWindow()
    }

    for (blockID, snapshot) in measured {
      if let idx = blockIndexByID[blockID], idx < blocks.count {
        scheduleInlineImageLoadIfNeeded(for: blocks[idx], snapshot: snapshot)
      }
    }
  }

  private func updateStreamingTailBlock(at index: Int, width: CGFloat) {
    guard index >= 0, index < blocks.count else { return }
    let block = blocks[index]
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
        guard let self, self.layoutGeneration == generation, index < self.blocks.count,
          self.blocks[index].id == block.id,
          self.blocks[index].contentHash == block.contentHash
        else { return }
        self.tailUpdateTask = nil
        self.snapshotsByBlockID[block.id] = snapshot
        let delta = self.layout.heightIndex.setHeight(snapshot.totalHeight, at: index)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if abs(delta) > 0.25 {
          self.layout.invalidateLayout()
        }
        if self.isPinnedToBottom && !self.isUserDragging && delta != 0 {
          let targetY = self.bottomScrollOffsetY()
          self.collectionView.contentOffset = CGPoint(x: 0, y: targetY)
        }
        if abs(delta) > 0.25 {
          self.collectionView.layoutIfNeeded()
        }
        if let cell = self.collectionView.cellForItem(at: IndexPath(item: index, section: 0)) {
          self.reconfigureCell(cell, with: block, snapshot: snapshot)
          (cell as? TranscriptBlockCellState)?.ensureLayoutMatchesBounds()
        }
        CATransaction.commit()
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
    let width = max(collectionView.bounds.width, view.bounds.width, snapshot.containerWidth, 320)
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
          let idx = self.blockIndexByID[blockID],
          idx < self.blocks.count
        else { return }
        let latestBlock = self.blocks[idx]
        let currentWidth = max(self.collectionView.bounds.width, self.view.bounds.width)
        let widthMatches = currentWidth <= 1 || abs(loadedSnapshot.containerWidth - currentWidth) <= 1.0
        if latestBlock.contentHash == expectedHash && widthMatches {
          self.applyMeasuredSnapshots(
            [blockID: loadedSnapshot],
            anchorToBottom: false,
            preserveAnchor: nil
          )
        } else {
          self.snapshotsByBlockID.removeValue(forKey: blockID)
          self.requestSingleBlockLayout(at: idx, block: latestBlock)
        }
      }
    }
  }

  private func retryInlineImage(for blockID: TranscriptBlock.ID) {
    guard let idx = blockIndexByID[blockID], idx < blocks.count else { return }
    let block = blocks[idx]
    guard case .inlineImage = block.kind else { return }
    inlineImageLoadTasks.removeValue(forKey: blockID)?.cancel()
    snapshotsByBlockID.removeValue(forKey: blockID)
    let width = max(collectionView.bounds.width, view.bounds.width, 320)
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

    let currentWidth = collectionView.bounds.width
    let visibleTopY = collectionView.contentOffset.y + collectionView.adjustedContentInset.top - layout.contentTopPadding
    let visibleRange = layout.heightIndex.visibleRange(
      in: max(0, visibleTopY),
      maxY: max(0, visibleTopY + collectionView.bounds.height)
    )
    let firstVisibleIndex =
      collectionView.indexPathsForVisibleItems.map(\.item).min()
      ?? visibleRange.lowerBound

    var anyHeightChanged = false
    var aboveViewportDelta: CGFloat = 0
    var updatedIndexSet: Set<Int> = []
    updatedIndexSet.reserveCapacity(measured.count)

    for (blockID, snapshot) in measured {
      if currentWidth > 1, abs(snapshot.containerWidth - currentWidth) > 1.0 {
        continue
      }
      guard let index = blockIndexByID[blockID], index < blocks.count else { continue }
      snapshotsByBlockID[blockID] = snapshot
      inFlightSingleBlockIDs.remove(blockID)
      updatedIndexSet.insert(index)
      scheduleInlineImageLoadIfNeeded(for: blocks[index], snapshot: snapshot)

      let delta = layout.heightIndex.setHeight(snapshot.totalHeight, at: index)
      if abs(delta) > 0.25 {
        anyHeightChanged = true
        aboveViewportDelta += FenwickHeightIndex.anchorOffsetDelta(
          updatedIndex: index,
          heightDelta: delta,
          firstVisibleIndex: firstVisibleIndex
        )
      }
    }

    guard !updatedIndexSet.isEmpty else { return }

    CATransaction.begin()
    CATransaction.setDisableActions(true)

    if anyHeightChanged {
      layout.invalidateLayout()
    }

    var didAdjustOffset = false
    if let preserveAnchor, let anchorIndex = blockIndexByID[preserveAnchor.blockID] {
      let y = layout.contentTopPadding + layout.heightIndex.offset(for: anchorIndex) + preserveAnchor.offsetWithinBlock - collectionView.adjustedContentInset.top
      collectionView.contentOffset = CGPoint(x: 0, y: clampOffsetY(y))
      didAdjustOffset = true
    } else if anchorToBottom || (isPinnedToBottom && !isUserDragging) {
      scrollToBottomImmediate()
      didAdjustOffset = true
    } else if abs(aboveViewportDelta) > 0.25 {
      let currentY = collectionView.contentOffset.y
      let targetY = isUserDragging
        ? (currentY + aboveViewportDelta)
        : clampOffsetY(currentY + aboveViewportDelta)
      collectionView.contentOffset = CGPoint(x: 0, y: targetY)
      didAdjustOffset = true
    }

    if anyHeightChanged || didAdjustOffset {
      collectionView.layoutIfNeeded()
    }

    // Reconfigure every visible cell that was updated or is missing its current snapshot,
    // and force subview/canvas geometry to match the updated cell bounds immediately.
    for indexPath in collectionView.indexPathsForVisibleItems {
      let idx = indexPath.item
      guard idx >= 0, idx < blocks.count,
        let cell = collectionView.cellForItem(at: indexPath)
      else { continue }
      let block = blocks[idx]
      if let snapshot = snapshotsByBlockID[block.id] {
        let cellState = cell as? TranscriptBlockCellState
        if updatedIndexSet.contains(idx) || cellState?.configuredLayoutKey != snapshot.key {
          reconfigureCell(cell, with: block, snapshot: snapshot)
        }
        cellState?.ensureLayoutMatchesBounds()
      } else if !inFlightSingleBlockIDs.contains(block.id) {
        requestSingleBlockLayout(at: idx, block: block)
      }
    }
    CATransaction.commit()
  }

  private func reconfigureCell(
    _ cell: UICollectionViewCell,
    with block: TranscriptBlock,
    snapshot: BlockLayoutSnapshot
  ) {
    let blockID = block.id
    let messageID = block.messageID
    (cell as? TranscriptBlockCellState)?.configuredLayoutKey = snapshot.key
    switch (cell, snapshot.payload) {
    case (let proseCell as ProseBlockCell, .prose(let data)):
      proseCell.configure(
        data: data,
        theme: theme,
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let calloutCell as CalloutBlockCell, .callout(let data)):
      calloutCell.configure(
        data: data,
        theme: theme,
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let detailsCell as DetailsBlockCell, .details(let data)):
      detailsCell.configure(
        data: data,
        theme: theme,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        },
        onOpenURL: interaction.onOpenURL,
        onSelectFootnote: { [weak self] _ in
          self?.scrollToFootnotes(inMessageID: messageID)
        }
      )
    case (let footnotesCell as FootnotesBlockCell, .footnotes(let data)):
      footnotesCell.configure(data: data, theme: theme, onOpenURL: interaction.onOpenURL)
    case (let bubbleCell as UserBubbleBlockCell, .userBubble(let data)):
      let inputMsg = inputMessageByID[messageID]
      bubbleCell.configure(
        data: data,
        messageID: messageID,
        canEdit: inputMsg?.canEdit ?? false,
        theme: theme,
        interaction: interaction,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        }
      )
    case (let codeCell as CodeBlockCell, .codeBlock(let data)):
      codeCell.configure(
        data: data,
        theme: theme,
        onCopyCode: interaction.onCopyCode,
        onShareCode: interaction.onShareCode,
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
    case (let tableCell as TableBlockCell, .table(let data)):
      tableCell.configure(
        data: data,
        theme: theme,
        onToggleExpand: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isExpanded.toggle() }
        },
        onCopyTable: interaction.onCopyTable,
        onExpandTable: interaction.onExpandTable
      )
    case (let mathCell as DisplayMathBlockCell, .displayMath(let data)):
      mathCell.configure(data: data, theme: theme, onCopyMath: interaction.onCopyMath)
    case (let imageCell as InlineImageBlockCell, .inlineImage(let data)):
      imageCell.configure(
        data: data,
        theme: theme,
        interaction: interaction,
        onRetry: { [weak self] in
          self?.retryInlineImage(for: blockID)
        }
      )
    case (let attachmentCell as AttachmentStripBlockCell, .attachmentStrip(let data)):
      attachmentCell.configure(
        data: data,
        messageID: messageID,
        theme: theme,
        interaction: interaction
      )
    case (let mermaidCell as MermaidDiagramBlockCell, .mermaidDiagram(let data)):
      mermaidCell.configure(
        data: data,
        theme: theme,
        onToggleSource: { [weak self] in
          self?.toggleBlockDisplayState(for: blockID) { $0.isShowingSource.toggle() }
        },
        onExpand: interaction.onExpandMermaid,
        onCopyCode: interaction.onCopyCode
      )
    case (let errorCell as ErrorBannerBlockCell, .messageError(let data)):
      errorCell.configure(data: data, theme: theme)
    case (let timelineCell as ActivityTimelineBlockCell, .activityTimeline(let data)):
      let usesWrapper = data.usesSummaryWrapper
      timelineCell.configure(
        data: data,
        theme: theme,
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
    case (let actionsCell as MessageActionsBlockCell, .messageActions(let data)):
      actionsCell.configure(data: data, theme: theme, interaction: interaction)
    case (let cardCell as InteractiveCardBlockCell, .interactiveCard(let data)):
      cardCell.configure(
        data: data,
        cardView: interactiveCardViewBuilder?(data.cardID),
        parentController: self,
        onMeasuredHeight: { [weak self] cardID, measuredHeight in
          self?.handleMeasuredInteractiveCardHeight(cardID: cardID, height: measuredHeight)
        }
      )
    default:
      break
    }
    if let highlightable = cell as? TranscriptSearchHighlightableCell {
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

    let width = max(collectionView.bounds.width, view.bounds.width, 320)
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

    let wasNearBottom = isPinnedToBottom && !isUserDragging
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    UIView.performWithoutAnimation {
      _ = layout.heightIndex.setHeight(snapshot.totalHeight, at: index)
      layout.invalidateLayout()
      collectionView.layoutIfNeeded()
      let indexPath = IndexPath(item: index, section: 0)
      if let cell = collectionView.cellForItem(at: indexPath) {
        reconfigureCell(cell, with: updatedBlock, snapshot: snapshot)
        (cell as? TranscriptBlockCellState)?.ensureLayoutMatchesBounds()
      }
      if wasNearBottom {
        scrollToBottomImmediate()
      }
    }
    CATransaction.commit()
  }

  // MARK: - Scroll Helpers

  private func applySafeAreaAndContentInsetsIfNeeded() {
    let inheritedTop = max(0, view.safeAreaInsets.top - additionalSafeAreaInsets.top)
    let inheritedBottom = max(0, view.safeAreaInsets.bottom - additionalSafeAreaInsets.bottom)
    let targetAdditionalTop = max(0, topSafeAreaInset - inheritedTop)
    let targetAdditionalBottom = max(0, bottomSafeAreaInset - inheritedBottom)

    if abs(additionalSafeAreaInsets.top - targetAdditionalTop) > 0.5
      || abs(additionalSafeAreaInsets.bottom - targetAdditionalBottom) > 0.5
    {
      additionalSafeAreaInsets = UIEdgeInsets(
        top: targetAdditionalTop,
        left: 0,
        bottom: targetAdditionalBottom,
        right: 0
      )
    }

    let targetBottom = max(0, bottomInset)
    if abs(collectionView.contentInset.bottom - targetBottom) > 0.5 {
      var inset = collectionView.contentInset
      inset.bottom = targetBottom
      collectionView.contentInset = inset
      var scrollInsets = collectionView.verticalScrollIndicatorInsets
      scrollInsets.bottom = targetBottom
      collectionView.verticalScrollIndicatorInsets = scrollInsets
    }
  }

  private func bottomScrollOffsetY() -> CGFloat {
    let contentHeight = layout.collectionViewContentSize.height
    let visibleHeight = collectionView.bounds.height
    let insets = collectionView.adjustedContentInset
    return max(-insets.top, contentHeight + insets.bottom - visibleHeight)
  }

  private func clampOffsetY(_ y: CGFloat) -> CGFloat {
    let minY = -collectionView.adjustedContentInset.top
    let maxY = bottomScrollOffsetY()
    return min(max(y, minY), maxY)
  }

  private func scrollToBottomImmediate() {
    let targetY = bottomScrollOffsetY()
    collectionView.contentOffset = CGPoint(x: 0, y: targetY)
  }

  private func isCurrentlyNearBottom() -> Bool {
    let distance = bottomScrollOffsetY() - collectionView.contentOffset.y
    return distance <= 32
  }

  private func notifyScrollStateIfNeeded(force: Bool) {
    let nearBottom = isCurrentlyNearBottom()
    if force || nearBottom != lastReportedNearBottom {
      lastReportedNearBottom = nearBottom
      onScrollStateChange?(nearBottom, isUserDragging)
    }
  }

  @objc private func handleContentSizeCategoryChanged() {
    let anchor = captureReadingAnchor()
    relayoutForGeometryOrThemeChange(preserving: anchor)
  }

  @objc private func handleBackgroundTap() {
    NotificationCenter.default.post(name: .byokIOSTranscriptSelectionDidBegin, object: nil)
    onTapBackground?()
  }

  // MARK: - UIGestureRecognizerDelegate

  public func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldReceive touch: UITouch
  ) -> Bool {
    guard gestureRecognizer === backgroundTapGesture else { return true }
    var view = touch.view
    while let current = view {
      if current is UIControl
        || current is UITextView
        || current is WKWebView
        || (current as? CoreTextSelectableCanvasView)?.hasActiveSelection == true
      {
        return false
      }
      if let cardCell = current as? InteractiveCardBlockCell,
        cardCell.isTouchInsideHostedContent(touch)
      {
        return false
      }
      if current === collectionView {
        break
      }
      view = current.superview
    }
    return true
  }

  public func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool {
    guard gestureRecognizer === backgroundTapGesture else { return false }
    return otherGestureRecognizer is UITapGestureRecognizer
  }
}
#endif
