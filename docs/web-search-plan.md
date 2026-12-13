# Web Search Support Plan (iOS & macOS)

> **Status:** Proposal / Design Draft — not yet implemented.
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
| **Phase 1** | **Native provider web search** (server-side) | OpenAI, Anthropic, Gemini, xAI, OpenRouter | **Zero** (uses existing provider API key) | Highest ROI; single-toggle search with native citations already rendered |
| **Phase 2** | **Built-in client tools** (`web_search` + `fetch_url`) via `ToolRuntime` | Any tool-capable model (DeepSeek, Ollama, LM Studio, Groq, Together, custom OpenAI-compatible, etc.) | Optional BYOK search key (Brave, Tavily, Exa) or self-hosted SearXNG; zero setup for `fetch_url` | Cross-provider parity, local/privacy-friendly search, direct URL reading |
| **Phase 3** | **Remote MCP search polish & coexistence** | Any tool-capable model via Streamable HTTP MCP | 1-click preset + server API key/token | Power-user extensibility (Exa/Tavily/Firecrawl/custom MCP) without colliding with Phase 1/2 |

### Unified Resolution Policy (When Phases 1–3 All Exist)

When the user turns on the single **"Web Search"** toggle in a chat:

1. **Auto (Recommended Default):**
   * If the active provider + model supports **native server-side web search**, use Phase 1 native search.
   * Otherwise, if the model supports tool calling (`capabilities[.tools] != .unsupported`) and the user has configured a **built-in search provider** (Phase 2), expose the local `web_search` tool for that turn.
   * Otherwise, disable/explain the toggle cleanly (e.g., *"Configure a search provider in Settings to search with DeepSeek / Ollama"*).
2. **Override Option (Phase 2+):** Allow users in Settings to choose **Auto (Prefer Native)** vs. **Always Use Configured Search Provider** (useful for users who want consistent Brave/SearXNG privacy or want to avoid OpenAI/Anthropic per-search fees).
3. **Coexistence with MCP (Phase 3):** If a user manually enables an MCP server that provides search tools *and* toggles native/built-in web search on, surface a subtle non-blocking hint in the Tools popover rather than silently disabling either.

---

## 3. Phase 1 — Native Provider Web Search (Server-Side)

### 3.1 Goal & Scope
Give users a one-tap **Web Search** toggle in chat (and optionally project defaults) that works out of the box with their existing OpenAI, Anthropic, Gemini, xAI, and OpenRouter keys—reusing the existing citation parser and Sources UI.

### 3.2 Core Data Model & Capabilities (`BYOKchatProviderCore`)

1. **Request options ([ProviderTypes.swift](../Sources/BYOKchatProviderCore/ProviderTypes.swift)):**
   Add an optional `webSearch: WebSearchOptions?` property to `ProviderRequestOptions` (optional so existing conversation shards and backup archives decode cleanly without bumping `ConversationShardRecord.currentSchemaVersion`):
   ```swift
   public enum WebSearchContextSize: String, Codable, Sendable, CaseIterable {
     case low, medium, high
   }

   public struct WebSearchOptions: Codable, Sendable, Equatable {
     public var enabled: Bool
     public var searchContextSize: WebSearchContextSize? // optional; provider default when nil
     public var maxUses: Int?                            // optional; e.g. Anthropic max_uses
   }
   ```
   *(Keep v1 UI as a simple on/off toggle; expose `searchContextSize` / `maxUses` only in Chat Settings or defer until needed.)*

2. **Model capabilities ([ModelCapabilities.swift](../Sources/BYOKchatProviderCore/ModelCapabilities.swift)):**
   * Add `.webSearch` to `ModelCapability` (or a dedicated `ModelWebSearchSupport` enum: `.unsupported`, `.native`, `.alwaysOn` for models like Perplexity Sonar or OpenRouter `:online` variants).
   * Resolve support conservatively per `ProviderKind` + model family in `ModelCapabilityResolver`:
     * **OpenAI (`.openai`):** Supported on Responses API chat/reasoning models that support `web_search` (exclude image-only, audio-only, or legacy models that reject the tool).
     * **Anthropic (`.anthropic`):** Supported on Claude 3.5 / 3.7 / 4.x models supporting `web_search_20250305`.
     * **Gemini (`.gemini`):** Supported on Gemini 2.0 / 2.5 / 3.x text models supporting `google_search`.
     * **xAI (`.xAI`):** Supported on Grok models exposed via `/v1/responses`.
     * **OpenRouter (`.openRouter`):** Supported broadly via `plugins: [{"id": "web"}]`.
     * **All other providers:** `.unsupported` in Phase 1 (unlocked in Phase 2 via fallback).

3. **Streaming activity feedback (`ProviderStreamEvent` & `ChatRuntimeEvent`):**
   * Currently `ProviderStreamEvent` only emits `.textDelta`, `.reasoningDelta`, `.usage`, and `.completed`.
   * During native web search, providers pause text generation for 2–10 seconds while searching. Add a lightweight status event (e.g., `ProviderStreamEvent.status(.searchingWeb(query: String?))`) so both iOS and macOS can display *"Searching the web…"* instead of an idle spinner:
     * **OpenAI / xAI Responses SSE:** `response.web_search_call.in_progress`, `response.web_search_call.searching`, `response.web_search_call.completed`.
     * **Anthropic Messages SSE:** `content_block_start` where `content_block.type == "server_tool_use"` and `name == "web_search"`.
     * **Gemini SSE:** `groundingMetadata.webSearchQueries` arriving on chunks.

### 3.3 Provider Adapter Wire Details

| Adapter | Request Serialization When `webSearch?.enabled == true` | Billing & Edge Cases to Handle |
| :--- | :--- | :--- |
| **`OpenAIResponsesAdapter`** | Append `{"type": "web_search"}` (plus optional `search_context_size`) to `body["tools"]`. Keep existing `function` tools in the same array. | Detect `web_search_call` items in `response.output` and set `usage.hasUnpricedCharges = true` so estimated USD cost is clearly marked partial (OpenAI bills search separately from tokens). |
| **`AnthropicMessagesAdapter`** | Append `{"type": "web_search_20250305", "name": "web_search"}` (plus optional `max_uses`) to `body["tools"]`. | Preserve Anthropic's prompt-cache breakpoint limit (<= 3 markers; put `cache_control` on the last *function* tool or verify server tool cache behavior). `server_tool_use` already sets `hasUnpricedCharges = true`. Handle `stop_reason == "pause_turn"` cleanly if Anthropic pauses mid-search loop. |
| **`GeminiGenerateContentAdapter`** | Append `{"google_search": {}}` to `body["tools"]`. | **Important edge case:** Older Gemini models reject requests that combine `google_search` and `functionDeclarations` in the same `tools` array. Gate combining MCP/client tools with `google_search` by model family, or show an inline note / fallback if both are enabled on an incompatible model. Set `usage.hasUnpricedCharges = true` when `groundingMetadata.webSearchQueries` is non-empty. |
| **`XAIResponsesAdapter`** | Append `{"type": "web_search"}` to `body["tools"]` (optionally expose an xAI-specific `x_search` toggle later, not in v1). | Detect `web_search_call` items in `output` and set `usage.hasUnpricedCharges = true`. |
| **`OpenAICompatibleAdapter+Support`** (`.openRouter`) | Add `body["plugins"] = .array([.object(["id": .string("web")])])` (avoid mutating the stored `modelID` with `:online` so model pricing lookup and catalog matching keep working). | OpenRouter reports actual total cost in `usage.cost` when available; if absent, mark `hasUnpricedCharges = true`. |

### 3.4 Billing, Telemetry & Persistence
* **Billing (`UsageBilling.swift`):** Already handles `hasUnpricedCharges == true` by marking spend as lower-bound/partial and displaying `"additional provider charges"` in message details—ensure all 5 adapters set this flag whenever native search actually executes (not merely when enabled, if the provider reports whether search ran).
* **Telemetry:** Add `web_search_mode` (`"off"` / `"native"` / `"local"`) and `citation_count` attributes on `ChatRuntimeTelemetry` turn events (no query text logged, preserving `TelemetryPrivacy`).
* **Project inheritance (optional in Phase 1):** Allow `ChatProject` ([ProjectWorkspace.swift](../Sources/BYOKchatProviderCore/ProjectWorkspace.swift)) to store a default `webSearchEnabled: Bool?` (optional field, backward-compatible with `projects-v1.json`) so Research projects start with Web Search on automatically.

### 3.5 UI / UX — iOS & macOS

* **iOS (`BYOKchat`):**
  * Add a compact globe icon toggle button in [ChatInputComposer.swift](../BYOKchat/Features/Chats/ChatInputComposer.swift) and [NewChatInputComposer.swift](../BYOKchat/Features/Chats/NewChatInputComposer.swift) (accent-highlighted when active, dimmed/hidden or showing an explanatory popover when the selected model doesn't support it).
  * Show a single-line live status pill (*"Searching the web…"*) above the streaming message while waiting for text tokens.
  * Reuse existing Sources pills / sheet in [AnswerPresentationViews.swift](../BYOKchat/Features/Chats/AnswerPresentationViews.swift).
* **macOS (`BYOKmac`):**
  * Add a matching globe toggle in the composer toolbar of [MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift) (and optionally Quick Chat in `MacQuickChatView.swift`—note that temporary Quick Chat still passes `ProviderRequestOptions`, so Phase 1 native search works there even though `toolRuntime` is `nil`).
  * Show inline *"Searching the web…"* status in live message presentation (`MacLiveMessagePresentation.swift`).
  * Reuse `MacAnswerSourcesPopover` ([MacAnswerSourcesSheet.swift](../BYOKmac/App/MacAnswerSourcesSheet.swift)).
* **Discoverability & Cost Transparency:**
  * First time a user toggles Web Search on for a paid native provider, show a brief one-time inline footnote: *"Uses [Provider]'s built-in web search. Provider search fees may apply."*

### 3.6 Testing Strategy (Phase 1)
* Unit tests in `Tests/BYOKchatProviderCoreTests` for each of the 5 adapters:
  * Request JSON serialization with `webSearch.enabled == true` vs `false` vs `nil`.
  * Coexistence with client `tools` (including Anthropic cache breakpoints and Gemini compatibility guard).
  * Streaming status event emission + `hasUnpricedCharges` flagging + citation deduplication.
  * Backward-compatible decoding of old `ChatConversation` JSON lacking `options.webSearch`.

---

## 4. Phase 2 — Client-Side Built-In Search (`ToolRuntime`) + Free / BYOK Providers & URL Reader

### 4.1 Goal & Scope
Achieve **cross-provider parity** so models without native search (DeepSeek, Ollama, LM Studio, Groq, Fireworks, Together, NVIDIA, custom OpenAI-compatible servers) can search the web and read webpages cleanly on both iOS and macOS—without needing MCP setup.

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

## 7. Open Questions to Decide Before Implementing

1. **Phase 1 Scope:** Ship all 5 native providers (`OpenAI`, `Anthropic`, `Gemini`, `xAI`, `OpenRouter`) together, or start with `OpenAI + Anthropic + Gemini` first?
2. **Gemini + MCP Tools Conflict:** When a user enables both Gemini native `google_search` and MCP tools on a Gemini model that rejects combining them, should BYOKchat (a) disable native search with a tooltip when MCP tools are active, (b) route search through Phase 2 client tools if configured, or (c) surface a clear inline warning?
3. **Default Toggle State:** Should Web Search default to **Off** per new chat (saves user API search fees and latency—recommended), with an optional global/project preference to default **On**?
4. **Phase 2 Priority:** Do you want `byok_fetch_url` bundled with Phase 2 search, or shipped even earlier as a standalone free built-in tool alongside Phase 1?
5. **macOS Quick Chat:** Should temporary Quick Chat support Phase 1 native search only, or also Phase 2 built-in search tools?
6. **Direct (Non-App-Store) macOS Build:** Any plans for a notarized direct-download macOS build later? If not, staying 100% HTTP/sandbox-native across all 3 phases keeps `BYOKchat` and `BYOKmac` cleanly unified with zero platform divergence.
