# BYOK Chat — Native AI Chat App for Mac & iPhone

Bring your own API keys. Chat with any AI provider — your keys, your data, your choice of model.

- Landing page: https://byok.pro
- App Store: https://apps.apple.com/app/id6799335915
- Changelog: [CHANGELOG.md](CHANGELOG.md)

## Why BYOK

Most AI chat apps charge a subscription and lock you to their models. BYOK Chat works the other way: paste your own API keys, pay providers directly at their own prices, switch models whenever you like, and export everything.

## Features

- **19 built-in providers** (17 cloud providers including OpenAI, Anthropic, Gemini, xAI, DeepSeek, OpenRouter, Groq, Mistral, NVIDIA, and more, plus local Ollama and LM Studio servers) and **custom OpenAI-compatible endpoints** (Chat Completions & Responses APIs) — see [docs/ai-providers.md](docs/ai-providers.md)
- **Native adapters** for OpenAI Responses, Anthropic Messages, Gemini GenerateContent, and xAI Responses, with unified streaming, reasoning, prompt caching, and tool calling
- **Native block-virtualized chat renderer** shared across iOS and macOS (`Packages/BYOKChatRenderer`) with GFM Markdown (tables, callouts, `<details>`, footnotes), pure-Swift LaTeX math, syntax-highlighted code with sandboxed HTML/SVG live preview, Mermaid diagrams, in-chat search, and a unified reasoning & tool-call timeline
- **Web Search & built-in local tools:** native server-side web search (OpenAI, Anthropic, Gemini, xAI, OpenRouter, DeepSeek) plus sandboxed local **Web Fetch** (`fetch_url`) and **JavaScript** (`run_js`) across tool-capable models
- **Unified Memory:** opt-in Free **Saved Memories** across all providers and Pro **Reference Past Chats** via local SQLite FTS5 search
- **Remote MCP servers** (Streamable HTTP / SSE) with per-chat tool toggles, approval prompts, interactive elicitations, and project inheritance
- **Workspaces & media:** image and file attachments, Projects with instructions, files, prompts, and tool presets, Library for saved files, voice dictation, and opt-in local notifications
- **Selective backup & restore (`.byokchat`)** with transactional rollback and resilient sanitization (credentials excluded)
- **On-device usage & cost analytics** per chat, model, and provider, including cache-read/write tracking
- **Platform-native experiences:** macOS Menu Bar Quick Chat (including Temporary Quick Chat) and global reusable prompts; direct camera capture on iPhone
- **Optional Pro** unlocks multi-connection support, full-text search & Reference Past Chats, historical analytics ranges, and extra projects/themes (saved data is always preserved)

## Privacy

- API keys and MCP credentials are stored in the Apple Keychain and never included in `.byokchat` backups
- Chats, projects, memories, and files stay locally on your device unless you export a backup
- Prompts are sent only to the provider you select
- Usage analytics and diagnostics are stored locally on-device in SQLite (clearable anytime in Settings) with remote product analytics disabled

## Project Structure & Documentation

- **Apps:** `BYOKchat/` (iOS 26.0+) and `BYOKmac/` (macOS 15.0+, sandboxed) generated from [project.yml](project.yml) via XcodeGen
- **Local Swift Packages (`Packages/`):**
  - [Packages/BYOKchatProviderCore](Packages/BYOKchatProviderCore/Package.swift) — shared non-UI core (`BYOKchatProviderCore` & `BYOKVoiceInput`)
  - [Packages/BYOKChatRenderer](Packages/BYOKChatRenderer/Package.swift) — shared CoreText/CoreGraphics chat renderer with UIKit and AppKit hosts
- **Official Docs:** Start with [docs/architecture.md](docs/architecture.md) for the full architecture overview and feature documentation index (unapproved ideas live separately in [docs/proposals/](docs/proposals/)).
