import AppKit
import BYOKFileImport
import BYOKchatProviderCore
import CoreTransferable
import Foundation
import ImageIO
import QuickLook
import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers

struct MacDroppedImage: Transferable, Sendable {
  let data: Data

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(importedContentType: .image) { data in
      MacDroppedImage(data: data)
    }
  }
}

enum MacAttachmentImporter {
  static let maximumCount = 8
  static let maximumFileBytes = 20 * 1_024 * 1_024
  static let maximumTotalBytes = 40 * 1_024 * 1_024
  static let maximumImagePixelDimension = 4_096

  static func importURLs(_ urls: [URL]) async throws -> [ChatAttachment] {
    guard urls.count <= maximumCount else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }

    return try await Task.detached(priority: .userInitiated) {
      var attachments: [ChatAttachment] = []
      attachments.reserveCapacity(urls.count)
      var totalBytes = 0

      for url in urls {
        let attachment = try loadURL(url)
        totalBytes += attachment.byteCount
        guard totalBytes <= maximumTotalBytes else {
          throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
        }
        attachments.append(attachment)
      }
      return attachments
    }.value
  }

  static func importDroppedImages(_ values: [MacDroppedImage]) async throws -> [ChatAttachment] {
    guard values.count <= maximumCount else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }

    return try await Task.detached(priority: .userInitiated) {
      var attachments: [ChatAttachment] = []
      attachments.reserveCapacity(values.count)
      var totalBytes = 0

      for (index, value) in values.enumerated() {
        let attachment = try preparedImageAttachment(
          data: value.data,
          suggestedName: "image-\(index + 1)"
        )
        totalBytes += attachment.byteCount
        guard totalBytes <= maximumTotalBytes else {
          throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
        }
        attachments.append(attachment)
      }
      return attachments
    }.value
  }

  @MainActor
  private static let pasteboardImageTypes: [NSPasteboard.PasteboardType] = [
    NSPasteboard.PasteboardType(UTType.png.identifier),
    NSPasteboard.PasteboardType(UTType.jpeg.identifier),
    NSPasteboard.PasteboardType(UTType.tiff.identifier),
    NSPasteboard.PasteboardType(UTType.webP.identifier),
    NSPasteboard.PasteboardType(UTType.heic.identifier),
    NSPasteboard.PasteboardType(UTType.gif.identifier),
  ]

  @MainActor
  static func importPasteboard() async throws -> [ChatAttachment] {
    let pasteboard = NSPasteboard.general
    let options: [NSPasteboard.ReadingOptionKey: Any] = [
      .urlReadingFileURLsOnly: true
    ]
    if let values = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [NSURL],
      !values.isEmpty
    {
      return try await importURLs(values.map { $0 as URL })
    }

    for type in pasteboardImageTypes {
      if let data = pasteboard.data(forType: type), !data.isEmpty {
        return try await Task.detached(priority: .userInitiated) {
          [try preparedImageAttachment(data: data, suggestedName: "clipboard-image")]
        }.value
      }
    }

    throw ProviderError.invalidRequest("The clipboard does not contain an image or file.")
  }

  @MainActor
  static func pasteboardContainsAttachment() -> Bool {
    let pasteboard = NSPasteboard.general
    let options: [NSPasteboard.ReadingOptionKey: Any] = [
      .urlReadingFileURLsOnly: true
    ]
    if let values = pasteboard.readObjects(forClasses: [NSURL.self], options: options), !values.isEmpty {
      return true
    }
    return pasteboard.availableType(from: pasteboardImageTypes) != nil
  }

  /// Determines whether `⌘V` in the composer should attach clipboard contents
  /// rather than letting `TextField` perform a plain text paste.
  ///
  /// File URLs always attach (Finder also puts filenames as plain text). Raw
  /// clipboard images attach only when no non-empty plain text is present, so
  /// rich text copied from apps like Word or Keynote still pastes as text.
  @MainActor
  static func pasteboardPrefersAttachmentOnPaste() -> Bool {
    let pasteboard = NSPasteboard.general
    let options: [NSPasteboard.ReadingOptionKey: Any] = [
      .urlReadingFileURLsOnly: true
    ]
    let hasFileURLs =
      (pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [NSURL])?.isEmpty == false
    let hasImageData = pasteboard.availableType(from: pasteboardImageTypes) != nil
    let hasPlainText =
      pasteboard.string(forType: .string)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .isEmpty == false
    return shouldAttachOnPaste(
      hasFileURLs: hasFileURLs,
      hasImageData: hasImageData,
      hasPlainText: hasPlainText
    )
  }

  nonisolated static func shouldAttachOnPaste(
    hasFileURLs: Bool,
    hasImageData: Bool,
    hasPlainText: Bool
  ) -> Bool {
    if hasFileURLs { return true }
    return hasImageData && !hasPlainText
  }

  static func validateCombined(
    existing: [ChatAttachment],
    additions: [ChatAttachment]
  ) throws -> [ChatAttachment] {
    let combined = existing + additions
    guard combined.count <= maximumCount else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }
    guard combined.allSatisfy({ $0.byteCount > 0 && $0.byteCount <= maximumFileBytes }) else {
      throw ProviderError.invalidRequest("Each attachment must be non-empty and no larger than 20 MB.")
    }
    guard combined.reduce(0, { $0 + $1.byteCount }) <= maximumTotalBytes else {
      throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
    }
    return combined
  }

  private static func loadURL(_ url: URL) throws -> ChatAttachment {
    let access = url.startAccessingSecurityScopedResource()
    defer {
      if access { url.stopAccessingSecurityScopedResource() }
    }

    let values = try url.resourceValues(
      forKeys: [.contentTypeKey, .fileSizeKey, .isDirectoryKey, .isRegularFileKey]
    )
    if values.isDirectory == true {
      throw ProviderError.invalidRequest("\(url.lastPathComponent) is a folder and cannot be attached.")
    }
    if values.isRegularFile == false {
      throw ProviderError.invalidRequest("\(url.lastPathComponent) is not a readable file.")
    }

    let options = FileImportOptions(
      maxBytes: maximumFileBytes,
      rejectEmptyFiles: true,
      startAccessingSecurityScopedResource: false,
      imageSpec: ImageTargetSpec(
        maxBytes: maximumFileBytes,
        maxPixelDimension: maximumImagePixelDimension
      )
    )
    do {
      let imported = try FileImporter.read(at: url, options: options)
      return ChatAttachment(
        kind: imported.isImage ? .image : .file,
        filename: imported.filename,
        mimeType: imported.mimeType,
        data: imported.data
      )
    } catch let error as BYOKFileError {
      switch error {
      case .folderNotSupported(let filename):
        throw ProviderError.invalidRequest("\(filename) is a folder and cannot be attached.")
      case .emptyFile(let filename):
        throw ProviderError.invalidRequest("\(filename) is empty.")
      case .fileTooLarge(let filename, _, _), .imageExceedsLimit(let filename, _, _):
        throw ProviderError.invalidRequest("\(filename) is larger than 20 MB.")
      case .imageDecodingFailed:
        throw ProviderError.invalidRequest("The selected image could not be read.")
      default:
        throw ProviderError.invalidRequest(error.localizedDescription)
      }
    }
  }

  /// Preserves PNG/JPEG/GIF/WebP images within size & dimension limits and
  /// normalizes HEIC/TIFF/oversized images to JPEG via `BYOKFileImport`.
  static func preparedImageAttachment(data: Data, suggestedName: String) throws -> ChatAttachment {
    guard !data.isEmpty else {
      throw ProviderError.invalidRequest("The selected image is empty.")
    }
    guard data.count <= maximumFileBytes else {
      throw ProviderError.invalidRequest("The selected image is larger than 20 MB.")
    }
    let base = suggestedName.trimmingCharacters(in: .whitespacesAndNewlines)
    let stem = base.isEmpty ? "image" : base
    let spec = ImageTargetSpec(
      maxBytes: maximumFileBytes,
      maxPixelDimension: maximumImagePixelDimension
    )
    do {
      let normalized = try ImageNormalizer.fitImage(data: data, filename: stem, spec: spec)
      return ChatAttachment(
        kind: .image,
        filename: "\(stem).\(normalized.fileExtension)",
        mimeType: normalized.mimeType,
        data: normalized.data
      )
    } catch let error as BYOKFileError {
      switch error {
      case .imageExceedsLimit:
        throw ProviderError.invalidRequest("The selected image is larger than 20 MB after conversion.")
      case .imageDecodingFailed:
        throw ProviderError.invalidRequest("The selected image could not be read.")
      default:
        throw ProviderError.invalidRequest(error.localizedDescription)
      }
    }
  }

  /// Forces conversion to JPEG via `BYOKFileImport` (used when transcoding
  /// provider-unsupported image formats such as HEIC/TIFF/GIF/WebP).
  static func normalizedImageAttachment(data: Data, suggestedName: String) throws -> ChatAttachment {
    guard !data.isEmpty else {
      throw ProviderError.invalidRequest("The selected image is empty.")
    }
    guard data.count <= maximumFileBytes else {
      throw ProviderError.invalidRequest("The selected image is larger than 20 MB.")
    }
    let base = suggestedName.trimmingCharacters(in: .whitespacesAndNewlines)
    let stem = base.isEmpty ? "image" : base
    let spec = ImageTargetSpec(
      maxBytes: maximumFileBytes,
      maxPixelDimension: maximumImagePixelDimension,
      allowedMIMETypes: []
    )
    do {
      let normalized = try ImageNormalizer.fitImage(data: data, filename: stem, spec: spec)
      return ChatAttachment(
        kind: .image,
        filename: "\(stem).jpg",
        mimeType: "image/jpeg",
        data: normalized.data
      )
    } catch let error as BYOKFileError {
      switch error {
      case .imageExceedsLimit:
        throw ProviderError.invalidRequest("The selected image is larger than 20 MB after conversion.")
      case .imageDecodingFailed:
        throw ProviderError.invalidRequest("The selected image could not be read.")
      default:
        throw ProviderError.invalidRequest(error.localizedDescription)
      }
    }
  }

  /// Transcodes any image attachment whose MIME type is not accepted by
  /// `providerKind` (e.g., HEIC/TIFF for OpenAI/Anthropic/xAI, or WebP/GIF for
  /// xAI) into a fresh JPEG `ChatAttachment` off `@MainActor`. Supported images
  /// and non-image files are returned untouched. Each transcoded copy gets a
  /// fresh `id` so the original stored blob in Library or Projects is never
  /// overwritten or collided with.
  static func transcodeUnsupportedImages(
    _ attachments: [ChatAttachment],
    for providerKind: ProviderKind
  ) async throws -> [ChatAttachment] {
    let needsTranscoding = attachments.contains { attachment in
      attachment.isImage
        && !ModelRequestPolicy.supportsImageMIME(attachment.mimeType, for: providerKind)
    }
    guard needsTranscoding else { return attachments }

    return try await Task.detached(priority: .userInitiated) {
      var result: [ChatAttachment] = []
      result.reserveCapacity(attachments.count)
      for attachment in attachments {
        if attachment.isImage,
          !ModelRequestPolicy.supportsImageMIME(attachment.mimeType, for: providerKind)
        {
          let stem = (attachment.filename as NSString).deletingPathExtension
          let transcoded = try normalizedImageAttachment(
            data: attachment.data,
            suggestedName: stem.isEmpty ? "image" : stem
          )
          result.append(transcoded)
        } else {
          result.append(attachment)
        }
      }
      return result
    }.value
  }
}

enum MacAttachmentPresentation {
  case composer
  case message

  var imageSize: CGSize {
    switch self {
    case .composer: CGSize(width: 96, height: 76)
    case .message: CGSize(width: 132, height: 112)
    }
  }

  var fileWidth: CGFloat {
    switch self {
    case .composer: 132
    case .message: 156
    }
  }
}

struct MacAttachmentStrip: View {
  let attachments: [ChatAttachment]
  var presentation: MacAttachmentPresentation = .message
  var remove: ((String) -> Void)?
  var addAttachment: (() -> Void)? = nil
  var maxAttachments: Int = MacAttachmentImporter.maximumCount
  var isImportingAttachments: Bool = false
  var isEditingDisabled: Bool = false
  var onOpenAttachment: ((ChatAttachment) -> Void)? = nil
  var saveToLibrary: ((ChatAttachment) -> Void)? = nil
  var loadThumbnail: ((String, CGFloat) async -> Data?)?

  private var messageContentWidth: CGFloat? {
    guard presentation == .message, !attachments.isEmpty else { return nil }
    let gaps = CGFloat(9 * max(0, attachments.count - 1))
    let tiles = attachments.reduce(CGFloat(0)) {
      $0 + ($1.isImage ? presentation.imageSize.width : presentation.fileWidth)
    }
    return tiles + gaps + 2
  }

  var body: some View {
    ScrollView(.horizontal) {
      LazyHStack(spacing: 9) {
        ForEach(attachments) { attachment in
          MacAttachmentTile(
            attachment: attachment,
            presentation: presentation,
            remove: isEditingDisabled ? nil : remove,
            onOpenAttachment: onOpenAttachment,
            saveToLibrary: saveToLibrary,
            loadThumbnail: loadThumbnail
          )
        }

        if presentation == .composer,
          attachments.count < maxAttachments,
          let addAttachment
        {
          MacAddAttachmentTile(
            height: presentation.imageSize.height,
            isImporting: isImportingAttachments,
            isDisabled: isEditingDisabled || isImportingAttachments,
            action: addAttachment
          )
        }
      }
      .padding(.horizontal, presentation == .message ? 1 : 0)
      .padding(.vertical, 2)
    }
    .scrollIndicators(.hidden)
    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    .frame(maxWidth: messageContentWidth)
    .frame(height: presentation.imageSize.height + 4)
  }
}

private struct MacAddAttachmentTile: View {
  let height: CGFloat
  let isImporting: Bool
  let isDisabled: Bool
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    let tileShape = RoundedRectangle(cornerRadius: 11, style: .continuous)
    Button(action: action) {
      VStack(spacing: 6) {
        if isImporting {
          ProgressView()
            .controlSize(.small)
        } else {
          Image(systemName: "plus")
            .font(.system(size: 18, weight: .semibold))
        }
        Text(isImporting ? "Adding" : "Add")
          .font(.system(size: 11, weight: .semibold))
      }
      .foregroundStyle(isHovered && !isDisabled ? MacDesignTokens.Colors.accent : MacDesignTokens.Colors.textMuted)
      .frame(width: 72, height: height)
      .background(
        (isHovered && !isDisabled ? MacDesignTokens.Colors.accentSoft.opacity(0.65) : Color.primary.opacity(0.03)),
        in: tileShape
      )
      .overlay(
        tileShape.stroke(
          isHovered && !isDisabled
            ? MacDesignTokens.Colors.accent.opacity(0.55)
            : Color.primary.opacity(0.18),
          style: StrokeStyle(lineWidth: 0.9, dash: [5, 4])
        )
      )
      .contentShape(tileShape)
    }
    .buttonStyle(.plain)
    .disabled(isDisabled)
    .opacity(isDisabled && !isImporting ? MacDesignTokens.Control.disabledOpacity : 1)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
    .help(isImporting ? "Importing attachments…" : "Add another attachment")
    .accessibilityLabel(isImporting ? "Importing attachment" : "Add another attachment")
  }
}

@MainActor
final class MacAttachmentThumbnailCache {
  static let shared = MacAttachmentThumbnailCache()

  private let storage: NSCache<NSString, NSImage> = {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 160
    cache.totalCostLimit = 48 * 1_024 * 1_024
    return cache
  }()

  func image(forKey key: String) -> NSImage? {
    storage.object(forKey: key as NSString)
  }

  func insert(_ image: NSImage, forKey key: String, byteCost: Int) {
    storage.setObject(image, forKey: key as NSString, cost: max(1, byteCost))
  }

  func clear() {
    storage.removeAllObjects()
  }
}

private struct MacDecodedAttachmentBitmap: @unchecked Sendable {
  let cgImage: CGImage
  let pointSize: NSSize
  let byteCost: Int
}

private struct MacAttachmentTile: View {
  private struct LoadTaskKey: Equatable {
    let attachmentID: String
    let isActive: Bool
  }

  let attachment: ChatAttachment
  let presentation: MacAttachmentPresentation
  let remove: ((String) -> Void)?
  let onOpenAttachment: ((ChatAttachment) -> Void)?
  let saveToLibrary: ((ChatAttachment) -> Void)?
  let loadThumbnail: ((String, CGFloat) async -> Data?)?

  @Environment(\.displayScale) private var displayScale
  @Environment(\.macTranscriptIsActive) private var isTranscriptActive
  @State private var image: NSImage?
  @State private var unavailable = false

  private var targetMaxPixelSize: CGFloat {
    max(64, max(presentation.imageSize.width, presentation.imageSize.height) * displayScale)
  }

  private var thumbnailCacheKey: String {
    "\(attachment.id)@\(Int(targetMaxPixelSize.rounded()))"
  }

  private var resolvedImage: NSImage? {
    image ?? MacAttachmentThumbnailCache.shared.image(forKey: thumbnailCacheKey)
  }

  private var hasContextMenu: Bool {
    if presentation == .composer {
      return onOpenAttachment != nil || remove != nil
    }
    return onOpenAttachment != nil || saveToLibrary != nil
  }

  var body: some View {
    let content = ZStack(alignment: .topTrailing) {
      if let onOpenAttachment {
        Button {
          onOpenAttachment(attachment)
        } label: {
          tileBody
        }
        .buttonStyle(.plain)
        .help("Preview \(attachment.filename)")
        .accessibilityHint("Click to preview")
      } else {
        tileBody
      }

      if let remove {
        Button {
          remove(attachment.id)
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 21, height: 21)
            .background(.black.opacity(0.65), in: Circle())
        }
        .buttonStyle(.plain)
        .padding(5)
        .help("Remove \(attachment.filename)")
        .accessibilityLabel("Remove \(attachment.filename)")
      }
    }
    .task(id: LoadTaskKey(attachmentID: attachment.id, isActive: isTranscriptActive)) {
      guard isTranscriptActive else { return }
      await loadImageIfNeeded()
    }
    .onChange(of: isTranscriptActive) { _, active in
      if !active {
        image = nil
      }
    }

    if hasContextMenu {
      content.contextMenu {
        tileContextMenu
      }
    } else {
      content
    }
  }

  @ViewBuilder
  private var tileBody: some View {
    if attachment.isImage {
      imageTile
    } else {
      fileTile
    }
  }

  @ViewBuilder
  private var tileContextMenu: some View {
    if presentation == .composer {
      if let onOpenAttachment {
        Button("Preview", systemImage: "eye") {
          onOpenAttachment(attachment)
        }
      }
      if let remove {
        Button("Remove", systemImage: "trash", role: .destructive) {
          remove(attachment.id)
        }
      }
    } else if presentation == .message {
      if let onOpenAttachment {
        Button("Preview", systemImage: "eye") {
          onOpenAttachment(attachment)
        }
      }
      if let saveToLibrary {
        Button("Save to Library", systemImage: "books.vertical") {
          saveToLibrary(attachment)
        }
      }
    }
  }

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: presentation == .composer ? 11 : 13, style: .continuous)
  }

  private var imageTile: some View {
    ZStack {
      Color.primary.opacity(0.035)
      if let resolvedImage {
        Image(nsImage: resolvedImage)
          .resizable()
          .scaledToFill()
      } else if unavailable {
        VStack(spacing: 5) {
          Image(systemName: "photo.badge.exclamationmark")
          Text("Unavailable")
            .font(.caption2)
        }
        .foregroundStyle(.secondary)
      } else {
        ProgressView()
          .controlSize(.small)
      }
    }
    .frame(width: presentation.imageSize.width, height: presentation.imageSize.height)
    .clipShape(shape)
    .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 1))
    .accessibilityLabel("Image attachment \(attachment.filename)")
  }

  private var fileTile: some View {
    VStack(alignment: .leading, spacing: 5) {
      Image(systemName: fileSymbol)
        .font(.system(size: presentation == .composer ? 19 : 23, weight: .semibold))
        .foregroundStyle(Color.accentColor)

      Spacer(minLength: 0)

      Text(attachment.filename)
        .font(.caption.weight(.semibold))
        .lineLimit(2)

      Text(ByteCountFormatter.string(fromByteCount: Int64(attachment.byteCount), countStyle: .file))
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
    .padding(10)
    .frame(
      width: presentation.fileWidth,
      height: presentation.imageSize.height,
      alignment: .leading
    )
    .background(Color.primary.opacity(0.035), in: shape)
    .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 1))
    .accessibilityElement(children: .combine)
  }

  private var fileSymbol: String {
    let mime = attachment.mimeType.lowercased()
    let ext = (attachment.filename as NSString).pathExtension.lowercased()
    if mime.hasPrefix("audio/")
      || ["m4a", "mp3", "wav", "aac", "aif", "aiff", "caf", "flac"].contains(ext)
    {
      return "waveform"
    }
    if mime.hasPrefix("video/") || ["mp4", "mov", "m4v"].contains(ext) {
      return "film"
    }
    if mime == "application/epub+zip" || ext == "epub" {
      return "book.closed.fill"
    }
    if mime.contains("pdf") || ext == "pdf" { return "doc.richtext.fill" }
    if mime.contains("json") || mime.contains("javascript") { return "curlybraces.square.fill" }
    if attachment.isTextLike { return "doc.text.fill" }
    return "doc.fill"
  }

  private func loadImageIfNeeded() async {
    guard attachment.isImage else { return }
    let key = thumbnailCacheKey
    if let cached = MacAttachmentThumbnailCache.shared.image(forKey: key) {
      image = cached
      unavailable = false
      return
    }

    guard await MacImageWorkLimiter.shared.acquirePermit() else { return }
    defer {
      Task { await MacImageWorkLimiter.shared.releasePermit() }
    }
    guard !Task.isCancelled else { return }

    if let cached = MacAttachmentThumbnailCache.shared.image(forKey: key) {
      image = cached
      unavailable = false
      return
    }

    let maxPixelSize = targetMaxPixelSize
    let sourceData: Data?
    let alreadyDownsampled: Bool
    if !attachment.data.isEmpty {
      sourceData = attachment.data
      alreadyDownsampled = false
    } else if let loadThumbnail {
      sourceData = await loadThumbnail(attachment.id, maxPixelSize)
      alreadyDownsampled = true
    } else {
      sourceData = nil
      alreadyDownsampled = false
    }

    guard !Task.isCancelled else { return }
    guard let sourceData, !sourceData.isEmpty else {
      unavailable = true
      return
    }

    let bitmap = await Task.detached(priority: .utility) {
      Self.decodeBitmap(
        from: sourceData,
        maxPixelSize: maxPixelSize,
        alreadyDownsampled: alreadyDownsampled
      )
    }.value

    guard !Task.isCancelled else { return }
    if let bitmap {
      let decoded = NSImage(cgImage: bitmap.cgImage, size: bitmap.pointSize)
      MacAttachmentThumbnailCache.shared.insert(decoded, forKey: key, byteCost: bitmap.byteCost)
      image = decoded
      unavailable = false
    } else {
      unavailable = true
    }
  }

  private nonisolated static func decodeBitmap(
    from data: Data,
    maxPixelSize: CGFloat,
    alreadyDownsampled: Bool
  ) -> MacDecodedAttachmentBitmap? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let cgImage: CGImage?
    if alreadyDownsampled {
      // Derived thumbnails from AttachmentBlobStore are already oriented and
      // downsampled to maxPixelSize; decode directly instead of re-thumbnailing.
      let directOptions: [CFString: Any] = [
        kCGImageSourceShouldCacheImmediately: true,
      ]
      if let direct = CGImageSourceCreateImageAtIndex(source, 0, directOptions as CFDictionary),
        CGFloat(max(direct.width, direct.height)) <= max(64, maxPixelSize * 1.5)
      {
        cgImage = direct
      } else {
        let options: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixelSize.rounded())),
          kCGImageSourceShouldCacheImmediately: true,
        ]
        cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
          ?? CGImageSourceCreateImageAtIndex(source, 0, directOptions as CFDictionary)
      }
    } else {
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixelSize.rounded())),
        kCGImageSourceShouldCacheImmediately: true,
      ]
      cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        ?? CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
    guard let cgImage else { return nil }
    let byteCost = max(1, cgImage.bytesPerRow * cgImage.height)
    return MacDecodedAttachmentBitmap(
      cgImage: cgImage,
      pointSize: NSSize(width: cgImage.width, height: cgImage.height),
      byteCost: byteCost
    )
  }
}

struct MacAttachmentPreviewSheet: View {
  let attachment: ChatAttachment
  let loadData: (String) async -> Data?
  var preferLoadData: Bool = false
  var saveToLibrary: (() async -> String?)? = nil

  @Environment(\.dismiss) private var dismiss
  @State private var loadedImage: NSImage?
  @State private var quickLookURL: URL?
  @State private var tempDirectory: URL?
  @State private var errorMessage: String?
  @State private var saveErrorMessage: String?
  @State private var isSavingToLibrary = false
  @State private var savedToLibrary = false
  @State private var isLoading = true
  @State private var zoomScale: CGFloat = 1.0

  private static let minZoom: CGFloat = 1.0
  private static let maxZoom: CGFloat = 5.0

  var body: some View {
    VStack(spacing: 0) {
      headerBar
      Divider()
      previewContent
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .background(MacDesignTokens.Colors.canvas)
    .task(id: attachment.id) {
      await loadPreview()
    }
    .onDisappear {
      cleanupTempDirectory()
    }
    .alert(
      "Library Error",
      isPresented: Binding(
        get: { saveErrorMessage != nil },
        set: { if !$0 { saveErrorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { saveErrorMessage = nil }
    } message: {
      Text(saveErrorMessage ?? "Unknown error")
    }
  }

  private var headerBar: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(attachment.filename)
          .font(.headline)
          .lineLimit(1)
        Text(
          "\(attachment.mimeType) · \(ByteCountFormatter.string(fromByteCount: Int64(attachment.byteCount), countStyle: .file))"
        )
        .font(.caption)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .lineLimit(1)
      }

      Spacer(minLength: 8)

      if loadedImage != nil {
        HStack(spacing: 4) {
          Button {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = max(Self.minZoom, zoomScale - 0.5)
            }
          } label: {
            Image(systemName: "minus.magnifyingglass")
          }
          .buttonStyle(MacIconButtonStyle())
          .disabled(zoomScale <= Self.minZoom + 0.01)
          .help("Zoom Out")
          .accessibilityLabel("Zoom out")

          Button {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = Self.minZoom
            }
          } label: {
            Text("\(Int((zoomScale * 100).rounded()))%")
              .font(.caption.monospacedDigit())
              .frame(minWidth: 42)
          }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .disabled(abs(zoomScale - Self.minZoom) < 0.01)
          .help("Reset Zoom")
          .accessibilityLabel("Reset zoom")

          Button {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = min(Self.maxZoom, zoomScale + 0.5)
            }
          } label: {
            Image(systemName: "plus.magnifyingglass")
          }
          .buttonStyle(MacIconButtonStyle())
          .disabled(zoomScale >= Self.maxZoom - 0.01)
          .help("Zoom In")
          .accessibilityLabel("Zoom in")
        }
      }

      if let saveToLibrary {
        Button {
          guard !isSavingToLibrary else { return }
          isSavingToLibrary = true
          Task { @MainActor in
            defer { isSavingToLibrary = false }
            if let error = await saveToLibrary() {
              saveErrorMessage = error
            } else {
              savedToLibrary = true
            }
          }
        } label: {
          if isSavingToLibrary {
            HStack(spacing: 5) {
              ProgressView()
                .controlSize(.small)
              Text("Saving…")
            }
          } else {
            Label(
              savedToLibrary ? "Saved to Library" : "Save to Library",
              systemImage: savedToLibrary ? "checkmark" : "books.vertical"
            )
          }
        }
        .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
        .disabled(isSavingToLibrary)
      }

      Button("Done") {
        dismiss()
      }
      .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
      .keyboardShortcut(.cancelAction)
    }
    .padding(.horizontal, 16)
    .frame(height: 54)
    .background(MacDesignTokens.Colors.surface)
  }

  @ViewBuilder
  private var previewContent: some View {
    if isLoading {
      ProgressView("Loading preview…")
        .controlSize(.regular)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if let loadedImage {
      MacZoomableImageView(
        image: loadedImage,
        scale: $zoomScale,
        minScale: Self.minZoom,
        maxScale: Self.maxZoom
      )
    } else if let quickLookURL {
      MacAttachmentQuickLookView(url: quickLookURL)
    } else {
      ContentUnavailableView(
        "Preview Unavailable",
        systemImage: "exclamationmark.triangle",
        description: Text(errorMessage ?? "The saved bytes for \(attachment.filename) are unavailable.")
      )
    }
  }

  private func loadPreview() async {
    cleanupTempDirectory()
    loadedImage = nil
    quickLookURL = nil
    errorMessage = nil
    zoomScale = Self.minZoom
    isLoading = true
    defer { isLoading = false }

    let data: Data?
    if preferLoadData {
      let loaded = await loadData(attachment.id)
      if let loaded, !loaded.isEmpty {
        data = loaded
      } else {
        data = attachment.data.isEmpty ? nil : attachment.data
      }
    } else if !attachment.data.isEmpty {
      data = attachment.data
    } else {
      data = await loadData(attachment.id)
    }
    guard !Task.isCancelled else { return }

    guard let data, !data.isEmpty else {
      errorMessage = "The saved bytes for \(attachment.filename) are unavailable."
      return
    }

    if attachment.isImage, let decoded = NSImage(data: data) {
      loadedImage = decoded
      return
    }

    let safeName = Self.safeFilename(attachment.filename)
    let result: Result<(directory: URL, fileURL: URL), Error> = await Task.detached(
      priority: .userInitiated
    ) {
      do {
        let directory = FileManager.default.temporaryDirectory
          .appendingPathComponent(
            "BYOKchat-attachment-preview-\(UUID().uuidString)",
            isDirectory: true
          )
        try FileManager.default.createDirectory(
          at: directory,
          withIntermediateDirectories: true
        )
        let fileURL = directory.appendingPathComponent(safeName, isDirectory: false)
        try data.write(to: fileURL, options: .atomic)
        return .success((directory, fileURL))
      } catch {
        return .failure(error)
      }
    }.value

    guard !Task.isCancelled else {
      if case .success(let created) = result {
        try? FileManager.default.removeItem(at: created.directory)
      }
      return
    }

    switch result {
    case .success(let created):
      tempDirectory = created.directory
      quickLookURL = created.fileURL
    case .failure(let error):
      MacAppAnalytics.reportError(
        operation: "attach_preview",
        component: "attachments",
        error: error
      )
      errorMessage = error.localizedDescription
    }
  }

  private func cleanupTempDirectory() {
    if let tempDirectory {
      try? FileManager.default.removeItem(at: tempDirectory)
      self.tempDirectory = nil
    }
    quickLookURL = nil
  }

  private static func safeFilename(_ filename: String) -> String {
    let value = filename
      .replacingOccurrences(of: "/", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return value.isEmpty ? "attachment" : value
  }
}

struct MacZoomableImageView: View {
  let image: NSImage
  @Binding var scale: CGFloat
  let minScale: CGFloat
  let maxScale: CGFloat

  @State private var gestureMagnification: CGFloat = 1.0

  private var effectiveScale: CGFloat {
    min(maxScale, max(minScale, scale * gestureMagnification))
  }

  var body: some View {
    GeometryReader { geometry in
      let containerSize = geometry.size
      let baseSize = fittedSize(for: image.size, inside: containerSize)
      let scaledWidth = baseSize.width * effectiveScale
      let scaledHeight = baseSize.height * effectiveScale

      ScrollView([.horizontal, .vertical]) {
        ZStack {
          Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: scaledWidth, height: scaledHeight)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
        }
        .frame(
          minWidth: max(containerSize.width, scaledWidth + 32),
          minHeight: max(containerSize.height, scaledHeight + 32)
        )
      }
      .gesture(
        MagnifyGesture()
          .onChanged { value in
            gestureMagnification = value.magnification
          }
          .onEnded { value in
            scale = min(maxScale, max(minScale, scale * value.magnification))
            gestureMagnification = 1.0
          }
      )
      .onTapGesture(count: 2) {
        withAnimation(.easeOut(duration: 0.18)) {
          scale = abs(scale - minScale) < 0.05 ? min(2.5, maxScale) : minScale
        }
      }
    }
    .background(Color.primary.opacity(0.03))
  }

  private func fittedSize(for imageSize: CGSize, inside container: CGSize) -> CGSize {
    let availableWidth = max(1, container.width - 32)
    let availableHeight = max(1, container.height - 32)
    guard imageSize.width > 0, imageSize.height > 0 else {
      return CGSize(width: availableWidth, height: availableHeight)
    }
    let widthRatio = availableWidth / imageSize.width
    let heightRatio = availableHeight / imageSize.height
    let ratio = min(widthRatio, heightRatio)
    return CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
  }
}

private final class MacAttachmentPreviewItem: NSObject, QLPreviewItem {
  let previewItemURL: URL?

  init(url: URL) {
    previewItemURL = url
  }
}

private struct MacAttachmentQuickLookView: NSViewRepresentable {
  let url: URL

  final class Coordinator {
    var item: MacAttachmentPreviewItem?
  }

  func makeCoordinator() -> Coordinator { Coordinator() }

  func makeNSView(context: Context) -> QLPreviewView {
    let view = QLPreviewView(frame: .zero, style: .normal)!
    view.autostarts = true
    let item = MacAttachmentPreviewItem(url: url)
    context.coordinator.item = item
    view.previewItem = item
    return view
  }

  func updateNSView(_ view: QLPreviewView, context: Context) {
    guard context.coordinator.item?.previewItemURL != url else { return }
    let item = MacAttachmentPreviewItem(url: url)
    context.coordinator.item = item
    view.previewItem = item
    view.refreshPreviewItem()
  }
}
