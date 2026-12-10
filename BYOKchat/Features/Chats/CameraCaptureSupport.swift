import AVFoundation
import CoreGraphics
import Foundation
import SwiftUI
import UIKit

enum CameraAccessResult: Sendable, Equatable {
  case authorized
  case denied
  case restricted
  case unavailable
}

enum CameraAuthorizationSupport {
  @MainActor
  static var isCameraAvailable: Bool {
    UIImagePickerController.isSourceTypeAvailable(.camera)
  }

  @MainActor
  static func requestAccessIfNeeded() async -> CameraAccessResult {
    guard isCameraAvailable else { return .unavailable }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      return .authorized
    case .notDetermined:
      let granted = await AVCaptureDevice.requestAccess(for: .video)
      return granted ? .authorized : .denied
    case .denied:
      return .denied
    case .restricted:
      return .restricted
    @unknown default:
      return .denied
    }
  }
}

/// Off-main-thread downscaling, orientation normalization, and adaptive JPEG
/// compression for direct camera captures. Keeps payloads crisp for OCR/vision
/// while staying comfortably under Anthropic's 5 MB image limit and stripping
/// camera EXIF metadata (such as GPS coordinates).
enum CameraPhotoProcessor {
  static let defaultMaxLongEdge: CGFloat = 2048
  static let fallbackMaxLongEdge: CGFloat = 1568
  static let defaultCompressionQuality: CGFloat = 0.82
  static let defaultMaxByteCount = 4_500_000

  struct PreparedPhoto: Sendable {
    let data: Data
    let mimeType: String
    let pixelSize: CGSize
    let fileExtension: String
  }

  static func targetPixelSize(for size: CGSize, maxLongEdge: CGFloat) -> CGSize {
    guard size.width > 0, size.height > 0, maxLongEdge > 0 else { return .zero }
    let longEdge = max(size.width, size.height)
    if longEdge <= maxLongEdge {
      return CGSize(
        width: max(1, size.width.rounded()),
        height: max(1, size.height.rounded())
      )
    }
    let scale = maxLongEdge / longEdge
    return CGSize(
      width: max(1, (size.width * scale).rounded()),
      height: max(1, (size.height * scale).rounded())
    )
  }

  static func captureFilename(date: Date = .now) -> String {
    "camera-\(LibraryImportSupport.importStamp(date: date)).jpg"
  }

  static func prepareJPEG(
    from image: UIImage,
    maxLongEdge: CGFloat = defaultMaxLongEdge,
    compressionQuality: CGFloat = defaultCompressionQuality,
    maxByteCount: Int = defaultMaxByteCount
  ) -> PreparedPhoto? {
    let sourcePixelSize = CGSize(
      width: image.size.width * image.scale,
      height: image.size.height * image.scale
    )
    guard sourcePixelSize.width > 0,
      sourcePixelSize.height > 0,
      maxLongEdge > 0,
      maxByteCount > 0
    else { return nil }

    let primarySize = targetPixelSize(for: sourcePixelSize, maxLongEdge: maxLongEdge)
    guard let primaryImage = renderUpright(image, pixelSize: primarySize) else { return nil }

    for quality in qualitySteps(startingAt: compressionQuality) {
      guard let data = primaryImage.jpegData(compressionQuality: quality), !data.isEmpty else {
        continue
      }
      if data.count <= maxByteCount {
        return PreparedPhoto(
          data: data,
          mimeType: "image/jpeg",
          pixelSize: primarySize,
          fileExtension: "jpg"
        )
      }
    }

    let fallbackEdge = min(maxLongEdge, fallbackMaxLongEdge)
    let fallbackSize = targetPixelSize(for: sourcePixelSize, maxLongEdge: fallbackEdge)
    if fallbackSize != primarySize,
      let fallbackImage = renderUpright(image, pixelSize: fallbackSize)
    {
      for quality in [CGFloat(0.72), CGFloat(0.60), CGFloat(0.45)] {
        guard let data = fallbackImage.jpegData(compressionQuality: quality), !data.isEmpty else {
          continue
        }
        if data.count <= maxByteCount {
          return PreparedPhoto(
            data: data,
            mimeType: "image/jpeg",
            pixelSize: fallbackSize,
            fileExtension: "jpg"
          )
        }
      }
    }

    return nil
  }

  private static func qualitySteps(startingAt quality: CGFloat) -> [CGFloat] {
    let clamped = min(max(quality, 0.1), 1.0)
    var steps: [CGFloat] = [clamped]
    for fallback in [CGFloat(0.72), CGFloat(0.60)] where fallback < clamped - 0.02 {
      steps.append(fallback)
    }
    return steps
  }

  private static func renderUpright(_ image: UIImage, pixelSize: CGSize) -> UIImage? {
    guard pixelSize.width > 0, pixelSize.height > 0 else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard

    let renderer = UIGraphicsImageRenderer(size: pixelSize, format: format)
    return renderer.image { _ in
      image.draw(in: CGRect(origin: .zero, size: pixelSize))
    }
  }
}

struct CameraCaptureView: UIViewControllerRepresentable {
  let onCapture: @MainActor (UIImage) -> Void
  let onCancel: @MainActor () -> Void

  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.cameraCaptureMode = .photo
    picker.allowsEditing = false
    picker.delegate = context.coordinator
    return picker
  }

  func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {
    context.coordinator.onCapture = onCapture
    context.coordinator.onCancel = onCancel
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(onCapture: onCapture, onCancel: onCancel)
  }

  @MainActor
  final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    var onCapture: @MainActor (UIImage) -> Void
    var onCancel: @MainActor () -> Void
    private var didFinish = false

    init(
      onCapture: @escaping @MainActor (UIImage) -> Void,
      onCancel: @escaping @MainActor () -> Void
    ) {
      self.onCapture = onCapture
      self.onCancel = onCancel
    }

    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      guard !didFinish else { return }
      didFinish = true
      if let image = info[.originalImage] as? UIImage {
        onCapture(image)
      } else {
        onCancel()
      }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
      guard !didFinish else { return }
      didFinish = true
      onCancel()
    }
  }
}
