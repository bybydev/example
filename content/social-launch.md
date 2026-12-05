# Social Media Launch Kit — AI Agent Skills Explained

Ready-to-paste social copy paired with the Remotion-rendered social stills and vertical Shorts defined in `content/social-assets.json` (rendered automatically by `.github/workflows/render.yml` with `composition: SocialOnly` or `Full`).

> Replace `<YOUTUBE_URL>` with your published YouTube link before posting.

---

## Rendered Social Visual Assets (`content/social-assets.json`)

### Social Stills (`1920×1080` PNG)
| Composition ID | Release Asset File | Best Used For |
| --- | --- | --- |
| `SocialStill01ProgressiveDisclosure` | `out/social/social-01-progressive-disclosure.png` | X / LinkedIn launch hero image (`-94%` startup tokens) |
| `SocialStill02SkillAnatomy` | `out/social/social-02-skill-anatomy.png` | Thread slide #2 / developer folder cheat sheet |
| `SocialStill03EcosystemMap` | `out/social/social-03-ecosystem-map.png` | Thread slide #3 / LinkedIn 2×2 stack map (high-save graphic) |
| `SocialStill04McpVsSkills` | `out/social/social-04-mcp-vs-skills.png` | Thread slide #4 / MCP vs. Skills comparison |

### Vertical Shorts (`1080×1920` MP4 — YouTube Shorts / TikTok / Reels)
| Composition ID | Release Asset File | Length | Hook |
| --- | --- | ---: | --- |
| `Short01StartupTokenMath` | `out/social/social-short-01-startup-token-math.mp4` | ~27s | Cut AI Agent Startup Tokens by 94% |
| `Short02McpVsSkills` | `out/social/social-short-02-mcp-vs-skills.mp4` | ~31s | MCP vs. Agent Skills: Hands vs. Playbook |
| `Short03ZeroContextScripts` | `out/social/social-short-03-zero-context-scripts.mp4` | ~29s | Run 400-Line Scripts at Zero Token Cost |

---

## X / Twitter

### Single Launch Post *(attach `social-01-progressive-disclosure.png`; put link in Reply #1)*
```text
Stuffing every team rule into one giant AGENTS.md burns 20K–40K tokens on every turn—and your coding agent still ignores half of it.

AI Agent Skills fix this with a plain folder + 3-tier progressive disclosure:

• Tier 1: ~80 tokens/skill metadata index (94% startup savings)
• Tier 2: Full SKILL.md playbook loaded only on match
• Tier 3: Python/shell scripts execute off-context (only stdout returns)

Full visual engineering breakdown in the reply 👇
```

**Reply #1:**
```text
Watch the full explainer (including SKILL.md anatomy, MCP vs. Skills vs. Rules vs. Subagents, popular GitHub repos, and supply-chain security): <YOUTUBE_URL>
```

### Mini Thread *(4 posts attaching all 4 rendered social PNGs)*
- **1/4 *(attach `social-01-progressive-disclosure.png`)*:**
  `The biggest upgrade in modern AI coding agents isn't a new model—it's a plain directory called an Agent Skill. Instead of preloading 30 workflows (40K tokens), progressive disclosure scans just YAML frontmatter (~2,400 tokens). Here is how the whole architecture fits together 🧵👇`
- **2/4 *(attach `social-02-skill-anatomy.png`)*:**
  `On disk, a skill needs no compiler and no background daemon. Just one required SKILL.md (frontmatter router + lean <500-line playbook) plus optional scripts/, references/, and assets/—all versioned and PR-reviewed right inside Git.`
- **3/4 *(attach `social-03-ecosystem-map.png`)*:**
  `Engineers constantly mix up 4 distinct primitives: Always-On Rules (AGENTS.md), MCP Servers, Agent Skills, and Subagents. Map them across 2 axes—Always Loaded vs. On Demand, and Knowledge vs. Tools/Execution—and every architectural decision clicks.`
- **4/4 *(attach `social-04-mcp-vs-skills.png`)*:**
  `Quick rule of thumb: MCP gives your agent hands (authenticated tools like Postgres or GitHub). Skills give it the playbook (lock_timeout checks, staging previews, rollback plans). Watch the full visual walkthrough + security checklist here: <YOUTUBE_URL>`

---

## LinkedIn *(attach `social-03-ecosystem-map.png` or carousel of all 4 PNGs)*

```text
Every engineering team adopting AI coding agents hits the same wall within two weeks:

You keep adding PR rules, SQL checklists, and formatting specs to AGENTS.md—and suddenly you are paying 30,000+ tokens on every turn while the model ignores rules buried in the middle.

Agent Skills (the open SKILL.md convention) solve this with 3-tier progressive disclosure:
1. Discovery (~80 tokens/skill): Only YAML names and trigger descriptions sit in startup context.
2. Activation: When a task matches, the agent calls its normal file-read tool to load SKILL.md on demand.
3. Zero-Context Execution: Deterministic scripts in scripts/ run in the shell so only compact stdout enters the context window—never the 400 lines of source code.

And remember how the 4 agent primitives actually compose:
• AGENTS.md = tiny universal repo conventions
• MCP = hands (authenticated access to Postgres, GitHub, Slack)
• Agent Skills = playbooks + deterministic validators
• Subagents = isolated context windows for heavy search or verification

Watch the full visual breakdown (including building your first skill, popular GitHub repos like anthropics/skills & obra/superpowers, and supply-chain security hygiene):
<YOUTUBE_URL>

Which repetitive workflow from your week would you turn into an Agent Skill first?

#AIAgents #SoftwareEngineering #MCP #ClaudeCode #Cursor #AIEngineering
```

---

## YouTube Shorts / Reels / TikTok Publish Metadata

> **YouTube Studio checklist for every Short:**
> - **Category:** `Science & Technology` · **Language:** `English`
> - **Related Video:** Link directly to your main long-form video (`AI Agent Skills Explained`) in YouTube Studio.
> - **Captions:** Burned-in refined captions are already rendered inside each vertical MP4 via `ShortFrame.tsx`.

### Short 1 — `social-short-01-startup-token-math.mp4` (~27s)
- **Title:** `How AI Agent Skills Cut Startup Tokens by 94% #Shorts`
- **Best Thumbnail Frame:** `~00:23` *(40,000 vs 2,400 token bars + glowing `-94%` emerald card)*
- **Description:**
```text
Loading 30 workflows into one mega-prompt burns ~40,000 tokens before Turn 1. Tier 1 progressive disclosure parses only YAML frontmatter (~80 tokens per skill), cutting startup overhead by 94%.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #AIAgents #AgentSkills #ClaudeCode #Cursor
```
- **Tags (Copy-Paste Comma-Separated — 237 chars):**
```text
ai agent skills,progressive disclosure,skill.md,agents.md,context window optimization,llm tokens,claude code,cursor ai,ai coding agents,ai engineering,spokio studio,shorts
```
- **Pinned Comment:**
```text
How big is your AGENTS.md or system prompt right now? Full 13-minute visual deep dive on Agent Skills here: <YOUTUBE_URL>
```

### Short 2 — `social-short-02-mcp-vs-skills.mp4` (~31s)
- **Title:** `MCP vs. Agent Skills: Hands vs. Playbook #Shorts`
- **Best Thumbnail Frame:** `~00:27` *(MCP = Hands + Skill = Playbook with green checkmarks + synthesis pill)*
- **Description:**
```text
MCP and Agent Skills aren't competitors. MCP gives your AI agent hands (authenticated tools like Postgres or GitHub), while a Skill gives it the playbook for using those tools safely.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #MCP #AgentSkills #AIAgents #SoftwareEngineering
```
- **Tags (Copy-Paste Comma-Separated — 243 chars):**
```text
mcp vs skills,model context protocol,ai agent skills,skill.md,postgres mcp,ai agent architecture,claude code,cursor,ai engineering,developer tools,spokio studio,shorts
```
- **Pinned Comment:**
```text
Are you pairing MCP servers with Skills yet, or still putting tool instructions in system prompts? Full breakdown here: <YOUTUBE_URL>
```

### Short 3 — `social-short-03-zero-context-scripts.mp4` (~29s)
- **Title:** `Run 400-Line AI Agent Scripts at Zero Token Cost #Shorts`
- **Best Thumbnail Frame:** `~00:25` *(Outside Context 400-line Python script locked out + 28-token stdout JSON inside context)*
- **Description:**
```text
The cleverest trick in Agent Skills Tier 3: when your agent executes a validation script in scripts/, the 400 lines of source code never enter the context window—only the compact pass/fail stdout returns.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #AgentSkills #AIAgents #Python #SoftwareEngineering
```
- **Tags (Copy-Paste Comma-Separated — 248 chars):**
```text
ai agent skills,skill.md scripts,zero context execution,progressive disclosure ai,ai coding agents,deterministic ai,claude code skills,cursor skills,python scripts,spokio studio,shorts
```
- **Pinned Comment:**
```text
What's one fragile prompt rule you'd replace with a 20-line validator script? Full Agent Skills guide here: <YOUTUBE_URL>
```

---

## Reddit / Developer Communities (`r/LocalLLaMA`, `r/ClaudeAI`, `r/cursor`, `r/ExperiencedDevs`)

**Title:** `Visual breakdown of AI Agent Skills (SKILL.md): 3-tier progressive disclosure, MCP vs. Skills vs. Subagents, and supply-chain security`

```text
A lot of teams are hitting the bloated AGENTS.md ceiling right now—stuffing 15–30 specialized workflows into global instructions burns tens of thousands of tokens per turn and degrades recall via lost-in-the-middle dilution.

I put together a visual engineering deep dive covering how the open Agent Skills (SKILL.md) convention actually works:

• 3-tier progressive disclosure: Tier 1 keeps ~80 tokens/skill (YAML name + description) in context; Tier 2 loads SKILL.md via normal file-read tools on match; Tier 3 runs bundled scripts via shell so only compact stdout enters context (0 tokens for script source code).
• Folder anatomy: SKILL.md (<500 lines, sharp routing description + negative boundaries) + scripts/ (deterministic checks) + references/ (edge-case lookup) + assets/ (static templates).
• Clear architecture boundaries: Always-On Rules (universal repo conventions) vs. MCP (external hands/APIs) vs. Skills (repeatable playbooks) vs. Subagents (isolated contexts).
• Security reality check: third-party skills sit inside the agent's trusted reasoning & shell loop—audit SKILL.md and scripts/, pin versions in Git, and sandbox untrusted runs.

If you prefer a visual walkthrough with animated diagrams, here's the full video: <YOUTUBE_URL>

Curious how other teams here are organizing skills across repos—are you keeping them checked into `.agents/skills/` per repo or sharing a central internal catalog?
```

---

## YouTube Community Tab Poll & 72-Hour Launch Rollout

### Community Poll
- **Question:** `Where do most of your AI coding agent workflows currently live?`
- **Options:** `One giant AGENTS.md / system prompt` · `Modular Agent Skills (SKILL.md)` · `Custom MCP servers + slash commands` · `Still typing instructions manually each session`

### Rollout Cadence
- **T+0h:** Publish YouTube video (`main.mp4`, `thumbnail.png`, `content/subtitles.srt`, `content/youtube-metadata.md`) + pinned comment.
- **T+1h:** Post X single launch post (`social-01-progressive-disclosure.png` + link in Reply #1) & LinkedIn post (`social-03-ecosystem-map.png`).
- **T+6h:** Publish YouTube Community Poll.
- **T+24h:** Publish **Short 1** (`social-short-01-startup-token-math.mp4`) with Related Video linked + Reddit/dev community post.
- **T+48h:** Publish **Short 2** (`social-short-02-mcp-vs-skills.mp4`) + X 4-part mini-thread.
- **T+72h:** Publish **Short 3** (`social-short-03-zero-context-scripts.mp4`) across YouTube Shorts, Reels & TikTok.
