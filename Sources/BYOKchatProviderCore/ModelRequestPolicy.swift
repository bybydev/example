import Foundation

/// Request-only projection. Stored attachments, tool rounds, and MCP configuration are never edited.
public enum ModelRequestPolicy {
  /// Image MIME types accepted by `kind`, or `nil` when any `image/*` MIME type
  /// is accepted (such as Gemini).
  public static func supportedImageMIMETypes(for kind: ProviderKind) -> Set<String>? {
    switch kind {
    case .gemini:
      nil
    case .xAI:
      ["image/jpeg", "image/jpg", "image/png"]
    default:
      ["image/jpeg", "image/png", "image/gif", "image/webp"]
    }
  }

  /// Returns whether `mimeType` is accepted for image input by `kind`.
  public static func supportsImageMIME(_ mimeType: String, for kind: ProviderKind) -> Bool {
    let normalized = mimeType
      .split(separator: ";", maxSplits: 1)
      .first?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased() ?? ""
    guard let allowed = supportedImageMIMETypes(for: kind) else {
      return normalized.hasPrefix("image/")
    }
    return allowed.contains(normalized)
  }

  public static func attachmentError(
    _ attachment: ChatAttachment, kind: ProviderKind, capabilities: ResolvedModelCapabilities
  ) -> String? {
    if attachment.byteCount > 20 * 1_024 * 1_024 {
      return "\(attachment.filename) exceeds the 20 MB attachment limit."
    }
    let mime = attachment.mimeType.lowercased()
    let isTextAttachment = !attachment.data.isEmpty ? (attachment.utf8Text != nil) : attachment.isTextLike
    let capability: ModelCapability = attachment.isImage ? .imageInput
      : mime.hasPrefix("audio/") ? .audioInput
      : isTextAttachment ? .textInput : .fileInput
    if capabilities[capability] == .unsupported {
      return "\(attachment.filename) is not supported by the selected model. Choose another model or remove the attachment."
    }
    if attachment.isImage, !supportsImageMIME(mime, for: kind) {
      return "Unsupported image type for \(attachment.filename). Convert it to PNG or JPEG."
    }
    if kind == .anthropic {
      if attachment.isImage, attachment.byteCount > 5 * 1_024 * 1_024 {
        return "\(attachment.filename) exceeds Anthropic's 5 MB image limit."
      }
      if !attachment.isImage, !isTextAttachment, mime != "application/pdf" {
        return "Anthropic supports text files, images, and PDFs. \(attachment.filename) must be converted first."
      }
    }
    return nil
  }

  public static func validateAttachments(
    _ attachments: [ChatAttachment], kind: ProviderKind, capabilities: ResolvedModelCapabilities
  ) throws {
    guard attachments.count <= 8 else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }
    guard attachments.reduce(0, { $0 + $1.byteCount }) <= 40 * 1_024 * 1_024 else {
      throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
    }
    for attachment in attachments {
      if let error = attachmentError(attachment, kind: kind, capabilities: capabilities) {
        throw ProviderError.invalidRequest(error)
      }
    }
  }

  public static func project(
    messages: [ProviderMessage], kind: ProviderKind, capabilities: ResolvedModelCapabilities,
    validateLatestUser: Bool = true
  ) throws -> [ProviderMessage] {
    let latestUser = messages.lastIndex { $0.role == .user }
    let projected: [ProviderMessage] = try messages.enumerated().compactMap { index, original in
      var message = original
      let attachments = message.attachments ?? []
      if validateLatestUser, index == latestUser {
        try validateAttachments(attachments, kind: kind, capabilities: capabilities)
      } else {
        var kept: [ChatAttachment] = []
        var omitted: [ChatAttachment] = []
        var totalBytes = 0
        for attachment in attachments {
          if attachmentError(attachment, kind: kind, capabilities: capabilities) != nil
            || kept.count >= 8 || totalBytes + attachment.byteCount > 40 * 1_024 * 1_024 {
            omitted.append(attachment)
          } else {
            kept.append(attachment)
            totalBytes += attachment.byteCount
          }
        }
        message.attachments = kept.isEmpty ? nil : kept
        if !omitted.isEmpty {
          let note = "[Earlier attachments omitted for this model: \(omitted.map(\.filename).joined(separator: ", "))]"
          message.content += (message.content.isEmpty ? "" : "\n\n") + note
        }
      }
      if capabilities[.tools] == .unsupported {
        if let calls = message.toolCalls, !calls.isEmpty {
          let note = calls.map { "Earlier tool call: \($0.name) \($0.arguments.compactJSONString())" }.joined(separator: "\n")
          message.content += (message.content.isEmpty ? "" : "\n\n") + note
        }
        if message.role == .tool {
          message.role = .assistant
          let results = (message.toolResults ?? []).map {
            "Earlier tool result (\($0.callID)): \($0.content.compactJSONString())"
          }.joined(separator: "\n")
          if !results.isEmpty { message.content += (message.content.isEmpty ? "" : "\n\n") + results }
        }
        message.toolCalls = nil
        message.toolResults = nil
        message.toolContinuation = nil
      }
      if message.content.isEmpty, (message.attachments ?? []).isEmpty,
        (message.toolCalls ?? []).isEmpty, (message.toolResults ?? []).isEmpty,
        message.toolContinuation == nil { return nil }
      return message
    }

    guard capabilities[.tools] == .unsupported else { return projected }

    // Rewriting `.tool` rows to `.assistant` can leave consecutive `.assistant`
    // messages (tool call -> tool result -> final answer), which strict
    // alternating-role APIs such as Anthropic and Gemini reject. Coalesce
    // adjacent plain-text assistant entries into one assistant turn.
    var coalesced: [ProviderMessage] = []
    coalesced.reserveCapacity(projected.count)
    for message in projected {
      if message.role == .assistant,
        let last = coalesced.last,
        last.role == .assistant,
        (last.attachments ?? []).isEmpty,
        (message.attachments ?? []).isEmpty,
        (last.toolCalls ?? []).isEmpty,
        (message.toolCalls ?? []).isEmpty,
        (last.toolResults ?? []).isEmpty,
        (message.toolResults ?? []).isEmpty,
        last.toolContinuation == nil,
        message.toolContinuation == nil
      {
        var merged = last
        if !message.content.isEmpty {
          merged.content += (merged.content.isEmpty ? "" : "\n\n") + message.content
        }
        if let incomingReasoning = message.reasoning, !incomingReasoning.isEmpty {
          if let existingReasoning = merged.reasoning, !existingReasoning.isEmpty {
            merged.reasoning = existingReasoning + "\n\n" + incomingReasoning
          } else {
            merged.reasoning = incomingReasoning
          }
        }
        coalesced[coalesced.count - 1] = merged
      } else {
        coalesced.append(message)
      }
    }
    return coalesced
  }

  public static func prepare(_ original: ProviderRequest, kind: ProviderKind) throws -> ProviderRequest {
    var request = original
    let capabilities = request.capabilities ?? ModelCapabilityResolver.resolve(kind: kind, modelID: request.model)
    request.capabilities = capabilities
    if let error = capabilities.reasoning.budgetValidationMessage(
      request.options.reasoning,
      outputLimit: kind == .anthropic
        ? (request.options.maxOutputTokens
          ?? AnthropicMessagesAdapter.defaultMaxTokens(
            reasoning: request.options.reasoning,
            capabilities: capabilities
          ))
        : nil
    ) {
      throw ProviderError.invalidRequest(error)
    }
    request.options.reasoning = capabilities.reasoning.normalize(request.options.reasoning)
    if let maximum = capabilities.maxOutputTokens, let requested = request.options.maxOutputTokens,
      requested > maximum {
      throw ProviderError.invalidRequest("The selected model supports at most \(maximum) output tokens.")
    }
    if capabilities[.tools] == .unsupported { request.tools = [] }
    request.messages = try project(messages: request.messages, kind: kind, capabilities: capabilities)
    return request
  }
}
