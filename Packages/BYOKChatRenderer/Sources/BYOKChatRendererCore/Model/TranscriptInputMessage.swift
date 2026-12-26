import Foundation

/// Role of a transcript message passed into the renderer package.
public enum TranscriptRole: String, Hashable, Sendable, Codable {
  case user
  case assistant
  case system
}

/// Web search execution status for activity timeline items.
public enum TranscriptWebSearchStatus: String, Hashable, Sendable, Codable {
  case searching
  case completed
  case failed
}

/// Normalized citation or web-search source item rendered in inline `[1]` pills and sources footers.
public struct TranscriptCitationSource: Identifiable, Hashable, Sendable {
  public let id: String
  public let index: Int
  public let url: String
  public let title: String?
  public let domain: String
  public let snippet: String?
  public let isProviderCitation: Bool

  public init(
    id: String? = nil,
    index: Int,
    url: String,
    title: String? = nil,
    domain: String? = nil,
    snippet: String? = nil,
    isProviderCitation: Bool = false
  ) {
    self.id = id ?? "\(index)-\(url)"
    self.index = index
    self.url = url
    self.title = title
    self.domain = domain ?? Self.extractDomain(from: url)
    self.snippet = snippet
    self.isProviderCitation = isProviderCitation
  }

  public static func extractDomain(from rawURL: String) -> String {
    let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
    if let host = URLComponents(string: trimmed)?.host, !host.isEmpty {
      return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
    return trimmed
  }
}

/// One step inside the locked reasoning & tool-call timeline (`docs/reasoning-timeline-design.md`).
public enum TranscriptActivityStep: Identifiable, Hashable, Sendable {
  case reasoning(id: String, text: String, isFinal: Bool)
  case narration(id: String, text: String)
  case toolCall(
    id: String,
    displayName: String,
    argumentsJSON: String,
    resultJSON: String?,
    isError: Bool,
    roundNote: String
  )
  case activeToolCall(
    id: String,
    displayName: String,
    argumentsJSON: String,
    waitingForApproval: Bool
  )
  case webSearch(
    id: String,
    label: String,
    status: TranscriptWebSearchStatus,
    results: [TranscriptCitationSource]
  )

  public var id: String {
    switch self {
    case .reasoning(let id, _, _): id
    case .narration(let id, _): id
    case .toolCall(let id, _, _, _, _, _): id
    case .activeToolCall(let id, _, _, _): id
    case .webSearch(let id, _, _, _): id
    }
  }

  public var isWarningOrFailure: Bool {
    switch self {
    case .toolCall(_, _, _, _, let isError, _): isError
    case .activeToolCall(_, _, _, let waiting): waiting
    case .webSearch(_, _, let status, _): status == .failed
    case .reasoning, .narration: false
    }
  }
}

/// Complete assistant activity timeline payload adhering strictly to every invariant in
/// `docs/reasoning-timeline-design.md` (collapsed summary, strictly 1-line collapsed sub-items,
/// nested 2pt vertical left guide bars, understated inline orange failure/approval styling,
/// and unified live streaming activity line).
public struct TranscriptActivityTimelinePayload: Hashable, Sendable {
  public let steps: [TranscriptActivityStep]
  public let isStreaming: Bool
  public let persistedDurationSeconds: Int?

  public init(
    steps: [TranscriptActivityStep],
    isStreaming: Bool = false,
    persistedDurationSeconds: Int? = nil
  ) {
    self.steps = steps
    self.isStreaming = isStreaming
    self.persistedDurationSeconds = persistedDurationSeconds
  }

  public var isEmpty: Bool { steps.isEmpty }

  /// Multi-step timelines collapse behind a top-level summary wrapper; single-step timelines
  /// render that single disclosure row directly (matching production iOS & macOS timelines).
  public var usesSummaryWrapper: Bool { steps.count > 1 }

  public var reasoningCount: Int {
    steps.reduce(0) { count, step in
      if case .reasoning = step { return count + 1 }
      return count
    }
  }

  public var toolCallCount: Int {
    steps.reduce(0) { count, step in
      if case .toolCall = step { return count + 1 }
      return count
    }
  }

  public var failedToolCallCount: Int {
    steps.reduce(0) { count, step in
      if case .toolCall(_, _, _, _, true, _) = step { return count + 1 }
      return count
    }
  }

  public var activeToolCalls: [(displayName: String, waitingForApproval: Bool)] {
    steps.compactMap { step in
      if case .activeToolCall(_, let name, _, let waiting) = step {
        return (name, waiting)
      }
      return nil
    }
  }

  public var waitingApprovalCount: Int {
    activeToolCalls.filter(\.waitingForApproval).count
  }

  public var webSearchCount: Int {
    steps.reduce(0) { count, step in
      if case .webSearch = step { return count + 1 }
      return count
    }
  }

  public var failedWebSearchCount: Int {
    steps.reduce(0) { count, step in
      if case .webSearch(_, _, .failed, _) = step { return count + 1 }
      return count
    }
  }

  public var activeWebSearchLabels: [String] {
    steps.compactMap { step in
      if case .webSearch(_, let label, .searching, _) = step {
        return label
      }
      return nil
    }
  }

  public var hasFailures: Bool {
    (failedToolCallCount + failedWebSearchCount) > 0
  }

  public var isOrangeTinted: Bool {
    hasFailures || (isStreaming && waitingApprovalCount > 0)
  }

  public enum SummaryIconKind: Hashable, Sendable {
    case handRaised
    case brain
    case wrench
    case globe
    case activity

    public var sfSymbolName: String {
      switch self {
      case .handRaised: "hand.raised"
      case .brain: "brain"
      case .wrench: "wrench.and.screwdriver"
      case .globe: "globe"
      case .activity: "waveform.path.ecg"
      }
    }

    public var assetName: String {
      switch self {
      case .handRaised: "timeline.approval"
      case .brain: "timeline.reasoning"
      case .wrench: "timeline.tool"
      case .globe: "timeline.search"
      case .activity: "timeline.activity"
      }
    }
  }

  public var primaryIcon: SummaryIconKind {
    if isStreaming && waitingApprovalCount > 0 { return .handRaised }
    return .activity
  }

  /// Exact summary label & optional inline `(N failed)` suffix matching
  /// `docs/reasoning-timeline-design.md` and `ChatAssistantActivityTimeline.summaryParts`.
  public func summaryParts() -> (primary: String, failureNote: String?) {
    if isStreaming {
      if waitingApprovalCount > 0 {
        let active = activeToolCalls
        if active.count == 1, let first = active.first {
          return ("Waiting for approval · \(first.displayName)", nil)
        }
        let noun = waitingApprovalCount == 1 ? "tool" : "tools"
        return ("Waiting for approval · \(waitingApprovalCount) \(noun)", nil)
      }

      let active = activeToolCalls
      if !active.isEmpty {
        if active.count == 1, let first = active.first {
          return ("Running \(first.displayName)…", nil)
        }
        return ("Running \(active.count) tools…", nil)
      }

      if let activeSearch = activeWebSearchLabels.first, !activeSearch.isEmpty {
        return (activeSearch, nil)
      }
    }

    var parts: [String] = []
    if reasoningCount > 0 {
      if isStreaming {
        parts.append("Thinking…")
      } else if let seconds = persistedDurationSeconds, seconds > 0 {
        parts.append("Thought for \(Self.formatDuration(seconds: seconds))")
      } else {
        parts.append("Thought")
      }
    } else if isStreaming {
      parts.append("Working…")
    }

    if webSearchCount > 0 {
      if reasoningCount == 0 && toolCallCount == 0 && webSearchCount == 1 {
        parts.append("Searched the web")
      } else {
        let noun = webSearchCount == 1 ? "web search" : "web searches"
        parts.append("\(webSearchCount) \(noun)")
      }
    }

    if toolCallCount > 0 {
      let noun = toolCallCount == 1 ? "tool call" : "tool calls"
      parts.append("\(toolCallCount) \(noun)")
    }

    let primary = parts.isEmpty ? (isStreaming ? "Working…" : "Activity") : parts.joined(separator: " · ")
    let totalFailed = failedToolCallCount + failedWebSearchCount
    let failureNote = totalFailed > 0 ? "(\(totalFailed) failed)" : nil
    return (primary, failureNote)
  }

  public static func formatDuration(seconds: Int) -> String {
    let clamped = max(1, seconds)
    if clamped < 60 {
      return "\(clamped)s"
    }
    let minutes = clamped / 60
    let rem = clamped % 60
    return rem == 0 ? "\(minutes)m" : "\(minutes)m \(rem)s"
  }
}

/// Lifecycle status of a transcript message used to render status footers
/// (failed left-bar notice, Stopped capsule, Interrupted capsule, or live Thinking… row).
public enum TranscriptMessageStatus: String, Hashable, Sendable, Codable {
  case complete
  case streaming
  case failed
  case cancelled
  case interrupted
}

/// Visual style of a message status notice block (failed error bar, stopped/interrupted
/// capsules, or empty-body streaming indicator).
public enum TranscriptStatusBannerKind: String, Hashable, Sendable, Codable {
  case failed
  case cancelled
  case interrupted
  case streamingPlaceholder
}

/// Payload for a message status / error notice rendered below message content.
public struct TranscriptStatusBannerPayload: Hashable, Sendable {
  public let kind: TranscriptStatusBannerKind
  public let text: String
  public let context: String?

  public init(
    kind: TranscriptStatusBannerKind,
    text: String,
    context: String? = nil
  ) {
    self.kind = kind
    self.text = text
    self.context = context
  }
}

/// Recycled footer action payload for a completed message (Copy, Retry, Share, Sources count, More menu).
public struct TranscriptMessageActionPayload: Hashable, Sendable {
  public let messageID: String
  public let role: TranscriptRole
  public let copyableMarkdown: String
  public let copyableReasoning: String?
  public let isFailed: Bool
  public let showRetry: Bool
  public let canRegenerate: Bool
  public let canEdit: Bool
  public let canSaveToLibrary: Bool
  public let canSaveImages: Bool
  public let attachmentCount: Int
  public let canExportMarkdown: Bool
  public let canShowInfo: Bool
  public let sources: [TranscriptCitationSource]
  public let modelLabel: String?
  public let usageLabel: String?
  public let timestampLabel: String?

  public init(
    messageID: String,
    role: TranscriptRole,
    copyableMarkdown: String,
    copyableReasoning: String? = nil,
    isFailed: Bool = false,
    showRetry: Bool? = nil,
    canRegenerate: Bool = false,
    canEdit: Bool = false,
    canSaveToLibrary: Bool = false,
    canSaveImages: Bool = false,
    attachmentCount: Int = 0,
    canExportMarkdown: Bool = false,
    canShowInfo: Bool = true,
    sources: [TranscriptCitationSource] = [],
    modelLabel: String? = nil,
    usageLabel: String? = nil,
    timestampLabel: String? = nil
  ) {
    self.messageID = messageID
    self.role = role
    self.copyableMarkdown = copyableMarkdown
    self.copyableReasoning = copyableReasoning
    self.isFailed = isFailed
    self.showRetry = showRetry ?? canRegenerate
    self.canRegenerate = canRegenerate
    self.canEdit = canEdit
    self.canSaveToLibrary = canSaveToLibrary
    self.canSaveImages = canSaveImages
    self.attachmentCount = attachmentCount
    self.canExportMarkdown = canExportMarkdown
    self.canShowInfo = canShowInfo
    self.sources = sources
    self.modelLabel = modelLabel
    self.usageLabel = usageLabel
    self.timestampLabel = timestampLabel
  }
}

/// Metadata for a user or assistant message attachment rendered in a native attachment strip.
public struct TranscriptAttachmentItem: Identifiable, Hashable, Sendable {
  public let id: String
  public let filename: String
  public let mimeType: String
  public let byteCount: Int
  public let isImage: Bool

  public init(
    id: String,
    filename: String,
    mimeType: String,
    byteCount: Int,
    isImage: Bool
  ) {
    self.id = id
    self.filename = filename
    self.mimeType = mimeType
    self.byteCount = byteCount
    self.isImage = isImage
  }
}

/// Decoupled input DTO representing one conversation message mapped at the app bridge.
public struct TranscriptInputMessage: Identifiable, Hashable, Sendable {
  public let id: String
  public let role: TranscriptRole
  public let markdown: String
  public let isStreaming: Bool
  public let status: TranscriptMessageStatus
  public let errorMessage: String?
  public let errorContext: String?
  public let activityTimeline: TranscriptActivityTimelinePayload?
  public let sources: [TranscriptCitationSource]
  public let attachments: [TranscriptAttachmentItem]
  public let showActions: Bool
  public let showRetry: Bool
  public let canRegenerate: Bool
  public let canEdit: Bool
  public let copyableReasoning: String?
  public let canSaveToLibrary: Bool
  public let canSaveImages: Bool
  public let attachmentCount: Int
  public let canExportMarkdown: Bool
  public let streamingPlaceholderLabel: String?
  public let modelLabel: String?
  public let usageLabel: String?
  public let timestampLabel: String?
  public let contentVersion: UInt64

  public init(
    id: String,
    role: TranscriptRole,
    markdown: String,
    isStreaming: Bool = false,
    status: TranscriptMessageStatus? = nil,
    errorMessage: String? = nil,
    errorContext: String? = nil,
    activityTimeline: TranscriptActivityTimelinePayload? = nil,
    sources: [TranscriptCitationSource] = [],
    attachments: [TranscriptAttachmentItem] = [],
    showActions: Bool = false,
    showRetry: Bool? = nil,
    canRegenerate: Bool = false,
    canEdit: Bool = false,
    copyableReasoning: String? = nil,
    canSaveToLibrary: Bool = false,
    canSaveImages: Bool = false,
    attachmentCount: Int = 0,
    canExportMarkdown: Bool = false,
    streamingPlaceholderLabel: String? = nil,
    modelLabel: String? = nil,
    usageLabel: String? = nil,
    timestampLabel: String? = nil,
    contentVersion: UInt64? = nil
  ) {
    let resolvedStatus: TranscriptMessageStatus =
      status ?? (isStreaming ? .streaming : (errorMessage != nil ? .failed : .complete))
    let resolvedShowRetry = showRetry ?? canRegenerate
    let resolvedAttachmentCount = max(attachmentCount, attachments.count)

    self.id = id
    self.role = role
    self.markdown = markdown
    self.isStreaming = isStreaming
    self.status = resolvedStatus
    self.errorMessage = errorMessage
    self.errorContext = errorContext
    self.activityTimeline = activityTimeline
    self.sources = sources
    self.attachments = attachments
    self.showActions = showActions
    self.showRetry = resolvedShowRetry
    self.canRegenerate = canRegenerate
    self.canEdit = canEdit
    self.copyableReasoning = copyableReasoning
    self.canSaveToLibrary = canSaveToLibrary
    self.canSaveImages = canSaveImages
    self.attachmentCount = resolvedAttachmentCount
    self.canExportMarkdown = canExportMarkdown
    self.streamingPlaceholderLabel = streamingPlaceholderLabel
    self.modelLabel = modelLabel
    self.usageLabel = usageLabel
    self.timestampLabel = timestampLabel
    if let contentVersion {
      self.contentVersion = contentVersion
    } else {
      var hasher = ContentHasher()
      hasher.combine(id)
      hasher.combine(role.rawValue)
      hasher.combine(markdown)
      hasher.combine(isStreaming)
      hasher.combine(resolvedStatus.rawValue)
      hasher.combine(errorMessage ?? "")
      hasher.combine(errorContext ?? "")
      hasher.combine(showActions)
      hasher.combine(resolvedShowRetry)
      hasher.combine(canRegenerate)
      hasher.combine(canEdit)
      hasher.combine(copyableReasoning ?? "")
      hasher.combine(canSaveToLibrary)
      hasher.combine(canSaveImages)
      hasher.combine(resolvedAttachmentCount)
      hasher.combine(attachments.count)
      for item in attachments {
        hasher.combine(item.id)
        hasher.combine(item.filename)
        hasher.combine(item.mimeType)
        hasher.combine(item.byteCount)
        hasher.combine(item.isImage)
      }
      hasher.combine(canExportMarkdown)
      hasher.combine(streamingPlaceholderLabel ?? "")
      hasher.combine(modelLabel ?? "")
      hasher.combine(usageLabel ?? "")
      hasher.combine(timestampLabel ?? "")
      hasher.combine(sources.count)
      for src in sources {
        hasher.combine(src.index)
        hasher.combine(src.url)
        hasher.combine(src.title ?? "")
      }
      if let timeline = activityTimeline {
        hasher.combine(true)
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
          }
        }
      } else {
        hasher.combine(false)
      }
      self.contentVersion = hasher.finalize()
    }
  }

  public init(
    id: UUID,
    role: TranscriptRole,
    markdown: String,
    isStreaming: Bool = false,
    status: TranscriptMessageStatus? = nil,
    errorMessage: String? = nil,
    errorContext: String? = nil,
    activityTimeline: TranscriptActivityTimelinePayload? = nil,
    sources: [TranscriptCitationSource] = [],
    attachments: [TranscriptAttachmentItem] = [],
    showActions: Bool = false,
    showRetry: Bool? = nil,
    canRegenerate: Bool = false,
    canEdit: Bool = false,
    copyableReasoning: String? = nil,
    canSaveToLibrary: Bool = false,
    canSaveImages: Bool = false,
    attachmentCount: Int = 0,
    canExportMarkdown: Bool = false,
    streamingPlaceholderLabel: String? = nil,
    modelLabel: String? = nil,
    usageLabel: String? = nil,
    timestampLabel: String? = nil,
    contentVersion: UInt64? = nil
  ) {
    self.init(
      id: id.uuidString.lowercased(),
      role: role,
      markdown: markdown,
      isStreaming: isStreaming,
      status: status,
      errorMessage: errorMessage,
      errorContext: errorContext,
      activityTimeline: activityTimeline,
      sources: sources,
      attachments: attachments,
      showActions: showActions,
      showRetry: showRetry,
      canRegenerate: canRegenerate,
      canEdit: canEdit,
      copyableReasoning: copyableReasoning,
      canSaveToLibrary: canSaveToLibrary,
      canSaveImages: canSaveImages,
      attachmentCount: attachmentCount,
      canExportMarkdown: canExportMarkdown,
      streamingPlaceholderLabel: streamingPlaceholderLabel,
      modelLabel: modelLabel,
      usageLabel: usageLabel,
      timestampLabel: timestampLabel,
      contentVersion: contentVersion
    )
  }
}
