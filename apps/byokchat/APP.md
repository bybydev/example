# BYOK Chat — Official App Facts & Marketing Brief

> Canonical marketing/product truth for `apps/byokchat`. Read this and `app.config.json` before writing any copy, still, or video script. **Never invent features, numbers, pricing, or platform claims not listed here.**
> Sources: `~/Developer/BYOKchat`, `~/Developer/byok.pro`

## 1. Identity & Links
- **Official Display Name**: `BYOK Chat` (App Store title: `BYOK Chat: AI Assistant`; repo/workspace slug: `byokchat`)
- **Tagline**: *Your AI. Your Keys.* / *Bring your own API keys. Chat with any AI provider.*
- **Category**: Native AI Workspace / Productivity
- **Website**: `https://byok.pro` (Web app: `https://chat.byok.pro`, Support: `hi@byok.pro`)
- **App Store**: `https://apps.apple.com/app/id6799335915`
  - iPhone: `https://apps.apple.com/app/id6799335915?platform=iphone` (live snapshot: [app-store/ios.md](app-store/ios.md))
  - Mac: `https://apps.apple.com/app/id6799335915?platform=mac` (live snapshot: [app-store/macos.md](app-store/macos.md))
- **Bundle ID**: `com.hoangbkit.byokchat`

## 2. Supported Platforms & OS Requirements
- **iPhone (iOS)**: `iOS 26.0+` — iPhone only (`TARGETED_DEVICE_FAMILY: 1`)
- **Mac (macOS)**: `macOS 15.0+` — native SwiftUI app
- **iPadOS**: **Not supported** (`platforms.iPadOS: false`) — do not generate iPad shots or claim iPad support.

## 3. Verified Core Features
- **18+ Built-In Providers + Local + Custom**: OpenAI, Anthropic (Claude), Gemini, xAI (Grok), DeepSeek, OpenRouter (500+ models), Groq, Mistral, NVIDIA, Meta, Alibaba Qwen, Together AI, Fireworks AI, Moonshot (Kimi), MiniMax, z.ai, **Vercel AI Gateway**, plus local **Ollama** / **LM Studio** and custom OpenAI-compatible endpoints.
- **Native Provider Adapters**: OpenAI Responses, Anthropic Messages, Gemini, and xAI — unified streaming, collapsible reasoning, and tool calls.
- **Built-In Tools (v1.8+)**: Web fetch, web search, saved memory, and search past chats.
- **Rich Native Rendering**: Streaming markdown, syntax-highlighted code blocks, LaTeX math, Mermaid diagrams, tables, and GFM footnotes.
- **Remote MCP Servers**: Streamable HTTP / SSE servers (e.g. GitHub, Linear, Notion, Context7, Exa) with per-chat tool toggles and per-tool approval controls (`Always` / `Ask` / `Off`).
- **Projects**: Organize chats with shared system instructions, context files, prompt presets, model defaults, and tool presets.
- **Usage & Cost Analytics**: On-device tracking of spend, tokens, prompt cache hits (Anthropic, OpenRouter, OpenAI), latency/speed, and model share per chat and provider.
- **Media & File Library**: Search, filter, preview, and reuse images and attachments across conversations; direct camera capture on iPhone; voice input in composer.
- **macOS Extras**: Menu Bar Quick Chat, global reusable prompts, `⌘K` search, keyboard-first desktop workspace.
- **Themes & Backup**: Handcrafted light & dark themes (free: `Aubergine`, `Daylight`, `Midnight`; Pro: `Ember`, `Fjord`, `Glacier`, `Stone`, `Blossom`, `Sunrise`, `GitHub Dark`, `Ocean`, etc.) and full portable backup export/import (`.byokchat`).

## 4. Pricing & Plans (Reference US App Store Prices)
- **Free Starter Plan**: Basic light & dark themes (`Aubergine`, `Daylight`, `Midnight`), 1 provider account, 1 project, 1 MCP server, search by title only, today-only analytics.
- **BYOK Pro**: All premium themes, unlimited provider accounts, unlimited projects, unlimited remote MCP servers, full-text search (SQLite FTS5), and analytics ranges (`7D`, `30D`, `Month`, `All time`).
  - Lifetime: `$29.99` (one-time) | Yearly: `$19.99/yr` | Monthly: `$3.99/mo` *(reference US prices; App Store pricing varies by region)*.
- **Important**: BYOK Pro unlocks app features/limits only — **it does NOT include AI credits or model usage** (users pay their chosen AI providers directly).

## 5. Claims Guardrails (Do Say / Never Say)
- **Do say**:
  - API keys stay in **Apple Keychain**; chats, projects, and files stay on-device.
  - Requests go straight to your chosen AI provider (no proxy markup on your keys).
  - Pay providers directly at their own rates.
- **Never say**:
  - Never claim BYOK Pro includes AI credits or free unlimited frontier model usage.
  - Never claim "zero analytics / zero telemetry ever" without nuance — optional anonymous usage analytics exists and can be turned off anytime in Settings.
  - Never claim iPad support, Android/Windows support, or invented user/review counts.

## 6. Brand & Visual Direction
- **Fonts**: `Plus Jakarta Sans` (display/UI), `JetBrains Mono` (code/mono), `Noto Sans Symbols 2` (macOS key glyphs), `Inter` (promo video).
- **Palette** (`src/theme.ts`):
  - iOS Aubergine dark: `#130E1B`–`#2E223C`, accents `#B783F2` (violet) & `#6E8BFF` (blue)
  - macOS Sunrise light: `#FFF9F2`–`#FBDCC0`, warm ink `#211915`, accents `#EA580C` (coral) & `#4F6BFF` (BYOK blue)
  - Promo video dark: `#080F1F`–`#0D1830`, accent `#5CA8FF`
- **Icon**: `public/shared/icon.png`

## 7. Current Asset Inventory (`apps/byokchat/public/`)
- `shared/icon.png` (official 1024×1024 icon), `shared/frames/` (iPhone 18 Pro burgundy & black), `shared/icons/` (provider & MCP SVGs)
- `iOS/1.8/`: 12 raw iPhone captures (9-slide `default` & `fancy` App Store sets)
- `macOS/1.0/`: 6 raw macOS captures (5-slide `light`, `dark`, `fancy` sets)
- `audio/` & `voiceover/`: Promo music, SFX, and 7 voiceover clips backing `promo-vertical` & `demo-wide`
- `recordings/`: Pending (`ios-preview` and `mac-preview` disabled until real clips are added)
