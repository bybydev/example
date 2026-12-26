import CoreGraphics
import Foundation

/// Live diagnostics exposed in `#if DEBUG` Developer Tools for Instruments benchmarking.
public struct LayoutEngineStatistics: Hashable, Sendable {
  public let cacheEntryCount: Int
  public let cacheCapacity: Int
  public let cacheHits: UInt64
  public let cacheMisses: UInt64
  public let lastBatchDurationMilliseconds: Double
  public let lastBatchBlockCount: Int

  public var hitRate: Double {
    let total = cacheHits + cacheMisses
    guard total > 0 else { return 0 }
    return Double(cacheHits) / Double(total)
  }

  public init(
    cacheEntryCount: Int,
    cacheCapacity: Int,
    cacheHits: UInt64,
    cacheMisses: UInt64,
    lastBatchDurationMilliseconds: Double,
    lastBatchBlockCount: Int
  ) {
    self.cacheEntryCount = cacheEntryCount
    self.cacheCapacity = cacheCapacity
    self.cacheHits = cacheHits
    self.cacheMisses = cacheMisses
    self.lastBatchDurationMilliseconds = lastBatchDurationMilliseconds
    self.lastBatchBlockCount = lastBatchBlockCount
  }
}

/// Background Swift concurrency actor owning off-main block measurement, bounded LRU layout
/// caching, optional syntax highlighting via `HighlightProvider`, and parallel viewport-first
/// batching shared across retained conversations.
public actor TranscriptLayoutEngine {
  private struct CacheEntry {
    let snapshot: BlockLayoutSnapshot
    var lastAccessTick: UInt64
  }

  private let maxEntries: Int
  private let mathProvider: any MathRendererProvider
  private let highlightProvider: (any HighlightProvider)?
  private let diagramProvider: (any DiagramProvider)?
  private let imageProvider: (any ImageRendererProvider)?
  private var cache: [LayoutKey: CacheEntry] = [:]
  private var tick: UInt64 = 0
  private var hits: UInt64 = 0
  private var misses: UInt64 = 0
  private var lastBatchDurationMs: Double = 0
  private var lastBatchBlockCount: Int = 0

  public init(
    maxEntries: Int = 2_400,
    mathProvider: any MathRendererProvider = SwaTexMathRendererProvider(),
    highlightProvider: (any HighlightProvider)? = nil,
    diagramProvider: (any DiagramProvider)? = nil,
    imageProvider: (any ImageRendererProvider)? = nil
  ) {
    self.maxEntries = max(64, maxEntries)
    self.mathProvider = mathProvider
    self.highlightProvider = highlightProvider
    self.diagramProvider = diagramProvider
    self.imageProvider = imageProvider
  }

  /// Fast O(1) synchronous height heuristic used for Tier 3 off-screen blocks before
  /// they enter the viewport or prefetch window.
  public nonisolated static func estimatedHeight(
    for block: TranscriptBlock,
    containerWidth: CGFloat,
    theme: TranscriptTheme,
    displayState: BlockDisplayState = .default
  ) -> CGFloat {
    let contentWidth = max(containerWidth - 32, 120)
    let charsPerLine = max(Double(contentWidth) / Double(max(theme.baseFontSize * 0.54, 6)), 18)
    let lineHeight = theme.baseFontSize * 1.42
    let bottomSpacing: CGFloat = block.isMessageEnd ? 18 : 13

    switch block.kind {
    case .userBubble(let text):
      let preview = CoreTextLayouter.userBubblePreview(for: text, isExpanded: displayState.isExpanded)
      let bubbleCharsPerLine = max(charsPerLine * 0.72, 14)
      let explicitBreaks = preview.displayedText.reduce(into: 0) { count, ch in
        if ch == "\n" { count += 1 }
      }
      let lines = max(1, Int(ceil(Double(preview.displayedText.count) / bubbleCharsPerLine)) + explicitBreaks)
      let toggleExtra: CGFloat = preview.isLong ? 24 : 0
      return CGFloat(lines) * lineHeight + 28 + toggleExtra + bottomSpacing

    case .activityTimeline(let payload):
      let timelineBottom: CGFloat = block.isMessageEnd ? 14 : 8
      if !payload.usesSummaryWrapper {
        let singleExpanded = displayState.isExpanded
          || (payload.steps.first.map { displayState.expandedStepIDs.contains($0.id) } ?? false)
        return (singleExpanded ? 110 : 32) + timelineBottom
      }
      if !displayState.isExpanded {
        return 32 + timelineBottom
      }
      let expandedChildren = displayState.expandedStepIDs.count
      let visibleRowCount =
        (!displayState.isShowingAllTimelineSteps && payload.steps.count > CoreTextLayouter.timelineFoldThreshold)
        ? CoreTextLayouter.timelineDisplayItems(for: payload, displayState: displayState).count
        : payload.steps.count
      let stepStride = CoreTextLayouter.timelineStepHeight + 2
      return 34 + CGFloat(visibleRowCount) * stepStride + CGFloat(expandedChildren) * 90 + timelineBottom

    case .prose(let payload):
      let elementOverhead = CGFloat(max(payload.elements.count - 1, 0)) * 9
      let lines = max(1, Int(ceil(Double(max(payload.plainTextLength, 1)) / charsPerLine)))
      return CGFloat(lines) * lineHeight + elementOverhead + 12 + bottomSpacing

    case .callout(_, let body):
      let lines = max(1, Int(ceil(Double(max(body.plainTextLength, 1)) / max(charsPerLine - 4, 14))))
      return 28 + CGFloat(lines) * lineHeight + 24 + bottomSpacing

    case .details(_, let body, let isClosed):
      let expanded = displayState.isExpanded || !isClosed
      if !expanded {
        return 44 + bottomSpacing
      }
      let lines = max(1, Int(ceil(Double(max(body.plainTextLength, 1)) / max(charsPerLine - 4, 14))))
      return 44 + 20 + CGFloat(lines) * lineHeight + bottomSpacing

    case .footnotes(let items):
      return 24 + CGFloat(max(items.count, 1)) * (lineHeight * 1.1) + bottomSpacing

    case .codeBlock(let language, let code):
      if displayState.isShowingPreview,
        let artifactKind = ArtifactPreviewSupport.kind(for: language, content: code)
      {
        return 34 + ArtifactPreviewSupport.inlineHeight(for: artifactKind) + 4 + bottomSpacing
      }
      let rawLineCount = max(1, code.split(separator: "\n", omittingEmptySubsequences: false).count)
      let isCollapsible = rawLineCount > CoreTextLayouter.codeCollapseThresholdLines
      let visibleLines = (isCollapsible && !displayState.isExpanded)
        ? CoreTextLayouter.codeCollapsedVisibleLines
        : rawLineCount
      let codeLineHeight = max(11.5, theme.baseFontSize * 0.87) * 1.48
      let footerHeight: CGFloat = isCollapsible ? 30 : 0
      return 34 + 24 + CGFloat(visibleLines) * codeLineHeight + footerHeight + bottomSpacing

    case .mermaidDiagram(let source):
      if displayState.isShowingSource || block.isStreamingTail {
        let lines = max(2, source.split(separator: "\n", omittingEmptySubsequences: false).count)
        return 34 + 24 + CGFloat(lines) * (theme.baseFontSize * 1.3) + bottomSpacing
      }
      return 34 + 240 + bottomSpacing

    case .table(let payload):
      let isCollapsible = payload.rows.count > TableLayouter.collapseRowThreshold
      let visibleBodyRows = (isCollapsible && !displayState.isExpanded)
        ? TableLayouter.collapseRowThreshold
        : payload.rows.count
      let rowCount = 1 + visibleBodyRows
      let footerExtra: CGFloat = isCollapsible ? TableLayouter.footerBarHeight : 0
      return TableLayouter.headerBarHeight + CGFloat(rowCount) * 38 + footerExtra + 14 + bottomSpacing

    case .displayMath(let latex):
      let extraLines = latex.components(separatedBy: "\\\\").count
      return CGFloat(max(1, extraLines)) * 42 + 26 + bottomSpacing

    case .inlineImage:
      return 186 + bottomSpacing

    case .attachmentStrip:
      return CoreTextLayouter.attachmentTileHeight + 12 + (block.isMessageEnd ? 14 : 8)

    case .interactiveCard(let card):
      return card.estimatedHeight + 12 + (block.isMessageEnd ? 14 : 8)

    case .messageError(let text):
      let lines = max(1, Int(ceil(Double(text.count) / charsPerLine)))
      return CGFloat(lines) * lineHeight + 10 + bottomSpacing

    case .statusNotice(let notice):
      switch notice.kind {
      case .failed:
        let lines = max(1, Int(ceil(Double(notice.text.count) / charsPerLine)))
        let contextExtra: CGFloat = (notice.context?.isEmpty == false) ? 18 : 0
        return CGFloat(lines) * lineHeight + contextExtra + 10 + bottomSpacing
      case .cancelled, .interrupted, .streamingPlaceholder:
        return 30 + bottomSpacing
      }

    case .messageActions:
      return 34 + (block.isMessageEnd ? 14 : 8)
    }
  }

  public nonisolated static func makeLayoutKey(
    for block: TranscriptBlock,
    containerWidth: CGFloat,
    theme: TranscriptTheme,
    displayState: BlockDisplayState = .default
  ) -> LayoutKey {
    LayoutKey(
      contentHash: block.contentHash,
      kindTag: block.kind.kindTag,
      containerWidth: max(containerWidth, 120),
      fontScalePermille: theme.fontScalePermille,
      themeRevision: theme.revision,
      expandedStateHash: displayState.stateHash
    )
  }

  public func cachedSnapshot(for key: LayoutKey) -> BlockLayoutSnapshot? {
    guard var entry = cache[key] else { return nil }
    tick &+= 1
    entry.lastAccessTick = tick
    cache[key] = entry
    hits &+= 1
    return entry.snapshot
  }

  /// Measures a single block (returning immediately on cache hit).
  public func layoutBlock(
    _ block: TranscriptBlock,
    containerWidth: CGFloat,
    theme: TranscriptTheme,
    displayState: BlockDisplayState = .default,
    deferRemoteImages: Bool = false
  ) async -> BlockLayoutSnapshot {
    let key = Self.makeLayoutKey(
      for: block,
      containerWidth: containerWidth,
      theme: theme,
      displayState: displayState
    )
    if let existing = cachedSnapshot(for: key) {
      return existing
    }
    let tokens = await Self.resolveHighlightTokens(
      for: block,
      displayState: displayState,
      theme: theme,
      highlighter: highlightProvider
    )
    let diagram = await Self.resolveRenderedDiagram(
      for: block,
      displayState: displayState,
      theme: theme,
      diagramProvider: diagramProvider
    )
    let inlineImageResult = await Self.resolveInlineImage(
      for: block,
      imageProvider: imageProvider,
      deferRemoteImages: deferRemoteImages
    )
    let attachmentThumbs = await Self.resolveAttachmentThumbnails(
      for: block,
      imageProvider: imageProvider
    )
    misses &+= 1
    let snapshot = CoreTextLayouter.layout(
      block: block,
      containerWidth: containerWidth,
      theme: theme,
      mathProvider: mathProvider,
      displayState: displayState,
      highlightTokens: tokens,
      renderedDiagram: diagram,
      renderedInlineImage: inlineImageResult.asset,
      inlineImageAspectRatio: inlineImageResult.cachedAspectRatio,
      inlineImageDidFail: inlineImageResult.didFail,
      attachmentThumbnails: attachmentThumbs
    )
    if !Task.isCancelled && Self.shouldCacheSnapshot(snapshot, for: block) {
      store(snapshot, for: key)
    }
    return snapshot
  }

  /// Measures a contiguous slice of blocks using a bounded parallel task pool
  /// (`min(4, activeProcessorCount)`), skipping blocks already present in cache.
  public func layoutRange(
    _ blocks: [TranscriptBlock],
    range: Range<Int>,
    containerWidth: CGFloat,
    theme: TranscriptTheme,
    displayStates: [TranscriptBlock.ID: BlockDisplayState] = [:],
    deferRemoteImages: Bool = false
  ) async -> [TranscriptBlock.ID: BlockLayoutSnapshot] {
    guard !blocks.isEmpty else { return [:] }
    let lower = max(0, range.lowerBound)
    let upper = min(blocks.count, range.upperBound)
    guard lower < upper else { return [:] }

    let startTime = ContinuousClock.now
    var results: [TranscriptBlock.ID: BlockLayoutSnapshot] = [:]
    results.reserveCapacity(upper - lower)

    var uncached: [(TranscriptBlock, BlockDisplayState, LayoutKey)] = []
    for index in lower..<upper {
      let block = blocks[index]
      let state = displayStates[block.id] ?? .default
      let key = Self.makeLayoutKey(
        for: block,
        containerWidth: containerWidth,
        theme: theme,
        displayState: state
      )
      if let hit = cachedSnapshot(for: key) {
        results[block.id] = hit
      } else {
        uncached.append((block, state, key))
      }
    }

    if !uncached.isEmpty {
      let maxWorkers = max(1, min(4, ProcessInfo.processInfo.activeProcessorCount))
      let provider = mathProvider
      let highlighter = highlightProvider
      let diagrams = diagramProvider
      let images = imageProvider
      let width = containerWidth

      let computed: [(TranscriptBlock, LayoutKey, BlockLayoutSnapshot)] = await withTaskGroup(
        of: (TranscriptBlock, LayoutKey, BlockLayoutSnapshot)?.self
      ) { group in
        var nextIndex = 0
        var collected: [(TranscriptBlock, LayoutKey, BlockLayoutSnapshot)] = []
        collected.reserveCapacity(uncached.count)

        func enqueueNext() {
          guard nextIndex < uncached.count, !Task.isCancelled else { return }
          let (block, state, key) = uncached[nextIndex]
          nextIndex += 1
          group.addTask {
            guard !Task.isCancelled else { return nil }
            let tokens = await Self.resolveHighlightTokens(
              for: block,
              displayState: state,
              theme: theme,
              highlighter: highlighter
            )
            let diagram = await Self.resolveRenderedDiagram(
              for: block,
              displayState: state,
              theme: theme,
              diagramProvider: diagrams
            )
            let inlineImageResult = await Self.resolveInlineImage(
              for: block,
              imageProvider: images,
              deferRemoteImages: deferRemoteImages
            )
            let attachmentThumbs = await Self.resolveAttachmentThumbnails(
              for: block,
              imageProvider: images
            )
            guard !Task.isCancelled else { return nil }
            let snapshot = CoreTextLayouter.layout(
              block: block,
              containerWidth: width,
              theme: theme,
              mathProvider: provider,
              displayState: state,
              highlightTokens: tokens,
              renderedDiagram: diagram,
              renderedInlineImage: inlineImageResult.asset,
              inlineImageAspectRatio: inlineImageResult.cachedAspectRatio,
              inlineImageDidFail: inlineImageResult.didFail,
              attachmentThumbnails: attachmentThumbs
            )
            return (block, key, snapshot)
          }
        }

        for _ in 0..<min(maxWorkers, uncached.count) {
          enqueueNext()
        }

        for await item in group {
          if let item {
            collected.append(item)
          }
          enqueueNext()
        }
        return collected
      }

      for (block, key, snapshot) in computed {
        misses &+= 1
        if Self.shouldCacheSnapshot(snapshot, for: block) {
          store(snapshot, for: key)
        }
        results[block.id] = snapshot
      }
    }

    let elapsed = startTime.duration(to: .now)
    let ms =
      Double(elapsed.components.seconds) * 1000.0
      + Double(elapsed.components.attoseconds) / 1e15
    lastBatchDurationMs = ms
    lastBatchBlockCount = results.count
    return results
  }

  public func statistics() -> LayoutEngineStatistics {
    LayoutEngineStatistics(
      cacheEntryCount: cache.count,
      cacheCapacity: maxEntries,
      cacheHits: hits,
      cacheMisses: misses,
      lastBatchDurationMilliseconds: lastBatchDurationMs,
      lastBatchBlockCount: lastBatchBlockCount
    )
  }

  public func clearCache() {
    cache.removeAll(keepingCapacity: false)
    hits = 0
    misses = 0
    lastBatchDurationMs = 0
    lastBatchBlockCount = 0
  }

  private nonisolated static func resolveRenderedDiagram(
    for block: TranscriptBlock,
    displayState: BlockDisplayState,
    theme: TranscriptTheme,
    diagramProvider: (any DiagramProvider)?
  ) async -> RenderedDiagramImage? {
    guard case .mermaidDiagram(let source) = block.kind,
      !block.isStreamingTail,
      !displayState.isShowingSource,
      let diagramProvider
    else { return nil }
    return await diagramProvider.renderMermaid(source: source, theme: theme, scale: 2.0)
  }

  private nonisolated static func shouldCacheSnapshot(
    _ snapshot: BlockLayoutSnapshot,
    for block: TranscriptBlock
  ) -> Bool {
    if block.isStreamingTail { return false }
    if case .inlineImage(let data) = snapshot.payload {
      return data.renderedImage != nil
    }
    return true
  }

  private nonisolated static func isRemoteImageURL(_ urlString: String) -> Bool {
    let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.range(of: "http://", options: [.anchored, .caseInsensitive]) != nil
      || trimmed.range(of: "https://", options: [.anchored, .caseInsensitive]) != nil
  }

  private nonisolated static func resolveInlineImage(
    for block: TranscriptBlock,
    imageProvider: (any ImageRendererProvider)?,
    deferRemoteImages: Bool
  ) async -> (asset: RenderedImageAsset?, cachedAspectRatio: CGFloat?, didFail: Bool) {
    guard case .inlineImage(let payload) = block.kind else {
      return (nil, nil, false)
    }
    guard let imageProvider else {
      return (nil, nil, false)
    }
    if block.isStreamingTail {
      let cached = await imageProvider.cachedAspectRatio(for: payload.urlString)
      return (nil, cached, false)
    }
    if deferRemoteImages && isRemoteImageURL(payload.urlString) {
      if let cachedAsset = await imageProvider.cachedInlineImage(
        urlString: payload.urlString,
        maxPixelSize: 1_080
      ) {
        return (cachedAsset, cachedAsset.aspectRatio, false)
      }
      let cached = await imageProvider.cachedAspectRatio(for: payload.urlString)
      return (nil, cached, false)
    }
    if let loaded = await imageProvider.loadInlineImage(
      urlString: payload.urlString,
      maxPixelSize: 1_080
    ) {
      return (loaded, loaded.aspectRatio, false)
    }
    let cached = await imageProvider.cachedAspectRatio(for: payload.urlString)
    return (nil, cached, !Task.isCancelled)
  }

  private nonisolated static func resolveAttachmentThumbnails(
    for block: TranscriptBlock,
    imageProvider: (any ImageRendererProvider)?
  ) async -> [String: RenderedImageAsset] {
    guard case .attachmentStrip(let payload) = block.kind,
      let imageProvider
    else { return [:] }
    let imageItems = payload.items.filter(\.isImage)
    guard !imageItems.isEmpty else { return [:] }

    var loaded: [String: RenderedImageAsset] = [:]
    loaded.reserveCapacity(imageItems.count)
    for item in imageItems {
      guard !Task.isCancelled else { break }
      if let asset = await imageProvider.loadAttachmentThumbnail(
        attachmentID: item.id,
        maxPixelSize: 320
      ) {
        loaded[item.id] = asset
      }
    }
    return loaded
  }

  private nonisolated static func resolveHighlightTokens(
    for block: TranscriptBlock,
    displayState: BlockDisplayState,
    theme: TranscriptTheme,
    highlighter: (any HighlightProvider)?
  ) async -> [HighlightToken]? {
    guard case .codeBlock(let language, let code) = block.kind else {
      return nil
    }
    if displayState.isShowingPreview,
      ArtifactPreviewSupport.kind(for: language, content: code) != nil
    {
      return nil
    }
    let (slicedCode, _, _) = CoreTextLayouter.displayedCodeSlice(
      code: code,
      isExpanded: displayState.isExpanded
    )
    let displayCode = slicedCode.isEmpty ? " " : slicedCode

    // For active streaming fences, always use the zero-latency lexical tokenizer so
    // live token flushes never wait on JSContext highlighting.
    if block.isStreamingTail {
      return StreamingCodeHighlighter.tokenize(
        code: displayCode,
        language: language,
        theme: theme
      )
    }

    if let highlighter,
      let tokens = await highlighter.highlight(
        code: displayCode,
        language: language,
        theme: theme
      )
    {
      return tokens
    }

    return StreamingCodeHighlighter.tokenize(
      code: displayCode,
      language: language,
      theme: theme
    )
  }

  private func store(_ snapshot: BlockLayoutSnapshot, for key: LayoutKey) {
    tick &+= 1
    cache[key] = CacheEntry(snapshot: snapshot, lastAccessTick: tick)
    if cache.count > maxEntries {
      evictOldestQuarter()
    }
  }

  private func evictOldestQuarter() {
    let targetRemoveCount = max(1, cache.count / 4)
    let oldestKeys = cache
      .sorted { $0.value.lastAccessTick < $1.value.lastAccessTick }
      .prefix(targetRemoveCount)
      .map(\.key)
    for key in oldestKeys {
      cache.removeValue(forKey: key)
    }
  }
}
