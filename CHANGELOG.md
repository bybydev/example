# Changelog

## iOS v1.9 & macOS v1.4 (Unreleased)

- Replace legacy SwiftUI transcript renderers, `MarkdownUI`, and `LaTeXSwiftUI` with the new shared native block-virtualized chat renderer (`Packages/BYOKChatRenderer`) across iOS, macOS, and Quick Chat
- Redesign and polish the reasoning & tool-call timeline (single `1pt` rail, excerpt-first thoughts, >10-step folding, inline JSON payload highlighting and truncation)
- Add opt-in Local Notifications on iOS and macOS for background replies, failures, and MCP approval/elicitation prompts with deep-linking
- Add minimal pass-through Declared Age Range compliance support for iOS and macOS
- Update model catalog (Claude 5.6) and fix interactive MCP card state across consecutive requests


## iOS v1.8 & macOS v1.3 (2026-12-21)

- Add Unified Memory: Free opt-in Saved Memories across all providers and Pro Reference Past Chats via local SQLite FTS5 search
- Add built-in local Web Fetch (`fetch_url`), sandboxed JavaScript (`run_js`), and cache-safe local date/timezone context injection
- Implement resilient `.byokchat` backup restore with section-isolated decoding, per-item sanitization, non-fatal warnings, and security-scoped archive staging
- Consolidate AI settings and move Web Search and Web Fetch to global toggles under Web Access
- Add Vercel AI Gateway provider
- Add monochrome brand logos for curated MCP servers
- Update model catalog and tool-calling limits, and fix multi-line display math trimming


## iOS v1.7 (2026-12-17)

- Add Web Search menu toggle and expanded pills in composer, plus expandable result links on web search turns
- Add Projects banner and shared themed segmented control in Project Detail and Analytics
- Improve markdown typography, list bullets/spacing, citation pills, code block spacing, and empty states
- Polish reasoning timeline animation and unify live activity line
- Sort provider models by release date by default and update model catalog


## macOS v1.2 (2026-12-17)

- Add `.byokchat` Export/Import Backup and Reset Data
- Add Temporary Chat in Menu Bar Quick Chat
- Add Meta AI provider and Chat Completions / Responses API selection for Custom OpenAI-Compatible servers
- Add native server-side Web Search and curated suggested MCP servers catalog
- Add composer voice input and in-chat Find (`⌘F`)
- Add Espresso (dark) and Stone (light) Pro themes and redesign macOS onboarding layout
- Improve markdown typography, tables, callouts, citation pills, code blocks, reasoning timeline, and compact composer model picker
- Sort provider models by release date by default, fix vertically flipped Mermaid diagrams, and update model catalog
- Remove global prompts from new chat empty state and disable remote product analytics


## iOS v1.6 (2026-12-16)

- Add Meta AI provider and Chat Completions / Responses API selection for Custom OpenAI-Compatible servers
- Add native server-side Web Search across supported providers
- Add curated suggested MCP servers catalog
- Add composer voice input, in-chat Find, Tools sheet, improved error cards, and Reset Data
- Simplify AI providers empty states and picker-first add flow
- Disable remote product analytics and Starter Preview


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
