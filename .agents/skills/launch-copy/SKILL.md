---
name: launch-copy
description: >-
  Use this skill when creating or updating app-bound social media & launch metadata
  (`README.md`, `PROFILE.md`, `x.md`, `reddit.md`, `hacker-news.md`, `product-hunt.md`,
  `youtube.md`) inside `apps/<slug>/launch/` for any app in this monorepo.
---

# Social & Launch Copy Runbook (`apps/<slug>/launch/`)

Keep social launch metadata **app-bound** (not nested under version subfolders) and refresh it in place before each release launch. Git history preserves prior launches cleanly across all apps.

## 1. Read Canonical Truth First
Before drafting or updating a single word, read:
1. `apps/<slug>/APP.md` — **canonical facts, exact pricing, URLs, platform scope, and "Do Say / Never Say" guardrails.** Never invent features, user counts, benchmarks, or claims not in `APP.md`.
2. `apps/<slug>/app-store/ios.md` and/or `apps/<slug>/app-store/macos.md` — current live version, verbatim "What's New", and store URLs.
3. `apps/<slug>/app.config.json` — registered stills (`social-*`, `og-image`, `yt-thumbnail`) and videos (`formats` available to attach).

## 2. Standard File Layout (`apps/<slug>/launch/`)
Every app uses the same predictable flat structure:

```text
apps/<slug>/launch/
├── README.md           # Current release focus, asset-to-channel map, posting checklist
├── PROFILE.md          # Evergreen taglines, bios, links, audience hooks, FAQ / objection bank
├── x.md                # Launch post + reply link, thread, Day 2–7 follow-ups
├── reddit.md           # Subreddit-specific builder-first posts (never generic copy-paste)
├── hacker-news.md      # Show HN title + dry, factual technical maker comment
├── product-hunt.md     # Name, tagline, description, topics, maker comment, gallery order
└── youtube.md          # Video title, description with chapter timestamps, tags, pinned comment
```

Only include channels relevant to the app (or mark optional ones clearly), and keep each file directly copy-pasteable.

## 3. Platform Rules & Craft Guardrails

### General
- **Respect every "Never Say" rule in `APP.md`** (e.g., never imply Pro unlocks third-party API credits, never claim unsupported platforms like iPadOS/Android, never claim unqualified "zero telemetry" if optional analytics exist).
- **Write human, builder-first copy** — concrete product specifics beat generic AI hype adjectives ("revolutionary", "game-changing", "ultimate").
- **Map real repo assets**: Reference actual rendered asset IDs from `app.config.json` (e.g., `ios-1-8-promo-landscape.mp4`, `social-wide.png`, `yt-thumbnail.png`).

### X (`x.md`)
- **Launch post #1**: Attach video (`landscape` or `square`) or hero visual. **Keep external links out of post #1** (put App Store + website links in **reply #1**) so the algorithm doesn't throttle reach.
- Keep launch post #1 tight (`≤ 260 chars` ideal) with a sharp hook + clear value.
- Include a 4–5 post thread variant and 4–6 follow-up angles for Days 2–7 (feature spotlights, cost/privacy angles, indie builder updates).

### Reddit (`reddit.md`)
- **Never paste the same marketing blurb across subreddits.** Tailor title, opening, and depth to each community's culture and self-promo rules:
  - Developer subs (`r/SwiftUI`, `r/iOSProgramming`, `r/macapps`): Lead with architecture, native SwiftUI / OS details, and lessons learned; ask for technical feedback.
  - Domain subs (`r/LocalLLaMA`, `r/SideProject`, `r/apple` [Promo Sunday]): Lead with the specific workflow problem solved, transparent pricing (free vs. Pro), and privacy model.
- Always note posting-day/flair constraints (e.g., Promo Sunday / Saturday Showoff) so the founder doesn't get auto-removed.

### Hacker News (`hacker-news.md`)
- **Title**: `Show HN: <App Name> – <plain factual description>` strictly **`≤ 80 chars`**, zero hype or exclamation marks.
- **Top Comment**: Concise, honest maker comment covering why it exists, technical architecture, local/privacy model, honest pricing/limitations, and inviting critique.

### Product Hunt (`product-hunt.md`)
- **Name**: `≤ 40 chars`.
- **Tagline**: `≤ 60 chars` (punchy, specific, no buzzwords).
- **Description**: `≤ 260 chars`.
- **Topics**: Up to 3 exact categories.
- **First Maker Comment**: Personal story, what's new, transparent pricing, and a genuine question for the community.
- **Gallery Order**: Explicit ordered list mapping to rendered video/stills from this repo.

### YouTube / Shorts / Reels (`youtube.md`)
- **Title**: `≤ 70 chars`, clear & searchable.
- **Description**: Hook in first 2 lines (above the fold), links, **exact chapter timestamps** matching the rendered video's scene timing, and concise feature summary.
- **Shorts / Reels / TikTok caption**: Short vertical caption + 3–5 focused hashtags for the `portrait` cut.
- **Pinned Comment**: Direct App Store + website link + conversation prompt.

## 4. Refresh Checklist Before Every Release
When updating `apps/<slug>/launch/` for a new version:
1. Refresh `apps/<slug>/APP.md` and `apps/<slug>/app-store/*.md` first if features, pricing, or version numbers changed.
2. Update `Current Release Focus` and asset filenames in `launch/README.md`.
3. Refresh channel files (`x.md`, `reddit.md`, `youtube.md`, etc.) in place so copy highlights the new release while keeping evergreen `PROFILE.md` accurate.
4. Run `node packages/cli/src/validate.mjs --app <slug>` to verify repo integrity.
