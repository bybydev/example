# Review: Prompt Caching, Compaction, Context Window, and Input/Output

**Date:** 2026-12-06  
**Scope:** `Sources/BYOKchatProviderCore`, `BYOKchat` (iOS), `BYOKmac` (macOS)  
**Status:** Read-only architecture & correctness audit (no code changes yet)

---

## Executive Summary

| Area | Shared Between iOS & macOS? | Implementation Status | Key Issues Found |
|---|---|---|---|
| **Core Runtime & Wire Adapters** | **Yes (100% shared)** via `BYOKCoreServices` | Implemented | Several bugs & missing caching headers/markers |
| **Prompt Caching** | Response parsing & billing shared; **request-side caching missing for Anthropic & OpenRouter** | **Partial** (read/billing implemented; outbound activation missing for Anthropic/OpenRouter, no `prompt_cache_key` for OpenAI) | 1. Anthropic never sends `cache_control` (0% cache hits)<br>2. OpenAI `supportsCacheWriteDuration` hardcoded to Anthropic only<br>3. Gemini implicit cache hits falsely flagged as `hasUnpricedCharges` (`partial`) |
| **Compaction** | Shared (`ChatContextBuilder`) | **Not implemented** (tail truncation only) | Drops oldest complete turns when budget is exceeded; no summarization/compaction; prefix shifts break prompt caching once truncation begins |
| **Context Window** | Budgeting shared; UI indicators mostly aligned | Implemented | 1. **Critical:** Unhydrated text attachments estimated as ~16 tokens instead of file size<br>2. Telemetry logs raw `model?.contextWindow` instead of resolved `capabilities.contextWindow`<br>3. Index summaries omit `lastContextOmittedMessageCount` |
| **Input & Output** | Core shared; chat settings helpers duplicated | Implemented | 1. Token Mix double-counts `reasoningTokens` on both iOS & macOS<br>2. Switching away from tool-capable model can produce consecutive `.assistant` messages on Anthropic/Gemini<br>3. Minor iOS vs macOS Message Info & Settings helper drift |

---

## 1. Architecture & iOS / macOS Sharing

Both apps construct their entire provider, conversation, tool, telemetry, and chat runtime stack through `BYOKCoreServices` (`Sources/BYOKchatProviderCore/BYOKCoreServices.swift:165-172`).

### Fully Shared (`Sources/BYOKchatProviderCore/`)
- **Context & request preparation:** `ChatRuntime.swift`, `ChatContextBuilder.swift`, `ModelRequestPolicy.swift`, `ModelCapabilities.swift`, `ProviderKind.swift`
- **Provider adapters:** `AnthropicMessagesAdapter.swift`, `OpenAIResponsesAdapter.swift`, `XAIResponsesAdapter.swift`, `GeminiGenerateContentAdapter.swift`, `OpenAICompatibleAdapter.swift` / `+Support.swift` / `OpenAICompatibleWire.swift`
- **Usage, pricing, & analytics:** `UsageBilling.swift`, `ModelPricing.swift`, `UsageAnalytics.swift`, `UsageAnalyticsFormatting.swift`, `UsageAnalyticsTimeSeries.swift`, `Telemetry/ChatRuntimeTelemetry.swift`

### Duplicated or Diverged Between iOS & macOS
1. **Chat Settings validation & sampling rules (duplicated):**
   - iOS: `ChatSettingsSupport` in `BYOKchat/Features/Chats/ChatView.swift:1458-1553`
   - macOS: `MacChatSettingsSupport` in `BYOKmac/App/MacChatSettingsView.swift:5-105`
   - Both duplicate `temperatureRange`, `clampedTemperature`, `clampedTopP`, `supportsSamplingControls`, `parseMaxOutputTokens`, `parseProviderOrder`, and `normalizedOpenRouterRouting`. These belong in `BYOKchatProviderCore`.
2. **Message Info / Details sheet (diverged):**
   - macOS (`BYOKmac/App/MacRichMessageView.swift:1585-1594, 2131-2199, 2340-2344`) displays:
     - `longCacheWriteTokens` ("Long cache write")
     - `Cached input / 1M` and `Cache write / 1M` pricing rows
     - Fallback to `conversation.lastContextOmittedMessageCount` if telemetry is absent
   - iOS (`BYOKchat/Features/Chats/MessageInfoView.swift:50-77, 110-115, 132-143`) omits `longCacheWriteTokens`, omits cached/cache-write `/ 1M` rows, and relies strictly on telemetry for `Context trimmed` (so clearing telemetry hides it on iOS).
3. **In-chat context omission banner (minor UX diff):**
   - iOS (`BYOKchat/Features/Chats/ChatView+Content.swift:196-220`): persistent banner at top of message list.
   - macOS (`BYOKmac/App/MacChatPaneView.swift:204-216, 860-875`): dismissible banner keyed by `(conversationID, omittedCount, messageCount)`.
4. **Token Mix card (duplicated bug):**
   - iOS (`BYOKchat/Features/Chats/UsageAnalyticsComponents.swift:181-284`) and macOS (`BYOKmac/App/MacAnalyticsView.swift:1029-1125`) share the exact same Token Mix calculation bug (see Section 5.1).

---

## 2. Prompt Caching

### Current Provider Matrix

| Provider | Outbound Cache Control Sent? | Inbound Usage Parsed? | Catalog Cache Pricing? | Notes |
|---|---|---|---|---|
| **Anthropic** (`AnthropicMessagesAdapter.swift`) | **No** (none sent) | Yes (`cache_read_input_tokens`, `cache_creation_input_tokens`, `ephemeral_1h_input_tokens`) | Yes (`cachedInput`, `cacheWrite`, `longCacheWrite`) | Anthropic requires explicit `cache_control`; currently **0% cache hits** |
| **OpenAI** (`OpenAIResponsesAdapter.swift`) | Passive only (no `prompt_cache_key` / `prompt_cache_retention`) | Yes (`cached_tokens`, `cache_write_tokens`, `ttl_12h_tokens`) | Yes (`cachedInput`, `cacheWrite`, `longCacheWrite`) | Automatic server-side prefix caching ≥1024 tokens; `supportsCacheWriteDuration` bug in `ModelPricing.swift` |
| **Gemini** (`GeminiGenerateContentAdapter.swift`) | Passive only (no explicit `cachedContent`) | Yes (`cachedContentTokenCount`) | Yes (`cachedInput`) | Implicit caching works server-side, but `hasUnpricedCharges` false-positive marks cost `(partial)` |
| **xAI** (`XAIResponsesAdapter.swift`) | Automatic server-side | Yes (`cached_tokens`) | Provider-reported (`cost_in_usd_ticks`) | Works automatically |
| **OpenRouter** (`OpenAICompatibleAdapter+Support.swift`) | **No** (no `cache_control` injected) | Yes (`cached_tokens`, `cache_write_tokens`, `cache_creation_input_tokens`) | Provider-reported (`usage.cost`) + model API pricing | OpenAI/DeepSeek/Grok auto-cache; Anthropic/Gemini via OpenRouter require `cache_control` |
| **DeepSeek / Moonshot / Qwen / MiniMax / Z.ai** (`OpenAICompatibleAdapter`) | Automatic server-side | Yes (`prompt_tokens_details.cached_tokens`, `cached_tokens`, `prompt_cache_hit_tokens`) | Catalog / model API | Works automatically |

### Detailed Findings

#### 2.1 [High] Anthropic prompt caching is never activated on outgoing requests
- **Where:** `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift:462-591`
- **Issue:** `requestBody` sends `"system": .string(system)`, plain `tools`, and plain `messages` with no `cache_control: {"type": "ephemeral"}` anywhere.
- **Impact:** Unlike OpenAI/DeepSeek/Gemini, Anthropic does **not** perform automatic prompt caching without `cache_control`. Multi-turn conversations, large system prompts, MCP tool definitions, and multi-round tool loops re-process 100% of input tokens at full price on every request.
- **Fix options:**
  - **Automatic top-level caching (simplest):** Set top-level `"cache_control": {"type": "ephemeral"}` on the Messages request body (Anthropic's automatic caching mode moves the cache breakpoint forward automatically across turns), **or**
  - **Explicit block-level breakpoints (broadest compatibility across Anthropic + proxies + OpenRouter):**
    - Convert `system` to a content block array with `cache_control: {"type": "ephemeral"}` on the last system block (when non-empty).
    - Place `cache_control: {"type": "ephemeral"}` on the last tool definition (when `tools` is non-empty).
    - Place `cache_control: {"type": "ephemeral"}` on the last content block of the second-to-last (or latest stable) conversation message / tool result.
    - (Respect Anthropic's max 4 `cache_control` breakpoints per request.)
  - Optionally mirror the same block-level `cache_control` for OpenRouter when `modelID` targets Anthropic (`anthropic/...`) or Gemini (`google/...`).

#### 2.2 [Medium] OpenAI `longCacheWrite` duration check is hardcoded to Anthropic only
- **Where:** `Sources/BYOKchatProviderCore/ModelPricing.swift:232` & `Sources/BYOKchatProviderCore/UsageBilling.swift:336-343`
- **Code:**
  ```swift
  // ModelPricing.swift:232
  supportsCacheWriteDuration: entry.provider == "anthropic"
  ```
- **Issue:** `ModelCatalog.json:1686-1811` includes both `cacheWrite` and `longCacheWrite` rates for OpenAI models (`gpt-6.2-astra`, `gpt-6.2-sol`, `gpt-6.1-sol`, `gpt-6.1-terra`, `gpt-6-luna`, `gpt-6-astra`, `gpt-5.6-sol`), and `OpenAIResponsesAdapter.swift:635-642` parses `cache_write_tokens_details.ttl_12h_tokens` into `longCacheWriteTokens`.
- Because `supportsCacheWriteDuration` is `false` for OpenAI, if OpenAI reports `cache_write_tokens > 0` without `ttl_12h_tokens`, `UsageBilling` silently bills all cache writes at the short-TTL rate and marks `isComplete = true` instead of flagging missing `"cache write duration"`.
- **Fix:** Set `supportsCacheWriteDuration: entry.rates.longCacheWrite != nil` (or `entry.provider == "anthropic" || entry.rates.longCacheWrite != nil`).

#### 2.3 [Medium] Gemini implicit cache hits falsely mark request cost as incomplete (`partial`)
- **Where:** `Sources/BYOKchatProviderCore/GeminiGenerateContentAdapter.swift:894-900`
- **Code:**
  ```swift
  return ProviderUsage(
    inputTokens: promptTokenCount,
    outputTokens: outputTokens,
    cachedInputTokens: cachedContentTokenCount ?? (promptTokenCount == nil ? nil : 0),
    reasoningTokens: thoughtsTokenCount,
    hasUnpricedCharges: (cachedContentTokenCount ?? 0) > 0 ? true : nil
  )
  ```
- **Issue:** Setting `hasUnpricedCharges = true` whenever `cachedContentTokenCount > 0` assumes explicit context caching storage fees may apply. However, BYOKchat never creates explicit Gemini `cachedContent` resources—any `cachedContentTokenCount > 0` comes from Gemini's **free implicit caching**, which has `$0` storage fees and already has a `cachedInput` token rate in `ModelCatalog.json:1951-2010`.
- **Impact:** Every Gemini reply with an implicit cache hit is marked `isComplete = false` (`~cost (partial)`) in Message Info and Analytics.
- **Fix:** Remove `hasUnpricedCharges: (cachedContentTokenCount ?? 0) > 0 ? true : nil` unless/until explicit `cachedContent` storage is supported.

#### 2.4 [Low / Enhancement] OpenAI `prompt_cache_key` not sent
- **Where:** `Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift:298-333`
- **Issue:** `ProviderRequest` does not pass a stable cache key (such as a hashed/opaque `conversation.id`), so `OpenAIResponsesAdapter` cannot send `prompt_cache_key` to improve server-side prefix cache routing hit rates across turns.

---

## 3. Compaction

### Current Behavior
- **No compaction or summarization exists** in `BYOKchatProviderCore`, `BYOKchat`, or `BYOKmac`.
- Context overflow is handled solely by **turn-boundary tail truncation** in `Sources/BYOKchatProviderCore/ChatContextBuilder.swift:188-216`:
  1. Reserves `fixedMessages` (system prompt), `tools`, and `requiredTailMessages` (in-flight tool rounds).
  2. Walks eligible complete user+assistant turns from newest to oldest.
  3. Stops (`break`) at the first turn that exceeds `inputBudget` to keep history contiguous.
  4. Throws `ProviderError.contextWindowExceeded` if `fixedCost` or the newest turn alone exceeds `inputBudget`.
  5. Records the count of dropped messages in `conversation.lastContextOmittedMessageCount` (`ChatRuntime.swift:273-276, 578-581`).

### Strengths
- Strict turn-pairing (`ChatContextBuilder.swift:103-143`) prevents orphaned failed/cancelled user messages or dangling tool calls/results from leaking into future requests.
- Safe handling of multi-round tool continuations: `ChatRuntime.swift:563-581` rebuilds context with `requiredTailMessages` and updates `lastContextOmittedMessageCount` if tool outputs push older turns out.

### Gaps (If Compaction Is Desired Later)
- Once a chat exceeds the window, older turns are silently lost on every request, and because the earliest kept turn shifts forward on every new turn, **prompt caching prefixes invalidate on every turn** after truncation starts.
- Implementing compaction cleanly in `BYOKchatProviderCore` would require:
  - A persisted `compactionSummary` (or summary checkpoint pinned to a `throughMessageID`) on `ChatConversation` (schema-compatible optional field so existing shards/exports still decode).
  - Trigger policy: manual ("Compact Chat") and/or automatic threshold (e.g., when estimated input reaches ~80–85% of `inputBudget`), summarizing older turns into a single pinned prefix message so subsequent turns retain a stable cacheable prefix.
  - Keeping full original messages intact in storage/UI for scrolling & analytics, while `ChatContextBuilder` feeds `[system, pinnedSummary, ...postCheckpointTurns]` to the model.

---

## 4. Context Window

### What Works Well
- Explicit `ProviderContextWindowKind` (`.inputOnly` for Anthropic & Gemini; `.combined` for OpenAI, xAI, DeepSeek, etc.) in `ProviderKind.swift:271-276` and `ChatContextBuilder.swift:84-95` prevents subtracting output tokens twice on input-only windows.
- `ChatContextPolicy` (`ChatContextBuilder.swift:3-69`) uses sensible defaults (`defaultOutputReserve = 4096`, `safetyMarginRatio = 0.05` clamped to `64...65_536` and `<= remaining / 4`, respects explicit `maxOutputTokens` without inflating small requests, and caps fallback reserve to `window / 4` on small models).
- Multibyte/CJK-aware token estimation (`ChatContextBuilder.swift:222-241`).
- `UsageAnalytics.latestContextUsage` (`UsageAnalytics.swift:342-407`) correctly prefers `billing.requests.last?.usage?.inputTokens` over summed `message.usage?.inputTokens` so multi-round tool turns report accurate context fill rather than N× the window.

### Detailed Findings

#### 4.1 [Critical] Unhydrated text attachments are estimated as ~16 tokens
- **Where:**
  - `Sources/BYOKchatProviderCore/ConversationStore.swift:1294, 1438` (strips `attachment.data = Data()`, preserves `declaredByteCount`)
  - `Sources/BYOKchatProviderCore/ChatRuntime.swift:263-291` (builds context **before** `hydrateAttachments`)
  - `Sources/BYOKchatProviderCore/ConversationTypes.swift:98-101` (`utf8Text`)
  - `Sources/BYOKchatProviderCore/ChatContextBuilder.swift:331-345` (`estimate(attachments:)`)
- **Root Cause:**
  ```swift
  // ConversationTypes.swift:98-101
  public var utf8Text: String? {
    guard isTextLike else { return nil }
    return String(data: data, encoding: .utf8) // returns Optional("") when data is Data()!
  }

  // ChatContextBuilder.swift:331-345
  private static func estimate(attachments: [ChatAttachment]) -> Int {
    attachments.reduce(0) { partial, attachment in
      let metadataCost = estimateTokens(attachment.filename) + estimateTokens(attachment.mimeType)
      if let text = attachment.utf8Text {        // <-- ALWAYS matches "" for unhydrated text files!
        return partial + 16 + metadataCost + estimateTokens(text)
      }
      if attachment.data.isEmpty, attachment.declaredByteCount ?? 0 > 0 {
        return partial + metadataCost + (attachment.isImage ? 1_024 : 2_048)
      }
      return partial + metadataCost + (attachment.isImage ? 1_024 : 2_048)
    }
  }
  ```
- **Impact:** Any persisted text-like attachment (`text/*`, `.json`, `.xml`, `.js`, `.yaml`, code/markdown files) has `data == Data()` when `ChatContextBuilder.build` runs. Because `attachment.utf8Text` returns `""` (not `nil`), `estimate(attachments:)` evaluates `estimateTokens("") == 0` and estimates a **500 KB source/JSON file as ~16 tokens** instead of ~125,000+ tokens! It never even reaches the `attachment.data.isEmpty` fallback branch. After `hydrateAttachments` loads the bytes right before the HTTP call, the provider rejects the request with a context-length HTTP 400 error instead of trimming earlier turns or throwing `contextWindowExceeded`.
- **Fix:**
  1. In `ChatContextBuilder.estimate(attachments:)`, check `!attachment.data.isEmpty` before calling `attachment.utf8Text`.
  2. When `attachment.data.isEmpty`, if `attachment.isTextLike` and `let bytes = attachment.declaredByteCount, bytes > 0`, estimate conservatively from `bytes` (e.g. `16 + metadataCost + Int(ceil(Double(bytes) / 3.5))`, or `/ 3.0` to safely cover non-ASCII UTF-8).
  3. Also check `ModelRequestPolicy.attachmentError` (`ModelRequestPolicy.swift:40`): `attachment.utf8Text != nil ? .textInput : .fileInput` works by accident when `data.isEmpty` only because `utf8Text` returns `""` for `isTextLike`; switching that check to `attachment.isTextLike` (or `!attachment.data.isEmpty ? attachment.utf8Text != nil : attachment.isTextLike`) makes intent explicit and safe if `utf8Text` is tightened to return `nil` on empty data.

#### 4.2 [Medium] `ChatRuntimeTelemetry.contextBuilt` drops seed-resolved `contextWindow` and `maxOutputTokens`
- **Where:** `Sources/BYOKchatProviderCore/ChatRuntime.swift:263-286, 563-591` & `Sources/BYOKchatProviderCore/Telemetry/ChatRuntimeTelemetry.swift:46-74`
- **Issue:** `ChatContextBuilder.build` receives `capabilities.contextWindow` and `capabilities.maxOutputTokens` (which include bundled/remote catalog seed fallbacks), but `telemetry.contextBuilt` receives raw `model: ProviderModel?` and reads `model?.contextWindow` and `model?.maxOutputTokens`.
- **Impact:** When using a manual model ID or a provider whose `/models` endpoint omits token limits (e.g., OpenAI `/v1/models`), `contextBuilt` telemetry events omit `contextWindow` and `modelMaxOutputTokens` even though `ChatContextBuilder` actually knew and enforced them.
- **Fix:** Pass `capabilities: ResolvedModelCapabilities` (or resolved `contextWindow: Int?, modelMaxOutputTokens: Int?`) into `telemetry.contextBuilt`.

#### 4.3 [Low] `ConversationIndexEntry` does not retain `lastContextOmittedMessageCount`
- **Where:** `Sources/BYOKchatProviderCore/ConversationTypes.swift:429-499` & `Sources/BYOKchatProviderCore/UsageAnalyticsFormatting.swift:297`
- **Issue:** `ConversationIndexEntry.summaryConversation` leaves `lastContextOmittedMessageCount` at `0`. Both iOS (`UsageAnalyticsModel`) and macOS (`MacAnalyticsView`) pass index-backed `summaryConversation` records when inspecting conversations from the Analytics dashboard. If detailed telemetry has aged out (>30 days) or been cleared, `UsageAnalyticsFormatting.conversationContextUsage` falls back to `conversation.lastContextOmittedMessageCount`, which is always `0` on index summaries.
- **Fix:** Either add optional `lastContextOmittedMessageCount: Int?` to `ConversationIndexEntry` (backward-compatible decode), or hydrate the single conversation shard when loading Conversation Analytics detail.

---

## 5. Input & Output Handling

### What Works Well
- Per-provider attachment limits (8 files max, 20 MB/file, 40 MB/message, Anthropic 5 MB image & PDF-only document rule, per-provider image MIME allowlists) enforced consistently in `ModelRequestPolicy.swift:31-72` and every adapter.
- Historical attachment & tool projection when switching models mid-conversation (`ModelRequestPolicy.swift:74-124`) avoids mutating persisted history.
- Output parameter mapping matches each provider's wire contract:
  - Anthropic: `max_tokens` (required; defaults to `4_096` or `16_384` when thinking is active, capped to `capabilities.maxOutputTokens`; validates `thinking.budget_tokens < max_tokens`).
  - OpenAI / xAI Responses: `max_output_tokens`.
  - Gemini: `generationConfig.maxOutputTokens`.
  - Groq: `max_completion_tokens`.
  - Other OpenAI-compatible: `max_tokens`.
- Multi-round tool calls properly accumulate `ProviderUsage` across rounds (`ChatRuntime.swift:710-727`) and store per-request receipts in `byokchat.billing.requests.v1`.

### Detailed Findings

#### 5.1 [High] Token Mix double-counts `reasoningTokens` (iOS & macOS)
- **Where:**
  - iOS: `BYOKchat/Features/Chats/UsageAnalyticsComponents.swift:187-198`
  - macOS: `BYOKmac/App/MacAnalyticsView.swift:1030-1041`
- **Code:**
  ```swift
  let cachedInput = min(max(0, aggregate.cachedInputTokens), max(0, aggregate.inputTokens))
  let freshInput = max(0, aggregate.inputTokens - cachedInput)
  let output = max(0, aggregate.outputTokens)
  let reasoning = max(0, aggregate.reasoningTokens)
  let totalVisual = Double(freshInput + cachedInput + output + reasoning)
  ```
- **Issue:** Across **every** adapter in `BYOKchatProviderCore` (OpenAI Responses, xAI Responses, Anthropic Messages, OpenAI-compatible `completion_tokens`, and explicitly `candidatesTokenCount + thoughtsTokenCount` in `GeminiGenerateContentAdapter.swift:888`), `reasoningTokens` is **included inside `outputTokens`** (which is also why `ChatUsageAggregate.totalTokens == inputTokens + outputTokens` and `UsageBilling` bills `outputTokens` only).
- Adding `output + reasoning` into `totalVisual` counts reasoning tokens **twice** in the proportional bar and distorts every segment's percentage share whenever reasoning models are used.
- **Secondary note:** `cacheWriteTokens` is also a subset of `inputTokens` (`ProviderTypes.swift:168`), so `freshInput = inputTokens - cachedInput` currently folds cache writes into "Fresh Input" while also showing a separate "Cache write" badge below.
- **Fix:**
  - Compute `let reasoningClamped = min(max(0, aggregate.reasoningTokens), max(0, aggregate.outputTokens))` and `let visibleOutput = max(0, aggregate.outputTokens - reasoningClamped)` (labeling the segments e.g. "Output" / "Reasoning" so `totalVisual == inputTokens + outputTokens == aggregate.totalTokens`).
  - Optionally also separate `cacheWrite` out of `freshInput` (`uncachedInput = max(0, input - cached - cacheWrite)`) or note that Fresh Input includes cache writes.
  - Extract this token-mix breakdown helper into `BYOKchatProviderCore` so iOS and macOS cannot drift again.

#### 5.2 [Medium] Switching away from a tool-capable model can produce consecutive `.assistant` messages
- **Where:**
  - `Sources/BYOKchatProviderCore/ModelRequestPolicy.swift:103-118`
  - `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift:472`
  - `Sources/BYOKchatProviderCore/GeminiGenerateContentAdapter.swift:408-412`
- **Issue:** If a chat has a completed tool turn (`assistant [toolCalls]` → `tool [toolResults]` → `assistant [final answer]`) and the user switches to a model where `capabilities[.tools] == .unsupported`, `ModelRequestPolicy.project` rewrites the `.tool` message's role to `.assistant` (`ModelRequestPolicy.swift:109`). That leaves 2–3 consecutive `.assistant` messages in `request.messages`.
- Neither `AnthropicMessagesAdapter` nor `GeminiGenerateContentAdapter` coalesces adjacent same-role messages before serialization; both APIs enforce role alternation and can reject consecutive `assistant`/`model` turns with HTTP 400.
- **Fix:** Coalesce adjacent `.assistant` text messages created during tool-unsupported projection inside `ModelRequestPolicy.project` (when no `toolCalls`, `toolResults`, `attachments`, or `toolContinuation` remain).

#### 5.3 [Low] Provider adapter minor edge cases
1. **Anthropic `temperature` / `top_p`:** `AnthropicMessagesAdapter.requestBody` (`AnthropicMessagesAdapter.swift:462-514`) never forwards `temperature` or `top_p` even when thinking is disabled. This matches both UIs (`supportsSamplingControls == false` for `.anthropic`), so there is no UI/runtime mismatch, though Anthropic's API does accept `temperature` (or `top_p`, not both) when thinking is disabled.
2. **OpenAI-compatible `stream_options.include_usage`:** `OpenAICompatibleAdapter+Support.swift:303-304` does not send `stream_options: {"include_usage": true}` for `.nvidia`, `.ollama`, `.lmStudio`, or `.openAICompatible` (likely intentional for strict servers that reject unknown fields; worth keeping in mind if local Ollama/vLLM/LM Studio users report missing streaming token counts).
3. **OpenAI-compatible `max_tokens` vs `max_completion_tokens`:** `OpenAICompatibleAdapter+Support.swift:143-149` sends `max_completion_tokens` only for `.groq` and `max_tokens` for all other OpenAI-compatible kinds (fine for OpenRouter/DeepSeek/etc., though custom `.openAICompatible` proxies targeting OpenAI reasoning models on `/chat/completions` may require `max_completion_tokens`).

---

## 6. Proposed Action Plan (For Decision)

Recommended grouping into clean, reviewable phases (nothing edited yet—awaiting your go-ahead):

### Phase A — High-Priority Correctness Fixes (Shared Core + iOS/macOS Analytics)
1. Fix `ChatContextBuilder.estimate(attachments:)` so unhydrated text attachments (`data.isEmpty`) estimate from `declaredByteCount` instead of matching empty `utf8Text` (~16 tokens).
2. Fix Token Mix double-counting of `reasoningTokens` (shared breakdown helper in `BYOKchatProviderCore`, used by both iOS `UsageAnalyticsComponents` and macOS `MacAnalyticsView`).
3. Fix `ModelPricing.swift` `supportsCacheWriteDuration` (`entry.rates.longCacheWrite != nil`).
4. Remove Gemini's false-positive `hasUnpricedCharges` flag on implicit `cachedContentTokenCount`.
5. Pass resolved `capabilities.contextWindow` / `capabilities.maxOutputTokens` into `ChatRuntimeTelemetry.contextBuilt`.
6. Coalesce consecutive `.assistant` messages produced by `ModelRequestPolicy.project` when projecting tool history for non-tool models.

### Phase B — Enable Outbound Prompt Caching (Shared Core)
1. **Anthropic:** Add `cache_control: {"type": "ephemeral"}` (decide: top-level automatic caching vs explicit block-level breakpoints on system + last tool + latest stable history turn).
2. **OpenRouter:** Optionally apply block-level `cache_control` for Anthropic/Gemini routed models.
3. **OpenAI Responses:** Pass conversation-scoped `prompt_cache_key` (e.g. hashed `conversation.id`) to improve prefix cache routing.

### Phase C — iOS / macOS Parity Cleanup
1. Extract duplicated `ChatSettingsSupport` / `MacChatSettingsSupport` into `BYOKchatProviderCore`.
2. Bring iOS `MessageInfoView.swift` up to parity with macOS `MacRichMessageView.swift` (`longCacheWriteTokens`, cached/cache-write `/ 1M` pricing rows, and `lastContextOmittedMessageCount` fallback).
3. Retain `lastContextOmittedMessageCount` in `ConversationIndexEntry` (optional backward-compatible field).

### Phase D — Conversation Compaction (Optional Feature)
- Design & implement manual and/or automatic rolling summarization pinned to a message checkpoint so long conversations preserve context and keep prompt-caching prefixes stable without losing stored history.
