import Foundation

/// Flattens `[TranscriptInputMessage]` into a flat virtualized `[TranscriptBlock]` stream
/// with deterministic `contentHash` values and stable `TranscriptBlock.ID`s across streaming updates.
public enum TranscriptFlattener {
  public static func flatten(
    _ messages: [TranscriptInputMessage],
    interactiveCards: [TranscriptInteractiveCardDescriptor] = [],
    maxProseChunkCharacters: Int = BlockMarkdownParser.defaultMaxProseChunkCharacters
  ) -> [TranscriptBlock] {
    var blocks: [TranscriptBlock] = []
    blocks.reserveCapacity(messages.count * 3 + interactiveCards.count)

    for message in messages {
      let messageBlocks = flattenMessage(
        message,
        maxProseChunkCharacters: maxProseChunkCharacters
      )
      blocks.append(contentsOf: messageBlocks)
    }
    blocks.append(contentsOf: flattenInteractiveCards(interactiveCards))
    return blocks
  }

  public static func flattenInteractiveCards(
    _ cards: [TranscriptInteractiveCardDescriptor]
  ) -> [TranscriptBlock] {
    guard !cards.isEmpty else { return [] }
    let lastIndex = cards.count - 1
    return cards.enumerated().map { index, card in
      let isLast = index == lastIndex
      let kind: BlockKind = .interactiveCard(card)
      let hash = computeContentHash(role: .system, kind: kind, isMessageEnd: isLast)
      return TranscriptBlock(
        id: TranscriptBlock.ID(messageID: "__interactive__", localKey: "card-\(card.id)"),
        messageID: "__interactive__",
        role: .system,
        kind: kind,
        contentHash: hash,
        isStreamingTail: false,
        isMessageEnd: isLast
      )
    }
  }

  public static func flattenMessage(
    _ message: TranscriptInputMessage,
    maxProseChunkCharacters: Int = BlockMarkdownParser.defaultMaxProseChunkCharacters
  ) -> [TranscriptBlock] {
    var kinds: [BlockKind] = []

    switch message.role {
    case .user:
      if !message.attachments.isEmpty {
        kinds.append(
          .attachmentStrip(
            AttachmentStripPayload(items: message.attachments, isUserMessage: true)
          )
        )
      }
      let trimmed = message.markdown.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty {
        kinds.append(.userBubble(text: trimmed))
      }

    case .assistant, .system:
      if let timeline = message.activityTimeline, !timeline.isEmpty {
        kinds.append(.activityTimeline(timeline))
      }

      let parsed = BlockMarkdownParser.parseBlocks(
        markdown: message.markdown,
        isStreaming: message.isStreaming,
        maxProseChunkCharacters: maxProseChunkCharacters
      )
      kinds.append(contentsOf: parsed)

      if !message.attachments.isEmpty {
        kinds.append(
          .attachmentStrip(
            AttachmentStripPayload(items: message.attachments, isUserMessage: false)
          )
        )
      }

      if kinds.isEmpty, message.isStreaming {
        if let placeholder = message.streamingPlaceholderLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
          !placeholder.isEmpty
        {
          kinds.append(
            .statusNotice(
              TranscriptStatusBannerPayload(kind: .streamingPlaceholder, text: placeholder)
            )
          )
        } else {
          kinds.append(.prose(ProsePayload(elements: [], plainTextLength: 0)))
        }
      }
    }

    let trimmedError = message.errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedContext = message.errorContext?.trimmingCharacters(in: .whitespacesAndNewlines)
    let normalizedContext = (trimmedContext?.isEmpty == false) ? trimmedContext : nil

    switch message.status {
    case .failed:
      let text = (trimmedError?.isEmpty == false) ? trimmedError! : "Something went wrong. Try again."
      kinds.append(
        .statusNotice(
          TranscriptStatusBannerPayload(kind: .failed, text: text, context: normalizedContext)
        )
      )
    case .cancelled:
      kinds.append(
        .statusNotice(
          TranscriptStatusBannerPayload(kind: .cancelled, text: "Stopped")
        )
      )
    case .interrupted:
      let text = (trimmedError?.isEmpty == false) ? trimmedError! : "Response interrupted"
      kinds.append(
        .statusNotice(
          TranscriptStatusBannerPayload(kind: .interrupted, text: text)
        )
      )
    case .complete, .streaming:
      if let trimmedError, !trimmedError.isEmpty {
        kinds.append(.messageError(text: trimmedError))
      }
    }

    let shouldEmitActions =
      !message.isStreaming
      && (message.showActions
        || (message.role == .assistant
          && (message.canRegenerate
            || !message.sources.isEmpty
            || message.modelLabel != nil
            || message.usageLabel != nil)))
    if shouldEmitActions {
      let mergedSources: [TranscriptCitationSource] =
        message.role == .assistant
        ? mergeSources(structured: message.sources, extractedFrom: kinds)
        : message.sources
      kinds.append(
        .messageActions(
          TranscriptMessageActionPayload(
            messageID: message.id,
            role: message.role,
            copyableMarkdown: message.markdown,
            copyableReasoning: message.copyableReasoning,
            isFailed: message.status == .failed,
            showRetry: message.showRetry,
            canRegenerate: message.canRegenerate,
            canEdit: message.canEdit,
            canSaveToLibrary: message.canSaveToLibrary,
            canSaveImages: message.canSaveImages,
            attachmentCount: message.attachmentCount,
            canExportMarkdown: message.canExportMarkdown,
            sources: mergedSources,
            modelLabel: message.modelLabel,
            usageLabel: message.usageLabel,
            timestampLabel: message.timestampLabel
          )
        )
      )
    }

    guard !kinds.isEmpty else { return [] }

    var result: [TranscriptBlock] = []
    result.reserveCapacity(kinds.count)

    let lastIndex = kinds.count - 1
    for (index, kind) in kinds.enumerated() {
      let localKey: String
      switch kind {
      case .activityTimeline:
        localKey = "timeline"
      case .messageError:
        localKey = "error"
      case .statusNotice:
        localKey = "status"
      case .footnotes:
        localKey = "footnotes"
      case .attachmentStrip:
        localKey = "attachments"
      case .messageActions:
        localKey = "actions"
      default:
        localKey = "\(kind.keyPrefix)-\(index)"
      }
      let isLast = index == lastIndex
      let isStreamingTail = message.isStreaming && isLast
      let hash = computeContentHash(
        role: message.role,
        kind: kind,
        isMessageEnd: isLast,
        isStreamingTail: isStreamingTail
      )

      result.append(
        TranscriptBlock(
          id: TranscriptBlock.ID(messageID: message.id, localKey: localKey),
          messageID: message.id,
          role: message.role,
          kind: kind,
          contentHash: hash,
          isStreamingTail: isStreamingTail,
          isMessageEnd: isLast
        )
      )
    }

    return result
  }

  /// Deterministic FNV-1a content hash of a block's visual payload.
  public static func computeContentHash(
    role: TranscriptRole,
    kind: BlockKind,
    isMessageEnd: Bool,
    isStreamingTail: Bool = false
  ) -> UInt64 {
    var hasher = ContentHasher()
    hasher.combine(role.rawValue)
    hasher.combine(kind.kindTag)
    hasher.combine(isMessageEnd)
    switch kind {
    case .inlineImage, .mermaidDiagram, .codeBlock:
      hasher.combine(isStreamingTail)
    default:
      break
    }

    switch kind {
    case .userBubble(let text):
      hasher.combine(text)

    case .activityTimeline(let timeline):
      hasher.combine(timeline.isStreaming)
      hasher.combine(timeline.persistedDurationSeconds ?? -1)
      hasher.combine(timeline.steps.count)
      for step in timeline.steps {
        hasher.combine(step.id)
        switch step {
        case .reasoning(_, let text, let isFinal):
          hasher.combine(UInt8(1))
          hasher.combine(text)
          hasher.combine(isFinal)
        case .narration(_, let text):
          hasher.combine(UInt8(2))
          hasher.combine(text)
        case .toolCall(_, let name, let args, let res, let isError, let note):
          hasher.combine(UInt8(3))
          hasher.combine(name)
          hasher.combine(args)
          hasher.combine(res ?? "")
          hasher.combine(isError)
          hasher.combine(note)
        case .activeToolCall(_, let name, let args, let waiting):
          hasher.combine(UInt8(4))
          hasher.combine(name)
          hasher.combine(args)
          hasher.combine(waiting)
        case .webSearch(_, let label, let status, let results):
          hasher.combine(UInt8(5))
          hasher.combine(label)
          hasher.combine(status.rawValue)
          hasher.combine(results.count)
          for res in results {
            hasher.combine(res.url)
            hasher.combine(res.title ?? "")
          }
        }
      }

    case .prose(let payload):
      hashProsePayload(payload, into: &hasher)

    case .callout(let calloutKind, let body):
      hasher.combine(calloutKind.rawValue)
      hashProsePayload(body, into: &hasher)

    case .details(let summary, let body, let isClosed):
      hasher.combine(summary)
      hasher.combine(isClosed)
      hashProsePayload(body, into: &hasher)

    case .footnotes(let items):
      hasher.combine(items.count)
      for item in items {
        hasher.combine(item.identifier)
        hasher.combine(item.displayIndex)
        hashInlineRuns(item.runs, into: &hasher)
      }

    case .codeBlock(let language, let code):
      hasher.combine(language ?? "")
      hasher.combine(code)

    case .mermaidDiagram(let source):
      hasher.combine(source)

    case .table(let payload):
      hasher.combine(payload.alignments.count)
      for alignment in payload.alignments {
        hasher.combine(alignment.rawValue)
      }
      hasher.combine(payload.headers.count)
      for cell in payload.headers {
        hashInlineRuns(cell, into: &hasher)
      }
      hasher.combine(payload.rows.count)
      for row in payload.rows {
        hasher.combine(row.count)
        for cell in row {
          hashInlineRuns(cell, into: &hasher)
        }
      }

    case .displayMath(let latex):
      hasher.combine(latex)

    case .inlineImage(let img):
      hasher.combine(img.urlString)
      hasher.combine(img.altText ?? "")

    case .attachmentStrip(let strip):
      hasher.combine(strip.isUserMessage)
      hasher.combine(strip.items.count)
      for item in strip.items {
        hasher.combine(item.id)
        hasher.combine(item.filename)
        hasher.combine(item.mimeType)
        hasher.combine(item.byteCount)
        hasher.combine(item.isImage)
      }

    case .interactiveCard(let card):
      hasher.combine(card.id)
      hasher.combine(Int((card.estimatedHeight * 2).rounded()))
      hasher.combine(card.revision)

    case .messageError(let text):
      hasher.combine(text)

    case .statusNotice(let notice):
      hasher.combine(notice.kind.rawValue)
      hasher.combine(notice.text)
      hasher.combine(notice.context ?? "")

    case .messageActions(let actions):
      hasher.combine(actions.messageID)
      hasher.combine(actions.role.rawValue)
      hasher.combine(actions.isFailed)
      hasher.combine(actions.showRetry)
      hasher.combine(actions.canRegenerate)
      hasher.combine(actions.canEdit)
      hasher.combine(actions.copyableReasoning ?? "")
      hasher.combine(actions.canSaveToLibrary)
      hasher.combine(actions.canSaveImages)
      hasher.combine(actions.attachmentCount)
      hasher.combine(actions.canExportMarkdown)
      hasher.combine(actions.canShowInfo)
      hasher.combine(actions.modelLabel ?? "")
      hasher.combine(actions.usageLabel ?? "")
      hasher.combine(actions.timestampLabel ?? "")
      hasher.combine(actions.sources.count)
      for src in actions.sources {
        hasher.combine(src.index)
        hasher.combine(src.url)
        hasher.combine(src.isProviderCitation)
      }
    }

    return hasher.finalize()
  }

  /// Merges structured provider citations with unique `http`/`https` links extracted from
  /// parsed assistant Markdown blocks so the bottom Sources pill matches production parity
  /// without re-parsing Markdown on the main thread.
  private static func mergeSources(
    structured: [TranscriptCitationSource],
    extractedFrom kinds: [BlockKind],
    extractedLimit: Int = 50
  ) -> [TranscriptCitationSource] {
    var indexByKey: [String: Int] = [:]
    var merged: [TranscriptCitationSource] = []
    merged.reserveCapacity(structured.count + 4)

    for src in structured {
      let key = normalizedSourceURLKey(src.url)
      if indexByKey[key] == nil {
        indexByKey[key] = merged.count
        merged.append(src)
      }
    }

    var extractedCount = 0

    func appendOrUpgradeExtracted(rawURL: String, rawTitle: String?) {
      guard isWebURL(rawURL) else { return }
      let key = normalizedSourceURLKey(rawURL)
      let cleanTitle = cleanedExtractedSourceTitle(rawTitle)

      if let existingIndex = indexByKey[key] {
        let existing = merged[existingIndex]
        if existing.title == nil, let cleanTitle {
          merged[existingIndex] = TranscriptCitationSource(
            id: existing.id,
            index: existing.index,
            url: existing.url,
            title: cleanTitle,
            domain: existing.domain,
            snippet: existing.snippet,
            isProviderCitation: existing.isProviderCitation
          )
        }
        return
      }

      guard extractedCount < extractedLimit else { return }
      extractedCount += 1
      let nextIndex = merged.count + 1
      indexByKey[key] = merged.count
      merged.append(
        TranscriptCitationSource(
          index: nextIndex,
          url: rawURL,
          title: cleanTitle,
          isProviderCitation: false
        )
      )
    }

    func collectBareURLs(in text: String) {
      guard extractedCount < extractedLimit,
        text.contains("://"),
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
      else { return }
      let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
      for match in detector.matches(in: text, range: fullRange) {
        guard let url = match.url else { continue }
        appendOrUpgradeExtracted(rawURL: url.absoluteString, rawTitle: nil)
        if extractedCount >= extractedLimit { break }
      }
    }

    func collectRuns(_ runs: [InlineRun]) {
      for run in runs {
        switch run {
        case .text(let label, _, let linkURL):
          if let linkURL {
            appendOrUpgradeExtracted(rawURL: linkURL, rawTitle: label)
          } else {
            collectBareURLs(in: label)
          }
        case .inlineCode(let code, let linkURL):
          if let linkURL {
            appendOrUpgradeExtracted(rawURL: linkURL, rawTitle: code)
          }
        case .inlineCitation(_, let url):
          appendOrUpgradeExtracted(rawURL: url, rawTitle: nil)
        case .inlineMath, .footnoteRef, .lineBreak:
          break
        }
      }
    }

    func collectProse(_ payload: ProsePayload) {
      for element in payload.elements {
        switch element {
        case .heading(_, let runs), .paragraph(let runs), .listItem(_, _, let runs), .blockquote(let runs):
          collectRuns(runs)
        case .thematicBreak:
          break
        }
      }
    }

    for kind in kinds {
      switch kind {
      case .prose(let payload):
        collectProse(payload)
      case .callout(_, let body):
        collectProse(body)
      case .details(_, let body, _):
        collectProse(body)
      case .footnotes(let items):
        for item in items {
          collectRuns(item.runs)
        }
      case .table(let payload):
        for cell in payload.headers { collectRuns(cell) }
        for row in payload.rows {
          for cell in row { collectRuns(cell) }
        }
      default:
        break
      }
    }

    return merged
  }

  private static func cleanedExtractedSourceTitle(_ rawTitle: String?) -> String? {
    guard let rawTitle else { return nil }
    let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    let lower = trimmed.lowercased()
    if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
      return nil
    }
    if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
      return nil
    }
    // Numeric web-search citation markers like "1" are redundant beside the index badge.
    if trimmed.allSatisfy(\.isNumber) {
      return nil
    }
    return trimmed
  }

  private static func isWebURL(_ rawURL: String) -> Bool {
    let lower = rawURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    return lower.hasPrefix("https://") || lower.hasPrefix("http://")
  }

  private static func normalizedSourceURLKey(_ rawURL: String) -> String {
    var trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
    while trimmed.hasSuffix("/") && trimmed.count > 9 {
      trimmed.removeLast()
    }
    return trimmed.lowercased()
  }

  private static func hashProsePayload(_ payload: ProsePayload, into hasher: inout ContentHasher) {
    hasher.combine(payload.elements.count)
    for element in payload.elements {
      hashProseElement(element, into: &hasher)
    }
  }

  private static func hashProseElement(_ element: ProseElement, into hasher: inout ContentHasher) {
    switch element {
    case .heading(let level, let runs):
      hasher.combine(UInt8(1))
      hasher.combine(level)
      hashInlineRuns(runs, into: &hasher)

    case .paragraph(let runs):
      hasher.combine(UInt8(2))
      hashInlineRuns(runs, into: &hasher)

    case .listItem(let marker, let indentLevel, let runs):
      hasher.combine(UInt8(3))
      hasher.combine(marker)
      hasher.combine(indentLevel)
      hashInlineRuns(runs, into: &hasher)

    case .blockquote(let runs):
      hasher.combine(UInt8(4))
      hashInlineRuns(runs, into: &hasher)

    case .thematicBreak:
      hasher.combine(UInt8(5))
    }
  }

  private static func hashInlineRuns(_ runs: [InlineRun], into hasher: inout ContentHasher) {
    hasher.combine(runs.count)
    for run in runs {
      switch run {
      case .text(let string, let style, let linkURL):
        hasher.combine(UInt8(1))
        hasher.combine(string)
        hasher.combine(style.rawValue)
        hasher.combine(linkURL ?? "")
      case .inlineCode(let code, let linkURL):
        hasher.combine(UInt8(2))
        hasher.combine(code)
        hasher.combine(linkURL ?? "")
      case .inlineMath(let latex):
        hasher.combine(UInt8(3))
        hasher.combine(latex)
      case .lineBreak:
        hasher.combine(UInt8(4))
      case .footnoteRef(let identifier, let displayIndex):
        hasher.combine(UInt8(5))
        hasher.combine(identifier)
        hasher.combine(displayIndex)
      case .inlineCitation(let index, let url):
        hasher.combine(UInt8(6))
        hasher.combine(index)
        hasher.combine(url)
      }
    }
  }
}

/// Stateful per-message memoizing flattener keyed by `(messageID, contentVersion)` so
/// streaming token flushes and message appends only re-parse changed messages in O(1)
/// instead of re-parsing the full conversation history.
public struct IncrementalTranscriptFlattener: Sendable {
  private struct CachedEntry: Sendable {
    let contentVersion: UInt64
    let blocks: [TranscriptBlock]
  }

  private let maxProseChunkCharacters: Int
  private var cacheByMessageID: [String: CachedEntry] = [:]

  /// Cache hits from the most recent `flatten(_:)` call (unchanged messages reused).
  public private(set) var lastCacheHits: Int = 0
  /// Cache misses from the most recent `flatten(_:)` call (new or modified messages parsed).
  public private(set) var lastCacheMisses: Int = 0

  public init(
    maxProseChunkCharacters: Int = BlockMarkdownParser.defaultMaxProseChunkCharacters
  ) {
    self.maxProseChunkCharacters = maxProseChunkCharacters
  }

  public mutating func flatten(
    _ messages: [TranscriptInputMessage],
    interactiveCards: [TranscriptInteractiveCardDescriptor] = []
  ) -> [TranscriptBlock] {
    var result: [TranscriptBlock] = []
    result.reserveCapacity(messages.count * 3 + interactiveCards.count)

    var nextCache: [String: CachedEntry] = [:]
    nextCache.reserveCapacity(messages.count)

    var hits = 0
    var misses = 0

    for message in messages {
      if let cached = cacheByMessageID[message.id],
        cached.contentVersion == message.contentVersion
      {
        hits += 1
        nextCache[message.id] = cached
        result.append(contentsOf: cached.blocks)
      } else {
        misses += 1
        let flattened = TranscriptFlattener.flattenMessage(
          message,
          maxProseChunkCharacters: maxProseChunkCharacters
        )
        nextCache[message.id] = CachedEntry(
          contentVersion: message.contentVersion,
          blocks: flattened
        )
        result.append(contentsOf: flattened)
      }
    }

    if !interactiveCards.isEmpty {
      result.append(contentsOf: TranscriptFlattener.flattenInteractiveCards(interactiveCards))
    }

    cacheByMessageID = nextCache
    lastCacheHits = hits
    lastCacheMisses = misses
    return result
  }

  public mutating func reset() {
    cacheByMessageID.removeAll(keepingCapacity: false)
    lastCacheHits = 0
    lastCacheMisses = 0
  }
}
