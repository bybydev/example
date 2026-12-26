import Foundation

public enum BYOKFileError: Error, LocalizedError, Sendable, Equatable {
  case folderNotSupported(filename: String)
  case emptyFile(filename: String)
  case fileTooLarge(filename: String, actualBytes: Int, maxBytes: Int)
  case invalidFilename(String)
  case unreadableFile(filename: String, reason: String)
  case unsupportedFormat(filename: String, mimeType: String?)
  case unsupportedOnCurrentPlatform(format: BYOKFileFormat)
  case imageDecodingFailed(filename: String)
  case imageExceedsLimit(filename: String, actualBytes: Int, maxBytes: Int)
  case encryptedDocument(filename: String)
  case noReadableContent(filename: String)
  case noAudioTrack(filename: String)
  case extractionFailed(filename: String, reason: String)
  case cancelled

  public var errorDescription: String? {
    switch self {
    case .folderNotSupported(let filename):
      return "Folders are not supported: \(filename)."
    case .emptyFile(let filename):
      return "\(filename) is empty."
    case .fileTooLarge(let filename, let actualBytes, let maxBytes):
      let actual = ByteCountFormatter.string(fromByteCount: Int64(actualBytes), countStyle: .file)
      let limit = ByteCountFormatter.string(fromByteCount: Int64(maxBytes), countStyle: .file)
      return "\(filename) (\(actual)) exceeds the \(limit) limit."
    case .invalidFilename(let name):
      return "Invalid filename: \(name)."
    case .unreadableFile(let filename, let reason):
      return "Could not read \(filename): \(reason)"
    case .unsupportedFormat(let filename, _):
      return "\(filename) is not a supported file format."
    case .unsupportedOnCurrentPlatform(let format):
      return "\(format.displayName) files are not supported on this platform."
    case .imageDecodingFailed(let filename):
      return "Could not decode image \(filename)."
    case .imageExceedsLimit(let filename, let actualBytes, let maxBytes):
      let actual = ByteCountFormatter.string(fromByteCount: Int64(actualBytes), countStyle: .file)
      let limit = ByteCountFormatter.string(fromByteCount: Int64(maxBytes), countStyle: .file)
      return "\(filename) could not be resized below \(limit) (smallest size: \(actual))."
    case .encryptedDocument(let filename):
      return "\(filename) is encrypted or password-protected and cannot be read."
    case .noReadableContent(let filename):
      return "\(filename) does not contain readable text."
    case .noAudioTrack(let filename):
      return "\(filename) has no audio track to transcribe. Switch to a Gemini model to send silent videos natively."
    case .extractionFailed(let filename, let reason):
      return "Failed to extract \(filename): \(reason)"
    case .cancelled:
      return "File processing was cancelled."
    }
  }
}
