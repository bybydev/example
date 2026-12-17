import BYOKchatProviderCore
import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import BYOKchat

@Suite("Answer content parsing")
struct AnswerContentParserTests {
  @Test("Separates Markdown, code, Mermaid, and display math in order")
  func parsesMixedAnswer() {
    let text = """
    Intro with **Markdown**.

    ```swift
    let value = 42
    ```

    $$
    E = mc^2
    $$

    ```mermaid
    flowchart LR
      A --> B
    ```

    Done.
    """

    #expect(
      AnswerContentParser.parse(text) == [
        .markdown("Intro with **Markdown**."),
        .code(language: "swift", content: "let value = 42"),
        .math("E = mc^2"),
        .code(language: "mermaid", content: "flowchart LR\n  A --> B"),
        .markdown("Done."),
      ]
    )
  }

  @Test("Supports tilde fences and one-line display math")
  func parsesAlternateDelimiters() {
    let text = """
    ~~~python
    print("hello")
    ~~~
    $$x^2 + y^2 = z^2$$
    """

    #expect(
      AnswerContentParser.parse(text) == [
        .code(language: "python", content: "print(\"hello\")"),
        .math("x^2 + y^2 = z^2"),
      ]
    )
  }

  @Test("Extracts and deduplicates sources outside code blocks")
  func extractsSources() {
    let text = """
    Read [Swift](https://swift.org/documentation/) and https://example.com/page.

    ```text
    https://secret.example/internal
    ```

    Duplicate: https://example.com/page#section
    """

    let blocks = AnswerContentParser.parse(text)
    let sources = AnswerContentParser.sources(in: blocks)

    #expect(sources.count == 2)
    #expect(sources[0].displayTitle == "Swift")
    #expect(sources[0].url.absoluteString == "https://swift.org/documentation/")
    #expect(sources[1].url.absoluteString == "https://example.com/page")
  }

  @Test("Detects inline math without treating escaped dollars as equations")
  func detectsInlineMath() {
    #expect(AnswerContentParser.containsInlineMath("Euler: $e^{i\\pi}+1=0$"))
    #expect(AnswerContentParser.containsInlineMath("Use \\(x + y\\) here"))
    #expect(!AnswerContentParser.containsInlineMath("Price: \\$9.99"))
  }

  @Test("Recognizes Mermaid language aliases")
  func recognizesMermaid() {
    #expect(AnswerContentParser.isMermaidLanguage("mermaid"))
    #expect(AnswerContentParser.isMermaidLanguage("MMD"))
    #expect(AnswerContentParser.isMermaidLanguage("mermaid-js"))
    #expect(AnswerContentParser.isMermaidLanguage("mermaidjs"))
    #expect(AnswerContentParser.isMermaidLanguage("mermaid{theme=dark}"))
    #expect(AnswerContentParser.isMermaidLanguage("mermaid,title=Flow"))
    #expect(!AnswerContentParser.isMermaidLanguage("swift"))
    #expect(!AnswerContentParser.isMermaidLanguage("markdown"))
  }

  @Test("Classifies Mermaid diagrams, strips YAML frontmatter, flags unsupported types, and sizes proportionally")
  func mermaidDiagramSupportHelpers() {
    let frontmatterFlow = """
    ---
    title: "Request Pipeline"
    ---
    %% comment before header
    flowchart LR
      A --> B
    """
    let flowAnalysis = MermaidDiagramSupport.analyze(frontmatterFlow)
    #expect(!flowAnalysis.isEmpty)
    #expect(flowAnalysis.title == "Request Pipeline")
    #expect(flowAnalysis.kindLabel == "FLOWCHART")
    #expect(flowAnalysis.headerLabel == "FLOWCHART · Request Pipeline")
    #expect(flowAnalysis.unsupportedKindName == nil)
    #expect(!flowAnalysis.renderSource.contains("---"))
    #expect(flowAnalysis.renderSource.contains("flowchart LR"))

    let seqAnalysis = MermaidDiagramSupport.analyze("%%{init: {'theme': 'dark'}}%%\nsequenceDiagram\n  Alice->>Bob: Hi")
    #expect(seqAnalysis.kindLabel == "SEQUENCE")
    #expect(seqAnalysis.unsupportedKindName == nil)

    let ganttAnalysis = MermaidDiagramSupport.analyze("gantt\n  title Roadmap\n  section A\n  Task :a1, 2026-01-01, 5d")
    #expect(ganttAnalysis.kindLabel == "GANTT")
    #expect(ganttAnalysis.unsupportedKindName == "Gantt charts")

    let pieAnalysis = MermaidDiagramSupport.analyze("pie title Pets\n  \"Dogs\" : 60\n  \"Cats\" : 40")
    #expect(pieAnalysis.kindLabel == "PIE CHART")
    #expect(pieAnalysis.unsupportedKindName == "Pie charts")

    let emptyAnalysis = MermaidDiagramSupport.analyze("   \n\t  ")
    #expect(emptyAnalysis.isEmpty)

    // Wide horizontal diagram scales height down proportionally instead of leaving huge vertical dead space.
    let wideHeight = MermaidDiagramSupport.inlineHeight(
      for: CGRect(x: 0, y: 0, width: 1200, height: 280),
      availableWidth: 340
    )
    #expect(wideHeight == MermaidDiagramSupport.minInlineHeight)

    // Medium diagram fits naturally without clipping.
    let mediumHeight = MermaidDiagramSupport.inlineHeight(
      for: CGRect(x: 0, y: 0, width: 320, height: 260),
      availableWidth: 340
    )
    #expect(mediumHeight == 280)

    // Tall diagram caps at maxInlineHeight.
    let tallHeight = MermaidDiagramSupport.inlineHeight(
      for: CGRect(x: 0, y: 0, width: 300, height: 900),
      availableWidth: 340
    )
    #expect(tallHeight == MermaidDiagramSupport.maxInlineHeight)

    // Zero bounds falls back to defaultInlineHeight.
    #expect(
      MermaidDiagramSupport.inlineHeight(for: .zero, availableWidth: 340)
        == MermaidDiagramSupport.defaultInlineHeight
    )

    // Render scale stays sharp for normal graphs and clamps safely for huge graphs.
    #expect(MermaidDiagramSupport.renderScale(for: CGSize(width: 600, height: 400), desiredScale: 3.0) == 3.0)
    let hugeScale = MermaidDiagramSupport.renderScale(
      for: CGSize(width: 3200, height: 1200),
      desiredScale: 3.0,
      maxPixelDimension: 4096
    )
    #expect(hugeScale < 1.3)
    #expect(hugeScale >= 1.0)
  }

  @Test("Supports nested longer code fences and reports unclosed streaming fences")
  func parsesNestedAndUnclosedFences() {
    let nested = """
    ````markdown
    ```swift
    let x = 1
    ```
    ````
    """
    let nestedBlocks = AnswerContentParser.parseDetailed(nested)
    #expect(nestedBlocks.count == 1)
    #expect(nestedBlocks[0].isClosed)
    #expect(
      nestedBlocks[0].block == .code(
        language: "markdown",
        content: "```swift\nlet x = 1\n```"
      )
    )

    let streamingMermaid = """
    ```mermaid
    flowchart LR
      A -->
    """
    let streamingBlocks = AnswerContentParser.parseDetailed(streamingMermaid)
    #expect(streamingBlocks.count == 1)
    #expect(!streamingBlocks[0].isClosed)
    #expect(
      streamingBlocks[0].block == .code(
        language: "mermaid",
        content: "flowchart LR\n  A -->"
      )
    )
  }

  @Test("Does not mistake currency ranges for inline math and splits math paragraphs cleanly")
  func inlineMathAndParagraphSplitting() {
    #expect(!AnswerContentParser.containsInlineMath("Tickets cost $10-$20 each."))
    #expect(!AnswerContentParser.containsInlineMath("Compare $5/$10 tiers."))
    #expect(!AnswerContentParser.containsInlineMath("Between $5 and $10."))
    #expect(AnswerContentParser.containsInlineMath("Value $x$ is positive."))

    let mixed = """
    # Physics

    Einstein showed $E = mc^2$ in 1905.

    - See **notes** at [docs](https://example.com) and $a + b$
    """
    let segments = AnswerContentParser.splitMarkdownForInlineMath(mixed)
    #expect(segments.count == 3)
    #expect(segments[0] == MarkdownMathSegment(text: "# Physics", useLaTeX: false))
    #expect(
      segments[1] == MarkdownMathSegment(
        text: "Einstein showed $E = mc^2$ in 1905.",
        useLaTeX: true
      )
    )
    #expect(
      segments[2] == MarkdownMathSegment(
        text: "- See **notes** at [docs](https://example.com) and $a + b$",
        useLaTeX: false
      )
    )

    // Bold labels, multiple \(...\) on one line, and padded `$ E = mc^2 $` route to LaTeX cleanly.
    #expect(AnswerContentParser.containsInlineMath("Einstein showed $ E = mc^2 $ here."))
    let boldAndParens = "**Step 1:** Use \\(x + 1\\) and **Step 2:** use \\(y - 1\\)."
    #expect(
      AnswerContentParser.splitMarkdownForInlineMath(boldAndParens)
        == [MarkdownMathSegment(text: boldAndParens, useLaTeX: true)]
    )

    // Code spans with `$`/`\(` stay ignored as math while real equations in the same paragraph still render with LaTeX.
    #expect(!AnswerContentParser.containsInlineMath("Use `$PATH` or `$HOME` in shell."))
    let derivativeSentence =
      #"The **derivative definition** using `\( ... \)` delimiters is \(f'(x) = \lim_{h \to 0} \frac{f(x+h) - f(x)}{h}\), while *Euler's identity* links five fundamental constants in $e^{i\pi} + 1 = 0$ (see [Wikipedia](https://en.wikipedia.org/wiki/Euler%27s_identity))."#
    #expect(
      AnswerContentParser.splitMarkdownForInlineMath(derivativeSentence)
        == [MarkdownMathSegment(text: derivativeSentence, useLaTeX: true)]
    )
    #expect(AnswerContentParser.isLikelyBalancedInlineMath(#"Line break \(x\\\)"#))
  }

  @Test("Parses same-line multi-line display math, trailing punctuation, standalone environments, and normalizes MathAnswerView input")
  func parsesFlexibleDisplayMathAndNormalizesForMathJax() {
    let text = #"""
    $$\begin{aligned}
    a &= b \\
    c &= d
    \end{aligned}$$

    $$E = mc^2$$.

    \[ x + y
    = z \],

    \begin{align}
    u &= 1 \\
    v &= 2
    \end{align}
    """#

    let blocks = AnswerContentParser.parseDetailed(text)
    #expect(blocks.count == 4)
    #expect(blocks.allSatisfy(\.isClosed))
    #expect(blocks[0].block == .math("\\begin{aligned}\na &= b \\\\\nc &= d\n\\end{aligned}"))
    #expect(blocks[1].block == .math("E = mc^2"))
    #expect(blocks[2].block == .math("x + y\n= z"))
    #expect(blocks[3].block == .math("\\begin{align}\nu &= 1 \\\\\nv &= 2\n\\end{align}"))

    // Inner environments stay wrapped in $$...$$ with newlines collapsed; top-level environments are not double-wrapped.
    let alignedRendered = MathAnswerView.renderedDisplayInput(
      for: "\\begin{aligned}\na &= 1 \\\\\nb &= 2\n\\end{aligned}"
    )
    #expect(alignedRendered == "$$\\begin{aligned} a &= 1 \\\\ b &= 2 \\end{aligned}$$")

    let alignRendered = MathAnswerView.renderedDisplayInput(
      for: "\\begin{align}\na &= 1 \\\\\nb &= 2\n\\end{align}"
    )
    #expect(alignRendered == "\\begin{align} a &= 1 \\\\ b &= 2 \\end{align}")

    let withComment = MathAnswerView.renderedDisplayInput(for: "x = 1 % note\ny = 2")
    #expect(withComment == "$$x = 1 % note\ny = 2$$")
  }

  @Test("Preserves balanced parentheses in URLs and rejects hostless browser URLs")
  func sourcesAndURLValidation() {
    let text = "Read [Swift](https://en.wikipedia.org/wiki/Swift_(programming_language)) and [broken](https://)."
    let sources = AnswerContentParser.sources(in: AnswerContentParser.parse(text))
    #expect(sources.count == 1)
    #expect(
      sources[0].url.absoluteString == "https://en.wikipedia.org/wiki/Swift_(programming_language)"
    )
    if let hostless = URL(string: "https://") {
      #expect(!AnswerContentParser.isValidBrowsableURL(hostless))
    }
    if let javascript = URL(string: "javascript:alert(1)") {
      #expect(!AnswerContentParser.isValidBrowsableURL(javascript))
    }
    if let valid = URL(string: "https://example.com") {
      #expect(AnswerContentParser.isValidBrowsableURL(valid))
    }
  }

  @Test("Response image scanner skips fenced code blocks and deduplicates PNG data URIs safely")
  func responseImageScannerEdgeCases() {
    let pngPrefix = Data(repeating: 0xAA, count: 48)
    let firstPayload = (pngPrefix + Data([0x01, 0x02])).base64EncodedString()
    let secondPayload = (pngPrefix + Data([0x03, 0x04])).base64EncodedString()
    let markdown = """
    ```markdown
    ![Ignored](https://example.com/in-code-block.png)
    ```

    ![First](data:image/png;base64,\(firstPayload))
    ![Second](data:image/png;base64,\(secondPayload))
    """
    let candidates = ResponseImageScanner.imageCandidates(in: markdown)
    #expect(candidates.count == 2)
    #expect(candidates[0].id != candidates[1].id)
    #expect(candidates[0].label == "First")
    #expect(candidates[1].label == "Second")
  }

  @Test("Code block preview truncates long single-line blobs with clear labels")
  func codeBlockPreviewSupport() {
    let singleLongLine = String(repeating: "a", count: 2_500)
    let collapsed = HighlightedCodeBlockSupport.preview(for: singleLongLine, isExpanded: false)
    #expect(collapsed.isLong)
    #expect(collapsed.displayedContent.count < singleLongLine.count)
    #expect(collapsed.toggleLabel == "Show full code")

    let multiLine = (1...20).map { "line \($0)" }.joined(separator: "\n")
    let collapsedLines = HighlightedCodeBlockSupport.preview(for: multiLine, isExpanded: false)
    #expect(collapsedLines.isLong)
    #expect(collapsedLines.toggleLabel == "Show all 20 lines")

    let expanded = HighlightedCodeBlockSupport.preview(for: multiLine, isExpanded: true)
    #expect(expanded.displayedContent == multiLine)
    #expect(expanded.toggleLabel == "Collapse code")
  }

  @Test("ChatViewSupport validates markdown filenames, renames, and message edits")
  func chatViewSupportHelpers() {
    #expect(ChatViewSupport.markdownFilename(for: "🚀🔥???") == "BYOKchat-conversation")
    #expect(ChatViewSupport.markdownFilename(for: "  Hello,   World!  ") == "Hello-World")
    #expect(ChatViewSupport.markdownFilename(for: nil) == "BYOKchat-conversation")

    #expect(!ChatViewSupport.canSaveRename(draft: "   ", currentTitle: "Chat"))
    #expect(!ChatViewSupport.canSaveRename(draft: " Chat ", currentTitle: "Chat"))
    #expect(ChatViewSupport.canSaveRename(draft: "New Title", currentTitle: "Chat"))

    #expect(!ChatViewSupport.canSaveEditedMessage(draft: "   ", original: "Hello"))
    #expect(!ChatViewSupport.canSaveEditedMessage(draft: " Hello \n", original: "Hello"))
    #expect(ChatViewSupport.canSaveEditedMessage(draft: "Hello!", original: "Hello"))
  }

  @Test("Parses GFM tables with alignments, escaped pipes, code pipes, <br>, and ragged rows")
  func parsesRichGFMTables() {
    let text = """
    Summary:
    | # | Expression | Notes |
    | ---: | :---: | :--- |
    | 1 | `a | b` | Bitwise OR<br>Inline `<br>` stays literal |
    | 2 | `foo \\| bar` | Escaped \\| pipe | Extra ignored |
    | 3 | |
    """

    let blocks = AnswerContentParser.parse(text)
    #expect(blocks.count == 2)
    #expect(blocks[0] == .markdown("Summary:"))

    guard case .table(let table) = blocks[1] else {
      Issue.record("Expected second block to be a parsed table")
      return
    }
    #expect(table.headers == ["#", "Expression", "Notes"])
    #expect(table.alignments == [.trailing, .center, .leading])
    #expect(table.rows.count == 3)
    #expect(table.rows[0] == ["1", "`a | b`", "Bitwise OR\nInline `<br>` stays literal"])
    #expect(table.rows[1] == ["2", "`foo | bar`", "Escaped | pipe"])
    #expect(table.rows[2] == ["3", "", ""])
    #expect(
      table.tsvText
        == "#\tExpression\tNotes\n1\ta | b\tBitwise OR Inline <br> stays literal\n2\tfoo | bar\tEscaped | pipe\n3\t\t"
    )
  }

  @Test("Parses pipeless tables, multiple tables with distinct alignments, and header-only tables")
  func parsesPipelessAndMultipleTables() {
    let text = """
    Formula | Meaning
    --- | ---:
    $E = mc^2$ | Mass-energy

    | | Col A | Col B |
    | --- | :---: | :---: |
    | Row 1 | X | Y |

    | Only Header |
    | :---: |
    """

    let blocks = AnswerContentParser.parse(text)
    #expect(blocks.count == 3)

    guard case .table(let first) = blocks[0],
      case .table(let second) = blocks[1],
      case .table(let third) = blocks[2]
    else {
      Issue.record("Expected three separate table blocks")
      return
    }

    #expect(first.headers == ["Formula", "Meaning"])
    #expect(first.alignments == [.leading, .trailing])
    #expect(first.rows == [["$E = mc^2$", "Mass-energy"]])
    #expect(AnswerContentParser.shouldRenderCellAsInlineMath("$E = mc^2$"))
    #expect(!AnswerContentParser.shouldRenderCellAsInlineMath("**$E = mc^2$**"))

    #expect(second.headers == ["", "Col A", "Col B"])
    #expect(second.alignments == [.leading, .center, .center])
    #expect(second.rows == [["Row 1", "X", "Y"]])

    #expect(third.headers == ["Only Header"])
    #expect(third.alignments == [.center])
    #expect(third.rows.isEmpty)
  }

  @Test("Rejects malformed table delimiters and preserves links/images inside tables")
  func rejectsInvalidTablesAndExtractsTableMedia() {
    let malformed = """
    A | B
    :::---::: | ---
    1 | 2

    ```markdown
    | In Code | Ignored |
    | --- | --- |
    | 1 | 2 |
    ```

    | Resource | Preview |
    | --- | --- |
    | [Apple](https://apple.com) | ![Logo](https://example.com/logo.png) |
    """

    let blocks = AnswerContentParser.parse(malformed)
    let tables = blocks.compactMap { block -> ParsedMarkdownTable? in
      guard case .table(let table) = block else { return nil }
      return table
    }
    #expect(tables.count == 1)
    #expect(tables[0].headers == ["Resource", "Preview"])

    let sources = AnswerContentParser.sources(in: blocks)
    #expect(sources.contains { $0.url.absoluteString == "https://apple.com" })

    #expect(ResponseImageScanner.hasImageCandidates(in: malformed))
    let images = ResponseImageScanner.imageCandidates(in: malformed)
    #expect(images.count == 1)
    #expect(images[0].label == "Logo")
  }

  @Test("Computes content-aware, Dynamic-Type-scaled table column widths")
  func computesAdaptiveTableColumnWidths() {
    let compactTable = ParsedMarkdownTable(
      headers: ["#", "Feature", "Description"],
      alignments: [.trailing, .leading, .leading],
      rows: [
        ["1", "Offline", "Runs models locally with Ollama and LM Studio without cloud calls."],
        ["2", "Export", "Save full conversations to Markdown."],
      ],
      rawMarkdown: ""
    )

    let metrics = MarkdownTableLayout.compute(
      for: compactTable,
      availableWidth: 360,
      fontSize: 15,
      fillsWidth: true
    )
    #expect(metrics.columnWidths.count == 3)
    #expect(metrics.columnWidths[0] < metrics.columnWidths[2])
    #expect(metrics.columnWidths[2] > 170)

    let wideTable = ParsedMarkdownTable(
      headers: ["Metric", "Claude", "GPT", "Gemini", "DeepSeek", "Llama"],
      alignments: Array(repeating: .leading, count: 6),
      rows: [["Context Window", "200K tokens", "1M tokens", "1M tokens", "128K tokens", "128K tokens"]],
      rawMarkdown: ""
    )
    let wideMetrics = MarkdownTableLayout.compute(
      for: wideTable,
      availableWidth: 360,
      fontSize: 15,
      fillsWidth: true
    )
    #expect(wideMetrics.overflowsViewport)
    #expect(wideMetrics.totalWidth > 360)

    let largeTypeMetrics = MarkdownTableLayout.compute(
      for: wideTable,
      availableWidth: 360,
      fontSize: 24,
      fillsWidth: true
    )
    #expect(largeTypeMetrics.totalWidth > wideMetrics.totalWidth)
  }

  @Test("User message text support preserves verbatim text, collapses long prompts, and detects links")
  func userMessageTextSupport() {
    let short = "# Not a heading\nLine 2\nPrice $10"
    let shortPreview = UserMessageTextSupport.preview(for: short, isExpanded: false)
    #expect(!shortPreview.isLong)
    #expect(shortPreview.displayedText == short)

    let manyLines = (1...16).map { "Line \($0)" }.joined(separator: "\n")
    let collapsed = UserMessageTextSupport.preview(for: manyLines, isExpanded: false)
    #expect(collapsed.isLong)
    #expect(collapsed.toggleLabel == "Show more")
    #expect(collapsed.displayedText.hasSuffix("…"))
    #expect(collapsed.displayedText.contains("Line 12"))
    #expect(!collapsed.displayedText.contains("Line 13"))

    let expanded = UserMessageTextSupport.preview(for: manyLines, isExpanded: true)
    #expect(expanded.displayedText == manyLines)
    #expect(expanded.toggleLabel == "Show less")

    let longSingleLine = String(repeating: "a", count: 1_100)
    let collapsedChars = UserMessageTextSupport.preview(for: longSingleLine, isExpanded: false)
    #expect(collapsedChars.isLong)
    #expect(collapsedChars.displayedText.count <= UserMessageTextSupport.collapsedCharacterLimit + 1)

    let linkText = "Check https://apple.com/swift and www.example.com, ignore ChatView.swift."
    let matches = UserMessageTextSupport.linkMatches(in: linkText)
    #expect(matches.count == 2)
    #expect(matches[0].url.absoluteString == "https://apple.com/swift")
    #expect(matches[1].url.host == "www.example.com")
    #expect(UserMessageTextSupport.linkMatches(in: "Just ChatView.swift v1.2").isEmpty)
  }

  @Test("iOS MCP presentation summarizes arguments, formats JSON cleanly, and caps long previews")
  func iosMCPToolCallPresentation() {
    #expect(
      MCPToolCallPresentation.argumentSummary(
        for: .object([
          "path": .string("/api/v2/streaming-guide"),
          "format": .string("markdown"),
        ])
      ) == "/api/v2/streaming-guide"
    )
    #expect(
      MCPToolCallPresentation.argumentSummary(
        for: .object([
          "a": .number(883838383),
          "b": .number(2828282),
        ])
      ) == "a: 883838383, b: 2828282"
    )
    #expect(MCPToolCallPresentation.argumentSummary(for: .object([:])) == nil)
    #expect(MCPToolCallPresentation.hasArguments(.object([:])) == false)
    #expect(MCPToolCallPresentation.hasArguments(.object(["a": .number(1)])) == true)

    let json: JSONValue = .object(["b": .number(2), "a": .number(1)])
    #expect(
      json.prettyJSONString()
        == """
        {
          "a": 1,
          "b": 2
        }
        """
    )

    let longLines = (1...20).map { "line \($0)" }.joined(separator: "\n")
    let collapsed = MCPToolCallPresentation.payloadPreview(for: longLines, isExpanded: false)
    #expect(collapsed.isTruncated == true)
    #expect(collapsed.toggleLabel == "Show all 20 lines")
    #expect(collapsed.displayedText.hasSuffix("\n…"))
  }

  @Test("iOS activity timeline interleaves rounds chronologically and preserves Round 1 reasoning")
  func iosAssistantActivityTimeline() {
    let call1 = ChatToolCall(
      id: "call_1",
      name: "fail",
      arguments: .object(["message": .string("deliberate test error")])
    )
    let call2 = ChatToolCall(
      id: "call_2",
      name: "get_fixture",
      arguments: .object(["name": .string("user")])
    )
    let round1 = ChatToolRound(
      id: "r1",
      calls: [call1, call2],
      results: [
        ChatToolResult(callID: "call_1", name: "fail", content: .string("error"), isError: true),
        ChatToolResult(callID: "call_2", name: "get_fixture", content: .string("ok"), isError: false),
      ],
      assistantText: "Running tools in parallel:",
      assistantReasoning: "Need to exercise both tools."
    )

    let summary = ChatAssistantActivityTimeline.build(
      rounds: [round1],
      finalReasoning: "Summarizing results."
    )

    #expect(summary.usesSummaryWrapper == true)
    #expect(summary.reasoningCount == 2)
    #expect(summary.toolCallCount == 2)
    #expect(summary.failedToolCallCount == 1)
    #expect(summary.hasFailures == true)
    #expect(summary.allToolCallsFailed == false)
    #expect(summary.primaryIconName == "brain")
    #expect(
      summary.steps.map(\.id) == [
        "round-r1-reasoning",
        "round-r1-call-call_1-0",
        "round-r1-call-call_2-1",
        "final-reasoning",
      ]
    )
    if case .toolCall(_, _, _, let roundNote) = summary.steps[1] {
      #expect(roundNote == "Running tools in parallel:")
    } else {
      Issue.record("Expected first tool call to carry round note")
    }
    #expect(
      ChatAssistantActivityTimeline.summaryLabel(
        for: summary,
        persistedDurationSeconds: 1
      ) == "Thought for 1s · 2 tool calls (1 failed)"
    )
    #expect(
      ChatAssistantActivityTimeline.combinedReasoning(
        rounds: [round1],
        finalReasoning: "Summarizing results."
      ) == "Need to exercise both tools.\n\n---\n\nSummarizing results."
    )

    let round1Only = ChatAssistantActivityTimeline.build(rounds: [round1], finalReasoning: "")
    #expect(
      ChatAssistantActivityTimeline.combinedReasoning(rounds: [round1], finalReasoning: "")
        == "Need to exercise both tools."
    )
    #expect(round1Only.hasFinalReasoning == false)
    #expect(round1Only.primaryIconName == "brain")

    let singleReasoning = ChatAssistantActivityTimeline.build(rounds: [], finalReasoning: "Only reasoning.")
    #expect(singleReasoning.usesSummaryWrapper == false)
    #expect(singleReasoning.steps.count == 1)
    #expect(singleReasoning.primaryIconName == "brain")

    let toolsOnly = ChatAssistantActivityTimeline.build(
      rounds: [
        ChatToolRound(
          id: "r2",
          calls: [call1, call2],
          results: [
            ChatToolResult(callID: "call_1", name: "fail", content: .string("ok"), isError: false),
            ChatToolResult(callID: "call_2", name: "get_fixture", content: .string("ok"), isError: false),
          ]
        )
      ],
      finalReasoning: ""
    )
    #expect(toolsOnly.primaryIconName == "wrench.and.screwdriver")
    #expect(toolsOnly.hasFailures == false)

    let webSearchAndTools = ChatAssistantActivityTimeline.build(
      rounds: [
        ChatToolRound(
          id: "r3",
          calls: [call2],
          results: [
            ChatToolResult(callID: "call_2", name: "get_fixture", content: .string("ok"), isError: false)
          ]
        )
      ],
      finalReasoning: "",
      webSearches: [ChatWebSearchActivity(id: "ws1", query: "swift", status: .failed)]
    )
    #expect(webSearchAndTools.primaryIconName == "globe")
    #expect(webSearchAndTools.hasFailures == true)
  }

  @Test("Normalizes web search results for tight-width iOS presentation")
  func webSearchPresentationNormalizesResults() {
    let items = ChatWebSearchPresentation.items(from: [
      ChatWebSearchResult(url: "https://www.dev.to/post", title: "Best Terminal for Mac"),
      ChatWebSearchResult(url: "https://www.dev.to/post#comments", title: "Duplicate"),
      ChatWebSearchResult(url: "https://docs.warp.dev/features/tabs", title: nil),
      ChatWebSearchResult(url: "file:///etc/passwd", title: "Local"),
    ])
    #expect(items.count == 2)
    #expect(items[0].title == "Best Terminal for Mac")
    #expect(items[0].domain == "dev.to")
    #expect(items[0].answerSource.displayTitle == "Best Terminal for Mac")
    #expect(items[1].title == "docs.warp.dev/features/tabs")
    #expect(items[1].domain == "docs.warp.dev")
  }

  @Test("Unifies live tool calls into a single morphing activity header on iOS")
  func unifiedLiveActivityTimelineForIOS() {
    let call = ChatToolCall(id: "c1", name: "mcp_add", arguments: .object(["a": .number(42)]))
    let running = ChatAssistantActivityTimeline.build(
      rounds: [],
      finalReasoning: "**Step 1:** Add numbers.",
      activeToolCalls: [call],
      toolDisplayName: { _ in "Local MCP · add" }
    )
    #expect(running.usesSummaryWrapper == true)
    #expect(running.activeToolCallCount == 1)
    #expect(
      ChatAssistantActivityTimeline.summaryLabel(for: running, isStreaming: true)
        == "Running Local MCP · add…"
    )

    let waiting = ChatAssistantActivityTimeline.build(
      rounds: [],
      finalReasoning: "Need approval.",
      activeToolCalls: [call],
      waitingApprovalCallIDs: ["c1"],
      toolDisplayName: { _ in "Local MCP · add" }
    )
    #expect(
      ChatAssistantActivityTimeline.summaryLabel(for: waiting, isStreaming: true)
        == "Waiting for approval · Local MCP · add"
    )
  }

  @Test("Defers inline LaTeX only for the actively streaming trailing segment")
  func streamingInlineLaTeXGating() {
    // Completed messages always allow inline LaTeX on every segment.
    #expect(
      MarkdownMessageContent.allowsInlineLaTeX(
        isStreaming: false,
        isTrailingBlock: true,
        segmentIndex: 0,
        segmentCount: 1
      ) == true
    )

    // Completed earlier blocks during streaming allow inline LaTeX even on their last segment.
    #expect(
      MarkdownMessageContent.allowsInlineLaTeX(
        isStreaming: true,
        isTrailingBlock: false,
        segmentIndex: 1,
        segmentCount: 2
      ) == true
    )

    // Within the trailing streaming block, completed earlier segments render with LaTeX,
    // while the still-streaming final segment stays on Markdown until closed or finished.
    #expect(
      MarkdownMessageContent.allowsInlineLaTeX(
        isStreaming: true,
        isTrailingBlock: true,
        segmentIndex: 0,
        segmentCount: 2
      ) == true
    )
    #expect(
      MarkdownMessageContent.allowsInlineLaTeX(
        isStreaming: true,
        isTrailingBlock: true,
        segmentIndex: 1,
        segmentCount: 2
      ) == false
    )
    #expect(
      MarkdownMessageContent.allowsInlineLaTeX(
        isStreaming: true,
        isTrailingBlock: true,
        segmentIndex: 0,
        segmentCount: 1
      ) == false
    )
  }

  @Test("LaTeX render identity tracks input text and scaled font size")
  func latexRenderIdentityEquality() {
    let base = LaTeXRenderIdentity(text: "We need $\\mathbb{E}[X] < 1$.", fontSize: 17)
    let same = LaTeXRenderIdentity(text: "We need $\\mathbb{E}[X] < 1$.", fontSize: 17)
    let differentText = LaTeXRenderIdentity(text: "We need $\\mathbb{E}[X] < 1$, i.e., small.", fontSize: 17)
    let differentFont = LaTeXRenderIdentity(text: "We need $\\mathbb{E}[X] < 1$.", fontSize: 20)

    #expect(base == same)
    #expect(base != differentText)
    #expect(base != differentFont)
  }

  @Test("iOS in-chat find indexes only user-facing text and steps cleanly across all occurrences")
  func iosInChatFindSupport() {
    let system = ChatMessage(
      role: .system,
      content: "System prompt help should never match.",
      status: .complete
    )
    let first = ChatMessage(
      role: .user,
      content: "Can you help me with Swift?\n\nSpecifically\t  help with actors.",
      status: .complete
    )
    let second = ChatMessage(
      role: .assistant,
      content: """
      ## Helpful Guide

      Audio and [UI animation help](https://hidden.example.com/help-url), plus ![help-img](data:image/png;base64,aGVscA==).

      ```swift
      let note = "code help"
      ```

      ```mermaid
      graph TD
        A[help] --> B[done]
      ```

      $$\\frac{help}{2}$$

      | Topic | Note |
      | --- | --- |
      | Actors | Table **help** |
      """,
      reasoning: "Internal reasoning help should never appear in find results.",
      status: .complete
    )

    let index = ChatInChatFindSupport.search(query: "help", in: [system, first, second])
    // 2 in user message + 4 in assistant visible text (heading "Helpful", link label, code block, table cell).
    // Excludes: system message, reasoning, hidden link URL, image alt/URI, mermaid, display LaTeX.
    #expect(index.totalMatches == 6)
    #expect(index.matches[0].messageID == first.id)
    #expect(index.matches[0].occurrenceInMessage == 0)
    #expect(index.matches[1].messageID == first.id)
    #expect(index.matches[1].occurrenceInMessage == 1)
    #expect(index.matches[2].messageID == second.id)
    #expect(index.matches[2].occurrenceInMessage == 0)
    #expect(index.matches[5].messageID == second.id)
    #expect(index.matches[5].occurrenceInMessage == 3)

    // Hidden syntax / URLs / reasoning / fence language never match.
    #expect(ChatInChatFindSupport.search(query: "hidden.example.com", in: [second]).totalMatches == 0)
    #expect(ChatInChatFindSupport.search(query: "aGVscA", in: [second]).totalMatches == 0)
    #expect(ChatInChatFindSupport.search(query: "Internal reasoning", in: [second]).totalMatches == 0)
    #expect(ChatInChatFindSupport.search(query: "swift", in: [second]).totalMatches == 0)
    #expect(ChatInChatFindSupport.search(query: "frac", in: [second]).totalMatches == 0)
    #expect(ChatInChatFindSupport.search(query: "graph TD", in: [second]).totalMatches == 0)

    // Verify exact match offset survives newline/whitespace normalization.
    let secondHit = index.matches[1]
    let start = secondHit.snippet.index(secondHit.snippet.startIndex, offsetBy: secondHit.matchStartOffset)
    let end = secondHit.snippet.index(secondHit.snippet.startIndex, offsetBy: secondHit.matchEndOffset)
    #expect(String(secondHit.snippet[start..<end]).lowercased() == "help")
    #expect(!secondHit.snippet.contains("\n"))

    // Per-block counts stay aligned with total assistant matches.
    let prepared = PreparedMarkdownMessage(source: second.content)
    let blockSum = prepared.blocks.reduce(0) { $0 + ChatInChatFindSupport.matchCount(in: $1, query: "help") }
    #expect(blockSum == 4)

    // Wrapping occurrence navigation across every match (including same-message matches).
    #expect(ChatInChatFindSupport.nextMatchIndex(current: 0, delta: -1, count: 6) == 5)
    #expect(ChatInChatFindSupport.nextMatchIndex(current: 0, delta: 1, count: 6) == 1)
    #expect(ChatInChatFindSupport.nextMatchIndex(current: 5, delta: 1, count: 6) == 0)

    // Relative vertical position & coarse message anchor estimation for tall blocks.
    let multiLine = "help line 1\nline 2\nline 3\nline 4\nline 5\nhelp line 6"
    let firstY = ChatInChatFindSupport.relativeVerticalOffset(forOccurrence: 0, query: "help", in: multiLine)
    let secondY = ChatInChatFindSupport.relativeVerticalOffset(forOccurrence: 1, query: "help", in: multiLine)
    #expect(firstY < 0.25)
    #expect(secondY > 0.75)
    #expect(ChatInChatFindSupport.estimatedMessageAnchor(occurrenceInMessage: 0, totalInMessage: 4) == .top)
    #expect(ChatInChatFindSupport.estimatedMessageAnchor(occurrenceInMessage: 2, totalInMessage: 4) == .center)
    #expect(ChatInChatFindSupport.estimatedMessageAnchor(occurrenceInMessage: 3, totalInMessage: 4) == .bottom)

    // Empty / whitespace-only query produces no matches.
    #expect(ChatInChatFindSupport.search(query: "   \n", in: [first, second]).totalMatches == 0)
  }

  @Test("Detects numeric citation badges and strips bare numbers from source titles")
  func detectsCitationBadgesAndCleansSourceTitles() {
    #expect(AnswerCitationSupport.citationBadgeLabel(for: "1") == "1")
    #expect(AnswerCitationSupport.citationBadgeLabel(for: "[12]") == "12")
    #expect(AnswerCitationSupport.citationBadgeLabel(for: " 999 ") == "999")
    #expect(AnswerCitationSupport.citationBadgeLabel(for: "2026") == nil)
    #expect(AnswerCitationSupport.citationBadgeLabel(for: "0") == nil)
    #expect(AnswerCitationSupport.citationBadgeLabel(for: "Docs") == nil)

    #expect(AnswerCitationSupport.containsInlineCitationLink(in: "Swift 6 [1](https://swift.org)"))
    #expect(AnswerCitationSupport.containsInlineCitationLink(in: "Note [[2]](https://example.com/a_(b))"))
    #expect(!AnswerCitationSupport.containsInlineCitationLink(in: "Year [2026](https://example.com)"))
    #expect(!AnswerCitationSupport.containsInlineCitationLink(in: "See [Swift](https://swift.org)"))
    #expect(!AnswerCitationSupport.containsInlineCitationLink(in: "![1](https://example.com/img.png)"))

    let prepared = PreparedMarkdownMessage(source: "Answer text [1](https://swift.org).")
    if case .markdown(let segments) = prepared.blocks.first {
      #expect(segments.first?.hasCitationLinks == true)
    } else {
      Issue.record("Expected markdown block")
    }

    let sources = AnswerContentParser.sources(
      in: AnswerContentParser.parse("Result [1](https://swift.org/docs) and [Guide](https://example.com).")
    )
    #expect(sources.count == 2)
    #expect(sources[0].title == nil)
    #expect(sources[0].displayTitle == "swift.org")
    #expect(sources[1].title == "Guide")
  }

  @Test("Parses GitHub callouts, HTML details, and footnotes with sources and find support")
  func parsesCalloutsDetailsAndFootnotes() {
    let markdown = """
    Intro claim[^1] and second note[^alpha].

    > [!WARNING]
    > Check the [migration guide](https://swift.org/migration) before upgrading.

    <details>
    <summary>Advanced setup</summary>
    Run `swift package resolve` and see https://example.com/setup.
    </details>

    <details>
    <summary>Streaming section</summary>
    Partial body

    [^1]: First footnote referencing https://example.com/one.
      Continued on the next line.

    [^alpha]: Second **formatted** note.
    """

    let detailed = AnswerContentParser.parseDetailed(markdown)
    #expect(detailed.count == 4)

    // 0: Intro markdown with inline footnote refs
    #expect(detailed[0].block == .markdown("Intro claim[^1] and second note[^alpha]."))
    #expect(AnswerContentParser.containsInlineFootnoteReference(in: "Intro claim[^1]"))
    #expect(!AnswerContentParser.containsInlineFootnoteReference(in: "[^1]: Definition only"))

    // 1: Warning callout
    #expect(
      detailed[1].block
        == .callout(
          kind: .warning,
          body: "Check the [migration guide](https://swift.org/migration) before upgrading."
        )
    )

    // 2: Closed details
    #expect(
      detailed[2].block
        == .details(
          summary: "Advanced setup",
          body: "Run `swift package resolve` and see https://example.com/setup."
        )
    )
    #expect(detailed[2].isClosed)

    // 3: Unclosed details absorbs remaining lines when streaming
    guard case .details(let openSummary, let openBody) = detailed[3].block else {
      Issue.record("Expected unclosed details block")
      return
    }
    #expect(openSummary == "Streaming section")
    #expect(!detailed[3].isClosed)
    #expect(openBody.contains("Partial body"))

    // Separate closed document with footnotes
    let withFootnotes = """
    Body text[^1] and [^note].

    > [!TIP]
    > Helpful tip with ![Diagram](https://example.com/diagram.png).

    <details><summary>Quick note</summary>Hidden answer for find.</details>

    [^1]: First footnote https://example.com/ref.
      Indented continuation.

    [^note]: Second footnote with find match.
    """

    let blocks = AnswerContentParser.parse(withFootnotes)
    #expect(blocks.count == 4)
    #expect(blocks[1] == .callout(kind: .tip, body: "Helpful tip with ![Diagram](https://example.com/diagram.png)."))
    #expect(blocks[2] == .details(summary: "Quick note", body: "Hidden answer for find."))
    guard case .footnotes(let footnotes) = blocks[3] else {
      Issue.record("Expected footnotes block")
      return
    }
    #expect(footnotes.count == 2)
    #expect(footnotes[0].label == "1")
    #expect(footnotes[0].body == "First footnote https://example.com/ref.\nIndented continuation.")
    #expect(footnotes[1].label == "note")

    // Sources extracted from callout and footnotes
    let sources = AnswerContentParser.sources(in: blocks)
    #expect(sources.contains { $0.url.absoluteString == "https://example.com/ref" })

    // ResponseImageScanner sees images inside callouts
    #expect(ResponseImageScanner.hasImageCandidates(in: withFootnotes))

    // PreparedMarkdownMessage flags inline footnote references and maps new blocks
    let prepared = PreparedMarkdownMessage(source: withFootnotes)
    if case .markdown(let segments) = prepared.blocks.first {
      #expect(segments.first?.hasFootnoteReferences == true)
    } else {
      Issue.record("Expected markdown block")
    }

    // In-chat find covers details summary/body, callouts, and footnotes
    let message = ChatMessage(role: .assistant, content: withFootnotes, status: .complete)
    let findIndex = ChatInChatFindSupport.search(query: "find", in: [message])
    #expect(findIndex.totalMatches == 2)
    let blockSum = prepared.blocks.reduce(0) { $0 + ChatInChatFindSupport.matchCount(in: $1, query: "find") }
    #expect(blockSum == 2)
    #expect(ChatInChatFindSupport.assistantMarkdownContainsMatch("Hidden answer for find.", query: "find"))
  }
}
