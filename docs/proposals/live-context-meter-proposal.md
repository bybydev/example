# Proposal: Live Context-Fill Meter

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* live context-fill meter for `BYOKchatProviderCore`, macOS (`BYOKmac`), and iOS (`BYOKchat`). None of the proposed meter UI or live-estimation APIs exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

> **Status:** Proposal only (design draft — not implemented).
> **Scope:** Shared core (`BYOKchatProviderCore`), plus platform-specific UX options for macOS (`BYOKmac`) and iOS (`BYOKchat`).

---

## 1. Recommendation

**Support a live context-fill meter using progressive disclosure—not an always-loud progress bar.**

- **macOS:** Strong fit. A compact circular fill ring (or subtle `%` pill) in the composer footer or chat header with a detail popover gives power users immediate cost/truncation awareness without cluttering the transcript.
- **iOS:** Keep it quiet by default. Stay hidden in short chats and surface a compact indicator only when fill crosses a warning threshold, when a draft/attachment is about to cause truncation/overflow, or when earlier messages are already being omitted.

---

## 2. Current Baseline in This Codebase

Most of the underlying calculation and post-turn reporting already exists:

- **Context budgeting & estimation:** `ChatContextBuilder` ([ChatContextBuilder.swift](../../Sources/BYOKchatProviderCore/ChatContextBuilder.swift)) already handles:
  - `contextWindow` and `contextWindowKind` (`.combined` vs `.inputOnly`),
  - output token reserve (`ChatContextPolicy.outputReserve`) and safety margin,
  - byte/scalar heuristic token estimation (`estimateTokens(_:)`) for messages, reasoning, attachments (including unhydrated metadata-only rows), MCP tool definitions, tool calls/results, and provider continuations,
  - contiguous turn dropping (`omittedMessageCount`) and overflow detection (`ProviderError.contextWindowExceeded`).
- **Model metadata:** `ModelCatalog` ([ModelCatalog.swift](../../Sources/BYOKchatProviderCore/ModelCatalog.swift)) and provider discovery provide `contextWindow`, `contextWindowKind`, and `maxOutputTokens` when known.
- **Post-turn context analytics:** `ConversationContextUsage` ([UsageAnalytics.swift](../../Sources/BYOKchatProviderCore/UsageAnalytics.swift)) computes latest-turn fill using actual provider-reported `inputTokens` (falling back to `contextBuilt` telemetry estimates) and renders a **Context Window** card in:
  - iOS: `ConversationAnalyticsView.contextWindowCard` ([ConversationAnalyticsView.swift](../../BYOKchat/Features/Chats/ConversationAnalyticsView.swift))
  - macOS: `MacAnalyticsView.contextWindowCard` ([MacAnalyticsView.swift](../../BYOKmac/App/MacAnalyticsView.swift))
- **Post-truncation warning:** Both iOS ([ChatView+Content.swift](../../BYOKchat/Features/Chats/ChatView+Content.swift)) and macOS ([MacChatPaneView.swift](../../BYOKmac/App/MacChatPaneView.swift)) already show an omitted-messages banner *after* `conversation.lastContextOmittedMessageCount > 0`.

### What's Missing Today
Users currently get **reactive** feedback (after sending, or by opening Chat Analytics), not **proactive** feedback while composing, attaching files, enabling MCP tools, or switching to a smaller-window model.

---

## 3. Why It Fits (and Where It Can Backfire)

### Pros (BYOK-Specific Value)
1. **Cost visibility before spending:** BYOK users pay per input token (and cache misses). Seeing fill jump from `12%` to `74%` after attaching a large file or enabling an MCP server lets them act *before* paying for the turn.
2. **Pre-truncation warning:** Prevents silent context loss—users see that their next turn will drop earlier messages or fail with `contextWindowExceeded`.
3. **Multi-model / local-model legibility:** Switching from a 200k–1M cloud model to an 8k–32k local (Ollama / LM Studio) or custom model immediately communicates the tighter budget.

### Risks & Pitfalls
1. **Heuristic drift vs. provider truth:** `ChatContextBuilder.estimateTokens` is an approximation (~4 ASCII bytes/token; fixed `1,024` / `2,048` token estimates for binary images/files). If the live meter shows a hyper-precise number that jumps sharply once real `inputTokens` come back, users lose trust in it.
2. **Unknown context windows:** Custom OpenAI-compatible and local models frequently have `contextWindow == nil`, leaving no valid denominator for a percentage bar.
3. **Visual noise in short chats:** Most everyday chats stay at 1–5% of a 128k–1M window. A permanent gauge competes for space—especially in iOS's compact composer bottom bar ([ChatInputComposer.swift](../../BYOKchat/Features/Chats/ChatInputComposer.swift)).
4. **Main-thread typing lag:** Re-running full `ChatContextBuilder.build` across a large conversation on every keystroke will hurt typing responsiveness.
5. **Low utility without a next action:** Showing "86% full" is frustrating unless clicking/tapping it helps the user do something about it.

---

## 4. Proposed Core Design (`BYOKchatProviderCore`)

Add a lightweight, pure-Swift estimator API alongside `ChatContextBuilder` so both iOS and macOS share identical math and state rules.

### 4.1 Two-Stage Estimation (Fast While Typing)

Split live estimation into a **settled baseline** + an **incremental draft delta**:

1. **Settled Baseline (`ChatContextBaseline`)** — recomputed only when conversation messages, system prompt, target model/provider, `maxOutputTokens`, or enabled MCP tool definitions change:
   - Compute estimated breakdown via `ChatContextBuilder`:
     - `systemAndFixedTokens` (system prompt)
     - `toolDefinitionTokens` (active MCP/local tools)
     - `historyTokens` (eligible turns + reasoning + tool rounds)
     - `outputReserveTokens` and `safetyMarginTokens`
     - `inputBudget` (effective ceiling after `.combined` reserve + safety margin) and raw `contextWindow`
   - **Reality anchoring (recommended):** When the latest assistant message belongs to the *same* `(providerID, accountID, modelID)` and has real provider-reported `usage.inputTokens > 0` (and no tool/system-prompt change invalidated it):
     - Anchor baseline to `lastTurnActualInputTokens + estimate(lastAssistantOutputAndToolRounds)` (or track an observed scale factor / delta) so the meter stays aligned with real billing rather than drifting from provider tokenization.
     - Clearly flag `isEstimated: true` whenever draft text, pending attachments, or fallback estimation is included.

2. **Incremental Draft Delta (`ChatContextDraftEstimate`)** — cheap and debounced (~150–250 ms while typing, immediate on attachment add/remove):
   - Estimate only `draft` text + `pendingAttachments`.
   - Combine with the cached baseline to produce a `LiveContextMeterSnapshot`:
     ```swift
     public struct LiveContextMeterSnapshot: Sendable, Equatable {
       public let estimatedInputTokens: Int
       public let contextWindow: Int?
       public let inputBudget: Int?
       public let outputReserveTokens: Int
       public let projectedOmittedMessageCount: Int
       public let wouldExceedBudget: Bool
       public let isEstimated: Bool
       public let breakdown: Breakdown // system, tools, history, draft, attachments
     }
     ```

### 4.2 Denominator & Severity Semantics

- **Fill fraction:** Decide consistently whether the ring shows `estimatedInputTokens / inputBudget` (reflects actual remaining headroom before truncation/error) or `estimatedInputTokens / contextWindow` (matches `ConversationContextUsage.fillFraction` in Analytics).
  - *Recommendation:* Display `used / contextWindow` as the primary ratio for consistency with Chat Analytics, while coloring/warning based on `inputBudget`, `projectedOmittedMessageCount > 0`, and `wouldExceedBudget`.
- **Severity tiers** (aligned with existing `ConversationAnalyticsView` thresholds):
  - **Normal:** `< 75%` (or `< 80%`) and no projected omission.
  - **Warning (orange):** `>= 80%`, or `projectedOmittedMessageCount > 0`.
  - **Critical (red):** `>= 95%`, or `wouldExceedBudget == true` (single turn / fixed cost exceeds `inputBudget`).
- **Unknown window (`contextWindow == nil`):**
  - Hide the percentage ring; optionally show a subtle `~12.4k tok` label in the popover/analytics only (or hide the meter entirely in the composer).

---

## 5. UX Options by Platform

### 5.1 macOS (`BYOKmac`)
- **Placement options:**
  1. **Composer footer** (next to model/tools pills in [MacChatPaneView.swift](../../BYOKmac/App/MacChatPaneView.swift)) — closest to where the user types, attaches files, and switches models.
  2. **Chat header** (`MacChatHeader`) — keeps the composer uncluttered, though slightly farther from typing focus.
- **Visual form:** Small 14–16pt circular progress ring + optional compact `%` (e.g., `42%`), appearing once a chat has messages or a non-trivial draft/attachment.
- **Popover on click (or hover tooltip + click):**
  - Progress bar + `~42.1k / 200k tokens (21%)` (marked `Estimated` when draft/heuristic is involved).
  - Breakdown rows: System prompt, MCP tools, Conversation history, Draft & attachments, Output reserve.
  - Warning note if sending now will omit earlier messages or exceed the window.
  - Quick actions: **Open Chat Analytics**, **Switch Model**, **Start New Chat** (and later **Fork** / **Compact** if added).
- **Quick Chat (`MacQuickChatView.swift`):** Probably skip or only show on warning/overflow to keep Quick Chat minimal.

### 5.2 iOS (`BYOKchat`)
- **Visibility policy options:**
  - **Option A — Threshold-gated (Recommended):** Hidden during normal short chats; appears only when `fill >= 50–60%`, `projectedOmittedMessageCount > 0`, `wouldExceedBudget`, or large attachments push usage significantly.
  - **Option B — Always visible (tiny ring):** Always visible in the expanded composer row or navigation subtitle once the chat has messages.
  - **Option C — Opt-in preference:** Toggle in Settings ("Show Context Meter").
- **Placement:** Small ring/pill either above the composer (when warning/overflowing, similar to a compact status strip) or tucked into the expanded composer bar next to the target pill in [ChatInputComposer.swift](../../BYOKchat/Features/Chats/ChatInputComposer.swift).
- **Tap action:** Opens a compact breakdown sheet/popover or routes straight to `ConversationAnalyticsView` ([ConversationAnalyticsView.swift](../../BYOKchat/Features/Chats/ConversationAnalyticsView.swift)).

---

## 6. Relationship to Existing Banners & Future Features

- **Omitted-messages banner:** Today's post-send omitted banner can remain as an explicit notification after truncation occurs, or be consolidated into the meter's warning state so users don't see duplicate warnings.
- **Pairs well with future features:**
  - **Forking** ([forking-proposal.md](./forking-proposal.md)): Starting a fresh branch or switching to a larger-context model straight from the meter popover.
  - **Conversation compaction / summarization (future):** A live meter is the natural entry point for a "Summarize & continue in new chat" action when fill crosses ~80%.

---

## 7. Verification Plan (When Implemented)

Unit tests in `Tests/BYOKchatProviderCoreTests` (run in CI):
- Baseline + draft delta calculation matches `ChatContextBuilder.build` budget rules for both `.combined` and `.inputOnly` context windows.
- Reality anchoring uses latest assistant `usage.inputTokens` when `(providerID, accountID, modelID)` match, and cleanly invalidates back to heuristic estimation on model switch or system prompt / tool change.
- Attachment estimation handles both hydrated text attachments and unhydrated/binary attachments without crashing or underestimating.
- `projectedOmittedMessageCount` and `wouldExceedBudget` trigger accurately when a large draft or attachment is added.
- `contextWindow == nil` produces a safe `fillFraction == nil` snapshot.

---

## 8. Open Questions to Decide Before Building

1. **Target platform(s):** macOS only first, iOS only, or both together?
2. **Visibility default:** Always visible once a chat has messages (on macOS), threshold-gated (e.g., `>= 50%` on iOS), or user-configurable in Settings?
3. **Placement:** Composer footer vs. chat header?
4. **Denominator definition:** Show fill against raw `contextWindow` (matches Analytics) or against effective `inputBudget` (reflects exact truncation point)?
5. **Unknown `contextWindow` behavior:** Hide the meter completely, or show raw `~Xk tokens` without a ring?
6. **Reality anchoring vs. pure estimator:** Anchor to the last provider-reported `inputTokens` (more accurate after turn 1, slight jump on model switch) or always use `ChatContextBuilder`'s estimator (simpler, 100% deterministic)?
7. **Pairing with actions:** Just link to Chat Analytics + New Chat for v1, or wait until Fork / Summarize-to-New-Chat exists?
