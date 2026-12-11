# YouTube Publish Metadata

## Recommended Title
**Why AI Made Code Review the Biggest Bottleneck in Software**

### Alternative A/B Title Ideas
- Why AI PRs Wait 17.6 Hours (vs 3.4h for Humans)
- AI Made Writing Code Free. Review Became the Bottleneck.
- Your PR Queue Is the New Bottleneck

---

## Thumbnails (`src/Thumbnail.tsx` → `out/thumbnail*.png`, 1280×720)
- **Primary (`Thumbnail` → `out/thumbnail.png`):** Signature left title-keywords — "AI MADE / CODE REVIEW / THE BOTTLENECK" plus a "3.4h → 17.6h pickup wait" pill — paired with a bespoke PR funnel illustration on the right (widening generated-code river slamming into a narrow amber Review Gate).
- **Variant B (`ThumbnailB` → `out/thumbnail-b.png`):** Benchmark stat clash — "3.4h" (human PRs) → "17.6h" (agentic PRs), "Pickup wait · 5.2x slower", with the 32.7% merge-rate sting.
- **Variant C (`ThumbnailC` → `out/thumbnail-c.png`):** Editorial before/after — "CODE IS FREE. REVIEW ISN'T." with writing (~instant) vs. the stuck review queue.
- **Safe zone:** Bottom-right duration badge zone kept clear on all three variants.

---

## Description (Copy-Paste Ready)

```text
AI made writing code nearly instant — and turned human code review into the biggest bottleneck in software delivery. Across 8.1 million pull requests, agentic AI PRs wait 17.6 hours for pickup (vs 3.4h for human PRs), arrive 2.6x larger, and merge only 32.7% of the time.

This video breaks down why review broke: the 200–400 line cognitive ceiling humans hit in SmartBear/Cisco research, CodeRabbit's finding that AI PRs carry ~1.7x more issues (including +75% logic bugs hiding behind polished syntax), and why naive AI review bots stall on noise, latency masking, and missing architectural context (70% miss it, per Qodo).

Then it lays out the fix: risk-tiered review routing, dual-pass pre-PR AI review governed by a base-branch REVIEW.md, small stacked diffs with proof-of-execution evidence, and reviewing specs and test diffs before implementation code — plus the four segmented metrics that expose review strain early.

Chapters:
00:00 The 5x Review Queue Trap
00:31 Velocity Up, Review Jammed
01:38 Why Reading Code Doesn't Scale Like Writing It
03:22 Why Dropping an AI Review Bot on PRs Fails
04:53 4 Structural Fixes for the AI Review Bottleneck
07:15 Metrics That Expose Review Strain
08:49 The Modern Review Playbook, Recap & Outro

Key Takeaways:
• Human defect detection peaks at 200–400 lines — AI-assisted PRs already blow past that ceiling (P75: 408 LOC).
• A noisy PR bot is not a fix: it trains alert fatigue, masks real human wait times, and still misses 70% of architectural/business context.
• Route by risk (Tier 0 auto-verified → Tier 2 CODEOWNERS + rollback), review twice (local pre-PR + ranked PR specialists) under a base-branch REVIEW.md, keep diffs stacked and small with execution evidence, and read specs and test diffs before implementation code.
• Measure segmented by PR type: time to first human review (excluding bots), 30-day acceptance, median PR size, and rework/escaped defects by risk tier.

Sources:
• LinearB — 2026 Engineering Benchmarks & AI in Software Development 2026 (8.1M pull requests)
• DX — The Gap Between Code Velocity and Trust Is Growing (Oct 2026) & AI Technical Debt (Dec 2026, 500+ organizations)
• Harvard / Jellyfish Working Paper (Chen & Stratton, Oct 2026, 655 firms)
• SmartBear / Cisco Systems — Best Practices for Peer Code Review (2,500 reviews, 3.2M LOC)
• CodeRabbit — State of AI vs. Human Code Generation Report (Dec 2025, 470 PRs)
• Qodo — 2026 State of AI Code Quality Report (Sept 2026)
• Cortex, Kilowott, Graphite & Anthropic Claude Code REVIEW.md patterns — modern risk-tiered/stacked review practices (2026)

#CodeReview #AIcoding #SoftwareEngineering #PullRequests #DeveloperProductivity
```

---

## Tags (Copy-Paste Comma-Separated — keep under 500 chars)

```text
ai code review,code review bottleneck,ai coding assistants,pull requests,code review metrics,linearb,dx,qodo,coderabbit,smartbear,stacked pull requests,risk based code review,review.md,ai agents,software engineering,developer productivity
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` generated via `mycli` (in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Copy timestamps from `content/youtube-chapters.txt` into the Description above
- **Pinned Comment Idea:**
  > How long do PRs actually wait for a first human review on your team right now — and are you segmenting AI-assisted vs agentic PRs in your metrics? Drop your numbers (and whether you've tried risk tiers, stacked diffs, or a REVIEW.md) below.
- **End Screen:** Reserve clean visual space in the closing chapter for YouTube end-screen elements.
