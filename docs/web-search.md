# Web Search

Official documentation for BYOKchat's native server-side web search feature across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> **Related:** [Built-In Client Tools](./built-in-tools.md) (`fetch_url` companion reader) · [Reasoning & Tool-Call Timeline Design](./reasoning-timeline-design.md) · [AI Providers](./ai-providers.md)

---

## 1. Overview & Controls

Web Search uses **native, server-side, model-decided search** on supported providers with zero extra search API keys.

- **Global Settings toggle (default ON):** Stored in `UserDefaults` under `byokchat.webAccess.webSearchEnabled` (default `true`):
  - **iOS:** `Settings → AI → Web Access → Web Search` ([WebAccessSettingsView.swift](../BYOKchat/Features/Settings/WebAccessSettingsView.swift), [AppPreferencesModel.swift](../BYOKchat/App/AppPreferencesModel.swift))
  - **macOS:** `Settings → AI → Web Access → Web Search` ([MacSettingsView.swift](../BYOKmac/App/MacSettingsView.swift), [MacPreferencesModel.swift](../BYOKmac/App/MacPreferencesModel.swift))
- **Runtime resolution ([ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift)):**
  - Wired via `isWebSearchEnabledProvider` in both main chats and macOS Temporary Quick Chat.
  - Automatically suppressed on **Starter Preview** conversations and whenever the active model's `.webSearch` capability is `.unsupported` (so switching a chat from OpenAI to Ollama never sends unsupported parameters).
- **Companion URL reader:** Local `fetch_url` (**Web Fetch**) sits alongside **Web Search** in `Settings → Web Access` and works across all tool-capable models (see [built-in-tools.md](./built-in-tools.md)).

---

## 2. Supported Providers & Wire Details (6 Providers)

Capability resolution lives in [ModelCapabilities.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelCapabilities.swift) (`ModelCapability.webSearch`). All other providers resolve to `.unsupported` for native web search.

| Provider | Adapter | Request Tool Payload | Streaming, Activity & Billing Behavior |
| :--- | :--- | :--- | :--- |
| **OpenAI** | [OpenAIResponsesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAIResponsesAdapter.swift) | `{"type": "web_search"}` in `tools` | Parses `web_search_call` stream/output events (`action.query`) and `url_citation` annotations; sets `hasUnpricedCharges = true` when searches execute. |
| **Anthropic** | [AnthropicMessagesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AnthropicMessagesAdapter.swift) | `{"type": "web_search_20250305", "name": "web_search", "max_uses": maxUses ?? 5}` in `tools` | Parses `server_tool_use` / `web_search_tool_result`, `citations` blocks/deltas, `usage.server_tool_use.web_search_requests`, and `pause_turn`; sets `hasUnpricedCharges = true` when executed. |
| **Gemini** | [GeminiGenerateContentAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/GeminiGenerateContentAdapter.swift) | `{"google_search": {}}` in `tools` | Guards older Gemini models that reject combining `google_search` with function declarations (`allowsWebSearchWithFunctionTools`); parses `groundingMetadata.webSearchQueries` & citations; sets `hasUnpricedCharges = true` when non-empty. |
| **xAI** | [XAIResponsesAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/XAIResponsesAdapter.swift) | `{"type": "web_search"}` in `tools` | Parses `web_search_call` stream/output events and `url_citation` annotations; sets `hasUnpricedCharges = true` when executed. |
| **OpenRouter** | [OpenAICompatibleAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter.swift) / [+Support](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift) | `{"type": "openrouter:web_search"}` in `tools` | Parses search activity and citations; leaves `hasUnpricedCharges = false` when `usage.cost` is reported (sets `true` only if `usage.cost` is absent and search ran). |
| **DeepSeek** | [OpenAICompatibleAdapter.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter.swift) / [+Support](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/OpenAICompatibleAdapter+Support.swift) | `{"type": "deepseek_web_search", "name": "deepseek_web_search"}` in `tools` | Parses server-side search activity and citations without entering the client MCP tool loop; token-billed (`hasUnpricedCharges = false`). |

---

## 3. Data Model, Citations, Billing & UI

- **Request & message types ([ProviderTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProviderTypes.swift), [ConversationTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationTypes.swift)):**
  - `ProviderRequestOptions.webSearch: WebSearchOptions?` (`enabled`, optional `maxUses`)
  - `ChatWebSearchActivity` (`id`, `query`, `status` [`.searching` / `.completed` / `.failed`], `resultCount`), persisted on `ChatMessage.webSearches` and kept strictly separate from `ChatToolRound` so server-side searches are never replayed as client `role: "tool"` messages
  - `ChatCitation` persisted on `ChatMessage.citations` and exported/imported via [ConversationStore+Portability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore+Portability.swift)
  - `ProviderUsage.webSearchCount: Int?`
- **Billing & Analytics ([UsageBilling.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/UsageBilling.swift), [UsageAnalytics.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/UsageAnalytics.swift), [UsageAnalyticsFormatting.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/UsageAnalyticsFormatting.swift)):**
  - Aggregates `webSearchCount` in `ChatUsageAggregate` and per-request `ChatRequestBilling`, formatting additional unpriced search counts (e.g. `+$N web searches`) in Message Info/Details and displaying a **Web searches** metric in Usage Analytics.
- **Telemetry ([ChatRuntimeTelemetry.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Telemetry/ChatRuntimeTelemetry.swift)):**
  - Logs `webSearchEnabled`, `webSearchCount`, and `citationCount` on completed turn events (never query text, preserving `TelemetryPrivacy`).
- **Transcript & Sources UI:**
  - Live and completed web search steps render inside the shared activity timeline ([reasoning-timeline-design.md](./reasoning-timeline-design.md)).
  - Clickable Sources open via `SFSafariViewController` on iOS ([AnswerPresentationViews.swift](../BYOKchat/Features/Chats/AnswerPresentationViews.swift)) and `MacAnswerSourcesPopover` / `NSWorkspace` on macOS ([MacAnswerSourcesSheet.swift](../BYOKmac/App/MacAnswerSourcesSheet.swift)).
  - On macOS, `MacChatToolsView` ([MacMCPViews.swift](../BYOKmac/App/MacMCPViews.swift)) also detects coexistence with active remote MCP search tools.

---

## 4. Known Limitations (Not Implemented)

- **Client-side BYOK `web_search` fallback:** Providers without native web search (Ollama, LM Studio, Together, Fireworks, NVIDIA, Groq, Mistral, custom OpenAI-compatible servers) do not currently have a built-in client-side search engine fallback (e.g., Brave / Tavily / Exa / SearXNG). Users on those providers can currently use **Web Fetch** (`fetch_url`) for explicit URLs or connect a remote Streamable HTTP MCP search server (such as Exa or Tavily via `MCPServerCatalog.json`).

---

## 5. Key Test Files

- [WebSearchTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/WebSearchTests.swift)
- [WebFetchTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/WebFetchTests.swift)
- [UsageBillingTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/UsageBillingTests.swift)
