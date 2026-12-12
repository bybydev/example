# Built-In Tools

A catalogue of candidate built-in tools for the native iOS & macOS BYOK chat app.

Built-in tools are a major differentiator: most users will not install Node, `uvx`, or edit JSON files to configure MCP servers just to search the web, read a webpage, or run quick calculations. Native Swift tools also tap Apple frameworks (`JavaScriptCore`, `Vision`, `PDFKit`, `EventKit`, `MapKit`, `CoreLocation`) locally, at zero token cost.

They also unlock **cross-provider parity**: a model that lacks native web search, image generation, or memory (e.g. DeepSeek, a local Ollama model, or a specific Claude tier) immediately gains those abilities through the client's tool layer.

The strategy is to build a shared core once (in a shared Swift package, synced via iCloud) and add platform-specific tools on top, dropping or adapting whatever each sandbox forbids.

## Shared Core Tools (iOS & macOS)

### Web & Content

- **Unified Web Search:** Route automatically to native provider search when the active model supports it (OpenAI, Gemini, Meta, Perplexity), and fall back to BYOK search keys (Tavily, Exa, Brave Search, Kagi, or self-hosted SearXNG) for everything else.
- **Webpage / URL Reader:** Fetch a URL, strip ads and navigation into clean Markdown (Readability-style extraction), and cap output length so a single link does not blow up the context window. A headless `WKWebView` fallback handles JavaScript-rendered pages cleanly.
- **YouTube Transcript Fetcher:** Pull video metadata, chapters, and captions directly from a YouTube URL so users can summarize or query videos without paying for video-token ingestion. On iOS this pairs directly with the Share Sheet, so users can share a video straight from the YouTube app into a chat.

### Memory & Local Knowledge

- **Cross-Provider Memory (`save_memory`, `search_memory`, `delete_memory`):** Store user facts and preferences locally (synced via iCloud/CloudKit) and expose them as tools. Users keep one portable memory layer whether they switch between Claude, GPT, Gemini, or a local model—facts saved on Mac are immediately available on iPhone—with a simple UI to inspect and delete entries.
- **Past-Chat Search (`search_conversations`):** Let the model query the user's local SQLite full-text index (`FTS5`) to recall previous discussions, code snippets, or decisions without manual copy-pasting.
- **On-Device OCR & PDF Extraction:** Use Apple's native `PDFKit` and `Vision` (`VNRecognizeTextRequest`) to extract text from scanned PDFs, receipts, and screenshots locally. This works with text-only models and cuts vision-token costs significantly. On iOS this extends to camera capture—see [Document Scanner](#ios-specific-tools).

### Computation, Media & Apple Ecosystem

- **Sandboxed JavaScript / Math Evaluator (`run_js`):** `JavaScriptCore` ships with both platforms (zero app-size bloat). A sandboxed `run_js` tool lets models perform exact arithmetic, date math, regex testing, JSON transforms, and CSV analysis without hallucinating calculations—while staying App Store compliant. On iOS it also covers unit conversions, currency/tip math, and date calculations.
- **Current Date, Time & Timezone:** Tiny, zero-permission tool (or auto-injected context) that stops models from getting dates, relative deadlines, and timezones wrong. Essential on mobile, where users travel across timezones frequently.
- **Cross-Model Image Generation Router:** Let any text model invoke a `generate_image` tool routed to whichever image key the user configured (OpenAI, Gemini, Meta Muse Image, FLUX, fal.ai). Users can chat with Claude or DeepSeek and still ask for an image mid-thread.
- **Artifact / Diagram Preview:** Structured output tool for HTML/CSS/JS, SVG, Mermaid diagrams, or data charts that opens directly in a side preview pane.
- **Calendar & Reminders (`EventKit`):** Read upcoming events, find free slots, create calendar invites (`create_calendar_event`), and add Reminders (`add_reminder`) directly from chat—fully supported in the App Store sandbox with standard permission prompts, and a confirmation sheet before any write. On iOS, users can snap a photo of a flight confirmation, school schedule, or event flyer and let the model extract the details into an event.
- **Python Data Analysis (Optional / Heavy):** Either via embedded WASM/Pyodide (sandbox-safe, larger bundle) or local Python execution (direct-download builds only) for users doing CSV plotting and statistical work.

## macOS-Specific Tools

- **Scoped Local Folder Reader (Read-Only):** Using macOS Security-Scoped Bookmarks on user-picked folders, expose `list_files`, `grep_search`, and `read_file_lines`. Instead of stuffing an entire repo or folder into the prompt, the model pulls only the lines it needs—turning chat into a fast codebase and notes explorer.
- **Apple Shortcuts Bridge:** Let users whitelist specific Apple Shortcuts as callable tools. This gives the app safe, user-controlled access to Apple Notes, Mail, Things, Bear, Obsidian, and home automation without building custom integrations for every Mac app.
- **Clipboard & Active Screenshot (Confirmation-Gated):** Let the model read/write the clipboard or request a fresh region screenshot when the user explicitly clicks Approve.
- **Terminal / Shell & Local File Editing (Direct Download Only):** Running shell commands or applying file diffs turns a chat app into a lightweight local agent. Because the Mac App Store sandbox generally blocks arbitrary shell execution, ship these only in a direct/notarized build outside the App Store—and put every write or command behind an explicit approval prompt.

## iOS-Specific Tools

Short, location-aware prompts tied to the camera, voice, and personal schedule make these the highest daily-usage tools on iPhone:

- **Location & Nearby Places (`CoreLocation` + `MapKit`):** Exposing `get_current_location` (city/coordinates, opt-in) and `search_nearby_places` via Apple's `MKLocalSearch` gives any model fast, free local awareness (hours, ratings, distance, directions) without requiring a paid Google Maps API key.
- **Document Scanner, Receipt OCR & Barcode/QR Lookup (`VisionKit` + `Vision`):** Local multi-page document scanning and on-device OCR turn receipts, menus, and whiteboards into clean text before a single token is sent—saving vision-token costs and staying fast on weak cellular connections. Barcode/QR extraction lets users scan products or links directly.
- **Voice Note & Audio Transcription (`Speech` / On-Device STT):** Let the model transcribe imported Voice Memos, WhatsApp audio clips, or live in-app recordings locally into text so users can summarize meetings on the go without paying for multimodal audio input.
- **Contacts Lookup (`Contacts` — Read-Only, Opt-In):** Lets the model resolve names, emails, or birthdays ("draft an email to Sarah from Acme") without manual switching.
- **Health & Fitness Summary (`HealthKit` — Read-Only, Strictly Opt-In):** Niche, but a strong mobile differentiator for users who want an AI to analyze recent sleep, workout, or step trends locally without uploading raw data to a third-party fitness cloud.

## Platform Limitations & Workarounds

App Store compatibility assumes standard sandbox entitlements; direct/notarized builds remove those limits. On iOS, sandboxing and memory limits mean a few Mac tools need adaptations instead of direct ports:

| Mac Tool | iOS Reality | Practical iOS Workaround |
| --- | --- | --- |
| **Local `stdio` MCP servers** | Cannot spawn local subprocesses (`node`, `uvx`, binaries) | Support **remote MCP only** (Streamable HTTP / SSE) |
| **Local folder / codebase grep** | No arbitrary filesystem access | Single-file/folder import via Files (`UIDocumentPicker`), or a built-in **GitHub URL / repo reader** tool for developers |
| **Shell / local Python execution** | Blocked by iOS sandbox | Use `JavaScriptCore` for deterministic math/data work |
| **Localhost Ollama / LM Studio** | No local desktop server on phone | Allow **LAN / Tailscale** base URLs so iPhone users can hit their home Mac seamlessly |
| **Apple Shortcuts runner** | Possible via URL schemes, but forces an app switch to Shortcuts | Better suited as **inbound App Intents** (Action Button, Lock Screen, Share Sheet → your app) rather than outbound model tools |

## Shipping Priority

| Priority | Built-In Tool | Platforms | Framework / Dependency | Sandbox Safe? | Why It Earns Its Spot |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **v1 Must-Have** | Current date/time + timezone | Both | `Foundation` | Yes | Trivial to build; fixes constant relative-date and travel mistakes |
| **v1 Must-Have** | Unified web search + URL reader | Both | `URLSession` + Readability; native provider search with BYOK fallbacks (Tavily, Exa, Brave) | Yes | Expected baseline for any modern AI chat app; cuts paste friction and token bloat; pairs with the iOS Share Extension |
| **v1 Must-Have** | Sandboxed JS / math (`run_js`) | Both | `JavaScriptCore` | Yes | Zero binary overhead; reliable math, JSON, CSV, unit-conversion, and date work |
| **v1 Must-Have** | On-device PDF / OCR (+ document scan on iOS) | Both | `PDFKit` + `Vision` (+ `VisionKit` on iOS) | Yes | Huge token savings; unlocks docs for text-only models and camera-to-text workflows |
| **Fast Follow** | Cross-provider Memory + past-chat search | Both | `CloudKit` + SQLite `FTS5` | Yes | One portable memory layer across providers; makes a large local chat archive useful; keeps iPhone and Mac feeling like one continuous assistant |
| **Fast Follow** | YouTube transcript fetcher | Both | Network / captions parser | Yes | High consumer/research appeal; lightweight; pairs with the iOS Share Sheet |
| **Fast Follow** | Calendar & Reminders (with confirm UI) | Both* | `EventKit` | Yes | Feels genuinely native with zero setup vs. MCP; on iOS, "add this flyer to my calendar" is high everyday utility |
| **Fast Follow** | Location & nearby places | iOS | `CoreLocation` + `MapKit` | Yes (opt-in) | Free via `MKLocalSearch`; unlocks real-world, on-the-go prompts |
| **Fast Follow** | Voice memo / audio transcription | iOS | `Speech` / local STT | Yes | High value for quick capture and meeting summaries |
| **Fast Follow** | Scoped folder reader (`list`/`grep`/`read`) | macOS | Security-Scoped Bookmarks | Yes | Pulls only needed lines; turns chat into a codebase and notes explorer |
| **Fast Follow** (macOS) / **Power-User** (iOS) | Cross-model image generation router | Both | Provider APIs | Yes | Lets Claude/DeepSeek/local chats generate images seamlessly, mid-thread |
| **Mac Differentiator** | Apple Shortcuts bridge / runner | macOS† | Shortcuts / App Intents | Partial / varies | Safe gateway to Notes, Mail, and third-party Mac apps |
| **Mac Differentiator** | Shell execution & file patching | macOS (direct only) | — | No (direct/notarized only) | High developer demand; typically requires a non-sandboxed build |
| **Power-User** | Remote MCP (Streamable HTTP / SSE) | iOS | `URLSession` | Yes | Brings custom servers to mobile without violating iOS rules |
| **Power-User** | GitHub URL / repo reader | iOS | Network | Yes | Developer workaround for the lack of local folder grep on iOS |
| **Optional Niche** | Contacts / HealthKit (read-only, opt-in) | iOS | `Contacts` / `HealthKit` | Yes (opt-in) | Strong differentiator, though it adds privacy-review overhead |
| — | Artifact / diagram preview | macOS | `WKWebView` preview pane | Yes | HTML/SVG/Mermaid/charts render beside the chat; not yet prioritized |
| — | Clipboard & active screenshot | macOS | — | Yes (confirmation-gated) | Quick capture into a prompt; not yet prioritized |
| — | Python data analysis | macOS | Pyodide (WASM) or local Python | WASM: Yes / Local: No | CSV plotting and statistics; heavy bundle or direct-download only |

\* Calendar & Reminders is a *Mac Differentiator* on macOS and a *Fast Follow* on iOS.
† On iOS, Shortcuts are better suited as inbound App Intents than as outbound model tools (see [Platform Limitations & Workarounds](#platform-limitations--workarounds)).

## UX Guardrails

- **Compact tool-call UI, adapted to screen size:** On macOS, show inline tool-call cards with inputs and outputs collapsed by default so users can inspect what the model did without cluttering the chat. On iOS, replace full-width cards with single-line expandable status pills (e.g. *"Searched 3 places near you · 0.4s"*) and use a native bottom sheet for write approvals.
- **Per-chat & per-assistant tool toggles:** Sending 15 tool schemas on every turn quietly inflates input token bills. Let users toggle tools on/off per conversation or bundle them into specific Assistants.
- **Approval-gate writes and sensitive reads:** Calendar/reminder creation, clipboard/screenshot access, and every shell command or file edit require explicit user approval before executing.
- **Request permissions lazily, never at onboarding:** Only trigger `CoreLocation`, `EventKit`, `Contacts`, or `HealthKit` prompts when the user explicitly toggles that tool on or approves a tool call. Asking upfront generally hurts trust and can invite extra App Store Review scrutiny.
- **Survive app switching mid-tool-loop (iOS):** Users routinely swipe to another app while a model is running a web search or multi-step tool chain. Wrap active tool loops in `UIApplication.beginBackgroundTask` (or persist intermediate tool results immediately to disk) so switching apps does not drop the turn.
- **Cap payloads:** Cap extracted webpage text and YouTube transcripts so a single link does not blow up the context window—tighter by default on mobile (or a user-selectable "Compact" extraction mode), so pasting one link on cellular does not stall streaming or burn 20K input tokens.
