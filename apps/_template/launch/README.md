# {{DISPLAY_NAME}} — Social Launch Hub

- **Current Release Focus**: `v{{VERSION}}`
- **Canonical Facts**: [../APP.md](../APP.md)
- **App Store Snapshots**: [../app-store/](../app-store/)

## Channel Files
- [PROFILE.md](PROFILE.md) — Evergreen taglines, bios, links, and FAQ / objection bank
- [x.md](x.md) — Launch post, reply link, thread, and Day 2–7 follow-ups
- [reddit.md](reddit.md) — Subreddit-tailored builder posts
- [hacker-news.md](hacker-news.md) — `Show HN` title and technical maker comment
- [product-hunt.md](product-hunt.md) — Name, tagline, description, maker comment, gallery order
- [youtube.md](youtube.md) — Video title, chaptered description, tags, Shorts/Reels caption

## Asset-to-Channel Map
| Channel | Recommended Asset | Notes |
|---|---|---|
| X (Launch Post) | `<video>-landscape.mp4` or `<video>-square.mp4` | Put links in Reply #1, not Post #1 |
| Reddit | `<video>-landscape.mp4` or `social-wide.png` | Tailor tone per subreddit rules |
| Hacker News | Website URL (`https://...`) | Dry factual title (`≤ 80 chars`) |
| Product Hunt | `<video>-landscape.mp4` + App Store shots | Verify gallery order before launch |
| YouTube / Shorts | `<video>-landscape.mp4` / `<video>-portrait.mp4` + `yt-thumbnail.png` | Match chapter timestamps to video |

## Pre-Launch Checklist
- [ ] `APP.md` and `app-store/*.md` reflect the exact shipping version and pricing
- [ ] All claims checked against "Never Say" guardrails in `APP.md`
- [ ] Video & stills rendered via GitHub Actions and spot-checked
- [ ] App Store & website links verified live
