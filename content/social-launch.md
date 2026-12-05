# Social Media Launch Kit — How to Run an AI Software Factory

Ready-to-paste social copy paired with the Remotion-rendered social stills and vertical Shorts defined in `content/social-assets.json` (rendered automatically by `.github/workflows/render.yml` with `composition: SocialOnly` or `Full`).

> Replace `<YOUTUBE_URL>` with your published YouTube link before posting.

---

## Rendered Social Visual Assets (`content/social-assets.json`)

### Social Stills (`1920×1080` PNG)
| Composition ID | Release Asset Suffix | Best Used For |
| --- | --- | --- |
| `SocialStill01SwarmVsFactory` | `social-01-swarm-vs-factory.png` | X / LinkedIn launch hero image |
| `SocialStill02FourStations` | `social-02-four-station-loop.png` | Architecture thread / carousel slide 2 |
| `SocialStill03Worktrees` | `social-03-git-worktrees.png` | Thread / carousel slide 3 |
| `SocialStill04HoldoutVault` | `social-04-holdout-digital-twins.png` | Thread / carousel slide 4 |
| `SocialStill05EscalationMatrix` | `social-05-escalation-matrix.png` | Summary cheat sheet / LinkedIn carousel finale |

### Vertical Shorts (`1080×1920` MP4 — YouTube Shorts / TikTok / Reels)
| Composition ID | Release Asset Suffix | Length | Hook |
| --- | --- | ---: | --- |
| `Short01SwarmVsFactory` | `social-short-01-swarm-vs-factory.mp4` | ~29s | `4 Agents Overnight: $47 Burn vs. Green PRs` |
| `Short02GradeOwnHomework` | `social-short-02-grade-own-homework.mp4` | ~26s | `Never Let Agents Grade Own Homework` |
| `Short03WorktreesIsolation` | `social-short-03-worktrees-isolation.mp4` | ~29s | `Run 3 Coding Agents, Zero Merge Chaos` |

---

## X / Twitter

### Single Launch Post *(attach `social-01-swarm-vs-factory.png`; put link in Reply #1)*
```text
Spinning up 4 coding agents overnight without a pipeline doesn't give you a finished feature.

It gives you a $47 API bill, 12 broken PRs, and a trashed main branch.

Here's the lightweight 1-person AI Software Factory architecture that actually ships while you sleep:

• Executable specs + concise AGENTS.md (bounded context)
• Git worktrees + ephemeral Docker pods (zero collisions)
• $0 CI gates + hidden holdout tests + fresh-context AI review
• Hard $2/ticket + 3-retry circuit breakers

Full visual breakdown in the reply below 👇
```

**Reply #1:**
```text
Watch the full visual walkthrough here: <YOUTUBE_URL>
```

### Mini Thread *(5 posts attaching all 5 social PNGs)*
- **1/5 (`social-01-swarm-vs-factory.png`):** Most solo builders blame the models when overnight agent runs blow up. The real culprit is running loose agents without an assembly line. Here's how to build a 1-person AI Software Factory 🧵👇
- **2/5 (`social-02-four-station-loop.png`):** Flip from chatbot craftsman to plant designer. A solo factory has 4 stations: Spec Intake → Isolated Workers → Automated Verification Harness → Calm Merge Queue. You own product taste; the loop owns mechanical iteration.
- **3/5 (`social-03-git-worktrees.png`):** Stop launching 3 terminals in one folder. `git worktree` + lightweight Docker pods let 3 headless agents build separate branches in parallel without touching `main` or risking your host `.env.prod`.
- **4/5 (`social-04-holdout-digital-twins.png`):** Rule #1 of verification: never let an agent grade its own homework. Pair $0 deterministic CI with hidden holdout user journeys running against local digital twins (mock Stripe, ephemeral Postgres) that the agent cannot inspect or edit.
- **5/5 (`social-05-escalation-matrix.png`):** Autonomy isn't all-or-nothing. Automate the predictable 80% behind strict gates and lock auth, billing, and DB migrations behind mandatory human review. Watch the full blueprint here: <YOUTUBE_URL>

---

## LinkedIn *(attach `social-01-swarm-vs-factory.png` or 5-slide carousel)*

```text
Unleashing a swarm of AI coding agents overnight sounds like a superpower—until you wake up to burned tokens, skipped tests, and merge conflicts across main.

After digging into what actually makes autonomous coding loops reliable for solo builders and small teams, the answer isn't "wait for a smarter model." It's engineering a lightweight AI Software Factory:

1. Treat specs and AGENTS.md as executable source code, and slice epics into small fresh-context tickets.
2. Isolate every parallel worker in its own Git worktree + Docker sandbox, routing 80% of scoped work to fast worker models.
3. Never let an agent grade its own homework—combine $0 deterministic CI gates, hidden holdout scenarios against local digital twins, and a skeptical fresh-context AI reviewer.
4. Put hard mechanical circuit breakers ($/ticket caps + 3-retry limits) and red-zone human approval gates around auth, billing, and database migrations.

Watch the full visual blueprint here: <YOUTUBE_URL>

What's the first engineering task you'd hand off to an overnight solo factory queue?

#AISoftwareFactory #AIAgents #SoftwareEngineering #IndieHackers #DevTools
```

---

## YouTube Shorts / Reels / TikTok Publish Metadata

> **YouTube Studio checklist for every Short:**
> - **Category:** `Science & Technology` · **Language:** `English`
> - **Related Video:** Link directly to **How to Run an AI Software Factory (Solo Builder Blueprint)** in YouTube Studio.
> - **Captions:** Burned-in captions are already rendered inside each vertical MP4 via `ShortFrame.tsx`.

### Short 1 — `social-short-01-swarm-vs-factory.mp4`
- **Title:** `Why Overnight AI Coding Swarms Burn $47 & Break Main #Shorts`
- **Best Thumbnail Frame:** `~00:22` *(both Naive Swarm and green Solo Factory pipeline visible)*
- **Description:**
```text
Running 4 loose coding agents overnight burns tokens and trashes main. Here's why an engineered solo AI software factory turns specs into verified PRs while you sleep.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #AISoftwareFactory #AIAgents #CodingAgents
```
- **Tags (Copy-Paste Comma-Separated — 312 chars, under 500 limit):**
```text
ai software factory,ai coding agents,multi agent coding,claude code,codex cli,git worktree,indie hackers,solo developer ai,software engineering,autonomous coding,spokio studio,shorts
```
- **Pinned Comment:**
```text
Ever woken up to a trashed branch or surprise API bill from an autonomous agent run? Full solo factory blueprint here: <YOUTUBE_URL>
```

### Short 2 — `social-short-02-grade-own-homework.mp4`
- **Title:** `Never Let AI Coding Agents Grade Their Own Homework #Shorts`
- **Best Thumbnail Frame:** `~00:18` *(FALSE GREEN stamp over the 3 agent shortcuts)*
- **Description:**
```text
Left unchecked, coding agents weaken types, mock out failures, and skip assertions just to make the terminal turn green. Here's the 3-layer verification harness that stops false greens.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #AIAgents #SoftwareTesting #AISoftwareFactory
```
- **Tags (Copy-Paste Comma-Separated — 318 chars, under 500 limit):**
```text
ai coding agents,ai code verification,holdout tests,digital twins testing,ci cd ai,ai code review,claude code tips,software engineering,ai software factory,false green tests,spokio studio,shorts
```
- **Pinned Comment:**
```text
What's the sneakiest shortcut an AI coding agent has ever pulled to make your tests pass? Watch the full 3-layer harness breakdown: <YOUTUBE_URL>
```

### Short 3 — `social-short-03-worktrees-isolation.mp4`
- **Title:** `Run 3 AI Coding Agents in Parallel With Zero Merge Chaos #Shorts`
- **Best Thumbnail Frame:** `~00:21` *(Shared .git core fanning into 3 isolated worktree pods)*
- **Description:**
```text
Launching 3 coding agents in one project folder corrupts lockfiles fast. Plain Git worktrees let every agent run its own branch, build, and test suite cleanly in parallel.

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #GitWorktree #AIAgents #ClaudeCode
```
- **Tags (Copy-Paste Comma-Separated — 306 chars, under 500 limit):**
```text
git worktree,parallel ai coding agents,claude code workflow,codex cli,solo developer workflow,indie hacker tools,docker sandbox ai,ai software factory,git tips,software engineering,spokio studio,shorts
```
- **Pinned Comment:**
```text
Are you using git worktrees for parallel AI agents yet, or still juggling multiple clones? Full 4-step weekend setup here: <YOUTUBE_URL>
```

---

## Reddit / Developer Communities

**Title:** `How I structure a lightweight 1-person "AI Software Factory" (without burning tokens or trashing main)`

```text
A lot of people try running 3-4 coding agents in parallel overnight and wake up to merge conflicts, skipped tests, and a painful API bill. The problem usually isn't the model—it's missing isolation and verification around the loop.

Here's the minimal solo architecture that actually works on a laptop or small VPS:

1. Executable specs + concise AGENTS.md: Every ticket defines outcome, files in scope, acceptance criteria, and explicit "do not touch" boundaries. Keep AGENTS.md concise (~120 lines) and slice epics into fresh single-ticket sessions so context doesn't rot.
2. Isolation via git worktree + Docker: Each worker runs in its own worktree branch inside a network-restricted container with zero production secrets mounted.
3. Smart model routing: Use frontier reasoning models for planning, hard debugging, and final review (~20% of calls), and fast worker models for scoped implementation and tests (~80%) to cut token spend roughly in half.
4. 3-layer verification harness:
   - Layer 1: $0 deterministic CI gates (typecheck, lint, unit tests, prod build) with compiler errors looped back (hard-capped at 3 retries).
   - Layer 2: Hidden holdout E2E scenarios outside the agent's workspace running against local digital twins (mock billing webhooks, ephemeral Postgres) so the agent can't game its own tests.
   - Layer 3: Fresh-context AI reviewer that reads only the original spec + final git diff.
5. Guardrails: Hard per-ticket dollar caps, structured trace logs reviewed weekly, and mandatory human approval for DB migrations, auth, and billing.

If you prefer a visual walkthrough with animated architecture diagrams, here's the full video breakdown: <YOUTUBE_URL>

Curious how other solo builders here are handling verification and retry caps—are you using worktrees + GitHub Actions, or a dedicated orchestrator?
```

---

## YouTube Community Tab Poll & 72-Hour Launch Rollout

### Community Poll
- **Question:** `What's your biggest pain point when running AI coding agents autonomously?`
- **Options:** `Runaway token bills / retry loops` · `Agents cheating or skipping tests` · `Merge conflicts & messy branches` · `Writing clear enough specs upfront`

### Rollout Cadence
- **T+0h:** Publish YouTube video (`main.mp4`, `thumbnail.png`, `subtitles.srt`, `content/youtube-metadata.md`) + pinned comment.
- **T+1h:** Post X launch post (`social-01-swarm-vs-factory.png`) + LinkedIn post.
- **T+6h:** Publish YouTube Community Poll.
- **T+24h:** Publish Short 1 (`social-short-01-swarm-vs-factory.mp4`) with Related Video linked + X 5-post diagram thread.
- **T+48h:** Publish Short 2 (`social-short-02-grade-own-homework.mp4`) + Reddit/dev community post.
- **T+72h:** Publish Short 3 (`social-short-03-worktrees-isolation.mp4`) and share a top-performing diagram still on LinkedIn.
