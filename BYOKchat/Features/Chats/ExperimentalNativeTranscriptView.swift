import AppFoundation
import BYOKChatRendererCore
import BYOKChatRendererUIKit
import BYOKchatProviderCore
import BeautifulMermaid
import Foundation
import Highlighter
import ImageIO
import Observation
import SwiftUI
import UIKit
import WebKit
import os

/// Off-main syntax-highlighting actor wrapping `HighlighterSwift` with a bounded LRU cache
/// and converting platform `UIColor`/`UIFont` runs into pure `BYOKChatRendererCore` tokens.
private actor IOSHighlighterProvider: HighlightProvider {
  private struct CacheKey: Hashable {
    let code: String
    let language: String?
    let isDark: Bool
  }

  private var highlighter: Highlighter?
  private var configuredTheme: String?
  private var cache: [CacheKey: [HighlightToken]] = [:]
  private var accessTick: [CacheKey: UInt64] = [:]
  private var tick: UInt64 = 0
  private let maxEntries = 192

  func highlight(
    code: String,
    language: String?,
    theme: TranscriptTheme
  ) async -> [HighlightToken]? {
    guard !Task.isCancelled, !code.isEmpty, code.utf16.count <= 48_000 else { return nil }
    let normalizedLang = Self.normalize(language)
    let key = CacheKey(code: code, language: normalizedLang, isDark: theme.isDark)
    if let cached = cache[key] {
      tick &+= 1
      accessTick[key] = tick
      return cached
    }

    if highlighter == nil {
      highlighter = Highlighter()
    }
    guard let highlighter else { return nil }

    let themeName = theme.isDark ? "github-dark" : "github"
    if configuredTheme != themeName {
      _ = highlighter.setTheme(themeName, withFont: "Menlo-Regular", ofSize: 13)
      configuredTheme = themeName
    }

    guard !Task.isCancelled,
      let attributed = highlighter.highlight(code, as: normalizedLang)
    else { return nil }

    var tokens: [HighlightToken] = []
    let fullRange = NSRange(location: 0, length: attributed.length)
    attributed.enumerateAttributes(in: fullRange, options: []) { attrs, range, _ in
      guard range.length > 0 else { return }
      var style: InlineTextStyle = []
      if let font = attrs[.font] as? UIFont {
        let traits = font.fontDescriptor.symbolicTraits
        if traits.contains(.traitBold) { style.insert(.bold) }
        if traits.contains(.traitItalic) { style.insert(.italic) }
      }
      if let uiColor = attrs[.foregroundColor] as? UIColor {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
          tokens.append(
            HighlightToken(
              utf16Location: range.location,
              utf16Length: range.length,
              color: RGBA(r: r, g: g, b: b, a: a),
              style: style
            )
          )
        }
      }
    }

    tick &+= 1
    cache[key] = tokens
    accessTick[key] = tick
    if cache.count > maxEntries {
      let evict = accessTick.sorted { $0.value < $1.value }.prefix(maxEntries / 4).map(\.key)
      for oldKey in evict {
        cache.removeValue(forKey: oldKey)
        accessTick.removeValue(forKey: oldKey)
      }
    }
    return tokens
  }

  private static func normalize(_ language: String?) -> String? {
    guard let value = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
      !value.isEmpty
    else { return nil }
    switch value {
    case "text", "txt", "plaintext", "plain": return nil
    case "js": return "javascript"
    case "ts": return "typescript"
    case "py": return "python"
    case "rb": return "ruby"
    case "sh", "shell", "zsh": return "bash"
    case "objc", "objective-c": return "objectivec"
    case "c++", "cplusplus": return "cpp"
    case "c#": return "csharp"
    case "html": return "xml"
    default: return value
    }
  }
}

/// Off-main Mermaid diagram rasterizer wrapping `BeautifulMermaid` with bounded LRU caching.
private actor IOSMermaidDiagramProvider: DiagramProvider {
  private struct CacheKey: Hashable {
    let source: String
    let themeRevision: UInt64
    let isDark: Bool
  }

  private var cache: [CacheKey: RenderedDiagramImage] = [:]
  private var accessTick: [CacheKey: UInt64] = [:]
  private var tick: UInt64 = 0
  private let maxEntries = 64

  func renderMermaid(
    source: String,
    theme: TranscriptTheme,
    scale: CGFloat
  ) async -> RenderedDiagramImage? {
    guard !Task.isCancelled else { return nil }
    let analysis = MermaidDiagramSupport.analyze(source)
    guard !analysis.renderSource.isEmpty, analysis.unsupportedKindName == nil else {
      return nil
    }

    let key = CacheKey(source: analysis.renderSource, themeRevision: theme.revision, isDark: theme.isDark)
    if let cached = cache[key] {
      tick &+= 1
      accessTick[key] = tick
      return cached
    }

    let diagramTheme = DiagramTheme(
      background: Self.uiColor(theme.surfaceRGBA),
      foreground: Self.uiColor(theme.textPrimaryRGBA),
      line: nil,
      accent: Self.uiColor(theme.accentRGBA),
      muted: Self.uiColor(theme.textSecondaryRGBA),
      surface: Self.uiColor(theme.codeBackgroundRGBA),
      border: Self.uiColor(theme.borderRGBA)
    )

    guard let positioned = try? MermaidRenderer.layout(analysis.renderSource),
      positioned.width.isFinite,
      positioned.height.isFinite,
      positioned.width > 0,
      positioned.height > 0
    else { return nil }

    let pointSize = CGSize(width: CGFloat(positioned.width), height: CGFloat(positioned.height))
    let maxDimension = max(pointSize.width, pointSize.height)
    let clampedScale = min(max(scale, 1.0), min(3.0, 2048.0 / max(maxDimension, 1)))
    let renderer = MermaidImageRenderer(theme: diagramTheme)
    guard !Task.isCancelled,
      let uiImage = renderer.renderImage(from: positioned, scale: clampedScale),
      let cgImage = uiImage.cgImage
    else { return nil }

    let rendered = RenderedDiagramImage(
      image: SendableCGImage(image: cgImage),
      pointSize: pointSize
    )
    tick &+= 1
    cache[key] = rendered
    accessTick[key] = tick
    if cache.count > maxEntries {
      let evict = accessTick.sorted { $0.value < $1.value }.prefix(maxEntries / 4).map(\.key)
      for oldKey in evict {
        cache.removeValue(forKey: oldKey)
        accessTick.removeValue(forKey: oldKey)
      }
    }
    return rendered
  }

  private static func uiColor(_ rgba: RGBA) -> UIColor {
    UIColor(red: rgba.r, green: rgba.g, blue: rgba.b, alpha: rgba.a)
  }
}

/// Off-main image loader & `ImageIO` downsampler for inline Markdown images (`https://`, `data:image/`)
/// and persisted chat attachment thumbnails with bounded LRU image & aspect-ratio caches.
private actor IOSImageRendererProvider: ImageRendererProvider {
  typealias ThumbnailLoader = @Sendable (_ id: String, _ maxPixelSize: CGFloat) async -> Data?

  private struct ImageCacheKey: Hashable {
    let key: String
    let maxPixel: Int
  }

  private let thumbnailLoaderLock = OSAllocatedUnfairLock<ThumbnailLoader?>(initialState: nil)
  private var inlineCache: [ImageCacheKey: RenderedImageAsset] = [:]
  private var inlineTicks: [ImageCacheKey: UInt64] = [:]
  private var aspectRatios: [String: CGFloat] = [:]
  private var thumbCache: [ImageCacheKey: RenderedImageAsset] = [:]
  private var thumbTicks: [ImageCacheKey: UInt64] = [:]
  private var tick: UInt64 = 0
  private let maxInlineEntries = 64
  private let maxThumbEntries = 128
  private let maxAspectEntries = 512

  nonisolated func setThumbnailLoader(_ loader: ThumbnailLoader?) {
    thumbnailLoaderLock.withLock { $0 = loader }
  }

  func cachedAspectRatio(for urlString: String) async -> CGFloat? {
    guard let url = MarkdownImageSupport.resolvedURL(from: urlString) else { return nil }
    return aspectRatios[MarkdownImageSupport.cacheKey(for: url)]
  }

  func cachedInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard let url = MarkdownImageSupport.resolvedURL(from: urlString),
      MarkdownImageSupport.isSupportedURL(url)
    else { return nil }

    let baseKey = MarkdownImageSupport.cacheKey(for: url)
    let bucket = max(128, Int(maxPixelSize.rounded()))
    let cacheKey = ImageCacheKey(key: baseKey, maxPixel: bucket)
    if let cached = inlineCache[cacheKey] {
      tick &+= 1
      inlineTicks[cacheKey] = tick
      return cached
    }
    return nil
  }

  func loadInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard !Task.isCancelled,
      let url = MarkdownImageSupport.resolvedURL(from: urlString),
      MarkdownImageSupport.isSupportedURL(url)
    else { return nil }

    let baseKey = MarkdownImageSupport.cacheKey(for: url)
    let bucket = max(128, Int(maxPixelSize.rounded()))
    let cacheKey = ImageCacheKey(key: baseKey, maxPixel: bucket)
    if let cached = inlineCache[cacheKey] {
      tick &+= 1
      inlineTicks[cacheKey] = tick
      return cached
    }

    guard let loaded = await MarkdownImageSupport.loadBytes(for: url),
      !Task.isCancelled
    else { return nil }

    let rawData = loaded.data
    let targetPixelSize = CGFloat(bucket)
    guard let cgImage = await Task.detached(priority: .utility, operation: {
      Self.decodeCGImage(from: rawData, maxPixelSize: targetPixelSize)
    }).value,
      !Task.isCancelled
    else { return nil }

    let asset = RenderedImageAsset(
      image: SendableCGImage(image: cgImage),
      pixelSize: CGSize(width: cgImage.width, height: cgImage.height)
    )
    tick &+= 1
    inlineCache[cacheKey] = asset
    inlineTicks[cacheKey] = tick
    aspectRatios[baseKey] = asset.aspectRatio
    if aspectRatios.count > maxAspectEntries, let firstKey = aspectRatios.keys.first {
      aspectRatios.removeValue(forKey: firstKey)
    }
    if inlineCache.count > maxInlineEntries {
      let evict = inlineTicks.sorted { $0.value < $1.value }.prefix(maxInlineEntries / 4).map(\.key)
      for oldKey in evict {
        inlineCache.removeValue(forKey: oldKey)
        inlineTicks.removeValue(forKey: oldKey)
      }
    }
    return asset
  }

  func loadAttachmentThumbnail(
    attachmentID: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard !Task.isCancelled else { return nil }
    let bucket = max(64, Int(maxPixelSize.rounded()))
    let cacheKey = ImageCacheKey(key: attachmentID, maxPixel: bucket)
    if let cached = thumbCache[cacheKey] {
      tick &+= 1
      thumbTicks[cacheKey] = tick
      return cached
    }

    let loader = thumbnailLoaderLock.withLock { $0 }
    guard let loader,
      let data = await loader(attachmentID, CGFloat(bucket)),
      !data.isEmpty,
      !Task.isCancelled,
      let cgImage = Self.decodeCGImage(from: data, maxPixelSize: CGFloat(bucket))
    else { return nil }

    let asset = RenderedImageAsset(
      image: SendableCGImage(image: cgImage),
      pixelSize: CGSize(width: cgImage.width, height: cgImage.height)
    )
    tick &+= 1
    thumbCache[cacheKey] = asset
    thumbTicks[cacheKey] = tick
    if thumbCache.count > maxThumbEntries {
      let evict = thumbTicks.sorted { $0.value < $1.value }.prefix(maxThumbEntries / 4).map(\.key)
      for oldKey in evict {
        thumbCache.removeValue(forKey: oldKey)
        thumbTicks.removeValue(forKey: oldKey)
      }
    }
    return asset
  }

  private nonisolated static func decodeCGImage(from data: Data, maxPixelSize: CGFloat) -> CGImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixelSize.rounded())),
      kCGImageSourceShouldCacheImmediately: true,
    ]
    if let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
      return thumb
    }
    return CGImageSourceCreateImageAtIndex(
      source,
      0,
      [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
    )
  }
}

/// Shared bounded layout engine & diagnostics registry for the iOS native transcript renderer.
@MainActor
enum IOSNativeRendererRegistry {
  fileprivate static let sharedImageProvider = IOSImageRendererProvider()
  static let sharedLayoutEngine = TranscriptLayoutEngine(
    maxEntries: 2_400,
    highlightProvider: IOSHighlighterProvider(),
    diagramProvider: IOSMermaidDiagramProvider(),
    imageProvider: sharedImageProvider
  )
}

@MainActor
@Observable
private final class IOSSourcesSheetState {
  var sources: [AnswerSource] = []
  var isPresented = false
}

@MainActor
@Observable
private final class IOSMermaidSheetState {
  var source: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class IOSMessageInfoSheetState {
  var message: ChatMessage?
  var accountLabel: String?
  var isPresented = false
}

@MainActor
@Observable
private final class IOSImageSaveSheetState {
  var messageID: ChatMessageID?
  var candidates: [ResponseImageCandidate] = []
  var pendingSavedCount = 0
  var isPresented = false
}

@MainActor
@Observable
private final class IOSCodeSheetState {
  var language: String?
  var code: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class IOSTableSheetState {
  var table: ParsedMarkdownTable?
  var isPresented = false
}

@MainActor
@Observable
private final class IOSInlineImageSheetState {
  var preview: ChatAttachmentImagePreview?
  var tempDirectory: URL?

  func cleanupTempDirectory() {
    if let directory = tempDirectory {
      tempDirectory = nil
      LibraryTempFileSupport.cleanupDirectory(directory)
    }
  }
}

@MainActor
@Observable
private final class IOSReasoningSheetState {
  var title: String = "Reasoning"
  var text: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class IOSBrowserSheetState {
  var destination: BrowserDestination?
}

private struct IOSVerticalSafeAreaInsets: Equatable, Sendable {
  var top: CGFloat = 0
  var bottom: CGFloat = 0
}

/// UIKit block-virtualized transcript surface hosted inside iOS `ChatView`.
/// Receives unwindowed `allMessages` so long conversations exercise full
/// O(log N) Fenwick virtualization directly.
struct NativeTranscriptView: View {
  let conversationID: ConversationID
  let chats: ChatManagementModel
  let mcp: MCPManagementModel
  let library: LibraryManagementModel
  let messages: [ChatMessage]
  let bottomBanners: [ChatConversationBanner]
  let accountLabelByMessageID: [ChatMessageID: String]
  let failureContextByMessageID: [ChatMessageID: String]
  let activeToolCalls: [ChatToolCall]
  let waitingApprovalCallIDs: Set<String>
  let toolDisplayName: (String) -> String
  let canMutateConversation: Bool
  let onEditMessage: @MainActor (ChatMessage) -> Void
  let onRegenerate: @MainActor () -> Void
  let onOpenAttachment: @MainActor (ChatAttachment) -> Void
  let onLibraryError: @MainActor (Error) -> Void
  let scrollCoordinator: ChatScrollCoordinator
  @Binding var showJumpToLatest: Bool
  @Binding var hasCompletedInitialScroll: Bool
  let scrollToBottomRequest: ChatScrollToBottomRequest
  let initialScrollMessageID: ChatMessageID?
  let findQuery: String
  let activeFindMatch: ChatInChatFindMatch?
  let findScrollTarget: ChatInChatFindScrollTarget?
  let dismissKeyboard: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(BYOKToastCenter.self) private var toastCenter
  @State private var sourcesSheet = IOSSourcesSheetState()
  @State private var mermaidSheet = IOSMermaidSheetState()
  @State private var infoSheet = IOSMessageInfoSheetState()
  @State private var imageSaveSheet = IOSImageSaveSheetState()
  @State private var codeSheet = IOSCodeSheetState()
  @State private var tableSheet = IOSTableSheetState()
  @State private var inlineImageSheet = IOSInlineImageSheetState()
  @State private var reasoningSheet = IOSReasoningSheetState()
  @State private var browserSheet = IOSBrowserSheetState()
  @State private var measuredSafeAreaInsets = IOSVerticalSafeAreaInsets()

  private var mappedMessages: [TranscriptInputMessage] {
    let chatModel = chats
    IOSNativeRendererRegistry.sharedImageProvider.setThumbnailLoader { [weak chatModel] id, maxPixelSize in
      guard let chatModel else { return nil }
      return await chatModel.attachmentThumbnail(id, maxPixelSize: maxPixelSize)
    }
    let latestAssistantID = messages.last(where: { $0.role == .assistant })?.id
    return messages.map { message in
      let role: TranscriptRole = message.role == .user ? .user : .assistant
      let isStreaming = message.status == .pending || message.status == .streaming
      let isLatestAssistant = message.id == latestAssistantID
      let mappedStatus: TranscriptMessageStatus = switch message.status {
      case .pending, .streaming: .streaming
      case .failed: .failed
      case .cancelled: .cancelled
      case .interrupted: .interrupted
      case .complete: .complete
      }

      let errorText: String? = switch message.status {
      case .failed:
        message.errorDescription ?? "Something went wrong. Try again."
      case .interrupted:
        "Response interrupted"
      default:
        nil
      }

      var renderedMarkdown = message.content
      var transcriptSources: [TranscriptCitationSource] = []
      var timeline: TranscriptActivityTimelinePayload?
      var copyableReasoning: String?

      if role == .assistant {
        if let citations = message.citations, !citations.isEmpty {
          let merged = AnswerCitationSupport.mergedSources(
            structuredCitations: citations,
            extractedSources: []
          )
          if !isStreaming {
            renderedMarkdown = AnswerCitationSupport.annotateInlineCitations(
              in: message.content,
              citations: citations,
              mergedSources: merged
            )
          }
          transcriptSources = merged.enumerated().map { idx, source in
            TranscriptCitationSource(
              index: idx + 1,
              url: source.url.absoluteString,
              title: source.title,
              domain: source.host,
              snippet: source.snippet,
              isProviderCitation: true
            )
          }
        }

        let liveTools = (isLatestAssistant && isStreaming) ? activeToolCalls : []
        let liveWaiting = liveTools.isEmpty ? Set<String>() : waitingApprovalCallIDs
        timeline = Self.buildTimeline(
          for: message,
          isStreaming: isStreaming,
          activeToolCalls: liveTools,
          waitingApprovalCallIDs: liveWaiting,
          toolDisplayName: toolDisplayName
        )

        if !isStreaming {
          let combined = ChatAssistantActivityTimeline.combinedReasoning(
            rounds: message.toolRounds ?? [],
            finalReasoning: message.reasoning
          )
          if !combined.isEmpty {
            copyableReasoning = combined
          }
        }
      }

      let isStarterQuotaExhausted = StarterPreviewTarget.isStarterQuotaExhausted(message)
      let canRegenerateThis = isLatestAssistant && canMutateConversation && !isStreaming && !isStarterQuotaExhausted
      let showRetry =
        role == .assistant
        && !isStreaming
        && !isStarterQuotaExhausted
        && (message.status == .failed ? canRegenerateThis : (isLatestAssistant || canRegenerateThis))

      let showActions = role == .assistant && !isStreaming
      let canEdit = role == .user && canMutateConversation
      let hasPotentialImages =
        role == .assistant
        && !isStreaming
        && (message.content.contains("![") || message.content.contains("<img") || message.content.contains("data:image/"))
      let streamingPlaceholder: String? =
        (role == .assistant
          && isStreaming
          && message.content.isEmpty
          && timeline == nil
          && (message.attachments?.isEmpty ?? true))
        ? "Thinking…"
        : nil

      let mappedAttachments: [TranscriptAttachmentItem] = (message.attachments ?? []).map { att in
        TranscriptAttachmentItem(
          id: att.id,
          filename: att.filename,
          mimeType: att.mimeType,
          byteCount: att.byteCount,
          isImage: att.isImage
        )
      }

      return TranscriptInputMessage(
        id: message.id.rawValue,
        role: role,
        markdown: renderedMarkdown,
        isStreaming: isStreaming,
        status: mappedStatus,
        errorMessage: errorText,
        errorContext: failureContextByMessageID[message.id],
        activityTimeline: timeline,
        sources: transcriptSources,
        attachments: mappedAttachments,
        showActions: showActions,
        showRetry: showRetry,
        canRegenerate: canRegenerateThis,
        canEdit: canEdit,
        copyableReasoning: copyableReasoning,
        canSaveToLibrary: role == .assistant && !isStreaming,
        canSaveImages: hasPotentialImages,
        attachmentCount: mappedAttachments.count,
        streamingPlaceholderLabel: streamingPlaceholder,
        modelLabel: message.modelID?.rawValue,
        usageLabel: Self.formatUsage(message.usage),
        timestampLabel: Self.formatTimestamp(message.createdAt)
      )
    }
  }

  private var rendererTheme: TranscriptTheme {
    let traits = UITraitCollection(
      userInterfaceStyle: colorScheme == .dark ? .dark : .light
    )
    let bodyFont = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
    let baseSize = max(12, min(bodyFont.pointSize, 32))

    var hasher = ContentHasher()
    hasher.combine(theme.id)
    hasher.combine(colorScheme == .dark)
    hasher.combine(Int((baseSize * 10).rounded()))
    let revision = hasher.finalize()

    let isDark = colorScheme == .dark
    let surface = Self.rgba(from: theme.surfaceColor, traits: traits)
    let elevated = Self.rgba(from: theme.elevatedSurfaceColor, traits: traits)
    let primary = Self.rgba(from: theme.primaryForegroundColor, traits: traits)
    let secondary = Self.rgba(from: theme.secondaryForegroundColor, traits: traits)
    let border = Self.rgba(from: theme.borderColor, traits: traits)
    let accent = Self.rgba(from: theme.accentColor, traits: traits)

    return TranscriptTheme(
      revision: revision,
      isDark: isDark,
      baseFontSize: baseSize,
      textPrimaryRGBA: primary,
      textSecondaryRGBA: secondary,
      surfaceRGBA: surface,
      codeBackgroundRGBA: isDark ? surface : elevated,
      inlineCodeBackgroundRGBA: primary.withAlpha(isDark ? 0.075 : 0.045),
      borderRGBA: border,
      accentRGBA: accent,
      userBubbleBackgroundRGBA: elevated
    )
  }

  var body: some View {
    let convoID = conversationID
    let libraryModel = library
    let toast = toastCenter
    let sheetState = sourcesSheet
    let zoomState = mermaidSheet
    let infoState = infoSheet
    let imgSheetState = imageSaveSheet
    let codeSheetState = codeSheet
    let tableSheetState = tableSheet
    let inlineImageState = inlineImageSheet
    let reasoningState = reasoningSheet
    let browserState = browserSheet
    let messagesByRawID = Dictionary(
      messages.map { ($0.id.rawValue, $0) },
      uniquingKeysWith: { _, latest in latest }
    )
    let accountLabels = accountLabelByMessageID
    let editAction = onEditMessage
    let regenerateAction = onRegenerate
    let openAttachmentAction = onOpenAttachment
    let libraryErrorAction = onLibraryError
    let mcpModel = mcp
    let pendingApprovals = mcp.pendingApprovals(for: conversationID)
    let pendingElicitations = mcp.pendingElicitations(for: conversationID)
    let approvalsByCardID = Dictionary(
      uniqueKeysWithValues: pendingApprovals.map { ("approval-\($0.id)", $0) }
    )
    let elicitationsByCardID = Dictionary(
      uniqueKeysWithValues: pendingElicitations.map { ("elicitation-\($0.id)", $0) }
    )
    let activeBottomBanners = bottomBanners
    let interactiveCards: [TranscriptInteractiveCardDescriptor] = {
      var cards: [TranscriptInteractiveCardDescriptor] =
        pendingApprovals.map { request in
          TranscriptInteractiveCardDescriptor(
            id: "approval-\(request.id)",
            estimatedHeight: 196,
            revision: 1
          )
        }
        + pendingElicitations.map { request in
          let estimated = CGFloat(180 + max(1, request.fields.count) * 68)
          return TranscriptInteractiveCardDescriptor(
            id: "elicitation-\(request.id)",
            estimatedHeight: min(estimated, 460),
            revision: 1
          )
        }
      if !activeBottomBanners.isEmpty {
        var hasher = ContentHasher()
        hasher.combine(activeBottomBanners.count)
        for banner in activeBottomBanners {
          hasher.combine(banner.id)
          hasher.combine(banner.title)
          hasher.combine(banner.description)
          hasher.combine(banner.actions.count)
        }
        cards.append(
          TranscriptInteractiveCardDescriptor(
            id: "bottom-banners",
            estimatedHeight: 112,
            revision: hasher.finalize()
          )
        )
      }
      return cards
    }()

    ZStack {
      Color.clear
        .allowsHitTesting(false)
        .onGeometryChange(for: IOSVerticalSafeAreaInsets.self) { proxy in
          IOSVerticalSafeAreaInsets(
            top: proxy.safeAreaInsets.top,
            bottom: proxy.safeAreaInsets.bottom
          )
        } action: { newInsets in
          if abs(measuredSafeAreaInsets.top - newInsets.top) > 0.5
            || abs(measuredSafeAreaInsets.bottom - newInsets.bottom) > 0.5
          {
            measuredSafeAreaInsets = newInsets
          }
        }

      NativeTranscriptUIKitView(
        messages: mappedMessages,
        interactiveCards: interactiveCards,
        interactiveCardViewBuilder: { cardID in
          if let request = approvalsByCardID[cardID] {
            return AnyView(
              MCPToolApprovalCard(request: request) { decision in
                Task { @MainActor in
                  await mcpModel.resolveApproval(request.id, decision: decision)
                }
              }
            )
          }
          if let request = elicitationsByCardID[cardID] {
            return AnyView(
              MCPElicitationCard(request: request) { decision in
                Task { @MainActor in
                  await mcpModel.resolveElicitation(request.id, decision: decision)
                }
              }
            )
          }
          if cardID == "bottom-banners", !activeBottomBanners.isEmpty {
            let onDismissKeyboard = dismissKeyboard
            return AnyView(
              ChatBottomBannerView(
                banners: activeBottomBanners,
                horizontalInset: 0,
                onTapBackground: onDismissKeyboard
              )
            )
          }
          return nil
        },
        theme: rendererTheme,
        layoutEngine: IOSNativeRendererRegistry.sharedLayoutEngine,
        topSafeAreaInset: measuredSafeAreaInsets.top,
        bottomSafeAreaInset: measuredSafeAreaInsets.bottom,
        bottomInset: 6,
        scrollToBottomToken: scrollToBottomRequest.id,
        scrollToBottomAnimated: scrollToBottomRequest.animated,
        searchState: TranscriptSearchState(
          query: findQuery,
          activeMessageID: activeFindMatch?.messageID.rawValue,
          activeOccurrenceInMessage: activeFindMatch?.occurrenceInMessage
        ),
        scrollTarget: resolvedScrollTarget,
        interaction: TranscriptInteraction(
          onOpenURL: { url in
            if AnswerContentParser.isValidBrowsableURL(url) {
              browserState.destination = BrowserDestination(url: url)
            } else {
              UIApplication.shared.open(url)
            }
          },
          onCopyCode: { _ in
            toast.success("Copied")
          },
          onShareCode: { code in
            Self.presentShareSheet(text: code)
          },
          onExpandCode: { language, code in
            codeSheetState.language = language
            codeSheetState.code = code
            codeSheetState.isPresented = true
          },
          onCopyTable: { _ in
            toast.success("Copied")
          },
          onExpandTable: { markdown in
            let parsed = AnswerContentParser.parseDetailed(markdown)
            for item in parsed {
              if case .table(let table) = item.block {
                tableSheetState.table = table
                tableSheetState.isPresented = true
                return
              }
            }
          },
          onCopyMath: { _ in
            toast.success("Copied")
          },
          onExpandMermaid: { source in
            zoomState.source = source
            zoomState.isPresented = true
          },
          onCopyMessage: { _, _ in
            toast.success("Copied")
          },
          onShareMessage: { _, markdown in
            Self.presentShareSheet(text: markdown)
          },
          onRegenerateMessage: { _ in
            regenerateAction()
          },
          onEditMessage: { messageID in
            guard let msg = messagesByRawID[messageID] else { return }
            editAction(msg)
          },
          onOpenSources: { _, sources in
            let mapped = sources.compactMap { src -> AnswerSource? in
              guard let url = URL(string: src.url) else { return nil }
              return AnswerSource(url: url, title: src.title, snippet: src.snippet)
            }
            guard !mapped.isEmpty else { return }
            sheetState.sources = mapped
            sheetState.isPresented = true
          },
          onCopyReasoning: { _ in
            toast.success("Reasoning copied")
          },
          onShowMessageInfo: { messageID in
            guard let msg = messagesByRawID[messageID] else { return }
            infoState.message = msg
            infoState.accountLabel = accountLabels[msg.id]
            infoState.isPresented = true
          },
          onSaveMessageToLibrary: { messageID in
            guard let msg = messagesByRawID[messageID], !msg.content.isEmpty else { return }
            Task { @MainActor in
              let parts = Calendar.current.dateComponents([.year, .month, .day], from: msg.createdAt)
              let name = "Response-\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0).md"
              let saved = await libraryModel.addAttachment(
                ChatAttachment(
                  kind: .file,
                  filename: name,
                  mimeType: "text/markdown",
                  data: Data(msg.content.utf8)
                ),
                source: .chat(conversationID: convoID, messageID: msg.id),
                onError: libraryErrorAction
              )
              if saved != nil {
                toast.success("Saved to Library")
              }
            }
          },
          onSaveMessageImages: { messageID in
            guard let msg = messagesByRawID[messageID], !msg.content.isEmpty else { return }
            let content = msg.content
            Task { @MainActor in
              let candidates = await Task.detached(priority: .userInitiated) {
                ResponseImageScanner.imageCandidates(in: content)
              }.value
              guard !candidates.isEmpty else {
                toast.warning("No savable images found")
                return
              }
              imgSheetState.messageID = msg.id
              imgSheetState.candidates = candidates
              imgSheetState.pendingSavedCount = 0
              imgSheetState.isPresented = true
            }
          },
          onSaveMessageAttachments: { messageID in
            guard let msg = messagesByRawID[messageID],
              let items = msg.attachments, !items.isEmpty
            else { return }
            Task { @MainActor in
              var savedCount = 0
              for attachment in items {
                let saved = await libraryModel.ensureListed(
                  fileID: attachment.id,
                  filename: attachment.filename,
                  mimeType: attachment.mimeType,
                  byteCount: attachment.byteCount,
                  source: .chat(conversationID: convoID, messageID: msg.id),
                  onError: libraryErrorAction
                )
                if saved != nil {
                  savedCount += 1
                }
              }
              if savedCount == 1 {
                toast.success("Saved attachment to Library")
              } else if savedCount > 1 {
                toast.success("Saved \(savedCount) attachments to Library")
              }
            }
          },
          onOpenInlineImage: { urlString, _ in
            guard let url = MarkdownImageSupport.resolvedURL(from: urlString),
              MarkdownImageSupport.isSupportedURL(url)
            else {
              return
            }
            let key = MarkdownImageSupport.cacheKey(for: url)
            Task { @MainActor in
              guard let loaded = await MarkdownImageSupport.loadBytes(for: url) else {
                toast.warning("Image unavailable")
                return
              }
              let filename = loaded.filename
              let mimeType = loaded.mimeType
              let rawData = loaded.data
              let prepared = await Task.detached(priority: .userInitiated) {
                () -> (image: UIImage?, materialized: LibraryTempFileSupport.MaterializedFile?) in
                guard let fullImage = UIImage(data: rawData) else { return (nil, nil) }
                let materialized = try? LibraryTempFileSupport.materializeTempFile(
                  directoryPrefix: "byok-md-preview",
                  filename: filename,
                  data: rawData
                )
                return (fullImage, materialized)
              }.value
              guard let fullImage = prepared.image else {
                if let dir = prepared.materialized?.directory {
                  LibraryTempFileSupport.cleanupDirectory(dir)
                }
                return
              }
              inlineImageState.cleanupTempDirectory()
              inlineImageState.tempDirectory = prepared.materialized?.directory
              let entry = LibraryEntry(
                id: LibraryEntryID(rawValue: key),
                filename: filename,
                kind: .image,
                mimeType: mimeType,
                byteCount: rawData.count,
                source: .manual
              )
              inlineImageState.preview = ChatAttachmentImagePreview(
                entry: entry,
                image: fullImage,
                shareFileURL: prepared.materialized?.fileURL,
                tempDirectory: prepared.materialized?.directory
              )
            }
          },
          onCopyInlineImage: { urlString in
            guard let url = MarkdownImageSupport.resolvedURL(from: urlString),
              MarkdownImageSupport.isSupportedURL(url)
            else {
              return
            }
            Task { @MainActor in
              guard let loaded = await MarkdownImageSupport.loadBytes(for: url),
                let image = UIImage(data: loaded.data)
              else {
                toast.warning("Image unavailable")
                return
              }
              UIPasteboard.general.image = image
              UIImpactFeedbackGenerator(style: .light).impactOccurred()
              toast.success("Copied")
            }
          },
          onSaveInlineImage: { urlString in
            guard let url = MarkdownImageSupport.resolvedURL(from: urlString),
              MarkdownImageSupport.isSupportedURL(url)
            else {
              return
            }
            Task { @MainActor in
              guard let loaded = await MarkdownImageSupport.loadBytes(for: url),
                let image = UIImage(data: loaded.data)
              else {
                toast.warning("Image unavailable")
                return
              }
              do {
                try await LibraryPhotoWriter.save(image)
                toast.success("Saved to Photos")
              } catch {
                toast.error(error.localizedDescription)
              }
            }
          },
          onOpenAttachment: { messageID, attachmentID in
            guard let msg = messagesByRawID[messageID],
              let attachment = msg.attachments?.first(where: { $0.id == attachmentID })
            else { return }
            openAttachmentAction(attachment)
          },
          onSaveAttachmentToLibrary: { messageID, attachmentID in
            guard let msg = messagesByRawID[messageID],
              let attachment = msg.attachments?.first(where: { $0.id == attachmentID })
            else { return }
            Task { @MainActor in
              let saved = await libraryModel.ensureListed(
                fileID: attachment.id,
                filename: attachment.filename,
                mimeType: attachment.mimeType,
                byteCount: attachment.byteCount,
                source: .chat(conversationID: convoID, messageID: msg.id),
                onError: libraryErrorAction
              )
              if saved != nil {
                toast.success("Saved to Library")
              }
            }
          },
          onExpandReasoning: { title, text in
            reasoningState.title = title
            reasoningState.text = text
            reasoningState.isPresented = true
          }
        ),
        onScrollStateChange: { isNearBottom, isUserDragging in
          scrollCoordinator.isNearBottom = isNearBottom
          scrollCoordinator.isUserDraggingTimeline = isUserDragging
          if isNearBottom {
            scrollCoordinator.followsLatest = true
            if showJumpToLatest {
              showJumpToLatest = false
            }
          } else if hasCompletedInitialScroll {
            scrollCoordinator.followsLatest = false
            if !showJumpToLatest {
              showJumpToLatest = true
            }
          }
        },
        onInitialLayoutReady: {
          if !hasCompletedInitialScroll {
            hasCompletedInitialScroll = true
          }
        },
        onTapBackground: dismissKeyboard
      )
      .id(conversationID)
      .ignoresSafeArea(edges: [.top, .bottom])
    }
    .sheet(isPresented: $sourcesSheet.isPresented) {
      AnswerSourcesSheet(sources: sourcesSheet.sources)
    }
    .sheet(isPresented: $mermaidSheet.isPresented) {
      FullScreenMermaidView(
        source: mermaidSheet.source,
        analysis: MermaidDiagramSupport.analyze(mermaidSheet.source)
      )
    }
    .sheet(isPresented: $infoSheet.isPresented) {
      if let message = infoSheet.message {
        MessageInfoView(message: message, accountLabel: infoSheet.accountLabel)
      }
    }
    .sheet(isPresented: $imageSaveSheet.isPresented, onDismiss: {
      imageSaveSheet.candidates = []
      let count = imageSaveSheet.pendingSavedCount
      imageSaveSheet.pendingSavedCount = 0
      if count > 0 {
        toastCenter.success(count == 1 ? "Image saved to Library" : "\(count) images saved to Library")
      }
    }) {
      if let msgID = imageSaveSheet.messageID {
        ResponseImageSaveSheet(
          candidates: imageSaveSheet.candidates,
          conversationID: conversationID,
          messageID: msgID,
          library: library,
          onSaved: { imageSaveSheet.pendingSavedCount = $0 }
        )
      }
    }
    .sheet(isPresented: $codeSheet.isPresented) {
      IOSNativeCodeArtifactSheet(
        language: codeSheet.language,
        content: codeSheet.code
      )
    }
    .sheet(isPresented: $tableSheet.isPresented) {
      if let table = tableSheet.table {
        FullScreenTableView(table: table)
      }
    }
    .sheet(item: $inlineImageSheet.preview, onDismiss: {
      inlineImageSheet.cleanupTempDirectory()
    }) { item in
      LibraryImageViewerView(
        entry: item.entry,
        image: item.image,
        shareFileURL: item.shareFileURL,
        onSaveToPhotos: {
          try await LibraryPhotoWriter.save(item.image)
        }
      )
    }
    .sheet(isPresented: $reasoningSheet.isPresented) {
      ReasoningSheet(reasoning: reasoningSheet.text)
    }
    .sheet(item: $browserSheet.destination) { destination in
      InAppBrowserView(url: destination.url)
        .ignoresSafeArea()
    }
    .onAppear {
      if messages.isEmpty {
        hasCompletedInitialScroll = true
      }
    }
    .onChange(of: dynamicTypeSize) { _, _ in
      // `rendererTheme` recomputes `baseFontSize` and `revision` automatically.
    }
  }

  private var resolvedScrollTarget: TranscriptScrollTarget? {
    if let findTarget = findScrollTarget, !findQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      let occ = (activeFindMatch?.messageID == findTarget.messageID)
        ? (activeFindMatch?.occurrenceInMessage ?? 0)
        : 0
      return TranscriptScrollTarget(
        token: "find-\(findTarget.id.uuidString)",
        kind: .findMatch(
          messageID: findTarget.messageID.rawValue,
          query: findQuery,
          occurrenceInMessage: occ
        ),
        animated: true
      )
    }
    if let initialScrollMessageID {
      return TranscriptScrollTarget(
        token: "initial-\(initialScrollMessageID.rawValue)",
        kind: .message(messageID: initialScrollMessageID.rawValue),
        animated: false
      )
    }
    return nil
  }

  private static func presentShareSheet(text: String) {
    guard !text.isEmpty,
      let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }),
      let root = scene.keyWindow?.rootViewController
    else { return }

    var top = root
    while let presented = top.presentedViewController {
      top = presented
    }
    let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
    if let popover = controller.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = CGRect(
        x: top.view.bounds.midX,
        y: top.view.bounds.midY,
        width: 1,
        height: 1
      )
      popover.permittedArrowDirections = []
    }
    top.present(controller, animated: true)
  }

  private static func buildTimeline(
    for message: ChatMessage,
    isStreaming: Bool,
    activeToolCalls: [ChatToolCall],
    waitingApprovalCallIDs: Set<String>,
    toolDisplayName: (String) -> String
  ) -> TranscriptActivityTimelinePayload? {
    var steps: [TranscriptActivityStep] = []

    for round in message.toolRounds ?? [] {
      let roundReasoning = round.assistantReasoning.trimmingCharacters(in: .whitespacesAndNewlines)
      if !roundReasoning.isEmpty {
        steps.append(.reasoning(id: "\(round.id)-reasoning", text: round.assistantReasoning, isFinal: false))
      }

      if round.calls.isEmpty {
        let narration = round.assistantText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !narration.isEmpty {
          steps.append(.narration(id: "\(round.id)-narration", text: round.assistantText))
        }
      } else {
        let resultsByCallID = Dictionary(
          round.results.map { ($0.callID, $0) },
          uniquingKeysWith: { _, latest in latest }
        )
        for (callIndex, call) in round.calls.enumerated() {
          let result = resultsByCallID[call.id]
          let roundNote = (callIndex == 0) ? round.assistantText : ""
          steps.append(
            .toolCall(
              id: "\(round.id)-\(call.id)-\(callIndex)",
              displayName: toolDisplayName(call.name),
              argumentsJSON: prettyJSONString(call.arguments),
              resultJSON: result.map { prettyJSONString($0.content) },
              isError: result == nil || result?.isError == true,
              roundNote: roundNote
            )
          )
        }
      }
    }

    for (searchIdx, search) in (message.webSearches ?? []).enumerated() {
      let status: TranscriptWebSearchStatus = switch search.status {
      case .searching: .searching
      case .completed: .completed
      case .failed: .failed
      }
      let mappedResults = (search.results ?? []).enumerated().map { idx, item in
        TranscriptCitationSource(index: idx + 1, url: item.url, title: item.title)
      }
      steps.append(
        .webSearch(
          id: "\(search.id)-\(searchIdx)",
          label: search.displayLabel,
          status: status,
          results: mappedResults
        )
      )
    }

    if !message.reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      steps.append(
        .reasoning(
          id: "final-reasoning",
          text: message.reasoning,
          isFinal: activeToolCalls.isEmpty
        )
      )
    }

    for (activeIdx, call) in activeToolCalls.enumerated() {
      steps.append(
        .activeToolCall(
          id: "active-\(call.id)-\(activeIdx)",
          displayName: toolDisplayName(call.name),
          argumentsJSON: prettyJSONString(call.arguments),
          waitingForApproval: waitingApprovalCallIDs.contains(call.id)
        )
      )
    }

    guard !steps.isEmpty else { return nil }
    let hasActiveSearch = message.webSearches?.contains { $0.status == .searching } ?? false
    let isActivityStreaming = isStreaming && (message.content.isEmpty || !activeToolCalls.isEmpty || hasActiveSearch)
    let duration = message.metadata["reasoningDurationSeconds"].flatMap(Int.init)
    return TranscriptActivityTimelinePayload(
      steps: steps,
      isStreaming: isActivityStreaming,
      persistedDurationSeconds: duration
    )
  }

  private static func prettyJSONString(_ value: JSONValue) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(value),
      let text = String(data: data, encoding: .utf8)
    else { return "{}" }
    return text
  }

  private static func formatUsage(_ usage: ProviderUsage?) -> String? {
    guard let usage else { return nil }
    let total = (usage.inputTokens ?? 0) + (usage.outputTokens ?? 0)
    guard total > 0 else { return nil }
    if total >= 1_000 {
      return String(format: "%.1fk tok", Double(total) / 1_000.0)
    }
    return "\(total) tok"
  }

  private static func formatTimestamp(_ date: Date) -> String {
    let calendar = Calendar.current
    let time = date.formatted(date: .omitted, time: .shortened)
    if calendar.isDateInToday(date) {
      return "Today, \(time)"
    }
    if calendar.isDateInYesterday(date) {
      return "Yesterday, \(time)"
    }
    let nowYear = calendar.component(.year, from: Date())
    let dateYear = calendar.component(.year, from: date)
    if nowYear == dateYear {
      let day = date.formatted(.dateTime.month(.abbreviated).day())
      return "\(day), \(time)"
    }
    let day = date.formatted(.dateTime.month(.abbreviated).day().year())
    return "\(day), \(time)"
  }

  private static func rgba(from color: Color, traits: UITraitCollection) -> RGBA {
    let resolved = UIColor(color).resolvedColor(with: traits)
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 1
    if resolved.getRed(&r, green: &g, blue: &b, alpha: &a) {
      return RGBA(r: r, g: g, b: b, a: a)
    }
    var white: CGFloat = 0
    if resolved.getWhite(&white, alpha: &a) {
      return RGBA(r: white, g: white, b: white, a: a)
    }
    return RGBA(r: 0.5, g: 0.5, b: 0.5, a: 1)
  }
}

/// `#if DEBUG` full-screen code viewer with optional sandboxed HTML/SVG live preview toggle.
private struct IOSNativeCodeArtifactSheet: View {
  let language: String?
  let content: String

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .callout) private var codeFontSize: CGFloat = 14
  @State private var showPreview = false

  private var artifactKind: ArtifactPreviewKind? {
    ArtifactPreviewSupport.kind(for: language, content: content)
  }

  var body: some View {
    if let artifactKind {
      NavigationStack {
        Group {
          if showPreview {
            IOSSandboxedFullScreenArtifactWebView(
              content: content,
              kind: artifactKind,
              isDark: colorScheme == .dark
            )
            .ignoresSafeArea(edges: .bottom)
          } else {
            ScrollView([.horizontal, .vertical]) {
              HighlightedCodeText(
                code: content,
                language: language,
                colorScheme: colorScheme,
                fontSize: codeFontSize
              )
              .padding(20)
            }
          }
        }
        .background(theme.backgroundColor)
        .navigationTitle(showPreview ? "\(language?.uppercased() ?? "Artifact") Preview" : (language?.uppercased() ?? "Code"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
              showPreview.toggle()
            } label: {
              Image(systemName: showPreview ? "chevron.left.forwardslash.chevron.right" : "eye")
            }
            .accessibilityLabel(showPreview ? "Show code" : "Preview artifact")
            ShareLink(item: content) {
              Image(systemName: "square.and.arrow.up")
            }
            CopyButton(text: content, accessibilityTitle: "Copy Code", size: .toolbar)
            Button("Done") { dismiss() }
          }
        }
      }
    } else {
      FullScreenCodeView(language: language, content: content)
    }
  }
}

private struct IOSSandboxedFullScreenArtifactWebView: UIViewRepresentable {
  let content: String
  let kind: ArtifactPreviewKind
  let isDark: Bool

  @MainActor
  final class Coordinator: NSObject, WKNavigationDelegate {
    struct LoadKey: Equatable {
      let content: String
      let kind: ArtifactPreviewKind
      let isDark: Bool
    }

    var lastKey: LoadKey?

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
        _ = await UIApplication.shared.open(url)
      }
      return .cancel
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeUIView(context: Context) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    config.preferences.javaScriptCanOpenWindowsAutomatically = false
    config.defaultWebpagePreferences.allowsContentJavaScript = (kind == .html)

    let webView = WKWebView(frame: .zero, configuration: config)
    webView.navigationDelegate = context.coordinator
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.scrollView.backgroundColor = .clear
    loadIfNeeded(into: webView, coordinator: context.coordinator)
    return webView
  }

  func updateUIView(_ uiView: WKWebView, context: Context) {
    loadIfNeeded(into: uiView, coordinator: context.coordinator)
  }

  private func loadIfNeeded(into webView: WKWebView, coordinator: Coordinator) {
    let key = Coordinator.LoadKey(content: content, kind: kind, isDark: isDark)
    guard coordinator.lastKey != key else { return }
    coordinator.lastKey = key
    let html = ArtifactPreviewSupport.sandboxedDocument(for: content, kind: kind, isDark: isDark)
    webView.loadHTMLString(html, baseURL: nil)
  }
}

#if DEBUG
/// `#if DEBUG` Developer Tools screen on iOS for seeding the 200-message stress-test
/// conversation and inspecting live layout engine cache stats.
struct NativeRendererDeveloperView: View {
  let restartApp: () -> Void

  @Environment(AppModel.self) private var model
  @Environment(\.appFoundationTheme) private var theme

  @State private var stats: LayoutEngineStatistics?
  @State private var isWorking = false
  @State private var statusMessage: String?
  @State private var errorMessage: String?

  var body: some View {
    Form {
      Section {
        Button("Seed 200-Message Stress Chat", systemImage: "bolt.horizontal.fill") {
          Task { @MainActor in
            await seedStressConversation()
          }
        }
        .disabled(isWorking)

        if isWorking {
          HStack(spacing: 10) {
            ProgressView()
            Text("Seeding 200-message stress chat…")
              .font(.footnote)
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        if let statusMessage {
          Text(statusMessage)
            .font(.footnote)
            .foregroundStyle(theme.accentColor)
        }
        if let errorMessage {
          Text(errorMessage)
            .font(.footnote)
            .foregroundStyle(.red)
        }
      } header: {
        Text("Phase 0 Benchmark Fixture")
      } footer: {
        Text("Non-destructively seeds (or replaces by title) \"\(TranscriptStressFixture.stressConversationTitle)\" with 200 messages (1,100+ flattened blocks: prose, code, tables, and SwaTex math) for side-by-side Instruments profiling.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        if let stats {
          LabeledContent("Cache Entries", value: "\(stats.cacheEntryCount) / \(stats.cacheCapacity)")
          LabeledContent("Cache Hits", value: stats.cacheHits.formatted())
          LabeledContent("Cache Misses", value: stats.cacheMisses.formatted())
          LabeledContent("Hit Rate", value: String(format: "%.1f%%", stats.hitRate * 100))
          LabeledContent(
            "Last Batch",
            value: String(format: "%.2f ms (%d blocks)", stats.lastBatchDurationMilliseconds, stats.lastBatchBlockCount)
          )
        } else {
          Text("No layout statistics recorded yet.")
            .foregroundStyle(theme.secondaryForegroundColor)
        }

        Button("Refresh Stats", systemImage: "arrow.clockwise") {
          Task { @MainActor in
            await refreshStats()
          }
        }

        Button("Clear Layout Cache", systemImage: "trash", role: .destructive) {
          Task { @MainActor in
            await IOSNativeRendererRegistry.sharedLayoutEngine.clearCache()
            await refreshStats()
            statusMessage = "Cleared layout engine cache."
          }
        }
      } header: {
        Text("TranscriptLayoutEngine Stats")
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Native Chat Renderer")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      await refreshStats()
    }
  }

  private func refreshStats() async {
    stats = await IOSNativeRendererRegistry.sharedLayoutEngine.statistics()
  }

  private func seedStressConversation() async {
    guard !isWorking else { return }
    isWorking = true
    statusMessage = nil
    errorMessage = nil
    defer { isWorking = false }

    do {
      let store = model.debugCoreServices.conversationStore
      let existing = await store.conversationSummaries()
      for summary in existing where summary.title == TranscriptStressFixture.stressConversationTitle {
        try await store.deleteConversation(summary.id)
      }

      let target: (providerID: ProviderID, accountID: ProviderAccountID, modelID: ModelID)
      if let first = model.providers.accounts.first {
        target = (
          first.providerID,
          first.id,
          first.defaultModelID ?? ModelID(rawValue: "claude-sonnet-4-5")
        )
      } else {
        target = (
          BuiltInProviders.anthropicID,
          BYOKSeedDataService.anthropicAccountID,
          ModelID(rawValue: "claude-sonnet-4-5")
        )
      }

      let now = Date()
      let fixtureInputs = TranscriptStressFixture.make200MessageStressFixture()
      let flattenedCount = TranscriptFlattener.flatten(fixtureInputs).count
      let chatMessages: [ChatMessage] = fixtureInputs.enumerated().map { idx, item in
        let timestamp = now.addingTimeInterval(Double(-(fixtureInputs.count - idx) * 30))
        return ChatMessage(
          id: ChatMessageID(rawValue: item.id),
          role: item.role == .user ? .user : .assistant,
          content: item.markdown,
          createdAt: timestamp,
          updatedAt: timestamp,
          status: .complete,
          providerID: item.role == .assistant ? target.providerID : nil,
          accountID: item.role == .assistant ? target.accountID : nil,
          modelID: item.role == .assistant ? target.modelID : nil
        )
      }

      let conversation = ChatConversation(
        title: TranscriptStressFixture.stressConversationTitle,
        createdAt: now.addingTimeInterval(-7_200),
        updatedAt: now,
        providerID: target.providerID,
        accountID: target.accountID,
        modelID: target.modelID,
        messages: chatMessages
      )
      _ = try await store.saveConversation(conversation)
      await model.chats.reloadFromStorage()
      statusMessage = "Seeded \(chatMessages.count) messages (\(flattenedCount) blocks). Open \"\(TranscriptStressFixture.stressConversationTitle)\" in Recent Chats."
    } catch {
      errorMessage = error.localizedDescription
    }
  }
}
#endif
