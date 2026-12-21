# Prompt Caching & Message Envelope Review

> **Scope:** `Sources/BYOKchatProviderCore` (shared across iOS `BYOKchat` and macOS `BYOKmac`)
> **Date:** 2026-12-21
> **Overall Assessment:** **Strong (~85–90% optimal)** — prefix stability, deterministic serialization, and rolling breakpoints are already in place, with a few targeted provider-adapter gaps worth closing later.

---

## 1. Message Envelope & Date/Timezone Injection Position

The local date + timezone line is injected at the **end of the single `role: .system` message** (`messages[0]`), after the conversation's system prompt and saved user memories, separated by `\n\n`.

### Full Outbound Request Envelope (Cache Prefix Order: Static → Dynamic)

```text
+=================================================================================+
| HTTP REQUEST ENVELOPE (serialized with JSONEncoder.providerEncoder .sortedKeys) |
+=================================================================================+
| Headers:                                                                        |
|   Authorization / x-api-key / Content-Type / Accept (text/event-stream)         |
|   [GAP] xAI: x-grok-conv-id NOT currently set                                   |
+---------------------------------------------------------------------------------+
| Body Metadata & Routing:                                                        |
|   model, stream, max_tokens / max_output_tokens, temperature, top_p             |
|   reasoning / thinking / output_config                                          |
|   prompt_cache_key: "byokchat:<convID>"   (OpenAI Responses only)               |
+---------------------------------------------------------------------------------+
| [PREFIX ZONE 1 — TOOLS]  (deterministically sorted by tool name)                |
|   tools: [                                                                      |
|     { built-in tools: fetch_url, run_js, memory, past_chat_search... },         |
|     { enabled MCP server tools... }   <-- Anthropic BP #1 (ephemeral)           |
|     { web_search_20250305 }           <-- [GAP] appended AFTER Anthropic BP #1  |
|   ]                                                                             |
+---------------------------------------------------------------------------------+
| [PREFIX ZONE 2 — SYSTEM]  (frozen once per turn across tool continuation loops) |
|   system / systemInstruction / messages[0] (role: "system"):                    |
|     1. conversation.systemPrompt                  (if non-empty)                |
|        "\n\n"                                                                   |
|     2. Saved user memories                        (if memory on & non-empty)    |
|        "Saved user memories (...):\n- [id] ..."                                 |
|        "\n\n"                                                                   |
|     3. >>> DATE + TIMEZONE INJECTED HERE <<<      (if feature flag enabled)     |
|      "Current local date: Monday, December 21, 2026 (Asia/Ho_Chi_Minh, UTC+7)." |
|                                       <-- Anthropic BP #2 / OpenRouter BP #1    |
+---------------------------------------------------------------------------------+
| [PREFIX ZONE 3 — CONVERSATION HISTORY]  (oldest turns dropped first on budget)  |
|   messages[1..k] / input[1..k] / contents[0..k-1]:                              |
|     - role: "user"       (text + hydrated attachments)                          |
|     - role: "assistant"  (text + optional reasoning/continuation + tool_calls)  |
|     - role: "tool"       (tool_results / function_call_output)                  |
|     - role: "assistant"  (final reply)                                          |
+---------------------------------------------------------------------------------+
| [DYNAMIC TAIL — CURRENT TURN]  (never dropped; becomes cached prefix next turn) |
|   messages[n]:     role: "user" (new prompt + attachments)                      |
|   messages[n+1..]: requiredTailMessages (only during multi-round tool loops)    |
|                    - role: "assistant" (tool_calls)                             |
|                    - role: "tool"      (tool_results)                           |
|                                       <-- Anthropic BP #3 (last cacheable block)|
|                                       <-- OpenRouter BP #2 (last user/asst text)|
+=================================================================================+
```

### `ProviderRequest.messages` Tree Layout

```text
ProviderRequest
├── model, options, tools, promptCacheKey
└── messages: [ProviderMessage]
    │
    ├── [0] role: .system   ◄── always first (omitted only if all 3 parts below are empty)
    │   ┌─────────────────────────────────────────────────────────────────────────┐
    │   │ 1. conversation.systemPrompt                  (if non-empty)            │
    │   │                                                                         │
    │   │    "\n\n"                                                               │
    │   │                                                                         │
    │   │ 2. Saved user memories                        (if memory on & non-empty)│
    │   │    "Saved user memories (...):\n- [id] ..."                             │
    │   │                                                                         │
    │   │    "\n\n"                                                               │
    │   │                                                                         │
    │   │ 3. >>> DATE + TIMEZONE INJECTED HERE <<<      (if feature flag enabled) │
    │   │    "Current local date: Monday, December 21, 2026 (Asia/Ho_Chi_Minh, UTC+7)."
    │   └─────────────────────────────────────────────────────────────────────────┘
    │
    ├── [1..k] Selected history turns (oldest dropped first if over context budget)
    │   ├── role: .user       (content + attachments)
    │   ├── role: .assistant  (optional tool rounds: text / reasoning / toolCalls)
    │   ├── role: .tool       (toolResults)
    │   └── role: .assistant  (final reply)
    │
    ├── [n] Latest turn
    │   └── role: .user       (current user message + attachments; never dropped)
    │
    └── [n+1..] requiredTailMessages (only during active multi-round tool loops)
        ├── role: .assistant  (toolCalls)
        └── role: .tool       (toolResults)
```

### Wire Placement of `messages[0]` (`.system`) by Provider

```text
messages[0] (.system, containing date + timezone at its tail)
   │
   ├──► OpenAI Chat Completions / Compatible ─► body.messages[0]  { role: "system", content: "..." }
   ├──► OpenAI Responses & xAI Responses     ─► body.input[0]     { type: "message", role: "system", content: [{ type: "input_text", text: "..." }] }
   ├──► Anthropic Messages                   ─► body.system[0]    { type: "text", text: "...", cache_control: { type: "ephemeral" } }
   └──► Gemini GenerateContent               ─► body.systemInstruction.parts[0]  { text: "..." }
```

### Date Format Rules
- **Source:** `Sources/BYOKchatProviderCore/ChatContextBuilder.swift` (`currentDateContextLine`, lines 74–108; `build`, lines 137–147)
- **Feature flag:** `Sources/BYOKchatProviderCore/BYOKFeatureFlags.swift` (`injectCurrentDateContext`, on by default on both iOS and macOS unless `-DBYOK_DISABLE_DATE_CONTEXT` is defined)
- **Format:**
  - Named timezone: `Current local date: EEEE, MMMM d, yyyy (<IANA_ID>, UTC±H[:MM]).`
  - Generic UTC: `Current local date: EEEE, MMMM d, yyyy (UTC).`
  - Clock time (`HH:mm:ss`) is intentionally omitted so prompt caching stays stable throughout the calendar day.

---

## 2. Provider Prompt Cache TTLs & Mechanics

| Provider | Default TTL | Extended TTL | Mechanism | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Anthropic (Claude)** | **5 min** (resets on each hit) | **1 hour** (opt-in `ttl: "1h"`, 2× write vs 1.25× for 5m) | Explicit (`cache_control`, max 4 breakpoints) | Minimum ~1,024–4,096 tokens depending on model |
| **OpenAI** | **5–10 min** in-memory (up to ~30–60 min on newer/off-peak tiers) | **12–24 hours** (supported models via retention option) | Automatic prefix match (≥1,024 tokens) | `prompt_cache_key` improves routing affinity |
| **Google Gemini** | **Implicit:** best-effort (minutes to hours, up to 24h) / **Explicit:** **1 hour** | Explicit API allows custom TTL (paid hourly storage) | Automatic implicit, or separate explicit cache API | BYOKchat uses implicit caching |
| **xAI (Grok)** | Best-effort (minutes to hours, cluster-dependent) | None published | Automatic prefix match | `x-grok-conv-id` header pins a chat to one backend node |
| **DeepSeek** | **Hours to days** (disk-backed KV cache) | Automatic | Automatic prefix match | Free writes, discounted hits |
| **OpenRouter** | Inherits upstream provider TTL (e.g. 5m for Anthropic) | Upstream-dependent | Explicit `cache_control` required for Anthropic & Gemini routes | — |

---

## 3. What Is Already Working Well

1. **Per-turn frozen dynamic system context**
   - `Sources/BYOKchatProviderCore/ChatRuntime.swift` (lines 326–343, 768–780) computes `turnDateContext` and `turnMemoryContext` **once per turn** and reuses them across all tool-call continuation rounds. Even if a turn spans midnight or a tool mutates saved memories mid-turn, the `system` prefix stays byte-identical across tool rounds.
2. **Deterministic JSON serialization & tool ordering**
   - `Sources/BYOKchatProviderCore/JSONValue.swift` (lines 54–60): `JSONEncoder.providerEncoder` configures `.sortedKeys`, eliminating non-deterministic Swift `Dictionary` key order in schemas, tool calls, and request bodies.
   - `Sources/BYOKchatProviderCore/BuiltInTools.swift` (lines 202–204) and `Sources/BYOKchatProviderCore/MCPConversationToolRuntime.swift` (lines 50–76) sort built-in and MCP tool definitions deterministically.
3. **Rolling Anthropic cache breakpoints**
   - `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift` (lines 711–836) places up to 3 `ephemeral` breakpoints (staying under Anthropic's 4-breakpoint limit):
     1. Last client tool definition in `tools`
     2. `system[0]`
     3. Last cacheable content block in `messages` (skipping `thinking`, `redacted_thinking`, and empty `text` blocks)
4. **OpenAI cache routing affinity**
   - `Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift` (lines 352–357) forwards `prompt_cache_key` derived deterministically from `conversationID` (`ChatRuntime.promptCacheKey(for:)`, lines 959–971).
5. **OpenRouter explicit cache markers**
   - `Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift` (lines 483–545) attaches `cache_control: { type: "ephemeral" }` to the last `system` message and last `user`/`assistant` text message for `anthropic/*` and `google/gemini*` routes.

---

## 4. Gaps & Future Improvements

### Priority 1 — High impact, small change

1. **xAI cache-affinity header (`x-grok-conv-id`) missing**
   - **Location:** `Sources/BYOKchatProviderCore/XAIResponsesAdapter.swift` (lines 75–150, 397–445)
   - **Issue:** `request.promptCacheKey` is ignored. Without `x-grok-conv-id` (or `prompt_cache_key`), sequential turns in the same conversation can route to different Grok backend nodes and miss cache.
   - **Planned fix:** Attach `x-grok-conv-id: <promptCacheKey>` on xAI requests when `request.promptCacheKey` is present.

2. **Anthropic `web_search` tool falls outside the `tools` cache breakpoint**
   - **Location:** `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift` (lines 729–762)
   - **Issue:** `cache_control` is attached to `request.tools[lastToolIndex]`, and `web_search_20250305` is appended afterward without `cache_control`. When both client tools and web search are enabled, `web_search` isn't covered by the tools breakpoint (and when *only* `web_search` is enabled, there is no tools breakpoint at all).
   - **Planned fix:** Apply `cache_control` to the final element of `toolObjects` after optional `web_search` assembly (verify Anthropic accepts `cache_control` on `web_search_20250305`, otherwise fall back to the last client tool).

### Priority 2 — Medium impact

3. **OpenRouter multi-round tool-loop caching**
   - **Location:** `Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift` (lines 519–545)
   - **Issue:** `applyOpenRouterCacheControl` only marks `system` and the last `user`/`assistant` text message. It does not mark the last `tools` entry or `role: "tool"` result messages, so multi-round agentic tool loops routed through OpenRouter → Anthropic don't cache the growing tool-result tail between rounds.
   - **Planned fix:** Verify OpenRouter's `cache_control` schema for `tools` and `tool` messages, then add breakpoints matching `AnthropicMessagesAdapter` (staying within 4 breakpoints).

### Priority 3 — Optional / Trade-off considerations

4. **Prefix invalidation on memory edits or midnight rollover**
   - **Location:** `Sources/BYOKchatProviderCore/ChatContextBuilder.swift` (lines 138–146)
   - **Trade-off:** Because `memoryContext` and `currentDateContext` sit inside `messages[0]` (`system`), editing saved memories or crossing midnight changes `messages[0]` and invalidates the cached prefix for all prior history `[1..k]` on the next turn.
   - **Assessment:** Acceptable today given Anthropic's 5-minute default TTL and low frequency of memory edits/midnight crossings. Revisit only if extended 1h/24h caching is added later (e.g. splitting static `systemPrompt` vs dynamic context blocks, or injecting date/memory deltas closer to the tail).

5. **Extended-TTL options (Anthropic `1h`, OpenAI `prompt_cache_retention`)**
   - **Locations:** `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift` (line 711), `Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift` (lines 352–357)
   - **Trade-off:** Extended TTLs carry higher write surcharges (e.g. Anthropic `1h` is 2× input write vs 1.25× for `5m`), so keeping the current defaults is best for general chat. Only worth exposing later as an opt-in power-user/long-session setting if telemetry shows frequent 5–60 minute pauses on large contexts.
