# BYOK Chat — Hacker News (`Show HN`)

- **Submission URL**: `https://byok.pro`
- **Tone Rule**: Plain, factual, zero marketing adjectives, no exclamation marks. Post the Maker Comment immediately after submitting.

---

## Title (`78 chars` — strictly ≤ 80 chars)
```text
Show HN: BYOK Chat – Native iPhone/Mac AI client for your own API keys and MCP
```

### Alternate Titles
- `Show HN: BYOK Chat – Native SwiftUI AI workspace for 18+ APIs, Ollama, and MCP` *(78 chars)*
- `Show HN: BYOK Chat – Direct-API iPhone and Mac client with Keychain and MCP` *(75 chars)*

---

## Maker Top Comment (Post immediately after submission)
```text
Hi HN, I built BYOK Chat (https://byok.pro), a native SwiftUI AI client for iPhone (iOS 26+) and Mac (macOS 15+) that connects directly to your own API keys or local models, and just shipped iOS 1.8.

Why I built it:
I wanted to use Claude, Gemini, OpenAI, DeepSeek, and local Ollama from one fast native Apple client without paying for multiple $20/mo subscriptions, dealing with web wrappers, or routing my API keys through a third-party proxy server.

How it works under the hood:
- Direct client-to-provider requests: native adapters for Anthropic Messages, OpenAI Responses, Gemini, and xAI, plus OpenRouter, DeepSeek, Mistral, Groq, Vercel AI Gateway (new in 1.8), Ollama, LM Studio, and custom OpenAI-compatible endpoints.
- Storage & security: API keys are stored in Apple Keychain; conversations, projects, files, and cost/latency analytics stay on-device. Full workspace export/restore uses a portable `.byokchat` format. (Optional anonymous app usage analytics can be disabled in Settings.)
- Rendering: native streaming Markdown with syntax-highlighted code blocks, tables, LaTeX math, Mermaid diagrams, and GFM footnotes.
- Built-in tools (v1.8) & MCP: local Web Fetch (fetches public pages directly without a search API fee), Web Search, Saved Memories, local SQLite FTS5 past-chat search, and Remote MCP (Streamable HTTP / SSE) with per-tool Always / Ask / Off approvals.
- macOS extras: Menu Bar Quick Chat, global reusable prompts, and ⌘K search.

Pricing & limitations (upfront):
- Free starter tier includes 1 provider account, 1 project, 1 MCP server, 3 basic themes, today's local analytics, and title search.
- BYOK Pro ($3.99/mo, $19.99/yr, or $29.99 lifetime; Universal Purchase for iPhone + Mac) unlocks unlimited providers/projects/MCP servers, FTS5 full-text search, full-range analytics, and extra themes. Pro does not include AI credits—you pay your providers directly.
- Currently iPhone (iOS 26+) and Mac (macOS 15+) only; no iPadOS, Android, or Windows build yet.

App Store: https://apps.apple.com/app/id6799335915

I'd love technical feedback—especially from anyone running local Ollama/LM Studio over Tailscale or using Streamable HTTP MCP servers on mobile.
```
