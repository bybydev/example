import AppKit
import BYOKChatRendererAppKit
import BYOKChatRendererCore
import BYOKchatProviderCore
import BeautifulMermaid
import Foundation
import Highlighter
import MacAppFoundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import os

/// Off-main syntax-highlighting actor wrapping `HighlighterSwift` with a bounded LRU cache
/// and converting AppKit `NSColor`/`NSFont` runs into pure `BYOKChatRendererCore` tokens.
private actor MacHighlighterProvider: HighlightProvider {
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
  private let maxEntries = 256

  func highlight(
    code: String,
    language: String?,
    theme: TranscriptTheme
  ) async -> [HighlightToken]? {
    guard !Task.isCancelled, !code.isEmpty, code.utf16.count <= 64_000 else { return nil }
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
      if let font = attrs[.font] as? NSFont {
        let traits = font.fontDescriptor.symbolicTraits
        if traits.contains(.bold) { style.insert(.bold) }
        if traits.contains(.italic) { style.insert(.italic) }
      }
      if let nsColor = attrs[.foregroundColor] as? NSColor,
        let srgb = nsColor.usingColorSpace(.sRGB)
      {
        tokens.append(
          HighlightToken(
            utf16Location: range.location,
            utf16Length: range.length,
            color: RGBA(
              r: srgb.redComponent,
              g: srgb.greenComponent,
              b: srgb.blueComponent,
              a: srgb.alphaComponent
            ),
            style: style
          )
        )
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

/// Off-main Mermaid diagram rasterizer wrapping `BeautifulMermaid` with bounded LRU caching
/// and `flippedBitmapTransform` so macOS 1.0.4 renders right-side up.
private actor MacMermaidDiagramProvider: DiagramProvider {
  private struct CacheKey: Hashable {
    let source: String
    let themeRevision: UInt64
    let isDark: Bool
  }

  private var cache: [CacheKey: RenderedDiagramImage] = [:]
  private var accessTick: [CacheKey: UInt64] = [:]
  private var tick: UInt64 = 0
  private let maxEntries = 96

  func renderMermaid(
    source: String,
    theme: TranscriptTheme,
    scale: CGFloat
  ) async -> RenderedDiagramImage? {
    guard !Task.isCancelled else { return nil }
    let analysis = MacMermaidDiagramSupport.analyze(source)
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
      background: Self.nsColor(theme.surfaceRGBA),
      foreground: Self.nsColor(theme.textPrimaryRGBA),
      line: nil,
      accent: Self.nsColor(theme.accentRGBA),
      muted: Self.nsColor(theme.textSecondaryRGBA),
      surface: Self.nsColor(theme.codeBackgroundRGBA),
      border: Self.nsColor(theme.borderRGBA)
    )

    guard let positioned = try? MermaidRenderer.layout(analysis.renderSource),
      positioned.width.isFinite,
      positioned.height.isFinite,
      positioned.width > 0,
      positioned.height > 0
    else { return nil }

    let pointSize = CGSize(width: CGFloat(positioned.width), height: CGFloat(positioned.height))
    let maxDimension = max(pointSize.width, pointSize.height)
    let clampedScale = min(max(scale, 1.0), min(3.0, 2400.0 / max(maxDimension, 1)))
    let pixelWidth = max(1, Int((pointSize.width * clampedScale).rounded(.up)))
    let pixelHeight = max(1, Int((pointSize.height * clampedScale).rounded(.up)))
    let bitmapInfo =
      CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let context = CGContext(
      data: nil,
      width: pixelWidth,
      height: pixelHeight,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: bitmapInfo
    ) else { return nil }

    context.setFillColor(theme.surfaceRGBA.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: CGFloat(pixelWidth), height: CGFloat(pixelHeight)))
    context.concatenate(
      MacMermaidDiagramSupport.flippedBitmapTransform(
        pixelHeight: CGFloat(pixelHeight),
        scale: clampedScale
      )
    )

    let renderer = DiagramRenderer(theme: diagramTheme)
    renderer.render(positioned, in: context, bounds: CGRect(origin: .zero, size: pointSize))

    guard !Task.isCancelled, let cgImage = context.makeImage() else { return nil }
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

  private static func nsColor(_ rgba: RGBA) -> NSColor {
    NSColor(srgbRed: rgba.r, green: rgba.g, blue: rgba.b, alpha: rgba.a)
  }
}

/// Off-main image loader & `ImageIO` downsampler for inline Markdown images (`https://`, `data:image/`)
/// and persisted chat attachment thumbnails reusing `MacMarkdownImageSupport` caches.
private actor MacImageRendererProvider: ImageRendererProvider {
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
  private let maxInlineEntries = 96
  private let maxThumbEntries = 160
  private let maxAspectEntries = 512

  nonisolated func setThumbnailLoader(_ loader: ThumbnailLoader?) {
    thumbnailLoaderLock.withLock { $0 = loader }
  }

  func cachedAspectRatio(for urlString: String) async -> CGFloat? {
    guard let url = MacMarkdownImageSupport.resolvedURL(from: urlString) else { return nil }
    return aspectRatios[MacMarkdownImageSupport.cacheKey(for: url)]
  }

  func cachedInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? {
    guard let url = MacMarkdownImageSupport.resolvedURL(from: urlString),
      MacMarkdownImageSupport.isSupportedURL(url)
    else { return nil }

    let baseKey = MacMarkdownImageSupport.cacheKey(for: url)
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
      let url = MacMarkdownImageSupport.resolvedURL(from: urlString),
      MacMarkdownImageSupport.isSupportedURL(url)
    else { return nil }

    let baseKey = MacMarkdownImageSupport.cacheKey(for: url)
    let bucket = max(128, Int(maxPixelSize.rounded()))
    let cacheKey = ImageCacheKey(key: baseKey, maxPixel: bucket)
    if let cached = inlineCache[cacheKey] {
      tick &+= 1
      inlineTicks[cacheKey] = tick
      return cached
    }

    guard let loaded = await MacMarkdownImageSupport.loadBytes(for: url),
      !Task.isCancelled,
      let cgImage = await MacMarkdownImageSupport.decodeCGImage(
        from: loaded.data,
        maxPixelSize: CGFloat(bucket)
      )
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
      let cgImage = await MacMarkdownImageSupport.decodeCGImage(
        from: data,
        maxPixelSize: CGFloat(bucket)
      )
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
}

/// Shared bounded layout engine across all retained macOS conversations in `MacChatPane` and Quick Chat.
@MainActor
enum MacNativeRendererRegistry {
  fileprivate static let sharedImageProvider = MacImageRendererProvider()
  static let sharedLayoutEngine = TranscriptLayoutEngine(
    maxEntries: 3_600,
    highlightProvider: MacHighlighterProvider(),
    diagramProvider: MacMermaidDiagramProvider(),
    imageProvider: sharedImageProvider
  )
}

@MainActor
@Observable
private final class MacSourcesSheetState {
  var sources: [MacAnswerSource] = []
  var isPresented = false
}

@MainActor
@Observable
private final class MacMermaidSheetState {
  var source: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class MacMessageDetailsSheetState {
  var message: ChatMessage?
  var isPresented = false
}

@MainActor
@Observable
private final class MacEditMessageSheetState {
  var message: ChatMessage?
  var isPresented = false
}

@MainActor
@Observable
private final class MacImageSaveSheetState {
  var message: ChatMessage?
  var candidates: [MacResponseImageCandidate] = []
  var isPresented = false
}

@MainActor
@Observable
private final class MacCodeSheetState {
  var language: String?
  var code: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class MacTableSheetState {
  var table: MacParsedMarkdownTable?
  var isPresented = false
}

@MainActor
@Observable
private final class MacInlineImageSheetState {
  var title: String = "Image"
  var image: NSImage?
  var rawData: Data?
  var isPresented = false
}

@MainActor
@Observable
private final class MacAttachmentPreviewState {
  var attachment: ChatAttachment?
  var ownerMessage: ChatMessage?
  var isPresented = false
}

@MainActor
@Observable
private final class MacReasoningSheetState {
  var title: String = "Reasoning"
  var text: String = ""
  var isPresented = false
}

@MainActor
@Observable
private final class MacRegenerateConfirmState {
  var isPresented = false
}

private struct MacNativeTimelineDetailSheet: View {
  let title: String
  let text: String

  @Environment(\.dismiss) private var dismiss
  @Environment(\.macToastCenter) private var toastCenter

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Text(title)
          .font(.headline)
          .lineLimit(1)
        Spacer()
        Button("Copy") {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(text, forType: .string)
          toastCenter?.success("Copied")
        }
        Button("Done") { dismiss() }
          .keyboardShortcut(.cancelAction)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      Divider()
      ScrollView {
        Text(text)
          .font(.system(size: 13.5))
          .lineSpacing(4)
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(18)
      }
    }
    .frame(minWidth: 520, idealWidth: 640, minHeight: 360, idealHeight: 480)
    .background(MacDesignTokens.Colors.canvas)
  }
}

/// AppKit block-virtualized transcript surface hosted inside `MacChatPane` and `MacQuickChatView`.
/// Feeds unwindowed `allMessages` so long conversations exercise full `NSTableView` +
/// `FenwickHeightIndex` virtualization directly, while cancelling background Tier 2 prefetch
/// immediately whenever `isActive == false`.
struct MacNativeTranscriptView: View {
  @Bindable var providers: MacProviderModel
  @Bindable var chats: MacChatSessionModel
  let mcp: MacMCPModel
  let conversationID: ConversationID?
  let initialConversation: ChatConversation?
  let activeProject: ChatProject?
  let bottomSpace: CGFloat
  let isActive: Bool
  let compactLayout: Bool
  let targetOverride: MacChatTarget?
  let navigationTarget: MacTranscriptNavigationTarget?
  let findScrollTarget: MacTranscriptFindScrollTarget?
  let chooseTarget: () -> Void
  let manageProviders: () -> Void
  let openProjects: () -> Void
  let openAnalytics: (() -> Void)?
  let onInitialLayoutReady: () -> Void

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macToastCenter) private var toastCenter
  @Environment(\.macTranscriptFontSize) private var transcriptFontSize
  @Environment(\.macTranscriptFind) private var findContext
  @Environment(MacWorkspaceModel.self) private var workspace
  @State private var retainedConversation: ChatConversation?
  @State private var showJumpToLatest = false
  @State private var scrollToBottomToken = 0
  @State private var dismissedBottomBannerIDs: Set<String> = []
  @State private var regenerateConfirm = MacRegenerateConfirmState()
  @State private var sourcesSheet = MacSourcesSheetState()
  @State private var mermaidSheet = MacMermaidSheetState()
  @State private var detailsSheet = MacMessageDetailsSheetState()
  @State private var editSheet = MacEditMessageSheetState()
  @State private var imageSaveSheet = MacImageSaveSheetState()
  @State private var codeSheet = MacCodeSheetState()
  @State private var tableSheet = MacTableSheetState()
  @State private var inlineImageSheet = MacInlineImageSheetState()
  @State private var attachmentPreviewSheet = MacAttachmentPreviewState()
  @State private var reasoningSheet = MacReasoningSheetState()

  init(
    providers: MacProviderModel,
    chats: MacChatSessionModel,
    mcp: MacMCPModel,
    conversationID: ConversationID?,
    initialConversation: ChatConversation?,
    activeProject: ChatProject? = nil,
    bottomSpace: CGFloat,
    isActive: Bool,
    compactLayout: Bool = false,
    targetOverride: MacChatTarget? = nil,
    navigationTarget: MacTranscriptNavigationTarget? = nil,
    findScrollTarget: MacTranscriptFindScrollTarget? = nil,
    chooseTarget: @escaping () -> Void,
    manageProviders: @escaping () -> Void,
    openProjects: @escaping () -> Void = {},
    openAnalytics: (() -> Void)? = nil,
    onInitialLayoutReady: @escaping () -> Void
  ) {
    _providers = Bindable(wrappedValue: providers)
    _chats = Bindable(wrappedValue: chats)
    self.mcp = mcp
    self.conversationID = conversationID
    self.initialConversation = initialConversation
    self.activeProject = activeProject
    self.bottomSpace = bottomSpace
    self.isActive = isActive
    self.compactLayout = compactLayout
    self.targetOverride = targetOverride
    self.navigationTarget = navigationTarget
    self.findScrollTarget = findScrollTarget
    self.chooseTarget = chooseTarget
    self.manageProviders = manageProviders
    self.openProjects = openProjects
    self.openAnalytics = openAnalytics
    self.onInitialLayoutReady = onInitialLayoutReady
    _retainedConversation = State(initialValue: initialConversation)
  }

  private var conversation: ChatConversation? {
    isActive ? (chats.conversation(conversationID) ?? retainedConversation) : retainedConversation
  }

  private var allMessages: [ChatMessage] {
    conversation?.messages ?? []
  }

  private var mappedMessages: [TranscriptInputMessage] {
    let chatModel = chats
    MacNativeRendererRegistry.sharedImageProvider.setThumbnailLoader { [weak chatModel] id, maxPixelSize in
      guard let chatModel else { return nil }
      return await chatModel.attachmentThumbnail(id, maxPixelSize: maxPixelSize)
    }
    let isGenerating = chats.isGenerating(conversationID)
    let hasConfigIssue = chats.configurationIssue(for: conversationID) != nil
    let isBlockedByStarterQuota: Bool = {
      guard let conversation, StarterPreviewTarget.isStarterConversation(conversation) else {
        return false
      }
      return chats.starterPreview?.canSend == false
    }()
    let expectsReasoning = isActive && chats.target(for: conversationID)?.reasoning?.enabled == true
    let liveTools = chats.activeToolCalls(for: conversationID)
    let waitingApprovalIDs: Set<String> = {
      guard !liveTools.isEmpty, let conversationID else { return [] }
      return Set(mcp.pendingApprovals(for: conversationID).map(\.callID))
    }()
    let latestAssistantID = allMessages.last(where: { $0.role == .assistant })?.id
    let accountsByID = Dictionary(
      providers.accounts.map { ($0.id, $0) },
      uniquingKeysWith: { first, _ in first }
    )

    return allMessages.map { stored in
      let displayed = chats.displayMessage(stored)
      let role: TranscriptRole = displayed.role == .user ? .user : .assistant
      let isStreaming = displayed.status == .pending || displayed.status == .streaming
      let isLatestAssistant = displayed.id == latestAssistantID
      let mappedStatus: TranscriptMessageStatus = switch displayed.status {
      case .pending, .streaming: .streaming
      case .failed: .failed
      case .cancelled: .cancelled
      case .interrupted: .interrupted
      case .complete: .complete
      }

      let errorText: String? = switch displayed.status {
      case .failed:
        displayed.errorDescription ?? "Something went wrong. Try again."
      case .interrupted:
        "Interrupted · partial response preserved"
      default:
        nil
      }

      var renderedMarkdown = displayed.content
      var transcriptSources: [TranscriptCitationSource] = []
      var timeline: TranscriptActivityTimelinePayload?
      var copyableReasoning: String?

      if role == .assistant {
        if let citations = displayed.citations, !citations.isEmpty {
          let merged = MacCitationSupport.mergedSources(
            structuredCitations: citations,
            extractedSources: []
          )
          if !isStreaming {
            renderedMarkdown = MacCitationSupport.annotateInlineCitations(
              in: displayed.content,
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

        let activeToolsForMessage = (isLatestAssistant && isStreaming) ? liveTools : []
        let activeWaiting = activeToolsForMessage.isEmpty ? Set<String>() : waitingApprovalIDs
        timeline = Self.buildTimeline(
          for: displayed,
          isStreaming: isStreaming,
          activeToolCalls: activeToolsForMessage,
          waitingApprovalCallIDs: activeWaiting,
          toolDisplayName: { mcp.toolDisplayName($0) }
        )

        if !isStreaming {
          let combined = MacAssistantActivityTimeline.combinedReasoning(
            rounds: displayed.toolRounds ?? [],
            finalReasoning: displayed.reasoning
          )
          if !combined.isEmpty {
            copyableReasoning = combined
          }
        }
      }

      let isStarterQuotaExhausted =
        StarterPreviewTarget.isStarterQuotaExhausted(displayed) || isBlockedByStarterQuota
      let canRetryThis =
        isActive
        && isLatestAssistant
        && conversationID != nil
        && !isGenerating
        && !isStreaming
        && !hasConfigIssue
        && !isStarterQuotaExhausted
      let showRetry =
        role == .assistant
        && !isStreaming
        && isLatestAssistant
        && !isStarterQuotaExhausted
        && (displayed.status != .failed || !hasConfigIssue)

      let hasText = !displayed.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      let canEdit = role == .user && isActive && conversationID != nil && !isGenerating && hasText
      let hasPotentialImages =
        role == .assistant
        && !isStreaming
        && conversationID != nil
        && (displayed.content.contains("![") || displayed.content.contains("<img") || displayed.content.contains("data:image/"))
      let streamingPlaceholder: String? =
        (role == .assistant
          && isStreaming
          && displayed.content.isEmpty
          && timeline == nil
          && (displayed.attachments?.isEmpty ?? true))
        ? (expectsReasoning ? "Thinking…" : "Generating…")
        : nil

      let mappedAttachments: [TranscriptAttachmentItem] = (displayed.attachments ?? []).map { att in
        TranscriptAttachmentItem(
          id: att.id,
          filename: att.filename,
          mimeType: att.mimeType,
          byteCount: att.byteCount,
          isImage: att.isImage
        )
      }

      return TranscriptInputMessage(
        id: displayed.id.rawValue,
        role: role,
        markdown: renderedMarkdown,
        isStreaming: isStreaming,
        status: mappedStatus,
        errorMessage: errorText,
        errorContext: failureContextLabel(for: displayed, accountsByID: accountsByID),
        activityTimeline: timeline,
        sources: transcriptSources,
        attachments: mappedAttachments,
        showActions: !isStreaming,
        showRetry: showRetry,
        canRegenerate: canRetryThis,
        canEdit: canEdit,
        copyableReasoning: copyableReasoning,
        canSaveToLibrary: role == .assistant && !isStreaming && conversationID != nil,
        canSaveImages: hasPotentialImages,
        attachmentCount: mappedAttachments.count,
        canExportMarkdown: true,
        streamingPlaceholderLabel: streamingPlaceholder,
        modelLabel: displayed.modelID?.rawValue,
        usageLabel: Self.formatUsage(displayed.usage),
        timestampLabel: Self.formatTimestamp(displayed.createdAt)
      )
    }
  }

  private var rendererTheme: TranscriptTheme {
    let hasPro = MacPurchaseStore.manager.hasPro
    let themeID = MacThemeFoundation.store.effectiveThemeID(hasPro: hasPro)
    let appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)

    var hasher = ContentHasher()
    hasher.combine(String(describing: themeID))
    hasher.combine(colorScheme == .dark)
    hasher.combine(Int((transcriptFontSize * 10).rounded()))
    let revision = hasher.finalize()

    let isDark = colorScheme == .dark
    let primary = Self.rgba(from: MacDesignTokens.Colors.textPrimary, appearance: appearance)
    let secondary = Self.rgba(from: MacDesignTokens.Colors.textMuted, appearance: appearance)
    let surface = Self.rgba(from: MacDesignTokens.Colors.surface, appearance: appearance)
    let codeBg = Self.rgba(from: MacDesignTokens.Colors.codeSurface, appearance: appearance)
    let border = Self.rgba(from: MacDesignTokens.Colors.separator, appearance: appearance)
    let accent = Self.rgba(from: MacDesignTokens.Colors.accent, appearance: appearance)

    return TranscriptTheme(
      revision: revision,
      isDark: isDark,
      baseFontSize: transcriptFontSize,
      textPrimaryRGBA: primary,
      textSecondaryRGBA: secondary,
      surfaceRGBA: surface,
      codeBackgroundRGBA: codeBg,
      inlineCodeBackgroundRGBA: primary.withAlpha(isDark ? 0.075 : 0.045),
      borderRGBA: border,
      accentRGBA: accent,
      userBubbleBackgroundRGBA: surface
    )
  }

  var body: some View {
    let chatModel = chats
    let workspaceModel = workspace
    let toast = toastCenter
    let convoID = conversationID
    let sheetState = sourcesSheet
    let zoomState = mermaidSheet
    let detailsState = detailsSheet
    let editState = editSheet
    let imageState = imageSaveSheet
    let codeSheetState = codeSheet
    let tableSheetState = tableSheet
    let inlineImageState = inlineImageSheet
    let attachmentSheetState = attachmentPreviewSheet
    let reasoningState = reasoningSheet
    let regenerateConfirmState = regenerateConfirm
    let messagesByRawID = Dictionary(
      allMessages.map { ($0.id.rawValue, chats.displayMessage($0)) },
      uniquingKeysWith: { _, latest in latest }
    )
    let mcpModel = mcp
    let pendingApprovals: [MCPToolApprovalRequest] =
      convoID.map { mcp.pendingApprovals(for: $0) } ?? []
    let pendingElicitations: [MCPElicitationRequest] =
      convoID.map { mcp.pendingElicitations(for: $0) } ?? []
    let hasActiveInteractions = !pendingApprovals.isEmpty || !pendingElicitations.isEmpty
    let isShowingEmptyState: Bool = if conversationID != nil {
      conversation != nil && allMessages.isEmpty && !hasActiveInteractions
    } else {
      true
    }
    let bottomBanners: [MacConversationBanner] = conversation.map { currentConversation in
      MacConversationBannerBuilder.banners(
        for: currentConversation,
        providers: providers,
        chats: chats,
        isGenerating: chats.isGenerating(conversationID),
        latestMessage: allMessages.last,
        dismissedIDs: dismissedBottomBannerIDs,
        onDismiss: { id in
          dismissedBottomBannerIDs.insert(id)
        },
        chooseTarget: chooseTarget,
        manageProviders: manageProviders,
        openAnalytics: openAnalytics
      )
    } ?? []
    let approvalsByCardID = Dictionary(
      uniqueKeysWithValues: pendingApprovals.map { ("approval-\($0.id)", $0) }
    )
    let elicitationsByCardID = Dictionary(
      uniqueKeysWithValues: pendingElicitations.map { ("elicitation-\($0.id)", $0) }
    )
    let interactiveCards: [TranscriptInteractiveCardDescriptor] = {
      var cards: [TranscriptInteractiveCardDescriptor] =
        pendingApprovals.map { request in
          TranscriptInteractiveCardDescriptor(
            id: "approval-\(request.id)",
            estimatedHeight: 190,
            revision: 1
          )
        }
        + pendingElicitations.map { request in
          let estimated = CGFloat(176 + max(1, request.fields.count) * 64)
          return TranscriptInteractiveCardDescriptor(
            id: "elicitation-\(request.id)",
            estimatedHeight: min(estimated, 440),
            revision: 1
          )
        }
      if !bottomBanners.isEmpty {
        var hasher = ContentHasher()
        hasher.combine(bottomBanners.count)
        for banner in bottomBanners {
          hasher.combine(banner.id)
          hasher.combine(banner.title)
          hasher.combine(banner.description)
          hasher.combine(banner.actions.count)
        }
        cards.append(
          TranscriptInteractiveCardDescriptor(
            id: "bottom-banners",
            estimatedHeight: 108,
            revision: hasher.finalize()
          )
        )
      }
      return cards
    }()

    ZStack(alignment: .bottom) {
      if isShowingEmptyState {
        MacTranscriptEmptyStateView(
          providers: providers,
          chats: chats,
          conversationID: conversationID,
          conversation: conversation,
          activeProject: activeProject,
          targetOverride: targetOverride,
          compactLayout: compactLayout,
          bottomSpace: bottomSpace,
          chooseTarget: chooseTarget,
          manageProviders: manageProviders,
          openProjects: openProjects
        )
        .onAppear {
          onInitialLayoutReady()
        }
        .task(id: isActive) {
          if isActive {
            onInitialLayoutReady()
          }
        }
      } else if conversation == nil {
        ScrollView {
          MacTranscriptSkeletonContent()
            .frame(maxWidth: MacDesignTokens.Layout.transcriptMaximumWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, compactLayout ? 14 : MacDesignTokens.Spacing.large)
            .padding(.top, 12)
        }
        .onAppear {
          onInitialLayoutReady()
        }
      } else {
        NativeTranscriptAppKitView(
          messages: mappedMessages,
          interactiveCards: interactiveCards,
          interactiveCardViewBuilder: { cardID in
            if let request = approvalsByCardID[cardID] {
              return AnyView(
                MacMCPApprovalCard(request: request) { decision in
                  Task { await mcpModel.resolveApproval(request.id, decision: decision) }
                }
              )
            }
            if let request = elicitationsByCardID[cardID] {
              return AnyView(
                MacMCPElicitationCard(request: request) { decision in
                  Task { await mcpModel.resolveElicitation(request.id, decision: decision) }
                }
              )
            }
            if cardID == "bottom-banners", !bottomBanners.isEmpty {
              return AnyView(MacBottomBannerView(banners: bottomBanners))
            }
            return nil
          },
          theme: rendererTheme,
          layoutEngine: MacNativeRendererRegistry.sharedLayoutEngine,
          bottomInset: bottomSpace,
          maxContentWidth: MacDesignTokens.Layout.transcriptMaximumWidth,
          isActive: isActive,
          scrollToBottomToken: scrollToBottomToken,
          scrollToBottomAnimated: true,
          searchState: TranscriptSearchState(
            query: isActive ? findContext.query : "",
            activeMessageID: isActive ? findContext.activeMessageID?.rawValue : nil,
            activeOccurrenceInMessage: isActive ? findContext.activeOccurrenceInMessage : nil
          ),
          scrollTarget: resolvedScrollTarget,
          interaction: TranscriptInteraction(
            onOpenURL: { url in
              NSWorkspace.shared.open(url)
            },
            onCopyCode: { _ in },
            onExpandCode: { language, code in
              codeSheetState.language = language
              codeSheetState.code = code
              codeSheetState.isPresented = true
            },
            onCopyTable: { _ in
              toast?.success("Copied")
            },
            onExpandTable: { markdown in
              let parsed = MacAnswerContentParser.parse(markdown)
              for block in parsed {
                if case .table(let table) = block {
                  tableSheetState.table = table
                  tableSheetState.isPresented = true
                  return
                }
              }
            },
            onCopyMath: { _ in },
            onExpandMermaid: { source in
              zoomState.source = source
              zoomState.isPresented = true
            },
            onCopyMessage: { _, _ in },
            onRegenerateMessage: { _ in
              guard let convoID else { return }
              if chatModel.latestAssistantRequiresRegenerationConfirmation(convoID) {
                regenerateConfirmState.isPresented = true
              } else {
                Task { @MainActor in
                  _ = await chatModel.regenerate(
                    conversationID: convoID,
                    confirmingUncertainCompletion: false
                  )
                }
              }
            },
            onEditMessage: { messageID in
              guard let msg = messagesByRawID[messageID] else { return }
              editState.message = msg
              editState.isPresented = true
            },
            onOpenSources: { _, sources in
              let mapped = sources.compactMap { src -> MacAnswerSource? in
                guard let url = URL(string: src.url) else { return nil }
                return MacAnswerSource(
                  url: url,
                  title: src.title,
                  snippet: src.snippet,
                  isProviderCitation: src.isProviderCitation
                )
              }
              guard !mapped.isEmpty else { return }
              sheetState.sources = mapped
              sheetState.isPresented = true
            },
            onCopyReasoning: { _ in
              toast?.success("Reasoning copied")
            },
            onShowMessageInfo: { messageID in
              guard let msg = messagesByRawID[messageID] else { return }
              detailsState.message = msg
              detailsState.isPresented = true
            },
            onSaveMessageToLibrary: { messageID in
              guard let convoID, let msg = messagesByRawID[messageID],
                !msg.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              else { return }
              Task { @MainActor in
                let ok = await workspaceModel.saveResponseToLibrary(
                  msg.content,
                  conversationID: convoID,
                  messageID: msg.id,
                  createdAt: msg.createdAt,
                  conversationTitle: chatModel.summary(convoID)?.title
                )
                if ok {
                  toast?.success(workspaceModel.statusMessage ?? "Saved response to Library")
                } else if let error = workspaceModel.consumeErrorMessage() {
                  chatModel.errorMessage = error
                }
              }
            },
            onSaveMessageImages: { messageID in
              guard let msg = messagesByRawID[messageID] else { return }
              let candidates = MacResponseImageScanner.imageCandidates(in: msg.content)
              guard !candidates.isEmpty else {
                toast?.warning("No savable images found")
                return
              }
              imageState.message = msg
              imageState.candidates = candidates
              imageState.isPresented = true
            },
            onSaveMessageAttachments: { messageID in
              guard let convoID, let msg = messagesByRawID[messageID],
                let items = msg.attachments, !items.isEmpty
              else { return }
              Task { @MainActor in
                var savedCount = 0
                var firstError: String?
                for attachment in items {
                  let ok = await workspaceModel.saveStoredAttachmentToLibrary(
                    attachment,
                    conversationID: convoID,
                    messageID: msg.id
                  )
                  if ok {
                    savedCount += 1
                  } else if firstError == nil {
                    firstError = workspaceModel.consumeErrorMessage()
                  }
                }
                if let firstError {
                  chatModel.errorMessage = firstError
                } else if savedCount == 1 {
                  toast?.success(workspaceModel.statusMessage ?? "Saved attachment to Library")
                } else if savedCount > 1 {
                  toast?.success("Saved \(savedCount) attachments to Library")
                }
              }
            },
            onExportMessageMarkdown: { messageID in
              guard let msg = messagesByRawID[messageID], !msg.content.isEmpty else { return }
              let content = msg.content
              let suggestedName = MacMessageExportSupport.filename(
                for: msg,
                conversationTitle: chatModel.summary(convoID)?.title
              )
              Task { @MainActor in
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.markdown, .plainText]
                panel.canCreateDirectories = true
                panel.isExtensionHidden = false
                panel.nameFieldStringValue = suggestedName

                let response: NSApplication.ModalResponse
                if let window = NSApp.keyWindow {
                  response = await panel.beginSheetModal(for: window)
                } else {
                  response = panel.runModal()
                }
                guard response == .OK, let url = panel.url else { return }

                do {
                  try content.write(to: url, atomically: true, encoding: .utf8)
                  toast?.success("Exported \"\(url.lastPathComponent)\"")
                } catch {
                  MacAppAnalytics.reportError(
                    operation: "msg_export",
                    component: "chat",
                    error: error
                  )
                  chatModel.errorMessage = error.localizedDescription
                }
              }
            },
            onOpenInlineImage: { urlString, altText in
              guard let url = MacMarkdownImageSupport.resolvedURL(from: urlString),
                MacMarkdownImageSupport.isSupportedURL(url)
              else {
                return
              }
              Task { @MainActor in
                guard let loaded = await MacMarkdownImageSupport.loadBytes(for: url),
                  let nsImage = NSImage(data: loaded.data)
                else {
                  toast?.warning("Image unavailable")
                  return
                }
                inlineImageState.title = (altText?.isEmpty == false) ? altText! : loaded.filename
                inlineImageState.image = nsImage
                inlineImageState.rawData = loaded.data
                inlineImageState.isPresented = true
              }
            },
            onCopyInlineImage: { urlString in
              guard let url = MacMarkdownImageSupport.resolvedURL(from: urlString),
                MacMarkdownImageSupport.isSupportedURL(url)
              else {
                return
              }
              Task { @MainActor in
                guard let loaded = await MacMarkdownImageSupport.loadBytes(for: url),
                  let nsImage = NSImage(data: loaded.data)
                else {
                  toast?.warning("Image unavailable")
                  return
                }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.writeObjects([nsImage])
                toast?.success("Copied image")
              }
            },
            onSaveInlineImage: { urlString in
              guard let url = MacMarkdownImageSupport.resolvedURL(from: urlString),
                MacMarkdownImageSupport.isSupportedURL(url)
              else {
                return
              }
              Task { @MainActor in
                guard let loaded = await MacMarkdownImageSupport.loadBytes(for: url) else {
                  toast?.warning("Image unavailable")
                  return
                }
                let panel = NSSavePanel()
                panel.canCreateDirectories = true
                panel.isExtensionHidden = false
                panel.nameFieldStringValue = loaded.filename

                let response: NSApplication.ModalResponse
                if let window = NSApp.keyWindow {
                  response = await panel.beginSheetModal(for: window)
                } else {
                  response = panel.runModal()
                }
                guard response == .OK, let targetURL = panel.url else { return }
                do {
                  try loaded.data.write(to: targetURL, options: .atomic)
                  toast?.success("Saved \"\(targetURL.lastPathComponent)\"")
                } catch {
                  chatModel.errorMessage = error.localizedDescription
                }
              }
            },
            onOpenAttachment: { messageID, attachmentID in
              guard let msg = messagesByRawID[messageID],
                let attachment = msg.attachments?.first(where: { $0.id == attachmentID })
              else { return }
              attachmentSheetState.attachment = attachment
              attachmentSheetState.ownerMessage = msg
              attachmentSheetState.isPresented = true
            },
            onSaveAttachmentToLibrary: { messageID, attachmentID in
              guard let convoID, let msg = messagesByRawID[messageID],
                let attachment = msg.attachments?.first(where: { $0.id == attachmentID })
              else { return }
              Task { @MainActor in
                let ok = await workspaceModel.saveStoredAttachmentToLibrary(
                  attachment,
                  conversationID: convoID,
                  messageID: msg.id
                )
                if ok {
                  toast?.success(workspaceModel.statusMessage ?? "Saved attachment to Library")
                } else if let error = workspaceModel.consumeErrorMessage() {
                  chatModel.errorMessage = error
                }
              }
            },
            onExpandReasoning: { title, text in
              reasoningState.title = title
              reasoningState.text = text
              reasoningState.isPresented = true
            }
          ),
          onScrollStateChange: { isNearBottom, _ in
            let shouldShow = !isNearBottom
            if showJumpToLatest != shouldShow {
              showJumpToLatest = shouldShow
            }
          },
          onInitialLayoutReady: onInitialLayoutReady
        )
      }

      if isActive, conversationID != nil, !allMessages.isEmpty, showJumpToLatest {
        MacFloatingScrollToBottomButton {
          showJumpToLatest = false
          scrollToBottomToken &+= 1
        }
        .frame(width: 44, height: 44)
        .padding(.bottom, bottomSpace)
        .zIndex(10)
      }
    }
    .sheet(isPresented: $sourcesSheet.isPresented) {
      MacAnswerSourcesPopover(
        sources: sourcesSheet.sources,
        onDismiss: { sourcesSheet.isPresented = false }
      )
    }
    .sheet(isPresented: $mermaidSheet.isPresented) {
      MacFullScreenMermaidView(
        source: mermaidSheet.source,
        analysis: MacMermaidDiagramSupport.analyze(mermaidSheet.source)
      )
    }
    .sheet(isPresented: $detailsSheet.isPresented) {
      if let message = detailsSheet.message {
        MacMessageDetailsView(
          message: message,
          providers: providers,
          conversation: conversation,
          toolDisplayName: mcp.toolDisplayName
        )
      }
    }
    .sheet(isPresented: $editSheet.isPresented) {
      if let conversationID, let message = editSheet.message {
        MacEditAndResendView(
          chats: chats,
          conversationID: conversationID,
          original: message.content,
          chooseTarget: chooseTarget,
          manageProviders: manageProviders,
          save: { value in
            await chats.editAndResend(
              conversationID: conversationID,
              messageID: message.id,
              text: value
            )
          }
        )
      }
    }
    .sheet(isPresented: $imageSaveSheet.isPresented) {
      if let conversationID, let message = imageSaveSheet.message {
        MacResponseImageSaveSheet(
          candidates: imageSaveSheet.candidates,
          conversationID: conversationID,
          messageID: message.id,
          workspace: workspace
        ) { savedCount in
          guard savedCount > 0 else { return }
          toastCenter?.success(
            savedCount == 1
              ? "Saved 1 image to Library"
              : "Saved \(savedCount) images to Library"
          )
        }
      }
    }
    .sheet(isPresented: $codeSheet.isPresented) {
      MacFullScreenCodeView(
        language: codeSheet.language,
        content: codeSheet.code
      )
    }
    .sheet(isPresented: $tableSheet.isPresented) {
      if let table = tableSheet.table {
        MacFullScreenTableView(table: table)
      }
    }
    .sheet(isPresented: $inlineImageSheet.isPresented) {
      if let image = inlineImageSheet.image {
        MacZoomableImageSheet(
          title: inlineImageSheet.title,
          image: image,
          rawData: inlineImageSheet.rawData
        )
      }
    }
    .sheet(isPresented: $attachmentPreviewSheet.isPresented) {
      if let attachment = attachmentPreviewSheet.attachment,
        let owner = attachmentPreviewSheet.ownerMessage
      {
        let isStreamingOwner = owner.status == .pending || owner.status == .streaming
        MacAttachmentPreviewSheet(
          attachment: attachment,
          loadData: { id in
            await chats.attachmentData(id)
          },
          saveToLibrary: (conversationID != nil && !isStreamingOwner)
            ? {
              guard let conversationID else { return nil }
              let ok = await workspace.saveStoredAttachmentToLibrary(
                attachment,
                conversationID: conversationID,
                messageID: owner.id
              )
              if ok { return nil }
              return workspace.consumeErrorMessage() ?? "Could not save attachment to Library."
            }
            : nil
        )
      }
    }
    .sheet(isPresented: $reasoningSheet.isPresented) {
      MacNativeTimelineDetailSheet(
        title: reasoningSheet.title,
        text: reasoningSheet.text
      )
    }
    .confirmationDialog(
      "Regenerate this response?",
      isPresented: $regenerateConfirm.isPresented,
      titleVisibility: .visible
    ) {
      Button("Regenerate") {
        guard let convoID = conversationID else { return }
        Task { @MainActor in
          _ = await chats.regenerate(
            conversationID: convoID,
            confirmingUncertainCompletion: true
          )
        }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("The provider may have completed the previous request even though BYOK Chat could not confirm it. Regenerating can create another billable response.")
    }
    .onChange(of: conversationID) { _, _ in
      dismissedBottomBannerIDs = []
    }
    .onChange(of: chats.conversation(conversationID), initial: true) { _, updated in
      if isActive, let updated {
        retainedConversation = updated
      }
    }
  }

  private var resolvedScrollTarget: TranscriptScrollTarget? {
    if isActive, let findTarget = findScrollTarget, findContext.isActive {
      let occ = (findContext.activeMessageID == findTarget.messageID)
        ? (findContext.activeOccurrenceInMessage ?? 0)
        : 0
      return TranscriptScrollTarget(
        token: "find-\(findTarget.token.uuidString)",
        kind: .findMatch(
          messageID: findTarget.messageID.rawValue,
          query: findContext.query,
          occurrenceInMessage: occ
        ),
        animated: false
      )
    }
    if let nav = navigationTarget,
      nav.request.conversationID == conversationID
    {
      return TranscriptScrollTarget(
        token: "nav-\(nav.token.uuidString)",
        kind: .message(messageID: nav.request.messageID.rawValue),
        animated: false
      )
    }
    return nil
  }

  private func failureContextLabel(
    for message: ChatMessage,
    accountsByID: [ProviderAccountID: ProviderAccount]
  ) -> String? {
    guard message.status == .failed, message.failureOrigin == .remote else { return nil }

    var parts: [String] = []
    if let accountID = message.accountID, let account = accountsByID[accountID] {
      if providers.accounts.filter({ $0.providerID == account.providerID }).count > 1 {
        parts.append(account.label)
      }
      parts.append(
        providers.provider(for: account.providerID)?.displayName ?? account.providerID.rawValue
      )
      if let modelID = message.modelID {
        let modelName = providers.modelRecord(for: account.id, modelID: modelID)?.model.displayName
        parts.append(modelName ?? modelID.rawValue)
      }
    } else {
      if let providerID = message.providerID {
        parts.append(providers.provider(for: providerID)?.displayName ?? providerID.rawValue)
      }
      if let modelID = message.modelID {
        parts.append(modelID.rawValue)
      }
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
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

  private static func rgba(from color: Color, appearance: NSAppearance?) -> RGBA {
    var result = RGBA(r: 0.5, g: 0.5, b: 0.5, a: 1)
    let resolve = {
      let nsColor = NSColor(color)
      if let srgb = nsColor.usingColorSpace(.sRGB) {
        result = RGBA(
          r: srgb.redComponent,
          g: srgb.greenComponent,
          b: srgb.blueComponent,
          a: srgb.alphaComponent
        )
      }
    }
    if let appearance {
      appearance.performAsCurrentDrawingAppearance(resolve)
    } else {
      resolve()
    }
    return result
  }
}

/// AppKit-backed host for the floating scroll-to-bottom button so clicks are always
/// captured above `NativeTranscriptAppKitView`'s `NSScrollView`/`NSTableView` instead
/// of falling through to the underlying cells.
@MainActor
private struct MacFloatingScrollToBottomButton: NSViewRepresentable {
  let action: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(action: action)
  }

  func makeNSView(context: Context) -> MacFloatingScrollToBottomContainerView {
    let container = MacFloatingScrollToBottomContainerView(
      frame: NSRect(x: 0, y: 0, width: 44, height: 44)
    )
    container.onClick = { [weak coordinator = context.coordinator] in
      coordinator?.action()
    }
    return container
  }

  func updateNSView(_ nsView: MacFloatingScrollToBottomContainerView, context: Context) {
    context.coordinator.action = action
  }

  @MainActor
  final class Coordinator {
    var action: () -> Void

    init(action: @escaping () -> Void) {
      self.action = action
    }
  }
}

@MainActor
private final class MacFloatingScrollToBottomContainerView: NSView {
  var onClick: (() -> Void)?

  private let hostingView: NSHostingView<AnyView>
  private let clickButton = NSButton(frame: .zero)

  override init(frame frameRect: NSRect) {
    self.hostingView = NSHostingView(
      rootView: AnyView(
        Image(systemName: "arrow.down")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(.secondary)
          .frame(width: 32, height: 32)
          .background(.ultraThinMaterial, in: Circle())
          .overlay(Circle().stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
          .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
          .frame(width: 44, height: 44)
          .allowsHitTesting(false)
      )
    )
    super.init(frame: frameRect)
    wantsLayer = true

    hostingView.translatesAutoresizingMaskIntoConstraints = false
    addSubview(hostingView)

    clickButton.title = ""
    clickButton.isBordered = false
    clickButton.isTransparent = true
    clickButton.setButtonType(.momentaryChange)
    clickButton.focusRingType = .none
    clickButton.toolTip = "Scroll to bottom of chat"
    clickButton.setAccessibilityLabel("Scroll to bottom of chat")
    clickButton.target = self
    clickButton.action = #selector(handleClick)
    clickButton.translatesAutoresizingMaskIntoConstraints = false
    addSubview(clickButton)

    NSLayoutConstraint.activate([
      hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
      hostingView.trailingAnchor.constraint(equalTo: trailingAnchor),
      hostingView.topAnchor.constraint(equalTo: topAnchor),
      hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
      clickButton.leadingAnchor.constraint(equalTo: leadingAnchor),
      clickButton.trailingAnchor.constraint(equalTo: trailingAnchor),
      clickButton.topAnchor.constraint(equalTo: topAnchor),
      clickButton.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var intrinsicContentSize: NSSize {
    NSSize(width: 44, height: 44)
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(bounds, cursor: .arrow)
  }

  @objc private func handleClick() {
    onClick?()
  }
}

#if DEBUG
/// `#if DEBUG` Developer Tools tab on macOS for seeding the 200-message stress-test chat
/// and inspecting live layout engine cache stats.
@MainActor
struct MacNativeRendererDevTab: View {
  let model: MacAppModel

  @State private var stats: LayoutEngineStatistics?
  @State private var isWorking = false
  @State private var statusMessage: String?
  @State private var errorMessage: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        GroupBox("200-Message Stress Test Fixture") {
          VStack(alignment: .leading, spacing: 10) {
            Text("Seeds (or replaces by title) \"\(TranscriptStressFixture.stressConversationTitle)\" containing 200 messages (1,100+ flattened blocks: prose, code blocks, multi-column tables, inline & display SwaTex math) without disturbing existing chats or API keys.")
              .font(.caption)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)

            HStack(spacing: 10) {
              Button("Seed 200-Message Stress Chat", systemImage: "bolt.horizontal.fill") {
                Task { await seedStressConversation() }
              }
              .buttonStyle(MacActionButtonStyle(.primary))
              .disabled(isWorking || model.coreServices == nil)

              if isWorking {
                ProgressView()
                  .controlSize(.small)
              }
              Spacer()
            }

            if let statusMessage {
              Text(statusMessage)
                .font(.caption)
                .foregroundStyle(MacDesignTokens.Colors.accent)
            }
            if let errorMessage {
              Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
            }
          }
          .padding(8)
          .frame(maxWidth: .infinity, alignment: .leading)
        }

        GroupBox("TranscriptLayoutEngine Cache & Timing") {
          VStack(alignment: .leading, spacing: 8) {
            if let stats {
              LabeledContent("Cached Blocks", value: "\(stats.cacheEntryCount) / \(stats.cacheCapacity)")
              LabeledContent("Cache Hits", value: stats.cacheHits.formatted())
              LabeledContent("Cache Misses", value: stats.cacheMisses.formatted())
              LabeledContent("Hit Rate", value: String(format: "%.1f%%", stats.hitRate * 100))
              LabeledContent(
                "Last Batch",
                value: String(
                  format: "%.2f ms (%d blocks)",
                  stats.lastBatchDurationMilliseconds,
                  stats.lastBatchBlockCount
                )
              )
            } else {
              Text("No layout statistics recorded yet.")
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
            }

            HStack(spacing: 10) {
              Button("Refresh Stats", systemImage: "arrow.clockwise") {
                Task { await refreshStats() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))

              Button("Clear Layout Cache", systemImage: "trash", role: .destructive) {
                Task {
                  await MacNativeRendererRegistry.sharedLayoutEngine.clearCache()
                  await refreshStats()
                  statusMessage = "Cleared shared TranscriptLayoutEngine cache."
                }
              }
              .buttonStyle(MacActionButtonStyle(.destructive))
            }
            .padding(.top, 4)
          }
          .padding(8)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .padding(4)
    }
    .task {
      await refreshStats()
    }
  }

  private func refreshStats() async {
    stats = await MacNativeRendererRegistry.sharedLayoutEngine.statistics()
  }

  private func seedStressConversation() async {
    guard let services = model.coreServices else { return }
    isWorking = true
    statusMessage = nil
    errorMessage = nil
    defer { isWorking = false }

    do {
      let existing = await services.conversationStore.conversationSummaries()
      for summary in existing where summary.title == TranscriptStressFixture.stressConversationTitle {
        try await services.conversationStore.deleteConversation(summary.id)
      }

      let target = resolvedTarget()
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
      let saved = try await services.conversationStore.saveConversation(conversation)
      try await model.reloadAfterDataMutation()
      await model.chats?.reconcileSearchIndex()
      await model.chats?.loadConversation(saved.id)
      statusMessage = "Seeded \(chatMessages.count) messages (\(flattenedCount) blocks) into \"\(TranscriptStressFixture.stressConversationTitle)\"."
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func resolvedTarget() -> (providerID: ProviderID, accountID: ProviderAccountID, modelID: ModelID) {
    if let providers = model.providers {
      if let preferred = providers.preferredTarget(),
        let account = providers.account(preferred.accountID)
      {
        return (account.providerID, account.id, preferred.modelID)
      }
      if let first = providers.accounts.first {
        let modelID = first.defaultModelID
          ?? providers.models(for: first.id).first?.model.id
          ?? ModelID(rawValue: "claude-sonnet-4-5")
        return (first.providerID, first.id, modelID)
      }
    }
    return (
      BuiltInProviders.anthropicID,
      ProviderAccountID(rawValue: "seed-debug-account"),
      ModelID(rawValue: "claude-sonnet-4-5")
    )
  }
}
#endif
