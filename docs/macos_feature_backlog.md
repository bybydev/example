# macOS App (`BYOKmac`) — Suggested Feature Backlog

**Target:** `BYOKmac` (macOS 15.0+, App Sandboxed / Mac App Store)  
**Planned Versions:** v1.1 and future releases  
**Date:** 2026-12-08  

---

## Baseline (Already Shipped / In Progress)

`BYOKmac` already includes:
- Rich transcript rendering: Markdown, syntax highlighting, LaTeX, Mermaid diagrams, and sandboxed HTML/SVG artifact preview
- Projects, Library, Usage Analytics, Diagnostics, and Data Import/Export
- Remote MCP servers with per-chat and per-project tool configuration and MCP Prompts
- Pinned chats, full-text search (`⌘K`), find in conversation (`⌘F` / `⌘G`), Markdown export (`⇧⌘E`), transcript text sizing (`⌘+` / `⌘-` / `⌘0`), and previous/next chat navigation (`⌥⌘↑` / `⌥⌘↓`)
- App Sandbox constraints (`ENABLE_APP_SANDBOX: YES` in `project.yml`) — all backlog items below are designed to work cleanly within the macOS App Sandbox.

---

## 1. Mac-Native Headline Features

### Menu Bar Quick Chat (`MenuBarExtra`)
- **Summary:** Compact menu bar popover for fast one-off questions without switching spaces or windows, with an **Open in Main Window** action to promote the thread into the full workspace.
- **Fit & Reuse:** Works cleanly inside the App Sandbox and reuses `MacChatSessionModel` and `MacProviderModel`.
- **Target:** v1.1 candidate

### Multi-Window Support ("Open in New Window")
- **Summary:** Move beyond the single `Window("BYOK Chat", id: BYOKmacWindowID.main)` in `BYOKmac/App/BYOKmacApp.swift` by supporting `WindowGroup` or dedicated pop-out chat windows so users can keep reference chats and active coding/writing chats side by side.
- **Target:** v1.1 / v1.2 candidate

### Unified Command Palette (`⌘K` or `⇧⌘P`)
- **Summary:** Floating keyboard-driven command palette to jump to any chat, switch models or provider accounts, open Projects / Library / Analytics / Settings, toggle tools, or trigger quick conversation actions.
- **Target:** v1.1 / v1.2 candidate

### macOS Services, Share, App Intents & URL Scheme (`byokchat://`)
- **Summary:** Enable system-wide entry points:
  - Right-click selected text anywhere on macOS → **Services → Ask BYOK Chat**
  - Shortcuts / Raycast / Alfred integration via `AppIntents` and a `byokchat://` URL scheme to launch a chat prefilled with text or a file.
- **Target:** Future release

---

## 2. Chat & Power-User Workflows

### Branch / Fork Conversation from Any Message
- **Summary:** Add a **Branch from here** action on messages in `BYOKmac/App/MacRichMessageView.swift` to duplicate the conversation up to that turn into a new chat.
- **Value:** Lets users explore alternate prompts or test another model on the exact same context without losing or overwriting the original thread.
- **Target:** v1.1 candidate

### Live Context Window Indicator + Conversation Compaction
- **Summary:**
  - Show a compact live context-usage indicator in the chat header or composer using the resolved context window and token budget already calculated in `BYOKchatProviderCore`.
  - Pair with optional **Summarize & Compact** (Phase 5 in `docs/context_caching_compaction_plan.md`) so long desktop sessions stay fast, cheap, and within model context limits.
- **Target:** Context meter in v1.1; Compaction in v1.1 or v1.2 (shared core + iOS/macOS)

### Side-by-Side Model Compare (2-Pane Compare Mode)
- **Summary:** Send one prompt to two models/providers simultaneously (e.g., Claude vs. GPT vs. local Ollama) in a split desktop layout with per-pane latency, token, and cost readouts from `ChatBilling`, plus a one-click **Continue in Chat** action on the preferred answer.
- **Target:** v1.2 / future release

### Reusable Prompt Library / Slash Templates (`/`)
- **Summary:** Lightweight local prompt snippets (separate from remote MCP Prompts) triggered by typing `/` in the composer (e.g., `/review`, `/summarize`, `/sql`) with optional placeholders such as cursor position or clipboard/selection insertion.
- **Target:** v1.1 / v1.2 candidate

---

## 3. High-Leverage Quick Wins & Polish

### Keyboard-First Model Switcher (`⇧⌘M` or `⌘/`)
- **Summary:** Open the model/account target popover in `BYOKmac/App/MacChatPaneView.swift` directly from the keyboard with instant type-to-filter search across providers and models.
- **Target:** v1.1 candidate

### Per-Chat Cost & Cache Pill in Chat Header
- **Summary:** Display a subtle clickable badge in the chat header (e.g., `$0.04 · 68% cached`) that opens that conversation's Analytics sheet.
- **Target:** v1.1 candidate

### Folder & Multi-File Drag-and-Drop Enhancements
- **Summary:** Support dropping multiple code/text files (or a small folder) onto the composer with an inline preview and estimated token footprint before sending.
- **Target:** v1.1 / v1.2 candidate

### Export Upgrades
- **Summary:**
  - Add **Copy Conversation as Markdown** alongside **Export Conversation as Markdown…** (`⇧⌘E`).
  - Add **Export as PDF / HTML**.
  - Add **Save As…** directly on code blocks and HTML / SVG / Mermaid artifact previews.
- **Target:** v1.1 / v1.2 candidate

### Temporary / Incognito Chat
- **Summary:** One-click ephemeral chat that is never persisted to conversation history or the full-text search index—ideal for throwaway queries or sensitive snippets.
- **Target:** v1.1 / future release

---

## Candidate Release Bundles

- **Bundle A — "Desktop Speed" (Focused v1.1):**
  - Menu Bar Quick Chat (`MenuBarExtra`)
  - Branch / Fork Conversation
  - Keyboard-First Model Switcher (`⇧⌘M`)
  - Live Context Window Indicator + Header Cost/Cache Pill
- **Bundle B — "Workspace Upgrade" (Power-User v1.1):**
  - Multi-Window / Pop-out Chats
  - Unified Command Palette
  - Branch / Fork Conversation
  - Local Prompt Snippets (`/`)
- **Bundle C — "Model Lab" (BYOK Differentiator):**
  - Side-by-Side Model Compare
  - Live Context/Cost Pill
  - Branch / Fork Conversation
