import CoreGraphics
import Foundation
import Testing
import UIKit

@testable import BYOKchat

@Suite("Camera photo processor")
struct CameraPhotoProcessorTests {
  @Test("Downscales landscape and portrait dimensions to 2048px long edge")
  func targetPixelSizeDownscales() {
    let landscape = CameraPhotoProcessor.targetPixelSize(
      for: CGSize(width: 4032, height: 3024),
      maxLongEdge: CameraPhotoProcessor.defaultMaxLongEdge
    )
    #expect(landscape == CGSize(width: 2048, height: 1536))

    let portrait = CameraPhotoProcessor.targetPixelSize(
      for: CGSize(width: 3024, height: 4032),
      maxLongEdge: CameraPhotoProcessor.defaultMaxLongEdge
    )
    #expect(portrait == CGSize(width: 1536, height: 2048))
  }

  @Test("Does not upscale images already within max long edge")
  func targetPixelSizeDoesNotUpscale() {
    let small = CameraPhotoProcessor.targetPixelSize(
      for: CGSize(width: 800, height: 600),
      maxLongEdge: CameraPhotoProcessor.defaultMaxLongEdge
    )
    #expect(small == CGSize(width: 800, height: 600))
  }

  @Test("Downscales large photo to valid JPEG within default limits")
  func prepareJPEGDownscalesLargeImage() throws {
    let cgImage = try makePatternCGImage(width: 3000, height: 2000)
    let source = UIImage(cgImage: cgImage, scale: 1, orientation: .up)

    let prepared = try #require(CameraPhotoProcessor.prepareJPEG(from: source))
    #expect(prepared.mimeType == "image/jpeg")
    #expect(prepared.fileExtension == "jpg")
    #expect(prepared.pixelSize == CGSize(width: 2048, height: 1365))
    #expect(prepared.data.count <= CameraPhotoProcessor.defaultMaxByteCount)
    #expect(LibraryImportSupport.isJPEG(prepared.data))

    let decoded = try #require(UIImage(data: prepared.data))
    #expect(decoded.imageOrientation == .up)
    #expect(Int((decoded.size.width * decoded.scale).rounded()) == 2048)
    #expect(Int((decoded.size.height * decoded.scale).rounded()) == 1365)
  }

  @Test("Bakes rotated camera orientation upright into output pixels")
  func prepareJPEGNormalizesOrientation() throws {
    let cgImage = try makePatternCGImage(width: 3000, height: 2000)
    // Raw landscape sensor pixels with `.right` orientation represent a 2000x3000 portrait photo.
    let rotated = UIImage(cgImage: cgImage, scale: 1, orientation: .right)

    let prepared = try #require(CameraPhotoProcessor.prepareJPEG(from: rotated))
    #expect(prepared.pixelSize == CGSize(width: 1365, height: 2048))

    let decoded = try #require(UIImage(data: prepared.data))
    #expect(decoded.imageOrientation == .up)
    #expect(Int((decoded.size.width * decoded.scale).rounded()) == 1365)
    #expect(Int((decoded.size.height * decoded.scale).rounded()) == 2048)
  }

  @Test("Leaves smaller photos at their original pixel dimensions")
  func prepareJPEGPreservesSmallImageDimensions() throws {
    let cgImage = try makePatternCGImage(width: 640, height: 480)
    let source = UIImage(cgImage: cgImage, scale: 1, orientation: .up)

    let prepared = try #require(CameraPhotoProcessor.prepareJPEG(from: source))
    #expect(prepared.pixelSize == CGSize(width: 640, height: 480))

    let decoded = try #require(UIImage(data: prepared.data))
    #expect(Int((decoded.size.width * decoded.scale).rounded()) == 640)
    #expect(Int((decoded.size.height * decoded.scale).rounded()) == 480)
  }

  @Test("Steps down JPEG quality or size to meet a tighter byte cap")
  func prepareJPEGRespectsAdaptiveByteCap() throws {
    let cgImage = try makePatternCGImage(width: 2400, height: 1800)
    let source = UIImage(cgImage: cgImage, scale: 1, orientation: .up)

    let baseline = try #require(
      CameraPhotoProcessor.prepareJPEG(
        from: source,
        maxLongEdge: 2048,
        compressionQuality: 0.82,
        maxByteCount: 20_000_000
      )
    )
    let tightCap = max(1, Int(Double(baseline.data.count) * 0.75))

    let constrained = try #require(
      CameraPhotoProcessor.prepareJPEG(
        from: source,
        maxLongEdge: 2048,
        compressionQuality: 0.82,
        maxByteCount: tightCap
      )
    )
    #expect(constrained.data.count <= tightCap)
    #expect(constrained.data.count < baseline.data.count)
    #expect(LibraryImportSupport.isJPEG(constrained.data))

    let impossible = CameraPhotoProcessor.prepareJPEG(
      from: source,
      maxLongEdge: 2048,
      compressionQuality: 0.82,
      maxByteCount: 64
    )
    #expect(impossible == nil)
  }

  @Test("Generates sortable camera JPEG filenames")
  func captureFilenameFormat() {
    var components = DateComponents()
    components.calendar = Calendar(identifier: .gregorian)
    components.timeZone = TimeZone.current
    components.year = 2026
    components.month = 12
    components.day = 10
    components.hour = 11
    components.minute = 58
    components.second = 48
    let date = components.date ?? .now

    let filename = CameraPhotoProcessor.captureFilename(date: date)
    #expect(filename == "camera-2026-12-10T115848.jpg")
  }

  private func makePatternCGImage(width: Int, height: Int) throws -> CGImage {
    let bytesPerRow = width * 4
    var pixels = [UInt8](repeating: 255, count: bytesPerRow * height)
    var state: UInt64 = 0x5EED_CAFE_BABE_1234
    let blockSize = 4

    for blockY in stride(from: 0, to: height, by: blockSize) {
      for blockX in stride(from: 0, to: width, by: blockSize) {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let r = UInt8((state >> 16) & 0xFF)
        let g = UInt8((state >> 24) & 0xFF)
        let b = UInt8((state >> 32) & 0xFF)

        let maxY = min(height, blockY + blockSize)
        let maxX = min(width, blockX + blockSize)
        for y in blockY..<maxY {
          let rowOffset = y * bytesPerRow
          for x in blockX..<maxX {
            let offset = rowOffset + x * 4
            pixels[offset] = r
            pixels[offset + 1] = g
            pixels[offset + 2] = b
            pixels[offset + 3] = 255
          }
        }
      }
    }

    let data = Data(pixels)
    let provider = try #require(CGDataProvider(data: data as CFData))
    return try #require(
      CGImage(
        width: width,
        height: height,
        bitsPerComponent: 8,
        bitsPerPixel: 32,
        bytesPerRow: bytesPerRow,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider,
        decode: nil,
        shouldInterpolate: true,
        intent: .defaultIntent
      )
    )
  }
}
