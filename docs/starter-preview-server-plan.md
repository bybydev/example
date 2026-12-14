# Starter Preview Server Plan

> **Status:** App implementation complete (core, iOS, macOS, unit tests). Waiting on `POST /v1/chat/completions` deployment on `../ai-proxy-server`.
> **Scope:** Shared core (`BYOKchatProviderCore`), iOS (`BYOKchat`), macOS (`BYOKmac`), and external proxy service (`../ai-proxy-server` at `https://api.133043.xyz/`).

---

## 1. Goal & Summary

Let first-time users on **all iOS and macOS devices** send real AI messages immediately after installing BYOK Chat—before creating an API key—by routing **10 lifetime free Starter Preview messages** per installation through `../ai-proxy-server` (`https://api.133043.xyz/`, registered app ID `byokchat`, `attestMode: disabled`).

Once the 10-message lifetime quota is used, the app prompts the user to connect their own provider API key (or a local Ollama / LM Studio server) and lets them continue the same conversation.

### Problem Observed Today
Analytics show many new installs stop at the **Providers** screen right after onboarding. Users are currently asked to leave the app, create a provider account, and generate an API key before experiencing any value. Starter Preview removes that day-0 wall so users experience native speed and rich rendering first, then converts them into configured BYOK users with a smoother provider-setup handoff.

### Why This Approach Fits BYOK Chat
- **100% device coverage:** Works on every supported iPhone and Mac, including macOS 15 and devices without Apple Intelligence.
- **Strong first impression:** Real DeepSeek / OpenRouter answers showcase BYOK Chat’s streaming/rendering, syntax highlighting, LaTeX, and Mermaid on the user’s own prompts.
- **Reuses existing infrastructure:** `../ai-proxy-server` already owns app auth, D1 lifetime quotas, request idempotency, attempt diagnostics, and provider budgets.
- **Protects the BYOK brand:** Strictly a 10-message lifetime **Starter Preview**, never a managed subscription or credit reseller.

---

## 2. Alternatives Considered

| Option | Pros | Why Deferred / Rejected |
|---|---|---|
| **Starter Preview Proxy (This Plan)** | 100% device support, real answers, tiny cost, reuses `../ai-proxy-server` | Needs one chat capability on `ai-proxy-server` + clear starter privacy note |
| **Apple Foundation Models (AFM)** | Zero backend, zero download, works offline | Unavailable on macOS 15 and non-Apple-Intelligence hardware; small ~4k context & stricter guardrails |
| **Bundled / Downloadable Local LLM (MLX / llama.cpp)** | Offline, works on older OS/hardware | Large download (500 MB–2+ GB) kills instant onboarding; weak <2B models hurt first impression; overlaps with Ollama / LM Studio |
| **Scripted Example / Demo Model** | $0 cost, zero backend, 100% devices | Users cannot ask their own real questions before entering an API key |
| **Full Paid Managed AI (IAP Credits / Subscription)** | Bigger mainstream market | Apple 15–30% IAP cut, credit ledger, auth, refunds/support, and conflicts with core BYOK positioning |

---

## 3. Phase 0: Server Prerequisite (`../ai-proxy-server`)

Both `BYOKchat` (iOS) and `BYOKmac` (macOS) share `PRODUCT_BUNDLE_IDENTIFIER: com.hoangbkit.byokchat` and `DEVELOPMENT_TEAM: J458WW3452` ([project.yml](../project.yml)), matching the existing `byokchat` app registration in `../ai-proxy-server/config/catalog.yml`:

```yaml
- id: byokchat
  bundleId: com.hoangbkit.byokchat
  teamId: J458WW3452
  displayName: BYOKchat
  enabled: true
  freeQuotaPeriod: lifetime
  freeMonthlyUnits: 10
  paidMonthlyUnits: 0
  monthlyBudgetMicrousd: 1000000
  attestMode: disabled
  unattestedFreeMonthlyUnits: 10
  maxEntitlementInstallations: 1
  provider: deepseek
  primaryModelKey: deepseek:flash
  fallbackModelKey: null
  capabilities: []
```

### Required Before Client Calls Succeed (Owned by Server Repo)
1. **Deploy `POST /v1/chat/completions` (OpenAI-compatible SSE streaming)** on `../ai-proxy-server`:
   - Authenticates `X-App-ID: byokchat`, `X-App-Key`, `X-Installation-ID` (`attestMode: disabled`).
   - Enforces the `byokchat` 10-message lifetime free quota in D1, pins the server model (`deepseek:flash` + optional OpenRouter failover), strips tools/attachments, and streams OpenAI Chat Completions SSE (`data: {"choices":[{"delta":{"content":"..."}}]}` + usage + `data: [DONE]`).
   - Optionally returns `X-Quota-Remaining` and `X-Quota-Limit` headers on `200 OK` responses so the app badge updates immediately without an extra `/v1/status` round-trip.
2. **Provision production `X-App-Key`** for `byokchat` on `https://api.133043.xyz/` and inject via `AI_PROXY_APP_KEY_BYOKCHAT` build setting (or Debug scheme env var).

### Confirmed Wire Contract (`https://api.133043.xyz`)
- **Required headers on all requests:**
  - `X-App-ID: byokchat`
  - `X-App-Key: <byokchat-app-key>` (16–512 chars)
  - `X-Installation-ID: <stable-uuid>` (8–256 chars, stored in Keychain per device)
  - Optional: `X-App-Version`, `X-App-Build`, `X-Request-ID`
  - No App Attest headers (`attestMode: disabled`).
- **`GET /v1/status`** — hydrates quota without spending units (`usage: { limit, used, remaining, period: "lifetime", resetsAt: null, totalRemaining }`).
- **`POST /v1/chat/completions`** — OpenAI-compatible SSE stream:
  - Request: `{ model: "starter-preview", messages: [...], stream: true, stream_options: { include_usage: true }, max_tokens: 2048 }`
  - Response: `text/event-stream` with standard OpenAI delta chunks + optional `X-Quota-Remaining` / `X-Quota-Limit` headers (and fallback JSON response decoding supported defensively).
- **Error codes handled explicitly** (from `../ai-proxy-server/src/core.ts`):
  - `lifetime_quota_exceeded` / `monthly_quota_exceeded` → sets `remaining = 0`, throws `ProviderError.starterQuotaExhausted`, displays completion handoff card.
  - `app_budget_reached`, `global_budget_reached`, `service_disabled`, `app_disabled`, `capability_disabled`, `model_unavailable`, `installation_disabled`, `unauthorized` → marks Starter Preview unavailable and falls back gracefully to Add Provider.
  - `rate_limited`, `provider_timeout`, `provider_rate_limited`, `provider_unavailable` → retryable error without decrementing quota.

---

## 4. Product & UX Lifecycle (iOS & macOS)

### 4.1 First Launch (0 Configured Providers)
- Skip forcing the Providers screen after onboarding ([BYOKOnboardingView.swift](../BYOKchat/App/BYOKOnboardingView.swift)) or on macOS first launch.
- When `ProviderWorkspaceState.accounts` is empty and Starter Preview is enabled (`remaining > 0`):
  - Auto-select **Starter Preview** so the composer is ready immediately.
  - Display an upfront quota badge from message #1: `Starter Preview · 10 left`.
  - Keep **"Add API Key"** one tap/click away at all times so power users can skip Starter Preview immediately.
  - Show 2–3 optional starter prompt chips on an empty Starter chat (e.g., code, Mermaid diagram, LaTeX/table) so users can test rich rendering in one tap.

### 4.2 Quota Exhaustion (`0 left`)
- Never show a raw HTTP error or surprise paywall.
- Render an in-chat completion card:
  - Headline: *"Starter Preview complete"*
  - Copy: *"Connect your own API key to keep chatting directly with providers—free tiers are available on Gemini, Groq, and OpenRouter, or connect local Ollama / LM Studio."*
  - Primary CTA: **Add Provider**.
- **Seamless continuation:** After adding a real provider, allow switching the existing Starter chat to the new provider and continuing without losing history.

### 4.3 After Adding a Real Provider
- Switch the default target to the newly added provider.
- **Auto-hide Starter Preview** from active target pickers once the user has ≥ 1 real provider configured (existing starter chats remain readable in history and can be continued on any real provider).
- **Zero proxy calls for existing BYOK users:** Only call `GET /v1/status` when `accounts.isEmpty` (or when opening an existing unfinished starter chat with 0 providers).

### 4.4 Starter Mode Feature Boundaries
- **Always free:** Never gate Starter Preview behind Pro.
- **Text-only:** Disable image/file attachments and camera capture while Starter Preview is active (*"Connect a provider to attach images & files"*).
- **No MCP tools / reasoning effort toggles:** Keep Starter Preview fast, bounded, and simple.
- **Usage & Analytics:** Display `$0` / *"Starter Preview"* cleanly without polluting paid provider spend charts.
- **Backup & Portability:** Never export Starter Preview as a user provider account in `.byokchat` backups ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift)); starter chat transcripts remain normal exportable chats.

### 4.5 Friendlier "Add Provider" Handoff (Avoid Moving Drop-Off to Message #10)
Starter Preview fixes the **message 0** wall, and pairing it with a simpler provider-setup flow lifts conversion at message 10:
- **Highlight "Free to start" providers** at the top of Add Provider (**Google Gemini**, **Groq**, **OpenRouter**) alongside the full catalog ([ConnectionsView.swift](../BYOKchat/Features/Providers/ConnectionsView.swift), [MacProviderViews.swift](../BYOKmac/App/MacProviderViews.swift)).
- **Direct "Get API Key ↗" deep link + 2-step micro-copy** inside the provider editor ([ConnectionEditorView.swift](../BYOKchat/Features/Providers/ConnectionEditorView.swift) / macOS provider editor): *"1. Create a free key → 2. Paste it below"*.
- **macOS local shortcut:** Clearly highlight **Ollama / LM Studio** (and optionally check `localhost` for running servers).

---

## 5. Implementation Plan by Layer

### Phase 1: Shared Core (`BYOKchatProviderCore`)
Model Starter Preview as a reserved virtual target so it never enters `ProviderWorkspaceState.accounts`, Keychain API-key storage, or `.byokchat` backup exports.

1. **New `StarterPreviewTypes.swift`:**
   - Reserved constants:
     - `StarterPreviewTarget.providerID = ProviderID("starter-preview")`
     - `StarterPreviewTarget.accountID = ProviderAccountID("starter-preview")`
     - `StarterPreviewTarget.modelID = ModelID("starter-preview")`
     - `StarterPreviewTarget.isStarterAccount(_:)`
   - `StarterPreviewConfiguration` (`baseURL`, `appID`, `appKey`, `capability`, `appVersion`, `appBuild`).
   - `StarterPreviewQuota` (`limit`, `used`, `remaining`, `totalRemaining`) and `StarterPreviewAvailability` (`.unknown`, `.available(StarterPreviewQuota)`, `.exhausted(StarterPreviewQuota)`, `.unavailable(message:)`).
2. **New `StarterPreviewService.swift`:**
   - Actor performing `GET /v1/status` and `POST /v1/ai/generate` with `X-App-ID`, `X-App-Key`, `X-Installation-ID`, `X-App-Version`, `X-App-Build`.
   - Generates a fresh UUID `requestId` per generation attempt, trims/validates text-only history to stay within `maxInputChars`, updates cached quota from `usage`, and emits `ProviderStreamEvent` (`.textDelta` + `.completed`).
   - Maps `ai-proxy-server` error codes into typed `ProviderError` cases (e.g., `.starterQuotaExhausted`, `.starterUnavailable(String)`).
3. **Runtime wiring ([BYOKCoreServices.swift](../Sources/BYOKchatProviderCore/BYOKCoreServices.swift) & [ChatRuntime.swift](../Sources/BYOKchatProviderCore/ChatRuntime.swift)):**
   - Add `RoutingProviderStreamingRuntime` conforming to `ProviderStreamingRuntime` ([ChatRuntime.swift](../Sources/BYOKchatProviderCore/ChatRuntime.swift#L3-L8)) that routes `starter-preview` account IDs to `StarterPreviewService` and all other accounts to `ProviderRuntime`.
   - Expose `starterPreviewService: StarterPreviewService?` on `BYOKCoreServices` (nil when `StarterPreviewConfiguration` is absent/disabled).
   - Update [ChatRuntime.swift](../Sources/BYOKchatProviderCore/ChatRuntime.swift#L244-L272) (plus lines 332 and 424):
     - When `StarterPreviewTarget.isStarterAccount(conversation.accountID)` is true, skip `providerState.accounts` lookup and resolve a fixed synthetic `ModelCapabilities` profile (text-only, no attachments, no tools, no reasoning, modest context window aligned with `maxInputChars`, `$0` cost).
4. **Analytics ([BYOKProductAnalytics.swift](../Sources/BYOKchatProviderCore/BYOKProductAnalytics.swift)):**
   - Add dimension `starterPreview = "starter_preview"`.
   - Add events: `starter_preview_first_message_sent`, `starter_preview_quota_exhausted`, `starter_preview_get_key_opened`, `connection_created_after_starter`.

### Phase 2: App Config & Stable Installation ID (Both Targets)
1. **Build config ([project.yml](../project.yml)):**
   - Inject `BYOK_STARTER_PROXY_URL` (`https://api.133043.xyz`) and `AI_PROXY_APP_KEY_BYOKCHAT` into both `BYOKchat` and `BYOKmac` Info.plist via `.xcconfig` / CI build settings (never commit raw production keys to source).
   - If `AI_PROXY_APP_KEY_BYOKCHAT` is missing/blank, Starter Preview stays disabled and the app falls back to the existing `"Connect your AI"` empty state.
2. **Keychain `X-Installation-ID`:**
   - Generate a UUID once per device and persist it in Keychain (e.g., `com.hoangbkit.byokchat.starter.installation-id`) so it matches `ai-proxy-server`’s `lifetime` installation bucket across launches and casual reinstalls.

### Phase 3: iOS (`BYOKchat`)
1. **Starter state model (`StarterPreviewModel.swift` / `AppModel.swift`):**
   - `@Observable` wrapper around `StarterPreviewService` exposing `availability`, `remainingMessages`, `canSend`, and `refreshIfNeeded()`.
   - Only call `GET /v1/status` when `providersModel.accounts.isEmpty`.
2. **Empty-provider readiness & creation:**
   - [ChatManagementModel.swift](../BYOKchat/App/ChatManagementModel.swift#L622-L654): when `accounts.isEmpty && starterPreview.canSend` (and `projectID == nil`), allow creating/sending conversations targeting `StarterPreviewTarget`.
   - [ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift#L2285-L2345): treat `accounts.isEmpty && starterPreview.canSend` as ready-to-chat instead of `.noConnection`.
3. **Composer, target picker & completion handoff:**
   - [ChatInputComposer.swift](../BYOKchat/Features/Chats/ChatInputComposer.swift), [NewChatInputComposer.swift](../BYOKchat/Features/Chats/NewChatInputComposer.swift), [TargetPickerView.swift](../BYOKchat/Features/Chats/TargetPickerView.swift):
     - Show `Starter Preview · N left` pill (tap opens concise info popover + **Add Provider** CTA).
     - Disable attachments, camera capture, reasoning picker, and MCP tools while on Starter Preview.
     - Render 2–3 starter prompt chips on empty starter chat.
     - Render the in-chat completion card when `remaining == 0` (or `.starterQuotaExhausted`), and auto-hide Starter Preview once a real account is created.
4. **Friendlier Provider Setup:**
   - [ConnectionsView.swift](../BYOKchat/Features/Providers/ConnectionsView.swift) & [ConnectionEditorView.swift](../BYOKchat/Features/Providers/ConnectionEditorView.swift): add **"Free to start"** section (Gemini, Groq, OpenRouter) + **"Get API Key ↗"** link.

### Phase 4: macOS (`BYOKmac`)
1. **Starter state model (`MacStarterPreviewModel.swift` / [MacAppModel.swift](../BYOKmac/App/MacAppModel.swift)):**
   - Mirror iOS model; only call `GET /v1/status` when `providers.accounts.isEmpty`.
2. **Chat session & main pane:**
   - [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift#L930-L965) (and line 1071): fall back to `StarterPreviewTarget` when `accounts.isEmpty && starterPreview.canSend`.
   - [MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift#L1978-L2030) (plus composer lines 2935, 3266): replace `guidedSetupHero(.noConnection)` with a ready Starter Preview composer + `Starter Preview · N left` badge, disabled attachment/MCP/reasoning controls, and the in-chat quota-exhausted card.
   - Auto-hide Starter Preview once ≥ 1 real provider exists and allow continuing existing starter chats on the new provider.
3. **Menu Bar Quick Chat ([MacQuickChatModel.swift](../BYOKmac/App/MacQuickChatModel.swift), [MacQuickChatView.swift](../BYOKmac/App/MacQuickChatView.swift)):**
   - Allow Starter Preview sends when `accounts.isEmpty && starterPreview.canSend`; show Add Provider CTA when exhausted.
4. **Friendlier Provider Setup ([MacProviderWorkspaceView.swift](../BYOKmac/App/MacProviderWorkspaceView.swift), [MacProviderViews.swift](../BYOKmac/App/MacProviderViews.swift)):**
   - Add **"Free to start"** providers (Gemini, Groq, OpenRouter) + **"Get API Key ↗"** links + clear Ollama / LM Studio highlighting.

---

## 6. Activation Funnel & Analytics

Track using [BYOKProductAnalytics.swift](../Sources/BYOKchatProviderCore/BYOKProductAnalytics.swift) (fixed categories only, zero prompt/user content):
- **`onboarding_completed` → `starter_preview_first_message_sent`:** Measures day-0 activation lift vs. prior Providers-screen drop-off.
- **`starter_preview_first_message_sent` → `connection_created_after_starter`:** North-star metric measuring whether Starter Preview converts installs into real BYOK users.
- **`starter_preview_quota_exhausted` vs. `connection_created_after_starter`:** High exhaustion with low conversion signals friction in key creation (or future demand for a paid managed tier).
- **`starter_preview_get_key_opened` (by provider kind):** Measures which free-tier onboarding link converts best.

---

## 7. Privacy & App Store Review Notes

- **Clear disclosure:** Inform users in the Starter Preview popover/banner that Starter Preview sends up to 10 lifetime messages through BYOK Chat’s preview server (`api.133043.xyz`) without storing prompt contents, and that user API keys connect directly from device to provider.
- **No prompt logging on proxy:** Ensure `../ai-proxy-server` does not retain prompt bodies for `byokchat` (only operational metadata, hashed installation ID, and quota counts).
- **App Store Review:** Mention Starter Preview in App Review Notes so reviewers on both iOS and macOS can test live AI chat immediately without test keys. Review App Store Privacy labels for transient starter relay traffic.

---

## 8. Verification & Rollout Checklist

- **Core unit tests (`Tests/BYOKchatProviderCoreTests`):**
  - Header construction (`X-App-ID: byokchat`, `X-App-Key`, `X-Installation-ID`) and `/v1/status` + `/v1/ai/generate` encoding/decoding.
  - Quota updates (`usage.remaining`), `lifetime_quota_exceeded` → `.starterQuotaExhausted`, and `app_budget_reached` / `service_disabled` → graceful unavailable state.
  - `ChatRuntime` turn execution with `starter-preview` account ID without touching `ProviderWorkspaceState`.
  - `.byokchat` backup export/import confirming Starter Preview is never exported as a provider account while starter conversations export normally.
- **Manual E2E checks (iOS & macOS against `https://api.133043.xyz/`):**
  1. Fresh install (0 providers) → opens ready in Starter Preview (`10 left`) → send message #1 → receives reply, badge updates to `9 left`.
  2. Relaunch app → `/v1/status` restores `9 left`.
  3. Exhaust quota (`0 left`) → completion card appears → tap **Add Provider** → configure real key → continue same chat → Starter Preview disappears from target picker.
  4. Existing user with ≥ 1 provider → verify zero requests are made to `api.133043.xyz`.

---

## 9. Open Decisions to Confirm Before Implementing

1. **Exact `chat.reply` input/output schema on `../ai-proxy-server`:** Confirm whether you want `{ messages, systemPrompt }` → `{ text }` (and exact `maxInputChars` / `maxOutputTokens`).
2. **DeepSeek failover:** Whether to set `fallbackModelKey: openrouter:deepseek-flash` on `byokchat` in `../ai-proxy-server/config/catalog.yml`.
3. **App key injection mechanism:** Local `.xcconfig` + CI secret vs. another config pattern in `project.yml`.
4. **Regenerate / Edit during Starter Preview:** Confirm both consume 1 unit (matching server `actionUnits: 1` per new `requestId`), while failed turns do not.
