---
name: promo-video
description: >-
  Use this skill when creating, editing, or configuring App Store Preview videos (`ios-preview`,
  `mac-preview`) or narrative promo/demo/YouTube/shorts videos (`promo`, `demo`, `youtube`,
  `shorts`, etc.) with standard formats (`portrait`, `landscape`, `square`) in `apps/<slug>/`.
---

# App Preview & Promo Video Runbook

App Store Preview videos and marketing promo videos follow **strictly different rules**. Identify which type you are editing before writing code.

## 1. Read Canonical Truth First
1. Read `apps/<slug>/APP.md` (verified claims, pricing, platform scope, and "Never Say" rules).
2. Read `apps/<slug>/app.config.json` (`videos` block).

## 2. Type A — App Store Previews (`ios-preview`, `mac-preview`)
Apple App Store Connect enforces strict rules (checked in CI by `verify-assets.mjs`):
- **`ios-preview`**: `886 × 1920`, **15.0–30.0 s** (target 18–28 s), `30 fps`, H.264 `yuv420p`, **AAC audio track required** (silent MP4s are rejected).
- **`mac-preview`**: `1920 × 1080`, **15.0–30.0 s** (target 18–28 s), `30 fps`, H.264 `yuv420p`, **AAC audio track required**.
- **Real footage only**: Must show real screen recordings via `<AppPreviewVideo>` / `<OffthreadVideo>` — never fake/recreated UI mockups.

### Steps
1. Source clip must be pre-encoded into compact H.264 (`< 20 MiB` recommended, `< 50 MiB` hard limit; no Git LFS) at `apps/<slug>/public/recordings/<id>.mp4` using `packages/cli/src/prep-recording.sh` (do not run heavy `ffmpeg` on weak local hardware).
2. Register with `createVideoTarget({ id: "ios-preview" | "mac-preview", component: AppPreviewVideo, durationInFrames, fps: 30, props })` in `apps/<slug>/src/Root.tsx` (`durationInFrames` strictly between `450` and `900`).
3. Set `videos["<id>"].enabled = true` in `apps/<slug>/app.config.json`.
4. Run `node packages/cli/src/sync-workflows.mjs`.

## 3. Type B — Narrative Promo / Demo / YouTube / Shorts Videos (`promo`, `demo`, `youtube`, `shorts`, ...)
- Use a descriptive lowercase hyphenated video ID (`promo`, `demo`, `youtube`, `shorts`, etc.) and declare supported standard `formats` in `apps/<slug>/app.config.json` (`portrait` `1080×1920`, `landscape` `1920×1080`, `square` `1080×1080`) — never specify manual pixel dimensions.
- Decide whether burned-in captions are on or off directly inside the video component / `Root.tsx` props (captions are not a GitHub workflow input).
- Keep format handling **opaque from the outside**: register one `Video.tsx` component per video ID in `Root.tsx` and declare its supported `formats` in `app.config.json`. Internally, use either **one responsive composition** or **dedicated per-format compositions** (`formats/landscape.tsx`, `formats/portrait.tsx`, `formats/square.tsx` sharing `data.ts`, `theme.ts`, and `components.tsx`, as in `apps/byokchat/src/videos/ios18/`) based on what the user asks for. On **`portrait` (9:16)**, use balanced margins (~64–96 px) that fill the full `1080×1920` canvas cleanly (only reserve extra top/bottom overlay clearance if explicitly authoring a Shorts/TikTok/Reels-overlay cut).
- May combine recreated animated React UI (see `apps/byokchat/src/videos/ios18/` as reference), real clips (`<OffthreadVideo>`), real screenshots, voiceover, `<SharedSfx>`, ducked `<BackgroundMusic>`, and word-highlighted captions.

### Film Craft Rules (Not an App Store Slideshow)
- **Treat App Store screenshots as visual & feature reference, never as a copy/layout template**: Do not stamp repetitive static screenshot chrome (eyebrow pill + headline + 2-line marketing paragraph + 4 feature chips) onto every beat.
- **Write original, fluid story copy**: Open with a real hook/tension, introduce fresh punchy lines (often 2–6 words) where they add rhythm, and let UI/motion speak when text isn't needed.
- **Vary visual texture across beats**: Alternate between pure kinetic typography, pure live recreated UI (where live motion matters: typing, toggles, rolling counters), pure real screenshots (to prove shipping authenticity), and full-canvas atmosphere shifts.
- **Never duplicate the same UI twice in one frame**: Avoid placing a phone showing a list/chart right next to a recreated copy of the exact same list/chart.

### Voiceover & Timeline Pattern
1. Keep script & scene timing config under `apps/<slug>/content/<video>/` (`script.txt`, `scenes.json`, `timeline.json`).
2. Store normalized voiceover clips under `apps/<slug>/public/voiceover/` (optionally generated via `mycli` TTS/Whisper — drop `.wav`/`.mp3` + Whisper `.json` sidecars there).
3. Rebuild `timeline.json` and `subtitles.srt` after voiceover/script edits:
   ```bash
   node packages/cli/src/build-timeline.mjs --app <slug> --content-dir content/<video>
   ```
4. Sync visual beats to spoken words with `wordFrame()` from `@promo-kit/core`.
5. Run `node packages/cli/src/sync-workflows.mjs` whenever adding a new video ID so it appears in `render-videos.yml`.

### Hard Determinism Rules
- Drive all animation from `useCurrentFrame()`, `spring()`, and `interpolate()`.
- Never use `Math.random()`, `requestAnimationFrame`, CSS `transition`/`animation`, raw `<img>`, or raw `<video>`.
- Use `<SharedSfx name="..." from={...} />` and `<BackgroundMusic src="_shared/music/bg-ambient.mp3" ... />` from `@promo-kit/core` for shared audio.

## 4. Verification Gate (Required Before Finishing)
Never run `remotion render` locally. Run these lightweight checks and fix every error:
```bash
node packages/cli/src/sync-workflows.mjs --check
node packages/cli/src/validate.mjs --app <slug>
node packages/cli/src/validate.mjs --check-video --app <slug> --video <video-id> --format <portrait|landscape|square|all>
./node_modules/.bin/tsc -p apps/<slug>/tsconfig.json --noEmit
```
