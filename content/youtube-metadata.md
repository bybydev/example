# YouTube Publish Metadata

## Recommended Title
**Harness Engineering Explained: Why the Wrapper Beats the Model**

### Alternative A/B Title Ideas
- Same Model, +13.7 Points: The Wrapper Is the Product
- Your Coding Agent Isn't Weak — Your Harness Is
- $9 vs $200: When an Agent Harness Stops Helping

---

## Thumbnails (`src/Thumbnail.tsx` → `out/thumbnail*.png`, 1280×720)
- **Primary (`Thumbnail` → `out/thumbnail.png`):** "WRAPPER BEATS MODEL" giant keywords on the left, concentric frozen Model Core + Outer Harness illustration on the right, "52.8% → 66.5%" proof strip.
- **Variant B (`thumbnail-b.png`):** "SAME MODEL. 20-POINT SWING?" — 68% vs 88% bar clash (8 harnesses, 25 identical tasks).
- **Variant C (`thumbnail-c.png`):** "$9 vs $200" — solo agent unplayable app vs 3-agent full harness, the 20× cost trap.
- **Safe zone:** Bottom-right duration badge zone kept clear on all variants (right-column content lifts above y≈600).

---

## Description (Copy-Paste Ready)

```text
Same model. +13.7 points. The wrapper around an AI coding agent can matter more than the model inside it.

In early 2026, LangChain kept gpt-5.2-codex completely frozen on Terminal-Bench 2.0 and lifted scores from 52.8% to 66.5% by changing only the harness — and the same model swung from 68% to 88% across 8 different wrappers. This video breaks down harness engineering as a real engineering discipline: inner vs outer harnesses, Fowler/Böckeler's 2×2 Guides vs Sensors matrix, OpenAI's ~100-line "map, not manual," custom linters as positive prompt injection, the constraint paradox, Anthropic's 6-point container-noise swing, trace-driven steering, and the $9 vs $200 cost trap — plus a 4-step starter blueprint and a 5-rule playbook you can apply to your own repo this afternoon.

Chapters:
00:00 The Wrapper Beat the Model
00:36 From Prompting to Harness Engineering
01:50 The 2x2 Matrix: Guides vs. Sensors
03:37 How LangChain Gained 13.7 Points
05:24 The Steering Loop & The 20x Cost Trap
07:09 Building a High-Leverage Outer Harness
08:55 The Harness Playbook, Recap & Outro

Key Takeaways:
• Changing only the wrapper moved a frozen model +13.7 pts (52.8% → 66.5%) — and 68% → 88% across 8 harnesses.
• Replace bloated AGENTS.md manuals with a thin ~100-line map + deterministic scripts and linters that teach the agent to self-correct.
• Unlimited reasoning scored worse (53.9% timeouts); disciplined budgets + verification won. Even container headroom alone swings scores ~6 pts.
• Every harness component encodes an assumption about what the model can't do — benchmark and delete stale scaffolding as models improve.

Sources & further reading:
• LangChain — Improving Deep Agents with harness engineering (Feb 17, 2026)
• OpenAI — Harness engineering: leveraging Codex in an agent-first world (Feb 11, 2026)
• Martin Fowler / Birgitta Böckeler — Harness engineering for coding agent users (Apr 2, 2026)
• Marmelab — The State Of AI Harness Engineering 2026 (246 repos audited)
• Anthropic — Harness design for long-running application development (Mar 24, 2026)
• Anthropic Engineering — Quantifying infrastructure noise in agentic coding evals

#HarnessEngineering #AICodingAgents #LLM
```

---

## Tags (Copy-Paste Comma-Separated — keep under 500 chars)

```text
harness engineering,AI coding agents,LangChain Terminal-Bench,OpenAI Codex,Claude Code,AGENTS.md,context engineering,prompt engineering,agent harness,outer harness,guides vs sensors,AI agents explained,software engineering,LLM agents
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` generated via `mycli` (in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Copy timestamps from `content/youtube-chapters.txt` into the Description above
- **Pinned Comment Idea:**
  > What's the single guardrail or script that improved your coding agents the most? Drop your best linter, hook, or eval — I'm collecting the highest-leverage outer-harness tricks for a follow-up.
- **End Screen:** Reserve clean visual space in the closing chapter for YouTube end-screen elements.
