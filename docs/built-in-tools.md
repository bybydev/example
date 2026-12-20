# Built-In Client Tools Roadmap (iOS & macOS)

A prioritized roadmap for client-side built-in tools in BYOKchat across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

Built-in tools are a major differentiator: most users will not configure external MCP servers just to read a webpage, run exact math/data transforms, or search past chats. Native Swift tools also tap Apple frameworks (`URLSession`, `JavaScriptCore`, `PDFKit`, `Vision`, `EventKit`, `MapKit`, `CoreLocation`) locally, inside the App Store sandbox, at zero external API cost, and unlock **cross-provider parity** across all 20 supported providers (including Ollama, LM Studio, DeepSeek, Groq, Together, and custom OpenAI-compatible servers).

---

## Current Baseline (Shipped on iOS & macOS)

- **Extensible Built-In Tool Foundation:** `BuiltInToolID`, `BuiltInToolDescriptor`, `BuiltInToolRuntime`, compile-time `BYOKFeatureFlags`, and backward-compatible `ProviderRequestOptions.builtInTools` overrides in `BYOKchatProviderCore` (automatically wired into both main chats and macOS Temporary Quick Chat).
- **Web Fetch (`fetch_url`):** Shipped as the first user-configurable built-in tool — per-chat toggle defaulting **ON** in `Tools → Built-in` whenever the active model supports tool calling, SSRF-protected on initial URL and every redirect hop, ephemeral/cookieless, HTML/text/Markdown/JSON/XML/CSV extraction, per-turn cap, and auto-merged into `ChatMessage.citations` (Sources).
- **Local Date & Timezone Context:** Cache-safe local calendar date + timezone injection into system context behind `BYOKFeatureFlags.injectCurrentDateContext` (no clock time, zero Settings clutter).
- **Sandboxed JavaScript (`run_js` / `JavaScript`):** Always-on ambient `JavaScriptCore` evaluator behind `BYOKFeatureFlags.builtInRunJS` (hidden from `Tools`, visible as `JavaScript` in the reasoning timeline, App Store-safe loop guard & timeout).
- **Unified Memory (`manage_memory`, `search_conversations`, `read_conversation_excerpt`):** Shipped under `Settings → Memory` behind `BYOKFeatureFlags.memory` (see [unified-memory-plan.md](./unified-memory-plan.md)) — Free **Saved Memories** (default OFF, editable local list + cache-safe prompt injection) and Pro **Reference Past Chats** (default OFF, SQLite FTS5 past-chat recall tied to the `chatSearch` Pro entitlement; both always disabled in Temporary Quick Chat and Starter Preview).
- **Native Web Search (Server-Side):** Shipped for OpenAI, Anthropic, Gemini, xAI, OpenRouter, and DeepSeek (see [web-search-plan.md](./web-search-plan.md)).
- **Remote MCP Presets:** Streamable HTTP MCP servers (including Exa, Tavily, GitHub, Linear, Context7, Stripe, Supabase, etc.) via `MCPServerCatalog.json`.

---

## Product & UX Guardrails

- **Hierarchy — Modes vs. Ambient Built-In Tools:**
  - Top-level chat modes (like **Web Search**, which carry provider fees and change answer behavior) live in the composer `+` menu, removable pill, and `Tools`.
  - **Built-in client tools** live strictly inside **`Tools → Built-in`** — never cluttering the composer `+` menu, never adding per-tool composer pills, and never inflating the composer's MCP `Tools · N` badge.
- **Keep Default-ON Tools to 2–3 Max:** Every enabled tool schema adds ~100–200 input tokens per turn. Keep only ultra-universal, pure-compute / read-only tools default-ON (`fetch_url`, and later `run_js`). Make anything personal, stateful, or permissioned (`search_conversations`, `memory`, `calendar`, `folder_reader`) **opt-in** (default OFF).
- **Don't Rebuild SaaS Connectors:** GitHub, Linear, Stripe, Supabase, Notion, Slack, etc. belong in Remote MCP (`MCPServerCatalog.json`), not built-in client tools.
- **Approval-Gate Writes & Sensitive Reads:** Calendar/reminder writes, clipboard/screenshot access, and any destructive actions require explicit user confirmation before executing.
- **Request Permissions Lazily:** Never prompt for `EventKit`, `CoreLocation`, `Contacts`, or `HealthKit` at onboarding — only when the user enables that tool or approves a call.
- **Cap Payloads & Survive Backgrounding:** Enforce strict per-tool timeouts, byte caps, and tighter output char caps on iOS; wrap active iOS tool loops in `UIApplication.beginBackgroundTask` so app switching does not drop in-flight turns.
- **Respect Timeline Design:** All built-in tools render inside the locked reasoning & tool-call timeline ([reasoning-timeline-design.md](./reasoning-timeline-design.md)) using friendly `BuiltInToolDescriptor.displayName` labels.

---

## Prioritized Recommended Tools

### Tier 1 — Highest ROI Next (Shared iOS & macOS, Zero API Keys)

| Tool | Platforms | Framework / Existing Infra | Default State | Why It Earns Its Spot |
| :--- | :--- | :--- | :---: | :--- |
| **`run_js` (Sandboxed JS / Math / Data Evaluator)** | iOS & macOS | `JavaScriptCore` | Default ON | Zero binary bloat, 100% sandbox-safe, zero permissions/network. Eliminates LLM errors on exact arithmetic, finance math, date/timezone math, regex, JSON transforms, and CSV stats. Enforce strict execution timeout (2–3s) and capped output size. |
| **`search_conversations` (Past-Chat Recall)** | iOS & macOS | Existing `ConversationSearchIndexStore` (SQLite `FTS5`) | Opt-in (Off by default; disabled in Temp Quick Chat) | Reuses existing FTS5 index to deliver ChatGPT/Claude-style past-chat recall across all 20 providers, 100% locally (`search_conversations` + `read_conversation_excerpt`). |
| **Extend `fetch_url` with PDFs & YouTube** | iOS & macOS | `PDFKit` + captions/transcript parser | Inherits `fetch_url` | **Zero extra tool-schema tokens.** Unlocks `application/pdf` links (arXiv papers, whitepapers, manuals) via `PDFKit` and extracts title/chapters/transcripts when a YouTube URL is passed to `fetch_url`. |

> **Note on Current Date/Time:** Avoid spending a full tool round-trip on a dedicated `get_current_datetime` tool. Injecting current local date/timezone into system context (and letting `run_js` handle complex timezone/date arithmetic) is faster and cheaper.

---

### Tier 2 — Strong Retention Moats (Shared iOS & macOS)

| Tool | Platforms | Framework / Existing Infra | Default State | Why It Earns Its Spot |
| :--- | :--- | :--- | :---: | :--- |
| **Cross-Provider Local Memory** (`save_memory`, `search_memory`, `delete_memory`) | iOS & macOS | Local store + Backup/iCloud sync | Opt-in | Major BYOK differentiator: one portable memory layer shared across Claude, GPT, Gemini, DeepSeek, and Ollama, inspectable/editable in Settings. |
| **Library & Project File Search** (`search_library`, `read_library_file`) | iOS & macOS | Existing `LibraryStore` & `ProjectWorkspaceStore` | Opt-in | Lets models search and pull only relevant excerpts from saved Library and Project files instead of attaching whole files into context. |
| **Client-Side BYOK `web_search`** | iOS & macOS | `URLSession` (Brave, Tavily, Exa, self-hosted SearXNG) | Auto-fallback / Settings | Brings native-feeling web search + Sources chips to Ollama, LM Studio, Groq, Together, and Fireworks without MCP setup or using a free MCP slot (see [web-search-plan.md](./web-search-plan.md) Phase 2). |
| **On-Device OCR / Document Text Extraction** | iOS & macOS | `PDFKit` + `Vision` (`VNRecognizeTextRequest`) | Opt-in / On-demand | Extracts text locally from scanned PDFs, receipts, and screenshots — cuts vision-token costs and unlocks documents for text-only models. |

---

### Tier 3 — Native Apple Ecosystem Differentiators (Platform-Specific, Opt-In)

#### macOS (`BYOKmac`)
- **Scoped Local Folder Reader (`list_files`, `grep_search`, `read_file_lines`):** Uses Security-Scoped Bookmarks on user-picked folders (100% Mac App Store sandbox-safe). Pulls only needed lines so BYOKmac doubles as a fast local codebase, Markdown, and Obsidian vault explorer.
- **Apple Shortcuts Bridge:** Lets users whitelist specific Apple Shortcuts as callable tools — a safe, user-controlled gateway to Apple Notes, Mail, Things, Bear, Obsidian, and home automation.
- **Clipboard & Active Screenshot (Confirmation-Gated):** Optional quick capture behind an explicit approval prompt.
- **Shell Execution & Local File Patching *(Direct/Notarized Build Only)*:** Blocked by the Mac App Store sandbox; only consider if shipping a direct-download build outside the App Store, with explicit confirmation on every write/command.

#### iOS (`BYOKchat`) & Shared Apple Frameworks
- **Calendar & Reminders (`EventKit` — iOS & macOS):** Read upcoming events, find free slots, and create calendar events or reminders behind an explicit confirmation UI. High everyday utility on iPhone, especially paired with camera capture.
- **Nearby Places & Local Search (`MapKit` `MKLocalSearch`, opt-in `CoreLocation` — iOS):** Free, fast local business hours, ratings, and distance lookups without requiring a paid Google Maps API key.
- **Voice Note & Audio Transcription (`Speech` / On-Device STT — iOS):** Transcribe imported audio clips locally before sending to text models.
- **Contacts / HealthKit (Read-Only, Strictly Opt-In — iOS, Optional Niche):** High personal utility, but lower priority due to App Store privacy-review overhead.

---

## Platform Sandbox Limitations & Workarounds

App Store builds assume standard sandbox entitlements on both iOS and macOS (`ENABLE_APP_SANDBOX: YES`):

| Capability | Sandbox Reality | Practical Workaround |
| :--- | :--- | :--- |
| **Local `stdio` MCP servers** | Cannot spawn local subprocesses (`node`, `uvx`, binaries) on iOS or Mac App Store builds | Remote Streamable HTTP MCP (`MCPServerCatalog.json`), or LAN/Tailscale HTTP bridge |
| **Local folder / codebase grep** | Arbitrary filesystem access blocked on iOS | Security-Scoped Bookmarks on macOS; Files picker + `fetch_url` / GitHub MCP on iOS |
| **Shell / local Python execution** | Blocked by iOS & Mac App Store sandbox | `JavaScriptCore` (`run_js`) for deterministic math/JSON/CSV/data work |
| **Localhost Ollama / LM Studio on iPhone** | No local desktop server on iOS | LAN / Tailscale base URLs to reach a home Mac (while keeping `fetch_url` SSRF-blocked from private LAN IPs) |
| **Apple Shortcuts runner** | iOS URL schemes force app switching | Inbound App Intents on iOS (Action Button, Share Sheet); outbound Shortcuts bridge on macOS |
