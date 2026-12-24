# Writing, Narration, TTS & Brand Sting Guide

Read this guide before **Step 1** (`content/storyboard.md`), **Step 2** (`content/voiceover.md`, `video.config.json`), and **Step 3** (`mycli remotion sync`).

---

## 1. Storyboard & Script Structure (Step 1)

- **Input:** Start from the approved `content/plan.md` (thesis, chapter budget, verified benchmarks, primary sources, and pronunciation notes).
- **Storyboard is the single source of truth** before extracting `content/voiceover.md`:
  - Include a **Per-Chapter Word Budget Summary** table calibrated at **~175 spoken words per finished minute** (including clip/chapter padding).
  - **Hard rule — multi-paragraph chapters & `< 40s` per paragraph:** Each chapter can (and should) use multiple paragraphs (e.g., `paragraphs: 2–4` in the storyboard / `[2, 3, 4]` in `video.config.json`). **Never pack a chapter into one big paragraph** — keep every single paragraph strictly **under 40 seconds of speech** (~100 words max; aim for ~60–95 words / ~20–35s) because Chatterbox TTS cuts off / truncates audio past ~40s.
  - Write the **drafted voiceover paragraph per beat** right alongside its visual plan so narration and visuals are reviewed together (and so `mycli remotion doctor --storyboard` can lint duration, hook length, TTS hazards, and cues before Colab `sync`).
  - Explicitly distinguish **full-canvas busy illustration beats** (no top `<SectionTitle>` chrome) from **spacious thesis/checklist beats** (concise single-line title).
  - Describe each beat with a **concise 2–4 line spatial choreography spec** (*Start → On `"cue"` → reframe/reveal*) rather than 16:9 ASCII wireframes (ASCII box drawings waste tokens, stay static, and nudge scenes toward boxy slide decks — only sketch one optionally for an unusually complex multi-node layout).
  - Note semantic color coding (`cyan`, `amber`, `emerald`, `rose`), planned **unique** single-word spoken cues for `cueFrame()`, and intended SFX from [public/sfx/README.md](../public/sfx/README.md).
- **Parser-friendly markdown format for `mycli remotion doctor --storyboard`:**
  Use these exact heading/bullet markers so `doctor --storyboard` validates every beat automatically:
  ```markdown
  ## Chapter 01 — Hook (`01-hook`, paragraphs: 1)

  - **Paragraph 1 — Beat Title *(Spacious Thesis / Full-Canvas Diagram)*:**
    - **Voiceover:** *"Spoken narration paragraph here."*
    - **Visuals & Choreography:** Start centered on X; on `"cue1"` glide X left and spring in Y; on `"cue2"` highlight Z.
    - **Motion & `cueFrame` cues:** On `"cue1"` → `slide` SFX + reveal Y; on `"cue2"` → `pop-in` SFX + highlight Z.

  > **Brand sting** — after `01-hook` · 2.0s · silent
  ```
  *(Both `### Paragraph N` and `- **Paragraph N` headers work; `- **Voiceover:** *"..."*` and `- **Motion & cueFrame cues:** On "word"` are what `doctor --storyboard` parses.)*
- **Evergreen narration:**
  - Never mention the video's runtime/length (e.g., *"in the next five minutes"*).
  - Never tease or suggest a specific next video in a series at the end.
  - After the recap, close by inviting viewers to like, subscribe, and leave a comment, thanking them for watching, and signing off with *"see you in the next one."*
- **Separate Recap and Outro CTA paragraphs:**
  - Put the Recap and the Outro CTA in **separate paragraphs** (e.g., `paragraphs: [N-1, N]`, where `clips[0]` renders a dedicated Recap beat and `clips[1]` is a CTA-only `<OutroScene clip={clips[1]} />`) so `"Thanks for watching!"` and the end screen never appear while the recap is being spoken.
  - If recap and CTA ever share one paragraph, fade out the recap beat first, pass `startFrame` to `<OutroScene />` so it enters only on the CTA line, and override `likeWord` if `"like"` appears earlier in the paragraph.
- Optionally run `mycli remotion doctor --storyboard` before human review to catch hook-length, cue-uniqueness, and TTS-stutter issues early.

---

## 2. Brand Sting (Config-Only Timeline Feature)

The Spokio brand sting is owned by `mycli` and **enabled by default after `01-hook`** in `video.config.json → brandSting`:

```json
{ "enabled": true, "afterChapter": "01-hook", "seconds": 2.0, "sound": "bass", "volume": 0.32 }
```

- **Keep `01-hook` tight:** Aim for **25–45 seconds (~70–120 spoken words)** and keep it **under 60 seconds** so the sting lands early (get to the hook/payoff fast; move background context to the next chapter). Add a `> **Brand sting**` marker between `01-hook` and the next chapter in `content/storyboard.md`.
- `afterChapter` cannot be the last chapter, and there is no *"before the first chapter"* option.
- **After changing `brandSting`**, run `mycli remotion timeline` (local, no TTS — does not need `sync` permission). It reserves the silent window, shifts later chapters, and regenerates `content/subtitles.srt` and `content/youtube-chapters.txt`. **Important:** because `timeline` overwrites those two files, immediately re-run the text-only polish pass on `content/subtitles.srt` (below) and refresh the `Chapters:` block in `content/youtube-metadata.md` if it has already been written.
- **To disable:** set `"enabled": false` in `video.config.json` and re-run `mycli remotion timeline`.
- **Never:**
  - import or mount `<BrandSting />` or `<BrandStingLayer />` in any chapter;
  - add `<Sequence>` offsets, silent gaps, or frame math for the sting in `src/Video.tsx`, `src/Root.tsx`, or chapters;
  - write a spoken *"bridge line"* or voiceover paragraph for the sting (it is a silent narration window);
  - add `whoosh-*` / `swish` SFX at the end of `afterChapter` or the start of the next chapter (the sting carries its own audio).
- `afterChapter` must end on a calm, fully revealed final beat with `sceneWindow(..., { keepAtEnd: true })` (its last frame sits under the wipe-in). The next chapter starts normally (its first ~0.4s plays under the wipe-out).

---

## 3. Extracting `content/voiceover.md` (Step 2)

Derive `content/voiceover.md` directly from the approved voiceover paragraphs in `content/storyboard.md` with **one paragraph per blank line** (each paragraph maps 1:1 to an MP3 clip in `public/voiceover/` and a Whisper JSON sidecar in `content/timings/`).

### Chatterbox TTS Checklist
- **Hard paragraph length limit (`< 40s` — Chatterbox cutoff):** **Never write a single large paragraph longer than 40 seconds of speech** (~100 words max; target **~60–95 words / ~20–35s**). Chatterbox TTS has a ~40-second generation limit and will cut off / truncate the ending of long paragraphs. Each chapter can (and should) span multiple paragraphs (`paragraphs: [2, 3, 4, ...]` in `video.config.json`) — split longer chapters into natural beats instead of one big block.
- **Pacing defaults:** Keep spoken sentences concise (~15–22 words) and treat ~60–95 words as a natural beat rhythm (don't artificially pad crisp short beats).
- **Don't recite long on-screen lists:** If 6–8 tools, repos, or items appear visually, name 2–3 representative examples out loud and move on like a human narrator.
- **Punctuation & formatting:** Replace em-dashes (`—`) and semicolons (`;`) with commas or periods; avoid ALL-CAPS phrases, raw file extensions, slashes, or math symbols in prose (show exact filenames, code, and formulas visually on screen).
- **Prevent Chatterbox stutter/loop traps:**
  - Avoid **doubled hyphenated words** (`matrix-matrix`, `back-to-back`, `step-by-step`).
  - Avoid **word-root echoes** (`runs a dry run`).
  - Avoid **identical consecutive sentence starters** (`With a ... With a ...`) or echoed phrases inside the same paragraph.
  - Space **PascalCase** terms (`PagedAttention` → `Paged Attention`).
  - Avoid awkward comparatives (e.g., `cleverer`) and dense currency phrasing near cues.

### Whisper-Safe `cueFrame()` Target Words
- Pick **unique**, single, unhyphenated, ordinary concrete English nouns or verbs per paragraph.
- **Avoid anchoring cues on:**
  - ALL-CAPS acronyms (`MCP`, `YAML`) or uncommon proper/brand names;
  - large-number scale words (`thousand`, `million` — Whisper often renders them as `,000`);
  - spelled-out decimals, compound number ranges, or homophones (`sign`/`sine`).
  - Anchor on a nearby ordinary word instead.

---

## 4. Step 3 — Sync, Verification & Autonomous Repair Loop

### Sync Command
Run the audio + alignment pipeline with a warm Colab session (uses default voice in `~/.mycli/.env`, so no `--voice` flag is needed):
```bash
mycli remotion sync -s tts --keep-session
```
`--keep-session` keeps the Colab GPU session alive across iterations so resyncs only regenerate modified paragraphs instead of cold-booting.

### Post-Sync Verification Checklist (Run After Every Pass)
1. **Complete artifacts:** Every paragraph in `content/voiceover.md` has a non-empty MP3 in `public/voiceover/` and JSON sidecar in `content/timings/`.
2. **Alignment result:** `content/timings/alignment_report.txt` reports `RESULT: PASS`.
3. **No TTS delivery defects or `< 40s` cutoffs:** No multi-word `extra words heard` (Chatterbox stutter/hallucination loops), no missing/truncated phrases (especially endings cut off by Chatterbox's ~40s per-paragraph limit), and no abnormal clip duration / speaking-rate outliers (long dead air or choked rush).
4. **Timeline & captions:** `src/generated/timeline.json` has `timingSource: "whisper"` for every clip and non-zero `totalFrames`; `content/subtitles.srt` and `content/youtube-chapters.txt` are populated.
5. **Actual `01-hook` duration (when `brandSting` is enabled after `01-hook`):** Verify `chapters[0].durationSeconds < 60` in `src/generated/timeline.json` now (avoid discovering slow TTS in Step 7 after Step 4 is already coded).
6. **Whisper `cueFrame()` check:** Every planned `cueFrame()` target word from `content/storyboard.md` appears in that paragraph's Whisper word list in `content/timings/*.json`. *(If audio is clean and only a planned cue word is missing, remap the cue in `content/storyboard.md` to an adjacent verified word already in `content/timings/*.json` — 0 resyncs needed.)*

### Retry vs. Benign Boundary
- **Must fix & resync:** `RESULT: FAIL`, multi-word `extra words heard` stutter loops, dropped/cut-off clauses, abnormal duration/dead-air outliers, missing Whisper timings, `01-hook` actual duration `>= 60s` (when `brandSting` is enabled after `01-hook`), or a missing cue word with no nearby verified replacement.
- **Remap cue only (0 resyncs):** Clean audio (`RESULT: PASS`, no stutters/drops) where a single planned `cueFrame()` word was transcribed differently by Whisper — switch the cue target in `content/storyboard.md` to an adjacent word already present in `content/timings/*.json`.
- **Benign (do not resync):** Whisper numeric/formatting diffs (`thousand` → `,000`, `100` vs `one hundred`, punctuation/hyphenation splits, or minor non-cue proper-noun spelling variants).

### Targeted Rephrasing Rules
- **Edit only failing paragraph(s)** in `content/voiceover.md` so cached clean clips are skipped on resync.
- **Never change paragraph count during routine rephrasing** (do not add, split, or merge paragraphs unless a paragraph is fundamentally over Chatterbox's ~40s cutoff and cannot be tightened under ~100 words — if splitting is unavoidable, update `content/storyboard.md`, `content/voiceover.md`, and `video.config.json` together so indices stay aligned).
- **Fix the root TTS trigger:** Apply the Chatterbox checklist above — break doubled/hyphenated words, word-root echoes, tongue-twisters, long nested clauses, PascalCase, or dense numbers/acronyms while keeping the original meaning.
- **Keep `content/storyboard.md` synced:** Update the matching voiceover paragraph (and any adjusted `cueFrame()` target word) in `content/storyboard.md` whenever you rephrase a line.

### Mode Behavior, Session Log & Retry Cap
- **Pass numbering:** `Pass 0` = initial sync; `Passes 1–4` = resync retries (**max 5 sync runs total**).
- **Voice in Auto Mode:** Always use the default voice configured in `~/.mycli/.env` unless the user explicitly supplied a `--voice` path.
- **Persist mid-loop state in gitignored `work/session-log.md`:** After each pass, log the current pass number (`Pass 0`–`Pass 4`), which paragraph(s) were rephrased and why (so a resumed session never repeats a failed phrasing or exceeds the 4-retry cap), and whether `--keep-session` left a warm Colab session active (for the Step 7 summary).
- **Normal Mode *(default)*:** Ask permission before running `sync` (or verify a user-run sync), report the verification results, and **stop** — wait for explicit human approval before rephrasing/resyncing or moving to Step 4.
- **Auto Mode:** Run the `sync → verify → targeted rephrase → resync` loop autonomously for up to **4 resync retries** after Pass 0.
  - Once all checks pass cleanly, run the **Post-Pass Subtitle Polish** below, then advance directly to Step 4 (keep `work/session-log.md` updated with rephrased paragraphs and the `--keep-session` Colab reminder for Step 7).
  - If any clip still fails after **Pass 4** (or if `mycli` hits an unrecoverable Colab/auth/network error), **stop and escalate** with the failing paragraph number(s), rephrases tried, and the `alignment_report.txt` excerpt.

### Post-Pass Subtitle Polish (`content/subtitles.srt`)
CI (`.github/workflows/render.yml`) copies the committed `content/subtitles.srt` verbatim — it never regenerates captions. Because `content/voiceover.md` uses TTS-friendly spellings and Whisper can mishear technical terms, polish `content/subtitles.srt` **once** after Step 3 reaches final `RESULT: PASS` (never during intermediate retry passes, and again after any later `mycli remotion timeline` / `sync` run):
- **Edit display text only** against `content/plan.md` (TTS → Caption pairs) and `content/storyboard.md`:
  - Restore canonical acronyms, PascalCase, and brand/tool names (`G G U F` → `GGUF`, `Paged Attention` → `PagedAttention`, `v L L M` → `vLLM`, `Laura` → `LoRA`).
  - Normalize spoken numbers, units, and symbols where natural for captions (`four bit` → `4-bit`, `three point five x` → `3.5x`, `one hundred` → `100`).
  - Fix Whisper mishearings, casing, and punctuation while keeping line wrapping readable (~42 chars/line, max 2 lines).
- **Hard guardrails — never:**
  - alter cue indices (`1`, `2`, `3`, ...) or `HH:MM:SS,mmm --> HH:MM:SS,mmm` timestamps;
  - merge, split, add, or delete cue blocks;
  - modify `content/voiceover.md` or `content/timings/*.json` during caption cleanup (those remain locked to spoken audio and `cueFrame()`).
