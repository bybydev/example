# BYOK Chat — Reddit Launch Pack

> **Reddit Rule**: Never paste marketing copy verbatim across subreddits. Each community below has its own angle, tone, and self-promo window. Always double-check subreddit flair & weekly self-promo rules right before posting.

---

## 1. `r/SwiftUI` / `r/iOSProgramming` (Technical Craft & Native iOS 26 Angle)
- **Attach**: Native video upload (`ios-1-8-promo-landscape.mp4`) or 4–5 crisp screenshots (`ios-shot-01`, `03`, `04`, `06`)
- **Check rules**: `r/iOSProgramming` typically limits promo to **Saturday** ("Showcase Saturday"); `r/SwiftUI` allows app showcases with technical breakdown.

### Title
```text
I built a native SwiftUI BYOK AI workspace for iPhone (iOS 26) & Mac — just shipped v1.8 with local Web Fetch, Saved Memory, and Remote MCP
```

### Body
```markdown
Hey everyone — I've been building **BYOK Chat**, a native SwiftUI AI client for iPhone (iOS 26+) and Mac (macOS 15+) where you bring your own API keys or connect to local models, and just shipped **iOS 1.8**.

Instead of wrapping a webview or routing requests through a backend proxy, I wanted a fast native Apple client that talks directly to each provider.

**Some interesting technical pieces I built for this release:**
- **Native provider adapters**: Direct clients for Anthropic Messages, OpenAI Responses, Gemini, and xAI — unified into one streaming pipeline with collapsible reasoning and tool calls (plus OpenRouter, DeepSeek, Mistral, Groq, Vercel AI Gateway, Ollama, LM Studio, and custom OpenAI-compatible endpoints).
- **Rich native rendering**: Real-time streaming Markdown with syntax-highlighted code blocks, native tables, LaTeX math, Mermaid diagrams, and GFM footnotes without choking scroll performance.
- **v1.8 built-in tools**: Local **Web Fetch** (fetches public pages directly on-device with no search API fee), Web Search, Saved Memories, and **Reference Past Chats** backed by local SQLite FTS5.
- **Remote MCP (Streamable HTTP / SSE)**: Connect external tools like GitHub, Linear, Exa, Context7, or Supabase with per-chat toggles and explicit `Always / Ask / Off` approval controls.
- **Privacy & storage**: API keys live in Apple Keychain; chats, files, projects, and cost/TTFT analytics stay strictly on-device with `.byokchat` export/import backups.

**Pricing transparency:** Free starter tier (1 provider, 1 project, 1 MCP server, basic themes, today's analytics). Optional BYOK Pro ($3.99/mo, $19.99/yr, or $29.99 lifetime — Universal Purchase for iPhone + Mac) unlocks unlimited providers/projects/MCP, full-range analytics, FTS5 search, and all themes. Pro unlocks app features only; you pay your chosen AI providers directly.

App Store: https://apps.apple.com/app/id6799335915
Website: https://byok.pro

Happy to answer any SwiftUI, streaming Markdown, MCP, or Keychain architecture questions — and would love honest feedback on what's still rough!
```

---

## 2. `r/LocalLLaMA` (Local Ollama / LM Studio + Privacy + Direct API Angle)
- **Attach**: `ios-1-8-promo-landscape.mp4` or screenshots (`ios-shot-02`, `03`, `06`, `08`)
- **Check rules**: Emphasize local Ollama/LM Studio, custom OpenAI-compatible endpoints, and zero-proxy privacy.

### Title
```text
Built a native iPhone & Mac frontend for Ollama, LM Studio, and BYOK APIs — direct connections, Apple Keychain, remote MCP, and local token/speed stats
```

### Body
```markdown
If you run **Ollama** or **LM Studio** at home (or mix local models with OpenRouter / DeepSeek / Claude / Gemini APIs) and want a fast native Apple client instead of a mobile web UI, I built **BYOK Chat** for iPhone (iOS 26+) and Mac (macOS 15+) and just pushed **iOS 1.8**.

**Why it works well for local + hybrid setups:**
- **Direct local connections**: Built-in support for **Ollama**, **LM Studio**, and custom OpenAI-compatible Responses/Completions endpoints (point iPhone straight at your Mac/LAN/Tailscale host — no cloud relay or BYOK account required).
- **Hybrid cloud fallback**: Also supports 18+ cloud providers (Anthropic, OpenAI, Gemini, DeepSeek, OpenRouter, Groq, Mistral, Vercel AI Gateway, etc.) so you can switch models per chat or project.
- **New in v1.8**: Local **Web Fetch** (no search fee), **Saved Memories**, and **Reference Past Chats** (local SQLite FTS5) that work across providers, plus `.byokchat` full backup/restore.
- **Remote MCP tools**: Connect Streamable HTTP / SSE MCP servers with `Always / Ask / Off` per-tool approvals.
- **On-device telemetry**: Local TTFT, tokens/sec, prompt cache tracking, and spend breakdown per model.
- **Keychain & local storage**: API keys stay in Apple Keychain; chats, projects, and files stay on your device.

**Pricing:** Free starter plan lets you test with 1 provider account, 1 project, and 1 MCP server. Optional BYOK Pro ($3.99/mo, $19.99/yr, or $29.99 one-time lifetime, Universal Purchase for iPhone + Mac) removes limits and adds FTS5 search, full-range analytics, and extra themes. (No AI credits included — you use your local hardware or your own API keys.)

App Store: https://apps.apple.com/app/id6799335915
Website: https://byok.pro

Curious what local-model features matter most to you on mobile (custom headers, reasoning-tag parsing, system prompt presets, etc.) — taking notes for v1.9!
```

---

## 3. `r/macapps` (Universal iPhone + Mac Native Workspace Angle)
- **Attach**: `social-wide.png` (shows Mac + iPhone together) or `mac-shot-01` + `ios-shot-01`
- **Check rules**: `r/macapps` loves native SwiftUI, Menu Bar utility, `⌘K`, transparent pricing, and Universal Purchase.

### Title
```text
BYOK Chat (Universal Mac + iPhone) — native SwiftUI AI workspace for your own API keys & local models, Menu Bar Quick Chat, MCP tools, one-time lifetime option
```

### Body
```markdown
Hi r/macapps — sharing **BYOK Chat**, a native SwiftUI AI workspace I built for **macOS 15+** and **iPhone (iOS 26+)** as a single Universal Purchase.

I built it because I didn't want an Electron wrapper or 3–4 separate $20/mo AI subscriptions. You plug in your own API keys (or local Ollama/LM Studio), pay providers directly at API rates, and keep everything fast and local.

**Mac highlights:**
- **Menu Bar Quick Chat** floating window from anywhere
- Keyboard-first desktop workspace with `⌘K` search, global reusable prompts, Projects, and Media/File Library with hover preview
- Native Markdown rendering (code syntax highlighting, LaTeX math, Mermaid diagrams, tables)
- 18+ cloud providers (Anthropic, OpenAI, Gemini, DeepSeek, OpenRouter, xAI, Mistral, Groq, Vercel AI Gateway, etc.) + local Ollama / LM Studio + custom OpenAI-compatible APIs
- Remote MCP servers with per-chat toggles & per-tool approvals
- Keys stored in macOS/iOS Keychain, direct device-to-provider requests, portable `.byokchat` backup/restore

Just shipped **iOS 1.8** alongside the Mac app (adding Vercel AI Gateway, local Web Fetch, Saved Memories, and Past Chat Search).

**Pricing:** Free starter tier (1 provider, 1 project, 1 MCP server, basic themes, today's analytics). Optional **BYOK Pro** is Universal across Mac & iPhone: `$3.99/mo`, `$19.99/yr`, or `$29.99` one-time lifetime. *(Pro unlocks app features only; API usage is billed directly by your provider.)*

App Store: https://apps.apple.com/app/id6799335915
Website: https://byok.pro

Would love feedback from Mac power users on keyboard shortcuts or Menu Bar workflows you'd want added next!
```

---

## 4. `r/SideProject` / `r/apple` *(Promo Sunday only on `r/apple`)*
- **Attach**: `ios-1-8-promo-landscape.mp4` (native upload)

### Title
```text
I got tired of paying $60–$80/mo across multiple AI subscriptions, so I built BYOK Chat — a native iPhone & Mac app for your own API keys (just launched iOS 1.8)
```

### Body
```markdown
I realized I was paying for multiple $20/mo AI subscriptions while barely using half the quota on each—and losing context across separate apps.

So I built **BYOK Chat**, a native SwiftUI app for iPhone (`iOS 26+`) and Mac (`macOS 15+`) where you plug in your own API keys (or connect local Ollama/LM Studio) and pay only for the tokens you actually use.

Just shipped **iOS 1.8**, which adds:
- **Vercel AI Gateway** (alongside 18+ providers: Anthropic, OpenAI, Gemini, DeepSeek, OpenRouter, xAI, Ollama, LM Studio, and custom endpoints)
- **Built-in Web Fetch** (runs locally — no search fee), **Web Search**, **Saved Memories**, and **Reference Past Chats**
- **Remote MCP servers** (GitHub, Linear, Exa, Context7, Supabase) with per-tool `Always / Ask / Off` approvals
- **Rich native rendering**: streaming code, Mermaid diagrams, tables, and LaTeX math
- **On-device analytics**: live 30-day cost, tokens, prompt cache hits, TTFT speed, and model share
- **Privacy**: API keys stay in Apple Keychain; requests go straight from your device to your provider with zero proxy server, plus `.byokchat` backups

**Pricing:** Free to start (1 provider, 1 project, 1 MCP server, basic themes, today's analytics). Optional BYOK Pro unlocks unlimited everything + FTS5 search + all themes (`$3.99/mo`, `$19.99/yr`, or `$29.99` lifetime, Universal across iPhone & Mac — no AI credits included, you pay providers directly).

App Store: https://apps.apple.com/app/id6799335915
Website: https://byok.pro

Would genuinely appreciate any feedback on the app or what's still missing for your daily workflow!
```
