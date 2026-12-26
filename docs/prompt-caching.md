# Prompt Caching

Official documentation for prompt caching, outbound request prefix ordering, provider-specific cache controls, and cache usage accounting in BYOKchat across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

---

## 1. Outbound Request Envelope & Prefix Ordering

BYOKchat orders every outbound request from **most static → most dynamic** so provider KV-cache prefixes stay byte-identical across turns and multi-round tool loops.

```text
+=================================================================================+
| HTTP REQUEST ENVELOPE (serialized with JSONEncoder.providerEncoder .sortedKeys) |
+=================================================================================+
| Headers:                                                                        |
|   Authorization / x-api-key / x-goog-api-key / Content-Type / Accept            |
+---------------------------------------------------------------------------------+
| Body Metadata & Routing:                                                        |
|   model, stream, max_tokens / max_output_tokens, temperature, top_p             |
|   reasoning / thinking / output_config                                          |
|   prompt_cache_key: "byokchat:<convID>"   (OpenAI Responses)                    |
+---------------------------------------------------------------------------------+
| [PREFIX ZONE 1 — TOOLS]  (deterministically sorted by tool name)                |
|   tools: [                                                                      |
|     { built-in tools: fetch_url, run_js, memory, past_chat_search... },         |
|     { enabled MCP server tools... }   <-- Anthropic BP #1 (ephemeral)           |
|     { web_search_20250305 }           <-- appended after BP #1 on Anthropic     |
|   ]                                                                             |
+---------------------------------------------------------------------------------+
| [PREFIX ZONE 2 — SYSTEM]  (frozen once per turn across tool continuation loops) |
|   system / systemInstruction / messages[0] (role: "system"):                    |
|     1. conversation.systemPrompt                  (if non-empty)                |
|        "\n\n"                                                                   |
|     2. Saved user memories                        (if memory on & non-empty)    |
|        "Saved user memories (...):\n- [id] ..."                                 |
|        "\n\n"                                                                   |
|     3. Local date + timezone                      (if feature flag enabled)     |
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

### Wire Placement of `messages[0]` (`.system`) by Provider

```text
messages[0] (.system, combining systemPrompt + saved memories + local date/timezone)
   │
   ├──► OpenAI Chat Completions / Compatible ─► body.messages[0]  { role: "system", content: "..." }
   ├──► OpenAI Responses & xAI Responses     ─► body.input[0]     { type: "message", role: "system", content: [{ type: "input_text", text: "..." }] }
   ├──► Anthropic Messages                   ─► body.system[0]    { type: "text", text: "...", cache_control: { type: "ephemeral" } }
   └──► Gemini GenerateContent               ─► body.systemInstruction.parts[0]  { text: "..." }
```

---

## 2. Core Cache-Stability Mechanics

1. **Frozen per-turn dynamic system context ([ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift)):**
   - `turnDateContext` and `turnMemoryContext` are computed **once at turn start** and reused unchanged across every tool-call continuation round in that turn, so crossing midnight or mutating saved memories mid-turn does not break the cached prefix between tool rounds.
2. **Cache-safe local date & timezone injection ([ChatContextBuilder.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatContextBuilder.swift), [BYOKFeatureFlags.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BYOKFeatureFlags.swift)):**
   - Controlled by `BYOKFeatureFlags.injectCurrentDateContext` (default `true`; disable via `-DBYOK_DISABLE_DATE_CONTEXT`).
   - Appends only the calendar date and timezone (`Current local date: EEEE, MMMM d, yyyy (<IANA_ID>, UTC±H[:MM]).`, or `(UTC)` for generic UTC) at the end of `messages[0]`—intentionally omitting clock time (`HH:mm:ss`) so the system prefix stays stable all day.
3. **Deterministic serialization & tool ordering:**
   - `JSONEncoder.providerEncoder` ([JSONValue.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/JSONValue.swift)) enables `.sortedKeys` so tool schemas, tool arguments, and request payloads serialize deterministically.
   - [BuiltInTools.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInTools.swift) and [MCPConversationToolRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPConversationToolRuntime.swift) sort tool definitions deterministically by name.

---

## 3. Provider-Specific Implementation & TTLs

| Provider | Caching Mode | What BYOKchat Sends | Typical Provider TTL | Adapter File |
| :--- | :--- | :--- | :--- | :--- |
| **Anthropic (Claude)** | Explicit (`cache_control`) | Up to **3 `ephemeral` breakpoints** (within Anthropic's 4-breakpoint limit): (1) last client tool in `tools`, (2) `system[0]`, (3) last cacheable block in `messages` (skipping `thinking`, `redacted_thinking`, and empty text blocks) | **5 min** default (resets on hit; `1h` opt-in not enabled) | [AnthropicMessagesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift) |
| **OpenAI** | Automatic prefix match (≥1,024 tokens) | Deterministic `prompt_cache_key` derived from `conversationID` (`ChatRuntime.promptCacheKey(for:)`, capped at 64 chars) for routing affinity | **5–10 min** in-memory (up to 30–60 min; 24h retention not enabled) | [OpenAIResponsesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift) |
| **OpenRouter** | Explicit (`cache_control`) for Anthropic & Gemini routes | Attaches `cache_control: { type: "ephemeral" }` to the last `system` message and last `user`/`assistant` text message on `anthropic/*` and `google/gemini*` models | Inherits upstream provider TTL | [OpenAICompatibleAdapter+Support.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift) |
| **Google Gemini** | Implicit prefix match | Stable `systemInstruction` + deterministic tools/history (explicit CachedContent API not used) | Best-effort minutes–hours | [GeminiGenerateContentAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/GeminiGenerateContentAdapter.swift) |
| **DeepSeek** | Automatic prefix match | Stable `messages[0]` + deterministic tools/history | Hours to days (disk-backed KV cache) | [OpenAICompatibleAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter.swift) |
| **xAI (Grok)** | Automatic prefix match | Stable `input[0]` + deterministic tools/history *(does not yet attach `x-grok-conv-id`)* | Best-effort minutes–hours | [XAIResponsesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/XAIResponsesAdapter.swift) |

---

## 4. Usage, Billing & Analytics Accounting

Every provider adapter normalizes reported cache usage onto `ProviderUsage` ([ProviderTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProviderTypes.swift)):

- `cachedInputTokens`: cache-read tokens reported as a **subset of `inputTokens`** across all adapters (`cached_tokens`, `cache_read_input_tokens`, `prompt_cache_hit_tokens`).
- `cacheWriteTokens` (and Anthropic 5m/1h creation breakdown): cache-creation tokens used for accurate pricing when a model defines cache-write rates.
- **Billing & charts:** [UsageBilling.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/UsageBilling.swift) prices cached reads, cache writes, and fresh input separately, and [UsageAnalyticsFormatting.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/UsageAnalyticsFormatting.swift) computes `freshInputTokens`, `cachedInputTokens`, and `cacheHitRate` (`cachedInputTokens / totalInput`) for the iOS and macOS Analytics dashboards.

---

## 5. Known Limitations & Future Improvements

| Priority | Area | Current Limitation |
| :---: | :--- | :--- |
| **P1** | **xAI routing affinity (`x-grok-conv-id`)** | [XAIResponsesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/XAIResponsesAdapter.swift) does not yet forward `request.promptCacheKey` as `x-grok-conv-id`, so sequential turns may route across different backend nodes. |
| **P1** | **Anthropic `web_search` breakpoint coverage** | In [AnthropicMessagesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift), `web_search_20250305` is appended after the last client tool's `cache_control` breakpoint (leaving `web_search` outside the tools breakpoint). |
| **P2** | **OpenRouter multi-round tool-loop breakpoints** | `applyOpenRouterCacheControl` ([OpenAICompatibleAdapter+Support.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift)) marks `system` and the last `user`/`assistant` text message, not `tools` or `role: "tool"` messages. |
| **P3** | **Memory edits / midnight rollover** | Editing saved memories or crossing midnight changes `messages[0]`, invalidating prior-history cache on the next turn (minor impact under 5m default TTLs; only worth revisiting with extended TTLs). |
| **P3** | **Extended TTL options** | Anthropic `ttl: "1h"` (2× write surcharge) and OpenAI `prompt_cache_retention` are not exposed; defaults stay optimized for standard chat sessions. |
