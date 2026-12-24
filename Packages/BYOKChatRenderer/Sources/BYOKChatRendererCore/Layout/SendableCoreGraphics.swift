import CoreGraphics
import CoreText
import Foundation

/// Immutable `Sendable` box around a CoreText `CTFrame` produced on a background
/// layout actor and read-only on the main thread during `draw(_:)`.
public final class SendableCTFrame: @unchecked Sendable {
  public let frame: CTFrame
  public let size: CGSize

  public init(frame: CTFrame, size: CGSize) {
    self.frame = frame
    self.size = size
  }
}

/// Immutable `Sendable` box around a CoreGraphics `CGImage`.
public final class SendableCGImage: @unchecked Sendable {
  public let image: CGImage

  public init(image: CGImage) {
    self.image = image
  }
}

/// Immutable `Sendable` box around a defensively copied `NSAttributedString`.
public final class SendableAttributedString: @unchecked Sendable {
  public let attributedString: NSAttributedString

  public init(_ attributedString: NSAttributedString) {
    self.attributedString = NSAttributedString(attributedString: attributedString)
  }
}
