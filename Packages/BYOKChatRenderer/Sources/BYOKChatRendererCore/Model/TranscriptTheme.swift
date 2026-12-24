import CoreGraphics
import Foundation

/// Platform-agnostic sRGB color components used inside `BYOKChatRendererCore`.
public struct RGBA: Hashable, Sendable {
  public let r: CGFloat
  public let g: CGFloat
  public let b: CGFloat
  public let a: CGFloat

  public init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1) {
    self.r = min(max(r, 0), 1)
    self.g = min(max(g, 0), 1)
    self.b = min(max(b, 0), 1)
    self.a = min(max(a, 0), 1)
  }

  public var cgColor: CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
  }

  public func withAlpha(_ alpha: CGFloat) -> RGBA {
    RGBA(r: r, g: g, b: b, a: alpha)
  }
}

/// Platform-agnostic edge insets used by layout snapshots.
public struct TranscriptEdgeInsets: Hashable, Sendable {
  public let top: CGFloat
  public let leading: CGFloat
  public let bottom: CGFloat
  public let trailing: CGFloat

  public static let zero = TranscriptEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)

  public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {
    self.top = top
    self.leading = leading
    self.bottom = bottom
    self.trailing = trailing
  }
}

/// Pure `Sendable` snapshot of visual theme tokens mapped from app themes at the
/// UIKit/AppKit bridge boundary so `BYOKChatRendererCore` remains decoupled from
/// `AppFoundation` and `MacAppFoundation`.
public struct TranscriptTheme: Hashable, Sendable {
  public let revision: UInt64
  public let isDark: Bool
  public let baseFontSize: CGFloat
  public let textPrimaryRGBA: RGBA
  public let textSecondaryRGBA: RGBA
  public let surfaceRGBA: RGBA
  public let codeBackgroundRGBA: RGBA
  public let inlineCodeBackgroundRGBA: RGBA
  public let borderRGBA: RGBA
  public let accentRGBA: RGBA
  public let userBubbleBackgroundRGBA: RGBA
  public let errorAccentRGBA: RGBA

  public init(
    revision: UInt64 = 1,
    isDark: Bool,
    baseFontSize: CGFloat = 15,
    textPrimaryRGBA: RGBA,
    textSecondaryRGBA: RGBA,
    surfaceRGBA: RGBA,
    codeBackgroundRGBA: RGBA,
    inlineCodeBackgroundRGBA: RGBA? = nil,
    borderRGBA: RGBA,
    accentRGBA: RGBA,
    userBubbleBackgroundRGBA: RGBA,
    errorAccentRGBA: RGBA = RGBA(r: 0.88, g: 0.36, b: 0.22, a: 1)
  ) {
    self.revision = revision
    self.isDark = isDark
    self.baseFontSize = max(10, min(baseFontSize, 40))
    self.textPrimaryRGBA = textPrimaryRGBA
    self.textSecondaryRGBA = textSecondaryRGBA
    self.surfaceRGBA = surfaceRGBA
    self.codeBackgroundRGBA = codeBackgroundRGBA
    self.inlineCodeBackgroundRGBA =
      inlineCodeBackgroundRGBA ?? codeBackgroundRGBA
    self.borderRGBA = borderRGBA
    self.accentRGBA = accentRGBA
    self.userBubbleBackgroundRGBA = userBubbleBackgroundRGBA
    self.errorAccentRGBA = errorAccentRGBA
  }

  /// Quantized font scale in permille relative to 15pt baseline for cache keys.
  public var fontScalePermille: Int {
    Int((baseFontSize / 15.0 * 1000.0).rounded())
  }

  public static let defaultLight = TranscriptTheme(
    revision: 1,
    isDark: false,
    baseFontSize: 15,
    textPrimaryRGBA: RGBA(r: 0.10, g: 0.11, b: 0.13, a: 1),
    textSecondaryRGBA: RGBA(r: 0.42, g: 0.44, b: 0.49, a: 1),
    surfaceRGBA: RGBA(r: 0.96, g: 0.96, b: 0.97, a: 1),
    codeBackgroundRGBA: RGBA(r: 0.94, g: 0.95, b: 0.96, a: 1),
    inlineCodeBackgroundRGBA: RGBA(r: 0.10, g: 0.11, b: 0.13, a: 0.045),
    borderRGBA: RGBA(r: 0.84, g: 0.85, b: 0.88, a: 1),
    accentRGBA: RGBA(r: 0.14, g: 0.45, b: 0.92, a: 1),
    userBubbleBackgroundRGBA: RGBA(r: 0.93, g: 0.94, b: 0.96, a: 1)
  )

  public static let defaultDark = TranscriptTheme(
    revision: 2,
    isDark: true,
    baseFontSize: 15,
    textPrimaryRGBA: RGBA(r: 0.93, g: 0.94, b: 0.96, a: 1),
    textSecondaryRGBA: RGBA(r: 0.62, g: 0.64, b: 0.70, a: 1),
    surfaceRGBA: RGBA(r: 0.14, g: 0.15, b: 0.17, a: 1),
    codeBackgroundRGBA: RGBA(r: 0.11, g: 0.12, b: 0.14, a: 1),
    inlineCodeBackgroundRGBA: RGBA(r: 0.93, g: 0.94, b: 0.96, a: 0.075),
    borderRGBA: RGBA(r: 0.25, g: 0.27, b: 0.31, a: 1),
    accentRGBA: RGBA(r: 0.36, g: 0.64, b: 1.0, a: 1),
    userBubbleBackgroundRGBA: RGBA(r: 0.19, g: 0.21, b: 0.25, a: 1)
  )
}

/// Interaction callbacks routed from native UIKit/AppKit cells back to the host app.
public struct TranscriptInteraction: Sendable {
  public let onOpenURL: (@Sendable @MainActor (URL) -> Void)?
  public let onCopyCode: (@Sendable @MainActor (String) -> Void)?
  public let onShareCode: (@Sendable @MainActor (String) -> Void)?
  public let onExpandCode: (@Sendable @MainActor (_ language: String?, _ code: String) -> Void)?
  public let onCopyTable: (@Sendable @MainActor (String) -> Void)?
  public let onExpandTable: (@Sendable @MainActor (_ markdown: String) -> Void)?
  public let onCopyMath: (@Sendable @MainActor (_ latex: String) -> Void)?
  public let onExpandMermaid: (@Sendable @MainActor (_ source: String) -> Void)?
  public let onCopyMessage: (@Sendable @MainActor (_ messageID: String, _ markdown: String) -> Void)?
  public let onShareMessage: (@Sendable @MainActor (_ messageID: String, _ markdown: String) -> Void)?
  public let onRegenerateMessage: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onEditMessage: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onOpenSources: (@Sendable @MainActor (_ messageID: String, _ sources: [TranscriptCitationSource]) -> Void)?
  public let onCopyReasoning: (@Sendable @MainActor (_ text: String) -> Void)?
  public let onShowMessageInfo: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onSaveMessageToLibrary: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onSaveMessageImages: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onSaveMessageAttachments: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onExportMessageMarkdown: (@Sendable @MainActor (_ messageID: String) -> Void)?
  public let onOpenInlineImage: (@Sendable @MainActor (_ urlString: String, _ altText: String?) -> Void)?
  public let onCopyInlineImage: (@Sendable @MainActor (_ urlString: String) -> Void)?
  public let onSaveInlineImage: (@Sendable @MainActor (_ urlString: String) -> Void)?
  public let onOpenAttachment: (@Sendable @MainActor (_ messageID: String, _ attachmentID: String) -> Void)?
  public let onSaveAttachmentToLibrary: (@Sendable @MainActor (_ messageID: String, _ attachmentID: String) -> Void)?
  public let onExpandReasoning: (@Sendable @MainActor (_ title: String, _ text: String) -> Void)?

  public init(
    onOpenURL: (@Sendable @MainActor (URL) -> Void)? = nil,
    onCopyCode: (@Sendable @MainActor (String) -> Void)? = nil,
    onShareCode: (@Sendable @MainActor (String) -> Void)? = nil,
    onExpandCode: (@Sendable @MainActor (_ language: String?, _ code: String) -> Void)? = nil,
    onCopyTable: (@Sendable @MainActor (String) -> Void)? = nil,
    onExpandTable: (@Sendable @MainActor (_ markdown: String) -> Void)? = nil,
    onCopyMath: (@Sendable @MainActor (_ latex: String) -> Void)? = nil,
    onExpandMermaid: (@Sendable @MainActor (_ source: String) -> Void)? = nil,
    onCopyMessage: (@Sendable @MainActor (_ messageID: String, _ markdown: String) -> Void)? = nil,
    onShareMessage: (@Sendable @MainActor (_ messageID: String, _ markdown: String) -> Void)? = nil,
    onRegenerateMessage: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onEditMessage: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onOpenSources: (@Sendable @MainActor (_ messageID: String, _ sources: [TranscriptCitationSource]) -> Void)? = nil,
    onCopyReasoning: (@Sendable @MainActor (_ text: String) -> Void)? = nil,
    onShowMessageInfo: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onSaveMessageToLibrary: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onSaveMessageImages: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onSaveMessageAttachments: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onExportMessageMarkdown: (@Sendable @MainActor (_ messageID: String) -> Void)? = nil,
    onOpenInlineImage: (@Sendable @MainActor (_ urlString: String, _ altText: String?) -> Void)? = nil,
    onCopyInlineImage: (@Sendable @MainActor (_ urlString: String) -> Void)? = nil,
    onSaveInlineImage: (@Sendable @MainActor (_ urlString: String) -> Void)? = nil,
    onOpenAttachment: (@Sendable @MainActor (_ messageID: String, _ attachmentID: String) -> Void)? = nil,
    onSaveAttachmentToLibrary: (@Sendable @MainActor (_ messageID: String, _ attachmentID: String) -> Void)? = nil,
    onExpandReasoning: (@Sendable @MainActor (_ title: String, _ text: String) -> Void)? = nil
  ) {
    self.onOpenURL = onOpenURL
    self.onCopyCode = onCopyCode
    self.onShareCode = onShareCode
    self.onExpandCode = onExpandCode
    self.onCopyTable = onCopyTable
    self.onExpandTable = onExpandTable
    self.onCopyMath = onCopyMath
    self.onExpandMermaid = onExpandMermaid
    self.onCopyMessage = onCopyMessage
    self.onShareMessage = onShareMessage
    self.onRegenerateMessage = onRegenerateMessage
    self.onEditMessage = onEditMessage
    self.onOpenSources = onOpenSources
    self.onCopyReasoning = onCopyReasoning
    self.onShowMessageInfo = onShowMessageInfo
    self.onSaveMessageToLibrary = onSaveMessageToLibrary
    self.onSaveMessageImages = onSaveMessageImages
    self.onSaveMessageAttachments = onSaveMessageAttachments
    self.onExportMessageMarkdown = onExportMessageMarkdown
    self.onOpenInlineImage = onOpenInlineImage
    self.onCopyInlineImage = onCopyInlineImage
    self.onSaveInlineImage = onSaveInlineImage
    self.onOpenAttachment = onOpenAttachment
    self.onSaveAttachmentToLibrary = onSaveAttachmentToLibrary
    self.onExpandReasoning = onExpandReasoning
  }

  public static let none = TranscriptInteraction()
}
