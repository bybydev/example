# Video Production Workflow

Follow **Steps 0 → 7** in order (**Step 8 is optional** — only run it if the user explicitly asks). Both human and AI check off pass conditions (`- [x]`) as each step completes.

> **Execution Modes:**
> - **Normal Mode *(default)*:** Stop after **every single step** (0 → 7), report results + checked pass conditions, and wait for explicit human approval before proceeding.
> - **Auto Mode *(when user says "start auto mode" / "auto mode")*:** Run **Steps 0 → 7 end-to-end autonomously** without pausing between steps (autonomous Step 3 sync/repair loop up to 4 resync passes, mandatory Post-Step-4 Audit, 3 thumbnail variants in Step 5, finalized metadata in Step 6, clean `doctor` + local `git commit` in Step 7 — never `git push`). Only stop early on a true blocker (Step 3 still failing after 4 retries or an unrecoverable CLI/Colab/auth failure). Step 8 remains opt-in.

---

## Progress Checklist

- [x] **Step 0:** Research topic & propose concrete video plan — *AI (Normal: wait for approval; Auto: lock defaults & proceed)*
- [x] **Step 1:** Draft storyboard with voiceover & choreography (`content/storyboard.md`) — *Both (Normal: wait for approval; Auto: lint with `doctor --storyboard` & proceed)*
- [x] **Step 2:** Configure video (`video.config.json`) & extract TTS-friendly narration (`content/voiceover.md`) — *Both (Normal: wait for approval; Auto: proceed)*
- [x] **Step 3:** Sync voiceover, Whisper timings, timeline & SRT (`mycli remotion sync -s tts --keep-session`) — *Both (Normal: ask permission & stop before Step 4; Auto: autonomous verify/rephrase/resync loop up to 4 passes)*
- [x] **Step 4:** Implement chapter visuals, diagrams & SFX (`src/chapters/`) + mandatory post-Step-4 audit — *AI (Normal: stop for review; Auto: proceed once audit is clean)*
- [x] **Step 5:** Design YouTube thumbnail(s) (`src/Thumbnail.tsx`) — *Both (Normal: propose & confirm; Auto: implement 3 A/B/C variants & proceed)*
- [x] **Step 6:** Finalize YouTube publishing metadata (`content/youtube-metadata.md`) — *Both (Normal: draft & confirm; Auto: finalize & proceed)*
- [x] **Step 7:** Run preflight health check (`mycli remotion doctor`) & local commit — *Both (Normal: wait to commit; Auto: commit locally & report summary)*
- [ ] **Step 8 *(Optional — only if user explicitly asks)*:** Social launch kit (`content/social-assets.json`, `src/social/shorts/`, `content/social-launch.md`) — *Both*

---

## Step-by-Step Guide

### Step 0 — Research Topic & Propose Video Plan
- **Owner:** AI *(Normal: approved/tweaked by Human before Step 1; Auto: commit to strongest defaults & proceed)*
- **Instruction:**
  - **Research first — do not open by questioning the user.** Research the topic thoroughly against authoritative sources (official docs, papers, repos, current benchmarks, misconceptions, real-world examples) and propose a **complete, opinionated video plan with strong default choices**:
    1. **Topic angle & core thesis** (grounded in concrete research findings, sources, and numbers)
    2. **Target audience & technical depth** (what viewers know vs. what gets unpacked from scratch)
    3. **Recommended length & pacing** (never assume a fixed default runtime — pick a length matching the topic's natural depth at ~175 spoken words/min, with a chapter outline and rough word/time budget)
    4. **Opening hook angle** (tight 25–45s `01-hook` before the brand sting: paradox, benchmark, pain point, or before/after)
    5. **Must-cover pillars vs. intentional skips** (keep the narrative focused)
    6. **Tone, visual motif & key assets/benchmarks** (diagram concepts, equations/code, logos, verified numbers)
  - *Normal mode:* Present the plan concisely with brief rationale and wait for the user to approve or tweak before Step 1. *Auto mode:* Lock in the strongest defaults and proceed directly to Step 1.
- **Output:** Approved/finalized video plan & source list.
- **Pass condition:**
  - [x] Topic researched against primary/authoritative sources (no guessed facts or stale benchmarks).
  - [x] Concrete plan with well-reasoned defaults finalized without a kickoff questionnaire.
  - [x] Human approves/adjusts the plan to start Step 1 *(Normal mode)*, or Auto mode locks defaults and advances.

### Step 1 — Plan & Write Storyboard
- **Owner:** Both (AI + Human) — *Normal: wait for explicit human approval before Step 2; Auto: lint with `doctor --storyboard` and proceed*
- **Read first:** [docs/writing-and-tts.md](docs/writing-and-tts.md)
- **Instruction:**
  - Turn the Step 0 plan into `content/storyboard.md` with a Per-Chapter Word Budget Summary table, drafted voiceover paragraph per beat (`- **Voiceover:** *"..."*`), concise spatial choreography per beat (*Start → On `"cue"` → reframing*, distinguishing full-canvas diagrams from spacious title beats — no mandatory ASCII wireframes), semantic tones, planned unique `cueFrame()` words, SFX notes, and a `> **Brand sting**` marker after `01-hook` (keep `01-hook` 25–45s and `<60s`).
  - Keep narration evergreen (no runtime mentions, no specific next-video teases) and put Recap and Outro CTA in separate paragraphs.
  - Run `mycli remotion doctor --storyboard` and fix any reported errors or warnings (optional before human review in Normal mode; mandatory before advancing in Auto mode).
- **Output:** Approved/linted `content/storyboard.md`.
- **Pass condition:**
  - [x] Every chapter has clear goals, drafted voiceover text per beat, varied full-canvas visual beats with concise spatial choreography, and cue/SFX notes.
  - [x] `01-hook` is tight before the brand sting (target 25–45s, `<60s`, checked by `doctor --storyboard`).
  - [x] Human explicitly approves `content/storyboard.md` to proceed to Step 2 *(Normal mode)*, or `doctor --storyboard` passes cleanly *(Auto mode)*.

### Step 2 — Configure Video & Extract TTS-Friendly Narration Script
- **Owner:** Both (AI + Human) — *Normal: stop and wait for approval before Step 3; Auto: proceed straight to Step 3*
- **Read first:** [docs/writing-and-tts.md](docs/writing-and-tts.md)
- **Instruction:**
  - Update `video.config.json` with `slug`, `title`, `brandSting`, and contiguous 1-based `chapters` (`id`, `title`, `paragraphs`).
  - Extract `content/voiceover.md` directly from the approved storyboard (one paragraph per blank line), applying the Chatterbox TTS and Whisper-safe `cueFrame()` checklists in [docs/writing-and-tts.md](docs/writing-and-tts.md).
  - Optionally add custom chapter assets under `public/assets/<chapter-id>/` or swap `public/music/bg-ambient.mp3`.
- **Output:** Updated `video.config.json` and `content/voiceover.md`.
- **Pass condition:**
  - [x] Every chapter in `video.config.json` has a unique kebab-case `id` and contiguous 1-based `paragraphs` with no gaps or overlaps.
  - [x] Paragraph count in `content/voiceover.md` matches `video.config.json`, stays aligned with `content/storyboard.md`, and preserves all planned `cueFrame()` words.
  - [x] `brandSting` in `video.config.json` matches the storyboard marker (or is explicitly disabled with `"enabled": false`).

### Step 3 — Sync Voiceover, Whisper Timings, Timeline & SRT
- **Owner:** Both (AI + Human) — *Normal: ask permission before running `sync` (Colab GPU) and stop before Step 4; Auto: run autonomous sync/verify/rephrase/resync loop (max 4 retries) and proceed once clean*
- **Read first:** [docs/writing-and-tts.md](docs/writing-and-tts.md#4-step-3--sync-verification--autonomous-repair-loop)
- **Instruction:**
  - Before syncing, check if any tricky proper-noun/acronym pronunciations need tweaking or if a custom voice override is needed.
  - Run the audio + alignment pipeline with a warm Colab session (uses default voice in `~/.mycli/.env`):
    ```bash
    mycli remotion sync -s tts --keep-session
    ```
    *(Use `--voice /path/to/voice.wav` only to override the default voice, or `--only normalize,timeline`, `--from timings`, or `mycli remotion timeline` for partial runs.)*
  - Verify `content/timings/alignment_report.txt`, `content/timings/*.json` (including every planned `cueFrame()` target word), `src/generated/timeline.json`, `content/subtitles.srt`, and `content/youtube-chapters.txt` using the rules in [docs/writing-and-tts.md](docs/writing-and-tts.md#4-step-3--sync-verification--autonomous-repair-loop):
    - **Normal mode:** Report results and **stop** — wait for explicit human approval before rephrasing/resyncing or moving to Step 4.
    - **Auto mode:** If any clip fails, stutters (`extra words heard`), drops phrases, has abnormal duration/dead-air outliers, or misses a planned `cueFrame()` word, rephrase **only** the affected paragraph(s) in `content/voiceover.md` (keeping `content/storyboard.md` synced and paragraph count unchanged) and re-run `mycli remotion sync -s tts --keep-session`, repeating up to **4 resync passes**. Proceed directly to Step 4 once clean; stop and escalate if still failing after 4 resync passes.
- **Output:** `public/voiceover/*.mp3`, `content/timings/*.json`, `content/timings/alignment_report.txt`, `src/generated/timeline.json`, `content/subtitles.srt`, `content/youtube-chapters.txt`.
- **Pass condition:**
  - [x] Every paragraph in `content/voiceover.md` has a non-empty MP3 and JSON sidecar.
  - [x] `content/timings/alignment_report.txt` reports `RESULT: PASS` with no multi-word `extra words heard` TTS stutter loops, abnormal dead-air/speed outliers, or missing planned `cueFrame()` words in `content/timings/*.json`, and `src/generated/timeline.json` has `timingSource: "whisper"` for all clips with non-zero `totalFrames`.
  - [x] `content/subtitles.srt` and `content/youtube-chapters.txt` are populated.
  - [x] Human explicitly confirms synced audio is final and approves moving to Step 4 *(Normal mode)*, or autonomous sync/repair loop passes cleanly *(Auto mode)*.

### Step 4 — Implement Chapter Visuals, Diagrams & SFX (+ Audit)
- **Owner:** AI — *Normal: stop for human review before Step 5; Auto: proceed to Step 5 once audit is clean*
- **Read first:** [docs/visual-and-motion.md](docs/visual-and-motion.md)
- **Instruction:**
  - Implement one folder per chapter under `src/chapters/<id>/index.tsx`, register every chapter ID in `src/chapters/index.ts`, and delete unused starter chapter folders (e.g. `src/chapters/02-main-point/`) once replaced.
  - Follow `content/storyboard.md` and the hard invariants, `1760×972` `<Stage>` layout defaults, and toolkit index (`primitives`, `diagrams`, `math`, `logos`, `motion`, `audio`) in [docs/visual-and-motion.md](docs/visual-and-motion.md).
  - Keep `src/Video.tsx` wired with `<BackgroundMusic />`, `<BrandStingLayer />`, `<VoiceoverTrack />`, and `<CaptionsOverlay />` (captions off by default). Never mount `<BrandSting />` inside chapters or add boundary transition SFX around it.
  - **Mandatory Post-Step-4 Audit:** Before moving to Step 5, audit every chapter and beat against `src/generated/timeline.json` and the spoken clips using the full 8-point rubric in [docs/visual-and-motion.md](docs/visual-and-motion.md#4-mandatory-post-step-4-audit-rubric) (pacing, empty screens, layout balance/vertical flow, SVG geometry/safe zones, long static holds, premature spoilers, late/cut-off cues, and voiceover sync). Fix every issue cleanly before advancing.
- **Output:** Implemented `src/chapters/<id>/index.tsx` files and updated `src/chapters/index.ts`.
- **Pass condition:**
  - [x] Every chapter in `video.config.json` is mapped in `src/chapters/index.ts` and unused starter folders are removed.
  - [x] Animations and `<Sfx>` triggers are anchored via `cueFrame()`/`wordFrame()`, long SFX are trimmed/balanced, and `{ keepAtEnd: true }` is set on each chapter's last beat.
  - [x] All hard visual invariants and layout defaults in [docs/visual-and-motion.md](docs/visual-and-motion.md) are satisfied within `1920×1080` safe zones.
  - [x] Completed the Post-Step-4 Audit across all chapters and fixed every issue cleanly before moving to Step 5.

### Step 5 — Design YouTube Thumbnail(s)
- **Owner:** Both (AI + Human) — *Normal: propose & wait for choice, then stop after implementing; Auto: default to 3 variants & proceed*
- **Read first:** [docs/visual-and-motion.md](docs/visual-and-motion.md#5-youtube-thumbnail-rules-step-5--primary--bc-variants)
- **Instruction:**
  - Follow the thumbnail rules in [docs/visual-and-motion.md](docs/visual-and-motion.md#5-youtube-thumbnail-rules-step-5--primary--bc-variants):
    - **Primary `Thumbnail` (`out/thumbnail.png`):** Must follow the channel's signature 2-column style — **giant 2–3 line title keywords on the left**, and a **clean bespoke illustration/diagram on the right**.
    - **Variants B & C (`EXTRA_THUMBNAILS`):** Full creative freedom to test contrasting compositions and hook angles (still using string-literal `id`/`slug` in an array literal for CI discovery).
  - *Normal mode:* Propose 2–3 contrasting thumbnail hook + title pairings and ask whether the user wants the primary alone or all 3 A/B/C variants.
  - *Auto mode:* Default directly to **3 variants** (signature primary `Thumbnail` + 2 creative `EXTRA_THUMBNAILS`).
  - Customize `src/Thumbnail.tsx` (`1280×720`), keeping the bottom-right duration badge zone clear (`YOUTUBE_SAFE_ZONES.thumbnailDurationBadge`) on all variants.
- **Output:** Updated `src/Thumbnail.tsx`.
- **Pass condition:**
  - [x] Primary `Thumbnail` follows the signature left title-keywords + right bespoke illustration layout.
  - [x] Every thumbnail variant headline is legible at mobile sizes, matches the channel palette, and uses valid string-literal `EXTRA_THUMBNAILS` entries.
  - [x] Bottom-right duration badge zone (`x: 1030..1280, y: 610..720`) is unobstructed on all variants.

### Step 6 — Finalize YouTube Publishing Metadata
- **Owner:** Both (AI + Human) — *Normal: draft, ask about links/prompts, and stop; Auto: finalize & proceed*
- **Instruction:**
  - Draft publish-ready `content/youtube-metadata.md` using the primary title, A/B title ideas, copy-paste description, external links/references already gathered in Step 0, exact chapter timestamps from `content/youtube-chapters.txt`, tags (`<500` chars), and a proposed pinned comment.
  - *Normal mode:* Ask if the user wants to add or swap any links/prompts and wait for approval before Step 7. *Auto mode:* Finalize directly and proceed to Step 7.
- **Output:** Publish-ready `content/youtube-metadata.md`.
- **Pass condition:**
  - [x] No `<placeholder>` text remains.
  - [x] Chapter timestamps match `content/youtube-chapters.txt` starting at `00:00`, and tags stay under 500 characters.

### Step 7 — Preflight Health Check (`doctor`) & Commit
- **Owner:** Both (AI + Human) — *Normal: report clean `doctor` and wait for approval to commit; Auto: commit locally (never `git push`) and deliver final summary*
- **Instruction:**
  - Run preflight validation and fix any errors or unresolved warnings:
    ```bash
    mycli remotion doctor
    ```
  - Check off completed pass conditions in `WORKFLOW.md` and commit all source code and generated assets (`public/voiceover/*.mp3`, `content/timings/*.json`, `content/subtitles.srt`, `content/youtube-chapters.txt`, `src/generated/timeline.json`) locally (never `git push`).
  - *Auto mode:* Present a concise end-to-end summary covering the final runtime, any Step 3 rephrases (plus a note that `--keep-session` may still have a warm Colab session), Post-Step-4 audit fixes, thumbnail variants, `doctor` result, and local commit hash.
- **Output:** Clean `mycli remotion doctor` report and committed workspace.
- **Pass condition:**
  - [x] `mycli remotion doctor` exits with 0 errors and no unresolved warnings (including `Brand sting: ... (in sync)` when enabled).
  - [x] All source code and required generated assets are committed locally.

### Step 8 — Social Launch Kit *(Optional — Only If Explicitly Requested)*
- **Owner:** Both (AI + Human) — **do not start unless the user explicitly asks**
- **Read first:** [docs/social-launch.md](docs/social-launch.md)
- **Instruction:**
  - Follow [docs/social-launch.md](docs/social-launch.md) to confirm 2–3 standout moments, update `content/social-assets.json`, build native `1080×1920` portrait scenes in `src/social/shorts/`, finalize `content/social-launch.md`, re-run `mycli remotion doctor` (0 errors), and commit.
- **Pass condition:**
  - [ ] `content/social-assets.json` references valid chapters/paragraphs and every Short has a native `1080×1920` scene registered in `src/social/SocialShort.tsx`.
  - [ ] `content/social-launch.md` is complete and `mycli remotion doctor` exits with 0 errors.

---

## Post-Commit Reference: Push, Render in GitHub Actions, QA & Publish

Handled by the human outside the checklist once Step 7 (or optional Step 8) is complete:

- Push to GitHub and dispatch **Render Remotion Video** (`.github/workflows/render.yml`) with `composition`:
  - `Main` — renders `main.mp4`, all `thumbnail*.png`, and attaches `content/subtitles.srt`.
  - `ThumbnailsOnly` — renders only `thumbnail*.png` for fast A/B/C iteration.
  - `SocialOnly` — renders only social PNG stills and vertical Shorts MP4s.
  - `Full` — renders everything into one pre-release.
- Review and download release artifacts locally:
  ```bash
  mycli remotion play
  mycli remotion download
  ```
- Upload the final MP4, `thumbnail.png`, `content/subtitles.srt`, and `content/youtube-metadata.md` to YouTube Studio.
