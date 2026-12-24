# Video Production Workflow

Follow **Steps 0 → 7** in order (**Step 8 is optional** — only run it if the user explicitly asks). Both human and AI check off pass conditions (`- [x]`) as each step completes.

> **Execution Modes:**
> - **Normal Mode *(default)*:** Stop after **every single step** (0 → 7), report results + checked pass conditions, and wait for explicit human approval before proceeding.
> - **Auto Mode *(when user says "start auto mode" / "auto mode")*:** Inspect `WORKFLOW.md` (and `work/session-log.md`) first and **resume from the first unchecked step** (never overwrite already-completed steps unless asked). Run **through Step 7 end-to-end autonomously** without pausing between steps (autonomous Step 3 sync/repair loop up to 4 resync retries after Pass 0, mandatory Post-Step-4 Audit, 3 thumbnail variants in Step 5, finalized metadata in Step 6, clean `doctor` + local `git commit` in Step 7 — never `git push`). Only stop early on a true blocker (no topic provided when starting Step 0, Step 3 still failing after Pass 4, an unresolvable `doctor` error after 2–3 fix attempts, or an unrecoverable CLI/Colab/auth failure). Step 8 remains opt-in.
>
> **Resumability & Handoff Convention:** Every step is designed to be resumable in a fresh session from disk alone. Durable project artifacts live under `content/`, `video.config.json`, `public/`, and `src/` (starting with `content/plan.md` in Step 0). Ephemeral mid-step state (Step 3 retry history/warm Colab flag, Step 4 per-chapter audit fixes) is logged in gitignored `work/session-log.md` so any resumed session—and Step 7's final summary—stays accurate without polluting git commits.

---

## Progress Checklist

- [ ] **Step 0:** Research topic & write concrete video plan (`content/plan.md`) — *AI (Normal: wait for approval; Auto: lock defaults & proceed)*
- [ ] **Step 1:** Draft storyboard with voiceover & choreography (`content/storyboard.md`) — *Both (Normal: wait for approval; Auto: lint with `doctor --storyboard` & proceed)*
- [ ] **Step 2:** Configure video (`video.config.json`) & extract TTS-friendly narration (`content/voiceover.md`) — *Both (Normal: wait for approval; Auto: proceed)*
- [ ] **Step 3:** Sync voiceover, Whisper timings, timeline & text-polish SRT (`mycli remotion sync -s tts --keep-session`) — *Both (Normal: ask permission & stop before Step 4; Auto: autonomous verify/rephrase/resync loop up to 4 passes + SRT polish)*
- [ ] **Step 4:** Implement chapter visuals, diagrams & SFX (`src/chapters/`) + mandatory post-Step-4 audit — *AI (Normal: stop for review; Auto: proceed once audit is clean)*
- [ ] **Step 5:** Design YouTube thumbnail(s) (`src/Thumbnail.tsx`) & persist title pairings (`content/youtube-metadata.md`) — *Both (Normal: propose & confirm; Auto: implement 3 A/B/C variants & proceed)*
- [ ] **Step 6:** Finalize YouTube publishing metadata (`content/youtube-metadata.md`) & verify polished SRT (`content/subtitles.srt`) — *Both (Normal: draft & confirm; Auto: finalize & proceed)*
- [ ] **Step 7:** Run preflight health check (`mycli remotion doctor`) & local commit — *Both (Normal: wait to commit; Auto: commit locally & report summary)*
- [ ] **Step 8 *(Optional — only if user explicitly asks)*:** Social launch kit (`content/social-assets.json`, `src/social/shorts/`, `content/social-launch.md`) — *Both*

### Re-run & Downstream Invalidation (When Editing an Already-`[x]` Project)

Never assume checked `[x]` steps stay valid after upstream edits. Uncheck invalidated downstream steps before continuing:

| What changed | Steps to uncheck & re-run |
| --- | --- |
| **Step 1 (`content/storyboard.md`)** or **Step 2 (`content/voiceover.md`, `video.config.json`)** | **Step 3** (`sync` + SRT polish) → affected **Step 4** chapters + audit → **Step 6** (verify `youtube-metadata.md` timestamps/copy + polished `subtitles.srt`) → **Step 7** (`doctor` + commit). *(Re-run **Step 5** only if the hook/title changed.)* |
| **`mycli remotion timeline` alone** (e.g., `brandSting` tweak) | Re-polish `content/subtitles.srt` (text-only) → sync `content/youtube-metadata.md` chapter timestamps (if populated) → **Step 7** (`doctor` + commit). |
| **Step 4 (`src/chapters/`) only** (no voiceover or `timeline` change) | Steps 3 & 6 remain valid → re-run **Step 4 audit** and **Step 7** (`doctor` + commit). |

---

## Step-by-Step Guide

### Step 0 — Research Topic & Write Video Plan
- **Owner:** AI *(Normal: approved/tweaked by Human before Step 1; Auto: commit to strongest defaults & proceed)*
- **Input:** User's topic request.
- **Instruction:**
  - **Research first — do not open by questioning the user.** Research the topic thoroughly against authoritative sources (official docs, papers, repos, current benchmarks, misconceptions, real-world examples) and write a **complete, opinionated video plan with strong default choices** into `content/plan.md`:
    1. **Topic angle & core thesis** (grounded in concrete research findings, sources, and numbers)
    2. **Target audience & technical depth** (what viewers know vs. what gets unpacked from scratch)
    3. **Recommended length & pacing** (never assume a fixed default runtime — pick a length matching the topic's natural depth at ~175 spoken words/min, with a chapter outline and rough word/time budget)
    4. **Opening hook angle** (tight 25–45s `01-hook` before the brand sting: paradox, benchmark, pain point, or before/after)
    5. **Must-cover pillars vs. intentional skips** (keep the narrative focused)
    6. **Tone, visual motif, benchmarks & pronunciation notes** (diagram concepts, equations/code, logos, verified numbers, any tricky TTS terms, **TTS → Caption spelling pairs** like `G G U F` → `GGUF` / `Paged Attention` → `PagedAttention`, or custom voice notes)
    7. **Primary sources & reference URLs** (persisted so Step 1 and Step 6 can cite/link them without re-researching)
  - *Normal mode:* Save the draft to `content/plan.md`, present a concise summary with rationale, and update `content/plan.md` with any human tweaks before Step 1. *Auto mode:* Lock in the strongest defaults in `content/plan.md` and proceed directly to Step 1.
- **Output:** Approved/finalized `content/plan.md`.
- **Pass condition:**
  - [ ] Topic researched against primary/authoritative sources (no guessed facts or stale benchmarks) with exact URLs recorded in `content/plan.md`.
  - [ ] Concrete plan with well-reasoned defaults written to `content/plan.md` without a kickoff questionnaire.
  - [ ] Human approves/adjusts `content/plan.md` to start Step 1 *(Normal mode)*, or Auto mode locks defaults and advances.

### Step 1 — Plan & Write Storyboard
- **Owner:** Both (AI + Human) — *Normal: wait for explicit human approval before Step 2; Auto: lint with `doctor --storyboard` and proceed*
- **Input:** `content/plan.md` and [docs/writing-and-tts.md](docs/writing-and-tts.md).
- **Instruction:**
  - Turn `content/plan.md` into `content/storyboard.md` with a Per-Chapter Word Budget Summary table, drafted voiceover paragraph per beat (`- **Voiceover:** *"..."*`), concise spatial choreography per beat (*Start → On `"cue"` → reframing*, distinguishing full-canvas diagrams from spacious title beats — no mandatory ASCII wireframes), semantic tones, planned unique `cueFrame()` words, SFX notes, and a `> **Brand sting**` marker after `01-hook` (keep `01-hook` 25–45s and `<60s`).
  - **Hard rule — multi-paragraph chapters & `< 40s` per paragraph:** Chapters can (and should) use multiple paragraphs (`paragraphs: [2, 3, 4, ...]`). Never cram a chapter into a single large paragraph — keep every paragraph strictly **under 40 seconds of speech** (~100 words max; target ~60–95 words / ~20–35s) so Chatterbox TTS never cuts off or truncates audio.
  - Keep narration evergreen (no runtime mentions, no specific next-video teases) and put Recap and Outro CTA in separate paragraphs.
  - Run `mycli remotion doctor --storyboard` and fix reported errors and actionable warnings (optional before human review in Normal mode; mandatory before advancing in Auto mode).
- **Output:** Approved/linted `content/storyboard.md`.
- **Pass condition:**
  - [ ] Every chapter has clear goals, drafted voiceover text per beat, varied full-canvas visual beats with concise spatial choreography, and cue/SFX notes.
  - [ ] Multi-paragraph chapters are split cleanly so **no single paragraph exceeds 40s (~100 words max)** for Chatterbox TTS safety.
  - [ ] `01-hook` is tight before the brand sting (target 25–45s, `<60s`, checked by `doctor --storyboard`).
  - [ ] Human explicitly approves `content/storyboard.md` to proceed to Step 2 *(Normal mode)*, or `doctor --storyboard` passes cleanly *(Auto mode)*.

### Step 2 — Configure Video & Extract TTS-Friendly Narration Script
- **Owner:** Both (AI + Human) — *Normal: stop and wait for approval before Step 3; Auto: proceed straight to Step 3*
- **Input:** `content/storyboard.md`, `content/plan.md` (pronunciation/voice/asset notes), and [docs/writing-and-tts.md](docs/writing-and-tts.md).
- **Instruction:**
  - Update `video.config.json` with `slug`, `title`, `brandSting`, and contiguous 1-based `chapters` (`id`, `title`, `paragraphs`).
  - Extract `content/voiceover.md` directly from the approved storyboard (one paragraph per blank line), applying the Chatterbox TTS and Whisper-safe `cueFrame()` checklists in [docs/writing-and-tts.md](docs/writing-and-tts.md).
  - Optionally add custom chapter assets under `public/assets/<chapter-id>/` or swap `public/music/bg-ambient.mp3`. If using a non-default `--voice` override for Step 3, note its path in `content/plan.md` (or gitignored `work/session-log.md`).
- **Output:** Updated `video.config.json` and `content/voiceover.md`.
- **Pass condition:**
  - [ ] Every chapter in `video.config.json` has a unique kebab-case `id` and contiguous 1-based `paragraphs` with no gaps or overlaps (multiple paragraphs per chapter whenever needed).
  - [ ] Paragraph count in `content/voiceover.md` matches `video.config.json`, stays aligned with `content/storyboard.md`, keeps every single paragraph under 40s (~100 words max) for Chatterbox TTS, and preserves all planned `cueFrame()` words.
  - [ ] `brandSting` in `video.config.json` matches the storyboard marker (or is explicitly disabled with `"enabled": false`).

### Step 3 — Sync Voiceover, Whisper Timings, Timeline & SRT
- **Owner:** Both (AI + Human) — *Normal: ask permission before running `sync` (Colab GPU) and stop before Step 4; Auto: run autonomous sync/verify/rephrase/resync loop (Pass 0 = initial sync + up to 4 resync retries) and proceed once clean*
- **Input:** `video.config.json`, `content/voiceover.md`, `content/storyboard.md` (planned `cueFrame()` words), optional `work/session-log.md` (if resuming mid-loop), and [docs/writing-and-tts.md](docs/writing-and-tts.md#4-step-3--sync-verification--autonomous-repair-loop).
- **Instruction:**
  - Before syncing, check `content/plan.md` / `work/session-log.md` for any tricky proper-noun/acronym pronunciations or custom voice overrides. *(In Auto Mode, always use the default voice in `~/.mycli/.env` unless the user explicitly provided a `--voice` path.)*
  - Run the audio + alignment pipeline with a warm Colab session (uses default voice in `~/.mycli/.env`):
    ```bash
    mycli remotion sync -s tts --keep-session
    ```
    *(Use `--voice /path/to/voice.wav` only to override the default voice, or `--only normalize,timeline`, `--from timings`, or `mycli remotion timeline` for partial runs.)*
  - Verify `content/timings/alignment_report.txt`, `content/timings/*.json` (including every planned `cueFrame()` target word), `src/generated/timeline.json` (including actual `01-hook` `< 60s` when `brandSting` is enabled after `01-hook`), `content/subtitles.srt`, and `content/youtube-chapters.txt` using the rules in [docs/writing-and-tts.md](docs/writing-and-tts.md#4-step-3--sync-verification--autonomous-repair-loop):
    - **Clean audio with missing cue word (0 resyncs):** If a clip's audio is clean (`RESULT: PASS`, no stutters/drops) and *only* a planned `cueFrame()` word is missing from Whisper timings, first remap the cue in `content/storyboard.md` to an adjacent word already present in `content/timings/*.json` instead of burning a resync pass.
    - **Log session state in gitignored `work/session-log.md`:** Record the pass number (`Pass 0` = initial sync; `Passes 1–4` = resync retries, max 5 sync runs total), any rephrased paragraph numbers + brief reason, and whether `--keep-session` left a warm Colab session active (so a resumed session knows remaining retries and Step 7 can report the exact summary).
    - **Normal mode:** Report results and **stop** — wait for explicit human approval before rephrasing/resyncing or moving to Step 4.
    - **Auto mode:** If any clip fails, stutters (`extra words heard`), drops phrases, has abnormal duration/dead-air outliers, exceeds `60s` in `01-hook` (with `brandSting` enabled), or has no usable nearby `cueFrame()` word, rephrase **only** the affected paragraph(s) in `content/voiceover.md` (keeping `content/storyboard.md` synced and paragraph count unchanged) and re-run `mycli remotion sync -s tts --keep-session`, repeating for up to **4 resync retries** after Pass 0. Proceed directly to Step 4 once clean and `content/subtitles.srt` is polished; stop and escalate if still failing after Pass 4.
  - **Post-pass subtitle polish (`content/subtitles.srt`):** Once final `RESULT: PASS` is reached (never during intermediate retry passes), run a **text-only polish pass** on `content/subtitles.srt` against `content/plan.md` (TTS → Caption pairs) and `content/storyboard.md` using the rules in [docs/writing-and-tts.md](docs/writing-and-tts.md#post-pass-subtitle-polish-contentsubtitlessrt) — restore canonical acronyms/casing/numbers/proper nouns (e.g., `G G U F` → `GGUF`) and fix Whisper typos while keeping cue numbering and timestamps untouched. *(CI copies `content/subtitles.srt` verbatim.)*
- **Output:** `public/voiceover/*.mp3`, `content/timings/*.json`, `content/timings/alignment_report.txt`, `src/generated/timeline.json`, text-polished `content/subtitles.srt`, `content/youtube-chapters.txt`, and updated `work/session-log.md` *(gitignored)*.
- **Pass condition:**
  - [ ] Every paragraph in `content/voiceover.md` has a non-empty MP3 and JSON sidecar.
  - [ ] `content/timings/alignment_report.txt` reports `RESULT: PASS` with no multi-word `extra words heard` TTS stutter loops, abnormal dead-air/speed outliers, or unmapped `cueFrame()` words in `content/timings/*.json`; `src/generated/timeline.json` has `timingSource: "whisper"` for all clips, non-zero `totalFrames`, and `01-hook` actual duration `< 60s` when `brandSting` is enabled after `01-hook`.
  - [ ] `content/subtitles.srt` and `content/youtube-chapters.txt` are populated, and `content/subtitles.srt` has been text-polished (TTS workarounds/Whisper typos fixed, timestamps & cue indices preserved).
  - [ ] Human explicitly confirms synced audio is final and approves moving to Step 4 *(Normal mode)*, or autonomous sync/repair loop passes cleanly *(Auto mode)*.

### Step 4 — Implement Chapter Visuals, Diagrams & SFX (+ Audit)
- **Owner:** AI — *Normal: stop for human review before Step 5; Auto: proceed to Step 5 once audit is clean*
- **Input:** `content/storyboard.md`, `video.config.json`, `src/generated/timeline.json`, `content/timings/*.json`, optional `work/session-log.md` (if resuming mid-step), and [docs/visual-and-motion.md](docs/visual-and-motion.md).
- **Instruction:**
  - Implement one folder per chapter under `src/chapters/<id>/index.tsx`, register every chapter ID in `src/chapters/index.ts`, and delete unused starter chapter folders (e.g. `src/chapters/02-main-point/`) once replaced.
  - Follow `content/storyboard.md` and the hard invariants, `1760×972` `<Stage>` layout defaults, and toolkit index (`primitives`, `diagrams`, `math`, `logos`, `motion`, `audio`) in [docs/visual-and-motion.md](docs/visual-and-motion.md).
  - Keep `src/Video.tsx` wired with `<BackgroundMusic />`, `<BrandStingLayer />`, `<VoiceoverTrack />`, and `<CaptionsOverlay />` (captions off by default). Never mount `<BrandSting />` inside chapters or add boundary transition SFX around it.
  - **Mandatory Post-Step-4 Audit:** Before moving to Step 5, audit every chapter and beat against `src/generated/timeline.json` and the spoken clips using the full 9-point rubric in [docs/visual-and-motion.md](docs/visual-and-motion.md#4-mandatory-post-step-4-audit-rubric) (pacing, empty screens, layout balance/vertical flow, SVG geometry/safe zones, long static holds, premature spoilers, late/cut-off cues, voiceover sync, and static TypeScript/import/prop/`<Sfx name>` verification). Fix every issue cleanly and log per-chapter audit status/fixes in gitignored `work/session-log.md` before advancing.
- **Output:** Implemented `src/chapters/<id>/index.tsx` files, updated `src/chapters/index.ts`, and audit notes in `work/session-log.md` *(gitignored)*.
- **Pass condition:**
  - [ ] Every chapter in `video.config.json` is mapped in `src/chapters/index.ts` and unused starter folders are removed.
  - [ ] Animations and `<Sfx>` triggers are anchored via `cueFrame()`/`wordFrame()`, long SFX are trimmed/balanced, and `{ keepAtEnd: true }` is set on each chapter's last beat.
  - [ ] All hard visual invariants and layout defaults in [docs/visual-and-motion.md](docs/visual-and-motion.md) are satisfied within `1920×1080` safe zones.
  - [ ] Completed the 9-point Post-Step-4 Audit (including static TypeScript/import/prop/`<Sfx name>` check) across all chapters, fixed every issue cleanly, and recorded audit completion/fixes in `work/session-log.md` before moving to Step 5.

### Step 5 — Design YouTube Thumbnail(s) & Persist Title Pairings
- **Owner:** Both (AI + Human) — *Normal: propose & wait for choice, then stop after implementing; Auto: default to 3 variants & proceed*
- **Input:** `content/plan.md`, `content/storyboard.md`, `video.config.json`, `src/chapters/`, and [docs/visual-and-motion.md](docs/visual-and-motion.md#5-youtube-thumbnail-rules-step-5--primary--bc-variants).
- **Instruction:**
  - Follow the thumbnail rules in [docs/visual-and-motion.md](docs/visual-and-motion.md#5-youtube-thumbnail-rules-step-5--primary--bc-variants):
    - **Primary `Thumbnail` (`out/thumbnail.png`):** Must follow the channel's signature 2-column style — **giant 2–3 line title keywords on the left**, and a **clean bespoke illustration/diagram on the right**.
    - **Variants B & C (`EXTRA_THUMBNAILS`):** Full creative freedom to test contrasting compositions and hook angles (still using string-literal `id`/`slug` in an array literal for CI discovery).
  - *Normal mode:* Propose 2–3 contrasting thumbnail hook + title pairings and ask whether the user wants the primary alone or all 3 A/B/C variants.
  - *Auto mode:* Default directly to **3 variants** (signature primary `Thumbnail` + 2 creative `EXTRA_THUMBNAILS`).
  - Customize `src/Thumbnail.tsx` (`1280×720`), keeping the bottom-right duration badge zone clear (`YOUTUBE_SAFE_ZONES.thumbnailDurationBadge`) on all variants, and statically inspect `src/Thumbnail.tsx` imports, types, and `EXTRA_THUMBNAILS` AST literals.
  - **Persist title + thumbnail pairings for Step 6:** Write the chosen primary title, A/B title ideas, and thumbnail variant summaries into the top sections (`Recommended Title`, `Alternative A/B Title Ideas`, `Thumbnails`) of `content/youtube-metadata.md` so Step 6 can resume cleanly from disk. Leave `video.config.json → title` untouched (internal project title), or if you edit `video.config.json`, run `mycli remotion timeline` and re-polish `content/subtitles.srt` so `timeline.json` and captions stay in sync.
- **Output:** Updated `src/Thumbnail.tsx` and title/thumbnail sections populated in `content/youtube-metadata.md`.
- **Pass condition:**
  - [ ] Primary `Thumbnail` follows the signature left title-keywords + right bespoke illustration layout.
  - [ ] Every thumbnail variant headline is legible at mobile sizes, matches the channel palette, and uses valid string-literal `EXTRA_THUMBNAILS` entries.
  - [ ] Bottom-right duration badge zone (`x: 1030..1280, y: 610..720`) is unobstructed on all variants.
  - [ ] Chosen primary title, A/B title ideas, and thumbnail summaries are persisted in `content/youtube-metadata.md`.

### Step 6 — Finalize YouTube Publishing Metadata & Verify Captions
- **Owner:** Both (AI + Human) — *Normal: draft, ask about links/prompts, and stop; Auto: finalize & proceed*
- **Input:** `content/plan.md` (thesis, primary source URLs & TTS → Caption pairs), `content/youtube-metadata.md` (Step 5 titles/thumbnails), `content/youtube-chapters.txt`, `content/subtitles.srt`, and `content/storyboard.md`.
- **Instruction:**
  - Finalize publish-ready `content/youtube-metadata.md` building on the Step 5 titles/thumbnails, adding a copy-paste description, external links/references from `content/plan.md`, exact chapter timestamps from `content/youtube-chapters.txt`, tags (`<500` chars), and a proposed pinned comment.
  - Verify `content/subtitles.srt` is still text-polished (re-run the text-only polish pass if `mycli remotion sync` or `timeline` ran since Step 3).
  - *Normal mode:* Ask if the user wants to add or swap any links/prompts and wait for approval before Step 7. *Auto mode:* Finalize directly and proceed to Step 7.
- **Output:** Publish-ready `content/youtube-metadata.md` and verified text-polished `content/subtitles.srt`.
- **Pass condition:**
  - [ ] No `<placeholder>` text remains.
  - [ ] Chapter timestamps match `content/youtube-chapters.txt` starting at `00:00`, references match `content/plan.md`, and tags stay under 500 characters.
  - [ ] `content/subtitles.srt` is text-polished (no unfixed TTS workarounds or Whisper typos; timestamps & cue indices preserved).

### Step 7 — Preflight Health Check (`doctor`) & Commit
- **Owner:** Both (AI + Human) — *Normal: report clean `doctor` and wait for approval to commit; Auto: commit locally (never `git push`) and deliver final summary*
- **Input:** Full workspace, `WORKFLOW.md`, and `work/session-log.md` *(for final summary details)*.
- **Instruction:**
  - Run preflight validation and fix every error (**0 errors required**) and actionable warning without violating Hard Invariants (e.g., never touch Step 8 files or hand-edit `timeline.json` to silence an advisory warning; cap fix attempts at 2–3 passes and stop/escalate if an error stays unresolved):
    ```bash
    mycli remotion doctor
    ```
  - Confirm no late `sync`/`timeline` run left `content/subtitles.srt` unpolished or `content/youtube-metadata.md` chapter timestamps out of sync with `content/youtube-chapters.txt`.
  - Check off completed pass conditions in `WORKFLOW.md`, check `git status`, and commit all updated source code and generated assets (`video.config.json`, `WORKFLOW.md`, `content/`, `public/`, `src/` — including `src/generated/timeline.json` and `content/timings/alignment_report.txt`) locally (never `git push`; `work/session-log.md` remains gitignored).
  - *Auto mode:* Present a concise end-to-end summary (drawing from `src/generated/timeline.json` and `work/session-log.md`) covering the final runtime, any Step 3 rephrases (plus a note if `--keep-session` left a warm Colab session), Post-Step-4 audit fixes, thumbnail variants, `doctor` result (including any advisory warnings left intact), and local commit hash.
- **Output:** Clean `mycli remotion doctor` report and committed workspace.
- **Pass condition:**
  - [ ] `mycli remotion doctor` exits with 0 errors and no unresolved actionable warnings (including `Brand sting: ... (in sync)` when enabled).
  - [ ] All updated source code, config, docs, and generated assets are committed locally (verified via `git status`).

### Step 8 — Social Launch Kit *(Optional — Only If Explicitly Requested)*
- **Owner:** Both (AI + Human) — **do not start unless the user explicitly asks**
- **Input:** `src/generated/timeline.json`, `content/timings/*.json`, `public/voiceover/*.mp3`, `src/chapters/`, `content/youtube-metadata.md`, and [docs/social-launch.md](docs/social-launch.md).
- **Instruction:**
  - Follow [docs/social-launch.md](docs/social-launch.md) to confirm 2–3 standout moments, update `content/social-assets.json`, build native `1080×1920` portrait scenes in `src/social/shorts/`, finalize `content/social-launch.md`, re-run `mycli remotion doctor` (0 errors), and commit.
- **Output:** Updated `content/social-assets.json`, native `1080×1920` scenes in `src/social/shorts/` + `src/social/SocialShort.tsx`, finalized `content/social-launch.md`, clean `doctor` pass, and local commit.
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
