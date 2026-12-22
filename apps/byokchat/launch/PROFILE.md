# BYOK Chat — Evergreen Social & Directory Profile

> Canonical product truth: [../APP.md](../APP.md). Every claim, platform requirement, and price below is verified against `APP.md` and live App Store snapshots.

---

## Links & Identity
- **App Name**: `BYOK Chat` (App Store title: `BYOK Chat: AI Assistant`)
- **Tagline**: `Your AI. Your Keys.`
- **Website**: `https://byok.pro`
- **Web App**: `https://chat.byok.pro`
- **App Store (Universal)**: `https://apps.apple.com/app/id6799335915`
  - iPhone: `https://apps.apple.com/app/id6799335915?platform=iphone`
  - Mac: `https://apps.apple.com/app/id6799335915?platform=mac`
- **Support**: `hi@byok.pro`
- **Platforms**: iPhone (`iOS 26.0+`) & Mac (`macOS 15.0+`) — Universal Purchase *(no iPadOS, Android, or Windows version)*

---

## Taglines & Copy Blocks

### Ultra-Short (`≤ 60 chars` — Product Hunt, HN, Directories)
- `Native iPhone & Mac AI client for your own API keys` *(51 chars)*
- `Your AI. Your keys. Native iPhone & Mac workspace.` *(50 chars)*
- `One fast Apple app for 18+ AI providers & local LLMs` *(52 chars)*

### Social Bio (`≤ 160 chars` — X, Threads, Bluesky, LinkedIn)
> Native iPhone & Mac AI workspace for your own API keys. 18+ cloud providers, local Ollama/LM Studio, remote MCP tools & Apple Keychain storage. Free to start. *(159 chars)*

### Medium Pitch (Directories, Newsletters, Press)
> **BYOK Chat** is a native SwiftUI AI workspace for iPhone (`iOS 26+`) and Mac (`macOS 15+`). Instead of juggling multiple $20/month AI subscriptions, connect your own API keys directly to 18+ cloud providers—including Anthropic, OpenAI, Google Gemini, DeepSeek, xAI, OpenRouter, and Vercel AI Gateway—or local Ollama and LM Studio models over Wi-Fi.
>
> API keys live in Apple Keychain and requests go straight from your device to your chosen provider with no proxy server or middleman account. BYOK Chat renders streaming Markdown, syntax-highlighted code, LaTeX math, Mermaid diagrams, and tables natively, and includes built-in Web Fetch, Web Search, Saved Memories, Past Chat Search, Remote MCP servers with per-tool approval controls, Projects, and on-device spend/token analytics.

---

## Core Audience Angles
1. **Subscription-fatigued builders & power users**: Tired of paying $20/mo × 3–4 separate AI apps and hitting artificial web-app limits; want pay-as-you-go API pricing in a fast native client.
2. **Privacy-conscious Apple users**: Want keys in Apple Keychain, direct device-to-provider TLS requests, local conversation history, and portable `.byokchat` backups.
3. **Local LLM & self-hosters (`r/LocalLLaMA`)**: Want a polished native iPhone/Mac frontend for Ollama, LM Studio, and custom OpenAI-compatible endpoints without relying on a cloud relay.
4. **Developers using MCP & multiple frontier models**: Want Claude for coding, Gemini/DeepSeek for fast checks, and Remote MCP tools (GitHub, Linear, Exa, Context7, Supabase) with explicit `Always / Ask / Off` approval controls.

---

## FAQ & Objection Bank (Ready for Reddit / HN / X Replies)

- **Q: Why pay for BYOK Pro if I still pay OpenAI/Anthropic for API usage?**
  > Totally fair question. BYOK Pro only unlocks the native app features (unlimited provider accounts, unlimited projects, unlimited remote MCP servers, full-text SQLite FTS5 search, full-range local analytics, and all themes)—it does **not** resell or mark up AI tokens. If you use AI lightly, the Free tier already lets you connect a provider, run a project, and test an MCP server. If you use multiple models heavily, paying API rates directly plus a one-time $29.99 lifetime (or $19.99/yr / $3.99/mo) app unlock usually costs far less than stacking multiple $20/mo subscriptions.

- **Q: How are my API keys stored? Do requests go through your server?**
  > Keys are stored in **Apple Keychain** on your device. Chat requests go straight from your iPhone or Mac to your chosen provider API (or your local Ollama/LM Studio server)—there is no BYOK proxy server and no BYOK account required. Conversation history, projects, files, and usage/cost stats stay on-device, and you can export/restore everything with `.byokchat` backups. *(Optional anonymous app analytics exists and can be turned off anytime in Settings.)*

- **Q: Does Web Fetch cost extra or route through a third-party search API?**
  > Built-in **Web Fetch** (new in iOS 1.8) fetches public webpages directly from the app locally—no search API fee required. **Web Search** uses supported provider search capabilities.

- **Q: Does it support local models like Ollama or LM Studio?**
  > Yes—both **Ollama** and **LM Studio** are built in, plus custom OpenAI-compatible Responses and Completions endpoints. On iPhone you can point it straight at your Mac or local server over Wi-Fi/Tailscale.

- **Q: Is there an iPad or Android version?**
  > Right now BYOK Chat is built natively in SwiftUI for **iPhone (`iOS 26+`)** and **Mac (`macOS 15+`)** as a Universal Purchase (buy Pro once, unlock on both). No iPad or Android version yet.

- **Q: What's included in Free vs. BYOK Pro?**
  > **Free**: 1 provider account, 1 project, 1 MCP server, basic themes (`Aubergine`, `Daylight`, `Midnight`), today's local usage analytics, and title search.
  > **BYOK Pro** (`$3.99/mo`, `$19.99/yr`, or `$29.99` lifetime — US reference pricing): unlimited providers, unlimited projects, unlimited remote MCP servers, all handcrafted themes, full-range analytics (`7D`/`30D`/`Month`/`All`), and full-text SQLite FTS5 search. *(API token costs are always billed directly by your provider.)*
