# Features

## System-Wide Mac Workflows (Why Users Leave the Browser)

Global quick-ask bar: A configurable hotkey (typically ⌥Space) that opens a floating Spotlight-style input over any app, streams an answer immediately, and lets you promote the thread into the main window.

Inline text actions in any app: Select text in Xcode, Mail, Slack, or Notes -> hit a hotkey -> run a preset (fix grammar, translate, explain code, rewrite) -> replace or insert the result directly without copy-pasting.

Instant screen & clipboard capture: One-click region screenshot, active-window capture, or clipboard paste straight into the prompt for vision models.

Scratchpad / temporary chats: Quick one-off chats (often from a Menu Bar popover or shortcut) that stay out of saved history and sync.

## Chat, Model & Context Mechanics

Branching & forking: Edit any earlier user or assistant message and fork the thread without erasing the original path—essential when testing prompts or rescuing a derailed conversation.

Side-by-side multi-model comparison: Send one prompt to 2–4 models simultaneously to compare output quality, latency, and cost in real time.

Mid-thread model & reasoning switching: Swap providers or models inside the same conversation, with collapsible reasoning/thinking blocks and quick controls for reasoning effort (low/medium/high).

Folder & codebase attachment: Drag files or entire folders into the composer with .gitignore awareness, automatic binary skipping, and a pre-send token estimate.

Smart document handling: Native PDF support (letting users pick between direct PDF/vision upload vs. local text extraction to save tokens), plus automatic webpage/URL scraping when a link is pasted.

Context window controls: A live context-fill meter, the ability to exclude or pin specific messages from the context window, and a one-click "Summarize & continue in new chat" action when long threads degrade.

## Tools, MCP, Artifacts & Reusable Workflows

MCP (Model Context Protocol) client: Support for local stdio and remote HTTP/SSE MCP servers, per-chat tool toggles, and explicit approval prompts before a model executes write or shell tools.

Unified web search: Toggle native provider search (OpenAI, Gemini, Meta, Perplexity) when available, plus BYOK search fallbacks (Tavily, Exa, Brave Search) so models without built-in search can still browse.

Live Artifacts / preview pane: Side-by-side rendering for HTML/CSS/JS, SVG, Mermaid diagrams, LaTeX math, and interactive tables with one-click copy or file export.

Custom Assistants & slash prompts: Reusable personas that bundle a model, system prompt, temperature, MCP tools, and reference files—plus /slash prompt templates supporting dynamic variables like {{clipboard}} or {{selection}}.

Voice input & TTS: Push-to-talk dictation (local Whisper/Apple Speech or BYOK STT) and optional read-aloud TTS for long answers.

Fast search, sync & data ownership: Instant local full-text search across all chats, reliable iCloud sync (with optional Keychain sync for API keys), Markdown/JSON export, and importers for ChatGPT/Claude history dumps.


## BYOK Cost, Key & Local Model Controls

Granular cost telemetry: Live token counts and estimated USD cost per message and per thread—broken down by input, cached input, reasoning, and output tokens—plus a monthly spend dashboard grouped by provider and model.

Prompt caching visibility & toggles: First-class cache-control support (especially for Anthropic, OpenAI, Gemini, and Meta) showing cache-read hits and money saved on long threads or attached docs.

Model curation & presets: OpenRouter and multi-provider setups expose hundreds of models; users expect to pin a short favorites list, set aliases, and save parameter overrides (temperature, max output tokens, system prompt).

Multiple keys & custom headers: Support multiple API keys for the same provider (e.g., Work vs. Personal OpenAI accounts) and custom HTTP headers for corporate proxies or gateways.

Zero-config local model discovery: Auto-detect running Ollama, LM Studio, llama-server, or mlx-lm instances on localhost with live tokens/sec readouts, instead of making users type model IDs manually.

Data-sharing warnings: Clear badges on models that train on prompts or log data (such as free tiers or Meta Contributor endpoints).
