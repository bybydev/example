# Starter Preview

Official status and reference documentation for BYOKchat's Starter Preview feature across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> [!IMPORTANT]
> **Implemented in source, currently hard-disabled.**
> `StarterPreviewConfiguration.isFeatureEnabled` is set to `false` in [StarterPreviewTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewTypes.swift). In current builds on both iOS and macOS, Starter Preview is hidden, unconfigured installs go straight to Add Provider, and no requests are sent to the preview proxy.

---

## 1. Kill Switch & Build Plumbing

- **Compile-time kill switch:** `StarterPreviewConfiguration.isFeatureEnabled = false` ([StarterPreviewTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewTypes.swift)).
  - `StarterPreviewConfiguration.fromBundle(_:)` immediately returns `nil` while `isFeatureEnabled == false`, leaving `StarterPreviewService` unconstructed in `BYOKCoreServices` and keeping all Starter Preview UI hidden across iOS and macOS.
- **Build & Xcode Cloud configuration (inactive while disabled):**
  - [project.yml](../project.yml) defines `BYOK_STARTER_PROXY_URL`, `BYOK_STARTER_APP_ID`, and `AI_PROXY_APP_KEY_BYOKCHAT` (mapped into `Info.plist` keys `BYOKStarterProxyBaseURL`, `BYOKStarterAppID`, and `BYOKStarterAppKey`).
  - [ci_pre_xcodebuild.sh](../ci_scripts/ci_pre_xcodebuild.sh) and [ci_post_xcodebuild.sh](../ci_scripts/ci_post_xcodebuild.sh) support injecting and verifying `BYOKStarterAppKey` when `AI_PROXY_APP_KEY_BYOKCHAT` is set in CI.

---

## 2. Implemented Architecture & Active Invariants

Even while hard-disabled for new chats, several shared invariants remain active in the codebase to protect existing starter conversations and keep the feature cleanly isolated:

- **Virtual target IDs (`StarterPreviewTarget` in [StarterPreviewTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewTypes.swift)):**
  - Uses synthetic identifiers (`providerID`, `accountID`, `modelID`) that are never persisted as a `ProviderAccount`.
- **Runtime routing (`RoutingStreamingRuntime` in [StarterPreviewService.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewService.swift)):**
  - Conforms to `ProviderStreamingRuntime`, routing `StarterPreviewTarget.isStarterAccount(_:)` calls to `StarterPreviewService` and all user-configured accounts to `ProviderRuntime`.
- **Tool & feature isolation:**
  - [BuiltInTools.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInTools.swift) disables all built-in tools (`fetch_url`, `run_js`, `manage_memory`, `search_conversations`, `read_conversation_excerpt`) on Starter Preview conversations.
  - Attachments and MCP tools are disabled on Starter Preview turns.
- **Backup & restore compatibility:**
  - [ImportValidation.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ImportValidation.swift) and [ProjectAwareDataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift) allow restoring chats whose `accountID` is the virtual Starter Preview target without requiring a persisted provider account (see [backup-restore.md](./backup-restore.md)).

---

## 3. Existing Proxy Backend Implementation (Inactive)

The currently implemented `StarterPreviewService` ([StarterPreviewService.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewService.swift)) targets an external OpenAI-compatible proxy (`https://api.133043.xyz`, app ID `byokchat`):

- **Headers:** `X-App-ID`, `X-App-Key`, `X-Installation-ID` (Keychain-backed per-device UUID), plus optional `X-App-Version`, `X-App-Build`, `X-Request-ID`.
- **Endpoints:**
  - `GET /v1/status` — hydrates lifetime quota (`limit`, `used`, `remaining`) without spending units.
  - `POST /v1/chat/completions` — OpenAI-compatible SSE streaming (`model: "starter-preview"`, `max_tokens: 2048`) with optional `X-Quota-Remaining` / `X-Quota-Limit` response headers.
- **Error mapping:** Maps `lifetime_quota_exceeded` / `monthly_quota_exceeded` to `ProviderError.starterQuotaExhausted`, and budget/service/auth errors (`app_budget_reached`, `service_disabled`, `unauthorized`, etc.) to `ProviderError.starterUnavailable` so the UI falls back to Add Provider.

---

## 4. Future Re-Enablement Options (Not Implemented)

If Starter Preview is turned back on in the future, it does **not** need to stay tied to the remote proxy server:

- Because `RoutingStreamingRuntime` dispatches through the `ProviderStreamingRuntime` protocol, the remote `StarterPreviewService` backend could be swapped for:
  - **An on-device local model** (e.g. Apple Foundation Models or a lightweight local model), or
  - **A local scripted / mock demo responder** (zero backend cost, zero network calls, instant offline showcase of BYOKchat's streaming, Markdown, math, code, and diagram rendering)
- Either option can reuse the existing `StarterPreviewTarget`, quota/availability state, and iOS/macOS handoff UI (`StarterPreviewModel` / `MacStarterPreviewModel`) without re-architecting the chat shell.

---

## 5. Key Source & Test Files

- **Core:**
  - [StarterPreviewTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewTypes.swift)
  - [StarterPreviewService.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StarterPreviewService.swift)
- **iOS:**
  - [StarterPreviewModel.swift](../BYOKchat/App/StarterPreviewModel.swift)
  - [StarterPreviewViews.swift](../BYOKchat/Features/Chats/StarterPreviewViews.swift)
- **macOS:**
  - [MacStarterPreviewModel.swift](../BYOKmac/App/MacStarterPreviewModel.swift)
- **Tests:**
  - [StarterPreviewTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/StarterPreviewTests.swift)
