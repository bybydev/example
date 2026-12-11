# Social Launch Kit Guide (Optional — Step 8 Only)

> **Optional step:** Only read and execute this guide when the user **explicitly asks** for social stills, vertical Shorts, or social launch copy. Do not touch `content/social-assets.json`, `content/social-launch.md`, or `src/social/shorts/` during Steps 0–7.

---

## 1. Checkpoint First

Before building portrait scenes, propose and confirm with the human which **2–3 standout moments** from `src/generated/timeline.json` should become vertical 9:16 Shorts and 16:9 diagram stills.

---

## 2. Configuration & Rendering Pipeline

- Configure stills and Shorts in `content/social-assets.json` (each referencing a valid `chapterId`, `paragraph` / `paragraphs`, hook lines, and semantic tone).
- Rendered via `scripts/render-social.mjs` when dispatching `.github/workflows/render.yml` with `composition: SocialOnly` or `Full`.
- Keep dynamic `remotion still` calls inside `scripts/render-social.mjs` (never inline in `.github/workflows/render.yml`) so `mycli remotion doctor` stays clean.

---

## 3. Remotion Implementation Rules

- **Social stills (`src/social/SocialStill.tsx`):**
  - Register in `src/Root.tsx` as 1-frame `<Composition>` at `fps={timeline.fps}` using `<Sequence from={-targetFrame} durationInFrames={chapter.durationInFrames} layout="none">`.
  - **Never** use `<Still>` + `<Freeze>` — `<Still>` forces `fps = 1` and evaluates frame `0`, producing blank stills.
- **Native portrait Shorts (`src/social/ShortFrame.tsx`, `src/social/SocialShort.tsx`, `src/social/shorts/`):**
  - Build **bespoke `1080×1920` portrait-first layouts** reusing only the voiceover MP3 + Whisper `cueFrame()` word timings from `src/generated/timeline.json` (never shrink a 16:9 landscape chapter into a small box).
  - Register each Short in `SHORT_SCENES` inside `src/social/SocialShort.tsx`.
  - Keep captions near the bottom via `ShortFrame.tsx` (`<BeautifulCaptions />`) with clean medium weight and subtle spoken-word highlighting.
- **Short audio & TypeScript safety:**
  - **Never** pass `startFrom={startGlobal}` to `<BackgroundMusic />` when `startGlobal` can exceed `bg-ambient.mp3` length (causes Remotion `<Loop>` negative `durationInFrames` crash — start at `0` instead).
  - Type `SHORT_SCENES` as `Record<string, React.FC<PortraitShortSceneProps> | undefined>` to avoid `TS2774`.

---

## 4. Launch Copy (`content/social-launch.md`) & Verification

- Complete `content/social-launch.md` with ready-to-paste copy:
  - X post + mini-thread
  - LinkedIn post
  - **Full YouTube Shorts Studio metadata** (`#Shorts` title, best thumbnail second, description, comma-separated tags under 500 chars, Related Video link, pinned comment)
  - Reddit / dev community post
  - YouTube Community poll
  - 72-hour launch cadence
- Re-run `mycli remotion doctor` (must exit with 0 errors) and commit.
