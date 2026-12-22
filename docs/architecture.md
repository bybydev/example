# App Promo Kit — Monorepo Architecture & Implementation Plan

This document evaluates the proposed multi-app promo asset matrix and defines the monorepo architecture, shared Remotion packages, asset validation rules, GitHub Actions workflows, and migration plan for `app-promo-kit`.

It builds on the current `app-promo-kit` screenshot pipeline and incorporates video/audio/layout patterns from:
- `remotion-byokchat-promo` (recreated animated React UI, responsive `computeLayout` + `UIFrame`, paragraph-per-scene voiceover/timeline, music ducking)
- `remotion-youtube-template` (chapter/clip timeline, Whisper word-level cues via `wordFrame()`, 33 typed `<Sfx />` assets, `<BackgroundMusic />`, `<VoiceoverTrack />`, `<Stage>` layout invariants, thumbnail & social asset renderers, `mycli` + `remotion-build-` prerelease flow)

---

## 1. Opinion & Design Review

### What Works Really Well

1. **Complete, pragmatic launch matrix**: The 14 asset types cover the entire Apple + marketing launch surface (App Store iOS/iPadOS/macOS, App Previews, short/long promo videos, social stills, OG card, YouTube thumbnail) without fluff.
2. **Clean canonical IDs**: Every ID in your table (`icon`, `icon-mac`, `ios-shot-01`, `promo-vertical`, `yt-thumbnail`, etc.) already satisfies Remotion's strict `/^[a-zA-Z0-9-]+$/` composition ID rule.
3. **Right boundary on app icons**: Treating `icon.png` and `icon-mac.png` as Remotion design mockups / marketing copies while shipping the real `.appiconset` / `.icon` inside Xcode avoids fighting Xcode asset-catalog tooling.
4. **Shared marketing assets, platform-specific store assets**: Sharing brand tokens, fonts, motion primitives, SFX, and cross-platform marketing stills/videos (`social-wide`, `og-image`, `demo-wide`) while keeping iOS/iPadOS/macOS store captures distinct is the exact right separation.

### Key Architectural Recommendations & Watch-Outs

1. **Move from a single `src/` + `public/` app to npm Workspaces (`packages/*` + `apps/*`)**
   - The current single-package layout works for 2 apps of PNG stills, but will degrade once you add videos (raw screen recordings, `.mp4` clips, voiceover audio) across multiple apps:
     - Remotion's `bundle({ publicDir })` exposes/copies the entire `public/` tree, bloating bundles and CI times.
     - Remotion Studio gets cluttered with dozens/hundreds of compositions from unrelated apps.
     - A TypeScript error in one app blocks CI renders for every other app.
   - Using **npm Workspaces** (zero new package managers — keeps `package-lock.json` and `npm ci`) gives each app its own isolated `src/Root.tsx`, `public/`, and `tsconfig.json` while sharing `@promo-kit/core`, `@promo-kit/media`, and `@promo-kit/cli`.
   - Because each app has its own `Root.tsx`, compositions inside Studio can literally use your clean canonical IDs (`icon`, `ios-shot-01`, `promo-vertical`, etc.) without noisy `BYOKchat-iOS-1-8-...` prefixes.

2. **Watch out for Apple & YouTube binary spec traps (automate them in CI)**
   - **No alpha channel on App Store PNGs (`ios-shot-*`, `ipad-shot-*`, `mac-shot-*`)**: Remotion's Chromium `renderStill({ imageFormat: "png" })` writes 32-bit RGBA PNGs by default. Even if visually opaque, **App Store Connect rejects PNGs with an alpha channel**. Post-process all App Store PNGs to strip alpha (`rgb24` via `ffmpeg` or `sharp`) and assert `no alpha` in CI.
   - **`yt-thumbnail.png` under 2 MB**: Raw 1280×720 PNGs with gradients/screenshots often hit 1.8–3.2 MB. Automatically optimize PNG compression (`oxipng` / `pngquant` / `sharp` palette) in post-processing and fail CI if `size >= 2,097,152` bytes.
   - **App Preview video rules (`ios-preview.mp4`, `mac-preview.mp4`)**:
     - App Store Connect enforces **15–30 seconds** (target 16–29s to stay safe after muxing), **H.264 (`yuv420p`)**, **30 fps**, and **an AAC stereo audio track (44.1/48 kHz)** — completely silent MP4s without an audio track can be rejected.
     - Apple requires **real app footage** for App Previews (no mocked-up UI chrome or marketing wrappers that misrepresent the app). Keep `ios-preview` and `mac-preview` as lightweight `<OffthreadVideo>` compositions over real recordings (trimming, subtle pointer/caption overlays, normalized audio), while `promo-vertical` and `demo-wide` freely combine recreated React UI (like `remotion-byokchat-promo`), real recordings, voiceover, SFX, and kinetic typography.

3. **Keep `version`, `variant`, and flexible slide counts (`01`..`N`)**
   - `BYOKchat` iOS 1.8 already uses **9 slides** (`01`–`09`) and `light`/`dark`/`fancy` variants with automatic raw-image fallback (`resolveVariantAsset`).
   - Treat `01`–`05` as the default starter set, while allowing apps to configure up to 10 App Store screenshots per platform (Apple's limit).
   - Support **versioned App Store releases** (e.g. `1.8`, `2.0`) alongside shared/current marketing assets so launching v2.0 screenshots doesn't require duplicating unchanged OG/social templates unless desired.

4. **macOS vs iOS icon geometry**
   - Share a single `<AppIconMark />` component per app:
     - `icon` (`1024×1024`): full-bleed opaque square (iOS applies its own mask at runtime).
     - `icon-mac` (`1024×1024`): transparent canvas with the macOS **824×824 squircle** centered (~100px padding) + subtle downward drop shadow so you can visually verify macOS Dock/App Store framing.

5. **Standardize toolchain versions & keep binary assets lean in standard Git**
   - Align the monorepo on pinned **Remotion `4.0.545`**, **React `19`**, **TypeScript `5.6`**, and **Node `22`** (matching `remotion-byokchat-promo` and `remotion-youtube-template`; currently `app-promo-kit` is on React 18 / `remotion ^4.0.0`).
   - With **≤ 3 actively maintained apps** and relatively few short recordings, **skip Git LFS** (avoids GitHub's 1 GB/month LFS CI bandwidth cap and pointer-file friction). Instead, pre-encode recordings to clean H.264 working clips (`~3–15 MB` via a helper `prep-recording.sh` script) and enforce a size guardrail in `validate.mjs` (warn `> 20 MB`, fail `> 50 MB`).

---

## 2. Canonical Asset Catalog & Compliance Rules

Every asset ID is defined once in `@promo-kit/core/src/catalog.ts` so Remotion compositions, render scripts, and CI verifiers share a single source of truth.

| Category | File Name | Remotion ID | Type | Size (px) | Format & Encoding | Automated CI Checks | Enabled When |
|---|---|---|---|---|---|---|---|
| `icons` | `icon.png` | `icon` | Still | 1024×1024 | PNG (opaque RGB24) | Exact size, no alpha | Always (optional toggle) |
| `icons` | `icon-mac.png` | `icon-mac` | Still | 1024×1024 | PNG (RGBA transparent margin) | Exact size, alpha allowed | `platforms.macOS` |
| `app-store-ios` | `ios-shot-01.png`..`N` | `ios-shot-01`..`N` | Still | 1320×2868 | PNG (no transparency) | Exact size, **strip & assert no alpha** | `platforms.iOS` |
| `app-store-ipad` | `ipad-shot-01.png`..`N` | `ipad-shot-01`..`N` | Still | 2064×2752 | PNG (no transparency) | Exact size, **strip & assert no alpha** | `platforms.iPadOS` |
| `app-store-macos` | `mac-shot-01.png`..`N` | `mac-shot-01`..`N` | Still | 2880×1800 | PNG (no transparency) | Exact size, **strip & assert no alpha** | `platforms.macOS` |
| `app-store-ios` | `ios-preview.mp4` | `ios-preview` | Video | 886×1920 | H.264 (`yuv420p`), 30fps, AAC | Exact size, 15.0–30.0s, H.264, AAC audio | `platforms.iOS` + enabled |
| `app-store-macos` | `mac-preview.mp4` | `mac-preview` | Video | 1920×1080 | H.264 (`yuv420p`), 30fps, AAC | Exact size, 15.0–30.0s, H.264, AAC audio | `platforms.macOS` + enabled |
| `promo` | `promo-vertical.mp4` | `promo-vertical` | Video | 1080×1920 | H.264 (`yuv420p`), 30fps, AAC | Exact size, 15–30s target, H.264, AAC | Promo enabled |
| `promo` | `demo-wide.mp4` | `demo-wide` | Video | 1920×1080 | H.264 (`yuv420p`), 30fps, AAC | Exact size, 30–90s target, H.264, AAC | Promo enabled |
| `social` | `social-square.png` | `social-square` | Still | 1080×1080 | PNG | Exact size | Marketing enabled |
| `social` | `social-portrait.png` | `social-portrait` | Still | 1080×1350 | PNG | Exact size | Marketing enabled |
| `social` | `social-wide.png` | `social-wide` | Still | 1600×900 | PNG | Exact size | Marketing enabled |
| `web` | `og-image.png` | `og-image` | Still | 1200×630 | PNG | Exact size | Marketing enabled |
| `youtube` | `yt-thumbnail.png` | `yt-thumbnail` | Still | 1280×720 | PNG | Exact size, **< 2 MB (2,097,152 B)** | Marketing enabled |

### Notes on Optional Extensions
- **iPad landscape**: If an app needs landscape iPad screenshots (`2752×2064`), allow per-app `ipadOrientation: "portrait" | "landscape"` in `app.config.ts`.
- **Responsive promo sharing**: Like `remotion-byokchat-promo`, an app can optionally back `promo-vertical` (9:16) and `demo-wide` (16:9) with shared scenes via `computeLayout(W, H)` when the narrative is shared, OR build dedicated scenes when `promo-vertical` is a punchy 20s iPhone hook and `demo-wide` is a 60s Mac + iPhone walkthrough.

---

## 3. Monorepo Directory Architecture

```text
app-promo-kit/
├── package.json                         # Plain npm workspaces root ("packages/*", "apps/*") — no Turborepo/Nx needed
├── package-lock.json                    # Single lockfile for deterministic CI (`npm ci`)
├── tsconfig.base.json                   # Shared strict TypeScript compiler config
├── .gitignore
├── AGENTS.md
├── docs/
│   ├── architecture.md                  # This document
│   ├── adding-an-app.md                 # Checklist to scaffold & ship a new app
│   └── video-production.md              # Voiceover, Whisper timings, recordings SOP
│
├── packages/
│   ├── core/                            # @promo-kit/core — shared Remotion components & logic
│   │   ├── package.json
│   │   ├── tsconfig.json
│   │   └── src/
│   │       ├── catalog.ts               # Canonical asset specs, dimensions, categories, rules
│   │       ├── types.ts                 # AppPromoManifest, StillSpec, VideoSpec, FontSpec
│   │       ├── ids.ts                   # Canonical IDs, target keys, Remotion ID helpers
│   │       ├── assets.ts                # resolveVariantAsset() + shared media helper
│   │       ├── fonts.ts                 # useAppFonts() + SHARED_FONTS
│   │       ├── layout/
│   │       │   ├── responsive.ts        # computeLayout() + useLayout() (from byokchat-promo)
│   │       │   ├── UIFrame.tsx          # Auto-measuring UI container (from byokchat-promo)
│   │       │   └── Stage.tsx            # Safe-area stage wrapper (from youtube-template)
│   │       ├── motion/
│   │       │   ├── anim.tsx             # Springs, typing, enter/exit curves
│   │       │   └── captions.tsx         # Word-highlighted burned-in captions
│   │       ├── audio/
│   │       │   ├── timeline.ts          # Timeline types, clip/chapter lookup, wordFrame()
│   │       │   ├── audio.tsx            # <Sfx />, <BackgroundMusic /> (with ducking), <VoiceoverTrack />
│   │       │   └── sfx-manifest.ts      # Typed SFX_NAMES union
│   │       ├── frames/
│   │       │   ├── IphoneFrame.tsx      # Reusable iPhone bezel / dynamic island frame
│   │       │   ├── IpadFrame.tsx        # Reusable iPad bezel frame
│   │       │   ├── MacWindowFrame.tsx   # Clean macOS window shadow/chrome wrapper
│   │       │   └── MacIconFrame.tsx     # 824x824 squircle + macOS shadow inside 1024x1024
│   │       ├── backgrounds/
│   │       │   ├── Background.tsx       # Glow/grid backdrop (from current repo)
│   │       │   └── ThumbnailBackground.tsx
│   │       └── templates/               # Optional starter templates apps can reuse or override
│   │           ├── AppPreviewVideo.tsx  # Real recording + trim + subtle captions + audio bed
│   │           ├── OgImageTemplate.tsx  # 1200x630 icon + name + tagline + devices
│   │           ├── SocialCardTemplate.tsx # 1080x1080 / 1080x1350 / 1600x900
│   │           └── YtThumbnailTemplate.tsx # 1280x720 high-contrast thumbnail base
│   │
│   ├── media/                           # @promo-kit/media — shared binary assets
│   │   ├── package.json
│   │   └── assets/
│   │       ├── fonts/                   # Inter, JetBrains Mono, Space Grotesk, Caveat
│   │       ├── sfx/                     # 33 royalty-free MP3 SFX (from youtube-template)
│   │       ├── music/                   # Looping ambient beds (from youtube-template/byokchat)
│   │       └── logos/                   # Curated AI/dev/Apple brand SVGs (from youtube-template)
│   │
│   └── cli/                             # @promo-kit/cli — workspace-aware scripts
│       ├── package.json
│       └── src/
│           ├── list-apps.mjs            # Discovers apps/*, versions, variants, enabled IDs
│           ├── validate.mjs             # Validates app.config.ts, static files, Remotion IDs
│           ├── build-timeline.mjs       # Unified timeline builder (script + wav/mp3 + Whisper JSON)
│           ├── render-stills.mjs        # Bundles target app + renders selected still IDs/categories
│           ├── render-video.mjs         # Bundles target app + renders selected video IDs (H.264/AAC)
│           ├── verify-assets.mjs        # Post-processes alpha/PNG size & asserts all spec rules
│           ├── package-release.mjs      # Builds structured folder layout, manifest.json & zip
│           ├── prep-recording.sh        # Pre-encodes raw screen captures -> compact H.264 (30fps, CRF 18)
│           └── scaffold-app.mjs         # Clones apps/_template into apps/<new-app>
│
├── apps/
│   ├── _template/                       # Starter blueprint for any new iOS / macOS app
│   ├── byokchat/                        # Migrated BYOKchat (iOS + macOS + promo videos)
│   │   ├── package.json                 # name: "@promo-kit/app-byokchat"
│   │   ├── tsconfig.json                # extends ../../tsconfig.base.json
│   │   ├── remotion.config.ts           # codec h264, crf 16, jpeg frame format
│   │   ├── app.config.ts                # Declarative manifest (platforms, versions, enabled assets)
│   │   ├── content/
│   │   │   ├── promo-vertical/          # script.md, timings/*.json, generated/timeline.json
│   │   │   └── demo-wide/               # script.md, timings/*.json, generated/timeline.json
│   │   ├── public/                      # ONLY BYOKchat's own raw media
│   │   │   ├── fonts/                   # Plus Jakarta Sans, Noto Sans Symbols 2
│   │   │   ├── shared/                  # Brand marks, raw icon artwork
│   │   │   ├── captures/
│   │   │   │   ├── iOS/1.8/             # Raw iPhone screenshots (+ optional <variant>/ overrides)
│   │   │   │   └── macOS/1.0/           # Raw macOS screenshots (+ optional <variant>/ overrides)
│   │   │   ├── recordings/              # Compact H.264 working clips for ios-preview, mac-preview, demo-wide (standard Git, < 20–50 MB)
│   │   │   └── voiceover/               # Normalized MP3 voiceover clips per video
│   │   └── src/
│   │       ├── index.ts                 # registerRoot(RemotionRoot)
│   │       ├── Root.tsx                 # Registers Folders & canonical Still/Composition IDs
│   │       ├── theme.ts                 # BYOKchat brand colors, typography, fonts
│   │       ├── icons/                   # AppIconMark.tsx -> icon, icon-mac
│   │       ├── screenshots/
│   │       │   ├── ios/                 # 1.4, 1.8 (default, fancy)
│   │       │   └── macos/               # 1.0 (light, dark, fancy)
│   │       ├── videos/
│   │       │   ├── ios-preview.tsx      # 886x1920 real iPhone recording wrapper
│   │       │   ├── mac-preview.tsx      # 1920x1080 real Mac recording wrapper
│   │       │   ├── promo-vertical/      # 1080x1920 hook-first vertical promo
│   │       │   └── demo-wide/           # 1920x1080 Mac + iPhone walkthrough
│   │       └── marketing/
│   │           ├── SocialCards.tsx      # social-square, social-portrait, social-wide
│   │           ├── OgImage.tsx          # og-image
│   │           └── YtThumbnail.tsx      # yt-thumbnail
│   │
│   └── spokio/                          # Migrated Spokio (macOS-first, extensible to iOS)
│       ├── package.json
│       ├── app.config.ts
│       ├── public/
│       └── src/
│
└── .github/
    ├── actions/
    │   └── setup-remotion/
    │       └── action.yml               # Composite action: Node 22, npm ci, Chromium cache, ffmpeg
    └── workflows/
        ├── ci.yml                       # PR/push: path-filtered typecheck + manifest validation
        ├── _render-stills.yml           # Reusable workflow (workflow_call)
        ├── _render-video.yml            # Reusable workflow (workflow_call)
        ├── render-stills.yml            # Manual dispatch: stills by app/version/category/variant
        ├── render-video.yml             # Manual dispatch: single or matrix-parallel videos
        ├── render-launch-kit.yml        # Manual dispatch: full app kit (stills + all videos)
        └── cleanup-prereleases.yml      # Optional manual/scheduled prerelease retention
```

### How Shared Media (`@promo-kit/media`) Works With Per-App `public/`

Remotion's `staticFile()` serves from a single `publicDir` during bundling. To avoid duplicating fonts/SFX/music into every `apps/<app>/public/`:

- **Option A (Recommended — Webpack/Remotion `publicDir` merge at bundle time or symlink/copy staging)**: `@promo-kit/cli` passes a lightweight staged/merged `publicDir` (symlinking `packages/media/assets/*` under `_shared/` alongside `apps/<app>/public/*`) or exposes a Remotion `webpackOverride` that maps `@promo-kit/media/*` assets cleanly. In Studio (`remotion.config.ts`), a small shared config helper wires the exact same resolution.
- **Result**: Shared fonts (`_shared/fonts/Inter-Variable.woff2`), SFX (`_shared/sfx/pop-in.mp3`), music (`_shared/music/bg-ambient.mp3`), and logos live in one place, while every app's `public/` stays tiny and isolated.

---

## 4. Per-App Configuration Contract (`app.config.ts`)

Each app declares what platforms, versions, variants, and assets it supports in `apps/<app>/app.config.ts`. Both `Root.tsx` and `@promo-kit/cli` read this config so nothing is duplicated between Remotion and GitHub Actions.

```ts
import type { AppPromoConfig } from "@promo-kit/core";

export const appConfig: AppPromoConfig = {
  slug: "byokchat",
  displayName: "BYOKchat",
  activeVersion: {
    iOS: "1.8",
    macOS: "1.0",
  },
  platforms: {
    iOS: true,
    iPadOS: false, // omits ipad-shot-* automatically
    macOS: true,
  },
  variants: {
    iOS: ["default", "fancy"],
    macOS: ["light", "dark", "fancy"],
    marketing: ["default"],
  },
  assets: {
    icons: ["icon", "icon-mac"],
    stills: {
      ios: { count: 9 },          // ios-shot-01 .. ios-shot-09
      macos: { count: 5 },        // mac-shot-01 .. mac-shot-05
      social: ["social-square", "social-portrait", "social-wide"],
      web: ["og-image"],
      youtube: ["yt-thumbnail"],
    },
    videos: {
      "ios-preview": { enabled: true, targetSeconds: [15, 30] },
      "mac-preview": { enabled: true, targetSeconds: [15, 30] },
      "promo-vertical": { enabled: true, timelineDir: "content/promo-vertical" },
      "demo-wide": { enabled: true, timelineDir: "content/demo-wide" },
    },
  },
};
```

### Studio Organization (`apps/<app>/src/Root.tsx`)

Inside Remotion Studio for a single app, `<Folder>` groups mirror your asset categories:

- `Icons` → `icon`, `icon-mac`
- `AppStore-iOS` → `v-1-8` → (`default`, `fancy`) → `ios-shot-01` .. `ios-shot-09`, plus `ios-preview`
- `AppStore-iPadOS` *(only when `platforms.iPadOS === true`)* → `ipad-shot-01` .. `ipad-shot-05`
- `AppStore-macOS` → `v-1-0` → (`light`, `dark`, `fancy`) → `mac-shot-01` .. `mac-shot-05`, plus `mac-preview`
- `Promo-Videos` → `promo-vertical`, `demo-wide`
- `Marketing` → `social-square`, `social-portrait`, `social-wide`, `og-image`, `yt-thumbnail`

> **ID uniqueness across versions/variants**: Active version + default variant uses the clean canonical ID (`ios-shot-01`, `mac-shot-01`). Non-default variants or archived versions append a deterministic suffix in Studio (`ios-shot-01-fancy`, `ios-shot-01-v1-4`), while the exported filename inside each variant's output folder stays canonical (`ios-shot-01.png`) so App Store uploaders / Fastlane / Deliver can consume them directly.

---

## 5. Video Production Patterns (Merging Both Reference Repos)

Different video types have different production requirements, so the monorepo supports **two video authoring patterns**:

### Pattern A: Real-Recording App Previews (`ios-preview`, `mac-preview`)
- **Goal**: Pass Apple App Store Review smoothly with crisp real UI footage.
- **Source**: Real QuickTime / Simulator / iPhone screen recordings pre-encoded via `packages/cli/src/prep-recording.sh` (H.264 CRF 18, 30fps, target resolution, faststart — typically 3–15 MB) and stored in standard Git under `apps/<app>/public/recordings/`.
- **Composition**: Uses `<AppPreviewVideo>` from `@promo-kit/core` (`<OffthreadVideo>` + trim segments + optional subtle callout labels + subtle background music or silent AAC floor).
- **Encoding**: Strictly `30 fps`, H.264 `yuv420p`, AAC 48 kHz stereo, duration clamped/verified within `15.0s–30.0s`.

### Pattern B: Narrative Promo & Demo Videos (`promo-vertical`, `demo-wide`)
- **Goal**: High-converting launch videos combining recreated animated React UI (from `remotion-byokchat-promo`), real recordings, voiceover, captions, SFX, and ducked music (from `remotion-youtube-template`).
- **Pipeline**:
  1. Write `content/<video>/script.md` (one paragraph per scene/chapter) + `video.config.json`.
  2. Generate voiceover via Kokoro / Chatterbox + Whisper word timings (`mycli remotion sync` or local TTS script).
  3. Normalize loudness (`-14` to `-16 LUFS`) to MP3/WAV under `public/voiceover/<video>/`.
  4. Run `@promo-kit/cli` `build-timeline` → generates `content/<video>/generated/timeline.json` (plus `.srt` subtitles).
  5. Author scenes using `wordFrame()` for beat-synced animations, `<Sfx name="..." />` for sound design, `<BackgroundMusic />` with automatic ducking under voiceover, and `computeLayout()` / `<UIFrame />` for clean framing (keeping `promo-vertical` safe from TikTok/Reels/Shorts top ~150px and bottom ~370px overlays).

---

## 6. Post-Processing & Verification Pipeline (`verify-assets.mjs`)

Every CI render runs `verify-assets.mjs` before creating a GitHub prerelease:

1. **App Store PNG Alpha Stripping & Assertion**
   - For `ios-shot-*`, `ipad-shot-*`, `mac-shot-*`, and `icon`: run `ffmpeg -y -i in.png -pix_fmt rgb24 out.png` (or `sharp().flatten({ background }).png()`).
   - Verify via `ffprobe` / PNG header inspection that color type has **no alpha channel** (RGB, not RGBA).
2. **YouTube Thumbnail Size Budget**
   - For `yt-thumbnail.png`: if > 2 MB, optimize via lossless/near-lossless PNG compression (`oxipng` / `pngquant --quality=85-98`); fail the workflow if still `>= 2,097,152` bytes.
3. **Exact Resolution Check**
   - Assert every rendered still and video matches the exact `width × height` in `catalog.ts`.
4. **Video Codec & App Preview Compliance (`ffprobe`)**
   - Assert video codec is `h264`, pixel format is `yuv420p`, frame rate is `30/1`.
   - Assert audio stream exists and codec is `aac` (required by App Store Connect).
   - For `ios-preview` and `mac-preview`: assert `15.0 <= duration <= 30.0` seconds.
5. **Release Bundle Packaging (`package-release.mjs`)**
   - Outputs both a clean directory zip (`<app>_<scope>_<version>.zip`) and flat/prefixed individual files for direct browsing, plus a `manifest.json` recording SHA, dimensions, durations, and byte sizes.

```text
<app>-launch-kit-<version>.zip
├── manifest.json
├── icons/
│   ├── icon.png
│   └── icon-mac.png
├── app-store/
│   ├── ios/
│   │   ├── default/ios-shot-01.png ...
│   │   ├── fancy/ios-shot-01.png ...
│   │   └── ios-preview.mp4
│   ├── ipad/                      # only when supportsIpad
│   │   └── ipad-shot-01.png ...
│   └── macos/
│       ├── light/mac-shot-01.png ...
│       ├── dark/mac-shot-01.png ...
│       └── mac-preview.mp4
├── promo/
│   ├── promo-vertical.mp4
│   ├── promo-vertical.srt
│   ├── demo-wide.mp4
│   └── demo-wide.srt
├── social/
│   ├── social-square.png
│   ├── social-portrait.png
│   └── social-wide.png
├── web/
│   └── og-image.png
└── youtube/
    └── yt-thumbnail.png
```

---

## 7. GitHub Actions Workflows Architecture

Because local builds/renders are avoided and CI handles compilation, verification, and rendering, workflows are split by **speed, cost, and blast radius**, while preserving the `remotion-build-` prerelease tag prefix so `mycli remotion download` continues working seamlessly.

### Workflow Overview

| Workflow File | Trigger | Runs Chromium? | Purpose | Typical Runtime |
|---|---|---|---|---|
| `.github/actions/setup-remotion/action.yml` | Composite action | Optional | Node 22 + `npm ci` + cached Remotion browser + `ffmpeg` | Shared |
| `.github/workflows/ci.yml` | `push`, `pull_request` | No | Fast typecheck (`tsc --noEmit`), config/asset validation, timeline freshness check | ~30–60 s |
| `.github/workflows/_render-stills.yml` | `workflow_call` | Yes | Reusable still renderer + alpha-strip + `<2MB` check + artifact upload | ~1–2 min |
| `.github/workflows/_render-video.yml` | `workflow_call` | Yes | Reusable single-video renderer + `ffprobe` spec check + artifact upload | ~2–8 min |
| `.github/workflows/render-stills.yml` | `workflow_dispatch` | Yes | Manual trigger to render stills (all or specific category/variant) & publish prerelease | ~1–3 min |
| `.github/workflows/render-video.yml` | `workflow_dispatch` | Yes | Manual trigger to render 1 video or matrix-fan-out all videos & publish prerelease | ~3–10 min |
| `.github/workflows/render-launch-kit.yml` | `workflow_dispatch` | Yes | Full release kit: runs stills + every enabled video in parallel, merges into 1 prerelease | ~5–10 min |
| `.github/workflows/cleanup-prereleases.yml` | `workflow_dispatch` / weekly cron | No | Prunes old `remotion-build-*` prereleases (keeps latest N per app) | ~15 s |

### Detailed Design of Each Workflow

#### 1. Composite Action: `.github/actions/setup-remotion/action.yml`
Eliminates boilerplate across every render workflow:
- Inputs: `install-browser` (`true` / `false`), `install-media-tools` (`true` / `false` for `ffmpeg`/`oxipng`).
- Sets up Node 22 with `cache: npm`.
- Runs `npm ci` (with retry on transient registry errors, matching `remotion-youtube-template`).
- Caches Remotion's headless Chrome (`~/.cache/remotion` or `node_modules/.remotion`) keyed by `@remotion/renderer` version from `package-lock.json`, then runs `npx remotion browser ensure`.

#### 2. Fast PR/Push Validation: `ci.yml`
- Runs on `pull_request` and pushes to `main`.
- Uses workspace/path detection (`dorny/paths-filter` or a tiny Node script):
  - If `packages/**` changed → typecheck & validate **all** apps.
  - If only `apps/<app>/**` changed → typecheck & validate **only** `<app>`.
- Checks:
  - `tsc --noEmit` per affected workspace
  - `validate.mjs --app <app>`: verifies `app.config.ts`, checks every referenced raw capture/recording/voiceover exists in `public/`, ensures no duplicate Remotion IDs, checks `timeline.json` matches `script.md` paragraph count, and enforces media size guardrails (warn `> 20 MB`, fail `> 50 MB`).
- **No Chromium download, no rendering** — fast feedback on every commit.

#### 3. Still Rendering: `render-stills.yml` (backed by `_render-stills.yml`)
- **Manual `workflow_dispatch` inputs (all `choice` — zero free-text inputs)**:
  - `app`: `choice` (`byokchat`, `spokio`, ...)
  - `target`: `choice` (`all-stills`, `icons`, `app-store-ios`, `app-store-ipad`, `app-store-macos`, `social`, `web`, `youtube`, plus registered individual still IDs: `icon`, `icon-mac`, `social-square`, `social-portrait`, `social-wide`, `og-image`, `yt-thumbnail`)
  - `version`: `choice` (`active`, `1.8`, `1.4`, `1.14`, `1.0`) — `active` resolves from `app.config.json`
  - `variant`: `choice` (`all`, `default`, `light`, `dark`, `fancy`)
  - `format`: `choice` (`png`, `jpeg`)
  - Any new app, version, variant, or material ID must be registered in the workflow `choice` options; `ci.yml` (`validate.mjs`) enforces parity automatically.
- **Steps**:
  1. Validate inputs & resolve active version/targets.
  2. Typecheck target app + `@promo-kit/core`.
  3. Render selected stills via `packages/cli/src/render-stills.mjs`.
  4. Run `verify-assets.mjs` (strips alpha on App Store PNGs, optimizes `yt-thumbnail.png` `< 2 MB`, verifies exact dimensions).
  5. Package zip + publish GitHub prerelease:
     - Tag: `remotion-build-<app>-stills-<category>-<run_id>-<attempt>`
     - Concurrency group: `render-stills-${{ inputs.app }}-${{ inputs.category }}-${{ inputs.variant }}` (allows parallel renders for different apps/categories!).

#### 4. Video Rendering: `render-video.yml` (backed by `_render-video.yml`)
- **Manual `workflow_dispatch` inputs**:
  - `app`: `choice` (`byokchat`, `spokio`, ...)
  - `target`: choice (`all-videos`, `ios-preview`, `mac-preview`, `promo-vertical`, `demo-wide`)
  - `quality`: choice (`standard` [CRF 18], `high` [CRF 16], `draft` [CRF 24, 50% scale optional])
  - `captions`: choice (`auto`, `on`, `off`)
- **Job topology (Matrix Fan-Out)**:
  - **Job 1 (`plan`)**: Reads `apps/<app>/app.config.ts` and emits a JSON matrix of enabled video IDs matching `inputs.target` (e.g. `["ios-preview", "mac-preview", "promo-vertical", "demo-wide"]`). Runs in ~15s with no browser.
  - **Job 2 (`render`, `strategy.matrix.video`)**: Runs each video in parallel on its own `ubuntu-latest` runner! (Prevents serial 30-minute runs and lets each video use full CPU cores.)
    - Runs `build-timeline.mjs` if the video has a `timelineDir`.
    - Renders H.264 MP4 + exports `.srt` if timeline exists.
    - Runs `verify-assets.mjs` (`ffprobe` codec/fps/audio/duration/dimension checks).
    - Uploads artifact `video-<id>`.
  - **Job 3 (`publish`, `needs: render`)**: Downloads all matrix artifacts, verifies non-empty & `< 2 GiB`, and creates one GitHub prerelease tagged `remotion-build-<app>-video-<target>-<run_id>-<attempt>`.

#### 5. Full Launch Kit Orchestrator: `render-launch-kit.yml`
- **Manual `workflow_dispatch` inputs**: `app`, `version` (optional), `variant` (`all` or specific), `include_videos` (`true`/`false`).
- **Job topology**:
  - `plan`: Validates app config and outputs enabled video matrix.
  - `stills`: Calls `./.github/workflows/_render-stills.yml` with `category: all-stills`.
  - `videos`: Calls `./.github/workflows/_render-video.yml` in parallel for each enabled video in matrix (skipped if `include_videos == false`).
  - `release` (`needs: [stills, videos]`): Downloads all artifacts, assembles the canonical Launch Kit folder tree + `manifest.json` + `<app>-launch-kit-<version>.zip`, and creates a single GitHub prerelease tagged `remotion-build-<app>-launch-<version>-<run_id>-<attempt>`.
- **Why this rocks**: One click before submitting a release to App Store Connect gives you every icon, iPhone/iPad/Mac screenshot, App Preview video, social card, OG image, YouTube thumbnail, and promo video — all spec-verified and downloadable via `mycli remotion download`.

#### 6. Optional Retention: `cleanup-prereleases.yml`
- Manual or weekly cron (`0 3 * * 0`) that keeps the latest `N` (e.g. 10) `remotion-build-*` prereleases per app and deletes older build prereleases + tags so GitHub Releases stays clean across many apps.

---

## 8. Phased Migration Plan

This migration preserves every existing `BYOKchat` and `Spokio` screenshot target while expanding smoothly to the full asset kit.

### Phase 0 — Monorepo & Toolchain Foundation
- Convert root `package.json` to plain npm workspaces (`"workspaces": ["packages/*", "apps/*"]`).
- Add `tsconfig.base.json` and align dependencies across workspaces (`remotion@4.0.545`, `@remotion/cli@4.0.545`, `@remotion/bundler@4.0.545`, `@remotion/renderer@4.0.545`, `react@^19`, `typescript@^5.6`).
- Add `packages/cli/src/prep-recording.sh` (`ffmpeg` helper to trim/scale raw captures to compact H.264 clips for standard Git) and media size guardrails in `validate.mjs` (no Git LFS).

### Phase 1 — Shared Packages (`@promo-kit/core`, `@promo-kit/media`, `@promo-kit/cli`)
- Move existing `src/shared/*` (`types.ts`, `presets.ts`, `ids.ts`, `assets.ts`, `fonts.ts`, `Background.tsx`, `ThumbnailBackground.tsx`) into `packages/core`.
- Add `catalog.ts` with all 14 canonical asset definitions and validation rules.
- Port battle-tested video modules into `packages/core`:
  - From `remotion-byokchat-promo`: `layout/responsive.ts`, `layout/UIFrame.tsx`, `motion/anim.tsx`.
  - From `remotion-youtube-template`: `layout/Stage.tsx`, `audio/timeline.ts` (`wordFrame()`), `audio/audio.tsx` (`<Sfx />`, `<BackgroundMusic />`, `<VoiceoverTrack />`), `motion/captions.tsx`.
- Populate `packages/media/assets/` with shared fonts (`public/fonts/`), 33 SFX, ambient music, and brand logos from `remotion-youtube-template`.
- Build `@promo-kit/cli` scripts (`list-apps`, `validate`, `build-timeline`, `render-stills`, `render-video`, `verify-assets`, `package-release`, `scaffold-app`).

### Phase 2 — Migrate Existing Apps (`byokchat` & `spokio`)
- Move `src/apps/BYOKchat` + `public/apps/BYOKchat` → `apps/byokchat/` with `app.config.ts` and dedicated `src/Root.tsx`.
- Move `src/apps/Spokio` + `public/apps/Spokio` → `apps/spokio/` with `app.config.ts` and dedicated `src/Root.tsx`.
- Optionally port `remotion-byokchat-promo` scenes into `apps/byokchat/src/videos/promo-vertical` and `demo-wide` so BYOKchat becomes the golden reference app for every asset type.

### Phase 3 — New Asset Templates & App Scaffolder
- Implement reusable base templates in `@promo-kit/core/src/templates/`:
  - `<MacIconFrame />` (824×824 squircle + drop shadow) for `icon-mac`
  - `<IphoneFrame />`, `<IpadFrame />`, `<MacWindowFrame />`
  - `<AppPreviewVideo />` for `ios-preview` & `mac-preview`
  - `<SocialCardTemplate />`, `<OgImageTemplate />`, `<YtThumbnailTemplate />`
- Create `apps/_template/` so adding a new app takes one command (`scaffold-app`) + dropping raw screenshots/recordings.

### Phase 4 — Modular GitHub Actions Workflows
- Add `.github/actions/setup-remotion/action.yml`.
- Add `ci.yml`, `_render-stills.yml`, `_render-video.yml`, `render-stills.yml`, `render-video.yml`, and `render-launch-kit.yml`.
- Deprecate/replace the legacy single-purpose `.github/workflows/render.yml` once `render-stills.yml` is verified in CI.

---

## 9. Implemented Decisions

- **No Git LFS** (≤ 3 active apps): Pre-encoded H.264 working clips (`prep-recording.sh`) and normalized audio live in standard Git, guarded by `validate.mjs` (warn `> 20 MB`, fail `> 50 MB`).
- **Zero free-text workflow inputs**: Every manual dispatch input across `render-stills.yml`, `render-video.yml`, and `render-launch-kit.yml` uses registered `choice` or `boolean` options, enforced by `validate.mjs` in `ci.yml`.
- **Legacy `render.yml` replaced**: Replaced directly by the modular workflow suite (`ci.yml`, `_render-stills.yml`, `_render-video.yml`, `render-stills.yml`, `render-video.yml`, `render-launch-kit.yml`).
- **Reference promo folded into `apps/byokchat`**: `remotion-byokchat-promo` scenes, audio, voiceover, and timeline are integrated into `apps/byokchat/src/videos/promo/` backing `promo-vertical` and `demo-wide`.
- **JSON app manifest (`app.config.json`)**: Readable by both plain Node.js CLI scripts (zero transpiler overhead) and strict TypeScript via `resolveJsonModule`.
