import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct ImageTargetSpec: Sendable, Equatable {
  public var maxBytes: Int
  public var maxPixelDimension: Int?
  public var allowedMIMETypes: Set<String>
  public var initialJPEGQuality: Double
  public var minimumJPEGQuality: Double

  public init(
    maxBytes: Int = 20 * 1_024 * 1_024,
    maxPixelDimension: Int? = nil,
    allowedMIMETypes: Set<String> = ["image/jpeg", "image/png", "image/gif", "image/webp"],
    initialJPEGQuality: Double = 0.9,
    minimumJPEGQuality: Double = 0.45
  ) {
    self.maxBytes = max(1, maxBytes)
    self.maxPixelDimension = maxPixelDimension.map { max(1, $0) }
    self.allowedMIMETypes = Set(allowedMIMETypes.map { $0.lowercased() })
    self.initialJPEGQuality = min(1.0, max(0.1, initialJPEGQuality))
    self.minimumJPEGQuality = min(self.initialJPEGQuality, max(0.1, minimumJPEGQuality))
  }

  public static let standardImport = ImageTargetSpec()
}

public struct NormalizedImage: Sendable, Equatable {
  public let data: Data
  public let mimeType: String
  public let fileExtension: String
  public let pixelWidth: Int
  public let pixelHeight: Int
  public let wasTransformed: Bool

  public init(
    data: Data,
    mimeType: String,
    fileExtension: String,
    pixelWidth: Int,
    pixelHeight: Int,
    wasTransformed: Bool
  ) {
    self.data = data
    self.mimeType = mimeType
    self.fileExtension = fileExtension
    self.pixelWidth = pixelWidth
    self.pixelHeight = pixelHeight
    self.wasTransformed = wasTransformed
  }
}

/// Cross-platform ImageIO/CoreGraphics image normalization, provider-limit
/// downscaling, and thumbnail generation with zero UIKit/AppKit dependencies.
public enum ImageNormalizer {
  public static func fitImage(
    data: Data,
    mimeType: String? = nil,
    filename: String = "image",
    spec: ImageTargetSpec = .standardImport
  ) throws -> NormalizedImage {
    guard !data.isEmpty,
      let source = CGImageSourceCreateWithData(data as CFData, nil)
    else {
      throw BYOKFileError.imageDecodingFailed(filename: filename)
    }

    let dimensions = orientedPixelDimensions(from: source)
    guard dimensions.width > 0, dimensions.height > 0 else {
      throw BYOKFileError.imageDecodingFailed(filename: filename)
    }

    let detectedMIME = detectMIMEType(source: source, data: data, fallback: mimeType)
    let longestEdge = max(dimensions.width, dimensions.height)
    let fitsDimensions = spec.maxPixelDimension.map { longestEdge <= $0 } ?? true

    // Preserve original bytes untouched when format, size, and dimensions already satisfy the target spec.
    if spec.allowedMIMETypes.contains(detectedMIME),
      data.count <= spec.maxBytes,
      fitsDimensions
    {
      return NormalizedImage(
        data: data,
        mimeType: detectedMIME,
        fileExtension: fileExtension(for: detectedMIME),
        pixelWidth: dimensions.width,
        pixelHeight: dimensions.height,
        wasTransformed: false
      )
    }

    let initialMaxDimension = min(longestEdge, spec.maxPixelDimension ?? longestEdge)
    var candidateDimension = max(1, initialMaxDimension)
    var smallestAttempt: (data: Data, width: Int, height: Int)?

    // Try progressive quality reductions at the current scale, then step down
    // pixel dimensions until the encoded JPEG fits within `spec.maxBytes`.
    for _ in 0..<8 {
      guard let cgImage = renderOrientedImage(from: source, maxPixelDimension: candidateDimension) else {
        throw BYOKFileError.imageDecodingFailed(filename: filename)
      }

      for quality in qualitySteps(from: spec.initialJPEGQuality, to: spec.minimumJPEGQuality) {
        guard let encoded = encodeJPEG(cgImage, quality: quality) else { continue }
        if smallestAttempt == nil || encoded.count < smallestAttempt!.data.count {
          smallestAttempt = (encoded, cgImage.width, cgImage.height)
        }
        if encoded.count <= spec.maxBytes {
          return NormalizedImage(
            data: encoded,
            mimeType: "image/jpeg",
            fileExtension: "jpg",
            pixelWidth: cgImage.width,
            pixelHeight: cgImage.height,
            wasTransformed: true
          )
        }
      }

      if candidateDimension <= 64 {
        break
      }
      candidateDimension = max(64, Int((Double(candidateDimension) * 0.72).rounded(.down)))
    }

    if let smallestAttempt {
      throw BYOKFileError.imageExceedsLimit(
        filename: filename,
        actualBytes: smallestAttempt.data.count,
        maxBytes: spec.maxBytes
      )
    }
    throw BYOKFileError.imageDecodingFailed(filename: filename)
  }

  public static func thumbnail(
    from data: Data,
    maxPixelSize: Int,
    compressionQuality: Double = 0.82
  ) -> Data? {
    guard !data.isEmpty, maxPixelSize > 0,
      let source = CGImageSourceCreateWithData(data as CFData, nil),
      let cgImage = renderOrientedImage(from: source, maxPixelDimension: maxPixelSize)
    else {
      return nil
    }
    return encodeJPEG(cgImage, quality: min(1.0, max(0.1, compressionQuality)))
  }

  // MARK: - Internals

  private static func orientedPixelDimensions(from source: CGImageSource) -> (width: Int, height: Int) {
    guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
      if let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
        return (image.width, image.height)
      }
      return (0, 0)
    }

    let rawWidth = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
    let rawHeight = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
    let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1

    // EXIF orientations 5...8 rotate 90°/270°, swapping displayed width and height.
    if (5...8).contains(orientation) {
      return (rawHeight, rawWidth)
    }
    return (rawWidth, rawHeight)
  }

  private static func renderOrientedImage(
    from source: CGImageSource,
    maxPixelDimension: Int
  ) -> CGImage? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelDimension,
      kCGImageSourceShouldCacheImmediately: true,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

  private static func encodeJPEG(_ image: CGImage, quality: Double) -> Data? {
    let output = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(
      output,
      UTType.jpeg.identifier as CFString,
      1,
      nil
    ) else {
      return nil
    }
    let properties: [CFString: Any] = [
      kCGImageDestinationLossyCompressionQuality: quality,
    ]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return output as Data
  }

  private static func qualitySteps(from high: Double, to low: Double) -> [Double] {
    guard high - low > 0.05 else { return [high] }
    let mid = (high + low) / 2.0
    return [high, mid, low]
  }

  private static func detectMIMEType(
    source: CGImageSource,
    data: Data,
    fallback: String?
  ) -> String {
    if let typeIdentifier = CGImageSourceGetType(source) as String?,
      let utType = UTType(typeIdentifier),
      let preferred = utType.preferredMIMEType?.lowercased()
    {
      return preferred
    }
    let sniffed = FileFormatSniffer.detect(filename: "image", mimeType: fallback, data: data)
    return sniffed.mimeType.lowercased()
  }

  private static func fileExtension(for mimeType: String) -> String {
    switch mimeType.lowercased() {
    case "image/png": return "png"
    case "image/gif": return "gif"
    case "image/webp": return "webp"
    case "image/heic": return "heic"
    case "image/heif": return "heif"
    default: return "jpg"
    }
  }
}
