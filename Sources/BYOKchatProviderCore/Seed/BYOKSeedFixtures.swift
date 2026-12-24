#if DEBUG
import Foundation

/// Shared, platform-agnostic DEBUG seed fixtures used by both macOS Developer Tools
/// and iOS `BYOKSeedDataService` so renderer stress tests and sample workspaces stay
/// realistic and consistent across platforms.
public enum BYOKSeedFixtures {
  public enum SeedMode: String, CaseIterable, Identifiable, Sendable {
    case append
    case resetAndSeed

    public var id: String { rawValue }

    public var title: String {
      switch self {
      case .append: "Append / Merge"
      case .resetAndSeed: "Reset & Seed"
      }
    }

    public var summary: String {
      switch self {
      case .append:
        "Keeps existing chats, projects, and API keys; replaces matching seeded chats by title and reuses matching project names."
      case .resetAndSeed:
        "Clears existing workspace data before seeding a clean test state."
      }
    }
  }

  public struct SeedSelection: Sendable, Equatable {
    public var includeConversations: Bool
    public var includeProjects: Bool
    public var includeLibrary: Bool
    public var includeTelemetry: Bool
    public var includeMCPServers: Bool

    public init(
      includeConversations: Bool = true,
      includeProjects: Bool = true,
      includeLibrary: Bool = true,
      includeTelemetry: Bool = true,
      includeMCPServers: Bool = false
    ) {
      self.includeConversations = includeConversations
      self.includeProjects = includeProjects
      self.includeLibrary = includeLibrary
      self.includeTelemetry = includeTelemetry
      self.includeMCPServers = includeMCPServers
    }

    public var isEmpty: Bool {
      !includeConversations
        && !includeProjects
        && !includeLibrary
        && !includeTelemetry
        && !includeMCPServers
    }
  }

  public enum TurnOutcome: Sendable, Equatable {
    case complete
    case cancelled
    case failed(ProviderError)
  }

  public struct SeedTurn: Sendable, Equatable {
    public let prompt: String
    public let answer: String
    public let reasoning: String
    public let reasoningDurationSeconds: Int?
    public let inTokens: Int
    public let outTokens: Int
    public let reasoningTokens: Int
    public let cost: String
    public let citations: [ChatCitation]
    public let toolRounds: [ChatToolRound]
    public let outcome: TurnOutcome

    public init(
      prompt: String,
      answer: String,
      reasoning: String = "",
      reasoningDurationSeconds: Int? = nil,
      inTokens: Int = 1_450,
      outTokens: Int = 540,
      reasoningTokens: Int = 190,
      cost: String = "0.0096",
      citations: [ChatCitation] = [],
      toolRounds: [ChatToolRound] = [],
      outcome: TurnOutcome = .complete
    ) {
      self.prompt = prompt
      self.answer = answer
      self.reasoning = reasoning
      self.reasoningDurationSeconds = reasoningDurationSeconds
      self.inTokens = inTokens
      self.outTokens = outTokens
      self.reasoningTokens = reasoningTokens
      self.cost = cost
      self.citations = citations
      self.toolRounds = toolRounds
      self.outcome = outcome
    }
  }

  public struct SeedConversationSpec: Sendable, Equatable {
    public let key: String
    public let title: String
    public let systemPrompt: String
    public let projectKey: String?
    public let turns: [SeedTurn]

    public init(
      key: String,
      title: String,
      systemPrompt: String,
      projectKey: String? = nil,
      turns: [SeedTurn]
    ) {
      self.key = key
      self.title = title
      self.systemPrompt = systemPrompt
      self.projectKey = projectKey
      self.turns = turns
    }
  }

  public struct SeedPromptPresetSpec: Sendable, Equatable {
    public let id: String
    public let name: String
    public let prompt: String

    public init(id: String, name: String, prompt: String) {
      self.id = id
      self.name = name
      self.prompt = prompt
    }
  }

  public struct SeedProjectSpec: Sendable, Equatable {
    public let key: String
    public let name: String
    public let symbolName: String
    public let accentID: String
    public let instructions: String
    public let promptPresets: [SeedPromptPresetSpec]

    public init(
      key: String,
      name: String,
      symbolName: String,
      accentID: String,
      instructions: String,
      promptPresets: [SeedPromptPresetSpec] = []
    ) {
      self.key = key
      self.name = name
      self.symbolName = symbolName
      self.accentID = accentID
      self.instructions = instructions
      self.promptPresets = promptPresets
    }
  }

  public struct SeedLibraryFileSpec: Sendable, Equatable {
    public let filename: String
    public let mimeType: String
    public let content: String

    public init(filename: String, mimeType: String, content: String) {
      self.filename = filename
      self.mimeType = mimeType
      self.content = content
    }
  }

  public struct SeedMCPServerSpec: Sendable, Equatable {
    public let id: MCPServerID
    public let name: String
    public let endpointURLString: String
    public let authKind: MCPAuthenticationKind
    public let headerName: String?

    public init(
      id: MCPServerID,
      name: String,
      endpointURLString: String,
      authKind: MCPAuthenticationKind = .none,
      headerName: String? = nil
    ) {
      self.id = id
      self.name = name
      self.endpointURLString = endpointURLString
      self.authKind = authKind
      self.headerName = headerName
    }
  }

  public static let rendererAllInOneTitle = "Q2 Architecture & AI Release Review"
  public static let rendererAllInOneConversationID: ConversationID = "seed-chat-renderer-all-in-one"
  public static let markdownTortureTestTitle = "Markdown Feature Torture Test"
  public static let markdownTortureTestConversationID: ConversationID = "seed-chat-markdown-torture-test"

  /// Self-contained 128×64 geometric PNG data URI so inline image rendering and
  /// zoom previews work completely offline on both platforms.
  public static let samplePNGDataURI =
    "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAIAAAABACAYAAADS1n9/AAAA4ElEQVR42u3SMRGAMBBE0UiIgvQ4YAY5mcEHsigQlY4ORFx394oV8GdfG9vxRbY/b2jzXKH1+wqten8DAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgJQAH1u4HAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgJwAH1u4HAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgJwAH1u4HAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgZf8POf58Zky55iMAAAAASUVORK5CYII="

  // MARK: - Conversation Catalog

  public static func allConversations(referenceDate now: Date = .now) -> [SeedConversationSpec] {
    [
      rendererAllInOneConversation(referenceDate: now),
      markdownTortureTestConversation(referenceDate: now),
    ] + companionConversations(referenceDate: now)
  }

  public static func minimalConversations(referenceDate now: Date = .now) -> [SeedConversationSpec] {
    Array(companionConversations(referenceDate: now).prefix(2))
  }

  /// One realistic, long 10-turn conversation that exercises virtually every chat
  /// renderer subsystem in a single scrollable session.
  public static func rendererAllInOneConversation(referenceDate now: Date = .now) -> SeedConversationSpec {
    let briefAnswer = """
    Here's a concise briefing on today's major AI & infrastructure updates, structured for our Q2 review.

    # Q2 Engineering & AI Briefing

    ## 🚀 Model Lineup & Runtime Moves

    Most frontier labs have shifted from single monolithic models to specialized tiers optimized for **deep reasoning**, *fast execution*, and ~~legacy single-pass~~ multi-step agent loops with `streamable-http` tooling.

    ### Top Headlines

    *   **Microsoft Cloud Service Outage**: A multi-region authentication issue briefly disrupted Outlook, Teams, and Copilot endpoints; engineers confirmed no cyberattack was involved and rollbacks are complete.
    *   **Salesforce Acquires Fin for $3.6 Billion**: Salesforce signed a definitive agreement to acquire enterprise AI support agent startup Fin, strengthening autonomous ticket resolution across Service Cloud.
    *   **Nvidia Plans $25 Billion Bond Offering**: Despite record free cash flow, Nvidia is tapping long-term debt markets to finance next-generation rack capacity and sovereign cluster partnerships.
    *   **SK hynix Pulls Forward HBM4E Sampling**: High-bandwidth memory shipments are tracking ahead of schedule for mid-year partner qualification, easing inference memory bottlenecks on [2026](https://example.com/2026-roadmap) accelerators.

    #### Nested Rollout Checklist (2-Space & 4-Space)

    - Client rendering pipeline
        - Selectable prose view with `NSAttributedString` caching
            - Non-breaking space glue before citation pills
            - Balanced heading scale (`H1`–`H6`) and airy line height
        - Progressive streaming tail formatter
    - Release verification
      - [x] Verify `*   ` multi-space CommonMark bullets align flush
      - [x] Verify adjacent citation pills stay visually separated
      - [ ] Confirm dark and light themes on wide and compact panes

    ##### Ordered Verification Sequence (Multi-Digit Alignment)

    1. Audit cold-launch transcript height cache hit rate
    2. Measure scroll frame times across 10+ rich turns
    3. Verify inline code optical sizing at 13pt, 15pt, and 18pt
    4. Check `⌘F` highlight stepping inside collapsed tables
    5. Confirm Copy as Markdown preserves headings and links
    6. Validate Mermaid flowchart and sequence diagram rasterization
    7. Test sandboxed HTML and SVG artifact preview toggles
    8. Confirm LaTeX display equations stay crisp on Retina displays
    9. Verify currency literals like $4.99 never trigger math parsing
    10. Inspect footnote superscripts and multi-line definitions
    11. Sign off on cancelled and rate-limited message recovery states

    ###### Design Principle

    > Keep typography calm, scannable, and quiet: content should lead, chrome should recede, and every code block, table, and citation should feel native to the platform.

    ---

    For deeper background, see the [Anthropic Engineering Blog](https://www.anthropic.com/engineering) or ask to drill into any section below.
    """

    let briefCitations: [ChatCitation] = [
      makeCitation(
        in: briefAnswer,
        after: "rollbacks are complete.",
        url: "https://status.cloud.microsoft/incidents/2026-06",
        title: "Microsoft Cloud Service Health",
        snippet: "Engineers confirmed authentication rollbacks restored Outlook, Teams, and Copilot availability."
      ),
      makeCitation(
        in: briefAnswer,
        after: "across Service Cloud.",
        url: "https://www.reuters.com/technology/salesforce-fin-acquisition",
        title: "Reuters — Salesforce to Acquire Fin",
        snippet: "Enterprise AI agent startup Fin acquired for $3.6B to expand autonomous support workflows."
      ),
      makeCitation(
        in: briefAnswer,
        after: "across Service Cloud.",
        url: "https://www.theinformation.com/articles/enterprise-ai-agents-2026",
        title: "The Information — Enterprise AI M&A Wave",
        snippet: "Consolidation accelerates among customer-facing agent platforms in mid-2026."
      ),
      makeCitation(
        in: briefAnswer,
        after: "sovereign cluster partnerships.",
        url: "https://www.bloomberg.com/news/nvidia-bond-offering",
        title: "Bloomberg — Nvidia $25B Debt Offering",
        snippet: "Nvidia joins hyperscalers tapping investment-grade bonds for next-gen data center expansion."
      ),
    ]

    let codeAndArtifactsAnswer = """
    Here are the streaming parser refactor, the exact diff we shipped, and two lightweight artifacts you can toggle into **Preview** mode directly inline.

    ### 1. Concise Swift Guard

    ```swift
    actor TranscriptHeightCache {
      private var heights: [String: CGFloat] = [:]

      func record(_ height: CGFloat, for key: String) {
        guard height.isFinite, height > 1 else { return }
        heights[key] = height.rounded(.up)
      }

      func height(for key: String) -> CGFloat? { heights[key] }
    }
    ```

    ### 2. Long Collapsible TypeScript SSE Decoder (30 Lines — Tests Fade & Expand)

    ```typescript
    export interface StreamFrame {
      event: string;
      data: string;
      id?: string;
    }

    export async function* decodeSSEStream(
      stream: ReadableStream<Uint8Array>,
      signal?: AbortSignal
    ): AsyncGenerator<StreamFrame> {
      const reader = stream.getReader();
      const decoder = new TextDecoder("utf-8");
      let buffer = "";
      let eventName = "message";
      let dataLines: string[] = [];
      let lastEventId: string | undefined;

      try {
        while (!signal?.aborted) {
          const { done, value } = await reader.read();
          if (done) break;
          buffer += decoder.decode(value, { stream: true });
          const lines = buffer.split(/\\r?\\n/);
          buffer = lines.pop() ?? "";

          for (const line of lines) {
            if (line === "") {
              if (dataLines.length > 0) {
                yield { event: eventName, data: dataLines.join("\\n"), id: lastEventId };
                eventName = "message";
                dataLines = [];
              }
              continue;
            }
            if (line.startsWith(":")) continue;
            if (line.startsWith("event:")) eventName = line.slice(6).trim();
            else if (line.startsWith("data:")) dataLines.push(line.slice(5).trimStart());
            else if (line.startsWith("id:")) lastEventId = line.slice(3).trim();
          }
        }
      } finally {
        reader.releaseLock();
      }
    }
    ```

    ### 3. Unified Diff Patch

    ```diff
    @@ -42,7 +42,9 @@ func parseUnorderedListItem(_ line: String) -> ParsedListItem? {
       let trimmed = line.trimmingCharacters(in: .whitespaces)
    -  if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
    -    return ParsedListItem(body: String(trimmed.dropFirst(2)))
    +  if let first = trimmed.first, first == "-" || first == "*" || first == "+",
    +     let sep = trimmed.dropFirst().first, sep == " " || sep == "\\t" {
    +    let body = trimmed.dropFirst().drop(while: { $0 == " " || $0 == "\\t" })
    +    return ParsedListItem(body: String(body))
       }
    ```

    ### 4. Sandboxed HTML Widget & SVG Vector Badge

    ```html
    <!doctype html>
    <html>
      <head>
        <meta charset="utf-8" />
        <style>
          body { margin: 0; padding: 18px; font-family: -apple-system, BlinkMacSystemFont, sans-serif; background: #0f172a; color: #e2e8f0; }
          .card { background: #1e293b; border: 1px solid #334155; border-radius: 12px; padding: 16px; }
          .row { display: flex; justify-content: space-between; align-items: baseline; margin: 8px 0; }
          .val { font-variant-numeric: tabular-nums; font-weight: 600; color: #38bdf8; }
          .bar { height: 6px; border-radius: 99px; background: #334155; overflow: hidden; margin-top: 6px; }
          .fill { height: 100%; width: 78%; background: linear-gradient(90deg, #38bdf8, #818cf8); }
        </style>
      </head>
      <body>
        <div class="card">
          <div class="row"><strong>Streaming Frame Budget</strong><span class="val">7.8 ms / 16.6 ms</span></div>
          <div class="bar"><div class="fill"></div></div>
          <div class="row" style="margin-top:12px;font-size:13px;color:#94a3b8;"><span>Cache Hit Rate</span><span class="val">98.4%</span></div>
        </div>
      </body>
    </html>
    ```

    ```svg
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 360 110" width="360" height="110">
      <defs>
        <linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#3b82f6"/>
          <stop offset="100%" stop-color="#8b5cf6"/>
        </linearGradient>
      </defs>
      <rect x="4" y="4" width="352" height="102" rx="16" fill="#0f172a" stroke="#334155" stroke-width="1.5"/>
      <circle cx="48" cy="55" r="22" fill="url(#g)"/>
      <text x="48" y="61" text-anchor="middle" fill="#ffffff" font-family="-apple-system, sans-serif" font-size="16" font-weight="700">BY</text>
      <text x="86" y="48" fill="#f8fafc" font-family="-apple-system, sans-serif" font-size="16" font-weight="600">Direct Local-First Pipeline</text>
      <text x="86" y="70" fill="#94a3b8" font-family="-apple-system, sans-serif" font-size="12.5">Keychain keys · Zero proxy · Native SwiftUI</text>
    </svg>
    ```
    """

    let tablesAnswer = """
    Below is our compact summary table followed by the full 15-row provider benchmark matrix (which collapses at 12 rows and scrolls horizontally on narrower widths).

    ### Compact Tier Summary

    | Tier | Recommended Model | Typical Use Case | Blended $/1M |
    | :--- | :--- | :---: | ---: |
    | **Frontier** | `claude-opus-4-1` | Deep architecture & audits | $18.50 |
    | **Balanced** | `claude-sonnet-4-5` | Daily coding & writing | $4.80 |
    | **Fast** | `gemini-2.5-flash` | Quick lookups & triage | $0.45 |
    | **Local** | `qwen3:32b` | Offline private analysis | $0.00 |

    ### Full 2026 Model Benchmark Matrix (15 Rows — Tests Collapse & Horizontal Scroll)

    | Model | Provider | Context | Median TTFT | Output Speed | Caching | Notes |
    | :--- | :--- | ---: | ---: | ---: | :---: | :--- |
    | **Claude Sonnet 4.5** | Anthropic | 1,000,000 | 0.74 s | 86 tok/s | Yes | Strongest Swift & prose balance |
    | **Claude Opus 4.1** | Anthropic | 200,000 | 1.28 s | 52 tok/s | Yes | Best for multi-file refactors |
    | **Claude Haiku 4.5** | Anthropic | 200,000 | 0.36 s | 145 tok/s | Yes | Instant classification & titles |
    | **GPT-5.2** | OpenAI | 400,000 | 0.88 s | 82 tok/s | Yes | High reliability with strict JSON |
    | **GPT-5 mini** | OpenAI | 400,000 | 0.42 s | 132 tok/s | Yes | Cost-effective daily assistant |
    | **o3** | OpenAI | 200,000 | 2.15 s | 64 tok/s | Yes | Deep math and verification tasks |
    | **Gemini 2.5 Pro** | Google | 1,000,000 | 0.68 s | 108 tok/s | Yes | Native Search grounding & video |
    | **Gemini 2.5 Flash** | Google | 1,000,000 | 0.34 s | 178 tok/s | Yes | Ultra-low latency summarization |
    | **DeepSeek R1** | DeepSeek | 128,000 | 1.12 s | 68 tok/s | Yes | Transparent chain-of-thought |
    | **DeepSeek V3.1** | DeepSeek | 128,000 | 0.58 s | 94 tok/s | Yes | High quality at budget pricing |
    | **Grok 3** | xAI | 131,072 | 0.79 s | 91 tok/s | No | Real-time web synthesis |
    | **Llama 4 Maverick** | OpenRouter | 1,000,000 | 0.52 s | 124 tok/s | No | Open-weight multimodal option |
    | **Qwen 3 235B** | OpenRouter | 262,144 | 0.64 s | 98 tok/s | No | Strong multilingual & code |
    | **Qwen 3 32B** | Ollama | 128,000 | 0.29 s | 58 tok/s | Local | Runs fully offline on M4 Max |
    | **Gemma 3 27B** | LM Studio | 128,000 | 0.33 s | 64 tok/s | Local | Clean local prose & summaries |
    """

    let mathAnswer = """
    When modeling monthly BYOK spend, remember that standard plans cost $20/mo to $200/mo while API pricing ranges from $0.15 to $15.00 per million tokens — none of those currency figures should be misinterpreted as equations.

    For actual inline math, our per-turn budget stays bounded by $\\text{TTFT}_{p95} \\le 450\\,\\text{ms}$ and layout work remains $\\mathcal{O}(n \\log n)$ with energy-style scaling $E = mc^2$.

    ### Blended Turn Cost Formula

    $$C_{\\text{turn}} = \\frac{T_{\\text{in}} \\cdot r_{\\text{in}} + T_{\\text{cache}} \\cdot r_{\\text{cache}} + (T_{\\text{out}} + T_{\\text{reason}}) \\cdot r_{\\text{out}}}{10^6}$$

    ### Multi-Line Aligned Cache Savings Derivation

    \\begin{aligned}
    S_{\\text{cache}} &= \\frac{T_{\\text{cache}}}{T_{\\text{in}} + T_{\\text{cache}}} \\cdot (1 - \\alpha) \\\\
    \\bar{C}_{\\text{monthly}} &= \\sum_{i=1}^{N} C_{\\text{turn}}^{(i)} \\cdot (1 - S_{\\text{cache}}^{(i)})
    \\end{aligned}
    """

    let calloutsDetailsFootnotesAnswer = """
    Here is the rollout guide using all five GitHub-flavored callouts, collapsible technical disclosures, and formal footnotes[^1].

    > [!NOTE]
    > All provider API keys stay in your local Apple Keychain and requests go directly from your device to the chosen provider endpoint.

    > [!TIP]
    > Press `⌘+`, `⌘-`, or `⌘0` on macOS to scale body prose, code blocks, tables, footnotes, and equations together without restarting.

    > [!IMPORTANT]
    > Always verify tool-call side effects before switching an MCP tool from **Ask Every Time** to **Always Allow**[^policy].

    > [!WARNING]
    > Long reasoning traces can significantly increase billed output tokens on thinking-enabled models, even when the visible answer is concise.

    > [!CAUTION]
    > Resetting local workspace storage permanently removes unexported conversations unless you first create a `.byokbackup` archive.

    <details>
    <summary>Renderer height-caching implementation notes</summary>

    Completed Markdown segments are parsed asynchronously off the main thread and cached by `(sourceHash, widthBucket, fontSizeTenths, themeID)`.

    - Avoids re-laying out `NSTextView` during fast trackpad scrolling
    - Preserves cross-paragraph drag selection and **Copy as Markdown**
    - Literal footnote syntax like `[^2]` inside backticks remains untouched

    ```swift
    let widthBucket = Int((availableWidth / 8).rounded())
    ```

    </details>

    <details>
    <summary>SQLite FTS5 indexing & search behavior</summary>

    Full-text search indexes user prompts, assistant prose, code blocks, table cells, callouts, and footnotes while skipping raw Markdown syntax and base64 image payloads.

    </details>

    See the architectural references below for storage format guarantees[^2] and performance targets[^policy].

    [^1]: Local shard format `ConversationShardRecord` v1 stores attachments out-of-line in the content-addressed blob directory.
    [^2]: Swift 6 strict concurrency guidelines: https://docs.swift.org/swift-book/documentation/the-swift-programming-language/concurrency/
    [^policy]: MCP tool approval defaults to explicit user confirmation per call; read-only search tools can be promoted per project.
        Continued multi-line footnote details verify wrapped indentation and secondary text spacing.
    """

    let diagramsAndImagesAnswer = """
    Here are both our request architecture flowchart and streaming MCP handshake sequence diagram, followed by an intentionally unsupported diagram block (to verify graceful error handling) and an embedded offline image.

    ### Direct Request Flow

    ```mermaid
    ---
    title: "Direct BYOK Request Pipeline"
    ---
    flowchart LR
      U[User Prompt] --> C[Context Builder]
      C --> K{Keychain Key}
      K --> P[Provider SSE API]
      P -->|Text & Reasoning| R[Streaming Renderer]
      P -->|Tool Call| A{Approval Gate}
      A -->|Approved| M[MCP Server]
      M -->|JSON Result| P
    ```

    ### Streaming + MCP Tool Approval Handshake

    ```mermaid
    sequenceDiagram
      participant App as BYOK App
      participant API as Model API
      participant MCP as MCP Server
      App->>API: POST /messages (stream: true)
      API-->>App: delta: reasoning + tool_use
      App->>MCP: tools/call (search_code)
      MCP-->>App: JSON snippets
      App->>API: tool_result continuation
      API-->>App: final markdown stream
    ```

    ### Unsupported Diagram Fallback Check

    ```mermaid
    sankey-beta
      Input,Cached,60
      Input,Uncached,40
    ```

    ### Embedded Offline Sample Image

    ![Offline latency chart preview](\(samplePNGDataURI))
    """

    let mcpAnswer = """
    I checked the repository's storage layer and cross-referenced our release checklist across two tool rounds.

    ### Findings from Tool Calls

    *   **Shard Persistence Verified**: `ConversationShardPersistence` writes atomic temporary files before swapping them into `conversations/`, preventing partial-write corruption on unexpected termination.
    *   **FTS5 Search Reconciliation**: Rebuilding the search index runs incrementally and skips unchanged conversation shards based on `updatedAt` timestamps.

    Both checks passed with zero regressions blocking the Q2 cut.
    """

    let mcpCitations: [ChatCitation] = [
      makeCitation(
        in: mcpAnswer,
        after: "unexpected termination.",
        url: "https://developer.apple.com/documentation/foundation/data/writingoptions/atomic",
        title: "Apple Developer — Atomic File Writes",
        snippet: "Writes data to an auxiliary file first and then renames it to the target path."
      ),
      makeCitation(
        in: mcpAnswer,
        after: "`updatedAt` timestamps.",
        url: "https://www.sqlite.org/fts5.html",
        title: "SQLite FTS5 Extension Documentation",
        snippet: "Full-text search virtual table module supporting BM25 ranking and incremental updates."
      ),
    ]

    let searchToolName = MCPToolNamespace.exposedName(
      serverID: MCPServerID(rawValue: "seed-mcp-github"),
      remoteName: "search_code"
    )
    let checklistToolName = MCPToolNamespace.exposedName(
      serverID: MCPServerID(rawValue: "seed-mcp-linear"),
      remoteName: "list_release_blockers"
    )

    let toolRounds: [ChatToolRound] = [
      ChatToolRound(
        id: "seed-all-in-one-round-1",
        calls: [
          ChatToolCall(
            id: "seed-call-1",
            name: searchToolName,
            arguments: .object([
              "query": .string("ConversationShardPersistence atomic"),
              "limit": .number(5),
            ])
          ),
        ],
        results: [
          ChatToolResult(
            callID: "seed-call-1",
            name: searchToolName,
            content: .object([
              "matches": .array([
                .object([
                  "file": .string("Sources/BYOKchatProviderCore/ConversationShardPersistence.swift"),
                  "line": .number(118),
                  "snippet": .string("try encoded.write(to: fileURL, options: [.atomic])"),
                ]),
              ]),
            ])
          ),
        ],
        assistantText: "Let me check atomic shard writes in the storage layer first.",
        assistantReasoning: "Inspect ConversationShardPersistence before summarizing storage guarantees.",
        usage: ProviderUsage(inputTokens: 1_240, outputTokens: 165, cachedInputTokens: 480),
        createdAt: now.addingTimeInterval(-900)
      ),
      ChatToolRound(
        id: "seed-all-in-one-round-2",
        calls: [
          ChatToolCall(
            id: "seed-call-2",
            name: checklistToolName,
            arguments: .object([
              "cycle": .string("Q2-Release"),
              "status": .string("open"),
            ])
          ),
        ],
        results: [
          ChatToolResult(
            callID: "seed-call-2",
            name: checklistToolName,
            content: .object([
              "openBlockers": .number(0),
              "verifiedChecks": .number(14),
            ])
          ),
        ],
        assistantText: "Now checking open Q2 release blockers in Linear.",
        usage: ProviderUsage(inputTokens: 1_620, outputTokens: 210, cachedInputTokens: 960),
        createdAt: now.addingTimeInterval(-860)
      ),
    ]

    let turns: [SeedTurn] = [
      SeedTurn(
        prompt: "Give me today's Q2 AI & engineering briefing with headlines, nested rollout checklist, and verification steps.",
        answer: briefAnswer,
        reasoning: "Synthesize today's headlines with grounded citations, include nested 2-space and 4-space lists, multi-digit ordered steps, a blockquote, and a thematic break.",
        reasoningDurationSeconds: 4,
        inTokens: 1_680,
        outTokens: 690,
        reasoningTokens: 210,
        cost: "0.0118",
        citations: briefCitations
      ),
      SeedTurn(
        prompt: "Show the Swift height cache, the full TypeScript SSE decoder, our list-parser diff, and inline HTML/SVG previews.",
        answer: codeAndArtifactsAnswer,
        reasoning: "Provide short Swift, a 30-line collapsible TypeScript decoder, a unified diff, and sandboxed HTML and SVG artifacts.",
        reasoningDurationSeconds: 5,
        inTokens: 2_420,
        outTokens: 980,
        reasoningTokens: 260,
        cost: "0.0184"
      ),
      SeedTurn(
        prompt: "Put together a compact tier summary and the full 15-row 2026 model benchmark table.",
        answer: tablesAnswer,
        inTokens: 2_890,
        outTokens: 860,
        reasoningTokens: 0,
        cost: "0.0162"
      ),
      SeedTurn(
        prompt: "Write out our blended turn cost and cache-savings equations, plus keep API dollar figures readable.",
        answer: mathAnswer,
        reasoning: "Mix real dollar currency figures with inline LaTeX and multi-line display equations.",
        reasoningDurationSeconds: 3,
        inTokens: 3_150,
        outTokens: 430,
        reasoningTokens: 145,
        cost: "0.0109"
      ),
      SeedTurn(
        prompt: "Summarize our operational callouts, collapsible renderer/FTS5 notes, and formal footnotes.",
        answer: calloutsDetailsFootnotesAnswer,
        inTokens: 3_420,
        outTokens: 610,
        reasoningTokens: 0,
        cost: "0.0131"
      ),
      SeedTurn(
        prompt: "Diagram the request pipeline and MCP handshake in Mermaid, include an unsupported diagram fallback, and embed a sample chart.",
        answer: diagramsAndImagesAnswer,
        reasoning: "Provide flowchart and sequenceDiagram blocks, a sankey-beta fallback test, and an offline data-URI PNG.",
        reasoningDurationSeconds: 4,
        inTokens: 3_780,
        outTokens: 520,
        reasoningTokens: 180,
        cost: "0.0124"
      ),
      SeedTurn(
        prompt: "Run our GitHub and Linear MCP checks to verify shard persistence and open Q2 blockers.",
        answer: mcpAnswer,
        reasoning: "Run search_code for atomic persistence and list_release_blockers for Q2-Release, then cite official docs.",
        reasoningDurationSeconds: 6,
        inTokens: 4_120,
        outTokens: 490,
        reasoningTokens: 320,
        cost: "0.0195",
        citations: mcpCitations,
        toolRounds: toolRounds
      ),
      SeedTurn(
        prompt: "Draft a full 20-section migration guide covering every legacy SQLite schema version.",
        answer: """
        ### Legacy Schema Migration Notes

        1. **Schema v1 → v2**: Adds content-addressed attachment blob references and removes inline base64 payloads from conversation JSON.
        2. **Schema v2 → v3**: Introduces `SyncTombstones` so deleted items stay deleted across iCloud Drive merges…
        """,
        reasoning: "Begin walking through schema versions chronologically.",
        reasoningDurationSeconds: 2,
        outcome: .cancelled
      ),
      SeedTurn(
        prompt: "Re-run the full benchmark sweep across all 15 models simultaneously.",
        answer: "",
        reasoning: "",
        outcome: .failed(.rateLimited(retryAfter: "45s"))
      ),
      SeedTurn(
        prompt: "Great — give me a crisp 3-bullet executive wrap-up so we can close out the review.",
        answer: """
        ### Executive Sign-Off

        *   **Renderer Polish Complete**: Typography, citation pills, code blocks, editorial tables, callouts, math, and Mermaid diagrams are all verified in one end-to-end transcript.
        *   **Local-First Reliability**: Atomic shard writes and incremental FTS5 indexing passed tool-assisted inspection with zero open Q2 blockers.
        *   **Next Step**: Trigger the manual GitHub Actions CI build for final macOS and iOS verification before tagging the release.
        """,
        inTokens: 4_650,
        outTokens: 195,
        reasoningTokens: 0,
        cost: "0.0082"
      ),
    ]

    return SeedConversationSpec(
      key: "renderer-all-in-one",
      title: rendererAllInOneTitle,
      systemPrompt: "You are a concise staff Apple-platforms engineer helping review Q2 architecture, model benchmarks, and release readiness.",
      projectKey: "architecture",
      turns: turns
    )
  }

  /// Dedicated edge-case torture test exercising every Markdown, GFM, math, code,
  /// table, artifact, Mermaid, citation, RTL/emoji, and long-bubble rendering path.
  public static func markdownTortureTestConversation(referenceDate now: Date = .now) -> SeedConversationSpec {
    let turn1Typography = #"""
    # Heading 1 — Markdown Feature Torture Test
    ## Heading 2 — Inline Styling & Escapes
    ### Heading 3 — Math vs Currency Edge Cases
    #### Heading 4 — Links, Autolinks & Code Spans
    ##### Heading 5 — Emoji & Grapheme Clusters
    ###### Heading 6 — Subtle Metadata Heading

    Regular paragraph with **bold**, *italic*, ***bold italic***, ~~strikethrough~~, `inline_code()`, ``nested `backticks` span``, [styled **bold** link](https://swift.org), [inline `code` link](https://github.com/swiftlang/swift-markdown), and raw autolink https://developer.apple.com.

    Escaped Markdown tokens should stay literal: \*not italic\*, \_not italic\_, \`not code\`, \~not strike\~, \[not a link\](https://example.com).

    Currency literals must **never** trigger LaTeX: a latte costs $4.99, hardware budgets range between $1,250 and $25,000, and discounts run from $10 to $20 off.

    Real inline LaTeX mixed with prose: Einstein's $E = mc^2$, Basel's sum $\sum_{i=1}^{n} \frac{1}{i^2} = \frac{\pi^2}{6}$, inline parentheses \(\nabla \times \mathbf{E} = -\frac{\partial \mathbf{B}}{\partial t}\), and inline vectors $\vec{v} \in \mathbb{R}^3$.

    Complex Unicode graphemes (double-click & drag-selection safety): family 👨‍👩‍👧‍👦, flag 🇺🇸, technologist 👩🏽‍💻, combining café (café), and CJK 日本語テスト / 한국어 테스트.

    ---
    """#

    let turn2Lists = """
    ## Deeply Nested Lists, Multi-Paragraph Items & Tasks

    - Top-level bullet (tier 1 `•`) with **bold** and `inline code`

      Continuation paragraph indented under the first bullet so vertical rhythm and hanging alignment stay crisp.

      - Second-level bullet (tier 2 `◦`) with [reference link](https://example.com/lists)
        - Third-level bullet (tier 3 `▪`) verifying nested indentation stability
        - Another tier-3 item containing inline math $\\alpha + \\beta = \\gamma$
      - Back to tier 2 with a sibling item
    *   Multi-space `*   ` CommonMark bullet that must align flush with `- ` siblings

    ### Ordered List (Multi-Digit Gutter Alignment)

    1. First item verifying single-digit gutter width
    2. Second item with nested unordered children:
       - Nested child A
       - Nested child B
         1. Deep ordered sub-item 1
         2. Deep ordered sub-item 2
    3. Third item
    4. Fourth item
    5. Fifth item
    6. Sixth item
    7. Seventh item
    8. Eighth item
    9. Ninth item
    10. Tenth item — verify `10.` aligns cleanly with `1.`–`9.`
    11. Eleventh item — `11.` with `monospace_identifier`
    12. Twelfth item — final check for hanging wrap on a longer sentence that wraps onto multiple lines inside narrow mobile viewports and wider desktop panes

    ### GFM Task Lists

    - [x] Headings H1–H6 and thematic breaks
    - [x] Nested bullets (`•` / `◦` / `▪`) and multi-digit ordered lists
      - [x] Verify **completed** nested task alignment
      - [ ] Verify *pending* nested task alignment with `code`
    - [ ] Verify `⌘F` / iOS Find highlights across every block type
    """

    let turn3CalloutsDetailsFootnotes = """
    ## Blockquotes, All 5 GFM Callouts, `<details>`, Footnotes & Citations

    > Standard blockquote with **emphasis**, `inline code`, and a wrapped second line to check vertical bar continuity.
    >
    > > Nested blockquote level inside the outer quote block.

    > [!NOTE]
    > **Note callout** — useful context with inline math $O(\\log N)$ and a [link](https://example.com/note).

    > [!TIP]
    > **Tip callout** — press `⌘+`, `⌘-`, or `⌘0` on macOS to verify live zoom anchor preservation.

    > [!IMPORTANT]
    > **Important callout** — CoreText frames stay cached off-main across repeated toggles.

    > [!WARNING]
    > **Warning callout** — collapsing or expanding disclosure sections must not cause a scroll jump.

    > [!CAUTION]
    > **Caution callout** — sandboxed HTML/SVG previews block all external network fetches via strict CSP.

    <details>
    <summary>Expandable details with nested prose, inline code, and math</summary>

    Inside a collapsed `<details>` block: searching for `torture-needle` should auto-expand and highlight this text, along with inline math $\\det(A - \\lambda I) = 0$ and a [deep link](https://example.com/details).

    </details>

    <details>
    <summary>Second disclosure panel (short summary)</summary>

    Confirm independent expand/collapse state keyed by `BlockID` without affecting the first panel.

    </details>

    Inline citations and footnotes work side by side: CoreText layout stays off the main thread[^1], and Fenwick trees keep prefix sums logarithmic[^2] with structured source chips attached directly to the sentence.

    [^1]: Footnote 1 explains that `CTFramesetterCreateWithAttributedString` runs on a background actor pool so scrolling never blocks the main thread.
    [^2]: Footnote 2 references Fenwick (1994) binary indexed trees for $O(\\log N)$ dynamic height updates and `visibleRange` queries.
    """

    let turn3Citations: [ChatCitation] = [
      makeCitation(
        in: turn3CalloutsDetailsFootnotes,
        after: "attached directly to the sentence.",
        url: "https://developer.apple.com/documentation/coretext",
        title: "Apple Developer — Core Text",
        snippet: "Create text layouts, optimize font handling, and access font metrics and glyph data."
      ),
      makeCitation(
        in: turn3CalloutsDetailsFootnotes,
        after: "attached directly to the sentence.",
        url: "https://en.wikipedia.org/wiki/Fenwick_tree",
        title: "Wikipedia — Fenwick Tree",
        snippet: "A data structure that updates elements and calculates prefix sums in O(log n) time."
      ),
    ]

    let turn4CodeAndArtifacts = #"""
    ## Code Blocks, Diff Tinting, Long Collapse & Sandboxed HTML/SVG Previews

    ### Swift (Horizontal Overflow + Wrap Toggle)

    ```swift
    struct FenwickCheck {
      static let veryLongDiagnosticLine = "This intentionally wide Swift string literal exceeds typical mobile and desktop column widths to verify horizontal scrolling, soft-wrap re-layout, and find-match highlighting (torture-needle) without clipping."

      func verify(_ heights: [Double]) -> Double {
        heights.reduce(0, +)
      }
    }
    ```

    ### Diff Block (`+` / `-` Tinting)

    ```diff
    - _ = layout.updateHeight(snapshot.totalHeight, at: index)
    + _ = layout.heightIndex.setHeight(snapshot.totalHeight, at: index)
      layout.invalidateLayout()
    ```

    ### Long Collapsible Code Block (32 Lines)

    ```typescript
    export interface LayoutMetrics {
      readonly blockIndex: number;
      readonly widthHalfPoints: number;
      readonly durationMs: number;
    }

    export function summarizeBatch(items: readonly LayoutMetrics[]) {
      let total = 0;
      let maxDuration = 0;
      let slowestIndex = -1;

      for (const item of items) {
        total += item.durationMs;
        if (item.durationMs > maxDuration) {
          maxDuration = item.durationMs;
          slowestIndex = item.blockIndex;
        }
      }

      const count = Math.max(items.length, 1);
      const averageMs = total / count;
      const within120HzBudget = maxDuration <= 8.33;

      return {
        count: items.length,
        totalMs: Number(total.toFixed(2)),
        averageMs: Number(averageMs.toFixed(2)),
        maxDurationMs: Number(maxDuration.toFixed(2)),
        slowestIndex,
        within120HzBudget,
        marker: "torture-needle-line-31",
      };
    }
    ```

    ### Sandboxed SVG Artifact (Toggle Preview Eye Button)

    ```svg
    <svg viewBox="0 0 360 140" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#6366f1"/>
          <stop offset="100%" stop-color="#ec4899"/>
        </linearGradient>
      </defs>
      <rect x="8" y="8" width="344" height="124" rx="18" fill="url(#bg)"/>
      <circle cx="62" cy="70" r="28" fill="rgba(255,255,255,0.22)"/>
      <path d="M52 70 L60 78 L75 60" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
      <text x="108" y="64" fill="#ffffff" font-family="-apple-system, sans-serif" font-size="18" font-weight="700">Sandboxed SVG Preview</text>
      <text x="108" y="88" fill="rgba(255,255,255,0.88)" font-family="-apple-system, sans-serif" font-size="13">Zero network · strict CSP · Retina crisp</text>
    </svg>
    ```

    ### Sandboxed HTML Artifact (Interactive Preview Toggle)

    ```html
    <!doctype html>
    <html>
    <head>
      <style>
        .card { max-width: 340px; margin: 12px auto; padding: 16px; border-radius: 14px; border: 1px solid rgba(128,128,128,0.3); font-family: -apple-system, sans-serif; }
        .row { display: flex; align-items: center; justify-content: space-between; margin-top: 12px; }
        button { padding: 6px 14px; border-radius: 8px; border: none; background: #6366f1; color: #fff; font-weight: 600; cursor: pointer; }
      </style>
    </head>
    <body>
      <div class="card">
        <strong>Sandboxed HTML Widget</strong>
        <p style="margin:6px 0 0;opacity:0.78;font-size:13px;">Tap the button to verify inline JS inside non-persistent WKWebView.</p>
        <div class="row">
          <span id="count">Clicks: 0</span>
          <button onclick="window._c=(window._c||0)+1;document.getElementById('count').textContent='Clicks: '+window._c;">Increment</button>
        </div>
      </div>
    </body>
    </html>
    ```
    """#

    let turn5Tables = """
    ## Markdown Tables (Alignment, Inline Math & >12-Row Collapsible Overflow)

    ### Formatted Table with Inline Math

    | Structure | Lookup | Update | Space | Notes |
    | :--- | :---: | :---: | ---: | :--- |
    | **Fenwick Tree** | $O(\\log n)$ | $O(\\log n)$ | $O(n)$ | Exact prefix sums & `visibleRange` |
    | **Segment Tree** | $O(\\log n)$ | $O(\\log n)$ | $O(4n)$ | Supports arbitrary monoids |
    | **Prefix Array** | $O(1)$ | $O(n)$ | $O(n)$ | Slow on streaming tail mutations |
    | **LRU Cache** | $O(1)$ | $O(1)$ | $O(k)$ | Bounded `torture-needle` snapshot store |

    ### Wide 7-Column × 16-Row Collapsible Table

    | # | Subsystem | Complexity | iOS Host | macOS Host | Budget (120Hz) | Verification Notes |
    | :-: | :--- | :---: | :--- | :--- | ---: | :--- |
    | 1 | `CoreTextLayouter` | $O(L)$ | UIKit | AppKit | 1.8 ms | Off-main actor pool |
    | 2 | `FenwickHeightIndex` | $O(\\log N)$ | UIKit | AppKit | 0.02 ms | Exact frame lookup |
    | 3 | `TableLayouter` | $O(R \\cdot C)$ | UIKit | AppKit | 2.4 ms | Single CG canvas + fades |
    | 4 | `SwaTex` Inline Math | $O(M)$ | UIKit | AppKit | 0.6 ms | `CTRunDelegate` baseline |
    | 5 | `SwaTex` Display Math | $O(M)$ | UIKit | AppKit | 0.9 ms | Vector display list |
    | 6 | `HighlightProvider` | $O(K)$ | UIKit | AppKit | 3.1 ms | Off-main LRU cache |
    | 7 | `DiagramProvider` | $O(V + E)$ | UIKit | AppKit | 4.0 ms | Aspect-ratio locked |
    | 8 | `ImageRendererProvider` | $O(P)$ | UIKit | AppKit | 1.5 ms | `ImageIO` downsampling |
    | 9 | `ArtifactPreviewSupport` | $O(1)$ | WKWebView | WKWebView | Lazy | Strict no-network CSP |
    | 10 | `TranscriptSearchEngine` | $O(C)$ | UIKit | AppKit | 0.8 ms | Draw-time highlights |
    | 11 | `ActivityTimeline` | $O(S)$ | UIKit | AppKit | 0.5 ms | Locked 2pt guide bars |
    | 12 | `DetailsDisclosure` | $O(1)$ | UIKit | AppKit | 0.3 ms | Keyed by `BlockID` |
    | 13 | `CalloutBlock` | $O(1)$ | UIKit | AppKit | 0.3 ms | All 5 GFM alert kinds |
    | 14 | `FootnotesBlock` | $O(F)$ | UIKit | AppKit | 0.4 ms | Inline jump + divider |
    | 15 | `UserBubble` | $O(L)$ | UIKit | AppKit | 0.4 ms | >12-line collapse + URLs |
    | 16 | `InteractiveMCPCard` | SwiftUI | UIHosting | NSHosting | Lazy | Reactive geometry sync |
    """

    let turn6MathMermaidImage = """
    ## Display LaTeX Math, Mermaid Diagrams & Embedded Image

    ### Piecewise `cases` & Matrix

    $$
    f(x) = \\begin{cases}
      x^2 + \\alpha x & x \\ge 0 \\\\
      -\\sqrt{|x|} & x < 0
    \\end{cases}, \\qquad
    \\mathbf{A} = \\begin{bmatrix}
      1 & \\cos\\theta & -\\sin\\theta \\\\
      0 & \\sin\\theta & \\cos\\theta \\\\
      0 & 0 & 1
    \\end{bmatrix}
    $$

    ### Multi-Line `aligned` & Wide Scroll Equation

    $$
    \\begin{aligned}
    \\mathcal{L}(\\theta) &= -\\frac{1}{N} \\sum_{i=1}^{N} \\log p_\\theta(y_i \\mid x_i) + \\lambda \\|\\theta\\|_2^2 \\\\
    \\mathbb{E}[T_{\\text{frame}}] &= T_{\\text{lookup}} + T_{\\text{draw}} + \\sum_{k=1}^{m} \\Pr(\\text{miss}_k) \\cdot T_{\\text{layout}}(k) \\le 8.33\\,\\text{ms}
    \\end{aligned}
    $$

    ### Mermaid Flowchart

    ```mermaid
    flowchart LR
      MD[Markdown AST] --> Flat[TranscriptFlattener]
      Flat --> Eng[TranscriptLayoutEngine]
      Eng --> Fen[FenwickHeightIndex]
      Fen --> UI[UIKit / AppKit Cells]
    ```

    ### Mermaid Sequence Diagram

    ```mermaid
    sequenceDiagram
      participant User
      participant Host as Native Host
      participant Engine as Layout Engine
      User->>Host: Type in Find Bar (⌘F)
      Host->>Host: Index blocks & repaint highlights
      User->>Host: Press Next Match (⌘G)
      Host->>Engine: Ensure target block measured
      Engine-->>Host: Exact line Y offset
      Host-->>User: Center match in viewport
    ```

    ### Offline Embedded Image

    ![Torture test sample chart](\(samplePNGDataURI))
    """

    let longUserPrompt = """
    This is an intentionally long user message (>12 lines) to torture-test user bubble collapse, expand/collapse toggling, and off-main URL link detection inside the native chat renderer.

    Line 3: Verify https://developer.apple.com/documentation/coretext is tappable/clickable.
    Line 4: Verify https://github.com/swiftlang/swift-markdown renders as an underlined link.
    Line 5: Verify search highlighting finds torture-needle inside user bubbles too.
    Line 6: Keep line spacing clean and readable across both iPhone and Mac widths.
    Line 7: Check right-aligned 20pt rounded bubble geometry.
    Line 8: Check long-press context menu on iOS and right-click menu on macOS.
    Line 9: Check double-click word selection and drag selection on macOS.
    Line 10: Check lazy UITextView selection overlay on iOS.
    Line 11: Check VoiceOver label announcement ("You: ...").
    Line 12: Check Edit & Resend callback wiring.
    Line 13: Almost past the 12-line collapse threshold now!
    Line 14: Now test RTL (Arabic & Hebrew) plus a mixed-status tool timeline in your reply.
    """

    let turn7RTLAndTimeline = """
    ## Bidirectional RTL (Arabic & Hebrew) + Mixed LTR Inline Elements

    مرحبا بالعالم! هذا اختبار شامل للنصوص العربية مع `inlineCode()` و [رابط خارجي](https://example.com/rtl) ومعادلة $a^2 + b^2 = c^2$.

    שלום עולם! בדיקת טקסט בעברית עם **הדגשה**, `swift_token`, ו-`torture-needle` בתוך משפט דו-כיווני.

    > اقتباس عربي يختبر ظهور الشريط الجانبي على الحافة اليمنى مع التفاف عدة أسطر داخل نفس الاقتباس.

    - عنصر قائمة عربي أول مع `code_span`
    - عنصر قائمة عربي ثانٍ مع **نص عريض**
      - عنصر فرعي متداخل للتحقق من محاذاة التبويب في اتجاه اليمين إلى اليسار

    All Markdown, RTL, emoji, table, math, artifact, and timeline checks are present in this conversation.
    """

    let inspectTool = MCPToolNamespace.exposedName(
      serverID: MCPServerID(rawValue: "seed-mcp-github"),
      remoteName: "inspect_renderer_snapshot"
    )
    let failingTool = MCPToolNamespace.exposedName(
      serverID: MCPServerID(rawValue: "seed-mcp-linear"),
      remoteName: "fetch_ci_artifact"
    )

    let tortureToolRounds: [ChatToolRound] = [
      ChatToolRound(
        id: "seed-torture-round-1",
        calls: [
          ChatToolCall(
            id: "seed-torture-call-1",
            name: inspectTool,
            arguments: .object([
              "suite": .string("markdown-torture-test"),
              "checks": .array([.string("rtl"), .string("math"), .string("tables"), .string("artifacts")]),
            ])
          ),
          ChatToolCall(
            id: "seed-torture-call-2",
            name: failingTool,
            arguments: .object([
              "run_id": .string("51479619496"),
            ])
          ),
        ],
        results: [
          ChatToolResult(
            callID: "seed-torture-call-1",
            name: inspectTool,
            content: .object([
              "status": .string("ok"),
              "blocks_verified": .number(48),
            ]),
            isError: false
          ),
          ChatToolResult(
            callID: "seed-torture-call-2",
            name: failingTool,
            content: .object([
              "error": .string("401 Unauthorized — token not configured"),
            ]),
            isError: true
          ),
        ],
        assistantText: "Verifying RTL, math, tables, and simulated tool failure badge in timeline.",
        assistantReasoning: "Run one passing diagnostic tool and one failing tool to confirm the locked timeline shows normal and orange-tinted failure states cleanly."
      )
    ]

    let turns: [SeedTurn] = [
      SeedTurn(
        prompt: "Run a Markdown torture test: headings H1–H6, inline styles, escapes, currency vs inline LaTeX, and emoji clusters.",
        answer: turn1Typography,
        inTokens: 980,
        outTokens: 420,
        cost: "0.0054"
      ),
      SeedTurn(
        prompt: "Next: deeply nested unordered/ordered lists, continuation paragraphs, multi-digit numbering, and task lists.",
        answer: turn2Lists,
        inTokens: 1_240,
        outTokens: 480,
        cost: "0.0068"
      ),
      SeedTurn(
        prompt: "Test blockquotes, all 5 GFM alert callouts, collapsible <details>, footnotes, and adjacent inline citations.",
        answer: turn3CalloutsDetailsFootnotes,
        inTokens: 1_560,
        outTokens: 590,
        cost: "0.0084",
        citations: turn3Citations
      ),
      SeedTurn(
        prompt: "Now test code blocks: wide horizontal line, diff tinting, >25-line collapse, plus sandboxed SVG and HTML previews.",
        answer: turn4CodeAndArtifacts,
        inTokens: 1_920,
        outTokens: 860,
        cost: "0.0112"
      ),
      SeedTurn(
        prompt: "Test Markdown tables: aligned cells with inline math, plus a wide 7×16 collapsible table.",
        answer: turn5Tables,
        inTokens: 2_310,
        outTokens: 780,
        cost: "0.0108"
      ),
      SeedTurn(
        prompt: "Test display LaTeX math (cases, matrices, aligned), Mermaid flowchart + sequence diagrams, and an inline image.",
        answer: turn6MathMermaidImage,
        inTokens: 2_740,
        outTokens: 690,
        cost: "0.0101"
      ),
      SeedTurn(
        prompt: longUserPrompt,
        answer: turn7RTLAndTimeline,
        reasoning: "Checked RTL writing direction (`CTWritingDirection.natural`), trailing blockquote bars, Arabic/Hebrew bidi inline code pills, and mixed success/error tool timeline rows.",
        reasoningDurationSeconds: 5,
        inTokens: 3_120,
        outTokens: 430,
        reasoningTokens: 185,
        cost: "0.0092",
        toolRounds: tortureToolRounds
      ),
    ]

    return SeedConversationSpec(
      key: "markdown-torture-test",
      title: markdownTortureTestTitle,
      systemPrompt: "You are a Markdown rendering test generator covering every syntax, layout, bidi, math, diagram, and interactive edge case.",
      projectKey: "architecture",
      turns: turns
    )
  }

  /// Realistic companion chats so the sidebar, projects, and FTS5 search feel lived-in.
  public static func companionConversations(referenceDate now: Date = .now) -> [SeedConversationSpec] {
    [
      SeedConversationSpec(
        key: "swift-concurrency-scroll",
        title: "Swift 6 Actor Isolation & Scroll Performance",
        systemPrompt: "Focus on Swift 6 strict concurrency, AppKit/UIKit text layout performance, and zero main-thread jank.",
        projectKey: "architecture",
        turns: [
          SeedTurn(
            prompt: "Why does `NSTextView` inside a SwiftUI `List` stutter when scrolling back into long Markdown messages?",
            answer: """
            Most scroll stutters in SwiftUI + AppKit text views come from **rebuilding TextKit layout on every row reuse** rather than drawing itself.

            ### Three Fixes That Eliminate Frame Drops

            1. **Pre-parse Markdown off the main thread**: Build structural blocks and `NSAttributedString` payloads on a background cache before row materialization.
            2. **Pool detached text containers**: Keep a small LRU pool of laid-out `NSTextContainer` / `NSLayoutManager` stacks keyed by `(sourceHash, width, fontSize, themeID)` so scrolling back up reuses existing glyph runs in <1 ms.
            3. **Cache measured heights by width bucket**: Avoid calling `ensureLayout(for:)` repeatedly during SwiftUI `sizeThatFits` passes when the container width hasn't changed.
            """,
            reasoning: "Identify the three primary causes of NSTextView scroll stutter inside virtualized SwiftUI Lists.",
            reasoningDurationSeconds: 3,
            inTokens: 1_120,
            outTokens: 340,
            reasoningTokens: 150,
            cost: "0.0068"
          ),
          SeedTurn(
            prompt: "Should the container pool evict by character count as well as entry count?",
            answer: """
            Yes — cap **both** entry count (e.g., `64` views) and total character cost (e.g., `256,000` characters), and skip pooling single giant responses above `24,000` characters so one pasted log file never evicts 40 normal messages.
            """,
            inTokens: 1_540,
            outTokens: 120,
            cost: "0.0041"
          ),
        ]
      ),
      SeedConversationSpec(
        key: "model-pricing-comparison",
        title: "Comparing Claude, Gemini & DeepSeek Pricing",
        systemPrompt: "Give clear, practical API pricing analysis for BYOK power users.",
        projectKey: "research",
        turns: [
          SeedTurn(
            prompt: "For someone spending $25–$40/month via BYOK APIs, what's the smartest 3-model routing setup?",
            answer: """
            A 3-tier setup typically cuts monthly spend by **55–65%** compared to sending every prompt to a frontier reasoning model:

            | Role | Model | Share of Turns | Why |
            | :--- | :--- | ---: | :--- |
            | **Everyday Default** | Claude Sonnet 4.5 | ~65% | Best code & writing quality per dollar |
            | **Fast Utility** | Gemini 2.5 Flash | ~25% | Summaries, translations, quick lookups under 400 ms |
            | **Deep Reasoning** | Claude Opus 4.1 / DeepSeek R1 | ~10% | Hard debugging, system design, formal proofs |

            > Enable prompt caching on multi-turn coding chats — once a thread passes 8K tokens, cache reads drop input cost by up to 90%.
            """,
            inTokens: 980,
            outTokens: 290,
            cost: "0.0054"
          ),
        ]
      ),
      SeedConversationSpec(
        key: "launch-blog-draft",
        title: "Launch Blog Post & Positioning Draft",
        systemPrompt: "Write crisp, developer-respecting product copy without hype or buzzwords.",
        projectKey: "launch",
        turns: [
          SeedTurn(
            prompt: "Draft a sharp opening section for our BYOK Chat macOS & iOS launch post.",
            answer: """
            ### One Native Workspace for Every Model You Pay For

            Most people who work seriously with AI don't use one model anymore. They reach for **Claude** when refactoring Swift, **Gemini** when grounding against fresh web docs, **GPT** for structured extraction, and **Ollama** on airplanes — yet still bounce between four browser tabs and four $20/month subscriptions.

            **BYOK Chat** brings every provider into a single native SwiftUI workspace on iOS and macOS:

            *   **Direct to Provider**: Your API keys live in Apple Keychain. Prompts never touch a proxy server.
            *   **Pay Only for What You Use**: Track token usage, prompt cache savings, and per-turn spend transparently.
            *   **Real Power-User Tools**: Native MCP servers, project knowledge files, offline FTS5 search, and crisp Markdown/LaTeX/Mermaid rendering.
            """,
            inTokens: 860,
            outTokens: 270,
            cost: "0.0049"
          ),
        ]
      ),
      SeedConversationSpec(
        key: "kyoto-autumn-itinerary",
        title: "Kyoto Autumn Itinerary & Food Notes",
        systemPrompt: "Plan calm, walkable itineraries with realistic transit times and local food picks.",
        projectKey: "travel",
        turns: [
          SeedTurn(
            prompt: "Give me a relaxed 3-day Kyoto autumn plan focused on quiet temples, coffee shops, and great ramen.",
            answer: """
            ### 3-Day Kyoto Autumn Walkable Plan

            *   **Day 1 — Higashiyama & Philosopher's Path**: Start early (7:30 AM) at Nanzen-ji aqueduct before tour buses arrive, walk north along the canal to Honen-in, grab pour-over at *Weekenders Coffee*, and end with dusk lanterns around Kiyomizu-dera.
            *   **Day 2 — Arashiyama & Sagano**: Take the first JR train to Saga-Arashiyama, skip the main bamboo crowd after 10 minutes and continue uphill to Otagi Nenbutsu-ji's moss-covered stone statues, then warm up with yudofu (simmered tofu) by the Katsura River.
            *   **Day 3 — Uji & Central Markets**: Morning matcha tasting along the Uji River and Byodo-in Temple, afternoon browsing Teramachi stationery shops, and dinner at *Men-ya Inoichi* (reserve a morning ticket for their dashi ramen).

            > Pack slip-on shoes — almost every temple interior requires removing them, and autumn mornings drop to 8–10°C.
            """,
            inTokens: 740,
            outTokens: 310,
            cost: "0.0046"
          ),
        ]
      ),
    ]
  }

  // MARK: - Projects

  public static let projects: [SeedProjectSpec] = [
    SeedProjectSpec(
      key: "architecture",
      name: "Core Architecture",
      symbolName: "cpu.fill",
      accentID: "blue",
      instructions: "Focus on Apple-platform SwiftUI architecture, Swift 6 strict concurrency, TextKit layout performance, and local-first SQLite/file persistence.",
      promptPresets: [
        SeedPromptPresetSpec(
          id: "seed-preset-perf-audit",
          name: "Scroll & Memory Audit",
          prompt: "Review this view hierarchy for main-thread layout work, unnecessary SwiftUI invalidations, and unbounded cache growth."
        ),
        SeedPromptPresetSpec(
          id: "seed-preset-concurrency",
          name: "Swift 6 Concurrency Check",
          prompt: "Audit actor isolation, Sendable conformances, and reentrancy hazards in the pasted Swift code."
        ),
      ]
    ),
    SeedProjectSpec(
      key: "research",
      name: "AI Product Research",
      symbolName: "sparkles",
      accentID: "purple",
      instructions: "Prioritize concrete benchmarks, API pricing per 1M tokens, prompt caching economics, and source-grounded citations.",
      promptPresets: [
        SeedPromptPresetSpec(
          id: "seed-preset-model-compare",
          name: "Model Comparison Table",
          prompt: "Compare these models in a Markdown table covering context window, median TTFT, output speed, caching support, and blended $/1M tokens."
        ),
      ]
    ),
    SeedProjectSpec(
      key: "launch",
      name: "Launch & Writing",
      symbolName: "doc.richtext.fill",
      accentID: "orange",
      instructions: "Write crisp, honest, developer-respecting product copy, release notes, and changelogs with zero marketing fluff.",
      promptPresets: [
        SeedPromptPresetSpec(
          id: "seed-preset-release-notes",
          name: "Release Notes Polish",
          prompt: "Turn these raw git commit summaries into concise, user-facing release notes grouped by New, Improved, and Fixed."
        ),
      ]
    ),
    SeedProjectSpec(
      key: "travel",
      name: "Personal & Travel",
      symbolName: "airplane",
      accentID: "teal",
      instructions: "Optimize for walkable neighborhoods, early-morning quiet spots, great coffee, and realistic transit buffers.",
      promptPresets: [
        SeedPromptPresetSpec(
          id: "seed-preset-day-plan",
          name: "Walkable Day Plan",
          prompt: "Build a relaxed day itinerary grouped by neighborhood with morning, afternoon, and dinner stops plus transit tips."
        ),
      ]
    ),
  ]

  // MARK: - Library Files

  public static let libraryFiles: [SeedLibraryFileSpec] = [
    SeedLibraryFileSpec(
      filename: "inference-latency-notes.md",
      mimeType: "text/markdown",
      content: """
      # Inference Latency & Streaming Notes

      ## Key Observations (Q2 2026)

      - **TTFT dominates perceived speed**: Sub-500ms first token feels instantaneous even when total generation takes 4 seconds.
      - **Prompt caching pays off after turn 2**: Keeping system prompts and project files byte-identical yields 70–90% cached input hits.
      - **Local M4 Max throughput**: `qwen3:32b` Q4_K_M sustains ~58 tok/s with 0.29s TTFT completely offline.

      ## Checklist
      - [x] Batch streaming Markdown tail updates to display cadence
      - [x] Pre-warm `NSAttributedString` height cache for active thread
      - [ ] Track p95 TTFT per provider in weekly Analytics digest
      """
    ),
    SeedLibraryFileSpec(
      filename: "q2-release-checklist.md",
      mimeType: "text/markdown",
      content: """
      # Q2 Release Checklist — BYOK Chat

      - [x] Verify macOS & iOS dark/light theme contrast across all 14 themes
      - [x] Confirm Keychain API keys never appear in telemetry or export archives
      - [x] Smoke-test `.byokbackup` round-trip restore with attachments
      - [x] Validate Markdown citation pills, code blocks, tables, math, and Mermaid
      - [ ] Run manual GitHub Actions release build & notarization workflow
      """
    ),
    SeedLibraryFileSpec(
      filename: "model-routing-policy.json",
      mimeType: "application/json",
      content: """
      {
        "schemaVersion": 1,
        "defaultTier": "balanced",
        "tiers": {
          "fast": {
            "provider": "gemini",
            "model": "gemini-2.5-flash",
            "maxOutputTokens": 2048
          },
          "balanced": {
            "provider": "anthropic",
            "model": "claude-sonnet-4-5",
            "promptCaching": true,
            "maxOutputTokens": 8192
          },
          "reasoning": {
            "provider": "anthropic",
            "model": "claude-opus-4-1",
            "reasoningEffort": "high"
          },
          "offline": {
            "provider": "ollama",
            "model": "qwen3:32b",
            "endpoint": "http://127.0.0.1:11434"
          }
        }
      }
      """
    ),
    SeedLibraryFileSpec(
      filename: "RetryBackoffPolicy.swift",
      mimeType: "text/x-swift",
      content: """
      import Foundation

      public struct RetryBackoffPolicy: Sendable, Equatable {
        public let maxAttempts: Int
        public let baseDelaySeconds: Double
        public let maxDelaySeconds: Double

        public init(maxAttempts: Int = 3, baseDelaySeconds: Double = 0.75, maxDelaySeconds: Double = 12.0) {
          self.maxAttempts = max(1, maxAttempts)
          self.baseDelaySeconds = max(0.1, baseDelaySeconds)
          self.maxDelaySeconds = max(baseDelaySeconds, maxDelaySeconds)
        }

        public func delaySeconds(forAttempt attempt: Int, retryAfterHeader: Double? = nil) -> Double {
          if let retryAfterHeader, retryAfterHeader > 0 {
            return min(retryAfterHeader, maxDelaySeconds)
          }
          let exponential = baseDelaySeconds * pow(2.0, Double(max(0, attempt - 1)))
          return min(exponential, maxDelaySeconds)
        }
      }
      """
    ),
    SeedLibraryFileSpec(
      filename: "provider-pricing-2026.csv",
      mimeType: "text/csv",
      content: """
      provider,model,context_tokens,input_per_1m_usd,cached_input_per_1m_usd,output_per_1m_usd
      anthropic,claude-sonnet-4-5,1000000,3.00,0.30,15.00
      anthropic,claude-opus-4-1,200000,15.00,1.50,75.00
      openai,gpt-5.2,400000,2.50,0.625,10.00
      google,gemini-2.5-pro,1000000,1.25,0.31,10.00
      google,gemini-2.5-flash,1000000,0.15,0.0375,0.60
      deepseek,deepseek-r1,128000,0.55,0.14,2.19
      """
    ),
  ]

  // MARK: - MCP Servers

  public static let mcpServers: [SeedMCPServerSpec] = [
    SeedMCPServerSpec(
      id: MCPServerID(rawValue: "seed-mcp-github"),
      name: "GitHub Workspace",
      endpointURLString: "https://api.githubcopilot.com/mcp/",
      authKind: .bearer
    ),
    SeedMCPServerSpec(
      id: MCPServerID(rawValue: "seed-mcp-web"),
      name: "Web Research",
      endpointURLString: "https://mcp.exa.ai/mcp",
      authKind: .none
    ),
    SeedMCPServerSpec(
      id: MCPServerID(rawValue: "seed-mcp-linear"),
      name: "Linear Tracker",
      endpointURLString: "https://mcp.linear.app/mcp",
      authKind: .bearer
    ),
  ]

  // MARK: - Telemetry Generator (14 Days Realistic Traffic)

  public static func telemetryEvents(
    referenceDate now: Date,
    conversationIDs: [ConversationID],
    primaryProviderID: ProviderID,
    primaryAccountID: ProviderAccountID,
    primaryModelID: ModelID
  ) -> [TelemetryEvent] {
    let fallbackConvID = conversationIDs.first ?? rendererAllInOneConversationID
    let modelProfiles: [(ProviderID, ProviderAccountID, ModelID, Double, Double, Int, Int, Int)] = [
      (primaryProviderID, primaryAccountID, primaryModelID, 2_150, 410, 2_100, 560, 180),
      (BuiltInProviders.anthropicID, primaryAccountID, ModelID(rawValue: "claude-sonnet-4-5"), 2_480, 480, 2_650, 640, 210),
      (BuiltInProviders.openAIID, primaryAccountID, ModelID(rawValue: "gpt-5.2"), 2_210, 520, 1_980, 490, 120),
      (BuiltInProviders.geminiID, primaryAccountID, ModelID(rawValue: "gemini-2.5-flash"), 1_040, 280, 1_450, 380, 0),
    ]

    var events: [TelemetryEvent] = []
    events.reserveCapacity(72)

    for dayOffset in 0..<14 {
      let dayBase = now.addingTimeInterval(Double(-dayOffset * 86_400))
      let turnsToday = (dayOffset % 7 == 5 || dayOffset % 7 == 6) ? 2 : 4

      for turnIndex in 0..<turnsToday {
        let profile = modelProfiles[(dayOffset + turnIndex) % modelProfiles.count]
        let convID = conversationIDs.isEmpty
          ? fallbackConvID
          : conversationIDs[(dayOffset + turnIndex) % conversationIDs.count]
        let timestamp = dayBase.addingTimeInterval(Double(-turnIndex * 4_200 - 600))
        let jitter = Double(((dayOffset * 7 + turnIndex * 13) % 9) - 4) * 0.06
        let duration = max(450, profile.3 * (1.0 + jitter))
        let ttft = max(140, profile.4 * (1.0 + jitter * 0.8))
        let inTokens = max(300, Int(Double(profile.5) * (1.0 + jitter)))
        let outTokens = max(120, Int(Double(profile.6) * (1.0 + jitter)))
        let cachedTokens = inTokens / 3
        let reasoningTokens = profile.7

        events.append(
          TelemetryEvent(
            timestamp: timestamp,
            dataClass: .analytics,
            category: .chat,
            name: .chatTurnCompleted,
            severity: .info,
            outcome: .success,
            conversationID: convID,
            providerID: profile.0,
            accountID: profile.1,
            modelID: profile.2,
            durationMilliseconds: duration.rounded(),
            timeToFirstTokenMilliseconds: ttft.rounded(),
            inputTokens: inTokens,
            outputTokens: outTokens,
            cachedInputTokens: cachedTokens,
            reasoningTokens: reasoningTokens,
            modelRequestCount: turnIndex == 0 ? 2 : 1,
            toolCallCount: turnIndex == 0 ? 1 : 0,
            metadata: ["seed": "shared_fixtures"]
          )
        )

        if turnIndex == 0, dayOffset % 2 == 0 {
          events.append(
            TelemetryEvent(
              timestamp: timestamp.addingTimeInterval(-35),
              dataClass: .diagnostic,
              category: .mcp,
              name: .mcpRequestCompleted,
              severity: .info,
              outcome: .success,
              conversationID: convID,
              providerID: profile.0,
              accountID: profile.1,
              modelID: profile.2,
              durationMilliseconds: Double(165 + (dayOffset * 17) % 140),
              modelRequestCount: 1,
              toolCallCount: 1,
              httpStatus: 200,
              metadata: ["transport": "streamable_http", "seed": "shared_fixtures"]
            )
          )
        }
      }

      // Add occasional realistic transient provider failures for Diagnostics testing.
      if dayOffset == 1 || dayOffset == 6 || dayOffset == 11 {
        let isRateLimit = dayOffset != 6
        events.append(
          TelemetryEvent(
            timestamp: dayBase.addingTimeInterval(-2_400),
            dataClass: .diagnostic,
            category: .provider,
            name: .providerRequestFailed,
            severity: .warning,
            outcome: .failure,
            conversationID: fallbackConvID,
            providerID: primaryProviderID,
            accountID: primaryAccountID,
            modelID: primaryModelID,
            durationMilliseconds: isRateLimit ? 580 : 12_400,
            httpStatus: isRateLimit ? 429 : 504,
            errorCode: isRateLimit ? "rate_limit_exceeded" : "gateway_timeout",
            metadata: [
              "classification": isRateLimit ? "rate_limit" : "timeout",
              "seed": "shared_fixtures",
            ]
          )
        )
      }
    }

    return events
  }

  // MARK: - Materialization Helper (Direct ChatConversation Construction)

  public static func makeChatConversation(
    from spec: SeedConversationSpec,
    id: ConversationID,
    providerID: ProviderID,
    accountID: ProviderAccountID,
    modelID: ModelID,
    baseDate: Date
  ) -> ChatConversation {
    var messages: [ChatMessage] = []
    messages.reserveCapacity(spec.turns.count * 2)
    var latestDate = baseDate

    for (turnIndex, turn) in spec.turns.enumerated() {
      let userDate = baseDate.addingTimeInterval(Double(turnIndex * 240))
      let assistantDate = userDate.addingTimeInterval(
        Double(max(3, turn.reasoningDurationSeconds ?? 4))
      )
      latestDate = assistantDate

      messages.append(
        ChatMessage(
          id: ChatMessageID(rawValue: "\(id.rawValue)-u-\(turnIndex + 1)"),
          role: .user,
          content: turn.prompt,
          createdAt: userDate,
          updatedAt: userDate,
          status: .complete,
          providerID: providerID,
          accountID: accountID,
          modelID: modelID
        )
      )

      let status: ChatMessageStatus
      let finishReason: String?
      let usage: ProviderUsage?
      var metadata: [String: String] = [:]
      let errorCode: String?
      let errorDescription: String?

      switch turn.outcome {
      case .complete:
        status = .complete
        finishReason = "stop"
        usage = ProviderUsage(
          inputTokens: turn.inTokens,
          outputTokens: turn.outTokens,
          cachedInputTokens: turn.inTokens / 3,
          reasoningTokens: turn.reasoning.isEmpty ? 0 : turn.reasoningTokens
        )
        metadata = [
          ChatBilling.costKey: turn.cost,
          ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
          ChatBilling.modelRequestCountKey: String(max(1, turn.toolRounds.count + 1)),
          ChatBilling.toolCallCountKey: String(turn.toolRounds.reduce(0) { $0 + $1.calls.count }),
        ]
        if let duration = turn.reasoningDurationSeconds {
          metadata["reasoningDurationSeconds"] = String(duration)
        }
        errorCode = nil
        errorDescription = nil
      case .cancelled:
        status = .cancelled
        finishReason = "cancelled"
        usage = nil
        errorCode = nil
        errorDescription = nil
      case .failed(let error):
        status = .failed
        finishReason = nil
        usage = nil
        errorCode = "provider_error"
        errorDescription = error.localizedDescription
      }

      messages.append(
        ChatMessage(
          id: ChatMessageID(rawValue: "\(id.rawValue)-a-\(turnIndex + 1)"),
          role: .assistant,
          content: turn.answer,
          reasoning: turn.reasoning,
          toolRounds: turn.toolRounds.isEmpty ? nil : turn.toolRounds,
          citations: turn.citations.isEmpty ? nil : turn.citations,
          createdAt: assistantDate,
          updatedAt: assistantDate,
          status: status,
          providerID: providerID,
          accountID: accountID,
          modelID: modelID,
          finishReason: finishReason,
          usage: usage,
          metadata: metadata,
          errorCode: errorCode,
          errorDescription: errorDescription
        )
      )
    }

    return ChatConversation(
      id: id,
      title: spec.title,
      createdAt: baseDate,
      updatedAt: latestDate,
      providerID: providerID,
      accountID: accountID,
      modelID: modelID,
      systemPrompt: spec.systemPrompt,
      options: ProviderRequestOptions(
        reasoning: ReasoningOptions(enabled: true, effort: .medium)
      ),
      messages: messages
    )
  }

  // MARK: - Citation Offset Helper

  /// Computes a guaranteed-valid UTF-16 `endIndex` immediately after `substring` in `markdown`.
  private static func makeCitation(
    in markdown: String,
    after substring: String,
    url: String,
    title: String,
    snippet: String
  ) -> ChatCitation {
    let endOffset: Int?
    if let range = markdown.range(of: substring) {
      endOffset = markdown.utf16.distance(from: markdown.utf16.startIndex, to: range.upperBound)
    } else {
      endOffset = nil
    }
    return ChatCitation(
      url: url,
      title: title,
      snippet: snippet,
      endIndex: endOffset
    )
  }
}
#endif
