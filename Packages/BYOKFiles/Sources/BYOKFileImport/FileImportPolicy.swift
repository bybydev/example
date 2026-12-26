import Foundation
import UniformTypeIdentifiers

public struct FileImportOptions: Sendable, Equatable {
  public var maxBytes: Int
  public var rejectEmptyFiles: Bool
  public var startAccessingSecurityScopedResource: Bool
  public var imageSpec: ImageTargetSpec?

  public init(
    maxBytes: Int = 20 * 1_024 * 1_024,
    rejectEmptyFiles: Bool = false,
    startAccessingSecurityScopedResource: Bool = true,
    imageSpec: ImageTargetSpec? = .standardImport
  ) {
    self.maxBytes = max(1, maxBytes)
    self.rejectEmptyFiles = rejectEmptyFiles
    self.startAccessingSecurityScopedResource = startAccessingSecurityScopedResource
    self.imageSpec = imageSpec
  }

  public static let `default` = FileImportOptions()
}

public struct ImportedFile: Sendable, Equatable {
  public let filename: String
  public let info: DetectedFileInfo
  public let data: Data

  public var mimeType: String { info.mimeType }
  public var format: BYOKFileFormat { info.format }
  public var isImage: Bool { info.isImage }
  public var isTextLike: Bool { info.isTextLike }
  public var byteCount: Int { data.count }

  public init(filename: String, info: DetectedFileInfo, data: Data) {
    self.filename = filename
    self.info = info
    self.data = data
  }
}

public enum FileImportPolicy {
  public static func validateFilename(_ rawName: String) throws -> String {
    let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty,
      trimmed != ".",
      trimmed != "..",
      !trimmed.contains("/"),
      !trimmed.contains("\0")
    else {
      throw BYOKFileError.invalidFilename(rawName)
    }
    return trimmed
  }
}

public enum FileImporter {
  public static func read(
    at url: URL,
    options: FileImportOptions = .default
  ) throws -> ImportedFile {
    let didAccess = options.startAccessingSecurityScopedResource
      ? url.startAccessingSecurityScopedResource()
      : false
    defer {
      if didAccess {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let filename = try FileImportPolicy.validateFilename(url.lastPathComponent)

    let values: URLResourceValues
    do {
      values = try url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey, .isDirectoryKey])
    } catch {
      throw BYOKFileError.unreadableFile(filename: filename, reason: error.localizedDescription)
    }

    if values.isDirectory == true {
      throw BYOKFileError.folderNotSupported(filename: filename)
    }
    if let fileSize = values.fileSize, fileSize > options.maxBytes {
      throw BYOKFileError.fileTooLarge(
        filename: filename,
        actualBytes: fileSize,
        maxBytes: options.maxBytes
      )
    }

    let data: Data
    do {
      data = try Data(contentsOf: url, options: [.mappedIfSafe])
    } catch {
      throw BYOKFileError.unreadableFile(filename: filename, reason: error.localizedDescription)
    }

    return try prepare(
      data: data,
      filename: filename,
      mimeType: values.contentType?.preferredMIMEType,
      contentType: values.contentType,
      options: options
    )
  }

  public static func prepare(
    data: Data,
    filename: String,
    mimeType: String? = nil,
    contentType: UTType? = nil,
    options: FileImportOptions = .default
  ) throws -> ImportedFile {
    let validName = try FileImportPolicy.validateFilename(filename)

    if options.rejectEmptyFiles, data.isEmpty {
      throw BYOKFileError.emptyFile(filename: validName)
    }
    if data.count > options.maxBytes {
      throw BYOKFileError.fileTooLarge(
        filename: validName,
        actualBytes: data.count,
        maxBytes: options.maxBytes
      )
    }

    let info = FileFormatSniffer.detect(
      filename: validName,
      mimeType: mimeType,
      data: data,
      contentType: contentType
    )

    if info.isImage, let imageSpec = options.imageSpec {
      let normalized = try ImageNormalizer.fitImage(
        data: data,
        mimeType: info.mimeType,
        filename: validName,
        spec: imageSpec
      )
      let finalFilename: String
      if normalized.wasTransformed {
        let stem = (validName as NSString).deletingPathExtension
        let safeStem = stem.isEmpty ? "image" : stem
        finalFilename = "\(safeStem).\(normalized.fileExtension)"
      } else {
        finalFilename = validName
      }
      let updatedInfo = DetectedFileInfo(
        format: .image,
        mimeType: normalized.mimeType,
        isImage: true,
        isTextLike: false
      )
      return ImportedFile(filename: finalFilename, info: updatedInfo, data: normalized.data)
    }

    return ImportedFile(filename: validName, info: info, data: data)
  }
}
