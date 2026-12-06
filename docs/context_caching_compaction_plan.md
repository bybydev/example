# Implementation Plan: Prompt Caching, Compaction, Context Window & I/O

**Paired review:** [`docs/context_caching_compaction_review.md`](context_caching_compaction_review.md)  
**Date:** 2026-12-06  
**Target:** Shared `BYOKchatProviderCore` + `BYOKchat` (iOS) + `BYOKmac` (macOS)  
**Commit Strategy:** 1 clean, independently shippable commit per phase

---

## Overview

This plan breaks the findings from the review into **5 independent phases**, ordered from highest-safety bug fixes to optional new features. You can stop after any phase—Phases 1–3 are ideal for **iOS v1.4**, Phase 4 is low-risk parity cleanup, and Phase 5 (Conversation Compaction) is a larger feature you can either include or defer to v1.5.

| Phase | Plain-English Goal | Scope | Risk | Status |
|---|---|---|---|---|
| **Phase 1** | Fix context-budget & role-alternation bugs | Core only | Low | **Approved (Implementing)** |
| **Phase 2** | Fix token-mix math & billing accuracy bugs | Core + iOS + macOS | Low | **Approved (Implementing)** |
| **Phase 3** | Turn on real prompt caching (Anthropic, OpenRouter, OpenAI) | Core only | Low–Med | **Approved (Implementing)** |
| **Phase 4** | Deduplicate chat settings & align iOS/macOS Message Info | Core + iOS + macOS | Low | **Skipped** |
| **Phase 5** | Add Conversation Compaction (rolling summary) | Core + iOS + macOS | Medium–High | **Skipped** |

---

## Phase 1: Context Window & Request Safety Fixes

### What Changes (Plain English)
1. **Fix token estimation for attached text files:**  
   When you attach a `.txt`, `.md`, `.json`, or code file, the app stores the file bytes on disk and leaves only file size metadata (`declaredByteCount`) on the message until right before the network call. Right now, the context builder accidentally treats unloaded text files as empty strings (`""`) and estimates them as ~16 tokens.  
   We will check whether the file bytes are loaded first; if not, we estimate token count conservatively from `declaredByteCount` (e.g., `ceil(bytes / 3.0)` for text-like files, and a size-scaled estimate for PDFs/binary files).
2. **Prevent consecutive assistant messages when switching models mid-chat:**  
   If a chat used MCP tools and you then switch to a model that doesn't support tools, the app currently turns old tool results into extra `assistant` messages, creating 2–3 `assistant` messages in a row. Anthropic and Gemini can reject that with an HTTP 400 error.  
   We will merge adjacent plain-text `assistant` messages produced during tool-unsupported projection so user/assistant alternation stays valid.
3. **Log resolved context window & max output tokens in telemetry:**  
   Pass the resolved `capabilities` limits (which include catalog seed fallbacks) into `telemetry.contextBuilt(...)` instead of raw `model?.contextWindow`, so telemetry and analytics always know the real window that was enforced.

### Files Touched
- `Sources/BYOKchatProviderCore/ChatContextBuilder.swift`
- `Sources/BYOKchatProviderCore/ModelRequestPolicy.swift`
- `Sources/BYOKchatProviderCore/ChatRuntime.swift`
- `Sources/BYOKchatProviderCore/Telemetry/ChatRuntimeTelemetry.swift`
- `Tests/BYOKchatProviderCoreTests/` (new unit tests for unhydrated text attachments, consecutive assistant merging, and telemetry seed window)

### Benefits
- **Prevents surprise HTTP 400 "context length exceeded" failures** when sending or continuing chats with large text/code/JSON files attached.
- **Older turns trim cleanly** instead of crashing the request once a large text file is attached.
- **Switching from a tool-calling model to a non-tool model mid-chat stops failing** on Anthropic and Gemini.
- **More accurate Context Window telemetry** for OpenAI and custom/manual models where `/models` does not return `contextWindow`.

### Consequences & Trade-offs
- **Slightly more conservative trimming for large text attachments:** Estimating unhydrated text files from `declaredByteCount / 3.0` (to stay safe for UTF-8 / CJK / code) may overestimate pure English prose by ~20–30%, meaning an extra old turn might be trimmed slightly earlier than strictly necessary. This is much safer than failing the API request.
- **No storage or UI changes:** Zero migration risk; existing saved chats work untouched.

---

## Phase 2: Analytics Token Mix & Billing Accuracy Fixes

### What Changes (Plain English)
1. **Stop double-counting reasoning tokens in Token Mix (iOS & macOS):**  
   Every provider includes thinking/reasoning tokens inside `outputTokens`. Right now, the Token Mix bar on both iOS and macOS adds `output + reasoning` together in the denominator, counting reasoning tokens twice and shrinking the displayed input/cached percentages.  
   We will add a shared `UsageAnalyticsTokenMix` breakdown helper in `BYOKchatProviderCore` that splits output into **Output** (`outputTokens - reasoningTokens`) and **Reasoning** (`reasoningTokens`), so all slices sum cleanly to `totalTokens`. (Optionally also split **Cache Write** out of Fresh Input so Fresh Input = truly uncached, non-write input.)
2. **Fix OpenAI long-cache-write billing check:**  
   In `ModelPricing.swift`, `supportsCacheWriteDuration` is hardcoded to `entry.provider == "anthropic"`, even though OpenAI models in `ModelCatalog.json` also have separate short vs. 12h `longCacheWrite` rates. We will change this to `entry.rates.longCacheWrite != nil` so OpenAI requests with unknown cache-write TTL are flagged consistently rather than silently billed at the short rate.
3. **Decision item — Gemini implicit cache hits (`hasUnpricedCharges`):**  
   Right now, `GeminiGenerateContentAdapter` sets `hasUnpricedCharges = true` whenever `cachedContentTokenCount > 0`, which causes every Gemini reply with an automatic (free) implicit cache hit to show `~cost (partial)`.  
   - **Option A (Recommended):** Remove `hasUnpricedCharges` for `cachedContentTokenCount > 0` because BYOKchat never creates explicit paid Gemini `cachedContent` storage resources (so no storage fee can occur from this app).
   - **Option B (Conservative):** Keep current behavior (stay 100% conservative in case a user hits a custom endpoint with server-side cached content).

### Files Touched
- `Sources/BYOKchatProviderCore/UsageAnalyticsFormatting.swift` (or new `UsageAnalyticsTokenMix` helper)
- `Sources/BYOKchatProviderCore/ModelPricing.swift`
- `Sources/BYOKchatProviderCore/GeminiGenerateContentAdapter.swift` (if Option A chosen)
- `BYOKchat/Features/Chats/UsageAnalyticsComponents.swift`
- `BYOKmac/App/MacAnalyticsView.swift`
- `Tests/BYOKchatProviderCoreTests/UsageBillingTests.swift`, `NativeProviderAdapterTests.swift` (update `geminiBillsThinkingAsOutputAndMarksCacheStorageUnpriced` if Option A chosen), `UsageAnalyticsTimeSeriesAndFormattingTests.swift`

### Benefits
- **Accurate Token Mix bars & percentages** on both iOS and macOS—especially noticeable for heavy Claude Thinking / GPT reasoning / Gemini Thinking users.
- **No more false `(partial)` cost warnings** on Gemini replies that benefited from free implicit caching (with Option A).
- **Consistent cache-write duration accounting** for OpenAI models that support extended cache TTLs.
- **Single source of truth** for Token Mix math shared by iOS and macOS.

### Consequences & Trade-offs
- **Visible label/number shift in Token Mix:** For existing chats with reasoning models, the "Output" row in Token Mix will now show **visible answer tokens** (`output - reasoning`) instead of total output, while "Reasoning" shows the thinking portion (and their sum equals total output). That is more truthful, though users who compare it to the hero card's total output should see a clear label (e.g., `"Answer Output"` vs `"Reasoning"`).
- **Gemini test update (Option A):** Existing unit test `geminiBillsThinkingAsOutputAndMarksCacheStorageUnpriced` in `NativeProviderAdapterTests.swift:366` explicitly expects `hasUnpricedCharges == true` and would be updated to reflect implicit-only caching.
- **Historical saved Gemini messages:** Already-saved Gemini messages keep their saved billing snapshot; only new Gemini replies benefit from complete cost status.

---

## Phase 3: Enable Outbound Prompt Caching (Shared Core)

### What Changes (Plain English)
Right now, BYOKchat knows how to *read* and *bill* prompt cache tokens, but **never turns prompt caching on** for Anthropic or OpenRouter, and doesn't send a cache routing key to OpenAI.

1. **Anthropic (`AnthropicMessagesAdapter.swift`):**  
   Add Anthropic ephemeral prompt caching on outgoing requests so multi-turn chats, long system prompts, attached documents, and MCP tool loops actually hit Anthropic's cache (~90% cheaper on cached input reads, lower TTFT).
   - **Strategy choice:**
     - **Option 1 — Explicit block-level breakpoints (Recommended for broad proxy & OpenRouter reuse):**  
       Place `cache_control: {"type": "ephemeral"}` on:
       1. The `system` block (when non-empty; converts `"system"` from a plain string to a single-element block array `[{"type": "text", "text": ..., "cache_control": {"type": "ephemeral"}}]`),
       2. The last tool definition (when `tools` is non-empty),
       3. The last content block of the second-to-last message (or the latest tool-result block during tool loops), staying strictly within Anthropic's 4-breakpoint limit.
     - **Option 2 — Anthropic top-level automatic caching:**  
       Add top-level `"cache_control": {"type": "ephemeral"}` to the request body. Simpler code and keeps `"system"` as a plain string, so existing tests don't change—**but** older Anthropic-compatible third-party proxies may not recognize top-level `cache_control` yet, and OpenRouter still needs block-level markers.
     - **Option 3 — Top-level for native Anthropic + block-level for OpenRouter:** Cleanest native Anthropic wire payload while still enabling OpenRouter caching.
2. **OpenRouter (`OpenAICompatibleAdapter+Support.swift`):**  
   When `definition.behavior == .openRouter` and the model ID targets Anthropic (`anthropic/...`) or Gemini (`google/...`), add block-level `cache_control: {"type": "ephemeral"}` on the system prompt and latest stable history message so OpenRouter routes cache hits properly.
3. **OpenAI Responses (`OpenAIResponsesAdapter.swift`):**  
   Pass a stable, opaque `prompt_cache_key` derived from `conversation.id` (e.g., SHA-256 prefix via `ProviderRequest.promptCacheKey: String?`) into OpenAI's `/responses` body so OpenAI routes follow-up turns to the same warm prefix cache shard.

### Files Touched
- `Sources/BYOKchatProviderCore/ProviderTypes.swift` (optional `promptCacheKey: String?` on `ProviderRequest`)
- `Sources/BYOKchatProviderCore/ChatRuntime.swift` (populate `promptCacheKey` from `conversation.id`)
- `Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift`
- `Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift` (OpenRouter cache breakpoints)
- `Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift` (`prompt_cache_key`)
- `Tests/BYOKchatProviderCoreTests/` (new prompt caching wire tests; update `NativeProviderAdapterTests.swift:158` if Option 1 changes `"system"` from string to block array)

### Benefits
- **Up to ~90% lower input token cost** on multi-turn Anthropic chats, large system prompts, long PDF/code attachments, and multi-round MCP tool calls.
- **Noticeably faster Time-To-First-Token (TTFT)** on long conversations once the prefix is cached.
- **Higher OpenAI cache hit rates** on concurrent/active conversations thanks to `prompt_cache_key` affinity.
- **Analytics "Cache Hit %" pill actually lights up** for Anthropic and OpenRouter users on both iOS and macOS.

### Consequences & Trade-offs
- **Slightly higher cost on single-turn / 1-message Anthropic chats (~+25% on cacheable prefix):**  
  Anthropic charges **1.25×** base input price to *write* a 5-minute ephemeral cache entry, and **0.10×** to *read* it.
  - Break-even is **1 follow-up turn within 5 minutes** (2nd turn saves 90%, easily paying back the 25% write premium; 3+ turns or any tool-calling turn save massively).
  - For a one-and-done single question that exceeds Anthropic's minimum cache threshold (1,024–2,048 tokens) and is never continued, the user pays 25% extra on that first turn. (Short prompts below Anthropic's threshold are simply ignored by Anthropic with zero write surcharge.)
  - **Mitigation:** Only attach history-turn cache breakpoints when the conversation has ≥2 messages (or during tool loops) — or accept the small write cost since long single-turn prompts with large docs are usually followed up on. (And if desired later, we can expose an on/off toggle in Chat/App Settings, defaulting to ON.)
- **Third-party Anthropic-compatible custom endpoints:** Only built-in `.anthropic` accounts use `AnthropicMessagesAdapter`, and Anthropic's official API accepts `cache_control`. If someone points an Anthropic account's `baseURLOverride` at a non-standard proxy, top-level or block-level `cache_control` is standard Anthropic spec (block-level has been supported since 2024).
- **Existing test update (Option 1 only):** `NativeProviderAdapterTests.swift:158` asserts `root["system"] == .string("Be concise.")` and will need updating if `system` becomes a block array.

---

## Phase 4: iOS / macOS Parity & Shared Settings Cleanup *(Skipped)*

### What Changes (Plain English)
1. **Deduplicate Chat Settings validation logic:**  
   Move the shared helpers currently copy-pasted between `ChatSettingsSupport` (`BYOKchat/Features/Chats/ChatView.swift`) and `MacChatSettingsSupport` (`BYOKmac/App/MacChatSettingsView.swift`) into a single shared `ChatSettingsPolicy` (or `ProviderRequestOptionsPolicy`) in `BYOKchatProviderCore`.
2. **Bring iOS `MessageInfoView` to parity with macOS `MacMessageDetailsView`:**  
   - Display `Long cache write` tokens when `usage.longCacheWriteTokens > 0`.
   - Show `Cached input / 1M` and `Cache write / 1M` pricing rows in the Pricing Snapshot section when present.
   - Pass optional `conversation: ChatConversation?` (or `lastContextOmittedMessageCount`) so `Context trimmed` still displays on the latest message even if telemetry has been cleared.
3. **Preserve `lastContextOmittedMessageCount` in `ConversationIndexEntry`:**  
   Add an optional backward-compatible `lastContextOmittedMessageCount: Int?` field to `ConversationIndexEntry` (`ConversationTypes.swift`) so Conversation Analytics opened from the dashboard still knows if messages were trimmed even after 30-day telemetry pruning.

### Files Touched
- `Sources/BYOKchatProviderCore/ChatSettingsPolicy.swift` (new)
- `Sources/BYOKchatProviderCore/ConversationTypes.swift`
- `BYOKchat/Features/Chats/ChatView.swift`
- `BYOKchat/Features/Chats/MessageInfoView.swift`
- `BYOKmac/App/MacChatSettingsView.swift`
- `Tests/BYOKchatProviderCoreTests/` (unit tests for `ChatSettingsPolicy` and index serialization)

### Benefits
- **Single place to update** model sampling rules (`supportsSamplingControls`), temperature ranges, and `maxOutputTokens` validation whenever new models ship—iOS and macOS can no longer drift.
- **Consistent transparency** on iOS and macOS for prompt cache write tiers, cached pricing, and trimmed-context notices.
- **Fully backward-compatible** on-disk index decoding (missing field decodes as `nil` / `0`).

### Consequences & Trade-offs
- **Touches both iOS and macOS view files** (small, mechanical deletions of duplicated helpers + small additions to `MessageInfoView`).
- **Slightly larger `index.json` by ~1 field per trimmed conversation** (negligible—omitted when `nil` or `0`).

---

## Phase 5: Conversation Compaction *(Skipped)*

### What Changes (Plain English)
Right now, when a chat gets too long for a model's context window, BYOKchat simply drops the oldest turns. That loses important earlier context **and** causes prompt-caching misses on every subsequent turn because the start of the conversation keeps changing.

**Conversation Compaction** solves both problems by summarizing older turns into a single pinned "conversation memory" checkpoint:
1. **Data model (`ConversationTypes.swift`):**  
   Add an optional, backward-compatible `compaction: ChatContextCompaction?` struct on `ChatConversation`:
   - `summary: String` (the condensed summary of earlier turns)
   - `throughMessageID: ChatMessageID` (the last message covered by the summary)
   - `compactedMessageCount: Int`
   - `createdAt: Date`
   - `modelID: ModelID?`
   All original messages remain **untouched** in the conversation history for scrolling, searching, exporting, and analytics.
2. **Context builder (`ChatContextBuilder.swift`):**  
   When `conversation.compaction` exists and `throughMessageID` is still in `conversation.messages`:
   - Skip turns at or before `throughMessageID`.
   - Inject the pinned summary right after the system prompt (as a clearly delimited system or user context block).
   - Include all turns after `throughMessageID` (and fall back to tail truncation only if post-compaction turns themselves overflow).
   - If the user **edits** or **deletes** a message at or before `throughMessageID`, automatically invalidate/clear `conversation.compaction` so stale summaries never contradict edited history.
3. **Compaction service (`ChatRuntime` / `ConversationCompactor`):**  
   - **Manual trigger first ("Compact Conversation"):** Available in Chat Settings / toolbar menu (and inside the "messages omitted" banner as a 1-tap action). Calls the chat's active model with a structured summarization prompt covering decisions, facts, code/files, constraints, and open questions, and saves the checkpoint.
   - **Optional Auto-Compact toggle (off by default or opt-in):** Triggers automatically before sending when estimated input crosses ~80% of `inputBudget`, compacting the oldest ~50% of turns so a fresh, stable prefix stays cached for many more turns.
4. **UI (iOS & macOS):**
   - Subtle inline divider pill in the chat timeline at `throughMessageID` ("Compacted N earlier messages — View Summary / Reset").
   - Ability to inspect, edit, or clear the summary so the user is always in full control (BYOK principle: never hide what is sent to the model).

### Files Touched (High Level)
- `Sources/BYOKchatProviderCore/ConversationTypes.swift`
- `Sources/BYOKchatProviderCore/ConversationStore.swift` & `ConversationStore+Portability.swift`
- `Sources/BYOKchatProviderCore/ChatContextBuilder.swift`
- `Sources/BYOKchatProviderCore/ChatRuntime.swift` (or new `ChatCompactionService.swift`)
- `BYOKchat/Features/Chats/ChatView.swift`, `ChatView+Content.swift`
- `BYOKmac/App/MacChatPaneView.swift`, `MacChatSessionModel.swift`
- Unit tests across Core + iOS + macOS

### Benefits
- **Long chats stay coherent** instead of suddenly forgetting goals, constraints, and earlier code once the context window fills up.
- **Saves money & speeds up replies on long chats:** Compacting shrinks input tokens dramatically AND freezes the conversation prefix after compaction so prompt caching hits at ~90% again for the next several turns.
- **Non-destructive:** Full chat transcript stays readable and searchable; the user can inspect or clear the summary anytime.

### Consequences & Trade-offs
- **Extra paid API call when compacting:** Generating a summary consumes input + output tokens using the user's API key (which is why manual trigger or explicit opt-in is much safer for a BYOK app than silent surprise calls).
- **Information loss vs. raw verbatim history:** Summaries can miss exact code snippets, line numbers, or subtle phrasing from earlier turns—so keeping the recent tail verbatim (e.g. last 4–6 turns) and letting the user view/reset the summary is essential.
- **Portability / Export schema:** Adding an optional `compaction` field to `ChatConversation` is backward-compatible for decoding older backups, while older app versions opening a new export will simply ignore the unknown key.
- **Larger UX surface area:** Requires new UI states (compacting spinner, error handling if summarization fails, summary viewer/clear sheet, timeline divider) on both iOS and macOS—better suited as its own dedicated milestone (or v1.5) rather than rushing into v1.4.

---

## Recorded Decisions

1. **Selected phases:** **Phases 1, 2, and 3** (3 separate commits). **Phases 4 and 5 are skipped.**
2. **Phase 2 — Gemini implicit cache hits:** **Option A** — remove `hasUnpricedCharges` for `cachedContentTokenCount > 0` (since BYOKchat never creates explicit paid Gemini `cachedContent` storage resources) and update the corresponding unit test.
3. **Phase 3 — Anthropic & OpenRouter prompt caching:** **Option 1** — explicit block-level `cache_control: {"type": "ephemeral"}` on system + last tool + stable history breakpoint (native Anthropic + OpenRouter `anthropic/` and `google/gemini` models), plus conversation-scoped `prompt_cache_key` for OpenAI Responses.
4. **Phase 2 — Token Mix "Cache Write" display:** Keep **Cache Write** as a compact badge below the Token Mix bar; split **Output** vs **Reasoning** cleanly so slices sum to `totalTokens` without double-counting.
