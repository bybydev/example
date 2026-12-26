# Proposal: Conversation Branching / Forking

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores *proposed* conversation forking/branching options across `BYOKchatProviderCore`, iOS (`BYOKchat`), and macOS (`BYOKmac`). None of the proposed forking APIs, metadata fields, or UI flows exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

> **Status:** Proposal only (not implemented).

## Recommendation

**Support “Fork from here” into a new conversation. Hold off on in-place message tree branching (`< 1 / 2 >` inside a single chat).**

## Why Forking Fits BYOKchat

Currently, both `editUserMessageAndBeginTurn` and `beginRegeneration` in `Sources/BYOKchatProviderCore/ConversationStore.swift` are destructive (`removeSubrange`). For a BYOK client specifically, users often want to:

- Build up context, then **test another model or provider** (e.g., Claude vs. GPT vs. Gemini) from the exact same point.
- Explore a tangent or tweak `systemPrompt`, request options, or MCP tools without losing the original thread.
- Recover from a bad direction without wiping existing answers.

---

## Option A: “Fork from here” → New Conversation (Recommended)

Creates a new `ChatConversation` containing the message prefix up to the selected message, optionally storing lightweight lineage metadata (e.g., `forkedFromConversationID`, `forkedFromMessageID`).

### Why It Fits the Current Architecture

- **Zero breaking schema change:** Optional metadata fields stay backward-compatible with `ConversationShardRecord` v1 in `Sources/BYOKchatProviderCore/ConversationTypes.swift`.
- **Minimal blast radius:** `ChatContextBuilder`, `ChatRuntime`, shard LRU caching, backups/portability, and both iOS and macOS transcript renderers continue assuming a linear `messages: [ChatMessage]`.
- **Cheap attachments:** Attachments are already blob-referenced and deduplicated via `referencedAttachmentIDs()`, so forking a chat with images or files does not duplicate blob storage on disk or in backups.
- **Cleaner UX:** Forks show up naturally in search, projects, and the sidebar instead of being hidden behind `< 1 / 2 >` branch switchers.

### Codebase-Specific Edge Cases to Handle

1. **Usage & cost double-counting:** `Sources/BYOKchatProviderCore/UsageAnalytics.swift` sums `usage` across every message in every conversation. Copied prefix messages must either clear `usage` or be flagged as inherited so historical tokens and spend are not counted twice.
2. **Project & MCP inheritance:** A fork should inherit `systemPrompt`, `options`, project assignment (`Sources/BYOKchatProviderCore/ProjectWorkspace.swift`), and any chat-level MCP overrides (`Sources/BYOKchatProviderCore/MCPWorkspace.swift`).
3. **Full-text search duplicates:** `Sources/BYOKchatProviderCore/ConversationSearchIndexStore.swift` indexes every message in `conversation.messages`. Decide whether to accept duplicate search hits or skip indexing inherited prefix messages (e.g., via a `forkedPrefixCount` or per-message flag).
4. **Provider continuations:** `providerContinuation` on `ChatMessage` is already guarded by `canReplayProviderContinuation` in `Sources/BYOKchatProviderCore/ChatContextBuilder.swift`. Stripping it on fork (or verifying stateful Responses APIs do not collide when continuing from a forked thread) avoids subtle provider state issues.

---

## Option B: In-Place Message Tree (`< 1 / 2 >` Siblings)

Turns `messages` into a parent-linked DAG with an active branch pointer inside a single conversation (similar to ChatGPT or Claude).

### Why to Hold Off for Now

- **High architectural cost:** Linear `conversation.messages` is assumed across shard persistence, `ConversationShardRecord` versioning (likely requiring a `minimumReaderVersion` bump), portability and `Sources/BYOKchatProviderCore/ImportValidation.swift`, FTS indexing, usage analytics, `ChatRuntime`, and both iOS and macOS views.
- **UI/UX weight:** Branch switchers add visual chrome (especially on iOS), and users frequently forget older branches buried inside collapsed switches.
- **Narrow incremental payoff:** Only worth the complexity if non-destructive *in-place* edit/regenerate history within a single thread becomes a top user request.

---

## Suggested Rollout & Open Questions

If moving forward with **Option A**, implement the fork operation once in `BYOKchatProviderCore` and expose **“Fork from here”** in the message context menu, optionally showing a subtle **“Forked from …”** link in the new chat header.

Things to decide before implementing:

- **Target platform(s):** iOS, macOS, or both? (macOS can also pair naturally with opening a fork in a new window / side-by-side.)
- **Fork entry points:** Message context menu only, or also a **“Fork with another model…”** shortcut?
- **Inherited prefix accounting:** Strip `usage` from copied messages, or keep it visible in message details while excluding it from `UsageAnalytics`?
- **Search behavior:** Index copied prefix messages normally, or only index messages created after the fork point?
- **Title naming:** Default to `"<Original Title> (Fork)"` or regenerate a title once the user sends the first new message?
