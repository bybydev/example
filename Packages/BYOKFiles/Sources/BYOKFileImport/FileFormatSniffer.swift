import Foundation
import UniformTypeIdentifiers

public enum BYOKFileFormat: String, Codable, CaseIterable, Sendable, Equatable, Hashable {
  case image
  case plainText
  case markdown
  case sourceCode
  case structuredText
  case pdf
  case docx
  case odt
  case pptx
  case doc
  case rtf
  case html
  case srt
  case vtt
  case epub
  case audio
  case video
  case binaryUnknown

  public var displayName: String {
    switch self {
    case .image: return "Image"
    case .plainText: return "Plain Text"
    case .markdown: return "Markdown"
    case .sourceCode: return "Source Code"
    case .structuredText: return "Structured Text"
    case .pdf: return "PDF"
    case .docx: return "Word Document"
    case .odt: return "OpenDocument Text"
    case .pptx: return "PowerPoint Presentation"
    case .doc: return "Legacy Word Document"
    case .rtf: return "Rich Text"
    case .html: return "HTML"
    case .srt: return "SubRip Subtitles"
    case .vtt: return "WebVTT Subtitles"
    case .epub: return "EPUB"
    case .audio: return "Audio"
    case .video: return "Video"
    case .binaryUnknown: return "Binary File"
    }
  }

  public var isRawTextFamily: Bool {
    switch self {
    case .plainText, .markdown, .sourceCode, .structuredText:
      return true
    default:
      return false
    }
  }

  public var isExtractableDocument: Bool {
    switch self {
    case .image, .binaryUnknown:
      return false
    default:
      return true
    }
  }
}

public struct DetectedFileInfo: Codable, Sendable, Equatable {
  public let format: BYOKFileFormat
  public let mimeType: String
  public let isImage: Bool
  public let isTextLike: Bool

  public init(
    format: BYOKFileFormat,
    mimeType: String,
    isImage: Bool,
    isTextLike: Bool
  ) {
    self.format = format
    self.mimeType = mimeType
    self.isImage = isImage
    self.isTextLike = isTextLike
  }
}

/// Classifies files using magic bytes, filename/extension tables, UTType,
/// MIME hints, and text-encoding sniffing so code and text files are never
/// misclassified as opaque `application/octet-stream` blobs.
public enum FileFormatSniffer {
  public static func detect(
    filename: String,
    mimeType: String? = nil,
    data: Data? = nil,
    contentType: UTType? = nil
  ) -> DetectedFileInfo {
    let lowerFilename = filename.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let ext = (lowerFilename as NSString).pathExtension
    let normalizedMIME = normalizeMIME(mimeType)
    let resolvedUTType = contentType ?? (ext.isEmpty ? nil : UTType(filenameExtension: ext))

    // 1. Magic-byte detection for unambiguous binary containers/images/PDF/RTF.
    if let data, !data.isEmpty {
      if let imageMIME = detectImageMagicMIME(data) {
        return DetectedFileInfo(format: .image, mimeType: imageMIME, isImage: true, isTextLike: false)
      }
      if isPDFMagic(data) {
        return DetectedFileInfo(
          format: .pdf,
          mimeType: "application/pdf",
          isImage: false,
          isTextLike: false
        )
      }
      if isRTFMagic(data) {
        return DetectedFileInfo(
          format: .rtf,
          mimeType: "application/rtf",
          isImage: false,
          isTextLike: false
        )
      }
      if let audioMIME = detectAudioMagicMIME(data) {
        return DetectedFileInfo(
          format: .audio,
          mimeType: audioMIME,
          isImage: false,
          isTextLike: false
        )
      }
    }

    // 2. Explicit document & media extensions.
    if let format = formatFromExtension(ext, lowerFilename: lowerFilename) {
      let resolvedMIME = canonicalMIME(
        for: format,
        extension: ext,
        providedMIME: normalizedMIME,
        utType: resolvedUTType
      )
      return DetectedFileInfo(
        format: format,
        mimeType: resolvedMIME,
        isImage: format == .image,
        isTextLike: format.isRawTextFamily
      )
    }

    // 3. Image check via MIME or UTType (covers HEIC/AVIF/etc.).
    if normalizedMIME?.hasPrefix("image/") == true || resolvedUTType?.conforms(to: .image) == true {
      let resolvedMIME = normalizedMIME ?? resolvedUTType?.preferredMIMEType ?? "image/jpeg"
      return DetectedFileInfo(format: .image, mimeType: resolvedMIME, isImage: true, isTextLike: false)
    }

    // 4. Document MIME hints when extension is missing/unusual.
    if let normalizedMIME, let format = formatFromMIME(normalizedMIME) {
      return DetectedFileInfo(
        format: format,
        mimeType: normalizedMIME,
        isImage: format == .image,
        isTextLike: format.isRawTextFamily
      )
    }

    // 5. UTType conformance for text & source code.
    if let resolvedUTType {
      if resolvedUTType.conforms(to: .pdf) {
        return DetectedFileInfo(format: .pdf, mimeType: "application/pdf", isImage: false, isTextLike: false)
      }
      if resolvedUTType.conforms(to: .rtf) {
        return DetectedFileInfo(format: .rtf, mimeType: "application/rtf", isImage: false, isTextLike: false)
      }
      if resolvedUTType.conforms(to: .html) {
        return DetectedFileInfo(format: .html, mimeType: "text/html", isImage: false, isTextLike: false)
      }
      if resolvedUTType.conforms(to: .sourceCode) {
        return DetectedFileInfo(
          format: .sourceCode,
          mimeType: nonGenericMIME(normalizedMIME, utType: resolvedUTType) ?? "text/plain",
          isImage: false,
          isTextLike: true
        )
      }
      if resolvedUTType.conforms(to: .json) || resolvedUTType.conforms(to: .xml)
        || resolvedUTType.conforms(to: .yaml) || resolvedUTType.conforms(to: .commaSeparatedText)
        || resolvedUTType.conforms(to: .tabSeparatedText)
      {
        return DetectedFileInfo(
          format: .structuredText,
          mimeType: nonGenericMIME(normalizedMIME, utType: resolvedUTType) ?? "text/plain",
          isImage: false,
          isTextLike: true
        )
      }
      if resolvedUTType.conforms(to: .plainText) || resolvedUTType.conforms(to: .text) {
        return DetectedFileInfo(
          format: .plainText,
          mimeType: nonGenericMIME(normalizedMIME, utType: resolvedUTType) ?? "text/plain",
          isImage: false,
          isTextLike: true
        )
      }
    }

    // 6. Content sniffing fallback for unknown extensions / application/octet-stream.
    if let data, !data.isEmpty {
      if let ftypMedia = detectISOContainerMedia(data) {
        return DetectedFileInfo(
          format: ftypMedia.format,
          mimeType: ftypMedia.mimeType,
          isImage: false,
          isTextLike: false
        )
      }
      if isZIPMagic(data) {
        return DetectedFileInfo(
          format: .binaryUnknown,
          mimeType: normalizedMIME ?? "application/zip",
          isImage: false,
          isTextLike: false
        )
      }
      if let decoded = TextEncodingDetector.decode(data) {
        let trimmed = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("WEBVTT") {
          return DetectedFileInfo(format: .vtt, mimeType: "text/vtt", isImage: false, isTextLike: false)
        }
        let lowerPrefix = String(trimmed.prefix(256)).lowercased()
        if lowerPrefix.hasPrefix("<!doctype html") || lowerPrefix.hasPrefix("<html") {
          return DetectedFileInfo(format: .html, mimeType: "text/html", isImage: false, isTextLike: false)
        }
        return DetectedFileInfo(
          format: .plainText,
          mimeType: nonGenericMIME(normalizedMIME, utType: resolvedUTType) ?? "text/plain",
          isImage: false,
          isTextLike: true
        )
      }
    }

    return DetectedFileInfo(
      format: .binaryUnknown,
      mimeType: normalizedMIME ?? resolvedUTType?.preferredMIMEType ?? "application/octet-stream",
      isImage: false,
      isTextLike: false
    )
  }

  // MARK: - Lookup Tables

  private static let imageExtensions: Set<String> = [
    "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "tif", "tiff", "bmp", "avif",
  ]

  private static let audioExtensions: Set<String> = [
    "m4a", "mp3", "wav", "aac", "aif", "aiff", "caf", "flac",
  ]

  private static let videoExtensions: Set<String> = [
    "mp4", "mov", "m4v",
  ]

  private static let markdownExtensions: Set<String> = [
    "md", "markdown", "mdown", "mkd", "mdx",
  ]

  private static let structuredTextExtensions: Set<String> = [
    "json", "jsonl", "ndjson", "jsonc", "yaml", "yml", "xml", "plist", "svg",
    "csv", "tsv", "toml", "ini", "cfg", "conf", "env", "properties", "xcconfig",
  ]

  private static let plainTextExtensions: Set<String> = [
    "txt", "text", "log", "diff", "patch", "tex", "bib", "org", "rst", "adoc", "asciidoc",
  ]

  private static let sourceCodeExtensions: Set<String> = [
    "swift", "ts", "tsx", "js", "jsx", "mjs", "cjs", "py", "pyi", "rb", "go", "rs",
    "java", "kt", "kts", "c", "h", "cc", "cpp", "cxx", "hpp", "hh", "m", "mm", "cs",
    "php", "sh", "bash", "zsh", "fish", "ps1", "bat", "cmd", "sql", "graphql", "gql",
    "proto", "css", "scss", "sass", "less", "vue", "svelte", "astro", "dart", "scala",
    "r", "lua", "pl", "pm", "ex", "exs", "erl", "zig", "nim", "hs", "ml", "mli", "clj",
    "cljs", "tf", "tfvars", "hcl", "dockerfile", "makefile", "cmake", "gradle", "groovy",
    "asm", "s", "sol", "vy", "prisma", "nix", "v", "sv", "vhd", "vhdl",
  ]

  private static let knownExtensionlessTextFilenames: Set<String> = [
    "dockerfile", "makefile", "procfile", "gemfile", "podfile", "brewfile",
    "vagrantfile", "justfile", "rakefile", "fastfile", "appfile", "matchfile",
    "readme", "license", "changelog", "authors", "notice", "contributing",
    ".gitignore", ".gitattributes", ".editorconfig", ".dockerignore", ".env",
    ".npmrc", ".nvmrc", ".swiftlint", ".clang-format",
  ]

  private static func formatFromExtension(_ ext: String, lowerFilename: String) -> BYOKFileFormat? {
    if !ext.isEmpty {
      switch ext {
      case "pdf": return .pdf
      case "docx": return .docx
      case "odt": return .odt
      case "pptx": return .pptx
      case "doc": return .doc
      case "rtf": return .rtf
      case "html", "htm", "xhtml": return .html
      case "srt": return .srt
      case "vtt", "webvtt": return .vtt
      case "epub": return .epub
      default: break
      }

      if imageExtensions.contains(ext) { return .image }
      if audioExtensions.contains(ext) { return .audio }
      if videoExtensions.contains(ext) { return .video }
      if markdownExtensions.contains(ext) { return .markdown }
      if structuredTextExtensions.contains(ext) { return .structuredText }
      if sourceCodeExtensions.contains(ext) { return .sourceCode }
      if plainTextExtensions.contains(ext) { return .plainText }
    }

    let base = (lowerFilename as NSString).lastPathComponent
    if knownExtensionlessTextFilenames.contains(base) || base.hasPrefix(".env.") {
      return base.hasPrefix(".env") ? .structuredText : .sourceCode
    }
    return nil
  }

  private static func formatFromMIME(_ mime: String) -> BYOKFileFormat? {
    switch mime {
    case "application/pdf": return .pdf
    case "application/vnd.openxmlformats-officedocument.wordprocessingml.document": return .docx
    case "application/vnd.oasis.opendocument.text": return .odt
    case "application/vnd.openxmlformats-officedocument.presentationml.presentation": return .pptx
    case "application/msword": return .doc
    case "application/rtf", "text/rtf": return .rtf
    case "text/html", "application/xhtml+xml": return .html
    case "application/x-subrip", "text/srt": return .srt
    case "text/vtt": return .vtt
    case "application/epub+zip": return .epub
    case "audio/mp4", "audio/x-m4a", "audio/m4a", "audio/mpeg", "audio/mp3",
      "audio/wav", "audio/x-wav", "audio/wave", "audio/aac", "audio/aiff",
      "audio/x-aiff", "audio/x-caf", "audio/flac", "audio/x-flac":
      return .audio
    case "video/mp4", "video/quicktime", "video/x-m4v":
      return .video
    case "text/markdown", "text/x-markdown": return .markdown
    case "application/json", "application/xml", "text/xml", "application/yaml",
      "application/x-yaml", "text/yaml", "text/csv", "text/tab-separated-values":
      return .structuredText
    case "application/javascript", "application/x-javascript", "text/javascript",
      "application/typescript", "text/x-swift", "text/x-python":
      return .sourceCode
    default:
      if mime.hasPrefix("text/") { return .plainText }
      return nil
    }
  }

  private static func canonicalMIME(
    for format: BYOKFileFormat,
    extension ext: String,
    providedMIME: String?,
    utType: UTType?
  ) -> String {
    switch format {
    case .pdf: return "application/pdf"
    case .docx: return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    case .odt: return "application/vnd.oasis.opendocument.text"
    case .pptx: return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
    case .doc: return "application/msword"
    case .rtf: return "application/rtf"
    case .html: return "text/html"
    case .srt: return "application/x-subrip"
    case .vtt: return "text/vtt"
    case .epub: return "application/epub+zip"
    case .audio:
      switch ext {
      case "m4a": return "audio/mp4"
      case "mp3": return "audio/mpeg"
      case "wav": return "audio/wav"
      case "aac": return "audio/aac"
      case "aif", "aiff": return "audio/aiff"
      case "caf": return "audio/x-caf"
      case "flac": return "audio/flac"
      default:
        if let providedMIME, providedMIME.hasPrefix("audio/") { return providedMIME }
        return utType?.preferredMIMEType ?? "audio/mp4"
      }
    case .video:
      switch ext {
      case "mov": return "video/quicktime"
      case "m4v": return "video/x-m4v"
      default:
        if let providedMIME, providedMIME.hasPrefix("video/") { return providedMIME }
        return "video/mp4"
      }
    case .markdown: return "text/markdown"
    case .image:
      if let providedMIME, providedMIME.hasPrefix("image/") { return providedMIME }
      if let preferred = utType?.preferredMIMEType, preferred.hasPrefix("image/") { return preferred }
      switch ext {
      case "png": return "image/png"
      case "gif": return "image/gif"
      case "webp": return "image/webp"
      case "heic": return "image/heic"
      case "heif": return "image/heif"
      case "tif", "tiff": return "image/tiff"
      case "bmp": return "image/bmp"
      default: return "image/jpeg"
      }
    case .structuredText:
      switch ext {
      case "json", "jsonl", "ndjson", "jsonc": return "application/json"
      case "yaml", "yml": return "application/yaml"
      case "xml", "plist": return "application/xml"
      case "svg": return "image/svg+xml"
      case "csv": return "text/csv"
      case "tsv": return "text/tab-separated-values"
      default: return nonGenericMIME(providedMIME, utType: utType) ?? "text/plain"
      }
    case .sourceCode, .plainText:
      return nonGenericMIME(providedMIME, utType: utType) ?? "text/plain"
    case .binaryUnknown:
      return providedMIME ?? utType?.preferredMIMEType ?? "application/octet-stream"
    }
  }

  private static func normalizeMIME(_ mime: String?) -> String? {
    guard let mime else { return nil }
    let base = mime
      .split(separator: ";", maxSplits: 1)
      .first?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    guard let base, !base.isEmpty else { return nil }
    return base
  }

  private static func nonGenericMIME(_ mime: String?, utType: UTType?) -> String? {
    if let mime, mime != "application/octet-stream" { return mime }
    if let preferred = utType?.preferredMIMEType, preferred != "application/octet-stream" {
      return preferred
    }
    return nil
  }

  // MARK: - Magic Bytes

  private static func detectImageMagicMIME(_ data: Data) -> String? {
    if data.count >= 8,
      data.prefix(8) == Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    {
      return "image/png"
    }
    if data.count >= 3, data.prefix(3) == Data([0xFF, 0xD8, 0xFF]) {
      return "image/jpeg"
    }
    if data.count >= 6 {
      let head = data.prefix(6)
      if head == Data("GIF87a".utf8) || head == Data("GIF89a".utf8) {
        return "image/gif"
      }
    }
    if data.count >= 12,
      data.prefix(4) == Data("RIFF".utf8),
      data.dropFirst(8).prefix(4) == Data("WEBP".utf8)
    {
      return "image/webp"
    }
    if data.count >= 4 {
      let head = data.prefix(4)
      if head == Data([0x49, 0x49, 0x2A, 0x00]) || head == Data([0x4D, 0x4D, 0x00, 0x2A]) {
        return "image/tiff"
      }
    }
    if data.count >= 2, data.prefix(2) == Data([0x42, 0x4D]) {
      return "image/bmp"
    }
    if data.count >= 12, data.dropFirst(4).prefix(4) == Data("ftyp".utf8) {
      let brand = String(data: data.dropFirst(8).prefix(4), encoding: .ascii)?.lowercased() ?? ""
      if ["heic", "heix", "hevc", "hevx"].contains(brand) {
        return "image/heic"
      }
      if ["mif1", "msf1", "heif"].contains(brand) {
        return "image/heif"
      }
    }
    return nil
  }

  private static func isPDFMagic(_ data: Data) -> Bool {
    data.count >= 5 && data.prefix(5) == Data("%PDF-".utf8)
  }

  private static func isRTFMagic(_ data: Data) -> Bool {
    data.count >= 5 && data.prefix(5) == Data("{\\rtf".utf8)
  }

  private static func isZIPMagic(_ data: Data) -> Bool {
    data.count >= 4 && data.prefix(4) == Data([0x50, 0x4B, 0x03, 0x04])
  }

  private static func detectAudioMagicMIME(_ data: Data) -> String? {
    if data.count >= 12,
      data.prefix(4) == Data("RIFF".utf8),
      data.dropFirst(8).prefix(4) == Data("WAVE".utf8)
    {
      return "audio/wav"
    }
    if data.count >= 4, data.prefix(4) == Data("fLaC".utf8) {
      return "audio/flac"
    }
    if data.count >= 3, data.prefix(3) == Data("ID3".utf8) {
      return "audio/mpeg"
    }
    if data.count >= 12, data.prefix(4) == Data("FORM".utf8) {
      let formType = data.dropFirst(8).prefix(4)
      if formType == Data("AIFF".utf8) || formType == Data("AIFC".utf8) {
        return "audio/aiff"
      }
    }
    if data.count >= 4, data.prefix(4) == Data("caff".utf8) {
      return "audio/x-caf"
    }
    return nil
  }

  private static func detectISOContainerMedia(_ data: Data) -> (format: BYOKFileFormat, mimeType: String)? {
    guard data.count >= 12, data.dropFirst(4).prefix(4) == Data("ftyp".utf8) else {
      return nil
    }
    let brand = String(data: data.dropFirst(8).prefix(4), encoding: .ascii)?.lowercased() ?? ""
    if brand == "m4a " {
      return (.audio, "audio/mp4")
    }
    if brand == "qt  " {
      return (.video, "video/quicktime")
    }
    if brand == "m4v " {
      return (.video, "video/x-m4v")
    }
    if ["isom", "iso2", "mp41", "mp42", "avc1"].contains(brand) {
      return (.video, "video/mp4")
    }
    return nil
  }
}
