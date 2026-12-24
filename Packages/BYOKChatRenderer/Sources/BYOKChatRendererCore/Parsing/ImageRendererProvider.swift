import CoreGraphics
import Foundation

/// Off-main decoded/downsampled image asset cached inside `BlockLayoutSnapshot` for zero-cost
/// `draw(_:)` painting during 120Hz scrolling.
public struct RenderedImageAsset: Sendable {
  public let image: SendableCGImage
  public let pixelSize: CGSize

  public var aspectRatio: CGFloat {
    guard pixelSize.height > 0 else { return 16.0 / 9.0 }
    return max(0.25, min(pixelSize.width / pixelSize.height, 4.0))
  }

  public init(image: SendableCGImage, pixelSize: CGSize) {
    self.image = image
    self.pixelSize = pixelSize
  }
}

/// Pluggable off-main image loader & downsampler injected by the iOS/macOS host app
/// (reusing `ImageIO` / `CGImageSource`, memory/disk caches, and stored attachment thumbnail APIs)
/// so `BYOKChatRendererCore` remains decoupled from app storage and networking.
public protocol ImageRendererProvider: Sendable {
  func cachedInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset?

  func loadInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset?

  func cachedAspectRatio(for urlString: String) async -> CGFloat?

  func loadAttachmentThumbnail(
    attachmentID: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset?
}

public extension ImageRendererProvider {
  func cachedInlineImage(
    urlString: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? { nil }
  func cachedAspectRatio(for urlString: String) async -> CGFloat? { nil }
  func loadAttachmentThumbnail(
    attachmentID: String,
    maxPixelSize: CGFloat
  ) async -> RenderedImageAsset? { nil }
}
