import AppFoundation
import BYOKchatProviderCore
import Foundation
import SwiftUI
import UIKit

struct ChatConversationBanner: Identifiable {
  struct Action: Identifiable {
    let id: String
    let title: String
    let handler: () -> Void

    init(id: String? = nil, title: String, handler: @escaping () -> Void) {
      self.id = id ?? title
      self.title = title
      self.handler = handler
    }
  }

  let id: String
  let title: String
  let description: String
  let actions: [Action]
  let onDismiss: (() -> Void)?

  init(
    id: String,
    title: String,
    description: String,
    actions: [Action] = [],
    onDismiss: (() -> Void)? = nil
  ) {
    self.id = id
    self.title = title
    self.description = description
    self.actions = actions
    self.onDismiss = onDismiss
  }
}

/// Subtle, borderless conversation banner attached below the last message.
/// Supports multiple prioritized notices in a single slot via a compact `1 / N` switcher.
struct ChatBottomBannerView: View {
  let banners: [ChatConversationBanner]
  var horizontalInset: CGFloat = 16

  @Environment(\.appFoundationTheme) private var theme
  @State private var selectedID: String?

  private var resolvedIndex: Int {
    guard !banners.isEmpty else { return 0 }
    if let selectedID, let index = banners.firstIndex(where: { $0.id == selectedID }) {
      return index
    }
    return 0
  }

  var body: some View {
    if !banners.isEmpty {
      let index = resolvedIndex
      let banner = banners[index]

      VStack(alignment: .leading, spacing: 0) {
        Rectangle()
          .fill(theme.borderColor.opacity(0.75))
          .frame(height: 0.5)
          .padding(.horizontal, horizontalInset)
          .padding(.bottom, 14)

        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .center, spacing: 8) {
            Text(banner.title)
              .font(.system(size: 14.5, weight: .semibold))
              .foregroundStyle(theme.primaryForegroundColor)
              .lineLimit(2)

            Spacer(minLength: 8)

            if banners.count > 1 {
              pagerControls(index: index)
            }

            if let onDismiss = banner.onDismiss {
              Button(action: onDismiss) {
                Image(systemName: "xmark")
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(theme.secondaryForegroundColor)
                  .frame(width: 26, height: 26)
                  .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel("Dismiss")
            }
          }

          Text(banner.description)
            .font(.system(size: 13.5))
            .foregroundStyle(theme.secondaryForegroundColor)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, horizontalInset)

        if !banner.actions.isEmpty {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .center, spacing: 8) {
              ForEach(Array(banner.actions.enumerated()), id: \.element.id) { offset, action in
                if offset == 0 {
                  Button(action: action.handler) {
                    Text(action.title)
                      .font(.system(size: 13, weight: .semibold))
                      .lineLimit(1)
                      .padding(.horizontal, 6)
                      .padding(.vertical, 2)
                  }
                  .buttonStyle(.borderedProminent)
                  .buttonBorderShape(.capsule)
                  .controlSize(.small)
                  .tint(theme.accentColor)
                  .fixedSize(horizontal: true, vertical: false)
                } else {
                  Button(action: action.handler) {
                    Text(action.title)
                      .font(.system(size: 13, weight: .medium))
                      .lineLimit(1)
                      .foregroundStyle(theme.primaryForegroundColor)
                      .padding(.horizontal, 13)
                      .padding(.vertical, 7)
                      .background(theme.surfaceColor, in: Capsule())
                      .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.6))
                  }
                  .buttonStyle(.plain)
                  .fixedSize(horizontal: true, vertical: false)
                }
              }
            }
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 2)
          }
          .padding(.top, 10)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .animation(.easeInOut(duration: 0.16), value: banner.id)
      .onChange(of: banners.map(\.id)) { _, ids in
        if let selectedID, !ids.contains(selectedID) {
          self.selectedID = ids.first
        }
      }
      .accessibilityElement(children: .contain)
    }
  }

  private func pagerControls(index: Int) -> some View {
    let canGoPrevious = index > 0
    let canGoNext = index + 1 < banners.count

    return HStack(spacing: 2) {
      Text("\(index + 1) / \(banners.count)")
        .font(.system(size: 12, weight: .medium).monospacedDigit())
        .foregroundStyle(theme.secondaryForegroundColor)
        .padding(.trailing, 2)

      Button {
        guard canGoPrevious else { return }
        selectedID = banners[index - 1].id
      } label: {
        Image(systemName: "chevron.left")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(!canGoPrevious)
      .opacity(canGoPrevious ? 1 : 0.3)
      .accessibilityLabel("Previous notice")

      Button {
        guard canGoNext else { return }
        selectedID = banners[index + 1].id
      } label: {
        Image(systemName: "chevron.right")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(!canGoNext)
      .opacity(canGoNext ? 1 : 0.3)
      .accessibilityLabel("Next notice")
    }
  }
}

enum ChatAttachmentPresentation {
  case composer
  case message
  /// Tiles rendered inside a merged user-message bubble.
  case bubble

  var imageWidth: CGFloat {
    switch self {
    case .composer: 104
    case .message, .bubble: 112
    }
  }

  var imageHeight: CGFloat {
    switch self {
    case .composer: 86
    case .message, .bubble: 112
    }
  }

  var railHeight: CGFloat {
    switch self {
    case .composer: imageHeight + 8
    case .message, .bubble: imageHeight
    }
  }

  var fileWidth: CGFloat {
    switch self {
    case .composer: 122
    case .message, .bubble: 132
    }
  }

  var cornerRadius: CGFloat {
    switch self {
    case .composer: 16
    case .message: 20
    case .bubble: 14
    }
  }
}

struct ChatAttachmentStrip: View {
  let attachments: [ChatAttachment]
  var presentation: ChatAttachmentPresentation = .message
  var removeAttachment: ((String) -> Void)?
  var takePhoto: (() -> Void)? = nil
  var pickPhoto: (() -> Void)?
  var pickFile: (() -> Void)?
  var pickFromLibrary: (() -> Void)? = nil
  var projectFiles: [ProjectFile] = []
  var attachProjectFile: ((ProjectFile) -> Void)? = nil
  var maxAttachments: Int = ChatComposerLayoutPolicy.maxAttachmentCount
  var isImportingAttachments: Bool = false
  /// Message-surface hook adding a Library reference to an already-stored
  /// file (+1, no byte copy). Nil hides the tile menu.
  var saveToLibrary: ((ChatAttachment) -> Void)? = nil
  /// Async byte/thumbnail access for already-persisted attachments (the
  /// remote-image model: tiles fetch on demand). Composer tiles hold fresh
  /// in-memory bytes and can render without it.
  var loadThumbnail: ((String, CGFloat) async -> Data?)? = nil
  /// Tap handler for previewing sent/received attachments in full screen or QuickLook.
  var onOpenAttachment: ((ChatAttachment) -> Void)? = nil

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    if hugsContent {
      tileList
        .frame(height: presentation.railHeight)
        .fixedSize(horizontal: false, vertical: true)
    } else {
      ScrollView(.horizontal) {
        tileList
          .padding(.vertical, presentation == .composer ? 4 : 0)
      }
      .frame(height: presentation.railHeight)
      .fixedSize(horizontal: false, vertical: true)
      .scrollIndicators(.hidden)
      // Keep tiles clipped inside the merged bubble instead of bleeding past
      // its edges while rubber-banding.
      .scrollClipDisabled(presentation != .bubble)
    }
  }

  private var hugsContent: Bool {
    guard presentation == .bubble, !attachments.isEmpty else { return false }
    let gaps = CGFloat(10 * (attachments.count - 1))
    let tiles = attachments.reduce(CGFloat(0)) {
      $0 + ($1.isImage ? presentation.imageWidth : presentation.fileWidth)
    }
    return tiles + gaps <= 240
  }

  private var tileList: some View {
    LazyHStack(spacing: 10) {
      ForEach(attachments) { attachment in
        attachmentView(attachment)
      }

      if presentation == .composer,
        attachments.count < maxAttachments,
        let pickPhoto,
        let pickFile
      {
        addAttachmentTile(pickPhoto: pickPhoto, pickFile: pickFile)
      }
    }
  }

  @ViewBuilder
  private func attachmentView(_ attachment: ChatAttachment) -> some View {
    ZStack(alignment: .topTrailing) {
      if presentation != .composer, let onOpenAttachment {
        Button {
          onOpenAttachment(attachment)
        } label: {
          attachmentTileBody(attachment)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Double tap to preview")
      } else {
        attachmentTileBody(attachment)
      }

      if let removeAttachment {
        Button {
          removeAttachment(attachment.id)
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 27, height: 27)
            .background(.black.opacity(0.62), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.32), lineWidth: 0.5))
            .padding(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(attachment.filename)")
      }
    }
    .contextMenu { tileContextItems(for: attachment) }
  }

  @ViewBuilder
  private func attachmentTileBody(_ attachment: ChatAttachment) -> some View {
    if attachment.isImage {
      AsyncAttachmentThumbnail(
        attachment: attachment,
        sideLength: presentation.imageWidth,
        height: presentation.imageHeight,
        cornerRadius: presentation.cornerRadius,
        loadThumbnail: loadThumbnail
      )
      .accessibilityLabel("Image attachment \(attachment.filename)")
    } else {
      fileTile(attachment)
    }
  }

  @ViewBuilder
  private func tileContextItems(for attachment: ChatAttachment) -> some View {
    if presentation == .composer, let removeAttachment {
      Button(role: .destructive) {
        removeAttachment(attachment.id)
      } label: {
        Label("Remove", systemImage: "trash")
      }
    } else if presentation == .message || presentation == .bubble, let saveToLibrary {
      Button {
        saveToLibrary(attachment)
      } label: {
        Label("Save to Library", systemImage: "books.vertical")
      }
    }
  }

  private func fileTile(_ attachment: ChatAttachment) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      Image(systemName: fileSymbol(for: attachment))
        .font(.system(size: presentation == .composer ? 22 : 25, weight: .semibold))
        .foregroundStyle(theme.accentColor)

      Spacer(minLength: 0)

      Text(attachment.filename)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(theme.primaryForegroundColor)
        .lineLimit(2)

      Text(ByteCountFormatter.string(fromByteCount: Int64(attachment.byteCount), countStyle: .file))
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .padding(11)
    .frame(
      width: presentation.fileWidth,
      height: presentation.imageHeight,
      alignment: .leading
    )
    .background(theme.surfaceColor, in: tileShape)
    .overlay(tileShape.stroke(theme.borderColor, lineWidth: 0.75))
    .accessibilityElement(children: .combine)
  }

  private func addAttachmentTile(
    pickPhoto: @escaping () -> Void,
    pickFile: @escaping () -> Void
  ) -> some View {
    Menu {
      if let takePhoto {
        Button("Camera", systemImage: "camera", action: takePhoto)
      }
      Button("Photo", systemImage: "photo", action: pickPhoto)
      Button("File", systemImage: "doc", action: pickFile)
      if let pickFromLibrary {
        Button("From Library", systemImage: "books.vertical", action: pickFromLibrary)
      }
      if !projectFiles.isEmpty, let attachProjectFile {
        let attachedIDs = Set(attachments.map(\.id))
        Menu("Project Files", systemImage: "folder.badge.plus") {
          ForEach(projectFiles) { file in
            let isAttached = attachedIDs.contains(file.id)
            Button {
              attachProjectFile(file)
            } label: {
              if isAttached {
                Label(file.filename, systemImage: "checkmark")
              } else {
                Text(file.filename)
              }
            }
            .disabled(isAttached)
          }
        }
      }
    } label: {
      VStack(spacing: 7) {
        if isImportingAttachments {
          ProgressView()
            .controlSize(.small)
            .tint(theme.secondaryForegroundColor)
        } else {
          Image(systemName: "plus")
            .font(.system(size: 20, weight: .semibold))
        }
        Text(isImportingAttachments ? "Adding" : "Add")
          .font(.system(size: 11, weight: .semibold))
      }
      .foregroundStyle(theme.secondaryForegroundColor)
      .frame(width: 76, height: presentation.imageHeight)
      .background(theme.surfaceColor.opacity(0.72), in: tileShape)
      .overlay(
        tileShape
          .stroke(theme.borderColor, style: StrokeStyle(lineWidth: 0.75, dash: [5, 4]))
      )
    }
    .buttonStyle(.plain)
    .disabled(isImportingAttachments)
    .accessibilityLabel(isImportingAttachments ? "Importing attachment" : "Add another attachment")
  }

  private var tileShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: presentation.cornerRadius, style: .continuous)
  }

  private func fileSymbol(for attachment: ChatAttachment) -> String {
    let mime = attachment.mimeType.lowercased()
    if mime.contains("pdf") { return "doc.richtext.fill" }
    if mime.contains("json") || mime.contains("javascript") { return "curlybraces.square.fill" }
    if attachment.isTextLike { return "doc.text.fill" }
    return "doc.fill"
  }
}

/// Async image tile for an attachment — the remote-image pattern: the row
/// holds ID + metadata only, the view fetches a downsampled thumbnail and
/// shows a placeholder while loading and an explicit unavailable state when
/// the blob is gone. Bytes in hand (composer tiles, fresh imports) render
/// directly without a fetch.
struct AsyncAttachmentThumbnail: View {
  let attachment: ChatAttachment
  var sideLength: CGFloat
  var height: CGFloat
  var cornerRadius: CGFloat
  /// Async fetcher for persisted blobs (id, maxPixelSize) → downsampled
  /// bytes. Nil means only in-memory bytes can be shown.
  var loadThumbnail: ((String, CGFloat) async -> Data?)? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.displayScale) private var displayScale
  @State private var image: UIImage?
  /// Distinguishes "still loading" from "confirmed missing" once a fetch has
  /// completed without bytes.
  @State private var isUnavailable = false

  nonisolated static func cacheKey(for attachmentID: String) -> String {
    "attachment::\(attachmentID)"
  }

  var body: some View {
    let targetPixelSize = max(sideLength, height) * displayScale
    let key = Self.cacheKey(for: attachment.id)
    let resolvedImage = image ?? AttachmentThumbnailLoader.cachedImage(
      cacheKey: key,
      maxPixelSize: targetPixelSize
    )

    ZStack {
      if let resolvedImage {
        Image(uiImage: resolvedImage)
          .resizable()
          .scaledToFill()
          .frame(width: sideLength, height: height)
          .clipShape(shape)
          .overlay(shape.stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75))
      } else if isUnavailable {
        unavailableTile
      } else if attachment.data.isEmpty {
        loadingTile
      } else {
        // Bytes are in memory but not decodable as an image; show the file tile.
        nonImageTile
      }
    }
    .frame(width: sideLength, height: height)
    .task(id: attachment.id) {
      await load()
    }
  }

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
  }

  /// Lightweight static placeholder (no animating ProgressView per tile) so
  /// chats with many images do not spin dozens of UIActivityIndicatorViews
  /// during the sidebar close transition.
  private var loadingTile: some View {
    ZStack {
      theme.surfaceColor
      Image(systemName: "photo")
        .font(.system(size: sideLength * 0.28, weight: .medium))
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.32))
    }
    .clipShape(shape)
    .overlay(shape.stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75))
  }

  private var unavailableTile: some View {
    ZStack {
      theme.surfaceColor
      VStack(spacing: 5) {
        Image(systemName: "photo.badge.exclamationmark")
          .font(.system(size: sideLength * 0.24, weight: .medium))
        Text("Unavailable")
          .font(.system(size: 9, weight: .medium))
      }
      .foregroundStyle(theme.secondaryForegroundColor)
    }
    .clipShape(shape)
    .overlay(shape.stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75))
    .accessibilityLabel("Image attachment \(attachment.filename) is unavailable")
  }

  private var nonImageTile: some View {
    ZStack {
      theme.surfaceColor
      Image(systemName: "photo")
        .font(.system(size: sideLength * 0.3, weight: .medium))
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .clipShape(shape)
    .overlay(shape.stroke(theme.borderColor.opacity(0.8), lineWidth: 0.75))
  }

  private func load() async {
    let targetPixelSize = max(sideLength, height) * displayScale
    let attachmentID = attachment.id
    let key = Self.cacheKey(for: attachmentID)
    let inlineData = attachment.data

    if AttachmentThumbnailLoader.cachedImage(
      cacheKey: key,
      maxPixelSize: targetPixelSize
    ) != nil {
      if isUnavailable { isUnavailable = false }
      return
    }

    // Fresh in-memory bytes (composer, just-imported) decode directly.
    if !inlineData.isEmpty {
      if isUnavailable { isUnavailable = false }
      let decoded = await AttachmentThumbnailLoader.decodeImage(
        from: inlineData,
        cacheKey: key,
        maxPixelSize: targetPixelSize,
        alreadyDownsampled: false
      )
      guard !Task.isCancelled else { return }
      image = decoded
      if decoded != nil { return }
    }
    guard let loadThumbnail else {
      // No fetcher wired (fresh mode): in-memory bytes were the only source.
      isUnavailable = inlineData.isEmpty
      return
    }
    let bytes = await loadThumbnail(attachmentID, targetPixelSize)
    guard !Task.isCancelled else { return }
    guard let bytes, !bytes.isEmpty else {
      isUnavailable = true
      return
    }
    let decoded = await AttachmentThumbnailLoader.decodeImage(
      from: bytes,
      cacheKey: key,
      maxPixelSize: targetPixelSize,
      alreadyDownsampled: true
    )
    guard !Task.isCancelled else { return }
    image = decoded
    isUnavailable = decoded == nil
  }
}

struct ChatMessageView: View {
  private struct AnalysisKey: Equatable, Sendable {
    let role: ChatMessageRole
    let isStreaming: Bool
    let content: String
    let citations: [ChatCitation]?
    let hasLibraryContext: Bool
  }

  let message: ChatMessage
  let accountLabel: String?
  /// Identity line for remote failures, e.g. "Work · OpenAI · gpt-4o".
  /// Local failures pass nil so the error stands alone above its Retry pill.
  var failureContext: String? = nil
  let canEdit: Bool
  var isLatestAssistant: Bool = false
  let canRegenerate: Bool
  /// Library saving ("Save to Library" / "Save Images…") is only offered when
  /// both are provided.
  var conversationID: ConversationID? = nil
  var library: LibraryManagementModel? = nil
  var onLibraryError: ((Error) -> Void)? = nil
  /// Async thumbnail fetch for persisted attachment blobs (nil hides the
  /// loading/unavailable pipeline; only in-memory bytes render).
  var loadThumbnail: ((String, CGFloat) async -> Data?)? = nil
  var onOpenAttachment: ((ChatAttachment) -> Void)? = nil
  var hasActiveToolCalls: Bool = false
  var activeToolCalls: [ChatToolCall] = []
  var waitingApprovalCallIDs: Set<String> = []
  var toolDisplayName: (String) -> String = { $0 }
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil
  let edit: () -> Void
  let regenerate: () -> Void
  let copy: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @Environment(BYOKToastCenter.self) private var toastCenter
  @State private var showMessageInfo = false
  @State private var showSourcesSheet = false
  @State private var showImageSaveSheet = false
  @State private var pendingSavedImageCount = 0
  @State private var cachedSources: [AnswerSource] = []
  @State private var hasImageCandidates = false
  @State private var imageSaveCandidates: [ResponseImageCandidate] = []

  private var isMessageStreaming: Bool {
    message.status == .pending || message.status == .streaming
  }

  private var analysisKey: AnalysisKey {
    AnalysisKey(
      role: message.role,
      isStreaming: isMessageStreaming,
      content: isMessageStreaming ? "" : message.content,
      citations: isMessageStreaming ? nil : message.citations,
      hasLibraryContext: library != nil && conversationID != nil
    )
  }

  private var providerCitationSources: [AnswerSource] {
    guard let citations = message.citations, !citations.isEmpty else { return [] }
    return AnswerCitationSupport.mergedSources(
      structuredCitations: citations,
      extractedSources: []
    )
  }

  private var effectiveSources: [AnswerSource] {
    cachedSources.isEmpty ? providerCitationSources : cachedSources
  }

  private var displayAssistantContent: String {
    guard !isMessageStreaming,
      let citations = message.citations,
      !citations.isEmpty
    else { return message.content }
    return AnswerCitationSupport.annotateInlineCitations(
      in: message.content,
      citations: citations,
      mergedSources: providerCitationSources
    )
  }

  var body: some View {
    Group {
      if message.role == .user {
        userMessage
      } else {
        assistantMessage
      }
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder
  private var userMessage: some View {
    let hasContextActions = !message.content.isEmpty || canEdit
    let row = HStack(alignment: .top) {
      Spacer(minLength: 54)
      userBubble
    }
    .frame(maxWidth: .infinity, alignment: .trailing)

    if hasContextActions {
      row.contextMenu {
        if !message.content.isEmpty {
          Button("Copy", systemImage: "square.on.square") {
            copy()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            toastCenter.success("Copied")
          }
          ShareLink(item: message.content) {
            Label("Share", systemImage: "square.and.arrow.up")
          }
        }
        if canEdit {
          Button("Edit and Resend", systemImage: "pencil", action: edit)
        }
      }
    } else {
      row
    }
  }

  /// Media and text share one continuous capsule so attachments hug the same
  /// edge as the message instead of stretching edge-to-edge on their own.
  @ViewBuilder
  private var userBubble: some View {
    let attachments = message.attachments ?? []
    let hasMedia = !attachments.isEmpty
    let hasText = !message.content.isEmpty

    VStack(alignment: .leading, spacing: hasMedia && hasText ? 8 : 0) {
      if hasMedia {
        ChatAttachmentStrip(
          attachments: attachments,
          presentation: .bubble,
          saveToLibrary: attachmentSaveClosure,
          loadThumbnail: loadThumbnail,
          onOpenAttachment: onOpenAttachment
        )
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, hasText ? 0 : 10)
      }

      if hasText {
        UserMessageTextView(
          text: message.content,
          findQuery: findQuery,
          activeFindOccurrence: activeFindOccurrence
        )
          .padding(.horizontal, 15)
          .padding(.top, hasMedia ? 0 : 10)
          .padding(.bottom, 10)
      }
    }
    .background(theme.elevatedSurfaceColor, in: userBubbleShape)
    .overlay(userBubbleShape.stroke(theme.borderColor, lineWidth: 0.5))
    .shadow(
      color: colorScheme == .light ? theme.appearance.shadow.color.opacity(0.45) : .clear,
      radius: 5,
      y: 1
    )
  }

  private var userBubbleShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: 22, style: .continuous)
  }

  /// Save-to-Library is offered on sent attachments only when library context
  /// exists; the closure adds a Library reference without copying bytes.
  private var attachmentSaveClosure: ((ChatAttachment) -> Void)? {
    guard conversationID != nil, library != nil else { return nil }
    return { attachment in
      guard let conversationID, let library else { return }
      Task {
        let saved = await library.ensureListed(
          fileID: attachment.id,
          filename: attachment.filename,
          mimeType: attachment.mimeType,
          byteCount: attachment.byteCount,
          source: .chat(conversationID: conversationID, messageID: message.id),
          onError: onLibraryError
        )
        if saved != nil { toastCenter.success("Saved to Library") }
      }
    }
  }

  @ViewBuilder
  private var assistantMessage: some View {
    let isStarterQuotaExhausted = StarterPreviewTarget.isStarterQuotaExhausted(message)
    let showRetry =
      message.status == .failed
      ? (canRegenerate && !isStarterQuotaExhausted)
      : (isLatestAssistant || canRegenerate) && !isStarterQuotaExhausted

    VStack(alignment: .leading, spacing: 14) {
      messageBody
      footer

      if !isMessageStreaming {
        assistantActions(includeRetry: showRetry)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .task(id: analysisKey) {
      let key = analysisKey
      guard key.role == .assistant, !key.isStreaming, !key.content.isEmpty else {
        if !cachedSources.isEmpty { cachedSources = [] }
        if hasImageCandidates { hasImageCandidates = false }
        return
      }
      let content = key.content
      let citations = key.citations
      let hasLibraryContext = key.hasLibraryContext
      let analyzed = await Task.detached(priority: .utility) {
        let blocks = AnswerContentParser.parse(content)
        let extracted = AnswerContentParser.sources(in: blocks)
        let sources = AnswerCitationSupport.mergedSources(
          structuredCitations: citations,
          extractedSources: extracted
        )
        let hasImages = hasLibraryContext
          ? ResponseImageScanner.hasImageCandidates(in: content)
          : false
        return (sources, hasImages)
      }.value
      guard !Task.isCancelled else { return }
      if cachedSources != analyzed.0 {
        cachedSources = analyzed.0
      }
      if hasImageCandidates != analyzed.1 {
        hasImageCandidates = analyzed.1
      }
    }
    .sheet(isPresented: $showMessageInfo) {
      MessageInfoView(message: message, accountLabel: accountLabel)
    }
    .sheet(isPresented: $showSourcesSheet) {
      AnswerSourcesSheet(sources: effectiveSources)
    }
    .sheet(isPresented: $showImageSaveSheet, onDismiss: {
      imageSaveCandidates = []
      guard pendingSavedImageCount > 0 else { return }
      let count = pendingSavedImageCount
      pendingSavedImageCount = 0
      toastCenter.success(count == 1 ? "Image saved to Library" : "\(count) images saved to Library")
    }) {
      if let conversationID, let library {
        ResponseImageSaveSheet(
          candidates: imageSaveCandidates,
          conversationID: conversationID,
          messageID: message.id,
          library: library,
          onSaved: { pendingSavedImageCount = $0 }
        )
      }
    }
  }

  private func assistantActions(
    includeRetry: Bool
  ) -> some View {
    HStack(spacing: 4) {
      CopyButton(text: message.content, size: .messageAction)

      if includeRetry {
        if message.status == .failed {
          Button(action: regenerate) {
            HStack(spacing: 5) {
              Image(systemName: "arrow.clockwise")
                .font(.system(size: 12.5, weight: .semibold))
              Text("Retry")
                .font(.system(size: 13.5, weight: .semibold))
            }
            .foregroundStyle(theme.accentColor)
            .padding(.horizontal, 8)
            .frame(height: CopyButton.Size.messageAction.height)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(!canRegenerate)
          .accessibilityLabel("Retry")
        } else {
          actionButton("Retry", systemImage: "arrow.clockwise", action: regenerate)
            .disabled(!canRegenerate)
            .opacity(canRegenerate ? 1 : 0.35)
        }
      }

      ShareLink(item: message.content) {
        Image(systemName: "square.and.arrow.up")
          .frame(
            width: CopyButton.Size.messageAction.width,
            height: CopyButton.Size.messageAction.height
          )
          .contentShape(Rectangle())
      }
      .disabled(message.content.isEmpty)
      .opacity(message.content.isEmpty ? 0.35 : 1)
      .accessibilityLabel("Share")

      if !effectiveSources.isEmpty {
        let count = effectiveSources.count
        Button {
          showSourcesSheet = true
        } label: {
          HStack(spacing: 4) {
            Image(systemName: "globe")
              .font(.system(size: 12, weight: .medium))
            Text("\(count) \(count == 1 ? "Source" : "Sources")")
              .font(.system(size: 12.5, weight: .medium))
              .lineLimit(1)
          }
          .foregroundStyle(theme.secondaryForegroundColor)
          .padding(.horizontal, 10)
          .frame(height: 28)
          .background(theme.surfaceColor, in: Capsule())
          .overlay(
            Capsule()
              .stroke(theme.borderColor, lineWidth: 0.6)
          )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) \(count == 1 ? "source" : "sources")")
      }

      Menu {
        Button("Message Info", systemImage: "info.circle") {
          showMessageInfo = true
        }
        let combinedReasoning = ChatAssistantActivityTimeline.combinedReasoning(
          rounds: message.toolRounds ?? [],
          finalReasoning: message.reasoning
        )
        if !combinedReasoning.isEmpty {
          Button("Copy Reasoning", systemImage: "square.on.square") {
            UIPasteboard.general.string = combinedReasoning
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            toastCenter.success("Reasoning copied")
          }
        }
        libraryActions
      } label: {
        Image(systemName: "ellipsis")
          .frame(
            width: CopyButton.Size.messageAction.width,
            height: CopyButton.Size.messageAction.height
          )
          .contentShape(Rectangle())
      }
      .accessibilityLabel("More")
    }
    .font(.system(size: 15, weight: .medium))
    .foregroundStyle(theme.secondaryForegroundColor)
    .buttonStyle(.plain)
    .padding(.leading, -9)
    .padding(.top, -6)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Save-into-library actions. Rendered inside the More menu only when the
  /// caller provided library context.
  @ViewBuilder
  private var libraryActions: some View {
    if let conversationID, let library {
      Button("Save to Library", systemImage: "books.vertical") {
        Task { @MainActor in
          // Locale-independent stamp keeps generated filenames predictable.
          let parts = Calendar.current.dateComponents([.year, .month, .day], from: message.createdAt)
          let name =
            "Response-\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0).md"
          let saved = await library.addAttachment(
            ChatAttachment(
              kind: .file,
              filename: name,
              mimeType: "text/markdown",
              data: Data(message.content.utf8)
            ),
            source: .chat(conversationID: conversationID, messageID: message.id),
            onError: onLibraryError
          )
          if saved != nil { toastCenter.success("Saved to Library") }
        }
      }
      .disabled(message.content.isEmpty)

      if hasImageCandidates {
        Button("Save Images…", systemImage: "photo.on.rectangle") {
          let content = message.content
          Task { @MainActor in
            let candidates = await Task.detached(priority: .userInitiated) {
              ResponseImageScanner.imageCandidates(in: content)
            }.value
            guard !candidates.isEmpty else {
              hasImageCandidates = false
              return
            }
            imageSaveCandidates = candidates
            showImageSaveSheet = true
          }
        }
      }
    }
  }

  @ViewBuilder
  private var messageBody: some View {
    let isActivityStreaming = isMessageStreaming && message.content.isEmpty
    let liveToolCalls = (isLatestAssistant && isMessageStreaming) ? activeToolCalls : []
    let liveWaitingApprovalIDs: Set<String> = liveToolCalls.isEmpty ? [] : waitingApprovalCallIDs
    let activitySummary = ChatAssistantActivityTimeline.build(
      rounds: message.toolRounds ?? [],
      finalReasoning: message.reasoning,
      webSearches: message.webSearches ?? [],
      activeToolCalls: liveToolCalls,
      waitingApprovalCallIDs: liveWaitingApprovalIDs,
      toolDisplayName: toolDisplayName
    )
    let summaryShowsLiveActivity =
      isActivityStreaming
      && (activitySummary.usesSummaryWrapper
        || activitySummary.activeWebSearchCount > 0
        || activitySummary.activeToolCallCount > 0
        || (activitySummary.steps.count == 1 && activitySummary.hasFinalReasoning))

    if !activitySummary.isEmpty {
      ChatAssistantActivityTimelineView(
        summary: activitySummary,
        isStreaming: isActivityStreaming,
        persistedDurationSeconds: message.metadata["reasoningDurationSeconds"].flatMap(Int.init),
        displayName: toolDisplayName
      )
    }

    if let attachments = message.attachments, !attachments.isEmpty {
      ChatAttachmentStrip(
        attachments: attachments,
        presentation: .message,
        saveToLibrary: attachmentSaveClosure,
        loadThumbnail: loadThumbnail,
        onOpenAttachment: onOpenAttachment
      )
    }

    if !message.content.isEmpty {
      MarkdownMessageContent(
        text: displayAssistantContent,
        isStreaming: isMessageStreaming,
        findQuery: findQuery,
        activeFindOccurrence: activeFindOccurrence
      )
    } else if isActivityStreaming
      && (message.attachments?.isEmpty ?? true)
      && !summaryShowsLiveActivity
      && !hasActiveToolCalls
    {
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.mini)
        Text("Thinking…")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
          .phaseAnimator([false, true]) { content, phase in
            content.opacity(phase ? 0.45 : 1)
          } animation: { _ in
            .easeInOut(duration: 0.8)
          }
      }
      .padding(.vertical, 4)
    } else if message.status == .complete,
      activitySummary.isEmpty,
      message.attachments?.isEmpty ?? true
    {
      Text("No response")
        .font(.callout)
        .foregroundStyle(theme.secondaryForegroundColor)
    }
  }

  private func actionButton(
    _ title: String,
    systemImage: String,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .frame(
          width: CopyButton.Size.messageAction.width,
          height: CopyButton.Size.messageAction.height
        )
        .contentShape(Rectangle())
    }
    .accessibilityLabel(title)
  }

  @ViewBuilder
  private var footer: some View {
    switch message.status {
    case .failed:
      failureFooter
    case .cancelled:
      HStack(spacing: 5) {
        Image(systemName: "stop.circle.fill")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
        Text("Stopped")
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 4)
      .background(theme.surfaceColor, in: Capsule())
      .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.6))
    case .interrupted:
      HStack(spacing: 5) {
        Image(systemName: "bolt.slash.fill")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(Color.orange)
        Text("Response interrupted")
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(theme.primaryForegroundColor)
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 4)
      .background(theme.surfaceColor, in: Capsule())
      .overlay(Capsule().stroke(Color.orange.opacity(0.38), lineWidth: 0.7))
    case .complete, .pending, .streaming:
      EmptyView()
    }
  }

  private var failureFooter: some View {
    let description = message.errorDescription ?? "Something went wrong. Try again."

    return VStack(alignment: .leading, spacing: 3) {
      Text(description)
        .font(.system(size: 13.5))
        .foregroundStyle(theme.primaryForegroundColor)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)

      if let failureContext, !failureContext.isEmpty {
        Text(failureContext)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(1)
          .truncationMode(.tail)
      }
    }
    .padding(.leading, 11)
    .padding(.vertical, 1)
    .overlay(alignment: .leading) {
      RoundedRectangle(cornerRadius: 1.5, style: .continuous)
        .fill(Color.red.opacity(0.65))
        .frame(width: 2.5)
        .padding(.vertical, 2)
        .accessibilityHidden(true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct MessageEditorSheet: View {
  let original: String
  @Binding var text: String
  var blockedReason: String? = nil
  let save: () -> Void
  let cancel: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @FocusState private var isEditorFocused: Bool

  var body: some View {
    NavigationStack {
      Form {
        if let blockedReason {
          Section {
            HStack(alignment: .top, spacing: 10) {
              Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(Color.orange)
                .padding(.top, 1)
              Text(blockedReason)
                .font(.footnote)
                .foregroundStyle(theme.primaryForegroundColor)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .listRowBackground(theme.surfaceColor)
        }

        Section {
          TextEditor(text: $text)
            .font(.body)
            .foregroundStyle(theme.primaryForegroundColor)
            .tint(theme.accentColor)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 220)
            .focused($isEditorFocused)
        } footer: {
          Text("Saving removes every later message and generates a new response in linear history.")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }
      .scrollContentBackground(.hidden)
      .foregroundStyle(theme.primaryForegroundColor)
      .background(AppThemeBackground(theme: theme))
      .navigationTitle("Edit Message")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel", action: cancel)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save & Resend", action: save)
            .disabled(
              blockedReason != nil
                || !ChatViewSupport.canSaveEditedMessage(draft: text, original: original)
            )
        }
      }
      .onAppear {
        isEditorFocused = true
      }
    }
  }
}

enum UserMessageTextSupport {
  static let collapsedLineLimit = 12
  static let collapsedCharacterLimit = 900

  struct Preview: Equatable, Sendable {
    let displayedText: String
    let isLong: Bool
    let toggleLabel: String
  }

  struct LinkMatch: Equatable, Sendable {
    let startOffset: Int
    let endOffset: Int
    let url: URL
  }

  static func preview(for text: String, isExpanded: Bool) -> Preview {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > collapsedLineLimit
    let exceedsCharacters = text.count > collapsedCharacterLimit
    let isLong = exceedsLines || exceedsCharacters

    let displayedText: String
    if isLong, !isExpanded {
      let lineCapped = exceedsLines
        ? lines.prefix(collapsedLineLimit).joined(separator: "\n")
        : text
      let charCapped = lineCapped.count > collapsedCharacterLimit
        ? String(lineCapped.prefix(collapsedCharacterLimit))
        : lineCapped
      let trimmedTail = charCapped.replacingOccurrences(
        of: #"[ \t\r\n]+$"#,
        with: "",
        options: .regularExpression
      )
      displayedText = trimmedTail + "…"
    } else {
      displayedText = text
    }

    return Preview(
      displayedText: displayedText,
      isLong: isLong,
      toggleLabel: isExpanded ? "Show less" : "Show more"
    )
  }

  static func linkMatches(in text: String) -> [LinkMatch] {
    guard text.contains("http://")
      || text.contains("https://")
      || text.localizedCaseInsensitiveContains("www.")
    else { return [] }
    guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    else { return [] }

    let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
    var matches: [LinkMatch] = []
    for match in detector.matches(in: text, range: fullRange) {
      guard let url = match.url,
        AnswerContentParser.isValidBrowsableURL(url),
        let range = Range(match.range, in: text)
      else { continue }
      let startOffset = text.distance(from: text.startIndex, to: range.lowerBound)
      let endOffset = text.distance(from: text.startIndex, to: range.upperBound)
      guard endOffset > startOffset else { continue }
      matches.append(LinkMatch(startOffset: startOffset, endOffset: endOffset, url: url))
    }
    return matches
  }
}

/// Renders sent user messages verbatim — preserving single newlines, code,
/// `#` comments, and punctuation exactly as typed — while keeping URLs tappable
/// and collapsing very long pasted prompts cleanly.
private struct UserMessageTextView: View {
  let text: String
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var isExpanded = false
  @State private var browserDestination: BrowserDestination?

  var body: some View {
    let autoExpandedForFind = !isExpanded
      && !findQuery.isEmpty
      && ChatInChatFindSupport.containsMatch(in: text, query: findQuery)
    let preview = UserMessageTextSupport.preview(
      for: text,
      isExpanded: isExpanded || autoExpandedForFind
    )
    let matches = UserMessageTextSupport.linkMatches(in: preview.displayedText)
    let hasFindMatches = ChatInChatFindSupport.containsMatch(
      in: preview.displayedText,
      query: findQuery
    )

    VStack(alignment: .leading, spacing: 6) {
      if matches.isEmpty && !hasFindMatches {
        Text(preview.displayedText)
          .font(.system(size: bodyFontSize))
          .foregroundStyle(theme.primaryForegroundColor)
          .lineSpacing(3)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        let baseAttributed = matches.isEmpty
          ? AttributedString(preview.displayedText)
          : attributedText(preview.displayedText, matches: matches)
        let highlighted = hasFindMatches
          ? ChatInChatFindSupport.applyHighlights(
            to: baseAttributed,
            query: findQuery,
            highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
            activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
            activeOccurrence: activeFindOccurrence
          )
          : baseAttributed
        let activeRelativeY: CGFloat = {
          guard let activeFindOccurrence, hasFindMatches else { return 0.5 }
          return ChatInChatFindSupport.relativeVerticalOffset(
            forOccurrence: activeFindOccurrence,
            query: findQuery,
            in: preview.displayedText
          )
        }()
        Text(highlighted)
          .font(.system(size: bodyFontSize))
          .foregroundStyle(theme.primaryForegroundColor)
          .lineSpacing(3)
          .fixedSize(horizontal: false, vertical: true)
          .tint(theme.accentColor)
          .chatInChatFindScrollTarget(
            isActive: activeFindOccurrence != nil && hasFindMatches,
            relativeY: activeRelativeY
          )
      }

      if preview.isLong && !autoExpandedForFind {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            isExpanded.toggle()
          }
        } label: {
          Label(
            preview.toggleLabel,
            systemImage: isExpanded ? "chevron.up" : "chevron.down"
          )
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(theme.accentColor)
          .padding(.top, 2)
        }
        .buttonStyle(.plain)
      }
    }
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard AnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        browserDestination = BrowserDestination(url: url)
        return .handled
      }
    )
    .sheet(item: $browserDestination) { destination in
      InAppBrowserView(url: destination.url)
        .ignoresSafeArea()
    }
  }

  private func attributedText(
    _ value: String,
    matches: [UserMessageTextSupport.LinkMatch]
  ) -> AttributedString {
    var attributed = AttributedString(value)
    for match in matches {
      let lower = attributed.characters.index(attributed.startIndex, offsetBy: match.startOffset)
      let upper = attributed.characters.index(attributed.startIndex, offsetBy: match.endOffset)
      let range = lower..<upper
      attributed[range].link = match.url
      attributed[range].swiftUI.foregroundColor = theme.accentColor
      attributed[range].swiftUI.underlineStyle = .single
    }
    return attributed
  }
}

nonisolated enum ChatReasoningDurationFormatter {
  static func format(seconds: Int) -> String {
    let clamped = max(1, seconds)
    if clamped < 60 {
      return "\(clamped)s"
    }
    let minutes = clamped / 60
    let remainder = clamped % 60
    return remainder == 0 ? "\(minutes)m" : "\(minutes)m \(remainder)s"
  }
}

nonisolated enum ChatAssistantActivityTimeline {
  enum Step: Equatable, Sendable, Identifiable {
    case reasoning(id: String, text: String, isFinal: Bool)
    case narration(id: String, text: String)
    case toolCall(id: String, call: ChatToolCall, result: ChatToolResult?, roundNote: String)
    case activeToolCall(id: String, call: ChatToolCall, waitingForApproval: Bool)
    case webSearch(id: String, activity: ChatWebSearchActivity)

    var id: String {
      switch self {
      case .reasoning(let id, _, _),
        .narration(let id, _),
        .toolCall(let id, _, _, _),
        .activeToolCall(let id, _, _),
        .webSearch(let id, _):
        return id
      }
    }
  }

  struct Summary: Equatable, Sendable {
    let steps: [Step]
    let reasoningCount: Int
    let toolCallCount: Int
    let failedToolCallCount: Int
    let narrationCount: Int
    let webSearchCount: Int
    let activeWebSearchCount: Int
    let activeWebSearchQuery: String?
    let activeWebSearchLabel: String?
    let failedWebSearchCount: Int
    let activeToolCallCount: Int
    let waitingApprovalCount: Int
    let activeToolNames: [String]
    let hasFinalReasoning: Bool

    var isEmpty: Bool { steps.isEmpty }

    var usesSummaryWrapper: Bool {
      steps.count > 1
    }

    var hasFailures: Bool {
      failedToolCallCount > 0 || failedWebSearchCount > 0
    }

    var allToolCallsFailed: Bool {
      toolCallCount > 0 && failedToolCallCount == toolCallCount
    }

    var primaryIconName: String {
      if reasoningCount > 0 {
        return "brain"
      }
      if webSearchCount > 0 {
        return "globe"
      }
      if toolCallCount > 0 || activeToolCallCount > 0 {
        return "wrench.and.screwdriver"
      }
      return "brain"
    }
  }

  static func build(
    rounds: [ChatToolRound],
    finalReasoning: String,
    webSearches: [ChatWebSearchActivity] = [],
    activeToolCalls: [ChatToolCall] = [],
    waitingApprovalCallIDs: Set<String> = [],
    toolDisplayName: (String) -> String = { $0 }
  ) -> Summary {
    var steps: [Step] = []
    var reasoningCount = 0
    var toolCallCount = 0
    var failedToolCallCount = 0
    var narrationCount = 0
    var webSearchCount = 0
    var activeWebSearchCount = 0
    var activeWebSearchQuery: String?
    var activeWebSearchLabel: String?
    var failedWebSearchCount = 0
    var activeToolCallCount = 0
    var waitingApprovalCount = 0
    var activeToolNames: [String] = []

    for round in rounds {
      if !round.assistantReasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        steps.append(
          .reasoning(
            id: "round-\(round.id)-reasoning",
            text: round.assistantReasoning,
            isFinal: false
          )
        )
        reasoningCount += 1
      }

      let trimmedText = round.assistantText.trimmingCharacters(in: .whitespacesAndNewlines)
      if round.calls.isEmpty, !trimmedText.isEmpty {
        steps.append(
          .narration(
            id: "round-\(round.id)-narration",
            text: trimmedText
          )
        )
        narrationCount += 1
      }

      for (callIndex, call) in round.calls.enumerated() {
        let result = round.results.first { $0.callID == call.id }
        if result == nil || result?.isError == true {
          failedToolCallCount += 1
        }
        steps.append(
          .toolCall(
            id: "round-\(round.id)-call-\(call.id)-\(callIndex)",
            call: call,
            result: result,
            roundNote: callIndex == 0 ? trimmedText : ""
          )
        )
        toolCallCount += 1
      }
    }

    for (searchIndex, search) in webSearches.enumerated() {
      steps.append(
        .webSearch(
          id: "web-search-\(search.id)-\(searchIndex)",
          activity: search
        )
      )
      webSearchCount += 1
      if search.status == .searching {
        activeWebSearchCount += 1
        let trimmedQuery = search.query?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasQuery = trimmedQuery?.isEmpty == false
        if activeWebSearchQuery == nil, hasQuery, let query = trimmedQuery {
          activeWebSearchQuery = query
        }
        if activeWebSearchLabel == nil || (hasQuery && activeWebSearchLabel == "Searching the web…") {
          activeWebSearchLabel = search.displayLabel
        }
      } else if search.status == .failed {
        failedWebSearchCount += 1
      }
    }

    let hasFinalReasoning = !finalReasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if hasFinalReasoning {
      steps.append(
        .reasoning(
          id: "final-reasoning",
          text: finalReasoning,
          isFinal: activeToolCalls.isEmpty
        )
      )
      reasoningCount += 1
    }

    for (activeIndex, call) in activeToolCalls.enumerated() {
      let waiting = waitingApprovalCallIDs.contains(call.id)
      steps.append(
        .activeToolCall(
          id: "active-call-\(call.id)-\(activeIndex)",
          call: call,
          waitingForApproval: waiting
        )
      )
      activeToolCallCount += 1
      if waiting {
        waitingApprovalCount += 1
      }
      activeToolNames.append(toolDisplayName(call.name))
    }

    return Summary(
      steps: steps,
      reasoningCount: reasoningCount,
      toolCallCount: toolCallCount,
      failedToolCallCount: failedToolCallCount,
      narrationCount: narrationCount,
      webSearchCount: webSearchCount,
      activeWebSearchCount: activeWebSearchCount,
      activeWebSearchQuery: activeWebSearchQuery,
      activeWebSearchLabel: activeWebSearchLabel,
      failedWebSearchCount: failedWebSearchCount,
      activeToolCallCount: activeToolCallCount,
      waitingApprovalCount: waitingApprovalCount,
      activeToolNames: activeToolNames,
      hasFinalReasoning: hasFinalReasoning
    )
  }

  static func combinedReasoning(
    rounds: [ChatToolRound],
    finalReasoning: String
  ) -> String {
    var blocks: [String] = []
    for round in rounds {
      let trimmed = round.assistantReasoning.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty {
        blocks.append(trimmed)
      }
    }
    let trimmedFinal = finalReasoning.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmedFinal.isEmpty {
      blocks.append(trimmedFinal)
    }
    return blocks.joined(separator: "\n\n---\n\n")
  }

  static func summaryParts(
    for summary: Summary,
    persistedDurationSeconds: Int? = nil,
    isStreaming: Bool = false
  ) -> (primary: String, failureNote: String?) {
    if isStreaming {
      if summary.waitingApprovalCount > 0 {
        if summary.activeToolCallCount == 1, let name = summary.activeToolNames.first {
          return ("Waiting for approval · \(name)", nil)
        }
        let noun = summary.waitingApprovalCount == 1 ? "tool" : "tools"
        return ("Waiting for approval · \(summary.waitingApprovalCount) \(noun)", nil)
      }

      if summary.activeToolCallCount > 0 {
        if summary.activeToolCallCount == 1, let name = summary.activeToolNames.first {
          return ("Running \(name)…", nil)
        }
        return ("Running \(summary.activeToolCallCount) tools…", nil)
      }

      if summary.activeWebSearchCount > 0 {
        if let label = summary.activeWebSearchLabel, !label.isEmpty {
          return (label, nil)
        }
        if let query = summary.activeWebSearchQuery, !query.isEmpty {
          return ("Searching “\(query)”…", nil)
        }
        return ("Searching the web…", nil)
      }
    }

    var parts: [String] = []

    if summary.reasoningCount > 0 {
      if isStreaming {
        parts.append("Thinking…")
      } else if let persistedDurationSeconds, persistedDurationSeconds > 0 {
        parts.append(
          "Thought for \(ChatReasoningDurationFormatter.format(seconds: persistedDurationSeconds))"
        )
      } else {
        parts.append("Thought")
      }
    } else if isStreaming {
      parts.append("Working…")
    }

    if summary.webSearchCount > 0 {
      if summary.reasoningCount == 0 && summary.toolCallCount == 0 && summary.webSearchCount == 1 {
        parts.append("Searched the web")
      } else {
        parts.append(UsageAnalyticsFormatting.webSearchCountLabel(summary.webSearchCount))
      }
    }

    if summary.toolCallCount > 0 {
      let noun = summary.toolCallCount == 1 ? "tool call" : "tool calls"
      parts.append("\(summary.toolCallCount) \(noun)")
    }

    let primary = parts.isEmpty ? (isStreaming ? "Working…" : "Activity") : parts.joined(separator: " · ")
    let totalFailed = summary.failedToolCallCount + summary.failedWebSearchCount
    let failureNote = totalFailed > 0 ? "(\(totalFailed) failed)" : nil
    return (primary, failureNote)
  }

  static func summaryLabel(
    for summary: Summary,
    persistedDurationSeconds: Int? = nil,
    isStreaming: Bool = false
  ) -> String {
    let parts = summaryParts(
      for: summary,
      persistedDurationSeconds: persistedDurationSeconds,
      isStreaming: isStreaming
    )
    if let failureNote = parts.failureNote {
      return "\(parts.primary) \(failureNote)"
    }
    return parts.primary
  }
}

private struct ChatAssistantActivityTimelineView: View {
  let summary: ChatAssistantActivityTimeline.Summary
  let isStreaming: Bool
  let persistedDurationSeconds: Int?
  let displayName: (String) -> String

  @Environment(\.appFoundationTheme) private var theme
  @State private var isExpanded = false

  var body: some View {
    if !summary.usesSummaryWrapper, let singleStep = summary.steps.first {
      stepView(singleStep, embedded: false)
    } else {
      VStack(alignment: .leading, spacing: 0) {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            isExpanded.toggle()
          }
        } label: {
          summaryHeaderLabel
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
          ChatAssistantActivityTimeline.summaryLabel(
            for: summary,
            persistedDurationSeconds: persistedDurationSeconds,
            isStreaming: isStreaming
          )
        )
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

        if isExpanded {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(summary.steps) { step in
              stepView(step, embedded: true)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.leading, 12)
          .padding(.vertical, 2)
          .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
              .fill(summary.hasFailures ? Color.orange.opacity(0.45) : theme.borderColor)
              .frame(width: 2)
              .padding(.vertical, 2)
              .accessibilityHidden(true)
          }
          .padding(.top, 4)
        }
      }
    }
  }

  private var summaryHeaderLabel: some View {
    let parts = ChatAssistantActivityTimeline.summaryParts(
      for: summary,
      persistedDurationSeconds: persistedDurationSeconds,
      isStreaming: isStreaming
    )

    return HStack(spacing: 6) {
      Group {
        if isStreaming, summary.waitingApprovalCount > 0 {
          Image(systemName: "hand.raised")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.orange)
        } else if isStreaming {
          ProgressView()
            .controlSize(.mini)
        } else {
          Image(systemName: summary.primaryIconName)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(
              summary.hasFailures
                ? Color.orange
                : (isExpanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
            )
        }
      }
      .frame(width: 14, height: 14)

      Text(parts.primary)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(isExpanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
        .lineLimit(1)

      if let failureNote = parts.failureNote {
        HStack(spacing: 3) {
          Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 11, weight: .semibold))
            .accessibilityHidden(true)
          Text(failureNote)
            .font(.system(size: 12.5, weight: .medium))
            .lineLimit(1)
        }
        .foregroundStyle(Color.orange)
        .layoutPriority(1)
      }

      Image(systemName: "chevron.right")
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(isExpanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
        .rotationEffect(.degrees(isExpanded ? 90 : 0))
    }
    .imageScale(.small)
    .padding(.vertical, 6)
    .frame(minHeight: 34)
    .contentShape(Rectangle())
  }

  @ViewBuilder
  private func stepView(_ step: ChatAssistantActivityTimeline.Step, embedded: Bool) -> some View {
    switch step {
    case .reasoning(_, let text, let isFinal):
      ChatInlineReasoningDisclosure(
        text: text,
        isStreaming: isFinal && isStreaming,
        persistedDurationSeconds: (!embedded && isFinal) ? persistedDurationSeconds : nil
      )

    case .narration(_, let text):
      narrationView(text)

    case .toolCall(_, let call, let result, let roundNote):
      MCPToolResultRow(
        call: call,
        result: result,
        displayName: displayName(call.name),
        roundNote: roundNote
      )

    case .activeToolCall(_, let call, let waitingForApproval):
      MCPToolRunningCard(
        call: call,
        displayName: displayName(call.name),
        isWaitingForApproval: waitingForApproval
      )

    case .webSearch(_, let activity):
      ChatWebSearchActivityRow(activity: activity)
    }
  }

  @ViewBuilder
  private func narrationView(_ text: String) -> some View {
    if let attributed = try? AttributedString(
      markdown: text,
      options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    ) {
      Text(attributed)
        .font(.system(size: 14))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineSpacing(3)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      Text(text)
        .font(.system(size: 14))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineSpacing(3)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

nonisolated struct ChatWebSearchResultItem: Identifiable, Equatable, Hashable, Sendable {
  let url: URL
  let title: String
  let domain: String

  var id: String { url.absoluteString }

  var answerSource: AnswerSource {
    AnswerSource(url: url, title: title)
  }
}

nonisolated enum ChatWebSearchPresentation {
  static func items(from results: [ChatWebSearchResult]?) -> [ChatWebSearchResultItem] {
    guard let results, !results.isEmpty else { return [] }
    let deduplicated = ChatWebSearchActivity.deduplicatedResults(results)
    var items: [ChatWebSearchResultItem] = []
    items.reserveCapacity(deduplicated.count)
    for result in deduplicated {
      guard let url = URL(string: result.url), AnswerContentParser.isValidBrowsableURL(url) else {
        continue
      }
      let rawHost = url.host(percentEncoded: false) ?? url.host ?? url.absoluteString
      let domain = rawHost.lowercased().hasPrefix("www.") ? String(rawHost.dropFirst(4)) : rawHost
      let trimmedTitle = result.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let title: String
      if !trimmedTitle.isEmpty {
        title = trimmedTitle
      } else if let path = displayPath(for: url) {
        title = "\(domain)\(path)"
      } else {
        title = domain
      }
      items.append(ChatWebSearchResultItem(url: url, title: title, domain: domain))
    }
    return items
  }

  private static func displayPath(for url: URL) -> String? {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
      return nil
    }
    let rawPath = components.path
    let hasMeaningfulPath = !rawPath.isEmpty && rawPath != "/"
    let query = components.query.flatMap { $0.isEmpty ? nil : "?\($0)" } ?? ""
    guard hasMeaningfulPath || !query.isEmpty else { return nil }
    return (hasMeaningfulPath ? rawPath : "") + query
  }
}

private struct ChatWebSearchActivityRow: View {
  let activity: ChatWebSearchActivity

  @Environment(\.appFoundationTheme) private var theme
  @State private var isExpanded = false

  private var resultItems: [ChatWebSearchResultItem] {
    ChatWebSearchPresentation.items(from: activity.results)
  }

  private var hasExpandableResults: Bool {
    !resultItems.isEmpty
  }

  private var effectiveResultCount: Int? {
    if !resultItems.isEmpty {
      return resultItems.count
    }
    return activity.resultCount
  }

  private var labelText: String {
    activity.displayLabel
  }

  private var accessibilitySummary: String {
    if let count = effectiveResultCount, count > 0, activity.status == .completed {
      return "\(labelText), \(count) \(count == 1 ? "result" : "results")"
    }
    if activity.status == .failed {
      return "\(labelText), Failed"
    }
    return labelText
  }

  var body: some View {
    if hasExpandableResults {
      VStack(alignment: .leading, spacing: 0) {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            isExpanded.toggle()
          }
        } label: {
          rowContent(interactive: true)
            .padding(.vertical, 5)
            .frame(minHeight: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

        if isExpanded {
          ChatWebSearchResultsCard(items: resultItems)
            .padding(.top, 4)
        }
      }
    } else {
      rowContent(interactive: false)
        .padding(.vertical, 3)
    }
  }

  private func rowContent(interactive: Bool) -> some View {
    let isHighlighted = interactive && isExpanded

    return HStack(spacing: 6) {
      Group {
        if activity.status == .searching {
          ProgressView()
            .controlSize(.mini)
        } else {
          Image(systemName: "globe")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(
              activity.status == .failed
                ? Color.orange
                : (isHighlighted ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
            )
        }
      }
      .frame(width: 14, height: 14)

      Text(labelText)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(isHighlighted ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
        .lineLimit(1)

      if activity.status == .failed {
        HStack(spacing: 3) {
          Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 11, weight: .semibold))
            .accessibilityHidden(true)
          Text("Failed")
            .font(.system(size: 12.5, weight: .medium))
            .lineLimit(1)
        }
        .foregroundStyle(Color.orange)
        .layoutPriority(1)
      } else if let count = effectiveResultCount, count > 0, activity.status == .completed {
        Text("· \(count) \(count == 1 ? "result" : "results")")
          .font(.system(size: 12.5))
          .foregroundStyle(
            isHighlighted
              ? theme.primaryForegroundColor.opacity(0.8)
              : theme.secondaryForegroundColor.opacity(0.8)
          )
          .lineLimit(1)
          .layoutPriority(1)
      }

      if interactive {
        Image(systemName: "chevron.right")
          .font(.system(size: 10.5, weight: .semibold))
          .foregroundStyle(isHighlighted ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
          .rotationEffect(.degrees(isExpanded ? 90 : 0))
          .layoutPriority(1)
      }
    }
    .imageScale(.small)
  }
}

private struct ChatWebSearchResultsCard: View {
  let items: [ChatWebSearchResultItem]

  @Environment(\.appFoundationTheme) private var theme
  @State private var browserDestination: BrowserDestination?
  @State private var showingAllSheet = false

  private static let maxInlineCount = 5

  private var visibleItems: [ChatWebSearchResultItem] {
    Array(items.prefix(Self.maxInlineCount))
  }

  private var hasOverflow: Bool {
    items.count > Self.maxInlineCount
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
        if index > 0 {
          Rectangle()
            .fill(theme.borderColor.opacity(0.6))
            .frame(height: 0.6)
            .padding(.leading, 41)
        }

        Button {
          guard AnswerContentParser.isValidBrowsableURL(item.url) else { return }
          browserDestination = BrowserDestination(url: item.url)
        } label: {
          HStack(spacing: 10) {
            Image(systemName: "globe")
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(theme.secondaryForegroundColor)
              .frame(width: 22, height: 22)
              .background(
                theme.borderColor.opacity(0.32),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
              )
              .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
              Text(item.title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(theme.primaryForegroundColor)
                .lineLimit(1)
                .truncationMode(.tail)

              Text(item.domain)
                .font(.system(size: 12))
                .foregroundStyle(theme.secondaryForegroundColor)
                .lineLimit(1)
                .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            Image(systemName: "arrow.up.right")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75))
              .accessibilityHidden(true)
          }
          .padding(.horizontal, 11)
          .padding(.vertical, 8)
          .frame(minHeight: 46)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
          Button("Open Link", systemImage: "arrow.up.right") {
            guard AnswerContentParser.isValidBrowsableURL(item.url) else { return }
            browserDestination = BrowserDestination(url: item.url)
          }
          Button("Copy URL", systemImage: "doc.on.doc") {
            UIPasteboard.general.string = item.url.absoluteString
          }
        }
      }

      if hasOverflow {
        Rectangle()
          .fill(theme.borderColor.opacity(0.6))
          .frame(height: 0.6)

        Button {
          showingAllSheet = true
        } label: {
          HStack(spacing: 5) {
            Text("View all \(items.count) results")
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(theme.accentColor)
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
              .font(.system(size: 10.5, weight: .semibold))
              .foregroundStyle(theme.accentColor.opacity(0.85))
          }
          .padding(.horizontal, 11)
          .frame(minHeight: 40)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      theme.surfaceColor,
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(theme.borderColor, lineWidth: 0.6)
    }
    .sheet(item: $browserDestination) { destination in
      InAppBrowserView(url: destination.url)
        .ignoresSafeArea()
    }
    .sheet(isPresented: $showingAllSheet) {
      AnswerSourcesSheet(
        sources: items.map(\.answerSource),
        title: "Search Results"
      )
    }
  }
}

private struct ChatInlineReasoningDisclosure: View {
  let text: String
  let isStreaming: Bool
  let persistedDurationSeconds: Int?

  @Environment(\.appFoundationTheme) private var theme
  @State private var expanded = false
  @State private var showSheet = false

  private var title: String {
    if isStreaming {
      return "Thinking…"
    }
    if let persistedDurationSeconds, persistedDurationSeconds > 0 {
      return "Thought for \(ChatReasoningDurationFormatter.format(seconds: persistedDurationSeconds))"
    }
    return "Thought"
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 4) {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            expanded.toggle()
          }
        } label: {
          HStack(spacing: 6) {
            Group {
              if isStreaming {
                ProgressView()
                  .controlSize(.mini)
              } else {
                Image(systemName: "brain")
                  .font(.system(size: 12, weight: .semibold))
              }
            }
            .frame(width: 14, height: 14)

            if isStreaming {
              Text(title)
                .phaseAnimator([false, true]) { content, phase in
                  content.opacity(phase ? 0.45 : 1)
                } animation: { _ in
                  .easeInOut(duration: 0.8)
                }
            } else {
              Text(title)
                .lineLimit(1)
            }

            Image(systemName: "chevron.right")
              .font(.system(size: 10.5, weight: .semibold))
              .rotationEffect(.degrees(expanded ? 90 : 0))
          }
          .imageScale(.small)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
          .padding(.vertical, 5)
          .frame(minHeight: 32)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isStreaming ? "Thinking" : "Reasoning")
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")

        if expanded {
          CopyButton(text: text, accessibilityTitle: "Copy reasoning", size: .compact)

          Button {
            showSheet = true
          } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
              .font(.system(size: 11.5, weight: .semibold))
              .imageScale(.small)
              .foregroundStyle(theme.secondaryForegroundColor)
              .frame(width: 32, height: 32)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Open reasoning in sheet")
        }
      }

      if expanded {
        Text(text)
          .font(.system(size: 13.5))
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineSpacing(4)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.leading, 12)
          .padding(.vertical, 4)
          .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
              .fill(theme.borderColor)
              .frame(width: 2)
              .padding(.vertical, 2)
              .accessibilityHidden(true)
          }
          .padding(.top, 2)
      }
    }
    .sheet(isPresented: $showSheet) {
      ReasoningSheet(reasoning: text)
    }
  }
}

// MARK: - In-Chat Search

nonisolated struct ChatInChatFindMatch: Identifiable, Equatable, Sendable {
  let id: String
  let messageID: ChatMessageID
  let role: ChatMessageRole
  let occurrenceInMessage: Int
  let snippet: String
  let matchStartOffset: Int
  let matchEndOffset: Int
}

nonisolated struct ChatInChatFindIndex: Equatable, Sendable {
  let query: String
  let matches: [ChatInChatFindMatch]

  static let empty = ChatInChatFindIndex(query: "", matches: [])

  var totalMatches: Int { matches.count }
}

nonisolated struct ChatInChatFindScrollTarget: Equatable, Sendable {
  let id = UUID()
  let messageID: ChatMessageID
  let needsLayoutSettle: Bool
  let isSameMessage: Bool
  let messageAnchor: UnitPoint

  init(
    messageID: ChatMessageID,
    needsLayoutSettle: Bool = false,
    isSameMessage: Bool = false,
    messageAnchor: UnitPoint = .center
  ) {
    self.messageID = messageID
    self.needsLayoutSettle = needsLayoutSettle
    self.isSameMessage = isSameMessage
    self.messageAnchor = messageAnchor
  }
}

nonisolated struct ChatInChatFindScrollRequest: Equatable, Sendable {
  let token: UUID
  let delayMilliseconds: Int
  let needsSecondSettle: Bool
}

@MainActor
final class ChatInChatFindScrollBridge {
  weak var activeAnchorView: UIView?
  var isUserDragging: () -> Bool = { false }
  var onBeforeScroll: () -> Void = {}
  var onAfterScroll: (UUID) -> Void = { _ in }
}

private struct ChatInChatFindScrollRequestKey: EnvironmentKey {
  static let defaultValue: ChatInChatFindScrollRequest? = nil
}

private struct ChatInChatFindScrollBridgeKey: EnvironmentKey {
  static let defaultValue: ChatInChatFindScrollBridge? = nil
}

extension EnvironmentValues {
  var chatInChatFindScrollRequest: ChatInChatFindScrollRequest? {
    get { self[ChatInChatFindScrollRequestKey.self] }
    set { self[ChatInChatFindScrollRequestKey.self] = newValue }
  }

  var chatInChatFindScrollBridge: ChatInChatFindScrollBridge? {
    get { self[ChatInChatFindScrollBridgeKey.self] }
    set { self[ChatInChatFindScrollBridgeKey.self] = newValue }
  }
}

extension View {
  @ViewBuilder
  func chatInChatFindScrollTarget(
    isActive: Bool,
    relativeY: CGFloat = 0.5,
    scrollHorizontally: Bool = false
  ) -> some View {
    if isActive {
      background(
        ChatInChatFindScrollAnchor(
          relativeY: relativeY,
          scrollHorizontally: scrollHorizontally
        )
        .allowsHitTesting(false)
      )
    } else {
      self
    }
  }
}

private struct ChatInChatFindScrollAnchor: UIViewRepresentable {
  let relativeY: CGFloat
  let scrollHorizontally: Bool

  @Environment(\.chatInChatFindScrollRequest) private var request
  @Environment(\.chatInChatFindScrollBridge) private var bridge

  func makeUIView(context: Context) -> ChatInChatFindScrollAnchorView {
    let view = ChatInChatFindScrollAnchorView()
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    view.update(request: request, relativeY: relativeY, scrollHorizontally: scrollHorizontally, bridge: bridge)
    return view
  }

  func updateUIView(_ uiView: ChatInChatFindScrollAnchorView, context: Context) {
    uiView.update(request: request, relativeY: relativeY, scrollHorizontally: scrollHorizontally, bridge: bridge)
  }

  static func dismantleUIView(_ uiView: ChatInChatFindScrollAnchorView, coordinator: ()) {
    uiView.cancelPendingScroll()
  }
}

@MainActor
private final class ChatInChatFindScrollAnchorView: UIView {
  private var pendingRequest: ChatInChatFindScrollRequest?
  private var lastHandledToken: UUID?
  private var relativeY: CGFloat = 0.5
  private var scrollHorizontally = false
  private weak var bridge: ChatInChatFindScrollBridge?
  private var scrollTask: Task<Void, Never>?

  func cancelPendingScroll() {
    scrollTask?.cancel()
    scrollTask = nil
    if bridge?.activeAnchorView === self {
      bridge?.activeAnchorView = nil
    }
  }

  func update(
    request: ChatInChatFindScrollRequest?,
    relativeY: CGFloat,
    scrollHorizontally: Bool,
    bridge: ChatInChatFindScrollBridge?
  ) {
    self.relativeY = min(max(relativeY, 0), 1)
    self.scrollHorizontally = scrollHorizontally
    self.bridge = bridge
    guard let request else { return }
    pendingRequest = request
    scheduleScrollIfNeeded()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil {
      bridge?.activeAnchorView = self
      scheduleScrollIfNeeded()
    } else {
      if bridge?.activeAnchorView === self {
        bridge?.activeAnchorView = nil
      }
      scrollTask?.cancel()
      scrollTask = nil
    }
  }

  private func scheduleScrollIfNeeded() {
    guard window != nil,
      let request = pendingRequest,
      lastHandledToken != request.token
    else { return }

    lastHandledToken = request.token
    scrollTask?.cancel()
    scrollTask = Task { @MainActor [weak self] in
      guard let self else { return }
      if request.delayMilliseconds > 0 {
        do {
          try await Task.sleep(for: .milliseconds(request.delayMilliseconds))
        } catch {
          return
        }
      } else {
        await Task.yield()
      }
      guard !Task.isCancelled, self.window != nil else { return }
      if self.bridge?.isUserDragging() == true { return }

      self.performCenterScroll(token: request.token, animated: true)

      if request.needsSecondSettle {
        do {
          try await Task.sleep(for: .milliseconds(220))
        } catch {
          return
        }
        guard !Task.isCancelled, self.window != nil else { return }
        if self.bridge?.isUserDragging() == true { return }
        self.performCenterScroll(token: request.token, animated: true)
      }

      do {
        try await Task.sleep(for: .milliseconds(260))
      } catch {
        return
      }
      guard !Task.isCancelled else { return }
      self.bridge?.onAfterScroll(request.token)
    }
  }

  private func performCenterScroll(token: UUID, animated: Bool) {
    guard bounds.height > 0, let scrollView = enclosingVerticalScrollView() else { return }

    if scrollHorizontally, let horizontalScroll = enclosingHorizontalScrollView(below: scrollView) {
      let rectInHorizontal = convert(bounds, to: horizontalScroll)
      let visibleWidth = horizontalScroll.bounds.width
        - horizontalScroll.adjustedContentInset.left
        - horizontalScroll.adjustedContentInset.right
      if visibleWidth > 20, horizontalScroll.contentSize.width > visibleWidth + 2 {
        let desiredX = rectInHorizontal.midX - horizontalScroll.adjustedContentInset.left - (visibleWidth / 2)
        let minX = -horizontalScroll.adjustedContentInset.left
        let maxX = max(
          minX,
          horizontalScroll.contentSize.width - horizontalScroll.bounds.width + horizontalScroll.adjustedContentInset.right
        )
        let clampedX = min(max(desiredX, minX), maxX)
        if abs(horizontalScroll.contentOffset.x - clampedX) > 4 {
          horizontalScroll.setContentOffset(
            CGPoint(x: clampedX, y: horizontalScroll.contentOffset.y),
            animated: animated
          )
        }
      }
    }

    let effectiveY = bounds.height <= 64 ? 0.5 : relativeY
    let targetLocalY = bounds.height * effectiveY
    let pointInScrollView = convert(CGPoint(x: bounds.midX, y: targetLocalY), to: scrollView)
    let insets = scrollView.adjustedContentInset
    let visibleHeight = scrollView.bounds.height - insets.top - insets.bottom
    guard visibleHeight > 20 else { return }

    let desiredOffsetY = pointInScrollView.y - insets.top - (visibleHeight / 2)
    let minOffsetY = -insets.top
    let maxOffsetY = max(
      minOffsetY,
      scrollView.contentSize.height - scrollView.bounds.height + insets.bottom
    )
    let clampedOffsetY = min(max(desiredOffsetY, minOffsetY), maxOffsetY)

    if abs(scrollView.contentOffset.y - clampedOffsetY) > 3 {
      bridge?.onBeforeScroll()
      scrollView.setContentOffset(
        CGPoint(x: scrollView.contentOffset.x, y: clampedOffsetY),
        animated: animated
      )
    }
  }

  private func enclosingVerticalScrollView() -> UIScrollView? {
    var cursor = superview
    var fallback: UIScrollView?
    while let view = cursor {
      if let collection = view as? UICollectionView {
        return collection
      }
      if let scroll = view as? UIScrollView,
        scroll.contentSize.height > scroll.bounds.height + 1
      {
        fallback = scroll
      }
      cursor = view.superview
    }
    return fallback
  }

  private func enclosingHorizontalScrollView(below verticalScrollView: UIScrollView) -> UIScrollView? {
    var cursor = superview
    while let view = cursor, view !== verticalScrollView {
      if let scroll = view as? UIScrollView,
        !(scroll is UICollectionView),
        scroll.contentSize.width > scroll.bounds.width + 1
      {
        return scroll
      }
      cursor = view.superview
    }
    return nil
  }
}

nonisolated enum ChatInChatFindMarkdownListKind: Equatable, Sendable {
  case unordered
  case ordered(String)
  case task(completed: Bool)
}

nonisolated struct ChatInChatFindMarkdownListItem: Equatable, Sendable {
  let kind: ChatInChatFindMarkdownListKind
  let indentLevel: Int
  let body: String
}

nonisolated enum ChatInChatFindMarkdownBlock: Equatable, Sendable {
  case thematicBreak
  case heading(level: Int, text: String)
  case blockquote(String)
  case list([ChatInChatFindMarkdownListItem])
  case paragraph(String)
}

nonisolated enum ChatInChatFindSupport {
  private static let leadingContextCharacters = 48
  private static let trailingContextCharacters = 104
  private static let wordSnapBudget = 14

  static func matchHighlightColor(for colorScheme: ColorScheme) -> Color {
    colorScheme == .dark ? Color.yellow.opacity(0.28) : Color.yellow.opacity(0.36)
  }

  static func activeMatchHighlightColor(for colorScheme: ColorScheme) -> Color {
    colorScheme == .dark ? Color.orange.opacity(0.58) : Color.orange.opacity(0.52)
  }

  /// Estimates the vertical position (0...1) of a specific occurrence inside a
  /// single text view so tall code blocks, long user messages, and multi-line
  /// paragraphs can center the active line rather than the middle of the block.
  static func relativeVerticalOffset(
    forOccurrence occurrence: Int,
    query: String,
    in text: String
  ) -> CGFloat {
    guard !query.isEmpty, !text.isEmpty, occurrence >= 0 else { return 0.5 }
    var searchStart = text.startIndex
    var current = 0
    while searchStart < text.endIndex,
      let found = text.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<text.endIndex
      )
    {
      if current == occurrence {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.count >= 3 {
          let lineIndex = text[..<found.lowerBound].reduce(into: 0) { count, ch in
            if ch == "\n" { count += 1 }
          }
          return min(max((CGFloat(lineIndex) + 0.5) / CGFloat(lines.count), 0.02), 0.98)
        }
        let totalChars = max(text.count, 1)
        let lower = text.distance(from: text.startIndex, to: found.lowerBound)
        let upper = text.distance(from: text.startIndex, to: found.upperBound)
        let mid = CGFloat(lower + upper) / 2.0
        return min(max(mid / CGFloat(totalChars), 0.05), 0.95)
      }
      current += 1
      searchStart = found.upperBound
    }
    return 0.5
  }

  /// Picks a coarse `ScrollViewProxy` anchor for realizing a message row based
  /// on where the target occurrence falls within that message.
  static func estimatedMessageAnchor(
    occurrenceInMessage: Int,
    totalInMessage: Int
  ) -> UnitPoint {
    guard totalInMessage > 1 else { return .center }
    let ratio = Double(occurrenceInMessage) / Double(max(totalInMessage - 1, 1))
    if ratio <= 0.25 { return .top }
    if ratio >= 0.75 { return .bottom }
    return .center
  }

  /// Searches only visible user-facing text in a single conversation's user and
  /// assistant messages (excluding collapsed reasoning, raw Markdown syntax,
  /// hidden URLs, display LaTeX, and Mermaid diagram source).
  static func search(query rawQuery: String, in messages: [ChatMessage]) -> ChatInChatFindIndex {
    let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return .empty }

    var matches: [ChatInChatFindMatch] = []

    for message in messages {
      var occurrenceInMessage = 0
      let segments = visibleTextSegments(for: message)

      for text in segments where !text.isEmpty {
        var searchStart = text.startIndex
        while searchStart < text.endIndex,
          let found = text.range(
            of: query,
            options: [.caseInsensitive, .diacriticInsensitive],
            range: searchStart..<text.endIndex
          )
        {
          let excerpt = makeExcerpt(in: text, matchRange: found)
          matches.append(
            ChatInChatFindMatch(
              id: "\(message.id.rawValue)-\(occurrenceInMessage)",
              messageID: message.id,
              role: message.role,
              occurrenceInMessage: occurrenceInMessage,
              snippet: excerpt.snippet,
              matchStartOffset: excerpt.matchStartOffset,
              matchEndOffset: excerpt.matchEndOffset
            )
          )
          occurrenceInMessage += 1
          searchStart = found.upperBound
        }
      }
    }

    return ChatInChatFindIndex(query: query, matches: matches)
  }

  static func containsMatch(in text: String, query: String) -> Bool {
    guard !query.isEmpty, !text.isEmpty else { return false }
    return text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
  }

  static func matchCount(in text: String, query: String) -> Int {
    guard !query.isEmpty, !text.isEmpty else { return 0 }
    var count = 0
    var searchStart = text.startIndex
    while searchStart < text.endIndex,
      let found = text.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<text.endIndex
      )
    {
      count += 1
      searchStart = found.upperBound
    }
    return count
  }

  static func matchCount(inMarkdownSegment markdown: String, query: String) -> Int {
    guard !query.isEmpty, !markdown.isEmpty else { return 0 }
    return visibleTextSegments(forMarkdownSegment: markdown).reduce(0) { partial, text in
      partial + matchCount(in: text, query: query)
    }
  }

  static func matchCount(in table: ParsedMarkdownTable, query: String) -> Int {
    guard !query.isEmpty else { return 0 }
    var total = 0
    for header in table.headers {
      total += matchCount(in: visiblePlainText(fromInlineMarkdown: header), query: query)
    }
    for row in table.rows {
      for cell in row {
        total += matchCount(in: visiblePlainText(fromInlineMarkdown: cell), query: query)
      }
    }
    return total
  }

  static func matchCount(inAssistantMarkdown markdown: String, query: String) -> Int {
    guard !query.isEmpty, !markdown.isEmpty else { return 0 }
    return visibleTextSegments(forAssistantMarkdown: markdown).reduce(0) { partial, text in
      partial + matchCount(in: text, query: query)
    }
  }

  static func assistantMarkdownContainsMatch(_ markdown: String, query: String) -> Bool {
    matchCount(inAssistantMarkdown: markdown, query: query) > 0
  }

  static func matchCount(in block: PreparedMarkdownMessage.Block, query: String) -> Int {
    guard !query.isEmpty else { return 0 }
    switch block {
    case .markdown(let segments):
      return segments.reduce(0) { partial, segment in
        partial + matchCount(inMarkdownSegment: segment.text, query: query)
      }
    case .code(let language, let content, _):
      guard !AnswerContentParser.isMermaidLanguage(language) else { return 0 }
      return matchCount(in: content, query: query)
    case .table(let table, _):
      return matchCount(in: table, query: query)
    case .callout(_, let body):
      return matchCount(inAssistantMarkdown: body, query: query)
    case .details(let summary, let body, _):
      return matchCount(in: summary, query: query)
        + matchCount(inAssistantMarkdown: body, query: query)
    case .footnotes(let footnotes):
      return footnotes.reduce(0) { partial, footnote in
        let plain = visiblePlainText(fromInlineMarkdown: footnote.body)
        return partial + matchCount(in: plain, query: query)
      }
    case .math:
      return 0
    }
  }

  static func applyHighlights(
    to attributed: AttributedString,
    query: String,
    highlightColor: Color,
    activeColor: Color,
    activeOccurrence: Int? = nil
  ) -> AttributedString {
    guard !query.isEmpty else { return attributed }
    let plain = String(attributed.characters)
    guard containsMatch(in: plain, query: query) else { return attributed }

    var result = attributed
    var searchStart = plain.startIndex
    var occurrence = 0

    while searchStart < plain.endIndex,
      let found = plain.range(
        of: query,
        options: [.caseInsensitive, .diacriticInsensitive],
        range: searchStart..<plain.endIndex
      )
    {
      let lowerOffset = plain.distance(from: plain.startIndex, to: found.lowerBound)
      let upperOffset = plain.distance(from: plain.startIndex, to: found.upperBound)
      if let attrRange = characterRange(in: result, lowerOffset: lowerOffset, upperOffset: upperOffset) {
        let isCurrent = activeOccurrence == occurrence
        result[attrRange].swiftUI.backgroundColor = isCurrent ? activeColor : highlightColor
      }
      occurrence += 1
      searchStart = found.upperBound
    }

    return result
  }

  static func visibleTextSegments(for message: ChatMessage) -> [String] {
    guard message.role == .user || message.role == .assistant else { return [] }
    guard !message.content.isEmpty else { return [] }

    if message.role == .user {
      return [message.content]
    }

    return visibleTextSegments(forAssistantMarkdown: message.content)
  }

  static func visibleTextSegments(forAssistantMarkdown markdown: String) -> [String] {
    guard !markdown.isEmpty else { return [] }
    var segments: [String] = []
    for block in AnswerContentParser.parse(markdown) {
      switch block {
      case .markdown(let text):
        for mathSegment in AnswerContentParser.splitMarkdownForInlineMath(text) {
          segments.append(contentsOf: visibleTextSegments(forMarkdownSegment: mathSegment.text))
        }
      case .code(let language, let content):
        if !AnswerContentParser.isMermaidLanguage(language), !content.isEmpty {
          segments.append(content)
        }
      case .table(let table):
        for header in table.headers {
          let plain = visiblePlainText(fromInlineMarkdown: header)
          if !plain.isEmpty { segments.append(plain) }
        }
        for row in table.rows {
          for cell in row {
            let plain = visiblePlainText(fromInlineMarkdown: cell)
            if !plain.isEmpty { segments.append(plain) }
          }
        }
      case .callout(_, let body):
        segments.append(contentsOf: visibleTextSegments(forAssistantMarkdown: body))
      case .details(let summary, let body):
        if !summary.isEmpty {
          segments.append(summary)
        }
        segments.append(contentsOf: visibleTextSegments(forAssistantMarkdown: body))
      case .footnotes(let footnotes):
        for footnote in footnotes {
          let plain = visiblePlainText(fromInlineMarkdown: footnote.body)
          if !plain.isEmpty { segments.append(plain) }
        }
      case .math:
        break
      }
    }
    return segments
  }

  static func visibleTextSegments(forMarkdownSegment markdown: String) -> [String] {
    var result: [String] = []
    for block in parseMarkdownBlocks(markdown) {
      switch block {
      case .thematicBreak:
        break
      case .heading(_, let text):
        let plain = visiblePlainText(fromInlineMarkdown: text)
        if !plain.isEmpty { result.append(plain) }
      case .blockquote(let text):
        let plain = visiblePlainText(fromInlineMarkdown: text)
        if !plain.isEmpty { result.append(plain) }
      case .list(let items):
        for item in items {
          let plain = visiblePlainText(fromInlineMarkdown: item.body)
          if !plain.isEmpty { result.append(plain) }
        }
      case .paragraph(let text):
        let plain = visiblePlainText(fromInlineMarkdown: text)
        if !plain.isEmpty { result.append(plain) }
      }
    }
    return result
  }

  static func parseMarkdownBlocks(_ markdown: String) -> [ChatInChatFindMarkdownBlock] {
    let lines = markdown.components(separatedBy: .newlines)
    var blocks: [ChatInChatFindMarkdownBlock] = []
    var index = 0

    while index < lines.count {
      let line = lines[index]
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.isEmpty {
        index += 1
        continue
      }

      if isThematicBreak(trimmed) {
        blocks.append(.thematicBreak)
        index += 1
        continue
      }

      if let heading = parseHeading(trimmed) {
        blocks.append(.heading(level: heading.level, text: heading.text))
        index += 1
        continue
      }

      if trimmed.hasPrefix(">") {
        var quoteLines: [String] = []
        while index < lines.count {
          var candidate = lines[index].trimmingCharacters(in: .whitespaces)
          guard candidate.hasPrefix(">") else { break }
          while candidate.hasPrefix(">") {
            let dropped = candidate.dropFirst()
            candidate = dropped.hasPrefix(" ") ? String(dropped.dropFirst()) : String(dropped)
          }
          quoteLines.append(candidate)
          index += 1
        }
        let combined = quoteLines.joined(separator: "\n")
        if !combined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          blocks.append(.blockquote(combined))
        }
        continue
      }

      if parseListItem(line) != nil {
        var rawItems: [(kind: ChatInChatFindMarkdownListKind, rawIndent: Int, body: String)] = []
        while index < lines.count {
          if let item = parseListItem(lines[index]) {
            rawItems.append(item)
            index += 1
          } else if lines[index].trimmingCharacters(in: .whitespaces).isEmpty {
            var lookahead = index + 1
            while lookahead < lines.count,
              lines[lookahead].trimmingCharacters(in: .whitespaces).isEmpty
            {
              lookahead += 1
            }
            if lookahead < lines.count, parseListItem(lines[lookahead]) != nil {
              index = lookahead
            } else {
              break
            }
          } else {
            break
          }
        }
        let levels = normalizedListIndentLevels(for: rawItems.map(\.rawIndent))
        let items = zip(rawItems, levels).map { entry, level in
          ChatInChatFindMarkdownListItem(kind: entry.kind, indentLevel: level, body: entry.body)
        }
        blocks.append(.list(items))
        continue
      }

      var paraLines: [String] = []
      while index < lines.count {
        let candidate = lines[index]
        let candidateTrimmed = candidate.trimmingCharacters(in: .whitespaces)
        if candidateTrimmed.isEmpty
          || isThematicBreak(candidateTrimmed)
          || parseHeading(candidateTrimmed) != nil
          || candidateTrimmed.hasPrefix(">")
          || parseListItem(candidate) != nil
        {
          break
        }
        paraLines.append(candidate)
        index += 1
      }
      let joined = paraLines.joined(separator: "\n")
      if !joined.isEmpty {
        blocks.append(.paragraph(joined))
      }
    }

    return blocks
  }

  static func visiblePlainText(fromInlineMarkdown raw: String) -> String {
    guard !raw.isEmpty else { return "" }
    let sanitized = stripMarkdownImages(raw)
    guard !sanitized.isEmpty else { return "" }
    let hasInlineSyntax = sanitized.contains("*")
      || sanitized.contains("_")
      || sanitized.contains("`")
      || sanitized.contains("~")
      || sanitized.contains("[")
      || sanitized.contains("<")
      || sanitized.contains("\\")
    guard hasInlineSyntax else { return sanitized }

    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    if let attributed = try? AttributedString(markdown: sanitized, options: options) {
      return String(attributed.characters)
    }
    return AnswerContentParser.plainTableCellText(sanitized)
  }

  /// Strips Markdown image embeds (`![alt](url)`) without regex backtracking so
  /// long base64 data URIs or hidden image URLs never match in-chat search.
  static func stripMarkdownImages(_ text: String) -> String {
    guard text.contains("![") else { return text }
    var result = ""
    result.reserveCapacity(text.count)
    var index = text.startIndex

    while index < text.endIndex {
      if text[index] == "!",
        let bracketOpen = text.index(index, offsetBy: 1, limitedBy: text.endIndex),
        bracketOpen < text.endIndex,
        text[bracketOpen] == "["
      {
        var cursor = text.index(after: bracketOpen)
        var bracketDepth = 1
        while cursor < text.endIndex && bracketDepth > 0 {
          let ch = text[cursor]
          if ch == "\\", let next = text.index(cursor, offsetBy: 1, limitedBy: text.endIndex), next < text.endIndex {
            cursor = text.index(after: next)
            continue
          }
          if ch == "[" { bracketDepth += 1 }
          else if ch == "]" { bracketDepth -= 1 }
          cursor = text.index(after: cursor)
        }
        if bracketDepth == 0, cursor < text.endIndex, text[cursor] == "(" {
          var parenCursor = text.index(after: cursor)
          var parenDepth = 1
          while parenCursor < text.endIndex && parenDepth > 0 {
            let ch = text[parenCursor]
            if ch == "\\", let next = text.index(parenCursor, offsetBy: 1, limitedBy: text.endIndex), next < text.endIndex {
              parenCursor = text.index(after: next)
              continue
            }
            if ch == "(" { parenDepth += 1 }
            else if ch == ")" { parenDepth -= 1 }
            parenCursor = text.index(after: parenCursor)
          }
          if parenDepth == 0 {
            index = parenCursor
            continue
          }
        }
      }
      result.append(text[index])
      index = text.index(after: index)
    }
    return result
  }

  private static func isThematicBreak(_ trimmed: String) -> Bool {
    guard trimmed.count >= 3 else { return false }
    var marker: Character?
    var count = 0
    for ch in trimmed {
      if ch == " " || ch == "\t" { continue }
      if ch == "-" || ch == "*" || ch == "_" {
        if let existing = marker, existing != ch { return false }
        marker = ch
        count += 1
      } else {
        return false
      }
    }
    return count >= 3
  }

  private static func parseHeading(_ trimmed: String) -> (level: Int, text: String)? {
    var level = 0
    var cursor = trimmed.startIndex
    while cursor < trimmed.endIndex, trimmed[cursor] == "#", level < 6 {
      level += 1
      cursor = trimmed.index(after: cursor)
    }
    guard level > 0, cursor < trimmed.endIndex, trimmed[cursor] == " " || trimmed[cursor] == "\t" else {
      return nil
    }
    var content = String(trimmed[cursor...]).trimmingCharacters(in: .whitespaces)
    while content.hasSuffix("#") {
      let withoutHash = content.dropLast()
      if withoutHash.isEmpty || withoutHash.last == " " || withoutHash.last == "\t" || withoutHash.last == "#" {
        content = String(withoutHash)
      } else {
        break
      }
    }
    content = content.trimmingCharacters(in: .whitespaces)
    guard !content.isEmpty else { return nil }
    return (level, content)
  }

  private static func parseListItem(
    _ line: String
  ) -> (kind: ChatInChatFindMarkdownListKind, rawIndent: Int, body: String)? {
    var rawIndent = 0
    var cursor = line.startIndex
    while cursor < line.endIndex {
      let ch = line[cursor]
      if ch == " " {
        rawIndent += 1
        cursor = line.index(after: cursor)
      } else if ch == "\t" {
        rawIndent += 2
        cursor = line.index(after: cursor)
      } else {
        break
      }
    }
    guard cursor < line.endIndex else { return nil }
    let remainder = line[cursor...]

    if let first = remainder.first, first == "-" || first == "*" || first == "+" {
      let afterMarker = remainder.index(after: remainder.startIndex)
      if afterMarker < remainder.endIndex, remainder[afterMarker] == " " || remainder[afterMarker] == "\t" {
        var bodyStart = remainder.index(after: afterMarker)
        while bodyStart < remainder.endIndex, remainder[bodyStart] == " " || remainder[bodyStart] == "\t" {
          bodyStart = remainder.index(after: bodyStart)
        }
        let body = String(remainder[bodyStart...])
        if body.hasPrefix("[ ] ") || body.hasPrefix("[x] ") || body.hasPrefix("[X] ") {
          let completed = body.hasPrefix("[x] ") || body.hasPrefix("[X] ")
          let taskBody = body.dropFirst(4).drop(while: { $0 == " " || $0 == "\t" })
          return (.task(completed: completed), rawIndent, String(taskBody))
        }
        return (.unordered, rawIndent, body)
      }
    }

    var digitEnd = remainder.startIndex
    var digitCount = 0
    while digitEnd < remainder.endIndex, remainder[digitEnd].isASCII, remainder[digitEnd].isNumber, digitCount < 9 {
      digitCount += 1
      digitEnd = remainder.index(after: digitEnd)
    }
    if digitCount > 0, digitEnd < remainder.endIndex {
      let delimiter = remainder[digitEnd]
      if delimiter == "." || delimiter == ")" {
        let afterDelimiter = remainder.index(after: digitEnd)
        if afterDelimiter < remainder.endIndex, remainder[afterDelimiter] == " " || remainder[afterDelimiter] == "\t" {
          let marker = String(remainder[remainder.startIndex...digitEnd])
          var bodyStart = remainder.index(after: afterDelimiter)
          while bodyStart < remainder.endIndex, remainder[bodyStart] == " " || remainder[bodyStart] == "\t" {
            bodyStart = remainder.index(after: bodyStart)
          }
          let body = String(remainder[bodyStart...])
          return (.ordered(marker), rawIndent, body)
        }
      }
    }

    return nil
  }

  private static func normalizedListIndentLevels(for rawIndents: [Int]) -> [Int] {
    var stack: [Int] = []
    var levels: [Int] = []
    levels.reserveCapacity(rawIndents.count)
    for raw in rawIndents {
      while let top = stack.last, raw < top {
        stack.removeLast()
      }
      if stack.isEmpty || raw > stack.last! {
        stack.append(raw)
      }
      levels.append(max(0, stack.count - 1))
    }
    return levels
  }

  static func nextMatchIndex(current: Int?, delta: Int, count: Int) -> Int? {
    guard count > 0 else { return nil }
    let base = current.map { min(max($0, 0), count - 1) } ?? (delta >= 0 ? -1 : 0)
    return ((base + delta) % count + count) % count
  }

  static func attributedSnippet(
    for match: ChatInChatFindMatch,
    query: String,
    isActive: Bool,
    baseColor: Color,
    matchForeground: Color,
    activeHighlight: Color
  ) -> AttributedString {
    var attributed = AttributedString(match.snippet)
    attributed.swiftUI.foregroundColor = baseColor

    let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmedQuery.isEmpty {
      let plain = match.snippet
      var searchStart = plain.startIndex
      while searchStart < plain.endIndex,
        let found = plain.range(
          of: trimmedQuery,
          options: [.caseInsensitive, .diacriticInsensitive],
          range: searchStart..<plain.endIndex
        )
      {
        let lowerOffset = plain.distance(from: plain.startIndex, to: found.lowerBound)
        let upperOffset = plain.distance(from: plain.startIndex, to: found.upperBound)
        if let attrRange = characterRange(in: attributed, lowerOffset: lowerOffset, upperOffset: upperOffset) {
          attributed[attrRange].swiftUI.foregroundColor = matchForeground
          attributed[attrRange].swiftUI.font = .system(size: 16, weight: .semibold)
        }
        searchStart = found.upperBound
      }
    }

    if isActive,
      let activeRange = characterRange(
        in: attributed,
        lowerOffset: match.matchStartOffset,
        upperOffset: match.matchEndOffset
      )
    {
      attributed[activeRange].swiftUI.foregroundColor = matchForeground
      attributed[activeRange].swiftUI.font = .system(size: 16, weight: .semibold)
      attributed[activeRange].swiftUI.backgroundColor = activeHighlight
    }

    return attributed
  }

  private static func characterRange(
    in attributed: AttributedString,
    lowerOffset: Int,
    upperOffset: Int
  ) -> Range<AttributedString.Index>? {
    let count = attributed.characters.count
    let clampedLower = min(max(lowerOffset, 0), count)
    let clampedUpper = min(max(upperOffset, 0), count)
    guard clampedLower < clampedUpper else { return nil }
    let start = attributed.characters.index(attributed.startIndex, offsetBy: clampedLower)
    let end = attributed.characters.index(attributed.startIndex, offsetBy: clampedUpper)
    return start..<end
  }

  private static func makeExcerpt(
    in text: String,
    matchRange: Range<String.Index>
  ) -> (snippet: String, matchStartOffset: Int, matchEndOffset: Int) {
    var windowStart = text.index(
      matchRange.lowerBound,
      offsetBy: -leadingContextCharacters,
      limitedBy: text.startIndex
    ) ?? text.startIndex

    if windowStart > text.startIndex {
      let snapLimit = text.index(
        windowStart,
        offsetBy: wordSnapBudget,
        limitedBy: matchRange.lowerBound
      ) ?? matchRange.lowerBound
      if let spaceIndex = text[windowStart..<snapLimit].firstIndex(where: \.isWhitespace) {
        let afterSpace = text.index(after: spaceIndex)
        if afterSpace <= matchRange.lowerBound {
          windowStart = afterSpace
        }
      }
    }

    var windowEnd = text.index(
      matchRange.upperBound,
      offsetBy: trailingContextCharacters,
      limitedBy: text.endIndex
    ) ?? text.endIndex

    if windowEnd < text.endIndex {
      let snapStart = text.index(
        windowEnd,
        offsetBy: -wordSnapBudget,
        limitedBy: matchRange.upperBound
      ) ?? matchRange.upperBound
      if let spaceIndex = text[snapStart..<windowEnd].lastIndex(where: \.isWhitespace),
        spaceIndex >= matchRange.upperBound
      {
        windowEnd = spaceIndex
      }
    }

    let rawPrefix = collapseWhitespace(text[windowStart..<matchRange.lowerBound], trimLeading: true, trimTrailing: false)
    let rawMatch = collapseWhitespace(text[matchRange], trimLeading: false, trimTrailing: false)
    let rawSuffix = collapseWhitespace(text[matchRange.upperBound..<windowEnd], trimLeading: false, trimTrailing: true)

    let leadingEllipsis = windowStart > text.startIndex ? "…" : ""
    let trailingEllipsis = windowEnd < text.endIndex ? "…" : ""

    let prefix = leadingEllipsis + rawPrefix
    let suffix = rawSuffix + trailingEllipsis
    let snippet = prefix + rawMatch + suffix
    let startOffset = prefix.count
    let endOffset = startOffset + rawMatch.count
    return (snippet, startOffset, endOffset)
  }

  private static func collapseWhitespace(
    _ substring: Substring,
    trimLeading: Bool,
    trimTrailing: Bool
  ) -> String {
    var result = ""
    result.reserveCapacity(substring.count)
    var previousWasSpace = false

    for character in substring {
      if character.isWhitespace || character.isNewline {
        if !previousWasSpace {
          result.append(" ")
          previousWasSpace = true
        }
      } else {
        result.append(character)
        previousWasSpace = false
      }
    }

    if trimLeading {
      while result.first == " " {
        result.removeFirst()
      }
    }
    if trimTrailing {
      while result.last == " " {
        result.removeLast()
      }
    }
    return result
  }
}

struct ChatInChatFindBar: View {
  @Binding var query: String
  let focusToken: Int
  let activeIndex: Int?
  let totalMatches: Int
  let onFocusSearch: () -> Void
  let onSubmitSearch: () -> Void
  let onPrevious: () -> Void
  let onNext: () -> Void
  let onClose: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @FocusState private var isFocused: Bool

  private var trimmedQuery: String {
    query.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var counterText: String? {
    guard !trimmedQuery.isEmpty else { return nil }
    guard totalMatches > 0, let activeIndex else { return "0 of 0" }
    return "\(activeIndex + 1) of \(totalMatches)"
  }

  var body: some View {
    HStack(spacing: 8) {
      Button(action: onClose) {
        Image(systemName: "xmark")
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(theme.primaryForegroundColor)
          .frame(width: 44, height: 44)
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .glassEffect(.regular.interactive(), in: Circle())
      .accessibilityLabel("Close search")

      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass")
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityHidden(true)

        TextField(
          "",
          text: $query,
          prompt: Text("Find in chat")
            .foregroundStyle(theme.secondaryForegroundColor)
        )
        .font(.system(size: 16))
        .foregroundStyle(theme.primaryForegroundColor)
        .tint(theme.accentColor)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.search)
        .focused($isFocused)
        .onSubmit(onSubmitSearch)
        .frame(maxWidth: .infinity, alignment: .leading)

        if let counterText {
          Text(counterText)
            .font(.system(size: 13.5, weight: .medium).monospacedDigit())
            .foregroundStyle(totalMatches == 0 ? Color.red.opacity(0.85) : theme.secondaryForegroundColor)
            .lineLimit(1)
            .fixedSize()
        }
      }
      .padding(.horizontal, 14)
      .frame(height: 44)
      .contentShape(Capsule())
      .onTapGesture {
        isFocused = true
        onFocusSearch()
      }
      .glassEffect(.regular.interactive(), in: Capsule())

      HStack(spacing: 0) {
        Button(action: onPrevious) {
          Image(systemName: "chevron.up")
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.primaryForegroundColor)
            .frame(width: 40, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(totalMatches == 0)
        .opacity(totalMatches == 0 ? 0.35 : 1)
        .accessibilityLabel("Previous match")

        Button(action: onNext) {
          Image(systemName: "chevron.down")
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.primaryForegroundColor)
            .frame(width: 40, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(totalMatches == 0)
        .opacity(totalMatches == 0 ? 0.35 : 1)
        .accessibilityLabel("Next match")
      }
      .glassEffect(.regular.interactive(), in: Capsule())
    }
    .padding(.horizontal, 14)
    .padding(.top, 6)
    .padding(.bottom, 8)
    .onAppear {
      isFocused = true
    }
    .onChange(of: focusToken) { _, _ in
      isFocused = true
    }
    .onChange(of: isFocused) { _, focused in
      if focused {
        onFocusSearch()
      }
    }
  }
}

struct ChatInChatFindSnippetsView: View {
  let query: String
  let matches: [ChatInChatFindMatch]
  let activeIndex: Int?
  let onSelect: (Int) -> Void
  let onDismissKeyboard: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme

  private var activeHighlightColor: Color {
    colorScheme == .dark ? Color.yellow.opacity(0.32) : Color.yellow.opacity(0.42)
  }

  var body: some View {
    Group {
      if matches.isEmpty {
        VStack(spacing: 10) {
          Image(systemName: "magnifyingglass")
            .font(.system(size: 28, weight: .medium))
            .foregroundStyle(theme.secondaryForegroundColor.opacity(0.6))
          Text("No matches for “\(query)”")
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onDismissKeyboard)
      } else {
        ScrollViewReader { proxy in
          ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0) {
              ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
                let isActive = index == activeIndex
                Button {
                  onSelect(index)
                } label: {
                  VStack(alignment: .leading, spacing: 4) {
                    Text(
                      ChatInChatFindSupport.attributedSnippet(
                        for: match,
                        query: query,
                        isActive: isActive,
                        baseColor: theme.secondaryForegroundColor,
                        matchForeground: theme.primaryForegroundColor,
                        activeHighlight: activeHighlightColor
                      )
                    )
                    .font(.system(size: 16))
                    .lineSpacing(3)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                  }
                  .padding(.horizontal, 20)
                  .padding(.vertical, 12)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .id(match.id)

                if index + 1 < matches.count {
                  Rectangle()
                    .fill(theme.borderColor.opacity(0.35))
                    .frame(height: 0.5)
                    .padding(.horizontal, 20)
                }
              }
            }
            .padding(.top, 4)
            .padding(.bottom, 8)
          }
          .scrollDismissesKeyboard(.interactively)
          .onAppear {
            if let activeIndex, matches.indices.contains(activeIndex) {
              proxy.scrollTo(matches[activeIndex].id, anchor: .center)
            }
          }
          .onChange(of: activeIndex) { _, newIndex in
            guard let newIndex, matches.indices.contains(newIndex) else { return }
            withAnimation(.easeInOut(duration: 0.18)) {
              proxy.scrollTo(matches[newIndex].id, anchor: .center)
            }
          }
        }
      }
    }
    .background(theme.backgroundColor)
  }
}
