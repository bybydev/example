import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import BYOKFileImport

struct ImageNormalizerTests {
  private func makeTestImageData(
    width: Int,
    height: Int,
    type: UTType,
    noisy: Bool = false
  ) throws -> Data {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bytesPerRow = width * 4
    var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)

    if noisy {
      // Deterministic LCG noise produces high-entropy images that do not collapse
      // to trivial byte counts under JPEG compression.
      var state: UInt64 = 0x1234_5678_9ABC_DEF0
      for i in stride(from: 0, to: pixels.count, by: 4) {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        pixels[i] = UInt8((state >> 24) & 0xFF)
        pixels[i + 1] = UInt8((state >> 32) & 0xFF)
        pixels[i + 2] = UInt8((state >> 40) & 0xFF)
        pixels[i + 3] = 255
      }
    } else {
      for y in 0..<height {
        for x in 0..<width {
          let offset = (y * width + x) * 4
          pixels[offset] = UInt8((x * 255) / max(1, width))
          pixels[offset + 1] = UInt8((y * 255) / max(1, height))
          pixels[offset + 2] = 180
          pixels[offset + 3] = 255
        }
      }
    }

    let cgImage: CGImage = try pixels.withUnsafeMutableBytes { raw in
      let baseAddress = try #require(raw.baseAddress)
      let context = try #require(
        CGContext(
          data: baseAddress,
          width: width,
          height: height,
          bitsPerComponent: 8,
          bytesPerRow: bytesPerRow,
          space: colorSpace,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
      )
      return try #require(context.makeImage())
    }

    let output = NSMutableData()
    let destination = try #require(
      CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil)
    )
    CGImageDestinationAddImage(destination, cgImage, nil)
    #expect(CGImageDestinationFinalize(destination) == true)
    return output as Data
  }

  @Test func preservesSmallPNGWithoutReencoding() throws {
    let png = try makeTestImageData(width: 64, height: 48, type: .png)
    let normalized = try ImageNormalizer.fitImage(data: png, mimeType: "image/png", filename: "icon.png")
    #expect(normalized.wasTransformed == false)
    #expect(normalized.data == png)
    #expect(normalized.mimeType == "image/png")
    #expect(normalized.fileExtension == "png")
    #expect(normalized.pixelWidth == 64)
    #expect(normalized.pixelHeight == 48)
  }

  @Test func convertsDisallowedTIFFToJPEG() throws {
    let tiff = try makeTestImageData(width: 80, height: 60, type: .tiff)
    let normalized = try ImageNormalizer.fitImage(data: tiff, mimeType: "image/tiff", filename: "scan.tiff")
    #expect(normalized.wasTransformed == true)
    #expect(normalized.mimeType == "image/jpeg")
    #expect(normalized.fileExtension == "jpg")
    #expect(normalized.pixelWidth == 80)
    #expect(normalized.pixelHeight == 60)
  }

  @Test func downscalesOversizedImageUnderByteLimit() throws {
    let largePNG = try makeTestImageData(width: 900, height: 600, type: .png, noisy: true)
    #expect(largePNG.count > 120_000)

    let spec = ImageTargetSpec(maxBytes: 40_000)
    let normalized = try ImageNormalizer.fitImage(
      data: largePNG,
      mimeType: "image/png",
      filename: "huge.png",
      spec: spec
    )

    #expect(normalized.wasTransformed == true)
    #expect(normalized.mimeType == "image/jpeg")
    #expect(normalized.data.count <= 40_000)
    // Aspect ratio 3:2 should remain close to 1.5.
    let ratio = Double(normalized.pixelWidth) / Double(max(1, normalized.pixelHeight))
    #expect(abs(ratio - 1.5) < 0.08)
  }

  @Test func generatesDownsampledThumbnail() throws {
    let png = try makeTestImageData(width: 400, height: 200, type: .png)
    let thumb = try #require(ImageNormalizer.thumbnail(from: png, maxPixelSize: 100))
    let source = try #require(CGImageSourceCreateWithData(thumb as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    #expect(max(image.width, image.height) <= 100)
  }

  @Test func rejectsInvalidImageData() {
    #expect(throws: BYOKFileError.imageDecodingFailed(filename: "bad.png")) {
      _ = try ImageNormalizer.fitImage(data: Data("not an image".utf8), mimeType: "image/png", filename: "bad.png")
    }
  }
}
