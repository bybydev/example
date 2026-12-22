# App Promo Kit

Remotion monorepo for generating full App Store, Mac App Store, iPadOS, social, web, YouTube, and promo video launch kits across multiple iOS and macOS apps.

See [docs/architecture.md](docs/architecture.md) for the full design rationale, asset compliance rules, and workflow architecture.

## Monorepo Layout

```text
packages/
  core/        # @promo-kit/core — asset catalog, backgrounds, frames, motion, audio, marketing templates
  media/       # @promo-kit/media — shared variable fonts, 33 SFX, looping ambient music
  cli/         # @promo-kit/cli — list, validate, build-timeline, render-stills, render-video, verify, package
apps/
  byokchat/    # iOS (1.4, 1.8) + macOS (1.0) screenshots, icons, marketing stills, promo videos
  spokio/      # macOS (1.14) screenshots, icons, marketing stills
  _template/   # Starter blueprint for adding a new app
.github/
  actions/setup-remotion/
  workflows/
    ci.yml                    # Fast PR/push validation + typecheck (no Chromium)
    _render-stills.yml        # Reusable still/screenshot renderer + alpha strip + <2MB check
    _render-video.yml         # Reusable video renderer + ffprobe compliance check
    render-screenshots.yml    # Render Screenshots — App Store screenshots only (choice inputs)
    render-stills.yml         # Render Stills — icons, social, OG, YT thumbnail only (choice inputs)
    render-videos.yml         # Render Videos — videos only, parallel matrix (choice inputs)
```

## Canonical Asset Matrix

| Category | File Name | ID | Type | Size (px) | Compliance |
|---|---|---|---|---|---|
| Icons | `icon.png` | `icon` | Still | 1024×1024 | Opaque RGB24 PNG |
| Icons (macOS) | `icon-mac.png` | `icon-mac` | Still | 1024×1024 | 824×824 squircle + shadow |
| App Store (iOS) | `ios-shot-01.png`..`N` | `ios-shot-01`..`N` | Still | 1320×2868 | PNG, **no alpha** |
| App Store (iPadOS) | `ipad-shot-01.png`..`N` | `ipad-shot-01`..`N` | Still | 2064×2752 | PNG, **no alpha** (when `platforms.iPadOS: true`) |
| App Store (macOS) | `mac-shot-01.png`..`N` | `mac-shot-01`..`N` | Still | 2880×1800 | PNG, **no alpha** |
| App Preview (iOS) | `ios-preview.mp4` | `ios-preview` | Video | 886×1920 | H.264, 30fps, AAC, 15–30 s |
| App Preview (macOS) | `mac-preview.mp4` | `mac-preview` | Video | 1920×1080 | H.264, 30fps, AAC, 15–30 s |
| Promo video | `promo-vertical.mp4` | `promo-vertical` | Video | 1080×1920 | H.264, 30fps, AAC |
| Promo video | `demo-wide.mp4` | `demo-wide` | Video | 1920×1080 | H.264, 30fps, AAC |
| Social | `social-square.png` | `social-square` | Still | 1080×1080 | PNG |
| Social | `social-portrait.png` | `social-portrait` | Still | 1080×1350 | PNG |
| Social | `social-wide.png` | `social-wide` | Still | 1600×900 | PNG |
| Web | `og-image.png` | `og-image` | Still | 1200×630 | PNG |
| YouTube | `yt-thumbnail.png` | `yt-thumbnail` | Still | 1280×720 | PNG, **under 2 MB** |

## GitHub Actions Rendering (Manual Dispatch, Choice Inputs Only)

All manual workflows use registered `choice` / `boolean` dropdowns (no free-text inputs). CI (`ci.yml`) validates that every app, version, variant, and enabled video in `apps/*/app.config.json` is registered in the workflow dropdowns.

1. **Render Screenshots** (`.github/workflows/render-screenshots.yml`): App Store screenshots only (`app`, `platform`, `version`, `variant`, always RGB24 PNG) — zero icons/OG/thumbnails mixed in.
2. **Render Stills** (`.github/workflows/render-stills.yml`): Marketing stills only (`app`, `target` across `icons`, `social`, `web`, `youtube`, or a single ID, plus `format`).
3. **Render Videos** (`.github/workflows/render-videos.yml`): Videos only — pick `app`, `video` (registered video ID such as `promo`, `demo`, `youtube`, `shorts`, `ios-preview`, `mac-preview`, or `all`), and `format` (`all`, `portrait` `1080×1920`, `landscape` `1920×1080`, `square` `1080×1080`; `ios-preview` automatically uses `886×1920`). Captions are decided per video in code.

### Downloading Rendered Releases

All release tags keep the `remotion-build-` prefix so they work directly with `mycli`:

```bash
mycli remotion download --all
```

## Recording Prep (Standard Git, No Git LFS)

Pre-encode raw QuickTime/iPhone recordings before committing under `apps/<app>/public/recordings/`:

```bash
sh packages/cli/src/prep-recording.sh ios-preview raw.mov apps/byokchat/public/recordings/ios-preview.mp4 0 24
```

`validate.mjs` warns above 20 MiB and fails above 50 MiB to keep standard Git clones fast.

## Adding a New App or Material

1. Bootstrap a new app workspace (and auto-sync workflow dropdowns + `package.json` `typecheck`):
   ```bash
   node packages/cli/src/scaffold-app.mjs --slug myapp --name "MyApp" --platforms ios,macos --version 1.0
   ```
2. Whenever you add a new version, variant, or video to any `apps/<app>/app.config.json`, re-sync workflow `choice` dropdowns:
   ```bash
   node packages/cli/src/sync-workflows.mjs
   ```
3. Run fast local zero-dependency validation (checks configs, referenced static assets, raw PNG/JPEG headers, media size limits, and workflow parity):
   ```bash
   node packages/cli/src/validate.mjs
   ```
4. Push / open a PR — `ci.yml` verifies config, assets, workflow parity, and TypeScript across all workspaces.
