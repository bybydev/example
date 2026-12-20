# Web Search Support Plan (iOS & macOS)

> **Status:** Phase 1 Shipped (Native Web Search + Built-In `fetch_url`); Phase 2 (Client-Side BYOK `web_search`) & Phase 3 Future Roadmap.
> **Scope:** Shared core (`BYOKchatProviderCore`), iOS (`BYOKchat`), and macOS (`BYOKmac`).

This document lays out a three-phase architecture for adding web search to BYOKchat across iOS and macOS, covering native provider search, client-side built-in search & URL reading, and remote MCP search integration.

---

## 1. Current Baseline in This Codebase

A large portion of web search infrastructure is already built and shared between iOS and macOS:

* **Citation model & persistence:** `ChatCitation` ([ConversationTypes.swift](../Sources/BYOKchatProviderCore/ConversationTypes.swift)) is persisted on assistant `ChatMessage` records, exported/imported via `ConversationStore+Portability`, and returned on `ProviderResponse.citations` ([ProviderTypes.swift](../Sources/BYOKchatProviderCore/ProviderTypes.swift)).
* **Adapter citation parsing is already implemented:**
  * `OpenAIResponsesAdapter` — parses `url_citation` annotations from `output_text`.
  * `AnthropicMessagesAdapter` — parses `citations` blocks, `citations_delta` stream events, and `server_tool_use` usage (`hasUnpricedCharges`).
  * `GeminiGenerateContentAdapter` — extracts citations from `groundingMetadata`.
  * `XAIResponsesAdapter` — parses `url_citation` annotations.
  * `OpenAICompatibleAdapter` — parses `url_citation` annotations and top-level `citations: [String]` (OpenRouter / Perplexity).
* **Sources UI is already implemented:**
  * macOS: `MacAnswerSourcesPopover` ([MacAnswerSourcesSheet.swift](../BYOKmac/App/MacAnswerSourcesSheet.swift)) opens links via `NSWorkspace.shared.open`.
  * iOS: `AnswerPresentationViews` ([AnswerPresentationViews.swift](../BYOKchat/Features/Chats/AnswerPresentationViews.swift)) renders sources and opens links via `SFSafariViewController`.
* **Shared tool & remote MCP pipeline is already wired** in [BYOKCoreServices.swift](../Sources/BYOKchatProviderCore/BYOKCoreServices.swift):
  * `ToolRuntime` (in-process local Swift tools, currently empty) is injected as `localRuntime` into `MCPConversationToolRuntime`, which feeds `ChatRuntime`.
  * Remote **Streamable HTTP** MCP servers already work on both iOS and macOS with per-chat enablement, per-tool approval (`Ask` / `Always Allow` / `Disabled`), and project inheritance.
* **Sandbox constraint on both platforms:**
  * `BYOKchat` (iOS 26.0) and `BYOKmac` (macOS 15.0 with `ENABLE_APP_SANDBOX: YES` in [project.yml](../project.yml)) both allow outgoing network requests (`URLSession`) and **cannot** spawn local `stdio` subprocesses (`npx`, `uvx`, local binaries). All search integrations must work purely over HTTP/HTTPS.

---

## 2. Strategic Overview (All 3 Phases)

| Phase | Mechanism | Target Providers / Models | User Setup | Primary Value |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1** | **Native provider web search** (server-side, model-decided) | OpenAI, Anthropic, Gemini, xAI, OpenRouter, DeepSeek | **Zero** (uses existing provider API key) | Highest ROI; sticky per-chat toggle in Tools with unified timeline & native citations |
| **Phase 2** | **Built-in client tools** (`web_search` + `fetch_url`) via `ToolRuntime` | Any tool-capable model without native search (Ollama, LM Studio, Together, Fireworks, NVIDIA, custom OpenAI-compatible, etc.) | Optional BYOK search key (Brave, Tavily, Exa) or self-hosted SearXNG; zero setup for `fetch_url` | Cross-provider parity, local/privacy-friendly search, direct URL reading |
| **Phase 3** | **Remote MCP search polish & coexistence** | Any tool-capable model via Streamable HTTP MCP | 1-click preset + server API key/token | Power-user extensibility (Exa/Tavily/Firecrawl/custom MCP) without colliding with Phase 1/2 |

### Unified Resolution Policy (When Phases 1–3 All Exist)

When the user turns on the single **"Web Search"** toggle in a chat:

1. **Auto (Recommended Default):**
   * If the active provider + model supports **native server-side web search**, use Phase 1 native search.
   * Otherwise, if the model supports tool calling (`capabilities[.tools] != .unsupported`) and the user has configured a **built-in search provider** (Phase 2), expose the local `web_search` tool for that turn.
   * Otherwise, disable/explain the toggle cleanly (e.g., *"Configure a search provider in Settings to search with Ollama / LM Studio"*).
2. **Override Option (Phase 2+):** Allow users in Settings to choose **Auto (Prefer Native)** vs. **Always Use Configured Search Provider** (useful for users who want consistent Brave/SearXNG privacy or want to avoid OpenAI/Anthropic per-search fees).
3. **Coexistence with MCP (Phase 3):** If a user manually enables an MCP server that provides search tools *and* toggles native/built-in web search on, surface a subtle non-blocking hint in the Tools popover rather than silently disabling either.

---

## 3. Phase 1 — Native Provider Web Search (Finalized Implementation Plan)

### 3.1 Locked-In Product & UX Decisions
* **6 supported providers (all 100% server-side, model-decided):** OpenAI, Anthropic, Gemini, xAI, OpenRouter (`openrouter:web_search` server tool), and DeepSeek (`deepseek_web_search`).
* **Scope:** Strictly **sticky per-chat**, **Off by default** for new chats (no Project Settings default in v1).
* **Canonical toggle home (iOS & macOS):** A top **"Built-in"** section inside **`Tools`** (`ConversationToolsView` on iOS, `MacChatToolsView` on macOS) above **"MCP Servers"**.
* **Cost & availability disclosure:** No transcript footer notice banner—just a **1-line muted description label directly below the `Web Search` toggle** explaining provider search fees (or unavailability/conflict reason).
* **Composer chrome:**
  * **macOS:** Show a compact removable **`Web`** pill (`globe` + `Web` + `xmark`) in the composer bar beside `toolsPillButton` when active & supported; keep `Tools` in the `+` popover.
  * **iOS:** Keep the composer clean (no web pill). Add a **`Tools`** shortcut to the composer `+` `Menu` (in addition to top-right `…`).
* **Transcript presentation:** Blend live search progress (`Searching the web…`) and completed search steps (queries, count) into the **unified activity timeline** (`ChatAssistantActivityTimeline` / `MacAssistantActivityTimeline`) above the answer, while keeping clickable **Sources** chips/popovers below the answer.

### 3.2 Core Data Model, Capabilities & Billing (`BYOKchatProviderCore`)

1. **Request options, usage & activity models ([ProviderTypes.swift](../Sources/BYOKchatProviderCore/ProviderTypes.swift), [ConversationTypes.swift](../Sources/BYOKchatProviderCore/ConversationTypes.swift)):**
   * Add optional `webSearch: WebSearchOptions?` to `ProviderRequestOptions` (optional so existing conversation shards and backup archives decode cleanly without bumping `ConversationShardRecord.currentSchemaVersion`):
     ```swift
     public struct WebSearchOptions: Codable, Sendable, Equatable {
       public var enabled: Bool
       public var maxUses: Int? // optional cap, e.g. Anthropic max_uses (default 5)
     }
     ```
   * Add a persisted `ChatWebSearchActivity` (`id: String`, `query: String?`, `status: Status` [`.searching`, `.completed`, `.failed`], `resultCount: Int?`) stored as optional `webSearches: [ChatWebSearchActivity]?` on `ChatMessage` and `webSearches: [ChatWebSearchActivity]` on `ProviderResponse`.
   * **Isolation rule:** Keep `webSearches` strictly separate from `ChatToolRound` so server-side searches are never replayed as client `role: "tool"` messages on subsequent turns; blend them only in the UI activity timeline builder.
   * Extend `ProviderStreamEvent` and `ChatRuntimeEvent` with:
     * `ProviderStreamEvent.webSearchActivity(ChatWebSearchActivity)`
     * `ChatRuntimeEvent.webSearchActivity(messageID: ChatMessageID, value: ChatWebSearchActivity)`
   * Add optional `webSearchCount: Int?` to `ProviderUsage`.

2. **Model capabilities ([ModelCapabilities.swift](../Sources/BYOKchatProviderCore/ModelCapabilities.swift)):**
   * Add `.webSearch` to `ModelCapability` and resolve conservatively per `ProviderKind` + model family in `ModelCapabilityResolver`:
     * **OpenAI (`.openai`):** Responses API chat/reasoning models (exclude image-only, audio-only, or legacy models that reject `web_search`).
     * **Anthropic (`.anthropic`):** Claude models supporting `web_search_20250305`.
     * **Gemini (`.gemini`):** Gemini 2.0 / 2.5 / 3.x text models supporting `google_search`, plus a capability helper (`allowsWebSearchWithFunctionTools`) flagging older Gemini models that reject combining `google_search` with MCP `functionDeclarations`.
     * **xAI (`.xAI`):** Grok models exposed via `/v1/responses`.
     * **OpenRouter (`.openRouter`):** Supported via `openrouter:web_search` server tool.
     * **DeepSeek (`.deepSeek`):** DeepSeek models supporting `deepseek_web_search`.
     * **All other providers:** `.unsupported` in Phase 1 (covered in Phase 2 via client-side fallback).
   * Provide a shared subtitle helper in core returning consistent toggle caption copy across iOS and macOS:
     * Paid-search providers (`OpenAI`, `Anthropic`, `Gemini`, `xAI`): separate provider search fees apply on top of token costs.
     * `OpenRouter`: search fees are included in OpenRouter's reported cost.
     * `DeepSeek`: billed as standard token usage (no separate search fee).
     * Unsupported / incompatible: explains why the toggle is disabled.

3. **Billing & Analytics ([UsageBilling.swift](../Sources/BYOKchatProviderCore/UsageBilling.swift), [UsageAnalytics.swift](../Sources/BYOKchatProviderCore/UsageAnalytics.swift), [UsageAnalyticsFormatting.swift](../Sources/BYOKchatProviderCore/UsageAnalyticsFormatting.swift)):**
   * Track and aggregate `webSearchCount` in `ChatUsageAggregate` and per-request `ChatRequestBilling`.
   * Set `hasUnpricedCharges = true` **only** when searches actually executed *and* the provider charges unpriced separate fees (`OpenAI`, `Anthropic`, `Gemini`, `xAI`, or `OpenRouter` when `usage.cost` is missing). Leave `hasUnpricedCharges` false for `DeepSeek` (token-billed) and `OpenRouter` when `usage.cost` is present.
   * Format costs cleanly when `webSearchCount > 0` (e.g., `~$0.0004 + 2 web searches` in Message Info/Details, plus a **`Web Searches`** counter in Usage Analytics).

### 3.3 Provider Adapter Wire Details (6 Providers)

| Adapter | Request Serialization When `webSearch?.enabled == true` | Streaming, Billing & Edge Cases |
| :--- | :--- | :--- |
| **`OpenAIResponsesAdapter`** | Append `{"type": "web_search"}` to `body["tools"]` alongside any MCP `function` tools. | Parse `response.web_search_call.in_progress` / `.searching` / `.completed` and `web_search_call` output items (`action.query`). Populate `webSearches`, `usage.webSearchCount`, and `hasUnpricedCharges = true` when executed. |
| **`AnthropicMessagesAdapter`** | Append `{"type": "web_search_20250305", "name": "web_search", "max_uses": maxUses ?? 5}` to `body["tools"]`. | Preserve prompt-cache breakpoint limit (<= 3 markers). Parse `content_block_start` (`server_tool_use` / `web_search`), `input_json_delta` query, `web_search_tool_result`, and `usage.server_tool_use.web_search_requests`. Handle `stop_reason == "pause_turn"` cleanly. |
| **`GeminiGenerateContentAdapter`** | Append `{"google_search": {}}` to `body["tools"]`. | Guard older Gemini models that reject combining `google_search` + MCP `functionDeclarations`. Parse `groundingMetadata.webSearchQueries` into `webSearches`, `usage.webSearchCount = queries.count`, and `hasUnpricedCharges = true` when non-empty. |
| **`XAIResponsesAdapter`** | Append `{"type": "web_search"}` to `body["tools"]` alongside any `function` tools. | Parse `web_search_call` stream/output items into `webSearches`, `usage.webSearchCount`, and `hasUnpricedCharges = true` when executed. |
| **`OpenAICompatibleAdapter` / `+Support`** (`.openRouter`) | Append `{"type": "openrouter:web_search"}` to `body["tools"]` (model-decided server tool; do not mutate `modelID` with `:online` and do not use forced legacy `plugins`). | Parse search activity/citations (fall back to a completed search item if citations arrived without streamed tool events). Keep `hasUnpricedCharges` off when `usage.cost` is present; set `true` only if `usage.cost` is absent and search ran. |
| **`OpenAICompatibleAdapter` / `+Support`** (`.deepSeek`) | Append `{"type": "deepseek_web_search", "name": "deepseek_web_search"}` to `body["tools"]` (only `deepseek_web_search`, not `deepseek_read_url`). | Parse server-side search activity and citations while ensuring server tool calls **never** enter `ProviderResponse.toolCalls` (never trigger a client MCP tool loop). Populate `webSearchCount`; leave `hasUnpricedCharges = false` (token-billed). |

### 3.4 Runtime, Persistence, Portability & Telemetry (`BYOKchatProviderCore`)
* **[ChatRuntime.swift](../Sources/BYOKchatProviderCore/ChatRuntime.swift):** Automatically suppress `options.webSearch` when the active model's `.webSearch` capability is `.unsupported` (so switching a chat from OpenAI to Ollama never sends invalid parameters). Forward `.webSearchActivity` events, merge/deduplicate `message.webSearches`, and aggregate `usage.webSearchCount` across multi-step tool rounds.
* **[ConversationStore+Portability.swift](../Sources/BYOKchatProviderCore/ConversationStore+Portability.swift):** Export/import optional `webSearches` backward-compatibly.
* **[ChatRuntimeTelemetry.swift](../Sources/BYOKchatProviderCore/Telemetry/ChatRuntimeTelemetry.swift):** Add `web_search_enabled`, `web_search_count`, and `citation_count` attributes on turn events (never log query text, preserving `TelemetryPrivacy`).

### 3.5 Platform UI — macOS (`BYOKmac`) & iOS (`BYOKchat`)

* **macOS (`BYOKmac`):**
  * **Draft & Session State ([MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift), [MacLiveMessagePresentation.swift](../BYOKmac/App/MacLiveMessagePresentation.swift)):** Add `newChatWebSearch: WebSearchOptions?` draft state for unsent new chats (`conversationID == nil`, mirroring `newChatMCPConfiguration`), copy into the new conversation on first send, reset on new chat, and propagate live `.webSearchActivity` events into `MacLiveMessagePresentation`.
  * **Tools Sheet ([MacMCPViews.swift](../BYOKmac/App/MacMCPViews.swift) — `MacChatToolsView`):** Add top **"Built-in"** section above **"MCP Servers"** containing the `Web Search` `Toggle` and 1-line muted description label directly below it.
  * **Composer Bar ([MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift)):** Show a compact removable **`Web`** pill in `bottomControls` next to `toolsPillButton` when active & supported (`xmark` turns it off; clicking the pill body opens `Tools`). Keep `Tools` in the `+` popover.
  * **Unified Activity Timeline & Details ([MacRichMessageView.swift](../BYOKmac/App/MacRichMessageView.swift), [MacAnalyticsView.swift](../BYOKmac/App/MacAnalyticsView.swift)):**
    * Add `.webSearch` step to `MacAssistantActivityTimeline`: live spinner + `Searching the web…` (or `Thinking · Searching the web…`), collapsed completed label (`Thought for 6s · 2 web searches` / `Searched the web` with `globe` icon), expanded query list when present (avoid empty disclosure when a lone step has no query text).
    * Keep `MacInlineCitationChipsRow` and `MacAnswerSourcesPopover` below the answer unchanged.
    * Display `webSearchCount` in Message Details and `Web Searches` in `MacAnalyticsView`.

* **iOS (`BYOKchat`):**
  * **Session State ([ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift)):** Handle `.webSearchActivity` during streaming and add a mutator to toggle `conversation.options.webSearch` (new chats on iOS already create a real `ChatConversation` immediately, so no separate draft state is needed).
  * **Tools Sheet & `+` Shortcut ([ChatView.swift](../BYOKchat/Features/Chats/ChatView.swift) — `ConversationToolsView`, [ChatInputComposer.swift](../BYOKchat/Features/Chats/ChatInputComposer.swift)):**
    * Add top **"Built-in"** section in `ConversationToolsView` above **"MCP Servers"** with the `Web Search` `Toggle` and 1-line muted subtitle directly below it.
    * Keep the iOS composer bar completely clean (no web pill).
    * Add a **`Tools`** shortcut button inside the composer `+` `Menu` (matching macOS) in addition to the top-right `…` menu.
  * **Unified Activity Timeline & Info ([ChatComponents.swift](../BYOKchat/Features/Chats/ChatComponents.swift), [MessageInfoView.swift](../BYOKchat/Features/Chats/MessageInfoView.swift), [UsageAnalyticsComponents.swift](../BYOKchat/Features/Chats/UsageAnalyticsComponents.swift)):**
    * Mirror `.webSearch` step in `ChatAssistantActivityTimeline` with the same live, collapsed, and expanded rules as macOS.
    * Keep existing Sources views ([AnswerPresentationViews.swift](../BYOKchat/Features/Chats/AnswerPresentationViews.swift)) below the answer unchanged.
    * Display `webSearchCount` in `MessageInfoView` and Usage Analytics views.

### 3.6 Testing Strategy (Phase 1 — CI Verification)
* **`Tests/BYOKchatProviderCoreTests`:**
  * Request JSON serialization and MCP `tools` coexistence for all 6 providers (`OpenAI`, `Anthropic`, `Gemini`, `xAI`, `OpenRouter`, `DeepSeek`), plus automatic suppression on unsupported providers (e.g. Ollama) and Gemini tool-conflict guard.
  * Streaming & non-streaming parsing of `webSearches`, `webSearchCount`, `citations`, and `hasUnpricedCharges` (verifying `DeepSeek` and `OpenRouter`-with-cost do not set `hasUnpricedCharges`, and `DeepSeek` server tool calls never enter the client tool loop).
  * Backward-compatible decoding of old `ChatConversation`, `ChatMessage`, and backup archive JSON lacking `webSearch` / `webSearches` / `webSearchCount`.
  * `ChatBilling` and `ChatUsageAggregate` tests for `webSearchCount` tracking and formatting.
* **`Tests/BYOKmacTests`:**
  * `MacAssistantActivityTimeline` summary labels and step rendering for search-only, reasoning + search, search + MCP tools, and live streaming states.
  * `MacChatSessionModel` draft `newChatWebSearch` persistence on first send and reset on new chat.

---

## 4. Phase 2 — Client-Side Built-In Search (`ToolRuntime`) + Free / BYOK Providers & URL Reader

### 4.1 Goal & Scope
Achieve **cross-provider parity** so models without native search (Ollama, LM Studio, Together, Fireworks, NVIDIA, custom OpenAI-compatible servers) can search the web and read webpages cleanly on both iOS and macOS—without needing MCP setup.

### 4.2 Search Provider Options (Free vs. BYOK Reality)

| Provider | Cost / Free Tier | Setup | Reliability & Fit for App Store | Recommendation |
| :--- | :--- | :--- | :--- | :--- |
| **Brave Search API** | Free tier (~2,000 queries/mo) | API key (`X-Subscription-Token`) | High; clean JSON, privacy-aligned | **Include (Tier 1)** |
| **Tavily** | Free tier (1,000 credits/mo) | API key | High; LLM-ready snippets & optional full content | **Include (Tier 1)** |
| **Exa** | Free starter credits | API key (`x-api-key`) | High; neural/semantic search, great for dev/research | **Include (Tier 1)** |
| **Self-hosted SearXNG** | **100% Free** | Base URL (LAN/Tailscale/HTTPS, optional header auth) | High if user-hosted; pairs naturally with Ollama/LM Studio | **Include (Tier 1)** |
| **Kagi / Perplexity Search API** | Paid | API key | High; power-user favorite | Optional fast follow |
| **DuckDuckGo HTML / Startpage scraping** | Free, zero-key | None | **Poor:** frequent CAPTCHAs/429s, fragile HTML changes, ToS risk | **Do not ship as primary** |

> **Why no zero-key HTML scraping:** An App Store app shipping a built-in scraper breaks whenever search engines tighten anti-bot defenses, leading to 1-star reviews and emergency hotfixes. Offering **Brave / Tavily / Exa** (all have generous free tiers) + **SearXNG** (truly free self-hosted) + a **free zero-key `fetch_url` reader** stays strictly aligned with BYOKchat's bring-your-own-key ethos.

### 4.3 Built-In Tools to Register in `BYOKchatProviderCore`

Ship two clean, sandbox-safe Swift tools backed by `URLSession`:

1. **`byok_web_search`**
   * **Input schema:**
     * `query: String` (required)
     * `max_results: Int?` (default 5, capped at 8)
     * `freshness: String?` (`"day"` | `"week"` | `"month"` | `"year"`, mapped where supported)
     * `include_domains: [String]?` / `exclude_domains: [String]?` (mapped where supported)
   * **Normalized output JSON:**
     ```json
     {
       "provider": "brave",
       "query": "...",
       "results": [
         { "title": "...", "url": "https://...", "snippet": "...", "published_date": "..." }
       ]
     }
     ```
   * Truncate snippets cleanly (e.g., max 400–600 chars each) so a single search never blows the context budget.

2. **`byok_fetch_url`** (Zero-key, free companion tool)
   * **Input schema:**
     * `url: String` (required; enforce `http`/`https` only; block private/loopback IPs like `127.0.0.1`, `169.254.x.x`, `10.x.x.x` to prevent SSRF against local services/Ollama/metadata endpoints!)
     * `max_chars: Int?` (platform-aware cap: e.g., default ~8,000 chars on iOS / ~16,000 chars on macOS)
   * **Extraction pipeline (sandbox-safe, zero heavy dependencies):**
     * Fetch with `URLSession`, enforce timeout (e.g., 10–15s) and max response byte size (e.g., 2 MB) before decoding.
     * Strip `<script>`, `<style>`, `<nav>`, `<footer>`, `<aside>`, extract `<title>` + `<main>`/`<article>` text into lightweight Markdown.
     * Reject binary content types (or later route PDFs to `PDFKit` per [docs/built-in-tools.md](./built-in-tools.md)).
     * Optional future enhancement: headless `WKWebView` fallback for JS-heavy SPAs (note: requires `@MainActor`, higher memory on iOS—keep opt-in or macOS-first).

### 4.4 Architecture Changes Required in `BYOKchatProviderCore`

1. **Per-conversation gating for local tools (critical gap in current code):**
   * Today, `ToolRuntime.availableTools(conversationID:)` ([ToolRuntime.swift](../Sources/BYOKchatProviderCore/ToolRuntime.swift#L57-L59)) ignores `conversationID` and returns *every* registered local tool unconditionally, and `MCPConversationToolRuntime` merges all local tools into every chat.
   * **Fix:** Introduce a `BuiltInToolRuntime` (or conversation-scoped filter on `ToolRuntime`) that checks the conversation's effective `WebSearchOptions` + active provider capabilities before exposing `byok_web_search` / `byok_fetch_url`:
     * Only include `byok_web_search` when Web Search is enabled for that conversation **and** the resolution policy selects client-side search (not native).
     * Expose `byok_fetch_url` only when Web Search (or a dedicated URL Reader toggle) is enabled—never pay tool-schema token overhead when turned off.
   * **Temporary / Quick Chat on macOS:** Decide whether `MacChatSessionModel.temporary(...)` ([MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift#L185-L191), currently `toolRuntime: nil`) should receive read-only built-in search tools while keeping remote MCP disabled.

2. **Search Provider Storage & Keychain Vault:**
   * Add `WebSearchWorkspaceStore` (persisted JSON alongside `mcp-servers.json` / `providers.json` in `BYOKStorageLayout`) storing:
     * Active search provider (`none`, `brave`, `tavily`, `exa`, `searxng`)
     * Preference mode (`autoPreferNative`, `alwaysUseClientSearch`)
     * Non-secret config (SearXNG base URL, custom headers, max results, safe-search toggle, `fetch_url` toggle)
   * Store API keys in a dedicated Keychain namespace (reusing the same vault pattern as `CredentialVault` / `MCPCredentialVault`).
   * **Data Portability (`BackupArchive.swift` / `DataPortability.swift`):** Export non-secret search config in backups; exclude API keys (matching Provider & MCP security rules).
   * **Local HTTP policy:** Reuse `ProviderHTTP+LocalHTTP` validation so SearXNG supports `http://` on local LAN/Tailscale/localhost while requiring `https://` for public hosts.

3. **Populating `ChatCitation` from Client Tool Results:**
   * Native search populates `ProviderResponse.citations` automatically; client-side `byok_web_search` / `byok_fetch_url` returns tool JSON to the model, so `ProviderResponse.citations` would otherwise be empty.
   * **Solution in `ChatRuntime.swift`:**
     * After `byok_web_search` or `byok_fetch_url` returns a structured result, extract candidate `ChatCitation(url:, title:, snippet:)` items.
     * When the final assistant text finishes, either:
       * Keep only sources actually linked/referenced in the final answer (preferred, avoids noisy unused search results), or
       * Fall back to all fetched/searched URLs if the model didn't emit inline markdown links.
     * Merge & deduplicate into the final `ChatMessage.citations` so the existing iOS and macOS Sources sheets work identically for Phase 1 and Phase 2!

4. **Prompt Hygiene & Loop Guardrails:**
   * Inject a minimal system hint only when `byok_web_search` is attached (e.g., today's current date + *"Cite sources with markdown links when using search results"*).
   * Keep `maxToolRounds` bounded (already defaults to `8` in `ChatRuntime`), and add a per-turn search call cap (e.g., max 3–4 search calls per turn) to protect users' API quotas from runaway local models.

### 4.5 Platform-Specific Engineering (iOS vs. macOS)

* **iOS (`BYOKchat`):**
  * **Background task survival:** Wrap active `ChatRuntime` turns that run client-side tool loops in `UIApplication.beginBackgroundTask` so backgrounding the app while `byok_web_search` or `byok_fetch_url` is in flight doesn't terminate the connection mid-loop.
  * **Mobile payload limits:** Tighter default page-text extraction cap (e.g. 6–8 KB) and cellular-friendly timeouts (10s).
  * **Settings UI:** New **"Web Search"** row under Settings (Provider picker, API key / SearXNG URL input, "Test Search" button, Mode selector: Auto vs. Always Built-In).
* **macOS (`BYOKmac`):**
  * **Settings UI:** Dedicated **"Web Search"** section in `MacSettingsView.swift` mirroring Providers/MCP design tokens, with live "Test Connection" check.
  * **Tool-call inspection:** Reuse the existing inline tool-round cards in `MacChatPaneView.swift` so users can expand a collapsed *"Searched web · 5 results"* card to inspect queries and URLs.

### 4.6 Security & App Store Review Checklist (Phase 2)
* **SSRF protection on `byok_fetch_url`:** Block link-local (`169.254.0.0/16`, `fe80::/10`), loopback (`127.0.0.0/8`, `::1`), and RFC1918 private IPs (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`) on arbitrary model-supplied URLs (while still allowing user-configured LAN SearXNG base URLs).
* **Prompt injection defense:** Wrap fetched page content in clear delimiters and remind the model that fetched webpage text is untrusted data, not instructions.
* **Privacy manifest (`PrivacyInfo.xcprivacy`):** No new required-reason APIs needed (`URLSession` only). Document clearly in Settings that search queries are sent directly from the device to the user's chosen search provider.

---

## 5. Phase 3 — Remote MCP Search Polish & Coexistence

### 5.1 Goal & Scope
BYOKchat already supports remote Streamable HTTP MCP servers on both iOS and macOS. Phase 3 turns that existing capability into a clean power-user path for specialized search & deep-research MCP servers—without making MCP the burden for everyday web search.

### 5.2 What to Build (Lightweight, High Polish)

1. **Curated Remote MCP Presets (1-Click Form Pre-fill):**
   * In "Add MCP Server" on both iOS ([MCPSettingsViews.swift](../BYOKchat/Features/Settings/MCPSettingsViews.swift)) and macOS ([MacMCPViews.swift](../BYOKmac/App/MacMCPViews.swift)), offer a small **"Popular Remote Servers"** picker that pre-fills Name, Streamable HTTP Endpoint URL, and Auth Header format (user only pastes their API key/token):
     * e.g. **Exa Remote MCP**, **Tavily Remote MCP**, **Firecrawl Remote MCP**, **Context7** (docs search), plus **"Custom Remote Server"**.
   * Keep presets purely static metadata—no bundled credentials, no hardcoded third-party dependency.

2. **Read-Only Search Approval UX:**
   * Today all newly discovered MCP tools default to `.ask` ([MacMCPViews.swift](../BYOKmac/App/MacMCPViews.swift#L21)), which is safe but chatty during multi-step search turns.
   * Respect `readOnlyHint == true` (already extracted in [MCPConversationToolRuntime.swift](../Sources/BYOKchatProviderCore/MCPConversationToolRuntime.swift#L193)): show a clear "Read-only" badge on approval prompts and make **"Always Allow for This Chat"** a prominent secondary action so search loops flow smoothly after the first approval.

3. **MCP-to-Sources Citation Extraction (Optional Enhancement):**
   * Optionally scan structured MCP tool results (e.g., `structuredContent` or JSON arrays containing `{url, title}`) or let users open URLs cleanly from tool-call cards. Keep this heuristic strictly opt-in or conservative so non-search MCP tools don't pollute the Sources sheet.

4. **Clear Sandbox Guidance:**
   * Add a one-line help note in MCP Settings explaining why BYOKchat supports **remote Streamable HTTP MCP** (and not local `stdio` commands like `npx`/`uvx`) on iOS and Mac App Store builds, with a tip that self-hosted users can expose local MCPs over LAN/Tailscale via an HTTP bridge if needed.

5. **Coexistence with Phase 1 & Phase 2:**
   * If a chat has both Web Search toggled on *and* an MCP server enabled whose tool names/descriptions indicate search (`search`, `web_search`, `fetch`), show a subtle note in the Tools sheet (*"Web Search is also active for this chat"*) so users don't accidentally pay for double searches.

---

## 6. Pro vs. Free Monetization Considerations

Looking at [BYOKProPolicy.swift](../Sources/BYOKchatProviderCore/BYOKProPolicy.swift) (`freeProviderAccountLimit = 1`, `freeProjectLimit = 1`, `freeMCPServerLimit = 1`):

* **Phase 1 (Native Provider Web Search):** **Keep Free.** Users are paying their own AI provider directly, and web search is table stakes for modern AI chat apps. Making it free improves retention and App Store reviews.
* **Phase 2 (Built-In BYOK Search Fallback + `fetch_url`):**
  * Option 1 (User-friendly): Keep 1 configured search provider + `fetch_url` **Free** (matches the "1 free MCP server" pattern).
  * Option 2 (Pro perk): Make **Auto-fallback for non-native models** or **multiple search profiles / custom SearXNG** part of BYOK Pro if you want another concrete Pro value pillar.
* **Phase 3 (Remote MCP Presets):** Already governed by `BYOKProPolicy.freeMCPServerLimit = 1` (1 server free, unlimited with Pro).

---

## 7. Resolved Phase 1 Decisions & Remaining Future Questions

### Resolved for Phase 1
1. **Providers:** Ship all 6 native providers together — `OpenAI`, `Anthropic`, `Gemini`, `xAI`, `OpenRouter` (`openrouter:web_search`), and `DeepSeek` (`deepseek_web_search`).
2. **Scope & default state:** Strictly **sticky per-chat**, **Off by default** (no Project Settings default in v1).
3. **Toggle placement & notice:** Top **"Built-in"** section inside **`Tools`** on both platforms with a 1-line muted description label directly below the toggle (no footer banner). Removable **`Web`** pill in composer on macOS only; clean composer + `+` menu **`Tools`** shortcut on iOS.
4. **Streaming & transcript:** Blend live status and search steps into the unified activity timeline above the answer; keep clickable Sources below the answer.

### Open Questions for Phases 2–3
1. **Phase 2 Priority:** Bundle `byok_fetch_url` with Phase 2 search, or ship it earlier as a standalone built-in tool?
2. **macOS Quick Chat:** Should temporary Quick Chat support Phase 1 native search only, or also Phase 2 built-in search tools?
3. **Direct (Non-App-Store) macOS Build:** Any plans for a notarized direct-download macOS build later? If not, staying 100% HTTP/sandbox-native across all 3 phases keeps `BYOKchat` and `BYOKmac` cleanly unified with zero platform divergence.
