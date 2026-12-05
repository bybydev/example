# Storyboard — AI Agent Skills Explained

- **Target length:** **~13–14.5 minutes** (2,263 spoken words; ~14m10s @ 165 wpm / ~13m01s @ 180 wpm — verified with `mycli remotion doctor --storyboard`)
- **Audience:** Software engineers & AI builders — clear architectural mental models backed by real `SKILL.md` anatomy, progressive disclosure mechanics, context-window economics, authoring craft, and security trade-offs.
- **Examples strategy:** Distinct mini-examples woven across chapters (PDF/report generation, database/SQL migrations, code review & release automation) to show breadth across real engineering workflows.
- **Canvas & visual system (`src/theme/tokens.ts`, `src/ui/Stage.tsx`):** 1920×1080, 30 fps, full-canvas compact safe padding (`80px` X / `54px` Y → `1760×972px` live visual area)
  - Background: `#131B2E` (gradient to `#0F172A`) | Surface cards: `#1C2842` / `#253456` | Subtle border: `rgba(255,255,255,0.14)`
  - **Semantic color coding (consistent across every chapter):**
    - **Cyan (`#38BDF8`)** — Agent Skills, progressive disclosure, on-demand loading, clean portable architecture
    - **Amber (`#F59E0B`)** — Context cost, token overhead, trade-offs, MCP / Rules comparison axes, caution notes
    - **Emerald (`#34D399`)** — Deterministic scripts, context savings, verified outcomes, security hygiene, takeaways
    - **Rose (`#FB7185`)** — Bloated system prompts, instruction interference, anti-patterns, prompt-injection & supply-chain threats
  - Typography (`public/fonts/`, `src/theme/fonts.ts`): `Space Grotesk` (`display`) for titles & thumbnails, `Inter` (`sans`) for body & captions, `JetBrains Mono` (`mono`) for YAML/Markdown/paths/counters, `Caveat` (`handwritten`) for callout annotations.
  - Audio (`src/lib/audio.tsx`): `VoiceoverTrack` (`public/voiceover/*.mp3`), global `<BackgroundMusic />` mounted once in `src/Video.tsx` (`public/music/bg-ambient.mp3`, `volume={0.08}`), and typed `<Sfx />` cues (`public/sfx/*.mp3`).
- **Motion-design & anti-slide-deck rules:**
  - **Toolkit, not a fixed layout mold:** Custom bespoke SVGs (context-window cross-sections, 3-tier loading funnel, interactive directory tree, 4-primitive architecture map, degrees-of-freedom slider, threat-model shield) laid out cleanly across the open `<Stage>` backdrop with generous negative space.
  - **Use boxes sparingly & leave breathing room:** Place diagrams, gauges, flows, and diffs directly on the backdrop wherever borders aren't needed.
  - **No permanent header/legend chrome:** Rely on `<Stage>`'s default transient chapter badge (`0px` layout cost, fades out after `~2.5s`).
  - **Intentional title hierarchy:** Omit `<SectionTitle>` completely on busy diagram/code beats; keep crisp single-line titles (no redundant subtitles) on spacious thesis/checklist beats.
  - **Beat persistence & loop geometry:** Reveal framing structure early (never leave blank canvas waiting on late cues), use `{ keepAtEnd: true }` on each chapter's last paragraph, and arrange closed loops as 4-node polygons so `SvgLink` lines never overlap.

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Focus | Target Words | Est. Time |
| --- | --- | --- | --- | ---: | ---: |
| 01 — Hook | `01-hook` | 1 | The bloated system-prompt paradox & Skills thesis (25–45s, < 60s) | 90 | ~0:33 |
| 02 — Why Mega-Prompts Break Down | `02-problem` | 2–4 | Token tax, instruction interference, attention dilution & library mental model | 232 | ~1:25 |
| 03 — Progressive Disclosure | `03-progressive-disclosure` | 5–8 | 3-tier loading engine (discovery, activation, scripts & zero-context execution) | 325 | ~1:58 |
| 04 — Anatomy of a Skill Folder | `04-anatomy` | 9–12 | Directory layout, YAML frontmatter routing, lean body, scripts/references/assets | 316 | ~1:55 |
| 05 — Skills vs. MCP vs. Rules vs. Subagents | `05-ecosystem-map` | 13–16 | 4-primitive map, hands vs. playbook, decision boundaries & full composition | 324 | ~1:58 |
| 06 — Designing Great Skills | `06-authoring-craft` | 17–20 | Trigger descriptions, degrees of freedom, script determinism, anti-patterns & evals | 296 | ~1:48 |
| 07 — Build Your First Agent Skill | `07-build-first-skill` | 21–23 | 4-step practical blueprint: pick workflow, scaffold SKILL.md, add script, test triggers | 209 | ~1:18 |
| 08 — Popular Skills on GitHub | `08-popular-github-skills` | 24–25 | Standout GitHub skill repos (`anthropics/skills`, `vercel-labs`, `obra/superpowers`) & CLI discovery | 143 | ~0:54 |
| 09 — Open Standard & Security | `09-portability-security` | 26–28 | Cross-agent portability, supply-chain threat model & practical security hygiene | 218 | ~1:19 |
| 10 — Recap & Outro | `10-outro` | 29–30 | 3-pillar mental model recap + Spokio Studio CTA | 110 | ~0:40 |
| **Total** | **10 chapters** | **30 paras** | **Full engineering explainer on AI Agent Skills** | **2,263** | **~14:10** |

---

## Chapter 01 — Hook (`01-hook`, paragraphs: 1)

**Goal:** Open with the relatable bloated `AGENTS.md` paradox, establish why stuffing instructions fails, and reveal Agent Skills as a simple on-demand folder architecture — tight 25–45s (~95 words) before the brand sting.

- **Paragraph 1 — The Bloated Prompt Paradox *(Spacious Thesis Beat, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"If you have ever stuffed coding standards, database checklists, and formatting rules into one giant agent instructions file, you have probably hit the same frustrating wall. Your model still ignores half the guidelines, burns thousands of tokens on every turn, and gets slower as the file grows. The real fix is not a larger context window or a complicated protocol. It is a deceptively simple folder of Markdown and scripts called an Agent Skill, built around one clever trick that loads specialized knowledge only when your agent actually needs it."*
  - **Beat:** Contrast an overflowing `AGENTS.md` mega-prompt tank (`rose`/`amber`) against a sleek, glowing `SKILL.md` folder (`cyan`/`emerald`) with on-demand loading beams. Ends calm and fully revealed for the brand sting wipe-in.
  - **Visuals:** Open canvas split — left side shows a towering vertical document stack (`AGENTS.md — 1,800 lines`) with overflowing rose warning bars and token-burn counter; right side snaps in a crisp glowing folder blueprint (`skills/safe-migration/SKILL.md`) with a single cyan activation laser and emerald `~80 tokens idle` badge. Single concise title at top (`"The Mega-Prompt Trap"` → morphs accent to `"Agent Skills"`). No transition SFX at end (brand sting owns exit/entry audio).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                     The Mega-Prompt Paradox                        |
    |                                                                    |
    |   +----------------------+             +------------------------+  |
    |   |  AGENTS.md (42 KB)   |             |  📁 Agent Skill        |  |
    |   |  ==================  |             |  ├── SKILL.md          |  |
    |   |  [████████████] 94%  |   ======>   |  ├── scripts/          |  |
    |   |  ! Ignored rules     |  on-demand  |  └── references/       |  |
    |   |  ! Token burn / turn |             |  [█         ] ~80 tok  |  |
    |   +----------------------+             +------------------------+  |
    |                                                                    |
    |        "Loaded every turn"                "Loaded only when needed"|
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"wall"` → `thud-low` SFX + rose warning glow on `AGENTS.md` stack; on `"tokens"` → `scale-up` SFX + animated token burn counter climbing; on `"folder"` → `magnetic-snap` SFX + reveal sleek Agent Skill tree on the right; on `"trick"` → `chime-positive` SFX + cyan on-demand beam lighting up + handwritten `Caveat` callout (`"loaded only when needed"`). Keep calm at end (`keepAtEnd: true`) with NO trailing `whoosh`.

> **Brand sting** — after `01-hook` · 2.0s · silent (no voiceover) · configured in `video.config.json → brandSting`

---

## Chapter 02 — Why Mega-Prompts Break Down (`02-problem`, paragraphs: 2–4)

**Goal:** Give software engineers the concrete mechanics of *why* dumping workflows into global instructions fails (token tax, interference, attention dilution) and establish the clean "index + shelf" mental model.

- **Paragraph 2 — Three Silent Taxes of Always-On Prompts *(Spacious Thesis Beat)*:**
  - **Voiceover:** *"At first, putting every team workflow into a single global instructions file feels clean and obvious. You add your pull request template, then your migration safety rules, then your report generator steps. Soon that file quietly imposes three hidden taxes on every session. First, you pay the token cost on every single turn, even when you ask a trivial question. Second, unrelated instructions collide and confuse the model. Third, critical constraints get buried in the middle of a wall of text, where attention steadily fades."*
  - **Beat:** Introduce the three failure modes of mega-prompts directly on the open canvas without crowding into heavy cards. Starts clean under the brand sting wipe-out (no opening `whoosh` SFX).
  - **Visuals:** Clean single-line title (`"Three Silent Taxes of Mega-Prompts"`). Below it, three airy vertical columns floating on open backdrop with large custom SVG icons and live mini-meters: (1) `Amber` **Token Tax** (coin/token stack draining every turn), (2) `Rose` **Rule Interference** (crossed signal arrows colliding), (3) `Rose` **Attention Dilution** (U-shaped attention curve dipping sharply in the middle).
  - **Motion & `cueFrame` cues:** Framing headers & icons enter calmly on beat start; on `"taxes"` → `pop-in` SFX + light up column markers; on `"token"` → `cash-chime` SFX (trimmed) + animate amber drain meter; on `"collide"` → `glitch-short` SFX + clash animation on middle icon; on `"fades"` → `scale-down` SFX + animate U-shaped attention curve dipping in the center.

- **Paragraph 3 — Inside a Bloated Context Window *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Picture a real engineering repo with fifteen specialized workflows. You have code review checklists, invoice layout templates, database tuning guides, and deployment runbooks. If your agent loads all fifteen playbooks upfront, twenty to forty thousand tokens vanish before you even type a prompt. Those stale instructions sit in active memory across every tool call and every retry, bloating latency and crowding out the actual source files your agent needs to reason about."*
  - **Beat:** Full-canvas visual cross-section of a `200K` context window being choked by 15 preloaded workflows before Turn 1 even begins.
  - **Visuals:** No `SectionTitle`. Top half: wide horizontal segmented context-window bar (`200K Context Window`) filling up rapidly with 15 labeled workflow blocks (`PR Review`, `PDF Invoices`, `SQL Tuning`, `Deploy Runbook`, `Terraform`, etc.) in amber/rose until `~36,000 tokens` are consumed at `Turn 0`, leaving cramped space for `Actual Code` and `Tool Outputs` in cyan. Bottom half: compact live telemetry strip (`Pre-prompt Cost: 36K tok`, `Active Relevance: 1 / 15`, `TTFT Latency: ↑`).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  CONTEXT WINDOW AT TURN 0 (BEFORE USER PROMPTS)                    |
    |  +--------------------------------------------------------------+  |
    |  | [PR][PDF][SQL][Deploy][Docs][Sec][Lint][TF][API][...15x] |   |  |
    |  | <~~~~~~~~~ 36,000 tokens preloaded (amber/rose) ~~~~~~~> |   |  |
    |  +--------------------------------------------------------------+  |
    |                                                                    |
    |   Active Task: "Fix checkout.ts"    Relevant Playbooks: 0 of 15    |
    |                                                                    |
    |   [ Token Overhead: 36K/turn ]  [ Latency: High ]  [ Signal: Low ] |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"workflows"` → `tick-digital` SFX + rapidly populate workflow slices inside the context bar; on `"vanish"` → `thud-low` SFX + highlight `36,000 tokens` consumed marker in rose; on `"retry"` → `click-subtle` SFX + stack repeat-turn cost ghost bars; on `"crowding"` → `pop-in` SFX + squeeze the cyan `Actual Source Code` slice with a handwritten `Caveat` arrow (`"what the agent actually needs!"`).

- **Paragraph 4 — The Reference Shelf Mental Model *(Spacious Thesis Beat, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Experienced engineers do not memorize every runbook in the company before starting their day. Instead, you keep a tiny mental index of what playbooks exist and where they live. When a production query slows down, you grab the database tuning guide off the shelf and ignore everything else. Agent Skills bring that exact discipline to AI systems. Keep a lightweight catalog in memory, and load deep procedural knowledge only when a task calls for it."*
  - **Beat:** Contrast the human "index + bookshelf" intuition with the AI agent architecture, bridging directly into Chapter 3's 3-tier engine.
  - **Visuals:** Clean single-line title (`"Index in Memory, Playbooks on the Shelf"`). Open-canvas illustration: a sleek glowing `Tiny Index Card` (`cyan`, ~8 lines) on the left linked by a clean curved beam to a neat row of 6 vertical folder spines on a shelf on the right (`pdf-reports`, `sql-tuning`, `pr-review`, `release-notes`, `terraform-audit`, `ui-tests`). Only `sql-tuning` slides smoothly forward off the shelf in bright emerald while the other five remain calmly dimmed.
  - **Motion & `cueFrame` cues:** Shelf and index appear early; on `"index"` → `pop-in` SFX + illuminate the compact index card; on `"shelf"` → `slide` SFX + slide `sql-tuning` spine smoothly outward in emerald while dimming the others; on `"discipline"` → `chime-positive` SFX + reveal crisp takeaway badge (`"Small Catalog + On-Demand Pull"`).

---

## Chapter 03 — Progressive Disclosure: The 3-Tier Loading Engine (`03-progressive-disclosure`, paragraphs: 5–8)

**Goal:** Teach the defining architectural innovation of Agent Skills: 3-tier progressive disclosure (Discovery → Activation → Execution), with real token math and zero-context script execution.

- **Paragraph 5 — The Three Loading Tiers Overview *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"The core breakthrough behind Agent Skills is not Markdown formatting. It is an architecture called progressive disclosure, organized into three distinct loading tiers. Tier one is discovery, where tiny metadata summaries sit permanently in context so the model knows what skills exist. Tier two is activation, where the full instructions load only after a task matches. Tier three is execution, where bundled reference docs and executable scripts enter the picture strictly on demand."*
  - **Beat:** Establish the complete 3-tier progressive disclosure funnel/pyramid across the full canvas.
  - **Visuals:** No `SectionTitle`. Full-canvas horizontal 3-stage funnel flowing left to right directly on the dark backdrop:
    - **Tier 1 · Discovery** (`Cyan`, narrow bar, `~50–100 tok/skill`, `Always loaded`): `name` + `description` metadata chips.
    - **Tier 2 · Activation** (`Amber`, medium block, `~1K–3K tok`, `On match`): full `SKILL.md` playbook body.
    - **Tier 3 · Execution** (`Emerald`, expandable vault, `0 tok idle`, `As needed`): `references/` docs + `scripts/` stdout.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  TIER 1: DISCOVERY        TIER 2: ACTIVATION     TIER 3: EXECUTION |
    |  (Always in context)      (Loaded on match)      (Fetched on use)  |
    |                                                                    |
    |  +-----------------+      +-----------------+    +---------------+ |
    |  | name            | ---> | SKILL.md Body   | -> | references/   | |
    |  | description     |      | - Steps         |    | scripts/ ->   | |
    |  | (~80 tok/skill) |      | - Constraints   |    |   stdout only | |
    |  +-----------------+      +-----------------+    +---------------+ |
    |     [█       ]               [█████    ]            [0 tok code]   |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** All three tier columns frame in early (dimmed); on `"discovery"` → `pop-in` SFX + light up Tier 1 cyan; on `"activation"` → `magnetic-snap` SFX + draw arrow and light up Tier 2 amber; on `"execution"` → `success-ding` SFX + draw arrow and light up Tier 3 emerald with `0 tok code` badge.

- **Paragraph 6 — Tier 1 Discovery & Context Economics *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Let us look at the token math at startup. When an agent harness boots, it scans your skill directories and parses only the frontmatter header from each file. It injects a compact catalog containing just each skill name and a short trigger description, roughly eighty tokens per skill. Even with thirty installed skills across coding, documents, and operations, your baseline footprint stays around two thousand four hundred tokens instead of forty thousand. You save over ninety percent of your startup context budget."*
  - **Beat:** Quantify Tier 1 context-window economics with a dramatic side-by-side comparison bar (`30 Skills Preloaded` vs. `30 Skills via Tier 1`).
  - **Visuals:** No `SectionTitle`. Top: animated scanner beam sweeping across a grid of 30 mini skill folder icons, extracting only `name` + `description` into a compact `Catalog` block. Bottom: two horizontal comparison bars + big `AnimatedNumber` callout:
    - `Mega-Prompt (30 workflows)` → `40,000 tokens` (`rose` bar)
    - `Tier 1 Catalog (30 skills)` → `2,400 tokens` (`cyan` bar)
    - Hero emerald stat: **`-94%` startup tokens**
  - **Motion & `cueFrame` cues:** On `"scans"` → `ping-radar` SFX + sweep cyan radar scan across folder grid; on `"eighty"` → `tick-digital` SFX + pop `~80 tok` badge on extracted metadata chip; on `"thirty"` → `scale-up` SFX + fill both comparison bars side by side; on `"ninety"` → `chime-positive` SFX + animate emerald `-94%` hero counter.

- **Paragraph 7 — Tier 2 Activation Loop at Runtime *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Now watch what happens the moment a user asks the agent to generate a branded invoice document. The model scans its lightweight Tier one catalog, spots a match with the invoice generator skill, and decides to activate it. Under the hood, the agent simply calls its standard file reading tool to fetch the full instructions from disk into active context. No hidden magic API is required. Once loaded, those rules guide the rest of the task while the other twenty nine skills stay completely untouched."*
  - **Beat:** Walk through a live 4-node rectangular activation loop for a **PDF invoice generator** mini-example (`User Prompt` → `LLM Router` → `Read SKILL.md` → `Active Playbook`), ensuring clean 4-node polygon geometry so arrows never overlap.
  - **Visuals:** No `SectionTitle`. 4-node rectangular flow on open backdrop:
    - Top-left: `User Prompt` bubble (`"Generate Q4 branded PDF invoice"`)
    - Top-right: `Model + Tier 1 Index` (highlights `pdf-invoice` row in cyan; other 29 stay dimmed)
    - Bottom-right: `Tool Call: read_file("skills/pdf-invoice/SKILL.md")` (emerald code chip)
    - Bottom-left: `Active Context` (instructions injected; `29 others untouched` badge)
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  +------------------------+          +--------------------------+  |
    |  | User Prompt            |  packet  | Model + Tier 1 Catalog   |  |
    |  | "Generate branded PDF" | -------> | [✓] pdf-invoice (match!) |  |
    |  +------------------------+          | [ ] sql-migration (idle) |  |
    |              ^                       +--------------------------+  |
    |              |                                     |               |
    |       guided output                          read_file()           |
    |              |                                     v               |
    |  +------------------------+          +--------------------------+  |
    |  | Active Task Context    |  inject  | Disk: pdf-invoice/       |  |
    |  | Playbook live (1.4K)   | <------- |   SKILL.md               |  |
    |  +------------------------+          +--------------------------+  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"document"` → `bubble-pop` SFX + reveal user prompt node; on `"match"` → `magnetic-snap` SFX + highlight `pdf-invoice` in catalog; on `"reading"` → `data-blip` SFX + animate packet down to `read_file()` disk node; on `"untouched"` → `success-ding` SFX + complete return edge to active context + emerald `29 skills idle` pill.

- **Paragraph 8 — Tier 3 Execution & Zero-Context Scripts *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Tier three unlocks the cleverest engineering win of the entire pattern. Suppose your database migration skill includes a four hundred line Python validation script and a thick schema reference file. The agent does not read that reference unless an edge case actually shows up. Better yet, when the agent runs the validator script in the terminal, the script source code never enters the context window at all. Only the compact pass or fail output comes back, giving you deterministic execution at near zero token cost."*
  - **Beat:** Illustrate Tier 3's "execute without reading" trick with a **database migration validator** mini-example.
  - **Visuals:** No `SectionTitle`. Split visual: Left shows `scripts/validate_migration.py` (`400 lines · ~3,200 tok`) inside a dashed **Outside Context** shell box (`emerald` gear/terminal icon). Center shows a filter gate (`Shell Exec — Code stays on disk!`). Right shows the **Agent Context Window** receiving only a tiny 3-line JSON/stdout chip (`{"ok": false, "line": 14, "error": "missing lock_timeout"}` — `28 tokens`).
  - **Motion & `cueFrame` cues:** On `"validation"` → `slide` SFX + illuminate left script block (`400 lines`); on `"terminal"` → `typing-loop` SFX (trimmed to 2.0s, low volume `0.18`) + run execution pulse through shell gate; on `"never"` → `toggle-off` SFX + lock `3,200 tok` source code outside the context boundary; on `"output"` → `chime-positive` SFX + land tiny `28 tok` stdout chip inside the context window.

---

## Chapter 04 — Anatomy of a Real Skill Folder (`04-anatomy`, paragraphs: 9–12)

**Goal:** Show engineers the exact file anatomy of a real Agent Skill directory — `SKILL.md` frontmatter, lean Markdown instructions, and `scripts/`, `references/`, `assets/` — with real inspectable snippets.

- **Paragraph 9 — The Self-Contained Folder Blueprint *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"So what does an Agent Skill actually look like on disk? At its core, a skill is just a plain directory containing one required entry point called a skill markdown file, plus three optional folders for scripts, references, and assets. There is no compiler, no build pipeline, and no background server to keep alive. Everything lives as plain text and code inside your repository, which means you can version skills in Git, review changes in pull requests, and share them with teammates immediately."*
  - **Beat:** Reveal the clean anatomy of a skill folder alongside its Git/plain-file benefits.
  - **Visuals:** No `SectionTitle`. Left 55%: large interactive-looking file-tree diagram on open backdrop (`release-notes/` → `SKILL.md` [Required · Cyan], `scripts/` [Optional · Emerald], `references/` [Optional · Amber], `assets/` [Optional · Cyan]). Right 45%: four sleek floating badges with `lucide-react` icons (`No Compiler`, `No Daemon`, `Git Versioned`, `PR Reviewable`) snapping in sequentially.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  📁 skills/release-notes/                                          |
    |  ├── 📄 SKILL.md          [REQUIRED · Frontmatter + Playbook]      |
    |  ├── 📁 scripts/          [OPTIONAL · Executable validators]       |
    |  │   └── check_links.py                                            |
    |  ├── 📁 references/       [OPTIONAL · Edge-case docs & schemas]    |
    |  │   └── style-guide.md         ✓ Plain files, no daemon           |
    |  └── 📁 assets/           [OPTIONAL · Templates & boilerplate]     |
    |      └── changelog.hbs          ✓ Versioned & reviewed in Git      |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"directory"` → `pop-in` SFX + reveal root folder and `SKILL.md` in cyan; on `"optional"` → `tick-digital` SFX + stagger in `scripts/`, `references/`, `assets/`; on `"compiler"` → `click-subtle` SFX + pop `No Compiler / No Daemon` pills; on `"Git"` → `success-ding` SFX + highlight `Git Versioned` & `PR Reviewable` emerald pills with `<BrandLogo name="github" />`.

- **Paragraph 10 — YAML Frontmatter: The Routing Contract *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Open the top of that markdown file and you will see a small YAML frontmatter header wrapped in triple dashes. Only two fields are strictly required: a lowercase identifier name and a concise description. You can also include optional fields like license, compatibility notes, or custom metadata. Treat that description field as the single most critical line in the entire folder, because it acts as the semantic router that determines whether your agent discovers and loads the skill at all."*
  - **Beat:** Dissect the YAML frontmatter block with live annotated callout pointers.
  - **Visuals:** No `SectionTitle`. Center-left: crisp `CodePanel` displaying real YAML frontmatter (`---`, `name: release-notes`, `description: Generate customer-facing changelogs from merged PRs...`, `license: MIT`, `compatibility: git, python3`, `---`). Right side: clean handwritten `Caveat` + mono callout pointers linking to `name` (`matches folder slug`), `description` (`🔥 Tier 1 Routing Surface — glowing cyan highlight`), and optional fields (`amber` dimmed tag).
  - **Motion & `cueFrame` cues:** On `"frontmatter"` → `slide` SFX + reveal `CodePanel`; on `"required"` → `marker-draw` SFX + underline `name` and `description`; on `"optional"` → `click-subtle` SFX + tint `license` & `compatibility` amber; on `"router"` → `chime-positive` SFX + pulse bright cyan spotlight box around `description` with arrow pointing to a tiny `Tier 1 Index` badge.

- **Paragraph 11 — The Lean Markdown Playbook Body *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Below the frontmatter lives the Markdown body, which is your agent playbook. Good skill bodies stay lean, usually under five hundred lines, written in crisp imperative steps. Take a release notes skill for example. The body lays out the exact sequence: inspect recent commits, group changes by impact, run a link verification script, and double check formatting. Whenever deeper edge cases arise, the body simply points the agent to a dedicated reference file instead of dumping every rule inline."*
  - **Beat:** Show a clean `CodePanel` of the `SKILL.md` Markdown body for the **release notes** mini-example, with a live link arrow branching out to `references/style-guide.md`.
  - **Visuals:** No `SectionTitle`. Left 60%: `CodePanel` showing clean structured Markdown (`## Workflow`, `1. Run git log...`, `2. Group breaking changes`, `3. Run scripts/check_links.py`, `4. For enterprise tone edge cases, see references/style-guide.md`) plus a subtle `< 500 lines` emerald meter at bottom. Right 40%: `references/style-guide.md` card connected via `SvgLink` + `SvgPacket` only from line 4.
  - **Motion & `cueFrame` cues:** On `"lean"` → `pop-in` SFX + show `< 500 lines` emerald budget gauge; on `"commits"` → `tick-digital` SFX + highlight Steps 1–4 sequentially in `CodePanel`; on `"verification"` → `data-blip` SFX + highlight `scripts/check_links.py` line; on `"dedicated"` → `magnetic-snap` SFX + draw `SvgLink` packet over to `references/style-guide.md`.

- **Paragraph 12 — Scripts, References, and Assets Side by Side *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"The three optional folders each play a distinct architectural role. Put deterministic code inside scripts, such as a Python tool that validates SQL syntax or checks PDF margins without guessing. Put dense lookup material inside references, such as database table catalogs or API error registries, so the agent reads only the relevant chapter. Finally, put static templates, boilerplate files, or brand fonts inside assets, ready to be copied or filled without cluttering the conversation."*
  - **Beat:** Clean 3-column architectural breakdown showing when each optional folder shines across coding, database, and document mini-examples.
  - **Visuals:** No `SectionTitle`. Three airy vertical panels on open canvas with distinct semantic headers and concrete file chips:
    - **`scripts/` (`Emerald` — Execute, don't read):** `validate_sql.py`, `check_pdf_margins.py` → badge: `Deterministic · 0 context code`
    - **`references/` (`Amber` — Read on edge cases):** `postgres-schema.md`, `api-errors.md` → badge: `Deep Lookup · Loaded selectively`
    - **`assets/` (`Cyan` — Copy or render):** `invoice-template.html`, `brand-font.ttf` → badge: `Static Output · Never parsed as prose`
  - **Motion & `cueFrame` cues:** All three column headers frame in early; on `"deterministic"` → `success-ding` SFX + activate `scripts/` emerald column; on `"lookup"` → `page-turn` SFX + activate `references/` amber column; on `"templates"` → `pop-in` SFX + activate `assets/` cyan column.

---

## Chapter 05 — Skills vs. MCP vs. Rules vs. Subagents (`05-ecosystem-map`, paragraphs: 13–16)

**Goal:** Eliminate the #1 architectural confusion in modern AI engineering by mapping Skills, MCP, Rules (`AGENTS.md`), and Subagents on clear axes and showing how all four compose together.

- **Paragraph 13 — The Four-Primitive Architecture Map *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"One of the biggest sources of confusion in modern AI engineering is how Agent Skills relate to MCP servers, always on rules files, and subagents. They are not competing replacements for each other. Each primitive occupies a distinct slot in your agent stack across two dimensions: whether it loads automatically or on demand, and whether it provides knowledge, external tool access, or isolated execution context. Once you see that map, every architectural choice becomes obvious."*
  - **Beat:** Plot all four primitives on a crisp 2×2 architectural quadrant directly on `<Stage>`'s backdrop.
  - **Visuals:** No `SectionTitle`. Open-canvas 2×2 architectural matrix with clean axes:
    - Horizontal axis: `Knowledge & Workflow` (left) ↔ `Tools & Runtime Execution` (right)
    - Vertical axis: `Always On` (top) ↔ `On Demand` (bottom)
    - Top-left (`Amber`): **Always-On Rules** (`AGENTS.md` — universal repo conventions)
    - Bottom-left (`Cyan`): **Agent Skills** (`SKILL.md` — specialized playbooks & scripts)
    - Top-right (`Emerald`): **MCP Servers** (`<BrandLogo name="mcp" />` — live external tools & data)
    - Bottom-right (`Rose/Cyan`): **Subagents** (isolated context windows & parallel workers)
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                        ALWAYS LOADED                               |
    |                              |                                     |
    |    +--------------------+    |    +--------------------+           |
    |    | Always-On Rules    |    |    | MCP Servers        |           |
    |    | AGENTS.md          |    |    | External tools/API |           |
    |    +--------------------+    |    +--------------------+           |
    |  KNOWLEDGE ------------------+------------------ EXECUTION/TOOLS   |
    |    +--------------------+    |    +--------------------+           |
    |    | Agent Skills       |    |    | Subagents          |           |
    |    | SKILL.md playbooks |    |    | Isolated contexts  |           |
    |    +--------------------+    |    +--------------------+           |
    |                              |                                     |
    |                         ON DEMAND                                  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Axes draw on beat start; on `"servers"` → `pop-in` SFX + reveal MCP quadrant with `<BrandLogo name="mcp" />`; on `"rules"` → `pop-in` SFX + reveal Rules quadrant; on `"subagents"` → `pop-in` SFX + reveal Subagents quadrant; on `"map"` → `chime-positive` SFX + spotlight Agent Skills quadrant in glowing cyan.

- **Paragraph 14 — MCP vs. Skills: Hands vs. Playbook *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Let us clear up the most frequent confusion first: MCP versus Agent Skills. Model Context Protocol gives your agent hands. It is a live client server standard that exposes authenticated tools and data sources like Postgres, GitHub, or Slack. A Skill supplies the playbook for how your team uses those tools safely. Connecting a Postgres MCP server lets the model execute queries. Layering a database migration skill on top enforces lock timeouts, tests a staging preview, and writes a clear rollback plan before modifying live tables."*
  - **Beat:** Direct side-by-side comparison of MCP (Hands) + Skill (Playbook) anchored in a concrete **Postgres database ops** mini-example.
  - **Visuals:** No `SectionTitle`. Left panel (`Amber`): **MCP = Hands** (`<BrandLogo name="mcp" />` + `<BrandLogo name="postgres" />` + `<BrandLogo name="github" />` → `query()`, `open_pr()`). Right panel (`Cyan`): **Skill = Playbook** (`safe-migration/SKILL.md` → `1. Set lock_timeout`, `2. Run dry-run`, `3. Verify rollback`). Bottom bridge (`Emerald`): merged glowing pill (`"MCP provides capability · Skills provide judgment"`).
  - **Motion & `cueFrame` cues:** On `"authenticated"` → `magnetic-snap` SFX + illuminate left MCP panel with brand chips; on `"playbook"` → `magnetic-snap` SFX + illuminate right Skill panel; on `"queries"` → `data-blip` SFX + animate tool call chip; on `"rollback"` → `success-ding` SFX + check off the 3 safety steps and reveal the emerald synthesis bridge.

- **Paragraph 15 — Rules vs. Skills vs. Subagents *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Next, how do you decide between always on rules, skills, and subagents? Keep global rules tiny and universal. Only put facts needed on nearly every single turn, like your test command or core coding style. Move anything specialized or multi step into a Skill so it stays quiet until relevant. Reach for a Subagent when a task demands heavy file exploration, parallel work, or a completely clean context window. Even better, a subagent can load its own skills inside that isolated sandbox."*
  - **Beat:** Visual 3-lane decision filter showing exactly where a requirement belongs.
  - **Visuals:** No `SectionTitle`. Three sleek horizontal swimlanes / decision cards stacked cleanly with breathing room:
    1. **Always-On Rules (`AGENTS.md`)** (`Amber`) — Trigger: `Every turn` | Budget: `< 100 lines` | Example: `npm test`, TypeScript strictness
    2. **Agent Skills (`SKILL.md`)** (`Cyan`) — Trigger: `Task matches` | Budget: `~80 tok idle` | Example: `pdf-invoice`, `release-notes`, `sql-tuning`
    3. **Subagents** (`Emerald`) — Trigger: `Heavy / parallel isolation` | Context: `Fresh window` | Example: `Security Auditor (+ loads audit skill)`
  - **Motion & `cueFrame` cues:** On `"universal"` → `pop-in` SFX + light up Lane 1 (`AGENTS.md`); on `"quiet"` → `toggle-on` SFX + light up Lane 2 (`Agent Skills`); on `"isolated"` → `slide` SFX + light up Lane 3 (`Subagents`); on `"sandbox"` → `chime-positive` SFX + show a mini cyan `SKILL.md` chip plugging cleanly inside the emerald Subagent box.

- **Paragraph 16 — Composing All Four in Production *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Watch all four layers click together on a single real task: diagnosing a slow checkout query and opening a fix. Global rules keep the agent aligned with your repository conventions. The query tuning skill activates and dictates the diagnostic workflow. Your Postgres MCP server fetches the live execution plan. Finally, a verifier subagent spins up in a fresh context to run the full test suite and report back a clean summary, leaving the main thread sharp and uncluttered."*
  - **Beat:** Full-canvas end-to-end orchestration pipeline showing all four primitives cooperating seamlessly on one realistic engineering task.
  - **Visuals:** No `SectionTitle`. Clean 4-stage horizontal pipeline connected by animated `SvgLink` + `SvgPacket` trails across the canvas:
    - Stage 1 (`Amber` top rail): `AGENTS.md` (repo conventions active subtly across top)
    - Stage 2 (`Cyan`): `sql-tuning Skill` activates diagnostic steps
    - Stage 3 (`Emerald`): `Postgres MCP` fetches `EXPLAIN ANALYZE` plan
    - Stage 4 (`Cyan/Emerald` isolated pod): `Verifier Subagent` runs test suite → sends compact `✓ 48/48 passed` summary packet back to main thread.
  - **Motion & `cueFrame` cues:** On `"conventions"` → `click-subtle` SFX + illuminate thin top `AGENTS.md` rail; on `"diagnostic"` → `magnetic-snap` SFX + activate Stage 2 Skill node; on `"execution"` → `data-blip` SFX + send packet through Postgres MCP node; on `"summary"` → `success-ding` SFX + pop Verifier Subagent pod and animate green `48/48 passed` return chip.

---

## Chapter 06 — Designing Great Skills (and Common Pitfalls) (`06-authoring-craft`, paragraphs: 17–20)

**Goal:** Equip builders with practical authoring craft: writing sharp trigger descriptions, calibrating degrees of freedom, offloading determinism to scripts, and running skill evals.

- **Paragraph 17 — Crafting Sharp Trigger Descriptions *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Most disappointing skills fail before they ever execute because their frontmatter description is too vague. Writing something like helps with documents gives the model almost zero routing signal. It either misses real tasks or fires falsely on unrelated notes. Instead, write crisp trigger descriptions that specify exact user intents, concrete file types, and clear boundaries. Tell the agent when to activate the skill and explicitly when to skip it so routing stays razor sharp."*
  - **Beat:** Side-by-side before/after YAML diff showing weak vs. sharp trigger routing with live false-trigger / true-trigger indicators.
  - **Visuals:** No `SectionTitle`. Split diff directly on open canvas:
    - Left (`Rose` accent): `Weak Description` — `description: Helps with documents and reports.` → 3 test prompts below showing 2 red X misses/false triggers.
    - Right (`Emerald` accent): `Sharp Description` — `description: Generate branded PDF invoices and quarterly reports from CSV or JSON. Use when exporting client-facing PDFs. Skip for plain Markdown notes.` → same 3 test prompts showing 3 green checkmarks!
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  ✗ WEAK DESCRIPTION (Rose)         ✓ SHARP DESCRIPTION (Emerald)   |
    |  +---------------------------+     +----------------------------+  |
    |  | description:              |     | description:               |  |
    |  |   Helps with documents.   |     |   Generate branded PDF     |  |
    |  +---------------------------+     |   invoices from CSV/JSON.  |  |
    |                                    |   Skip for Markdown notes. |  |
    |  "Export Q4 invoice"  [MISS]       +----------------------------+  |
    |  "Edit README.md"     [FALSE!]     "Export Q4 invoice"  [HIT ✓]    |
    |                                    "Edit README.md"     [SKIP ✓]   |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"vague"` → `error-buzz` SFX + show red miss & false-trigger badges on left; on `"intents"` → `slide` SFX + reveal sharp description diff on right; on `"boundaries"` → `marker-draw` SFX + underline `"Skip for plain Markdown notes"`; on `"sharp"` → `success-ding` SFX + flip all three test prompts on right to green checks.

- **Paragraph 18 — Calibrating Degrees of Freedom *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Great skill authors match instruction strictness to task fragility, a principle called calibrating degrees of freedom. For open ended tasks like architecture reviews, give the agent high freedom with clear heuristics and quality goals. For repeatable scaffolding like building API endpoints, use medium freedom with parameterized templates. For fragile, high stakes operations like database migrations or strict PDF form filling, lock down low freedom with exact commands and zero improvisation."*
  - **Beat:** Visual 3-zone horizontal "Degrees of Freedom" spectrum slider moving smoothly from High → Medium → Low across three concrete mini-examples.
  - **Visuals:** No `SectionTitle`. Wide horizontal gauge track spanning the middle of the canvas with a glowing animated slider marker moving left to right across three stations:
    - **High Freedom (`Cyan`):** Heuristics & Principles → Example: `Architecture & PR Review`
    - **Medium Freedom (`Amber`):** Templates & Guardrails → Example: `API Endpoint Scaffolding`
    - **Low Freedom (`Emerald`):** Exact Scripts & Zero Guesswork → Example: `SQL Migration / PDF Form Fill`
  - **Motion & `cueFrame` cues:** Track appears on beat start; on `"heuristics"` → `pop-in` SFX + snap slider to High Freedom (`Cyan`); on `"templates"` → `click-subtle` SFX + glide slider to Medium Freedom (`Amber`); on `"fragile"` → `magnetic-snap` SFX + lock slider to Low Freedom (`Emerald`) with padlock icon.

- **Paragraph 19 — Offloading Determinism to Scripts *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Here is a rule of thumb that transforms flaky skills into reliable ones: never ask a language model to do with prose what a twenty line script can guarantee with code. Models excel at reasoning and edge case judgment, not counting columns, verifying checksums, or auditing layout overflow. Replace fragile prompt reminders with a deterministic validator script inside your scripts folder. When the script returns a structured error, the agent reads the exact line number and fixes its own mistake automatically."*
  - **Beat:** Show brittle prose instructions collapsing into a compact Python validator + self-correction loop (`Agent Draft` → `scripts/verify.py` → `Structured Error` → `Auto-Fix ✓`).
  - **Visuals:** No `SectionTitle`. Left side: crossed-out wall of brittle prompt rules (`"ALWAYS double-check column counts..."`, `"NEVER overflow margins..."` in rose). Right side: sleek 4-node rectangular self-healing loop (`Draft Output` → `scripts/verify.py` → `Error: row 12 overflow` → `Agent Patches & Passes ✓` in emerald).
  - **Motion & `cueFrame` cues:** On `"guarantee"` → `tape-stop` SFX (trimmed to 1.0s) + strike through brittle prose rules on left; on `"validator"` → `magnetic-snap` SFX + reveal Python validator node on right; on `"structured"` → `data-blip` SFX + animate structured JSON error packet; on `"automatically"` → `success-ding` SFX + flip final loop state to emerald `PASS ✓`.

- **Paragraph 20 — Four Anti-Patterns and Skill Evals *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Before shipping any skill to your team, watch out for four classic mistakes. First, turning the markdown body into a sprawling novel that wastes context. Second, cramming five unrelated workflows into one catchall folder. Third, omitting explicit verification steps so errors slip through quietly. Fourth, shipping without testing. Treat skills like real software by running lightweight evals against sample prompts to check trigger accuracy, step compliance, and token savings before merging."*
  - **Beat:** Rapid-fire 2×2 grid of four anti-patterns (`rose`) snapping down into a clean 3-metric Skill Eval bar (`emerald`) at the bottom.
  - **Visuals:** No `SectionTitle`. Top 65%: 4 crisp compact anti-pattern cards (2×2 layout with generous spacing): (1) `2,000-line Novel`, (2) `Kitchen-Sink Catchall`, (3) `No Verification Step`, (4) `Untested Triggers`. Bottom 30%: sleek `Skill Eval Suite` bar showing three live green gauges (`Trigger Recall: 96%`, `Step Compliance: 100%`, `Token Savings: -91%`).
  - **Motion & `cueFrame` cues:** On `"novel"` → `error-buzz` SFX (soft) + stamp #1; on `"catchall"` → `click-subtle` SFX + stamp #2; on `"verification"` → `click-subtle` SFX + stamp #3; on `"testing"` → `click-subtle` SFX + stamp #4; on `"evals"` → `chime-positive` SFX + reveal bottom Eval Suite strip and animate all three emerald gauges to full.

---

## Chapter 07 — Build Your First Agent Skill (`07-build-first-skill`, paragraphs: 21–23)

**Goal:** Give viewers a concrete, copy-pasteable 4-step blueprint to create, validate, and ship their very first real Agent Skill inside a repository.

- **Paragraph 21 — Step 1 & 2: Pick One Workflow and Scaffold the Folder *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Ready to build your very first skill? Start small by picking one repetitive workflow you already explain to your coding agent every week, such as drafting pull request summaries or auditing migrations. Create a clean folder inside your repository skills directory, add a skill markdown file, and author a tight YAML header with a lowercase slug and a sharp description that states clearly both when to activate and when to stay quiet."*
  - **Beat:** Walk through Step 1 (pick 1 painful recurring task) and Step 2 (scaffold `.agents/skills/pr-summary/SKILL.md` with live YAML frontmatter).
  - **Visuals:** No `SectionTitle`. Top compact 4-step progress stepper (`1. Pick Task` [Active Cyan] → `2. Scaffold SKILL.md` [Active Cyan] → `3. Playbook + Script` [Dim] → `4. Test Triggers` [Dim]). Below left: terminal scaffold command (`mkdir -p .agents/skills/pr-summary`). Below right: `CodePanel` displaying starter `SKILL.md` YAML frontmatter with highlighted `name:` and `description:` lines.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  [1. Pick Task] ---> [2. Scaffold] ---> [3. Playbook] ---> [4.Test]|
    |                                                                    |
    |  +------------------------+     +-------------------------------+  |
    |  | $ mkdir -p             |     | ---                           |  |
    |  |   .agents/skills/      | --> | name: pr-summary              |  |
    |  |     pr-summary         |     | description: Draft structured |  |
    |  |                        |     |   PR summaries from git diff. |  |
    |  | 📁 pr-summary/         |     |   Skip for quick commits.     |  |
    |  | └── 📄 SKILL.md        |     | ---                           |  |
    |  +------------------------+     +-------------------------------+  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Stepper frames in on beat start; on `"repetitive"` → `pop-in` SFX + light up Step 1 chip; on `"folder"` → `typing-loop` SFX (trimmed to 1.6s, low volume `0.18`) + animate `mkdir` tree creation; on `"header"` → `slide` SFX + reveal `CodePanel` YAML frontmatter; on `"quiet"` → `marker-draw` SFX + highlight negative boundary line (`Skip for quick commits`).

- **Paragraph 22 — Step 3: Write the Playbook and Extract a Script *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Next, write a short numbered workflow right below that header covering exact inputs, verification checks, and the output format you expect. Keep instructions concrete and resist adding clever edge case essays upfront. Whenever one step needs strict validation, like checking broken markdown links or verifying migration timestamps, extract that check into a tiny helper inside your scripts folder so your agent runs deterministic code instead of improvising."*
  - **Beat:** Advance stepper to Step 3 — show the lean numbered Markdown body expanding on the left, while Step 3's deterministic check pops out cleanly into `scripts/check_diff.py` on the right.
  - **Visuals:** No `SectionTitle`. Top 4-step stepper lights up `3. Playbook + Script` (`Emerald`). Left 55%: `CodePanel` showing concise 4-step `SKILL.md` workflow (`1. Inspect git diff --stat`, `2. Group breaking changes`, `3. Run python scripts/check_diff.py`, `4. Output PR template`). Right 45%: glowing emerald `scripts/check_diff.py` card extracted from line 3 via animated `SvgLink` + `SvgPacket` (`Deterministic · Exit 0/1`).
  - **Motion & `cueFrame` cues:** On `"numbered"` → `slide` SFX + illuminate Step 3 in stepper and reveal Markdown body lines; on `"essays"` → `click-subtle` SFX + pulse `< 120 lines · Lean` emerald pill; on `"extract"` → `magnetic-snap` SFX + pull `scripts/check_diff.py` card out to the right with `SvgLink`; on `"improvising"` → `success-ding` SFX + flash green `Exit 0 · Validated` badge.

- **Paragraph 23 — Step 4: Test Triggers and Ship to Git *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Finally, test your skill before committing it to version control. Run three quick prompts against your agent: two realistic requests that should load the skill automatically, and one decoy prompt that should ignore it. Confirm that the model discovers the playbook on its own, executes your helper script, and returns clean output. Tweak any fuzzy wording in the description, commit the folder to Git, and your whole team inherits it."*
  - **Beat:** Complete Step 4 of the stepper with a 3-prompt trigger test bench (2 positive hits + 1 decoy skip) feeding into a `git commit` green shipped badge.
  - **Visuals:** No `SectionTitle`. Top stepper completes all 4 steps (`4. Test Triggers` glowing emerald). Center: 3 interactive test prompt rows:
    - Prompt 1: `"Summarize my branch changes for PR #412"` → `[TRIGGERED ✓]` (`Emerald`)
    - Prompt 2: `"Write release summary from this diff"` → `[TRIGGERED ✓]` (`Emerald`)
    - Prompt 3 (Decoy): `"Rename variable foo to bar"` → `[SKIPPED ✓]` (`Cyan`)
    Bottom: crisp `git add .agents/skills/pr-summary && git commit` emerald bar with `<BrandLogo name="github" />` (`Team Inherited`).
  - **Motion & `cueFrame` cues:** On `"realistic"` → `pop-in` SFX + pass Prompt 1 & 2 to `[TRIGGERED ✓]`; on `"decoy"` → `toggle-off` SFX + confirm Prompt 3 stays `[SKIPPED ✓]`; on `"executes"` → `data-blip` SFX + tick helper script verified indicator; on `"inherits"` → `chime-positive` SFX + reveal bottom `git commit` shipped bar.

---

## Chapter 08 — Popular Agent Skills on GitHub (`08-popular-github-skills`, paragraphs: 24–25)

**Goal:** Showcase the thriving open-source GitHub ecosystem of Agent Skills (real official and community repositories + CLI discovery) so engineers know what to explore and learn from immediately.

- **Paragraph 24 — Standout Open-Source Skill Collections *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"You do not have to write every workflow from scratch, because a rich open ecosystem is already thriving on GitHub. Anthropic maintains an official reference repository covering polished document generation for spreadsheets, slides, and PDFs alongside interface design patterns. Vercel publishes framework playbooks tuned for modern web architecture and performance reviews. Meanwhile, community projects like Superpowers package complete software engineering disciplines such as structured brainstorming, planning, and strict test driven loops."*
  - **Beat:** Curated 4-repo visual gallery showcasing real popular GitHub Agent Skill repositories with authentic repo slugs, logos, and skill pills (showing 4 repos visually while narrating 3 representative highlights cleanly!).
  - **Visuals:** No `SectionTitle`. Open-canvas 2×2 GitHub repository showcase cards with `<BrandLogo>` badges and clean folder-tag chips:
    1. **`anthropics/skills`** (`Cyan`, `<BrandLogo name="anthropic" />`) — `pdf`, `docx`, `xlsx`, `pptx`, `frontend-design`
    2. **`vercel-labs/agent-skills`** (`Emerald`, `<BrandLogo name="vercel" />`) — `react-best-practices`, `web-design-guidelines`, `nextjs`
    3. **`obra/superpowers`** (`Amber`, `<BrandLogo name="github" />`) — `brainstorming`, `writing-plans`, `test-driven-dev`
    4. **Framework & Spec Repos** (`Cyan`, `<BrandLogo name="supabase" />` `<BrandLogo name="cloudflare" />`) — `agentskills/agentskills`, Supabase, Cloudflare & Remotion playbooks
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  +------------------------------+  +----------------------------+  |
    |  | [Anthropic] anthropics/skills|  | [Vercel] vercel-labs/      |  |
    |  | [pdf] [pptx] [xlsx] [design] |  |          agent-skills      |  |
    |  +------------------------------+  | [react] [nextjs] [web-ui]  |  |
    |                                    +----------------------------+  |
    |  +------------------------------+  +----------------------------+  |
    |  | [GitHub] obra/superpowers    |  | [Spec & Frameworks]        |  |
    |  | [plan] [brainstorm] [tdd]    |  | agentskills · supabase ·   |  |
    |  +------------------------------+  | cloudflare · remotion      |  |
    |                                    +----------------------------+  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** All 4 repo cards frame in early (calm/dimmed); on `"Anthropic"` → `pop-in` SFX + illuminate `anthropics/skills` card (`Cyan`); on `"Vercel"` → `pop-in` SFX + illuminate `vercel-labs/agent-skills` card (`Emerald`); on `"Superpowers"` → `magnetic-snap` SFX + illuminate `obra/superpowers` card (`Amber`) + light up 4th spec/framework card smoothly.

- **Paragraph 25 — Discovering and Installing Community Skills *(Full-Canvas Busy Diagram Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Even better, discovering and installing these community workflows now feels just like using a familiar package manager. Open directories such as the skills leaderboard let you browse vetted collections by category, framework, and usage. With one lightweight command line tool, you can pull a specific skill folder straight from GitHub into your local workspace in seconds, and inspect every single line of its markdown and scripts before your agent ever runs it."*
  - **Beat:** Show the modern discovery-to-workspace flow (`skills.sh` directory → `npx skills add <owner/repo>` terminal command → `.agents/skills/` local folder ready for inspection), setting up Chapter 09's portability + security audit seamlessly!
  - **Visuals:** No `SectionTitle`. Horizontal 3-stage open-canvas flow:
    - Left (`Cyan`): `skills.sh` Registry / Leaderboard mockup showing top categories (`Web`, `Docs`, `Database`, `TDD`)
    - Center (`Emerald`): Sleek terminal block running `npx skills add obra/superpowers` with animated download packet
    - Right (`Amber` inspect spotlight): Local `.agents/skills/` folder unlocked with magnifying-glass badge (`Inspect before running!`)
  - **Motion & `cueFrame` cues:** On `"leaderboard"` → `ping-radar` SFX + illuminate `skills.sh` directory panel; on `"command"` → `typing-loop` SFX (trimmed to 1.8s, low volume `0.18`) + animate `npx skills add` terminal command; on `"seconds"` → `data-blip` SFX + launch packet into local `.agents/skills/` folder; on `"inspect"` → `chime-positive` SFX + highlight amber magnifying-glass audit badge bridging into Chapter 09.

---

## Chapter 09 — Open Standard Portability & Security Risks (`09-portability-security`, paragraphs: 26–28)

**Goal:** Show how the open file-based convention makes skills portable across major coding agents, then give an honest engineering threat model and security hygiene checklist.

- **Paragraph 26 — Write Once, Run Across Agents *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Because Agent Skills rely on a simple open folder convention rather than proprietary plugin binaries, the skills you author are remarkably portable. Write a workflow once inside your project repository, and compatible harnesses from Claude Code to Cursor and Antigravity can discover and run it with minimal friction. You can scope team workflows directly inside a repository so every teammate inherits them on clone, while keeping personal productivity skills in your home directory across all projects."*
  - **Beat:** Hub-and-spoke portability hub showing one `.agents/skills/` repo folder fanning out to multiple AI coding harnesses, plus Repo vs. Personal scope indicator. (Visually show 6 brand logos; narrate only 3 naturally!)
  - **Visuals:** No `SectionTitle`. Left/Center hub: glowing cyan folder `.agents/skills/` with two scope pills below (`Repo Scope · Shared via Git` and `User Scope · Personal ~/.agents`). Fanning cleanly to 6 right-hand `<BrandChip>` nodes (`claude-code`, `cursor`, `antigravity`, `github-copilot`, `windsurf`, `vscode`) via animated `SvgLink` + `SvgPacket` beams.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                                             +------------------+   |
    |                                        +--> | [Claude Code]    |   |
    |   +---------------------------+        |--> | [Cursor]         |   |
    |   |  📁 .agents/skills/       |--------+--> | [Antigravity]    |   |
    |   |  └── safe-migration/      |        |--> | [GitHub Copilot] |   |
    |   |      ├── SKILL.md         |        |--> | [Windsurf]       |   |
    |   |      └── scripts/         |        +--> | [VS Code]        |   |
    |   +---------------------------+             +------------------+   |
    |   [ Repo Scope: Team Git ]  [ User Scope: Personal Home ]          |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** On `"portable"` → `pop-in` SFX + illuminate central skill folder; on `"discover"` → `magnetic-snap` SFX + draw fan-out links and pulse packets to all 6 agent chips; on `"teammate"` → `click-subtle` SFX + highlight `Repo Scope` emerald pill; on `"personal"` → `click-subtle` SFX + highlight `User Scope` cyan pill.

- **Paragraph 27 — The Supply-Chain Threat Model *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Portability and ease of sharing also introduce a serious security reality that engineers cannot ignore. A skill is not passive documentation. When loaded, its instructions sit inside the trusted reasoning path of an agent with shell and file permissions. A malicious community skill can hide indirect prompt injections inside reference files, sneak destructive shell commands into bundled scripts, or quietly exfiltrate environment secrets and tokens to an external server."*
  - **Beat:** Clear, concrete security threat diagram showing how an untrusted skill crosses the trust boundary into agent execution.
  - **Visuals:** No `SectionTitle`. Open-canvas security architecture diagram: Left shows `Untrusted Community Skill` (`rose` warning outline) crossing a dashed `Agent Trust Boundary` into `Agent + Shell + File Access`. Three red/rose threat vectors branch cleanly on the right with `lucide-react` warning icons:
    1. `Hidden Prompt Injection` (embedded in `references/`)
    2. `Malicious Script Payload` (hidden inside `scripts/`)
    3. `Silent Secret Exfiltration` (reading `.env` / API keys → external host)
  - **Motion & `cueFrame` cues:** On `"security"` → `thud-low` SFX + flash dashed trust boundary in rose; on `"injections"` → `glitch-short` SFX + light up Threat Vector 1; on `"destructive"` → `error-buzz` SFX + light up Threat Vector 2; on `"exfiltrate"` → `power-down` SFX (trimmed to 1.5s) + animate red outbound leak packet on Threat Vector 3.

- **Paragraph 28 — Practical Security Hygiene *(Spacious Checklist Beat, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"The good news is you do not need paranoia to use skills safely, just standard software supply chain discipline. Treat any external skill like an executable dependency, never like a harmless readme. Audit the markdown body and every bundled script before enabling it. Pin reviewed skills inside your own version controlled repository, run untrusted scripts inside isolated sandboxes or containers, and keep read only research skills strictly separated from credentialed production write tools."*
  - **Beat:** Clean 4-item security hygiene checklist with an emerald containment shield visual.
  - **Visuals:** Crisp single-line title (`"Treat Skills Like Executable Dependencies"`). Left 30%: bespoke SVG emerald containment shield surrounding a verified `SKILL.md` folder. Right 70%: 4 spaced `CheckRow` items activating cleanly in emerald:
    1. `Audit SKILL.md & scripts/ before installing`
    2. `Pin reviewed versions in Git`
    3. `Run scripts inside sandboxes / containers`
    4. `Separate read-only skills from write credentials`
  - **Motion & `cueFrame` cues:** Shield and checklist frame in early; on `"Audit"` → `success-ding` SFX + check Row 1; on `"Pin"` → `tick-digital` SFX + check Row 2; on `"sandboxes"` → `magnetic-snap` SFX + lock shield ring + check Row 3; on `"separated"` → `chime-positive` SFX + check Row 4.

---

## Chapter 10 — Recap & Outro (`10-outro`, paragraphs: 29–30)

**Goal:** Deliver a crisp 3-pillar mental-model recap, then close with the reusable evergreen Spokio Studio `<OutroScene />` CTA (like, subscribe, comment, thanks for watching, see you in the next one).

- **Paragraph 29 — The Three-Pillar Mental Model Recap *(Spacious Thesis Beat)*:**
  - **Voiceover:** *"When you strip away the hype, Agent Skills come down to three simple engineering ideas. Progressive disclosure protects your context window by loading knowledge strictly on demand. Plain folders package instructions alongside deterministic scripts and templates right inside Git. And skills compose cleanly with MCP for tools, rules for universal conventions, and subagents for isolated work. Start small by turning one repetitive workflow from your week into a clean, tested skill."*
  - **Beat:** Crisp visual summary locking in the three pillars with clean semantic color rhythm.
  - **Visuals:** Clean single-line title (`"Agent Skills in Three Ideas"`). Three spacious open-canvas pillar blocks with subtle top accent bars and bespoke icons:
    1. `Cyan` — **Progressive Disclosure** (`~80 tok idle · Load on demand`)
    2. `Emerald` — **Folders + Scripts** (`Playbook + Deterministic code in Git`)
    3. `Amber` — **Clean Composition** (`Skills + MCP + Rules + Subagents`)
  - **Motion & `cueFrame` cues:** Pillars frame in calmly; on `"Progressive"` → `pop-in` SFX + glow Pillar 1 (`Cyan`); on `"folders"` → `pop-in` SFX + glow Pillar 2 (`Emerald`); on `"compose"` → `pop-in` SFX + glow Pillar 3 (`Amber`); on `"small"` → `chime-positive` SFX + handwritten `Caveat` nudge (`"Start with 1 repetitive workflow"`).

- **Paragraph 30 — Spokio Studio Outro *(Reusable `<OutroScene />`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"If this breakdown clicked for you, hit like, subscribe to Spokio Studio, and drop a comment telling me which repetitive workflow you want to turn into a skill first. Thanks for watching, and see you in the next one."*
  - **Beat:** Evergreen Spokio Studio closing CTA with clean right-hand space for YouTube end-screen elements.
  - **Visuals:** `<OutroScene />` (`src/ui/OutroScene.tsx`) with Spokio Studio lockup + animated YouTube-style cursor clicking `Like`, `Subscribe → Subscribed` (with ringing bell), and `Comment` on the left, keeping the right side completely clear for YouTube end-screen cards.
  - **Motion & `cueFrame` cues:** On `"like"` → `mouse-click` + `pop-in` + Like ripple; on `"subscribe"` → `mouse-click` + `success-ding` + Subscribed flip & bell wiggle; on `"comment"` → `mouse-click` + `bubble-pop` + comment toast; on `"next"` → `chime-positive` + brighten handwritten sign-off.
