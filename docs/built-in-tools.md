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

- **Hierarchy — Modes vs. Ambient Built-In Tools vs. Personal Features:**
  - Top-level chat modes (like **Web Search**, which carry provider fees and change answer behavior) live in `Tools → Built-in` (with a macOS composer pill and iOS `+` menu `Tools` shortcut).
  - **User-configurable built-in tools** (like `fetch_url` / **Web Fetch**) live strictly inside **`Tools → Built-in`** — never cluttering the composer `+` menu, never adding per-tool composer pills, and never inflating the composer's MCP `Tools · N` badge.
  - **Always-on ambient utilities** (like `run_js` / **JavaScript**) are hidden from `Tools` (controlled via compile-time `BYOKFeatureFlags`) while still surfacing every call transparently in the reasoning timeline.
  - **Personal / stateful features** (like **Unified Memory**) live under their own **`Settings`** section (default OFF / opt-in) rather than per-chat `Tools` toggles, and stay disabled in Temporary Quick Chat and Starter Preview.
- **Keep Default-ON Tool Schemas Lean:** Every enabled tool schema adds ~100–200 input tokens per turn. Keep only ultra-universal, pure-compute / read-only tools enabled by default (`fetch_url`, `run_js`). Make anything personal, stateful, or permissioned (`Memory`, `Calendar`, `Folder Reader`) **opt-in** (default OFF).
- **Don't Rebuild SaaS Connectors:** GitHub, Linear, Stripe, Supabase, Notion, Slack, etc. belong in Remote MCP (`MCPServerCatalog.json`), not built-in client tools.
- **Approval-Gate Writes & Sensitive Reads:** Calendar/reminder writes, clipboard/screenshot access, and any destructive actions require explicit user confirmation before executing.
- **Request Permissions Lazily:** Never prompt for `EventKit`, `CoreLocation`, `Contacts`, or `HealthKit` at onboarding — only when the user enables that tool or approves a call.
- **Cap Payloads & Survive Backgrounding:** Enforce strict per-tool timeouts, byte caps, and tighter output char caps on iOS; wrap active iOS tool loops in `UIApplication.beginBackgroundTask` so app switching does not drop in-flight turns.
- **Respect Timeline Design:** All built-in tools render inside the locked reasoning & tool-call timeline ([reasoning-timeline-design.md](./reasoning-timeline-design.md)) using friendly `BuiltInToolDescriptor.displayName` labels.

---

## Next Candidates (Prioritized Roadmap)

### Tier 1 — Strongest Next Picks

| Candidate | Platforms | Framework / Existing Infra | Default State | Why It Earns Its Spot |
| :--- | :--- | :--- | :---: | :--- |
| **Client-Side BYOK `web_search`** *(Web Search Phase 2)* | iOS & macOS | `URLSession` (Brave, Tavily, Exa, self-hosted SearXNG) | Auto-fallback via `Settings → Web Search` | Closes the biggest cross-provider gap: brings the existing **Web Search** toggle + **Sources** chips to Ollama, LM Studio, Groq, Together, Fireworks, Mistral, and custom OpenAI-compatible servers (and gives OpenAI/Anthropic users a cheaper/private search option). Reuses existing chat UI and pairs naturally with `fetch_url` (see [web-search-plan.md](./web-search-plan.md)). |
| **Scoped Local Folder Reader** (`list_files`, `grep_search`, `read_file_lines`) | macOS *(Mac-first)* | Security-Scoped Bookmarks + `FileManager` | Opt-in (per-chat / per-Project) | 100% Mac App Store sandbox-safe, read-only local folder access. Lets models inspect only needed files/lines in a codebase, docs repo, or Obsidian vault without manually dragging files into context. |
| **Project & Library File Search** (`search_project_files`, `read_project_file`, `search_library`) | iOS & macOS | Existing `ProjectWorkspace` & `LibraryStore` | Opt-in | Lets models search and pull only relevant excerpts from saved Project and Library files instead of attaching whole files on every turn. Highest value when paired with local `PDFKit` text extraction for stored PDFs. |
| **Calendar & Reminders (`EventKit`)** | iOS & macOS *(shines on iPhone)* | `EventKit` | Opt-in (lazy permission + write confirmation) | True native Apple differentiator that web ChatGPT/Claude cannot match: read upcoming schedule, find free slots, and create events/reminders behind an explicit user confirmation prompt. |

---

### Tier 2 — Lightweight / Zero-Schema Enhancements & Supporting Capabilities

| Capability | Platforms | Framework / Existing Infra | Notes |
| :--- | :--- | :--- | :--- |
| **YouTube Transcript Extraction in `fetch_url`** | iOS & macOS | `URLSession` captions/transcript parser | **Zero extra tool-schema tokens.** Extracts title/chapters/transcript when a user pastes a YouTube URL and `fetch_url` runs. |
| **Local `PDFKit` + `Vision` OCR Fallback for Dropped Attachments** | iOS & macOS | `PDFKit` + `VNRecognizeTextRequest` | Not a tool call — transparently extracts local text from dropped PDFs/scanned docs/screenshots so text-only or OpenAI-compatible models (DeepSeek, Ollama, LM Studio, Groq) can consume dropped PDFs natively without failing. |

> **Deferred / Explicitly Skipped for Now:**
> - **Remote PDF fetching inside `fetch_url`:** Intentionally deferred — downloading and parsing arbitrary remote PDFs mid-turn is heavy and slow, and users normally download PDFs themselves and drop them into chat rather than expecting `fetch_url` to scrape remote PDFs.
> - **Dedicated `get_current_datetime` tool:** Superseded by cache-safe local date/timezone system context injection + `run_js` for date/timezone math.

---

### Tier 3 — Platform-Specific & Niche Ecosystem Ideas (Opt-In)

#### macOS (`BYOKmac`)
- **Apple Shortcuts Bridge:** Lets users whitelist specific Apple Shortcuts as callable tools — a safe, user-controlled gateway to Apple Notes, Mail, Things, Bear, Obsidian, and home automation.
- **Clipboard & Active Screenshot (Confirmation-Gated):** Optional quick capture behind an explicit approval prompt.
- **Shell Execution & Local File Patching *(Direct/Notarized Build Only)*:** Blocked by the Mac App Store sandbox; only consider if shipping a direct-download build outside the App Store, with explicit confirmation on every write/command.

#### iOS (`BYOKchat`)
- **Nearby Places & Local Search (`MapKit` `MKLocalSearch`, opt-in `CoreLocation`):** Free, fast local business hours, ratings, and distance lookups without requiring a paid Google Maps API key.
- **Voice Note & Audio Transcription (`Speech` / On-Device STT):** Transcribe imported audio clips locally before sending to text models.
- **Contacts / HealthKit (Read-Only, Strictly Opt-In, Optional Niche):** High personal utility, but lower priority due to App Store privacy-review overhead.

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
