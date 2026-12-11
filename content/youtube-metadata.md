# YouTube Publish Metadata

## Recommended Title
**The Hidden Tax of Autonomous Coding: Tech Debt at 50x Speed**

### Alternative A/B Title Ideas
- 50x Faster Code, 81% More Duplication: The Hidden Tax of AI Agents
- Write-Only Codebases: What 623 Million Code Changes Reveal About AI Coding
- Why Messy Code Makes Future AI Agents Worse (and How to Stop It)

---

## Thumbnails (`src/Thumbnail.tsx` → `out/thumbnail*.png`, 1280×720)
- **Primary (`Thumbnail` → `out/thumbnail.png`):** “50× SPEED. HIDDEN TAX.” giant left keywords + geological codebase strata illustration on the right, with +81% Duplication / −70% Refactoring metric pills.
- **Variant B (`ThumbnailB` → `out/thumbnail-b.png`):** “AI writes code. Code writes back.” — four-node AI death-spiral loop diagram.
- **Variant C (`ThumbnailC` → `out/thumbnail-c.png`):** “Clean code = faster AI / messy code = slower AI” — clean modular repo vs. tangled duplicated repo split.
- **Safe zone:** Bottom-right corner kept clear for YouTube's video duration badge on every variant.

---

## Description (Copy-Paste Ready)

```text
Autonomous coding agents promise software at 50x human speed — but an audit of 623 million code changes reveals the hidden tax: duplication up 81%, refactoring down 70%, and repositories sliding into write-only mode.

This video breaks down GitClear's 2026 Write-Only Mode data, the four hidden tech-debt mutations AI agents inject into green builds (duplicative reinvention, calcified legacy strata, silent error-masking, and security/churn drift), and why messy code actively sabotages future AI agents. Then four countermeasures: machine-enforced architectural boundaries, structural CI/IDE tripwires, dedicated refactoring budgets, and TDD-guarded generative refactoring.

Chapters:
00:00 The Bill for 50x Code Speed
00:39 Inside Write-Only Codebases
01:47 The 4 Hidden Tax Mutations
04:12 Why Tech Debt Breaks Future AI Agents
05:24 4 Countermeasures for Machine-Speed Debt
07:46 The Real Economics of Software Ownership
08:53 Maintainability Playbook, Recap & Outro

Key Takeaways:
• Code duplication jumped 81% while refactoring collapsed 70% across 623M analyzed changes (GitClear 2026).
• Passing PRs can still inject duplicated helpers, frozen legacy layers, swallowed errors, and 2x security risk.
• Messy code degrades future agents: they imitate the bad patterns closest to the edit.
• Enforce boundaries up front, add structural tripwires, budget cleanup, and pair AI with TDD refactoring.
• True speed is how fast you can still change code next year.

Sources: GitClear, Write-Only Mode: AI Code Quality in 2026 (623M changes, 2023–mid-2026); Software Improvement Group, State of Software 2026 (30,000+ systems, 400B+ LOC); ThoughtWorks, Generative ref-AI-ctoring (June 2026); Chroma, Context Rot (2025); Gabriel Anhaia, Architecture-First Agent Boundaries (2026); Sonar, State of Code 2026; McKinsey technology budget research (2026).

#AutonomousCoding #TechDebt #AICodingAgents #SoftwareEngineering #CodeQuality
```

---

## Tags (Copy-Paste Comma-Separated — keep under 500 chars)

```text
autonomous coding agents,AI coding agents,tech debt,write-only mode,GitClear 2026,code duplication,software maintainability,AI generated code,refactoring,strategy,architecture boundaries,import linter,TDD refactoring,context rot,software engineering
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` generated via `mycli` (in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Copy timestamps from `content/youtube-chapters.txt` into the Description above
- **Pinned Comment:**
  > Where is your codebase on the write-only spectrum? Share one guardrail from your team — import contracts, CI tripwires, a refactoring budget, or TDD-guarded AI refactoring — that actually stops duplication from compounding.
- **End Screen:** Reserve clean visual space in the closing chapter for YouTube end-screen elements.
