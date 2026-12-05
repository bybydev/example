# Video Production Workflow

Follow Steps 1 → 8 in order. Both human and AI can check off items (`- [x]`) as each pass condition is met.

---

## Progress Checklist

- [ ] **Step 1:** Plan & write storyboard with voiceover & ASCII wireframes (`content/storyboard.md`) — *Both (AI must wait for human approval before Step 2)*
- [ ] **Step 2:** Configure video (`video.config.json`) & extract TTS-friendly narration (`content/voiceover.md`) — *Both*
- [ ] **Step 3:** Sync voiceover, Whisper timings, timeline & SRT (`mycli remotion sync`) — *Both (AI must ask permission first)*
- [ ] **Step 4:** Implement chapter visuals, diagrams & SFX (`src/chapters/`) — *AI (Human review)*
- [ ] **Step 5:** Design YouTube thumbnail (`src/Thumbnail.tsx`) — *Both*
- [ ] **Step 6:** Finalize YouTube publishing metadata (`content/youtube-metadata.md`) — *Both*
- [ ] **Step 7:** Run preflight health check (`mycli remotion doctor`) & commit — *Both*
- [ ] **Step 8:** Prepare social launch kit — Remotion stills, native portrait Shorts & copy (`content/social-assets.json`, `content/social-launch.md`, `src/social/`) — *Both*

---

## Step-by-Step Guide

### Step 1 — Plan & Write Storyboard
- **Owner:** Both (AI + Human) — **AI must wait for explicit human permission before moving to Step 2 (`content/voiceover.md`)**
- **Pre-Step-1 Brief (align first if not already provided):** Default video length is **10–15 minutes** (~1,750–2,625 words — no need to ask unless the user wants something different). Focus clarifying questions on audience/depth, must-cover pillars vs. what to keep brief, and the opening hook angle. *(Tip for developer/tooling explainers: pairing conceptual chapters with a tight 4-step "Build Your First X" chapter and/or a "Popular Open-Source Repos" showcase right before Portability & Security creates a strong practical arc.)*
- **Instruction:**
  - Draft and refine `content/storyboard.md` collaboratively across as many rounds as needed until satisfied.
  - Define the video's target length (rule of thumb: **~175 words per finished minute** including clip/chapter padding) with a **Per-Chapter Word Budget Summary** table, audience, chapter breakdown, **drafted voiceover paragraph per beat** (so narration, pacing, and visuals are reviewed together as one source of truth), visual layout per beat (explicitly distinguishing **full-canvas busy illustration beats** with no top title chrome from **spacious thesis/checklist beats** with a concise single-line title), **16:9 ASCII layout wireframes** showing exact spatial composition for key scenes/archetypes, semantic color coding (`cyan`, `amber`, `emerald`, `rose`), planned **unique** single-word unhyphenated spoken cues for `cueFrame()` (avoiding spelled-out decimals, number ranges, or homophones like `sign`/`sine`), and intended SFX from `public/sfx/README.md`.
  - The Spokio brand sting is **enabled by default after `01-hook`** via `video.config.json → brandSting`. **Aim for 25–45 seconds (~70–120 spoken words) and keep `01-hook` under 60 seconds** so the sting lands early, and add a `> **Brand sting**` marker line between `01-hook` and the next chapter in `content/storyboard.md`. Do **not** draft any voiceover or bridge line for the sting (it is a silent timeline window).
  - Keep narration evergreen: never mention the video's length/runtime in the script (e.g., "in the next five minutes") and never tease or suggest a specific next video in a series at the end — both are dynamic and unstable. Instead, after the recap, close by asking viewers to like, subscribe, and leave a comment, thanking them for watching, and signing off with "see you in the next one."
  - Optionally run `mycli remotion doctor --storyboard` to verify word budget and cue uniqueness before human review.
- **Input:** Video topic, research notes, target audience, and desired pacing.
- **Output:** Approved `content/storyboard.md`.
- **Pass condition:**
  - [ ] Every chapter has clear goals, drafted voiceover text per beat, varied full-canvas visual beats (with 16:9 ASCII layout wireframes for key beats/archetypes, not repetitive slide decks), and cue/SFX notes.
  - [ ] Hook chapter (`01-hook`) is tight before the brand sting — target 25–45s (~70–120 words) and under 60 seconds (checked by `mycli remotion doctor --storyboard`).
  - [ ] Human explicitly approves `content/storyboard.md` to proceed to Step 2.

### Step 2 — Configure Video & Extract TTS-Friendly Narration Script
- **Owner:** Both (AI + Human)
- **Instruction:**
  - Update `video.config.json` with your video's `slug`, `title`, and `chapters` list (`id`, `title`, and 1-based `paragraphs` mapping matching the approved storyboard).
  - **Derive and extract `content/voiceover.md` directly from the approved voiceover paragraphs in `content/storyboard.md`**, formatted with **one paragraph separated by a blank line** (each paragraph becomes one audio clip and one Whisper timing sidecar). Make light Chatterbox/TTS-friendly adjustments during extraction as needed: keep sentences concise (~15–22 words) and paragraphs ~80–100 words, replace em-dashes (`—`) and semicolons (`;`) with commas/periods, avoid **doubled hyphenated words** (`matrix-matrix`, `back-to-back`, `step-by-step`), **word-root echoes** (`runs a dry run`), **identical consecutive sentence starters** (`With a ... With a ...`), and echoed phrases inside one paragraph (Chatterbox can stutter/loop on them), space PascalCase terms (`PagedAttention` → `Paged Attention`), **never recite every item in a long on-screen list** (name 2–3 representative examples out loud and let the visuals display the rest), avoid raw file extensions, slashes, ALL-CAPS words, awkward comparatives (e.g., `cleverer`), dense currency phrasing near cues, or math symbols in spoken prose (display exact code/filenames visually on screen instead), while preserving paragraph order and planned unique `cueFrame()` words (anchoring on ordinary English nouns/verbs rather than ALL-CAPS acronyms, brand names, or scale words like `thousand`).
  - Optionally add custom chapter images/SVGs under `public/assets/<chapter-id>/` or swap the background music track in `public/music/bg-ambient.mp3` (see `public/music/README.md`).
- **Input:** Approved `content/storyboard.md` and optional custom media assets.
- **Output:** Updated `video.config.json` and extracted, TTS-ready `content/voiceover.md` (plus optional files in `public/assets/` or `public/music/`).
- **Pass condition:**
  - [ ] Every chapter in `video.config.json` has a unique kebab-case `id` and contiguous 1-based `paragraphs` with no gaps or overlaps.
  - [ ] Paragraph count in `content/voiceover.md` exactly matches the total paragraphs referenced in `video.config.json`, stays aligned with `content/storyboard.md`, and contains all planned `cueFrame()` words in sequential order.
  - [ ] `brandSting` in `video.config.json` matches the storyboard marker (or is explicitly disabled with `"enabled": false`).

### Step 3 — Sync Voiceover, Whisper Timings, Timeline & SRT
- **Owner:** Both (AI + Human) — **AI must ask the human for permission before running** *(uses a Colab GPU session)*
- **Instruction:**
  - Run the end-to-end audio + alignment pipeline in a single Colab GPU session (uses the default voice configured in `~/.mycli/.env`):
    ```bash
    mycli remotion sync
    ```
  - *(Pass `--voice /path/to/voice.wav` only if overriding the configured voice, or run partial stages with `--only normalize,timeline`, `--from timings`, or `mycli remotion timeline`.)*
- **Input:** `video.config.json`, `content/voiceover.md`, and configured voice in `~/.mycli/.env`.
- **Output:**
  - Normalized `-14 LUFS` MP3 clips in `public/voiceover/*.mp3`
  - Whisper word-timing sidecars in `content/timings/*.json` + `content/timings/alignment_report.txt`
  - Generated timeline in `src/generated/timeline.json` *(never edit by hand)*
  - Publishing tracks `content/subtitles.srt` and `content/youtube-chapters.txt`
- **Pass condition:**
  - [ ] Every paragraph in `content/voiceover.md` has a non-empty MP3 and JSON sidecar.
  - [ ] `content/timings/alignment_report.txt` reports `RESULT: PASS` with **no multi-word `extra words heard` TTS stutter loops** (benign numeric comma splits like `,000` are fine; `mycli remotion doctor` flags real stutter echoes automatically), and `src/generated/timeline.json` has `timingSource: "whisper"` for all clips with non-zero `totalFrames`.
  - [ ] `content/subtitles.srt` and `content/youtube-chapters.txt` are populated.

### Step 4 — Implement Chapter Visuals, Diagrams & SFX
- **Owner:** AI (reviewed by Human)
- **Instruction:**
  - **Treat starter chapters and `src/ui/` primitives as a toolkit & minimal demo, NOT a fixed layout mold.** Never blindly clone the starter card/grid pattern across every beat — design bespoke SVGs, custom layouts, animations, and pacing tailored specifically to this video's topic and approved storyboard.
  - **Use boxes sparingly & leave breathing room:** Feel free to lay diagrams, SVGs, equations, charts, and hero numbers directly on `<Stage>`'s open canvas rather than wrapping every section in a `<Card>` or trying to fill all empty space. Use cards where grouping helps, and keep each beat airy and easy to scan.
  - Implement one folder per chapter under `src/chapters/<id>/index.tsx`, register every chapter ID in `src/chapters/index.ts`, and delete any unused starter chapter folders (e.g. `src/chapters/02-main-point/`) once replaced.
  - Follow `content/storyboard.md` and reuse shared building blocks:
    - Tokens & bundled fonts: `src/theme/tokens.ts` (`TOKENS.fonts.sans/mono/display/handwritten`, `YOUTUBE_SAFE_ZONES`) and `public/fonts/README.md`
    - Layout & UI: `src/ui/Stage.tsx`, `src/ui/primitives.tsx` (`SceneBeat`, `Card`, `Pill`, `SectionTitle`, `DataChip`, `MeterBar`, `AnimatedNumber`, `StatCallout`, `GaugeRing`, `StackedBar`, `StepperBar`), `src/ui/OutroScene.tsx` (`showEndScreenGuides`)
    - Diagrams: `src/ui/diagrams.tsx` (`NodeBox`, `CodePanel`, `CheckRow`, `SvgLink`, `SvgPacket`, `SvgPathDraw`)
    - Timing & motion: `src/ui/motion.ts` (`clipRange`, `cueFrame`, `sceneWindow`, `fadeIn`, `progressBetween`, `springAt`, `slideUpStyle`, `stagger`, `pulse`)
    - Audio & SFX: `src/lib/audio.tsx` (`<Sfx name="..." from={cueFrame(...)} />`, `<BackgroundMusic />`) and `public/sfx/README.md`
  - Keep `src/Video.tsx` wired with `<BackgroundMusic />`, `<BrandStingLayer />`, `<VoiceoverTrack />`, and `<CaptionsOverlay />` (captions stay off by default in favor of `content/subtitles.srt`). **Never** mount `<BrandSting />` manually inside any chapter; make sure `brandSting.afterChapter` ends on a calm `{ keepAtEnd: true }` beat and skip transition whoosh/swish SFX on the boundary into the next chapter.
- **Input:** `content/storyboard.md`, `src/generated/timeline.json`, `public/sfx/README.md`, `public/fonts/README.md`.
- **Output:** Implemented `src/chapters/<id>/index.tsx` files and updated `src/chapters/index.ts` (plus `src/Video.tsx` / `src/Root.tsx` if adjusting `musicVolume` or `showCaptions`).
- **Pass condition:**
  - [ ] Every chapter in `video.config.json` is mapped in `src/chapters/index.ts`.
  - [ ] Key animations and `<Sfx>` triggers are anchored via `cueFrame()`/`wordFrame()` (not arbitrary magic frames), with primary framing cards revealed early (no long empty-screen delays) and `{ keepAtEnd: true }` on each chapter's final beat.
  - [ ] Visuals use `<Stage>` transient chapter badges (no permanent header/legend chrome squeezing illustrations), omit `<SectionTitle>` on busy diagram beats, leave comfortable breathing room (using boxes selectively rather than boxing everything), and fit cleanly within `1920×1080` safe margins.
  - [ ] All referenced SFX/asset paths exist in `public/` and long SFX are trimmed/balanced.

### Step 5 — Design YouTube Thumbnail
- **Owner:** Both (AI + Human)
- **Instruction:**
  - Customize `src/Thumbnail.tsx` (`1280×720` `<Still id="Thumbnail" />`) with a bold 3–5 word headline (`TOKENS.fonts.display`) and a high-contrast focal visual.
  - Keep the bottom-right corner clear so YouTube's duration badge does not cover key text or visuals.
- **Input:** Video title, visual hook concept, `src/theme/tokens.ts`.
- **Output:** Updated `src/Thumbnail.tsx`.
- **Pass condition:**
  - [ ] Headline is readable at small mobile sizes and matches the video's semantic palette.
  - [ ] Bottom-right timestamp zone is unobstructed.

### Step 6 — Finalize YouTube Publishing Metadata
- **Owner:** Both (AI + Human)
- **Instruction:**
  - Complete `content/youtube-metadata.md` with the primary title, A/B title ideas, copy-paste description, exact chapter timestamps copied from `content/youtube-chapters.txt`, tags (under 500 characters), and pinned comment idea.
- **Input:** `content/voiceover.md`, `content/youtube-chapters.txt`, `src/generated/timeline.json`.
- **Output:** Publish-ready `content/youtube-metadata.md`.
- **Pass condition:**
  - [ ] No `<placeholder>` text remains.
  - [ ] Chapter timestamps match `content/youtube-chapters.txt` starting at `00:00`, and tags stay under 500 characters.

### Step 7 — Preflight Health Check (`doctor`) & Commit
- **Owner:** Both (AI + Human)
- **Instruction:**
  - Validate that all scripts, voiceovers, timings, timeline files, `cueFrame()` targets, SFX trims, and imports are consistent:
    ```bash
    mycli remotion doctor
    ```
  - Fix any reported alignment, missing-file, or config issues.
  - Commit all source code and generated assets (`public/voiceover/*.mp3`, `content/timings/*.json`, `content/subtitles.srt`, `content/youtube-chapters.txt`, `src/generated/timeline.json`).
- **Input:** Completed workspace files (`video.config.json`, `content/`, `public/`, `src/`).
- **Output:** Clean `mycli remotion doctor` health report and committed workspace.
- **Pass condition:**
  - [ ] `mycli remotion doctor` exits with 0 errors and no unresolved warnings (including `Brand sting: ... (in sync)` when enabled).
  - [ ] All source code and required generated assets are committed.

### Step 8 — Social Launch Kit (Stills, Native Portrait Shorts & Copy)
- **Owner:** Both (AI + Human)
- **Instruction:**
  - Define standout `1920×1080` diagram stills (`stills`) and `1080×1920` vertical Shorts (`shorts`) in `content/social-assets.json` (each referencing a `chapterId`, `paragraph` / `paragraphs`, hook lines, and semantic tone).
  - Build **bespoke native `1080×1920` portrait scenes** under `src/social/shorts/` (reusing only the voiceover MP3 + Whisper word timings from `src/generated/timeline.json` — never shrinking a 16:9 landscape chapter into a box), and register them in `SHORT_SCENES` inside `src/social/SocialShort.tsx` (`ShortFrame.tsx` provides the portrait shell, `<BackgroundMusic volume={0.07} />`, clipped `<VoiceoverTrack>`, and refined bottom captions).
  - Keep `src/Root.tsx` wired to auto-register `socialAssets.stills` (as 1-frame `<Composition>` at `fps={timeline.fps}` using shifted `<Sequence>` in `SocialStill.tsx`) and `socialAssets.shorts` (`1080×1920`).
  - Complete `content/social-launch.md` with platform-ready copy: X post + mini-thread, LinkedIn post, **full YouTube Shorts Studio metadata** (`#Shorts` title, best thumbnail second, description, comma-separated tags under 500 chars, Related Video link, pinned comment), Reddit/dev community post, YouTube Community poll, and 72-hour launch cadence.
  - Re-run `mycli remotion doctor` (0 errors) and commit.
- **Input:** Implemented chapters (`src/chapters/`), `src/generated/timeline.json`, and `content/youtube-metadata.md`.
- **Output:** `content/social-assets.json`, native portrait scenes in `src/social/shorts/`, updated `src/social/SocialShort.tsx`, and finalized `content/social-launch.md`.
- **Pass condition:**
  - [ ] `content/social-assets.json` defines curated social stills and vertical Shorts referencing valid chapters and paragraphs.
  - [ ] Every Short in `content/social-assets.json` has a native `1080×1920` portrait scene registered in `src/social/SocialShort.tsx` (using `ShortFrame.tsx` with refined bottom captions).
  - [ ] `content/social-launch.md` has ready-to-paste copy (including full YouTube Shorts Studio metadata) and `mycli remotion doctor` exits with 0 errors.

---

## Post-Commit Reference: Push, Render in GitHub Actions, QA & Publish

Handled by the human outside the checklist once Step 7/8 is done:

- Push the commit to GitHub and trigger the **Render Remotion Video** workflow (`.github/workflows/render.yml`) via GitHub Actions `workflow_dispatch` using the single `composition` picker:
  - `Main` — renders `main.mp4`, `thumbnail.png`, and attaches `content/subtitles.srt`.
  - `SocialOnly` — renders only the social PNG stills and vertical 9:16 Shorts MP4s from `content/social-assets.json`.
  - `Full` — renders everything (`main.mp4`, `thumbnail.png`, `content/subtitles.srt`, all social PNG stills, and all vertical Shorts MP4s) into one pre-release.
- Review and download the rendered release artifacts locally:
  ```bash
  mycli remotion play
  mycli remotion download
  ```
- Confirm bundled fonts render properly, narration/SFX/music levels are balanced, transitions stay synced to speech, and captions align cleanly. If anything needs tweaks, loop back to Step 4, Step 5, or Step 8 and re-dispatch.
- Upload the final MP4, `thumbnail.png`, `content/subtitles.srt`, and metadata from `content/youtube-metadata.md` to YouTube Studio, then publish the social stills & Shorts using `content/social-launch.md`.
