---
name: marketing-stills
description: >-
  Use this skill when creating or redesigning marketing still assets (`icon`, `icon-mac`,
  `social-square`, `social-portrait`, `social-wide`, `og-image`, `yt-thumbnail`) for any app in
  `apps/<slug>/`.
---

# Marketing Stills & Icons Runbook

Follow these exact steps whenever creating or updating icons, social cards, OG images, or YouTube thumbnails.

## 1. Read Canonical Truth First
1. Read `apps/<slug>/APP.md` for official display name/casing, verified tagline, platform scope (e.g. "iPhone & Mac" vs "macOS"), palette, and "Never Say" guardrails.
2. Read `apps/<slug>/app.config.json` to see which still IDs are enabled under `stills`.

## 2. Canonical Asset Specs & Templates
| ID | File Name | Size (px) | Template / Guidance |
|---|---|---|---|
| `icon` | `icon.png` | `1024 × 1024` | `<AppIconStill treatment="ios" />` — full-bleed opaque marketing copy |
| `icon-mac` | `icon-mac.png` | `1024 × 1024` | `<AppIconStill treatment="macos" />` — centered 824×824 squircle + shadow on transparent canvas |
| `social-square` | `social-square.png` | `1080 × 1080` | `<SocialCardTemplate />` — punchy headline + 1 crisp screen |
| `social-portrait` | `social-portrait.png` | `1080 × 1350` | `<SocialCardTemplate />` — focused single-feature highlight |
| `social-wide` | `social-wide.png` | `1600 × 900` | `<SocialCardTemplate />` — Mac window + optional iPhone overlay |
| `og-image` | `og-image.png` | `1200 × 630` | `<OgImageTemplate />` — icon, app name, platform badge ("iPhone & Mac"), clear 1-line hook |
| `yt-thumbnail` | `yt-thumbnail.png` | `1280 × 720` | `<YtThumbnailTemplate />` — bold 2–5 word headline, high contrast, **must stay under 2 MB PNG** |

## 3. Implementation Rules
1. Edit the matching `createStandaloneStill({ id: "...", ... })` entry in `apps/<slug>/src/Root.tsx`, or build a dedicated component under `apps/<slug>/src/components/` when going beyond the starter template.
2. **Icons**: The shipping icon lives in Xcode; treat `icon` and `icon-mac` as synced marketing copies derived from the same `public/shared/icon.png` (1024×1024 full-bleed RGB) artwork.
3. **YouTube thumbnail `< 2 MB` budget**: Avoid heavy photographic noise or dense film-grain overlays on `yt-thumbnail` so PNG compression stays well under 2,097,152 bytes (enforced by `verify-assets.mjs` in CI).
4. **Remotion rules**: Use `<Img src={staticFile("...")} />`, bundled fonts via `useAppFonts(...)`, and paths relative to `apps/<slug>/public/`.
5. Ensure every still ID is listed under `stills` in `apps/<slug>/app.config.json`. If you add a new still ID, run:
   ```bash
   node packages/cli/src/sync-workflows.mjs
   ```

## 4. Verification Gate (Required Before Finishing)
Never run Remotion renders locally. Run these lightweight checks and fix every error:
```bash
node packages/cli/src/sync-workflows.mjs --check
node packages/cli/src/validate.mjs
./node_modules/.bin/tsc -p apps/<slug>/tsconfig.json --noEmit
```
