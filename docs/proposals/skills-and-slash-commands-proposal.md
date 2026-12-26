# Proposal: Skills and Slash Commands

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores *proposed* skills and `/` slash commands for iOS (`BYOKchat`), macOS (`BYOKmac`), Quick Chat, and `BYOKchatProviderCore`. None of the proposed slash command menu, skill storage, or execution flows exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

- **Status** — **Proposal only** (not implemented)
- **Platforms** — iOS, macOS, and macOS Menu Bar Quick Chat
- **Shared code** — `BYOKchatProviderCore`

## First release

Let users type `/` to find an app action, insert a saved prompt, or run a skill with their selected model. Ship the command menu and manual skills together. A user should be able to create a workflow once, switch providers, and reuse it without rewriting the instructions.

For example, a user creates a **Release notes** skill in their app project. They attach a changelog, select `/release`, type `v1.6`, and press Send. The transcript shows **Release notes** and `v1.6`. The provider receives the skill's Markdown instructions, the user's text, and the attachment. A follow-up like “Make the second paragraph shorter” uses ordinary chat behavior. The release instructions only run again if the user invokes the skill or regenerates that turn.

| Item | What selecting it does | Example |
| --- | --- | --- |
| App action | Opens an existing local control or flow without a model request | `/model` opens the model picker |
| Prompt alias | Inserts editable preset text into the draft | `/intro` inserts a saved introduction |
| Skill | Attaches reusable instructions to the next send | `/review` applies the project's review checklist |
| Tool | Provides a capability the model can use under existing permissions | Web Fetch or GitHub MCP |

Keep existing prompts and their picker working. Aliases are optional. Users can copy a prompt into a skill without changing the original.

## Command menu

Open suggestions when the first non-whitespace character in a draft is `/` and the cursor is in the command token. Filter locally by alias, display name, and description. Group matches by recent selections, current project, global items, built-in skills, and app actions. Show an item's kind and scope, and display each item once.

| Surface | Interaction |
| --- | --- |
| iOS | Show a compact list above the keyboard. Tap to select. Add a Skills entry to the attachment menu so users can discover skills without typing a slash. |
| macOS | Show a popover near the editor. Use ↑ and ↓ to navigate, Tab or Return to select, and Escape to dismiss. Return while the menu is open must never also send the draft. |
| Menu Bar Quick Chat | Reuse the macOS interactions. Offer only actions and scopes available in the current session. Keep temporary drafts, recent selections, and invocation history in memory until explicitly saved or dismissed. |

### Draft behavior

- Require explicit selection before interpreting a command. Typing or pasting text alone never executes an action. Leave unknown commands, file paths, URLs, and dismissed matches as literal text. Allow `//` at the start to escape a literal slash.
- For a selected prompt, replace the command token with its editable text. Keep any remaining draft text and attachments. Preserve the existing append behavior when inserting through the regular prompt picker.
- For a selected skill, replace the command token with a removable chip. Keep the rest as the user's message. Tapping the chip opens the instructions, scope, and any capability warnings. Removing it leaves the message and attachments intact.
- Allow one skill per send in the first release. Selecting another replaces the chip. Never send automatically. Support attachment-only input or a skill such as `/summarize` acting on earlier messages. Ask for input when the selected skill has nothing to work on.
- Bind the chip to the same draft as the text. Restore it when returning to that draft. If the skill is deleted, disabled, or outside the current project, keep the text and ask the user to remove or replace the unavailable skill before sending.
- Provide VoiceOver labels for the command, kind, scope, and selected skill. Keep focus in the editor after selection. Respect marked text during input method composition.

### Initial catalog

| Built-in skill | Expected result |
| --- | --- |
| `/translate` | Translate into the requested language while preserving formatting. Ask for a missing target language. |
| `/summarize` | Summarize supplied text, an attachment, or the available conversation context. |
| `/rewrite` | Improve wording while preserving meaning and the requested tone. |
| `/explain` | Explain a topic at the requested level with an example. |
| `/research` | Use enabled web capabilities or supplied sources. Cite only sources actually consulted and flag gaps. |
| `/compare` | Compare options against common criteria and explain tradeoffs. |
| `/review` | Review supplied code or documents and prioritize actionable findings. |
| `/extract` | Extract specified fields from supplied content and mark missing values. |

Offer `/model`, `/tools`, `/attach`, `/export`, `/new`, `/skills`, and `/help` wherever the corresponding flow exists. Selecting an action consumes the command token only. Preserve unsent work when navigating away or cancelling. Keep destructive operations out of the initial catalog.

## Management and scope

Extend **Settings → Prompts & Skills** with separate Prompts and Skills lists. Let users enable or disable built-ins, duplicate one to customize it, and create, edit, or delete their own skills. Expose project skills from project settings as well.

The initial editor has a name, slash alias, short description, Markdown instructions, scope, optional icon, and enabled state. Show the resulting command and any naming conflict before saving. A skill can be global or belong to one project.

### Name resolution

1. Reserve app action names across all scopes, even on surfaces where an action is unavailable.
2. Resolve enabled items in the active project first, then global user items, then built-in skills.
3. Use one alias namespace for prompts and skills within each scope. Store aliases without the slash, compare case-insensitively, and reject same-scope duplicates. Show which lower-priority item a new alias would override.
4. Keep other projects out of suggestions and recents. Recompute matches when the active project changes. Resolve a selected chip by stable ID so a different skill with the same alias cannot silently replace it.

For example, `/review` can use Swift conventions in an app project and editorial guidelines in a marketing project. Outside those projects it falls back to the user's global review skill or the built-in one.

## Shared implementation

Keep parsing, resolution, storage rules, and request preparation in the shared core. Platform views own presentation, keyboard handling, and routing to local actions.

| Proposed component | Responsibility and integration |
| --- | --- |
| `SlashCommandParser` | Identify the editable token range, query, and trailing input without changing the draft. |
| `SlashCommandRegistry` and `SlashCommandResolver` | Combine available actions, prompt aliases, and skills. Apply scope, conflict, and ranking rules. Return a typed selection for the platform to handle. |
| `Skill`, `SkillStore`, and `BuiltInSkills` | Store user definitions locally, bundle built-in Markdown, and track overrides by stable ID. Add optional aliases to [ProjectPromptPreset](../../Sources/BYOKchatProviderCore/ProjectWorkspace.swift). |
| `SkillInvocation` | Snapshot the selected ID, display name, alias, and resolved instructions on the user [ChatMessage](../../Sources/BYOKchatProviderCore/ConversationTypes.swift) at send time. Keep message content editable and separate. |
| `SkillContextBuilder` | Prepare the active turn for [ChatRuntime](../../Sources/BYOKchatProviderCore/ChatRuntime.swift) before [ChatContextBuilder](../../Sources/BYOKchatProviderCore/ChatContextBuilder.swift) budgets the request. |

Use the existing [iOS prompt picker](../../BYOKchat/Features/Chats/ChatPromptsPickerView.swift), [macOS chat pane](../../BYOKmac/App/MacChatPaneView.swift), and [Quick Chat model](../../BYOKmac/App/MacQuickChatModel.swift) as integration points. Reuse prompt storage and validation from [GlobalPromptPresetPolicy](../../Sources/BYOKchatProviderCore/DataPortability.swift). Give slash discovery its own scope filter because the existing picker also lists other projects.

### Request lifecycle

1. On Send, validate scope and current capabilities. Snapshot the selected instructions once. Leave ordinary messages on the existing request path.
2. Include instructions as clearly separated user-level content for the active turn. Preserve system and project instructions, the selected model, and existing tool configuration. Keep the full skill catalog out of ordinary requests.
3. Budget the expanded turn before sending. If it cannot fit, retain the draft and explain what to shorten. Reuse existing context warnings when earlier history is omitted.
4. Apply the same snapshot to tool continuations within that turn. Avoid duplicate expansion when rebuilding context. Later turns retain the original user text and assistant answer without reinserting old skill instructions.
5. Show a compact skill label in history. Regeneration uses the original snapshot even after the definition changes. Editing a message starts with its snapshot and lets the user remove or replace it. Recheck current tool permissions on every run.

### Capability and privacy rules

- Instruction-only skills work with text models that lack tool calling. If a workflow needs unavailable web access, offer to use supplied sources or open tool settings. Never imply that live research occurred without access.
- Skills cannot enable tools, bypass MCP approvals, change models, or grant access to another project's files. Keep existing restrictions in temporary sessions.
- Include user skills, aliases, and built-in preferences in the first release's [backup and restore flow](../../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift). Decode missing fields from older backups as empty or unset. Preserve project ownership when IDs are remapped on import.
- Treat instruction snapshots as conversation data. Explain that a conversation backup can include invoked instructions even when the skill library is excluded. Keep plain transcript exports readable with the label and user text. Exclude instruction bodies, arguments, and file contents from telemetry.

## Delivery checklist

### Milestone 1 — Commands

- [ ] Implement the shared parser, registry, scope resolution, and optional prompt aliases.
- [ ] Connect local actions and suggestions to new chats, existing chats, and Quick Chat.
- [ ] Verify literal slashes, pasted paths, keyboard selection, accessibility, and draft preservation.

### Milestone 2 — Manual skills

- [ ] Ship the eight built-ins, custom skill editor, prompt conversion, and global and project storage.
- [ ] Add the removable chip, instruction preview, history label, and invocation snapshots.
- [ ] Integrate send, continuation, edit, regeneration, context budgeting, and backup restore.
- [ ] Verify the scenarios below on both platforms before releasing milestones 1 and 2 together.

| Acceptance scenario | Expected behavior |
| --- | --- |
| Type `/model`, select it, then cancel | No provider request, new message, or loss of draft content. |
| Select a prompt alias with an attachment present | Text remains editable and the attachment stays in place. |
| Switch between projects with different `/review` skills | Each project resolves its own skill. Other projects' items stay out of recents. |
| Run `/rewrite` with a text-only local model | Only the chosen skill is included, with no tool dependency. |
| Run `/research` with web access disabled | The user sees the limitation before sending and no settings change automatically. |
| Run a skill through a tool call, then send a normal follow-up | The tool continuation retains the instructions once. The follow-up omits them. |
| Edit or delete a skill, then regenerate an earlier response | The original instructions remain available and current permissions still apply. |
| Restore an older backup, then round-trip a new backup | Existing prompts survive. New aliases, skills, scope, and invocation history round-trip. |
| Dismiss an unsaved temporary Quick Chat | No temporary invocation, draft, or recent selection persists. |

## Later milestones

### 3. Portable skills

Add standalone `SKILL.md` and ZIP import/export. Start with Markdown instructions, name and description metadata, and explicitly referenced text resources. Preview the package, alias conflicts, and included files before saving. Validate paths, file types, and expanded sizes. Exclude executable scripts, credentials, and automatic tool configuration.

```text
research/
├── SKILL.md
├── references/source-quality.md
├── templates/report.md
└── byok.json
```

Keep BYOK preferences in an optional `byok.json` so the Markdown remains usable independently. Load only resources required for the invocation. Show the user which content will be sent to the selected provider.

### 4. Richer workflows

- Add typed inputs such as target language, tone, and research depth. Let skills declare preferred tools and explain missing capabilities before sending.
- Show an estimated input-token breakdown for instructions, references, and additional tool definitions. Label estimates clearly and use available model pricing where known.
- Add **Save as Skill** to turn selected conversation content into an editable draft. Preview the content before asking a model to generate instructions.
- Extend the release notes example with GitHub MCP. With the user's existing permissions, collect merged pull requests, apply project guidelines, and draft localized release notes for review.

### 5. Optional discovery and comparison

Allow users to opt individual skills into automatic discovery. Send only eligible names and descriptions to compatible models, then load full instructions through a scoped `load_skill` tool on demand. Keep imported skills manual by default and show automatic activations in the conversation.

Explore running the same invocation across multiple selected models with a preview of provider destinations and estimated costs. Require explicit selection before sending the same content to multiple providers. Compare outputs, latency, and reported usage side by side.
