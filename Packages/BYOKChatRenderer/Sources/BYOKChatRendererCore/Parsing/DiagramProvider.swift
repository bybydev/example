import CoreGraphics
import Foundation

/// Off-main rasterized diagram result cached inside `BlockLayoutSnapshot` for zero-cost
/// `draw(_:)` painting during scrolling.
public struct RenderedDiagramImage: Sendable {
  public let image: SendableCGImage
  public let pointSize: CGSize

  public var aspectRatio: CGFloat {
    guard pointSize.height > 0 else { return 1.5 }
    return max(0.25, min(pointSize.width / pointSize.height, 6.0))
  }

  public init(image: SendableCGImage, pointSize: CGSize) {
    self.image = image
    self.pointSize = pointSize
  }
}

/// Pluggable off-main Mermaid diagram rasterizer injected by the iOS/macOS host app
/// (e.g. wrapping `BeautifulMermaid`) so `BYOKChatRendererCore` remains decoupled.
public protocol DiagramProvider: Sendable {
  func renderMermaid(
    source: String,
    theme: TranscriptTheme,
    scale: CGFloat
  ) async -> RenderedDiagramImage?
}
