import Foundation
import Markdown

/// Splits assistant Markdown into virtualized `BlockKind` items using `swiftlang/swift-markdown`
/// (`cmark-gfm`) plus pre/post passes for:
/// - Display (`$$...$$`, `\[...\]`) and inline (`$...$`, `\(...\)`) LaTeX
/// - GFM callouts (`> [!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]`, `[!CAUTION]`)
/// - Collapsible `<details><summary>...</summary>...</details>` blocks
/// - Footnote definitions (`[^1]: ...`) and inline footnote references (`[^1]`)
public enum BlockMarkdownParser {
  /// Maximum approximate plain-text characters per chunked prose cell so very long
  /// prose answers split cleanly at natural Markdown block boundaries.
  public static let defaultMaxProseChunkCharacters = 2_400

  private enum RawSegment {
    case markdown(String)
    case displayMath(String)
    case details(summary: String, bodyMarkdown: String, isClosed: Bool)
  }

  public static func parseBlocks(
    markdown: String,
    isStreaming: Bool = false,
    maxProseChunkCharacters: Int = defaultMaxProseChunkCharacters
  ) -> [BlockKind] {
    let source = isStreaming ? StreamingTailStabilizer.stabilize(markdown) : markdown
    let (bodyWithoutFootnotes, footnoteDefinitions) = extractFootnoteDefinitions(from: source)

    // Assign stable 1-based display indices in definition order (or reference order).
    var footnoteIndexByID: [String: Int] = [:]
    for (idx, def) in footnoteDefinitions.enumerated() {
      footnoteIndexByID[def.id] = idx + 1
    }

    let segments = extractSpecialBlockSegments(from: bodyWithoutFootnotes)
    var results: [BlockKind] = []
    var proseBuffer: [ProseElement] = []
    var proseCharCount = 0

    func flushProse() {
      guard !proseBuffer.isEmpty else { return }
      results.append(
        .prose(
          ProsePayload(
            elements: proseBuffer,
            plainTextLength: proseCharCount
          )
        )
      )
      proseBuffer.removeAll(keepingCapacity: true)
      proseCharCount = 0
    }

    func appendProseElements(_ elements: [ProseElement], addedChars: Int) {
      guard !elements.isEmpty else { return }
      if !proseBuffer.isEmpty && proseCharCount + addedChars > maxProseChunkCharacters {
        flushProse()
      }
      proseBuffer.append(contentsOf: elements)
      proseCharCount += addedChars
    }

    for segment in segments {
      switch segment {
      case .displayMath(let latex):
        flushProse()
        results.append(.displayMath(latex: latex))

      case .details(let summary, let bodyMarkdown, let isClosed):
        flushProse()
        let bodyPayload = parseProsePayload(
          markdown: bodyMarkdown,
          footnoteIndexByID: footnoteIndexByID
        )
        results.append(.details(summary: summary, body: bodyPayload, isClosed: isClosed))

      case .markdown(let chunk):
        let trimmed = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { continue }
        let document = Document(parsing: chunk)
        for child in document.children {
          if let codeBlock = child as? CodeBlock {
            flushProse()
            let language = codeBlock.language?.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedLang = (language?.isEmpty == false) ? language : nil
            let code = trimTrailingSingleNewline(codeBlock.code)
            if Self.isMermaidLanguage(normalizedLang) {
              results.append(.mermaidDiagram(source: code))
            } else {
              results.append(.codeBlock(language: normalizedLang, code: code))
            }
          } else if let table = child as? Table {
            flushProse()
            results.append(.table(convertTable(table, footnoteIndexByID: footnoteIndexByID)))
          } else if let blockQuote = child as? BlockQuote,
            let callout = convertCalloutIfPresent(blockQuote, footnoteIndexByID: footnoteIndexByID)
          {
            flushProse()
            results.append(callout)
          } else if let htmlBlock = child as? HTMLBlock,
            let htmlImages = extractHTMLImages(from: htmlBlock.rawHTML),
            !htmlImages.isEmpty
          {
            flushProse()
            for img in htmlImages {
              results.append(.inlineImage(img))
            }
          } else if let paragraph = child as? Paragraph,
            paragraphContainsVisualImage(paragraph)
          {
            let segments = splitParagraphAroundImages(
              paragraph,
              footnoteIndexByID: footnoteIndexByID
            )
            for part in segments {
              switch part {
              case .prose(let runs, let count):
                if !runs.isEmpty {
                  appendProseElements([.paragraph(runs: runs)], addedChars: count)
                }
              case .image(let payload):
                flushProse()
                results.append(.inlineImage(payload))
              }
            }
          } else {
            var extracted: [ProseElement] = []
            var charCount = 0
            collectProseElements(
              from: child,
              indentLevel: 0,
              footnoteIndexByID: footnoteIndexByID,
              into: &extracted,
              charCount: &charCount
            )
            appendProseElements(extracted, addedChars: charCount)
          }
        }
      }
    }

    flushProse()

    if !footnoteDefinitions.isEmpty {
      let items: [FootnoteItem] = footnoteDefinitions.enumerated().map { idx, def in
        let doc = Document(parsing: def.body)
        var runs: [InlineRun] = []
        for (childIdx, child) in doc.children.enumerated() {
          if childIdx > 0 && !runs.isEmpty {
            runs.append(.lineBreak)
          }
          let (childRuns, _) = extractFlatInlineRuns(from: child, footnoteIndexByID: footnoteIndexByID)
          runs.append(contentsOf: childRuns)
        }
        return FootnoteItem(identifier: def.id, displayIndex: idx + 1, runs: runs)
      }
      results.append(.footnotes(items))
    }

    return results
  }

  public static func isMermaidLanguage(_ language: String?) -> Bool {
    guard let normalized = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
      !normalized.isEmpty
    else { return false }
    let firstToken = normalized.split(whereSeparator: { $0.isWhitespace || $0 == "{" }).first.map(String.init) ?? normalized
    return firstToken == "mermaid" || firstToken == "mmd"
  }

  private static func parseProsePayload(
    markdown: String,
    footnoteIndexByID: [String: Int]
  ) -> ProsePayload {
    let trimmed = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      return ProsePayload(elements: [], plainTextLength: 0)
    }
    let document = Document(parsing: trimmed)
    var elements: [ProseElement] = []
    var charCount = 0
    for child in document.children {
      collectProseElements(
        from: child,
        indentLevel: 0,
        footnoteIndexByID: footnoteIndexByID,
        into: &elements,
        charCount: &charCount
      )
    }
    return ProsePayload(elements: elements, plainTextLength: charCount)
  }

  // MARK: - Footnote Definitions Pre-Pass (Code-Fence Aware)

  private struct RawFootnoteDefinition {
    let id: String
    var body: String
  }

  private static func extractFootnoteDefinitions(
    from source: String
  ) -> (cleanedMarkdown: String, definitions: [RawFootnoteDefinition]) {
    guard source.contains("[^") else { return (source, []) }

    let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    var keptLines: [String] = []
    var definitions: [RawFootnoteDefinition] = []
    var seenIDs: Set<String> = []

    var inFenceChar: Character?
    var inFenceLength = 0
    var activeDefIndex: Int?

    for line in lines {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if let fenceChar = inFenceChar {
        activeDefIndex = nil
        keptLines.append(line)
        if isClosingFence(trimmed, char: fenceChar, minLength: inFenceLength) {
          inFenceChar = nil
          inFenceLength = 0
        }
        continue
      } else if let (fenceChar, length) = openingFence(trimmed) {
        activeDefIndex = nil
        inFenceChar = fenceChar
        inFenceLength = length
        keptLines.append(line)
        continue
      }

      if let parsed = parseFootnoteDefinitionHeader(line) {
        if !seenIDs.contains(parsed.id) {
          seenIDs.insert(parsed.id)
          definitions.append(RawFootnoteDefinition(id: parsed.id, body: parsed.body))
          activeDefIndex = definitions.count - 1
        } else {
          activeDefIndex = nil
        }
        continue
      }

      // Indented continuation line belonging to the current footnote definition.
      if let defIdx = activeDefIndex,
        (line.hasPrefix("  ") || line.hasPrefix("\t")) && !trimmed.isEmpty
      {
        if !definitions[defIdx].body.isEmpty {
          definitions[defIdx].body.append("\n")
        }
        definitions[defIdx].body.append(trimmed)
        continue
      }

      activeDefIndex = nil
      keptLines.append(line)
    }

    guard !definitions.isEmpty else { return (source, []) }
    return (keptLines.joined(separator: "\n"), definitions)
  }

  private static func parseFootnoteDefinitionHeader(_ line: String) -> (id: String, body: String)? {
    guard line.hasPrefix("[^") else { return nil }
    guard let closeRange = line.range(of: "]:") else { return nil }
    let id = String(line[line.index(line.startIndex, offsetBy: 2)..<closeRange.lowerBound])
      .trimmingCharacters(in: .whitespaces)
    guard !id.isEmpty, !id.contains(" "), !id.contains("]") else { return nil }
    let body = String(line[closeRange.upperBound...]).trimmingCharacters(in: .whitespaces)
    return (id, body)
  }

  // MARK: - Display Math & `<details>` Pre-Pass (Code-Fence Aware)

  private static func extractSpecialBlockSegments(from source: String) -> [RawSegment] {
    let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    var segments: [RawSegment] = []
    var markdownLines: [String] = []
    var mathLines: [String] = []

    var inFenceChar: Character?
    var inFenceLength = 0
    var activeMathDelimiter: String?  // "$$" or "\\["
    var inDetails = false
    var detailsSummary = "Details"
    var detailsBodyLines: [String] = []

    func flushMarkdown() {
      guard !markdownLines.isEmpty else { return }
      segments.append(.markdown(markdownLines.joined(separator: "\n")))
      markdownLines.removeAll(keepingCapacity: true)
    }

    func flushMath() {
      let body = mathLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
      mathLines.removeAll(keepingCapacity: true)
      if !body.isEmpty {
        segments.append(.displayMath(body))
      }
    }

    func flushDetails(isClosed: Bool) {
      let body = detailsBodyLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
      let summary = detailsSummary.trimmingCharacters(in: .whitespacesAndNewlines)
      segments.append(
        .details(
          summary: summary.isEmpty ? "Details" : summary,
          bodyMarkdown: body,
          isClosed: isClosed
        )
      )
      detailsSummary = "Details"
      detailsBodyLines.removeAll(keepingCapacity: true)
      inDetails = false
    }

    for line in lines {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      let lowerTrimmed = trimmed.lowercased()

      // Inside `<details>` block
      if inDetails {
        if let summaryRangeStart = lowerTrimmed.range(of: "<summary>"),
          let summaryRangeEnd = lowerTrimmed.range(of: "</summary>")
        {
          let offsetStart = lowerTrimmed.distance(from: lowerTrimmed.startIndex, to: summaryRangeStart.upperBound)
          let offsetEnd = lowerTrimmed.distance(from: lowerTrimmed.startIndex, to: summaryRangeEnd.lowerBound)
          if offsetEnd >= offsetStart {
            let sIdx = trimmed.index(trimmed.startIndex, offsetBy: offsetStart)
            let eIdx = trimmed.index(trimmed.startIndex, offsetBy: offsetEnd)
            detailsSummary = String(trimmed[sIdx..<eIdx])
          }
          let afterOffset = lowerTrimmed.distance(from: lowerTrimmed.startIndex, to: summaryRangeEnd.upperBound)
          let remainder = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: afterOffset)...])
            .trimmingCharacters(in: .whitespaces)
          if remainder.lowercased().contains("</details>") {
            let cleanRemainder = stripClosingDetailsTag(from: remainder)
            if !cleanRemainder.isEmpty { detailsBodyLines.append(cleanRemainder) }
            flushDetails(isClosed: true)
          } else if !remainder.isEmpty {
            detailsBodyLines.append(remainder)
          }
          continue
        }

        if lowerTrimmed.contains("</details>") {
          let beforeClose = stripClosingDetailsTag(from: line)
          if !beforeClose.trimmingCharacters(in: .whitespaces).isEmpty {
            detailsBodyLines.append(beforeClose)
          }
          flushDetails(isClosed: true)
          continue
        }

        detailsBodyLines.append(line)
        continue
      }

      if let delimiter = activeMathDelimiter {
        let closing = delimiter == "$$" ? "$$" : "\\]"
        if trimmed == closing {
          activeMathDelimiter = nil
          flushMath()
        } else if trimmed.hasSuffix(closing),
          let range = line.range(of: closing, options: .backwards)
        {
          let before = String(line[..<range.lowerBound])
          if !before.trimmingCharacters(in: .whitespaces).isEmpty {
            mathLines.append(before)
          }
          activeMathDelimiter = nil
          flushMath()
        } else {
          mathLines.append(line)
        }
        continue
      }

      // Track fenced code blocks so math / `<details>` inside code fences are never split out.
      if let fenceChar = inFenceChar {
        markdownLines.append(line)
        if isClosingFence(trimmed, char: fenceChar, minLength: inFenceLength) {
          inFenceChar = nil
          inFenceLength = 0
        }
        continue
      } else if let (fenceChar, length) = openingFence(trimmed) {
        inFenceChar = fenceChar
        inFenceLength = length
        markdownLines.append(line)
        continue
      }

      // `<details>` opener
      if lowerTrimmed.hasPrefix("<details") && lowerTrimmed.contains(">") {
        flushMarkdown()
        inDetails = true
        detailsSummary = "Details"
        detailsBodyLines.removeAll(keepingCapacity: true)
        if let gtIdx = trimmed.firstIndex(of: ">") {
          let afterOpen = String(trimmed[trimmed.index(after: gtIdx)...])
            .trimmingCharacters(in: .whitespaces)
          if !afterOpen.isEmpty {
            let lowerAfter = afterOpen.lowercased()
            if let sStart = lowerAfter.range(of: "<summary>"),
              let sEnd = lowerAfter.range(of: "</summary>")
            {
              let oStart = lowerAfter.distance(from: lowerAfter.startIndex, to: sStart.upperBound)
              let oEnd = lowerAfter.distance(from: lowerAfter.startIndex, to: sEnd.lowerBound)
              if oEnd >= oStart {
                detailsSummary = String(
                  afterOpen[afterOpen.index(afterOpen.startIndex, offsetBy: oStart)..<afterOpen.index(afterOpen.startIndex, offsetBy: oEnd)]
                )
              }
              let restStart = lowerAfter.distance(from: lowerAfter.startIndex, to: sEnd.upperBound)
              let rest = String(afterOpen[afterOpen.index(afterOpen.startIndex, offsetBy: restStart)...])
              if rest.lowercased().contains("</details>") {
                let clean = stripClosingDetailsTag(from: rest)
                if !clean.isEmpty { detailsBodyLines.append(clean) }
                flushDetails(isClosed: true)
              } else if !rest.trimmingCharacters(in: .whitespaces).isEmpty {
                detailsBodyLines.append(rest)
              }
            } else if lowerAfter.contains("</details>") {
              let clean = stripClosingDetailsTag(from: afterOpen)
              if !clean.isEmpty { detailsBodyLines.append(clean) }
              flushDetails(isClosed: true)
            } else {
              detailsBodyLines.append(afterOpen)
            }
          }
        }
        continue
      }

      // Single-line display math: $$ ... $$
      if trimmed.hasPrefix("$$") && trimmed.hasSuffix("$$") && trimmed.count > 4 {
        let inner = String(trimmed.dropFirst(2).dropLast(2))
          .trimmingCharacters(in: .whitespacesAndNewlines)
        if !inner.isEmpty {
          flushMarkdown()
          segments.append(.displayMath(inner))
          continue
        }
      }

      // Single-line display math: \[ ... \]
      if trimmed.hasPrefix("\\[") && trimmed.hasSuffix("\\]") && trimmed.count > 4 {
        let inner = String(trimmed.dropFirst(2).dropLast(2))
          .trimmingCharacters(in: .whitespacesAndNewlines)
        if !inner.isEmpty {
          flushMarkdown()
          segments.append(.displayMath(inner))
          continue
        }
      }

      // Multi-line display math opener: $$ or \[
      if trimmed == "$$" || (trimmed.hasPrefix("$$") && !trimmed.dropFirst(2).contains("$$")) {
        flushMarkdown()
        activeMathDelimiter = "$$"
        let remainder = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        if !remainder.isEmpty {
          mathLines.append(remainder)
        }
        continue
      }

      if trimmed == "\\[" || (trimmed.hasPrefix("\\[") && !trimmed.contains("\\]")) {
        flushMarkdown()
        activeMathDelimiter = "\\["
        let remainder = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        if !remainder.isEmpty {
          mathLines.append(remainder)
        }
        continue
      }

      markdownLines.append(line)
    }

    if inDetails {
      flushDetails(isClosed: false)
    }

    if let delimiter = activeMathDelimiter {
      markdownLines.append(delimiter)
      markdownLines.append(contentsOf: mathLines)
      mathLines.removeAll()
    }

    flushMarkdown()
    return segments
  }

  private static func stripClosingDetailsTag(from text: String) -> String {
    guard let range = text.range(of: "</details>", options: .caseInsensitive) else {
      return text.trimmingCharacters(in: .whitespaces)
    }
    return String(text[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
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

  // MARK: - GFM Callout Detection

  private static func convertCalloutIfPresent(
    _ blockQuote: BlockQuote,
    footnoteIndexByID: [String: Int]
  ) -> BlockKind? {
    let children = Array(blockQuote.children)
    guard let firstParagraph = children.first as? Paragraph else { return nil }
    let (firstRuns, _) = collectInlineRuns(
      from: firstParagraph.children,
      style: [],
      linkURL: nil,
      footnoteIndexByID: footnoteIndexByID
    )
    guard case .text(let firstText, let firstStyle, let firstLink) = firstRuns.first else {
      return nil
    }

    let trimmedStart = firstText.trimmingCharacters(in: .whitespaces)
    guard let (kind, remainder) = matchCalloutPrefix(trimmedStart) else {
      return nil
    }

    var bodyElements: [ProseElement] = []
    var totalChars = 0

    // Rebuild the remaining runs of the first paragraph after stripping `[!KIND]`.
    var remainingFirstRuns: [InlineRun] = []
    if !remainder.isEmpty {
      remainingFirstRuns.append(.text(remainder, style: firstStyle, linkURL: firstLink))
      totalChars += remainder.count
    }
    var droppedLeadingBreak = false
    for run in firstRuns.dropFirst() {
      if !droppedLeadingBreak && remainingFirstRuns.isEmpty {
        if case .lineBreak = run {
          droppedLeadingBreak = true
          continue
        }
        if case .text(let s, _, _) = run, s.trimmingCharacters(in: .whitespaces).isEmpty {
          droppedLeadingBreak = true
          continue
        }
      }
      remainingFirstRuns.append(run)
      totalChars += estimateRunLength(run)
    }
    if !remainingFirstRuns.isEmpty {
      bodyElements.append(.paragraph(runs: remainingFirstRuns))
    }

    for child in children.dropFirst() {
      collectProseElements(
        from: child,
        indentLevel: 0,
        footnoteIndexByID: footnoteIndexByID,
        into: &bodyElements,
        charCount: &totalChars
      )
    }

    return .callout(
      kind: kind,
      body: ProsePayload(elements: bodyElements, plainTextLength: totalChars)
    )
  }

  private static func matchCalloutPrefix(_ text: String) -> (CalloutKind, String)? {
    let upper = text.uppercased()
    for kind in CalloutKind.allCases {
      let tag = "[!\(kind.rawValue.uppercased())]"
      if upper.hasPrefix(tag) {
        let rest = String(text.dropFirst(tag.count))
          .trimmingCharacters(in: .whitespacesAndNewlines)
        return (kind, rest)
      }
    }
    return nil
  }

  private static func estimateRunLength(_ run: InlineRun) -> Int {
    switch run {
    case .text(let s, _, _): s.count
    case .inlineCode(let c, _): c.count
    case .inlineMath(let l): l.count
    case .footnoteRef: 2
    case .inlineCitation: 3
    case .lineBreak: 1
    }
  }

  // MARK: - Block AST Conversion

  private static func collectProseElements(
    from node: any Markup,
    indentLevel: Int,
    footnoteIndexByID: [String: Int],
    into elements: inout [ProseElement],
    charCount: inout Int
  ) {
    switch node {
    case let heading as Heading:
      let (runs, count) = collectInlineRuns(
        from: heading.children,
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
      if !runs.isEmpty {
        elements.append(.heading(level: heading.level, runs: runs))
        charCount += count
      }

    case let paragraph as Paragraph:
      let (runs, count) = collectInlineRuns(
        from: paragraph.children,
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
      if !runs.isEmpty {
        elements.append(.paragraph(runs: runs))
        charCount += count
      }

    case let unorderedList as UnorderedList:
      for child in unorderedList.children {
        guard let item = child as? ListItem else { continue }
        let marker: String
        switch item.checkbox {
        case .checked: marker = "☑"
        case .unchecked: marker = "☐"
        case nil:
          switch indentLevel {
          case 0: marker = "•"
          case 1: marker = "◦"
          default: marker = "▪"
          }
        }
        collectListItem(
          item,
          marker: marker,
          indentLevel: indentLevel,
          footnoteIndexByID: footnoteIndexByID,
          into: &elements,
          charCount: &charCount
        )
      }

    case let orderedList as OrderedList:
      var number = Int(orderedList.startIndex)
      for child in orderedList.children {
        guard let item = child as? ListItem else { continue }
        let marker = "\(number)."
        number += 1
        collectListItem(
          item,
          marker: marker,
          indentLevel: indentLevel,
          footnoteIndexByID: footnoteIndexByID,
          into: &elements,
          charCount: &charCount
        )
      }

    case let blockQuote as BlockQuote:
      var quoteRuns: [InlineRun] = []
      var quoteChars = 0
      for (idx, child) in blockQuote.children.enumerated() {
        if idx > 0 && !quoteRuns.isEmpty {
          quoteRuns.append(.lineBreak)
        }
        let (childRuns, c) = extractFlatInlineRuns(from: child, footnoteIndexByID: footnoteIndexByID)
        quoteRuns.append(contentsOf: childRuns)
        quoteChars += c
      }
      if !quoteRuns.isEmpty {
        elements.append(.blockquote(runs: quoteRuns))
        charCount += quoteChars
      }

    case is ThematicBreak:
      elements.append(.thematicBreak)
      charCount += 8

    case let htmlBlock as HTMLBlock:
      let text = htmlBlock.rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
      if !text.isEmpty {
        elements.append(.paragraph(runs: [.text(text, style: [], linkURL: nil)]))
        charCount += text.count
      }

    default:
      let (runs, count) = extractFlatInlineRuns(from: node, footnoteIndexByID: footnoteIndexByID)
      if !runs.isEmpty {
        elements.append(.paragraph(runs: runs))
        charCount += count
      }
    }
  }

  private static func collectListItem(
    _ item: ListItem,
    marker: String,
    indentLevel: Int,
    footnoteIndexByID: [String: Int],
    into elements: inout [ProseElement],
    charCount: inout Int
  ) {
    var firstBlock = true
    for child in item.children {
      if child is UnorderedList || child is OrderedList {
        collectProseElements(
          from: child,
          indentLevel: indentLevel + 1,
          footnoteIndexByID: footnoteIndexByID,
          into: &elements,
          charCount: &charCount
        )
      } else {
        let (runs, count) = extractFlatInlineRuns(from: child, footnoteIndexByID: footnoteIndexByID)
        if !runs.isEmpty {
          elements.append(
            .listItem(
              marker: firstBlock ? marker : "",
              indentLevel: indentLevel,
              runs: runs
            )
          )
          charCount += count
          firstBlock = false
        }
      }
    }
  }

  private static func extractFlatInlineRuns(
    from node: any Markup,
    footnoteIndexByID: [String: Int]
  ) -> ([InlineRun], Int) {
    if let paragraph = node as? Paragraph {
      return collectInlineRuns(
        from: paragraph.children,
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
    }
    if let heading = node as? Heading {
      return collectInlineRuns(
        from: heading.children,
        style: [.bold],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
    }
    if let codeBlock = node as? CodeBlock {
      let trimmed = trimTrailingSingleNewline(codeBlock.code)
      return ([.inlineCode(trimmed, linkURL: nil)], trimmed.count)
    }
    var runs: [InlineRun] = []
    var total = 0
    for child in node.children {
      let (childRuns, count) = collectInlineRuns(
        from: [child],
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
      runs.append(contentsOf: childRuns)
      total += count
    }
    return (runs, total)
  }

  // MARK: - Table Conversion

  private static func convertTable(
    _ table: Table,
    footnoteIndexByID: [String: Int]
  ) -> TablePayload {
    let alignments: [TableColumnAlignment] = table.columnAlignments.map { alignment in
      switch alignment {
      case .center: .center
      case .right: .right
      case .left, nil: .left
      }
    }
    let headers: [[InlineRun]] = table.head.cells.map { cell in
      collectInlineRuns(
        from: cell.children,
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      ).0
    }
    let rows: [[[InlineRun]]] = table.body.rows.map { row in
      row.cells.map { cell in
        collectInlineRuns(
          from: cell.children,
          style: [],
          linkURL: nil,
          footnoteIndexByID: footnoteIndexByID
        ).0
      }
    }
    return TablePayload(alignments: alignments, headers: headers, rows: rows)
  }

  // MARK: - Inline AST + Inline Math & Footnote Reference Extraction

  private static func collectInlineRuns<S: Sequence>(
    from nodes: S,
    style: InlineTextStyle,
    linkURL: String?,
    footnoteIndexByID: [String: Int]
  ) -> ([InlineRun], Int) where S.Element == any Markup {
    var runs: [InlineRun] = []
    var totalChars = 0

    for node in nodes {
      switch node {
      case let text as Text:
        let splitRuns = splitInlineExtensions(
          in: text.string,
          style: style,
          linkURL: linkURL,
          footnoteIndexByID: footnoteIndexByID
        )
        runs.append(contentsOf: splitRuns)
        totalChars += text.string.count

      case let strong as Strong:
        let (childRuns, count) = collectInlineRuns(
          from: strong.children,
          style: style.union(.bold),
          linkURL: linkURL,
          footnoteIndexByID: footnoteIndexByID
        )
        runs.append(contentsOf: childRuns)
        totalChars += count

      case let emphasis as Emphasis:
        let (childRuns, count) = collectInlineRuns(
          from: emphasis.children,
          style: style.union(.italic),
          linkURL: linkURL,
          footnoteIndexByID: footnoteIndexByID
        )
        runs.append(contentsOf: childRuns)
        totalChars += count

      case let strike as Strikethrough:
        let (childRuns, count) = collectInlineRuns(
          from: strike.children,
          style: style.union(.strikethrough),
          linkURL: linkURL,
          footnoteIndexByID: footnoteIndexByID
        )
        runs.append(contentsOf: childRuns)
        totalChars += count

      case let code as InlineCode:
        runs.append(.inlineCode(code.code, linkURL: linkURL))
        totalChars += code.code.count

      case let link as Link:
        let target = link.destination ?? linkURL
        let rawLabel = link.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        let plainLabel = (rawLabel.hasPrefix("[") && rawLabel.hasSuffix("]") && rawLabel.count > 2)
          ? String(rawLabel.dropFirst().dropLast())
          : rawLabel
        if let dest = target, !dest.isEmpty,
          let citationNumber = Int(plainLabel),
          citationNumber > 0 && citationNumber <= 999
        {
          runs.append(.inlineCitation(index: citationNumber, url: dest))
          totalChars += plainLabel.count + 2
        } else {
          let (childRuns, count) = collectInlineRuns(
            from: link.children,
            style: style,
            linkURL: target,
            footnoteIndexByID: footnoteIndexByID
          )
          runs.append(contentsOf: childRuns)
          totalChars += count
        }

      case let image as Image:
        let alt = image.title ?? image.source ?? "Image"
        runs.append(.text("[\(alt)]", style: style, linkURL: image.source ?? linkURL))
        totalChars += alt.count + 2

      case is SoftBreak:
        runs.append(.text(" ", style: style, linkURL: linkURL))
        totalChars += 1

      case is LineBreak:
        runs.append(.lineBreak)
        totalChars += 1

      case let inlineHTML as InlineHTML:
        let raw = inlineHTML.rawHTML
        if raw.lowercased() == "<br>" || raw.lowercased() == "<br/>" || raw.lowercased() == "<br />" {
          runs.append(.lineBreak)
        } else {
          runs.append(.text(raw, style: style, linkURL: linkURL))
        }
        totalChars += raw.count

      default:
        let (childRuns, count) = collectInlineRuns(
          from: node.children,
          style: style,
          linkURL: linkURL,
          footnoteIndexByID: footnoteIndexByID
        )
        runs.append(contentsOf: childRuns)
        totalChars += count
      }
    }

    return (runs, totalChars)
  }

  /// Splits `$...$`, `\(...\)`, and `[^id]` footnote refs out of a plain text node while
  /// preserving escaped `\$` and ordinary currency amounts like `$100`.
  private static func splitInlineExtensions(
    in text: String,
    style: InlineTextStyle,
    linkURL: String?,
    footnoteIndexByID: [String: Int]
  ) -> [InlineRun] {
    let hasMath = text.contains("$") || text.contains("\\(")
    let hasFootnotes = !footnoteIndexByID.isEmpty && text.contains("[^")
    guard hasMath || hasFootnotes else {
      return text.isEmpty ? [] : [.text(text, style: style, linkURL: linkURL)]
    }

    var runs: [InlineRun] = []
    var buffer = ""
    let chars = Array(text)
    let count = chars.count
    var i = 0

    func flushText() {
      if !buffer.isEmpty {
        runs.append(.text(buffer, style: style, linkURL: linkURL))
        buffer.removeAll(keepingCapacity: true)
      }
    }

    while i < count {
      // Escaped dollar: \$ -> literal $
      if chars[i] == "\\", i + 1 < count, chars[i + 1] == "$" {
        buffer.append("$")
        i += 2
        continue
      }

      // Footnote reference: [^id]
      if hasFootnotes, chars[i] == "[", i + 2 < count, chars[i + 1] == "^" {
        if let closeBracket = findClosingFootnoteRef(chars: chars, from: i + 2) {
          let id = String(chars[(i + 2)..<closeBracket])
          if let displayIndex = footnoteIndexByID[id] {
            flushText()
            runs.append(.footnoteRef(identifier: id, displayIndex: displayIndex))
            i = closeBracket + 1
            continue
          }
        }
      }

      // \( ... \) inline math
      if chars[i] == "\\", i + 1 < count, chars[i + 1] == "(" {
        if let closeIdx = findClosingParenMath(chars: chars, from: i + 2) {
          let latex = String(chars[(i + 2)..<closeIdx]).trimmingCharacters(in: .whitespaces)
          if !latex.isEmpty {
            flushText()
            runs.append(.inlineMath(latex: latex))
            i = closeIdx + 2
            continue
          }
        }
      }

      // $ ... $ inline math
      if chars[i] == "$",
        (i + 1 < count && chars[i + 1] != "$" && !chars[i + 1].isWhitespace),
        (i == 0 || chars[i - 1] != "$")
      {
        if let closeIdx = findClosingDollarMath(chars: chars, from: i + 1) {
          let latex = String(chars[(i + 1)..<closeIdx])
          if !latex.isEmpty, !looksLikeCurrencyPair(latex) {
            flushText()
            runs.append(.inlineMath(latex: latex))
            i = closeIdx + 1
            continue
          }
        }
      }

      buffer.append(chars[i])
      i += 1
    }

    flushText()
    return runs
  }

  private static func findClosingFootnoteRef(chars: [Character], from start: Int) -> Int? {
    var j = start
    while j < chars.count {
      if chars[j] == "]" {
        return j > start ? j : nil
      }
      if chars[j].isWhitespace || chars[j] == "[" {
        return nil
      }
      j += 1
    }
    return nil
  }

  private static func findClosingParenMath(chars: [Character], from start: Int) -> Int? {
    var j = start
    while j + 1 < chars.count {
      if chars[j] == "\\", chars[j + 1] == ")" {
        return j
      }
      j += 1
    }
    return nil
  }

  private static func findClosingDollarMath(chars: [Character], from start: Int) -> Int? {
    var j = start
    while j < chars.count {
      if chars[j] == "\\", j + 1 < chars.count {
        j += 2
        continue
      }
      if chars[j] == "$" {
        if j > start, !chars[j - 1].isWhitespace {
          let followedByDigit = (j + 1 < chars.count) && chars[j + 1].isNumber
          if !followedByDigit {
            return j
          }
        }
        return nil
      }
      j += 1
    }
    return nil
  }

  private static func looksLikeCurrencyPair(_ content: String) -> Bool {
    guard let first = content.first, first.isNumber else { return false }
    return content.contains(" ") && !content.contains("\\") && !content.contains("=")
      && !content.contains("^") && !content.contains("_")
  }

  private static func trimTrailingSingleNewline(_ code: String) -> String {
    if code.hasSuffix("\n") {
      return String(code.dropLast())
    }
    return code
  }

  // MARK: - Inline Image & HTML `<img>` Extraction

  private enum ParagraphImageSplit {
    case prose(runs: [InlineRun], charCount: Int)
    case image(InlineImagePayload)
  }

  private static func paragraphContainsVisualImage(_ paragraph: Paragraph) -> Bool {
    for child in paragraph.children {
      if let img = child as? Image, let src = img.source, !src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return true
      }
      if let link = child as? Link,
        let img = singleWrappedImage(in: link),
        let src = img.source,
        !src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        return true
      }
      if let inlineHTML = child as? InlineHTML,
        let imgs = extractHTMLImages(from: inlineHTML.rawHTML),
        !imgs.isEmpty
      {
        return true
      }
    }
    return false
  }

  private static func singleWrappedImage(in link: Link) -> Image? {
    let children = Array(link.children)
    guard children.count == 1, let img = children.first as? Image else { return nil }
    return img
  }

  private static func splitParagraphAroundImages(
    _ paragraph: Paragraph,
    footnoteIndexByID: [String: Int]
  ) -> [ParagraphImageSplit] {
    var parts: [ParagraphImageSplit] = []
    var pendingNodes: [any Markup] = []

    func flushPendingText() {
      guard !pendingNodes.isEmpty else { return }
      let (runs, count) = collectInlineRuns(
        from: pendingNodes,
        style: [],
        linkURL: nil,
        footnoteIndexByID: footnoteIndexByID
      )
      pendingNodes.removeAll(keepingCapacity: true)
      let hasNonWhitespace = runs.contains { run in
        switch run {
        case .text(let s, _, _): !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .lineBreak: false
        default: true
        }
      }
      if hasNonWhitespace {
        parts.append(.prose(runs: runs, charCount: count))
      }
    }

    for child in paragraph.children {
      if let img = child as? Image,
        let src = img.source?.trimmingCharacters(in: .whitespacesAndNewlines),
        !src.isEmpty
      {
        flushPendingText()
        let alt = img.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedAlt = !alt.isEmpty ? alt : img.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        parts.append(.image(InlineImagePayload(urlString: src, altText: resolvedAlt?.isEmpty == false ? resolvedAlt : nil)))
      } else if let link = child as? Link,
        let img = singleWrappedImage(in: link),
        let src = img.source?.trimmingCharacters(in: .whitespacesAndNewlines),
        !src.isEmpty
      {
        flushPendingText()
        let alt = img.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedAlt = !alt.isEmpty ? alt : img.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        parts.append(.image(InlineImagePayload(urlString: src, altText: resolvedAlt?.isEmpty == false ? resolvedAlt : nil)))
      } else if let inlineHTML = child as? InlineHTML,
        let imgs = extractHTMLImages(from: inlineHTML.rawHTML),
        !imgs.isEmpty
      {
        flushPendingText()
        for img in imgs {
          parts.append(.image(img))
        }
      } else {
        pendingNodes.append(child)
      }
    }

    flushPendingText()
    return parts
  }

  private static func extractHTMLImages(from rawHTML: String) -> [InlineImagePayload]? {
    let lower = rawHTML.lowercased()
    guard lower.contains("<img") else { return nil }
    var images: [InlineImagePayload] = []
    var searchStart = lower.startIndex

    while let tagStart = lower.range(of: "<img", range: searchStart..<lower.endIndex)?.lowerBound,
      let tagEnd = lower[tagStart...].firstIndex(of: ">")
    {
      let startOffset = lower.distance(from: lower.startIndex, to: tagStart)
      let endOffset = lower.distance(from: lower.startIndex, to: tagEnd)
      let origStart = rawHTML.index(rawHTML.startIndex, offsetBy: startOffset)
      let origEnd = rawHTML.index(rawHTML.startIndex, offsetBy: endOffset)
      let tag = String(rawHTML[origStart...origEnd])
      if let src = extractHTMLAttribute("src", from: tag), !src.isEmpty {
        let alt = extractHTMLAttribute("alt", from: tag)
        images.append(InlineImagePayload(urlString: src, altText: alt?.isEmpty == false ? alt : nil))
      }
      searchStart = lower.index(after: tagEnd)
    }

    return images.isEmpty ? nil : images
  }

  private static func extractHTMLAttribute(_ name: String, from tag: String) -> String? {
    let lower = tag.lowercased()
    let target = "\(name)="
    guard let range = lower.range(of: target) else { return nil }
    let offset = lower.distance(from: lower.startIndex, to: range.upperBound)
    var idx = tag.index(tag.startIndex, offsetBy: offset)
    while idx < tag.endIndex && tag[idx].isWhitespace {
      idx = tag.index(after: idx)
    }
    guard idx < tag.endIndex else { return nil }
    let quote = tag[idx]
    let rawValue: String
    if quote == "\"" || quote == "'" {
      let valueStart = tag.index(after: idx)
      guard let valueEnd = tag[valueStart...].firstIndex(of: quote) else { return nil }
      rawValue = String(tag[valueStart..<valueEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
    } else {
      let valueEnd = tag[idx...].firstIndex(where: { $0.isWhitespace || $0 == ">" || $0 == "/" }) ?? tag.endIndex
      rawValue = String(tag[idx..<valueEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return rawValue
      .replacingOccurrences(of: "&amp;", with: "&")
      .replacingOccurrences(of: "&quot;", with: "\"")
      .replacingOccurrences(of: "&#39;", with: "'")
      .replacingOccurrences(of: "&apos;", with: "'")
  }
}
