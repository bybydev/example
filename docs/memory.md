# Unified Memory

Official documentation for BYOKchat's **Memory** feature across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

Memory combines two opt-in local capabilities under a single Settings area so users get cross-provider continuity across all built-in, local, and custom OpenAI-compatible providers:

| Capability | Tier | Default | Mechanism |
| :--- | :---: | :---: | :--- |
| **Saved Memories** | **Free** | **OFF** *(opt-in)* | Local editable list of short durable facts (`MemoryStore`, max **100 items**, **≤200 chars** each). Injected into the system prompt for all models (including non-tool models), plus the `manage_memory` tool on tool-capable models. |
| **Reference Past Chats** | **Pro** *(`chatSearch` entitlement)* | **OFF** *(opt-in)* | Local SQLite FTS5 search over earlier chats (`ConversationSearchIndexStore`) via `search_conversations` and `read_conversation_excerpt` tools on tool-capable models. |

> **Related:** [Built-In Client Tools](./built-in-tools.md) · [Prompt Caching](./prompt-caching.md) · [Reasoning & Tool-Call Timeline Design](./reasoning-timeline-design.md) · [Backup & Restore](./backup-restore.md)

---

## 1. Runtime Architecture & Lifecycle Matrix

```text
                       +-----------------------------------+
                       |        Settings -> Memory         |
                       |  [x] Saved Memories       (FREE)  |
                       |  [x] Reference Past Chats  (PRO)  |
                       +-----------------+-----------------+
                                         |
                                         v
+---------------------------------------------------------------------------------+
|                         ChatRuntime.send(...) (per turn)                        |
+---------------------------------------------------------------------------------+
|  Is Temporary Quick Chat or Starter Preview?                                    |
|    +-- YES --> Memory OFF (no prompt injection, no memory/past-chat tools)      |
|    +-- NO  --> Check BYOKFeatureFlags.memory, Settings & Pro chatSearch state:  |
|                                                                                 |
|  (A) SAVED MEMORIES (Free, if savedMemoriesEnabled == true)                     |
|      +-- System Prompt Injection (frozen once per turn for prompt caching)      |
|      +-- Tool Exposed (if model supports tools):                                |
|            manage_memory(action: save|update|delete, id?, content?)             |
|            --> writes to local MemoryStore (max 100 items, <=200 chars each)     |
|                                                                                 |
|  (B) REFERENCE PAST CHATS (Pro, if referencePastChatsEnabled && chatSearch)     |
|      +-- Tools Exposed (if model supports tools):                               |
|            1. search_conversations(query, limit?)                               |
|                 --> ConversationStore full-text search (SQLite FTS5)            |
|                 --> excludes active conversation + temporary/unindexed chats    |
|            2. read_conversation_excerpt(conversation_id, message_id?, window?)  |
|                 --> user/assistant text only (strips attachments/reasoning)     |
+---------------------------------------------------------------------------------+
```

| Scenario | Saved Memories | Reference Past Chats |
| :--- | :---: | :---: |
| Normal chat (Free) | ON *(if toggled)* | OFF *(Pro upsell in Settings)* |
| Normal chat (Pro) | ON *(if toggled)* | ON *(if toggled)* |
| Pro expires later | Still works | Locked at runtime *(saved preference & data preserved)* |
| macOS Temporary Quick Chat | Always OFF | Always OFF |
| Starter Preview | Always OFF | Always OFF |
| Model without tool calling | Read-only prompt injection | OFF *(requires tools)* |
| Backup / Export / Restore | Included (`BYOKBackupCategory.memory`) | Preference included *(FTS5 index rebuilds locally)* |
| Compile-time kill switch | `BYOKFeatureFlags.memory` (`-DBYOK_DISABLE_MEMORY`) | `BYOKFeatureFlags.memory` (`-DBYOK_DISABLE_MEMORY`) |

---

## 2. Storage, Prompt Injection & Guardrails

### Local Storage ([MemoryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MemoryStore.swift))
- Stored at `BYOKStorageLayout.memoryFile` (`memory-v1.json` in [StorageEnvironment.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageEnvironment.swift)) via `JSONFileMemoryWorkspacePersistence` (`MemoryWorkspaceState`, `schemaVersion = 1`).
- **Types:**
  - `MemoryItem`: `id: String`, `content: String` (trimmed, single-line normalized, ≤200 chars), `source: MemoryItemSource` (`.user` / `.assistant`), `createdAt`, `updatedAt`.
  - `MemorySettings`: `savedMemoriesEnabled: Bool = false`, `referencePastChatsEnabled: Bool = false`.
- **Limits & deduplication:**
  - Hard cap of **100 items** (`MemoryStore.maxItems`) and **200 characters** per item (`MemoryStore.maxItemLength`).
  - Case-insensitive duplicate rejection on `save` returns the existing item cleanly instead of creating duplicates.
- **Backup & restore:** Included under the selectable **Memory** category (`BYOKBackupCategory.memory`) in `.byokchat` archives, backward-compatible with older archives that omit memory data.

### Cache-Safe System Prompt Injection ([ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift), [ChatContextBuilder.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatContextBuilder.swift))
- `ChatRuntime` computes `turnMemoryContext` **once per turn** and freezes it across all tool-call continuation rounds so calling `manage_memory` in round 1 does not invalidate the cached system prefix on round 2 (see [prompt-caching.md](./prompt-caching.md)).
- Placed inside `messages[0]` (`.system`) after `conversation.systemPrompt` and before the local date/timezone line.
- When `items` is empty, no empty memory block is injected into the system prompt.

### UX & Privacy Guardrails
- **Zero composer clutter:** Managed exclusively under Settings—no composer pills, no `+` menu entries, and no inflation of the MCP `Tools · N` badge.
- **Timeline visibility:** All `manage_memory` and past-chat calls render inside the reasoning & tool-call timeline ([reasoning-timeline-design.md](./reasoning-timeline-design.md)) under the plain display names **`Memory`** and **`Past Chats`**.
- **Cross-provider disclosure:** Settings UI notes that enabled memories are sent to whichever provider the active chat uses and are disabled in Temporary Quick Chat.

---

## 3. Built-In Tools & Limits

All memory tools have `isUserConfigurable: false` in [BuiltInTools.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInTools.swift) and are gated by `BYOKFeatureFlags.memory`, `MemorySettings`, and `isPastChatSearchAllowed` (wired to `conversations.fullTextSearchEnabled()` / Pro `chatSearch`).

| Tool | Display Name | Per-Turn Cap | Key Limits & Behavior |
| :--- | :--- | :---: | :--- |
| `manage_memory` ([BuiltInMemoryTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInMemoryTool.swift)) | **Memory** | **10** calls/turn | `action`: `save` \| `update` \| `delete`; `content` ≤200 chars; enforces 100-item store cap |
| `search_conversations` ([BuiltInConversationSearchTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInConversationSearchTool.swift)) | **Past Chats** | **25** calls/turn *(shared)* | SQLite FTS5 search; **1–10** matches (default **5**), snippet ≤**280 chars**; excludes active & temporary chats |
| `read_conversation_excerpt` ([BuiltInConversationSearchTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInConversationSearchTool.swift)) | **Past Chats** | **25** calls/turn *(shared)* | Window **1–8** turns (default **4**); user/assistant text only; capped at **6,000 chars** (iOS) / **12,000 chars** (macOS) with untrusted-context framing |

Turn telemetry records `memoryCallCount` and `pastChatSearchCount` in [ChatRuntimeTelemetry.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Telemetry/ChatRuntimeTelemetry.swift).

---

## 4. Platform UI & Key Files

- **iOS (`BYOKchat`):**
  - **Settings entry:** `Settings → AI → Memory` in [SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift) pushing [MemorySettingsView.swift](../BYOKchat/Features/Settings/MemorySettingsView.swift) (backed by [MemoryManagementModel.swift](../BYOKchat/App/MemoryManagementModel.swift)).
  - Supports toggling Saved Memories, adding/editing/swipe-deleting/clearing memories (`N / 100`), and toggling Pro Reference Past Chats (with Pro upsell when Free).
- **macOS (`BYOKmac`):**
  - **Settings entry:** `MacMemorySettingsCard` inside `Settings → AI` ([MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift) & [MacMemorySettingsView.swift](../BYOKmac/App/MacMemorySettingsView.swift), backed by [MacMemoryModel.swift](../BYOKmac/App/MacMemoryModel.swift)).
  - [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) constructs Temporary Quick Chat with `memoryStore: nil` and `memoryEnabled: false`.
- **Core & Tests:**
  - [MemoryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MemoryStore.swift)
  - [BuiltInMemoryTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInMemoryTool.swift)
  - [BuiltInConversationSearchTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInConversationSearchTool.swift)
  - [MemoryTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/MemoryTests.swift)
  - [MacQuickChatTests.swift](../Tests/BYOKmacTests/MacQuickChatTests.swift)
