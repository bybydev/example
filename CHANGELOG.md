# Changelog

## v1.x

- Conversation forking/branching

## macOS v1.2 (next)

- Export/Import Backup (done)
- Remove global prompts from new chat empty state


## macOS v1.1 (2026-12-12)

- Add Menubar Quick Chat
- Unified reasoning with tool calls
- Allow loopback HTTP MCP endpoints
- Add global reusable prompts
- Enhance settings view


## iOS v1.5 (2026-12-10)

- Unified reasoning with tool calls
- Add global reusable prompts
- Export/Import Backup
- Direct Camera Capture (downscales, compress)
- Fix Composer hard to touch sometimes
- Onboarding Soft-paywall


## iOS v1.4 (2026-12-06)

- Track exact error code and where it failed
- Improve provider error tracking and analytics
- Harden and test all provider adapters
- Add Test Connection before saving a provider
- Redesign connection editor
- Harden remote MCP: legacy fallback, session recovery, multi-server refresh
- Redesign analytics views with cards and charts
- Add Ember, Fjord, Glacier, and Stone themes
- Aubergine, Daylight, and Midnight are now the free themes
- Enable prompt caching for Anthropic, OpenRouter, and OpenAI
- Fix Token Mix double-count and provider billing errors
- Update legal and website links to byok.pro
- Update model catalog


## macOS v1.0 (2026-11-29)

- Launch native macOS app, renamed to BYOK Chat
- Redesign AI Providers, Projects, and MCP Servers workspaces with inline settings
- Redesign Library with in-place preview and hover tooltips
- Add GFM footnotes, fix LaTeX rendering, show sources in themed popover
- Polish reasoning disclosure, composer model picker, and message actions
- Faster math/table rendering and chat switching, no more jumpy scroll
- Add Developer Tools, diagnostics, and seed data
- Complete Pro parity: upsell, gating, and analytics


## iOS v1.3 (2026-11-23)

- Add 2-layer model catalog
- Add Fireworks, Together, Alibaba Qwen, and Groq providers
- Add full-text chat search (SQLite FTS5)
- Add expandable active provider row
- Update additional headers and edit connection flow
- Remove model catalog status from settings


## iOS v1.2 (2026-11-21)

- Add z.ai, Moonshot (Kimi), MiniMax, Mistral, Ollama, and LM Studio providers
- Update Anthropic, Gemini, OpenAI, xAI, DeepSeek, OpenRouter, and NVIDIA models
- Overhaul chat storage and cleanup for large, multi-year archives
- Improve long-term analytics storage and performance
- Add chat settings and All Chats button in sidebar
- Improve markdown tables and image handling
- Many chat performance fixes (blank long chats, disappearing messages)
- Update themes, onboarding, and settings data management


## iOS v1.1 (2026-11-18)

- Update model catalog with new GPT and Claude models
- Improve analytics views
- Polish target picker, connection editor, and library


## iOS v1.0 (2026-10-17)

- First App Store release
- Add onboarding, theme catalog, and BYOK Pro purchase flow
- Gate extra themes, projects, provider accounts, and MCP servers behind Pro
- Add analytics dashboard, telemetry logs, and diagnostics
- Add Library for saved files, fix orphan-file cleanup
- Add native OpenAI and xAI Responses support
- Compact new-chat composer with focused model picker
- Friendly inline error messages, background streaming, lazy chat loading
- Fix markdown table wrapping and DeepSeek pricing


## 0.1.1 (2026-08-08)

- Add native Anthropic and Gemini providers
- Add tool calling and remote MCP servers with per-chat approvals
- Add Projects with iCloud sync and project context files
- Add image and file attachments in chat
- Add usage and cost dashboard
- Harden context budgeting, fix streaming scroll bugs


## 0.1.0 (2026-08-07)

- First working build: BYOK OpenAI-compatible providers and streaming chat
- Add per-chat provider settings and conversation persistence
- Add context window budgeting
- Add backup export/import and data portability
