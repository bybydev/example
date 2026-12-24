import Foundation

/// Platform-agnostic syntax-highlight token expressed in UTF-16 offsets so CoreText
/// can paint highlighted code without importing UIKit, AppKit, or HighlighterSwift.
public struct HighlightToken: Hashable, Sendable {
  public let utf16Location: Int
  public let utf16Length: Int
  public let color: RGBA
  public let style: InlineTextStyle

  public init(
    utf16Location: Int,
    utf16Length: Int,
    color: RGBA,
    style: InlineTextStyle = []
  ) {
    self.utf16Location = utf16Location
    self.utf16Length = utf16Length
    self.color = color
    self.style = style
  }
}

/// Off-main syntax highlighting hook injected from the host app (wrapping `Highlighter`
/// or a future Tree-sitter highlighter) while keeping `BYOKChatRendererCore` decoupled.
public protocol HighlightProvider: Sendable {
  func highlight(
    code: String,
    language: String?,
    theme: TranscriptTheme
  ) async -> [HighlightToken]?
}

/// Fast, pure-Swift lexical syntax highlighter used immediately for active streaming code
/// fences and as a zero-JS fallback when no external `HighlightProvider` is configured.
public enum StreamingCodeHighlighter {
  private static let commonKeywords: Set<String> = [
    "func", "let", "var", "struct", "class", "enum", "actor", "protocol", "extension",
    "import", "return", "if", "else", "guard", "switch", "case", "default", "for", "while",
    "in", "do", "try", "catch", "throw", "throws", "async", "await", "public", "private",
    "internal", "fileprivate", "open", "static", "final", "override", "mutating", "init",
    "deinit", "self", "Self", "nil", "true", "false", "where", "as", "is", "typealias",
    "def", "from", "class", "lambda", "yield", "with", "pass", "None", "True", "False",
    "const", "function", "export", "interface", "type", "readonly", "new", "null", "undefined",
    "SELECT", "FROM", "WHERE", "GROUP", "BY", "ORDER", "LIMIT", "JOIN", "LEFT", "INNER",
    "INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE", "CREATE", "TABLE", "INDEX",
    "AND", "OR", "NOT", "IN", "AS", "DESC", "ASC", "fn", "pub", "match", "impl", "use", "mod",
  ]

  public static func tokenize(
    code: String,
    language: String?,
    theme: TranscriptTheme
  ) -> [HighlightToken] {
    guard !code.isEmpty else { return [] }

    let normalizedLang = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let palette = Palette(isDark: theme.isDark)
    if normalizedLang == "diff" || normalizedLang == "patch" {
      return tokenizeDiff(code: code, palette: palette)
    }

    var tokens: [HighlightToken] = []
    let utf16 = Array(code.utf16)
    let count = utf16.count
    var i = 0

    let isHashCommentLang = normalizedLang == "python" || normalizedLang == "py"
      || normalizedLang == "bash" || normalizedLang == "sh" || normalizedLang == "zsh"
      || normalizedLang == "yaml" || normalizedLang == "yml" || normalizedLang == "ruby"
    let isSQL = normalizedLang == "sql"

    while i < count {
      let c = utf16[i]

      // Line comment: // or # or --
      if (c == 0x2F && i + 1 < count && utf16[i + 1] == 0x2F)
        || (isHashCommentLang && c == 0x23)
        || (isSQL && c == 0x2D && i + 1 < count && utf16[i + 1] == 0x2D)
      {
        let start = i
        while i < count && utf16[i] != 0x0A { i += 1 }
        tokens.append(
          HighlightToken(
            utf16Location: start,
            utf16Length: i - start,
            color: palette.comment,
            style: [.italic]
          )
        )
        continue
      }

      // Block comment: /* ... */
      if c == 0x2F && i + 1 < count && utf16[i + 1] == 0x2A {
        let start = i
        i += 2
        while i + 1 < count && !(utf16[i] == 0x2A && utf16[i + 1] == 0x2F) {
          i += 1
        }
        i = min(count, i + 2)
        tokens.append(
          HighlightToken(
            utf16Location: start,
            utf16Length: i - start,
            color: palette.comment,
            style: [.italic]
          )
        )
        continue
      }

      // String literals: "..." or '...'
      if c == 0x22 || c == 0x27 {
        let quote = c
        let start = i
        i += 1
        while i < count && utf16[i] != 0x0A {
          if utf16[i] == 0x5C && i + 1 < count {
            i += 2
            continue
          }
          if utf16[i] == quote {
            i += 1
            break
          }
          i += 1
        }
        tokens.append(
          HighlightToken(
            utf16Location: start,
            utf16Length: i - start,
            color: palette.string
          )
        )
        continue
      }

      // Attribute / decorator: @MainActor, @Sendable
      if c == 0x40 && i + 1 < count && isIdentifierStart(utf16[i + 1]) {
        let start = i
        i += 1
        while i < count && isIdentifierPart(utf16[i]) { i += 1 }
        tokens.append(
          HighlightToken(
            utf16Location: start,
            utf16Length: i - start,
            color: palette.attribute
          )
        )
        continue
      }

      // Numbers
      if isDigit(c) && (i == 0 || !isIdentifierPart(utf16[i - 1])) {
        let start = i
        while i < count && (isDigit(utf16[i]) || utf16[i] == 0x2E || utf16[i] == 0x5F || utf16[i] == 0x78 || utf16[i] == 0x58) {
          i += 1
        }
        tokens.append(
          HighlightToken(
            utf16Location: start,
            utf16Length: i - start,
            color: palette.number
          )
        )
        continue
      }

      // Identifiers -> keywords / PascalCase types
      if isIdentifierStart(c) {
        let start = i
        while i < count && isIdentifierPart(utf16[i]) { i += 1 }
        let slice = String(decoding: utf16[start..<i], as: UTF16.self)
        if commonKeywords.contains(slice) || (isSQL && commonKeywords.contains(slice.uppercased())) {
          tokens.append(
            HighlightToken(
              utf16Location: start,
              utf16Length: i - start,
              color: palette.keyword,
              style: [.bold]
            )
          )
        } else if let firstScalar = slice.unicodeScalars.first,
          CharacterSet.uppercaseLetters.contains(firstScalar),
          slice.count > 1
        {
          tokens.append(
            HighlightToken(
              utf16Location: start,
              utf16Length: i - start,
              color: palette.type
            )
          )
        }
        continue
      }

      i += 1
    }

    return tokens
  }

  private static func tokenizeDiff(code: String, palette: Palette) -> [HighlightToken] {
    var tokens: [HighlightToken] = []
    let utf16 = Array(code.utf16)
    let count = utf16.count
    var lineStart = 0

    while lineStart < count {
      var lineEnd = lineStart
      while lineEnd < count && utf16[lineEnd] != 0x0A {
        lineEnd += 1
      }
      let len = lineEnd - lineStart
      if len > 0 {
        let first = utf16[lineStart]
        if first == 0x2B && !(len >= 3 && utf16[lineStart + 1] == 0x2B && utf16[lineStart + 2] == 0x2B) {
          tokens.append(HighlightToken(utf16Location: lineStart, utf16Length: len, color: palette.diffAdded))
        } else if first == 0x2D && !(len >= 3 && utf16[lineStart + 1] == 0x2D && utf16[lineStart + 2] == 0x2D) {
          tokens.append(HighlightToken(utf16Location: lineStart, utf16Length: len, color: palette.diffRemoved))
        } else if first == 0x40 && len >= 2 && utf16[lineStart + 1] == 0x40 {
          tokens.append(HighlightToken(utf16Location: lineStart, utf16Length: len, color: palette.attribute, style: [.bold]))
        }
      }
      lineStart = lineEnd + 1
    }
    return tokens
  }

  private struct Palette {
    let keyword: RGBA
    let string: RGBA
    let comment: RGBA
    let number: RGBA
    let type: RGBA
    let attribute: RGBA
    let diffAdded: RGBA
    let diffRemoved: RGBA

    init(isDark: Bool) {
      if isDark {
        keyword = RGBA(r: 0.99, g: 0.48, b: 0.69, a: 1)
        string = RGBA(r: 0.99, g: 0.56, b: 0.44, a: 1)
        comment = RGBA(r: 0.52, g: 0.58, b: 0.64, a: 1)
        number = RGBA(r: 0.82, g: 0.74, b: 0.46, a: 1)
        type = RGBA(r: 0.54, g: 0.85, b: 0.99, a: 1)
        attribute = RGBA(r: 0.76, g: 0.62, b: 0.98, a: 1)
        diffAdded = RGBA(r: 0.40, g: 0.85, b: 0.52, a: 1)
        diffRemoved = RGBA(r: 0.98, g: 0.49, b: 0.46, a: 1)
      } else {
        keyword = RGBA(r: 0.68, g: 0.14, b: 0.46, a: 1)
        string = RGBA(r: 0.77, g: 0.10, b: 0.09, a: 1)
        comment = RGBA(r: 0.42, g: 0.47, b: 0.52, a: 1)
        number = RGBA(r: 0.11, g: 0.34, b: 0.76, a: 1)
        type = RGBA(r: 0.11, g: 0.44, b: 0.56, a: 1)
        attribute = RGBA(r: 0.44, g: 0.24, b: 0.72, a: 1)
        diffAdded = RGBA(r: 0.09, g: 0.48, b: 0.22, a: 1)
        diffRemoved = RGBA(r: 0.74, g: 0.15, b: 0.17, a: 1)
      }
    }
  }

  private static func isDigit(_ u: UInt16) -> Bool {
    u >= 0x30 && u <= 0x39
  }

  private static func isIdentifierStart(_ u: UInt16) -> Bool {
    (u >= 0x41 && u <= 0x5A) || (u >= 0x61 && u <= 0x7A) || u == 0x5F
  }

  private static func isIdentifierPart(_ u: UInt16) -> Bool {
    isIdentifierStart(u) || isDigit(u)
  }
}
