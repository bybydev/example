import CoreGraphics
import Foundation

/// Supported sandboxed live preview artifact types for fenced code blocks.
public enum ArtifactPreviewKind: String, Hashable, Sendable {
  case html
  case svg
}

/// Pure Swift HTML/SVG artifact detection and strict no-network CSP document builder
/// shared across iOS (`BYOKChatRendererUIKit`) and macOS (`BYOKChatRendererAppKit`).
public enum ArtifactPreviewSupport {
  /// Returns `.html` or `.svg` when a code block can be previewed inside a sandboxed `WKWebView`.
  public static func kind(for language: String?, content: String) -> ArtifactPreviewKind? {
    let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedContent.isEmpty else { return nil }
    let normalized = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
    switch normalized {
    case "html", "htm":
      return .html
    case "svg":
      return .svg
    case "xml":
      return trimmedContent.localizedCaseInsensitiveContains("<svg") ? .svg : nil
    default:
      return nil
    }
  }

  /// Fixed inline preview card height inside a transcript code block.
  public static func inlineHeight(for kind: ArtifactPreviewKind) -> CGFloat {
    switch kind {
    case .svg: 240
    case .html: 320
    }
  }

  /// Validates that a link clicked inside a sandboxed preview is a safe `http`/`https` URL.
  public static func isValidBrowsableURL(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(),
      scheme == "http" || scheme == "https",
      let host = url.host,
      !host.isEmpty
    else { return false }
    return true
  }

  /// Wraps HTML or SVG source with a strict Content Security Policy that blocks all
  /// network requests, external scripts, external images, and nested frames.
  public static func sandboxedDocument(
    for content: String,
    kind: ArtifactPreviewKind,
    isDark: Bool
  ) -> String {
    let csp =
      #"<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; font-src data:;">"#
    let colorSchemeMeta = #"<meta name="color-scheme" content="\#(isDark ? "dark" : "light")">"#
    let viewportMeta = #"<meta name="viewport" content="width=device-width, initial-scale=1.0">"#
    let injectedHead = "\(csp)\n\(colorSchemeMeta)\n\(viewportMeta)"

    switch kind {
    case .svg:
      return """
      <!doctype html>
      <html>
      <head>
      <meta charset="utf-8">
      \(injectedHead)
      <style>
        html, body {
          margin: 0;
          padding: 12px;
          box-sizing: border-box;
          width: 100%;
          min-height: 100%;
          display: flex;
          align-items: center;
          justify-content: center;
          background: transparent;
          font-family: -apple-system, BlinkMacSystemFont, sans-serif;
        }
        svg {
          max-width: 100%;
          height: auto;
        }
      </style>
      </head>
      <body>
      \(content)
      </body>
      </html>
      """

    case .html:
      if let headRange = content.range(of: "<head>", options: .caseInsensitive) {
        var result = content
        result.insert(contentsOf: "\n\(injectedHead)\n", at: headRange.upperBound)
        return result
      }
      if let htmlRange = content.range(of: "<html", options: .caseInsensitive),
        let closeAngle = content.range(of: ">", range: htmlRange.upperBound..<content.endIndex)
      {
        var result = content
        result.insert(contentsOf: "\n<head>\(injectedHead)</head>\n", at: closeAngle.upperBound)
        return result
      }
      return """
      <!doctype html>
      <html>
      <head>
      <meta charset="utf-8">
      \(injectedHead)
      <style>
        html, body {
          margin: 0;
          padding: 14px;
          box-sizing: border-box;
          font-family: -apple-system, BlinkMacSystemFont, sans-serif;
          color: \(isDark ? "#e6e6e6" : "#1d1d1f");
          background: transparent;
        }
      </style>
      </head>
      <body>
      \(content)
      </body>
      </html>
      """
    }
  }
}
