# BYOK Chat — Social Launch Hub

- **Current Release Focus**: `iOS 1.8` (Universal Purchase with macOS; `iOS 26.0+` & `macOS 15.0+`)
- **Canonical Product Truth**: [../APP.md](../APP.md)
- **Live App Store Snapshots**: [ios.md](../app-store/ios.md) · [macos.md](../app-store/macos.md)
- **Website**: `https://byok.pro`
- **App Store (Universal)**: `https://apps.apple.com/app/id6799335915`

---

## Launch Files
- [PROFILE.md](PROFILE.md) — Evergreen taglines, social bios, links, personas, and FAQ / objection bank
- [x.md](x.md) — Main X launch post + link reply, 5-post launch thread, and Day 2–7 follow-ups
- [reddit.md](reddit.md) — Subreddit-specific builder posts (`r/SwiftUI`, `r/iOSProgramming`, `r/LocalLLaMA`, `r/macapps`, `r/SideProject`, `r/apple`)
- [hacker-news.md](hacker-news.md) — `Show HN` title and technical maker comment
- [product-hunt.md](product-hunt.md) — Name, tagline, description, topics, maker comment, and gallery order
- [youtube.md](youtube.md) — YouTube title, chaptered description, tags, Shorts/Reels/TikTok vertical caption, and pinned comment

---

## Asset-to-Channel Map
All assets below are rendered via GitHub Actions (`Render Videos`, `Render Stills`, `Render Screenshots`) from `apps/byokchat`:

| Channel | Primary Asset | Backup / Companion Assets | Notes |
|---|---|---|---|
| **X (Main Launch Post)** | `ios-1-8-promo-landscape.mp4` (or `square`) | `ios-1-8-promo-square.mp4` | Attach native MP4; put links in **Reply #1** |
| **X (Follow-up Posts)** | `social-wide.png`, `social-square.png`, `social-portrait.png` | Individual `ios-shot-01..05` (`fancy`) | Mix stills & short clips across Days 2–7 |
| **Reddit** | `ios-1-8-promo-landscape.mp4` (native upload) | `ios-shot-01`, `03`, `04`, `06` (`fancy`) | Never cross-post identical text across subs |
| **Hacker News (`Show HN`)** | `https://byok.pro` (URL submission) | `og-image.png` (for link preview) | Dry factual title, zero hype, immediate top comment |
| **Product Hunt** | `ios-1-8-promo-landscape.mp4` (or YouTube link) | `icon.png`, `social-wide.png`, `ios-shot-*`, `mac-shot-*` | See exact gallery sequence in [product-hunt.md](product-hunt.md) |
| **YouTube (16:9)** | `ios-1-8-promo-landscape.mp4` | `yt-thumbnail.png` (`1280×720`, `< 2 MB`) | Chapters synced to exact 60s video cuts |
| **Shorts / Reels / TikTok** | `ios-1-8-promo-portrait.mp4` (`1080×1920`) | — | Full-canvas 9:16 cut, captions built into visuals |
| **Web / Link Previews** | `og-image.png` (`1200×630`) | `icon.png`, `icon-mac.png` | Verified on `https://byok.pro` |

---

## Pre-Launch Checklist
- [ ] Confirm `v1.8` is live on US & global App Store storefronts (`https://apps.apple.com/app/id6799335915`)
- [ ] Render `ios-1-8-promo` (`all` formats) via **Render Videos** workflow and spot-check audio/framing
- [ ] Render marketing stills (`og-image`, `yt-thumbnail`, `social-*`) via **Render Stills** workflow
- [ ] Verify `https://byok.pro` hero, OG preview, and App Store button point to `id6799335915`
- [ ] Queue X launch post + immediate Reply #1 with App Store & `byok.pro` links
- [ ] Stagger Reddit posts by community rules (note `r/apple` is Promo Sunday only; check flair/promo windows first)
- [ ] Keep [PROFILE.md](PROFILE.md) FAQ answers open to reply quickly to comments in the first 2 hours
