import BYOKFiles
import Foundation

/// Provider-aware request-time attachment preparation backed by `BYOKFiles`.
///
/// Transforms attachments strictly on an in-memory copy of a conversation before
/// `ChatContextBuilder.build` and adapter encoding—never mutating stored blobs
/// or persisted `ConversationStore` messages.
public enum AttachmentPreparation {
  public struct Backend: Sendable {
    public let loadData: @Sendable (String) async -> Data?
    public let fileURL: @Sendable (String) async -> URL?
    public let loadDerivedExtractedData: @Sendable (String, String) async -> Data?
    public let saveDerivedExtractedData: @Sendable (Data, String, String) async -> Void
    let extractor: DocumentExtractor
    let extractionOptions: DocumentExtractionOptions

    public init(
      loadData: @escaping @Sendable (String) async -> Data?,
      fileURL: @escaping @Sendable (String) async -> URL? = { _ in nil },
      loadDerivedExtractedData: @escaping @Sendable (String, String) async -> Data? = { _, _ in nil },
      saveDerivedExtractedData: @escaping @Sendable (Data, String, String) async -> Void = { _, _, _ in }
    ) {
      self.loadData = loadData
      self.fileURL = fileURL
      self.loadDerivedExtractedData = loadDerivedExtractedData
      self.saveDerivedExtractedData = saveDerivedExtractedData
      self.extractor = DocumentExtractor()
      self.extractionOptions = .default
    }

    init(
      loadData: @escaping @Sendable (String) async -> Data?,
      fileURL: @escaping @Sendable (String) async -> URL? = { _ in nil },
      loadDerivedExtractedData: @escaping @Sendable (String, String) async -> Data? = { _, _ in nil },
      saveDerivedExtractedData: @escaping @Sendable (Data, String, String) async -> Void = { _, _, _ in },
      extractor: DocumentExtractor,
      extractionOptions: DocumentExtractionOptions
    ) {
      self.loadData = loadData
      self.fileURL = fileURL
      self.loadDerivedExtractedData = loadDerivedExtractedData
      self.saveDerivedExtractedData = saveDerivedExtractedData
      self.extractor = extractor
      self.extractionOptions = extractionOptions
    }

    public static func store(
      _ conversations: ConversationStore,
      byteLoaderOverride: (@Sendable (String) async -> Data?)? = nil
    ) -> Backend {
      if let byteLoaderOverride {
        return Backend(
          loadData: byteLoaderOverride,
          fileURL: { _ in nil },
          loadDerivedExtractedData: { id, key in
            await conversations.loadDerivedExtractedAttachmentData(id, cacheKey: key)
          },
          saveDerivedExtractedData: { data, id, key in
            await conversations.saveDerivedExtractedAttachmentData(data, for: id, cacheKey: key)
          }
        )
      }
      return Backend(
        loadData: { id in await conversations.attachmentData(id) },
        fileURL: { id in await conversations.attachmentFileURL(id) },
        loadDerivedExtractedData: { id, key in
          await conversations.loadDerivedExtractedAttachmentData(id, cacheKey: key)
        },
        saveDerivedExtractedData: { data, id, key in
          await conversations.saveDerivedExtractedAttachmentData(data, for: id, cacheKey: key)
        }
      )
    }

    public static func blobs(_ store: any AttachmentBlobStoring) -> Backend {
      Backend(
        loadData: { id in (try? await store.loadData(id)) ?? nil },
        fileURL: { id in await store.blobFileURL(id) },
        loadDerivedExtractedData: { id, key in
          await store.loadDerivedExtractedData(for: id, cacheKey: key)
        },
        saveDerivedExtractedData: { data, id, key in
          await store.saveDerivedExtractedData(data, for: id, cacheKey: key)
        }
      )
    }
  }

  /// Returns whether `kind` + `capabilities` should keep a PDF as a native
  /// document payload instead of extracting text locally via `PDFKitAudio`.
  public static func prefersNativePDF(
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities
  ) -> Bool {
    guard capabilities[.fileInput] != .unsupported else { return false }
    switch kind {
    case .anthropic, .openai, .gemini, .xAI:
      return true
    default:
      return capabilities[.fileInput] == .supported
    }
  }

  /// Raw byte cap for Gemini `inlineData` audio/video (~18.7 MiB after base64),
  /// staying safely within Gemini's 20 MB total HTTP request payload limit.
  /// Larger 14–20 MiB media attachments fall back to local on-device transcription.
  public static let maxGeminiInlineMediaBytes = 14 * 1_024 * 1_024

  /// Returns whether `modelID` (when known) is a native multimodal Gemini model
  /// rather than a non-video model hosted on the Gemini endpoint (such as Gemma).
  private static func isGeminiMultimodalModel(_ modelID: ModelID?) -> Bool {
    guard let raw = modelID?.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
      !raw.isEmpty
    else {
      return true
    }
    let excluded = ["gemma", "learnlm", "embedding", "aqa", "imagen", "veo", "tts"]
    if excluded.contains(where: { raw.contains($0) }) {
      return false
    }
    return raw.contains("gemini")
  }

  /// Normalizes video MIME types to Gemini's documented `inlineData` video table.
  static func geminiNativeVideoMIME(for mimeType: String) -> String {
    switch mimeType.lowercased() {
    case "video/x-m4v":
      return "video/mp4"
    case "video/quicktime":
      return "video/mov"
    default:
      return mimeType
    }
  }

  /// Returns whether `kind` + `capabilities` should send audio natively instead
  /// of transcribing locally via Apple Speech.
  public static func prefersNativeAudio(
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities,
    modelID: ModelID? = nil,
    byteCount: Int? = nil
  ) -> Bool {
    guard kind == .gemini,
      capabilities[.audioInput] != .unsupported,
      isGeminiMultimodalModel(modelID)
    else {
      return false
    }
    if let byteCount, byteCount > maxGeminiInlineMediaBytes {
      return false
    }
    return true
  }

  /// Returns whether `kind` + `capabilities` should send video natively instead
  /// of extracting and transcribing its audio track locally.
  public static func prefersNativeVideo(
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities,
    modelID: ModelID? = nil,
    byteCount: Int? = nil
  ) -> Bool {
    guard kind == .gemini,
      capabilities[.fileInput] != .unsupported,
      isGeminiMultimodalModel(modelID)
    else {
      return false
    }
    if let byteCount, byteCount > maxGeminiInlineMediaBytes {
      return false
    }
    return true
  }

  /// Pre-send validation for raw user attachments before `prepare(...)` runs.
  ///
  /// Enforces count/byte caps, image/text modality requirements, and unsupported
  /// binary rejection while allowing attachments that `prepare(...)` will
  /// extract (Office/EPUB/RTF/HTML/subtitles, fallback PDFs) or auto-downscale
  /// (oversized raster images for stricter provider limits like Anthropic's 5 MB cap).
  public static func preSendAttachmentError(
    _ attachment: ChatAttachment,
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities
  ) -> String? {
    if attachment.byteCount > 20 * 1_024 * 1_024 {
      return "\(attachment.filename) exceeds the 20 MB attachment limit."
    }

    if attachment.isImage {
      if capabilities[.imageInput] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
      }
      let mime = attachment.mimeType.lowercased()
      if mime == "image/svg+xml", !ModelRequestPolicy.supportsImageMIME(mime, for: kind) {
        return "Unsupported image type for \(attachment.filename). Convert it to PNG or JPEG."
      }
      return nil
    }

    let detected = FileFormatSniffer.detect(
      filename: attachment.filename,
      mimeType: attachment.mimeType,
      data: attachment.data.isEmpty ? nil : attachment.data
    )

    if detected.format == .pdf {
      if prefersNativePDF(kind: kind, capabilities: capabilities) {
        return nil
      }
      if capabilities[.textInput] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
      }
      return nil
    }

    if detected.format == .audio {
      if prefersNativeAudio(
        kind: kind,
        capabilities: capabilities,
        byteCount: attachment.byteCount
      ) {
        return nil
      }
      if capabilities[.textInput] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
      }
      return nil
    }

    if detected.format == .video {
      if prefersNativeVideo(
        kind: kind,
        capabilities: capabilities,
        byteCount: attachment.byteCount
      ) {
        return nil
      }
      if capabilities[.textInput] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
      }
      return nil
    }

    if detected.format.isRawTextFamily || detected.format.isExtractableDocument {
      if capabilities[.textInput] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
      }
      return nil
    }

    return "\(attachment.filename) is not a supported file format."
  }

  public static func validateBeforeSend(
    _ attachments: [ChatAttachment],
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities
  ) throws {
    guard attachments.count <= 8 else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }
    guard attachments.reduce(0, { $0 + $1.byteCount }) <= 40 * 1_024 * 1_024 else {
      throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
    }
    for attachment in attachments {
      if let error = preSendAttachmentError(attachment, kind: kind, capabilities: capabilities) {
        throw ProviderError.invalidRequest(error)
      }
    }
  }

  /// Prepares attachments across eligible messages of `conversation` for a
  /// single provider request (hydrating bytes, auto-fitting images to provider
  /// limits, normalizing text encodings, and extracting Office/EPUB/rich-text
  /// documents or fallback PDFs using the derived cache).
  public static func prepare(
    conversation: ChatConversation,
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities,
    backend: Backend
  ) async throws -> ChatConversation {
    guard conversation.messages.contains(where: { !($0.attachments ?? []).isEmpty }) else {
      return conversation
    }

    var copy = conversation
    let latestUserIndex = copy.messages.lastIndex(where: { $0.role == .user })

    for index in copy.messages.indices {
      let message = copy.messages[index]
      guard let attachments = message.attachments, !attachments.isEmpty else { continue }
      guard message.status == .complete else { continue }

      let isLatestUser = (index == latestUserIndex && message.role == .user)

      // Skip orphaned failed/cancelled/interrupted historical user turns that
      // `ChatContextBuilder` will discard anyway.
      if !isLatestUser, message.role == .user {
        let nextIndex = index + 1
        guard copy.messages.indices.contains(nextIndex),
          copy.messages[nextIndex].role == .assistant,
          copy.messages[nextIndex].status == .complete
        else {
          continue
        }
      }

      try Task.checkCancellation()

      var prepared: [ChatAttachment] = []
      prepared.reserveCapacity(attachments.count)
      var missingCurrent: [String] = []

      for attachment in attachments {
        try Task.checkCancellation()

        var working = attachment
        var diskURL: URL?

        if working.data.isEmpty {
          diskURL = await backend.fileURL(working.id)
          if let loaded = await backend.loadData(working.id), !loaded.isEmpty {
            working.data = loaded
            if working.declaredByteCount == nil {
              working.declaredByteCount = loaded.count
            }
          } else if isLatestUser {
            missingCurrent.append(working.filename)
            continue
          } else {
            // Missing historical blob: omit silently (persisted metadata untouched).
            continue
          }
        } else if !working.id.isEmpty {
          diskURL = await backend.fileURL(working.id)
        }

        if let transformed = try await prepareSingleAttachment(
          working,
          diskURL: diskURL,
          isLatestUser: isLatestUser,
          kind: kind,
          modelID: copy.modelID,
          capabilities: capabilities,
          backend: backend
        ) {
          prepared.append(transformed)
        }
      }

      if !missingCurrent.isEmpty {
        let names = missingCurrent.joined(separator: ", ")
        throw ProviderError.invalidRequest(
          "One or more attachments for the current message are no longer available: \(names)."
        )
      }

      copy.messages[index].attachments = prepared.isEmpty ? nil : prepared
    }

    return copy
  }

  // MARK: - Per-Attachment Transformation

  private static func prepareSingleAttachment(
    _ attachment: ChatAttachment,
    diskURL: URL?,
    isLatestUser: Bool,
    kind: ProviderKind,
    modelID: ModelID,
    capabilities: ResolvedModelCapabilities,
    backend: Backend
  ) async throws -> ChatAttachment? {
    if attachment.isImage {
      return try prepareImage(
        attachment,
        isLatestUser: isLatestUser,
        kind: kind,
        capabilities: capabilities
      )
    }

    let detected = FileFormatSniffer.detect(
      filename: attachment.filename,
      mimeType: attachment.mimeType,
      data: attachment.data
    )

    // 1. Raw text / code / Markdown / JSON / YAML / CSV: normalize encoding to clean UTF-8.
    if detected.format.isRawTextFamily {
      var normalized = attachment
      if let decoded = TextEncodingDetector.decode(attachment.data) {
        normalized.data = Data(decoded.text.utf8)
        normalized.declaredByteCount = normalized.data.count
      }
      normalized.mimeType = detected.mimeType
      return normalized
    }

    // 2. PDF: keep native when the target model/provider supports it, else extract text locally.
    if detected.format == .pdf {
      if prefersNativePDF(kind: kind, capabilities: capabilities) {
        var pdf = attachment
        pdf.mimeType = "application/pdf"
        return pdf
      }
      return try await extractDocumentAttachment(
        attachment,
        format: .pdf,
        diskURL: diskURL,
        isLatestUser: isLatestUser,
        backend: backend
      )
    }

    // 3. Audio: keep native on Gemini within inlineData cap, else transcribe locally via Apple Speech.
    if detected.format == .audio {
      if prefersNativeAudio(
        kind: kind,
        capabilities: capabilities,
        modelID: modelID,
        byteCount: attachment.byteCount
      ) {
        var audio = attachment
        audio.mimeType = detected.mimeType
        return audio
      }
      return try await extractDocumentAttachment(
        attachment,
        format: .audio,
        diskURL: diskURL,
        isLatestUser: isLatestUser,
        backend: backend
      )
    }

    // 4. Video: keep native on Gemini within inlineData cap, else extract audio track and transcribe locally.
    if detected.format == .video {
      if prefersNativeVideo(
        kind: kind,
        capabilities: capabilities,
        modelID: modelID,
        byteCount: attachment.byteCount
      ) {
        var video = attachment
        video.mimeType = geminiNativeVideoMIME(for: detected.mimeType)
        return video
      }
      return try await extractDocumentAttachment(
        attachment,
        format: .video,
        diskURL: diskURL,
        isLatestUser: isLatestUser,
        backend: backend
      )
    }

    // 5. Extractable containers (DOCX, ODT, PPTX, DOC, RTF, HTML, SRT, VTT, EPUB).
    if detected.format.isExtractableDocument {
      return try await extractDocumentAttachment(
        attachment,
        format: detected.format,
        diskURL: diskURL,
        isLatestUser: isLatestUser,
        backend: backend
      )
    }

    // 4. Unsupported opaque binary (e.g. .zip, .mp4, .dmg).
    if isLatestUser {
      throw ProviderError.invalidRequest(
        "\(attachment.filename) is not a supported file format."
      )
    }
    return attachment
  }

  private static func prepareImage(
    _ attachment: ChatAttachment,
    isLatestUser: Bool,
    kind: ProviderKind,
    capabilities: ResolvedModelCapabilities
  ) throws -> ChatAttachment {
    // Let ModelRequestPolicy reject on latest user or omit gracefully on historical turns.
    guard capabilities[.imageInput] != .unsupported else {
      return attachment
    }

    let maxBytes = (kind == .anthropic) ? 5 * 1_024 * 1_024 : 20 * 1_024 * 1_024
    let mimeSupported = ModelRequestPolicy.supportsImageMIME(attachment.mimeType, for: kind)
    if mimeSupported && attachment.byteCount <= maxBytes {
      return attachment
    }

    // SVG is vector XML, not a raster image for ImageIO; leave for ModelRequestPolicy error.
    if attachment.mimeType.lowercased() == "image/svg+xml" {
      return attachment
    }

    let allowedMIMEs = ModelRequestPolicy.supportedImageMIMETypes(for: kind)
      ?? ["image/jpeg", "image/png", "image/gif", "image/webp"]
    let spec = ImageTargetSpec(
      maxBytes: maxBytes,
      allowedMIMETypes: allowedMIMEs
    )

    do {
      let normalized = try ImageNormalizer.fitImage(
        data: attachment.data,
        mimeType: attachment.mimeType,
        filename: attachment.filename,
        spec: spec
      )
      var updated = attachment
      updated.data = normalized.data
      updated.mimeType = normalized.mimeType
      updated.declaredByteCount = normalized.data.count
      return updated
    } catch let error as BYOKFileError {
      if isLatestUser {
        throw ProviderError.invalidRequest(error.localizedDescription)
      }
      return attachment
    }
  }

  private static func extractDocumentAttachment(
    _ attachment: ChatAttachment,
    format: BYOKFileFormat,
    diskURL: URL?,
    isLatestUser: Bool,
    backend: Backend
  ) async throws -> ChatAttachment {
    let cacheKey = cacheKey(for: format, options: backend.extractionOptions)
    let document: ExtractedDocument

    if !attachment.id.isEmpty,
      let cachedData = await backend.loadDerivedExtractedData(attachment.id, cacheKey),
      let cached = try? JSONDecoder().decode(ExtractedDocument.self, from: cachedData),
      cached.extractorVersion == ExtractedDocument.currentExtractorVersion
    {
      document = cached
    } else {
      do {
        if let diskURL {
          document = try await backend.extractor.extract(
            at: diskURL,
            filename: attachment.filename,
            mimeType: attachment.mimeType,
            options: backend.extractionOptions
          )
        } else {
          document = try await backend.extractor.extract(
            data: attachment.data,
            filename: attachment.filename,
            mimeType: attachment.mimeType,
            options: backend.extractionOptions
          )
        }
      } catch is CancellationError {
        throw CancellationError()
      } catch BYOKFileError.cancelled {
        throw CancellationError()
      } catch let error as BYOKFileError {
        if isLatestUser {
          throw ProviderError.invalidRequest(error.localizedDescription)
        }
        return attachment
      } catch {
        if isLatestUser {
          throw ProviderError.invalidRequest(
            "Could not extract text from \(attachment.filename): \(error.localizedDescription)"
          )
        }
        return attachment
      }

      if !attachment.id.isEmpty, let encoded = try? JSONEncoder().encode(document) {
        await backend.saveDerivedExtractedData(encoded, attachment.id, cacheKey)
      }
    }

    let renderedBody = renderBodyForProvider(document)
    let textData = Data(renderedBody.utf8)

    var updated = attachment
    updated.mimeType = "text/plain"
    updated.data = textData
    updated.declaredByteCount = textData.count
    return updated
  }

  private static func cacheKey(
    for format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) -> String {
    switch format {
    case .pdf:
      return "v\(ExtractedDocument.currentExtractorVersion)-pdf-\(options.pdfOCRMode.rawValue)-\(options.pdfOutputStyle.rawValue)"
    case .pptx:
      let notesFlag = options.includePPTXSpeakerNotes ? "notes" : "nonotes"
      return "v\(ExtractedDocument.currentExtractorVersion)-pptx-\(notesFlag)"
    case .audio, .video:
      let localeTag = options.speechLocaleIdentifier ?? "auto"
      return "v\(ExtractedDocument.currentExtractorVersion)-\(format.rawValue)-\(localeTag)"
    default:
      return "v\(ExtractedDocument.currentExtractorVersion)-\(format.rawValue)"
    }
  }

  /// Renders compact metadata lines and section/page/slide/chapter markers without
  /// duplicating the `File: <filename>` prefix that provider adapters already add.
  private static func renderBodyForProvider(_ document: ExtractedDocument) -> String {
    let useSectionMarkers = !document.format.isRawTextFamily || document.units.count > 1
    var sections: [String] = []
    sections.reserveCapacity(document.units.count + 1)

    let metadataLines = document.promptMetadataHeaderLines()
    if !metadataLines.isEmpty {
      sections.append(metadataLines.joined(separator: "\n"))
    }

    for unit in document.units {
      let body = unit.text
      guard !body.isEmpty else { continue }
      if useSectionMarkers {
        var marker = "--- \(unit.location.displayLabel)"
        if let unitTitle = unit.title?.trimmingCharacters(in: .whitespacesAndNewlines),
          !unitTitle.isEmpty
        {
          marker += ": \(unitTitle)"
        }
        marker += " ---"
        sections.append("\(marker)\n\(body)")
      } else {
        sections.append(body)
      }
    }

    return sections.joined(separator: "\n\n")
  }
}
