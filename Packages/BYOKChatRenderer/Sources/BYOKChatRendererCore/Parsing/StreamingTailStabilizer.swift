import Foundation

/// Speculatively closes dangling Markdown delimiters on an active streaming tail so
/// live tokens render formatted smoothly without raw `**`, `` ` ``, `~~`, or unclosed
/// code-fence flicker before the closing delimiter arrives.
public enum StreamingTailStabilizer {
  public static func stabilize(_ markdown: String) -> String {
    guard !markdown.isEmpty else { return markdown }

    let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    var openFenceChar: Character?
    var openFenceLength = 0
    var openMathDelimiter: String?  // "$$" or "\\["

    for line in lines {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if let mathDelim = openMathDelimiter {
        let closing = mathDelim == "$$" ? "$$" : "\\]"
        if trimmed == closing || trimmed.hasSuffix(closing) {
          openMathDelimiter = nil
        }
        continue
      }

      if let fenceChar = openFenceChar {
        if isClosingFence(trimmed, char: fenceChar, minLength: openFenceLength) {
          openFenceChar = nil
          openFenceLength = 0
        }
        continue
      }

      if let (ch, len) = openingFence(trimmed) {
        openFenceChar = ch
        openFenceLength = len
        continue
      }

      if trimmed == "$$" || (trimmed.hasPrefix("$$") && !trimmed.dropFirst(2).contains("$$")) {
        openMathDelimiter = "$$"
        continue
      }
      if trimmed == "\\[" || (trimmed.hasPrefix("\\[") && !trimmed.contains("\\]")) {
        openMathDelimiter = "\\["
        continue
      }
    }

    // 1. If inside an unclosed fenced code block, close the fence so the streaming code block
    //    renders immediately with live syntax highlighting rather than raw backticks.
    if let fenceChar = openFenceChar {
      let closer = String(repeating: fenceChar, count: max(3, openFenceLength))
      return markdown.hasSuffix("\n") ? "\(markdown)\(closer)" : "\(markdown)\n\(closer)"
    }

    // 2. If inside an unclosed display math block, do not speculatively close partial TeX.
    if openMathDelimiter != nil {
      return markdown
    }

    // 3. Stabilize unclosed inline delimiters on the final active paragraph only.
    let trailingParagraphStart = markdown.range(of: "\n\n", options: .backwards)?.upperBound
      ?? markdown.startIndex
    let tail = String(markdown[trailingParagraphStart...])
    let suffix = closingInlineSuffix(for: tail)
    guard !suffix.isEmpty else { return markdown }
    return markdown + suffix
  }

  private static func closingInlineSuffix(for paragraph: String) -> String {
    let chars = Array(paragraph)
    let count = chars.count
    var inInlineCode = false
    var boldOpen = false
    var strikeOpen = false
    var italicOpen = false

    var i = 0
    while i < count {
      let ch = chars[i]
      if ch == "\\", i + 1 < count {
        i += 2
        continue
      }
      if ch == "`" {
        inInlineCode.toggle()
        i += 1
        continue
      }
      if inInlineCode {
        i += 1
        continue
      }
      if ch == "*", i + 1 < count, chars[i + 1] == "*" {
        boldOpen.toggle()
        i += 2
        continue
      }
      if ch == "~", i + 1 < count, chars[i + 1] == "~" {
        strikeOpen.toggle()
        i += 2
        continue
      }
      if ch == "*" {
        // Ignore bullet list markers like "* item" at line start.
        let atLineStart = i == 0 || chars[i - 1] == "\n"
        let followedBySpace = i + 1 < count && chars[i + 1] == " "
        if !(atLineStart && followedBySpace) {
          italicOpen.toggle()
        }
        i += 1
        continue
      }
      i += 1
    }

    var suffix = ""
    if inInlineCode {
      suffix.append("`")
    }
    if italicOpen {
      suffix.append("*")
    }
    if boldOpen {
      suffix.append("**")
    }
    if strikeOpen {
      suffix.append("~~")
    }
    return suffix
  }

  private static func openingFence(_ trimmedLine: String) -> (Character, Int)? {
    guard let first = trimmedLine.first, first == "`" || first == "~" else { return nil }
    var count = 0
    for ch in trimmedLine {
      if ch == first { count += 1 } else { break }
    }
    guard count >= 3 else { return nil }
    if first == "`", trimmedLine.dropFirst(count).contains("`") { return nil }
    return (first, count)
  }

  private static func isClosingFence(_ trimmedLine: String, char: Character, minLength: Int) -> Bool {
    guard !trimmedLine.isEmpty else { return false }
    var count = 0
    for ch in trimmedLine {
      if ch == char { count += 1 } else { return false }
    }
    return count >= minLength
  }
}
