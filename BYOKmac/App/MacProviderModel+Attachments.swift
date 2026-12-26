import BYOKchatProviderCore
import Foundation

enum MacAttachmentCompatibility {
  static func validate(
    _ attachments: [ChatAttachment],
    providerKind: ProviderKind,
    inputModalities: Set<String>
  ) throws {
    var evidence = ModelCapabilityEvidence()
    if providerKind == .anthropic {
      evidence.modalities(Array(inputModalities), input: true)
    }
    let model = ProviderModel(providerID: providerKind.defaultProviderID ?? "custom", id: "",
      displayName: "", inputModalities: inputModalities, capabilityEvidence: evidence)
    try AttachmentPreparation.validateBeforeSend(attachments, kind: providerKind,
      capabilities: ModelCapabilityResolver.resolve(kind: providerKind, modelID: "", model: model))
  }
}

extension MacProviderModel {
  func validateAttachments(_ attachments: [ChatAttachment], for target: MacChatTarget) throws {
    guard !attachments.isEmpty else { return }
    let providerKind: ProviderKind
    if StarterPreviewTarget.isStarterAccount(target.accountID) {
      providerKind = .openAICompatible
    } else if let account = account(target.accountID) {
      providerKind = account.kind
    } else {
      throw ProviderError.accountNotFound(target.accountID)
    }

    try AttachmentPreparation.validateBeforeSend(
      attachments,
      kind: providerKind,
      capabilities: capabilities(accountID: target.accountID, modelID: target.modelID)
    )
  }

  /// Auto-transcodes image attachments whose MIME type is unsupported by
  /// `target`'s provider (when the model supports image input), then validates
  /// the prepared attachments against provider and model limits.
  func prepareAttachments(
    _ attachments: [ChatAttachment],
    for target: MacChatTarget
  ) async throws -> [ChatAttachment] {
    guard !attachments.isEmpty else { return attachments }
    let providerKind: ProviderKind
    if StarterPreviewTarget.isStarterAccount(target.accountID) {
      providerKind = .openAICompatible
    } else if let account = account(target.accountID) {
      providerKind = account.kind
    } else {
      throw ProviderError.accountNotFound(target.accountID)
    }

    let resolvedCapabilities = capabilities(accountID: target.accountID, modelID: target.modelID)
    let prepared: [ChatAttachment]
    if resolvedCapabilities[.imageInput] != .unsupported {
      prepared = try await MacAttachmentImporter.transcodeUnsupportedImages(
        attachments,
        for: providerKind
      )
    } else {
      prepared = attachments
    }

    try AttachmentPreparation.validateBeforeSend(
      prepared,
      kind: providerKind,
      capabilities: resolvedCapabilities
    )
    return prepared
  }
}

