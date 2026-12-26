# Built-In Client Tools

Official documentation for client-side built-in tools shipped in BYOKchat across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

Built-in tools execute locally in Swift inside the App Store sandbox (`ENABLE_APP_SANDBOX: YES`) at zero external API cost and work uniformly across all tool-capable models and providers (including local Ollama, LM Studio, and custom OpenAI-compatible servers).

---

## 1. Shipped Built-In Tools

All built-in tool identifiers and display metadata are defined in [BuiltInTools.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInTools.swift).

| Tool Name (`BuiltInToolID`) | Display Name | Default | Control & Entitlement | Temporary Quick Chat (macOS) | Starter Preview |
| :--- | :--- | :---: | :--- | :---: | :---: |
| `fetch_url` | **Web Fetch** | **ON** | Global toggle in `Settings → Web Access` (iOS) / `Settings → AI → Web Access` (macOS) | Enabled *(follows setting)* | Disabled |
| `run_js` | **JavaScript** | **ON** | Always-on ambient (`BYOKFeatureFlags.builtInRunJS`) | Enabled | Disabled |
| `manage_memory` | **Memory** | **OFF** | Opt-in in `Settings → Memory` (Free, `BYOKFeatureFlags.memory`) | Disabled | Disabled |
| `search_conversations` | **Past Chats** | **OFF** | Opt-in in `Settings → Memory → Reference Past Chats` (Pro `chatSearch`, `BYOKFeatureFlags.memory`) | Disabled | Disabled |
| `read_conversation_excerpt` | **Past Chats** | **OFF** | Same as `search_conversations` | Disabled | Disabled |

All five tools require a tool-capable model (`requiresModelTools == true`) and are surfaced transparently in the reasoning & tool-call timeline ([reasoning-timeline-design.md](./reasoning-timeline-design.md)) using `BuiltInToolDescriptor.displayName`.

---

## 2. Tool Specifications & Safety Limits

### Web Fetch (`fetch_url`)
Implemented in [BuiltInWebFetchTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInWebFetchTool.swift).

- **Purpose:** Fetches public webpages referenced or linked in conversation and extracts readable content (HTML, plain text, Markdown, JSON, XML, CSV via `HTMLTextExtractor`).
- **SSRF & privacy protections:**
  - `WebFetchURLValidator` blocks non-HTTP(S) schemes, credentials in URLs, localhost, and private/link-local/reserved IP ranges on the initial URL **and every redirect hop**.
  - Runs over an ephemeral, cookieless `URLSession` (`URLSessionWebFetchTransport`).
  - Wraps extracted output with `BuiltInWebFetchTool.untrustedContentNote` and automatically merges fetched URLs into `ChatMessage.citations` (Sources).
- **Limits:**
  - Max **25 calls per turn** (`BuiltInWebFetchTool.maxCallsPerTurn`)
  - **12 s** request timeout / **24 s** resource timeout (`defaultTimeout`)
  - Max **5** redirects (`defaultMaxRedirects`)
  - Max **2 MB** response body (`defaultMaxBytes`)
  - Output length: default **8,000 chars** on iOS / **16,000 chars** on macOS (clamped to **500–32,000 chars**)

### Sandboxed JavaScript (`run_js`)
Implemented in [BuiltInRunJSTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInRunJSTool.swift).

- **Purpose:** Ambient local `JavaScriptCore` evaluator for exact arithmetic, date/timezone calculations, regex, JSON/CSV transforms, and structured formatting.
- **Sandbox & safety:**
  - Runs in an isolated `JSContext` with no network, filesystem, or DOM APIs.
  - `JavaScriptLoopGuard` instruments loops to prevent runaway execution inside the App Store sandbox.
- **Limits:**
  - Max **25 calls per turn** (`BuiltInRunJSTool.maxCallsPerTurn`)
  - **2.0 s** execution timeout (`defaultTimeoutSeconds`)
  - Max **250,000** loop iterations (`defaultMaxLoopIterations`)
  - Max **16,000** input code chars (`maxCodeChars`), **8,000** output chars (`maxOutputChars`), **4,000** console log chars (`maxLogChars`)

### Saved Memories (`manage_memory`)
Implemented in [BuiltInMemoryTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInMemoryTool.swift) and [MemoryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MemoryStore.swift) (see [memory.md](./memory.md)).

- **Purpose:** Saves, updates, or deletes durable user facts and preferences stored locally across all providers. Saved memories are also injected into the system prompt in a cache-safe format when enabled.
- **Limits:**
  - Max **10 calls per turn** (`BuiltInMemoryTool.maxCallsPerTurn`)
  - Storage capped at **100 items**, **≤200 chars** per item (`MemoryStore.maxItems`, `MemoryStore.maxItemLength`)

### Reference Past Chats (`search_conversations` & `read_conversation_excerpt`)
Implemented in [BuiltInConversationSearchTool.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInConversationSearchTool.swift) backed by [ConversationSearchIndexStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationSearchIndexStore.swift).

- **Purpose:** Searches past conversations locally via SQLite FTS5 (`search_conversations`) and reads bounded message excerpts around matched turns (`read_conversation_excerpt`), excluding the active conversation.
- **Entitlement:** Requires BYOK Pro (`chatSearch`) in addition to the user opt-in toggle under `Settings → Memory`.
- **Limits:**
  - Shared **25 calls per turn** cap (`BuiltInConversationSearchTool.maxCallsPerTurn`)
  - Search results: **1–10** matches (default **5**), snippet max **280 chars**
  - Excerpt window: **1–8** messages (default **4**), max **6,000 chars** on iOS / **12,000 chars** on macOS

---

## 3. Runtime Architecture & Controls

### Execution & Turn Limits
- **`BuiltInToolRuntime` ([BuiltInTools.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInTools.swift)):** Conforms to `ChatConversationToolExecuting`. Computes available tool definitions per conversation, enforces Starter Preview / Settings / Pro / feature-flag gates at both discovery and execution time, and delegates non-built-in local tools to an optional `extraLocalRuntime`.
- **`ChatRuntime` ([ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift)):**
  - Enforces a **100-round** consecutive tool-call limit per turn (`maxToolRounds`), prompting the model to answer with gathered information if the cap is reached.
  - Tracks per-tool call counts per turn (`webFetchCount`, `runJSCount`, `memoryCallCount`, `pastChatSearchCount`) and records them in turn telemetry (`ChatRuntimeTelemetry`).
- **Coexistence with Remote MCP:** `MCPConversationToolRuntime` composes `BuiltInToolRuntime` alongside connected Streamable HTTP MCP servers so built-in and remote tools can run in the same turn without name collisions.

### Compile-Time Feature Flags
Defined in [BYOKFeatureFlags.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BYOKFeatureFlags.swift) and shared across core, iOS, and macOS:

| Flag | Default | Compile-Time Disable Condition | Effect |
| :--- | :---: | :--- | :--- |
| `injectCurrentDateContext` | `true` | `-DBYOK_DISABLE_DATE_CONTEXT` | Injects local calendar date & timezone (without clock time, preserving prompt caching) into system context |
| `builtInRunJS` | `true` | `-DBYOK_DISABLE_RUN_JS` | Exposes `run_js` on tool-capable models |
| `memory` | `true` | `-DBYOK_DISABLE_MEMORY` | Enables Unified Memory (`manage_memory`, `search_conversations`, `read_conversation_excerpt`) |

### Platform Settings Wiring
- **Web Fetch (`byokchat.webAccess.webFetchEnabled`, default `true`):**
  - iOS: [WebAccessSettingsView.swift](../BYOKchat/Features/Settings/WebAccessSettingsView.swift) & [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift)
  - macOS: [MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift) & [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift)
- **Temporary Quick Chat (macOS):** [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) constructs an isolated in-memory `BuiltInToolRuntime` with `memoryStore: nil` and `memoryEnabled: false`, keeping `fetch_url` (following `webFetchEnabled`) and `run_js` available while keeping personal memory and past-chat recall off.

---

## 4. Related Capabilities & Tests

- **Native Server-Side Web Search:** Handled at the provider adapter level (not a client-side tool); see [web-search.md](./web-search.md).
- **Test suites:**
  - [WebFetchTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/WebFetchTests.swift)
  - [RunJSTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/RunJSTests.swift)
  - [MemoryTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/MemoryTests.swift)
  - [ToolCallingTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ToolCallingTests.swift)
