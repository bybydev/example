# Storyboard — <Video Title>

- **Target length:** <Set in Step 0 plan based on topic depth — avoid stretching or compressing to an arbitrary default> (quick calibration rule: **~175 words per finished minute** including padding — verify with `mycli remotion doctor --storyboard`)
- **Audience:** <Define your target viewer and depth>
- **Canvas & visual system (`src/theme/tokens.ts`, `src/ui/Stage.tsx`):** 1920×1080, 30 fps, full-canvas compact safe padding (`80px` X / `54px` Y → `1760×972px` live visual area)
  - Background: `#131B2E` (gradient to `#0F172A`) | Surface cards: `#1C2842` / `#253456` | Subtle border: `rgba(255,255,255,0.14)`
  - **Semantic color coding (keep consistent across every chapter):**
    - **Cyan (`#38BDF8`)** — Primary concept, baseline, parallel/efficient path
    - **Amber (`#F59E0B`)** — Contrasting concept, trade-off, cost/latency pressure
    - **Emerald (`#34D399`)** — Optimizations, wins, takeaways, positive outcomes
    - **Rose (`#FB7185`)** — Bottlenecks, failure modes, hard ceilings, warnings
  - Typography (`public/fonts/`, `src/theme/fonts.ts`): `Space Grotesk` (`display`) for titles & thumbnails, `Inter` (`sans`) for body & captions, `JetBrains Mono` (`mono`) for code, badges, and counters, `Caveat` (`handwritten`) for callout annotations.
  - Audio (`src/lib/audio.tsx`): `VoiceoverTrack` (`public/voiceover/*.mp3`), global `<BackgroundMusic />` mounted once in `src/Video.tsx` (`public/music/bg-ambient.mp3`, `volume={0.08}`), and typed `<Sfx />` cues (`public/sfx/*.mp3`).
- **Motion-design & anti-slide-deck rules:**
  - **Toolkit, not a fixed layout mold:** The starter chapters and `src/ui/` primitives are a minimal demo and optional building blocks — never blindly clone their card/grid look. Tailor each video's visual style, custom graphics/SVGs, layout composition, and pacing to its own topic and narrative.
  - **Use boxes sparingly & leave breathing room:** Laying diagrams, equations, SVGs, and charts directly on the open canvas is completely fine — don't try to fill every empty space or wrap everything in bordered cards. Keep layouts airy and easy to scan, using boxes where grouping genuinely adds clarity.
  - **Multi-paragraph chapters & `< 40s` Chatterbox hard limit:** Each chapter can (and should) use multiple paragraphs (e.g., `paragraphs: 2–4`) — never cram a whole chapter into one big paragraph. Keep every single paragraph strictly **under 40 seconds of speech** (~100 words max; target ~60–95 words / ~20–35s) or Chatterbox TTS will cut off the audio.
  - **Include drafted voiceover text per beat:** Write each beat's spoken narration directly inside `content/storyboard.md` so narration, visual layout, and `cueFrame()` words are reviewed together; in Step 2, derive and extract `content/voiceover.md` from these paragraphs (with light Chatterbox/TTS-friendly polish as needed — avoid doubled hyphenated words like `matrix-matrix`/`back-to-back`, echoed phrases inside one paragraph, semicolons, and unspaced PascalCase). Keep speech human: when showing a long list on screen (e.g., 6+ tools or agents), read only 2–3 representative examples out loud and move on.
  - **Write concise spatial choreography instead of ASCII wireframes:** Describe each beat as *Start → On `"cue"` → reframe/reveal* (2–4 lines) so motion, balance, and negative space are clear without boxy ASCII art. (See `docs/writing-and-tts.md` and `docs/visual-and-motion.md` for full rules.)
  - Use `<Stage>`'s default **transient chapter badge** (`0px` layout cost, fades out after `~2.5s`) — never pin a permanent header bar or 4-dot legend strip across every chapter.
  - **Busy illustration beats** (loops, pipelines, code + diagram splits, waterfalls, trees, shields): **no `<SectionTitle>` header/eyebrow/subtitle** — let the diagram fill the full canvas with labels inside its nodes/panels.
  - **Spacious thesis / roadmap / checklist beats:** keep a crisp single-line title only (no redundant narration subtitle).
  - **Progressive reveal & spatial reframing (no dimmed spoilers):** Open every beat visually alive on its first focal subject (centered or wide, zero empty dead space), then reveal subsequent panels, bars, rows, and columns fresh (`opacity: 0 → 1`) on exact single-word `cueFrame()` cues while earlier elements smoothly glide/reframe or hand off via a sub-beat — never pre-show future elements dimmed at `0.3` opacity. Pass `{ keepAtEnd: true }` to `sceneWindow()` on each chapter's last beat.

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Focus | Target Words | Est. Time |
| --- | --- | --- | --- | ---: | ---: |
| 01 — Hook | `01-hook` | 1 | Opening paradox & thesis (25–45s, < 60s) | ~90 | ~0:31 |
| 02 — Main Point | `02-main-point` | 2 *(real chapters typically use multiple, e.g. 2–4)* | Core visual breakdown (keep each para < 40s / ≤ 100 words) | ~80 | ~0:28 |
| 03 — Outro | `03-outro` | 3 | Recap + Spokio Studio CTA *(use separate paras in real videos)* | ~80 | ~0:28 |
| **Total** | **3 chapters** | **3 paras** | **Replace with real chapters** | **~250** | **~1:27** |

---

## Chapter 01 — Hook (`01-hook`, paragraphs: 1)

**Goal:** Open with a concrete hook or paradox, frame the core question, and establish the video's thesis — aim for **25–45 seconds (~70–120 spoken words)** and keep it **under 60 seconds** so the brand sting lands early.

- **Paragraph 1 — Opening Hook *(Spacious Thesis Beat)*:**
  - **Voiceover:** *"Welcome to this video. Replace this hook paragraph with your real opening narration."*
  - **Beat:** State the hook and showcase bundled fonts, SFX, music, and synced Whisper timing.
  - **Visuals:** Clean single-line `SectionTitle` (no redundant subtitle) + glowing thesis `Card` with handwritten `Caveat` note + 3-column `StatCallout` & `AnimatedNumber` strip.
  - **Motion & `cueFrame` cues:** On `"Replace"` → slide in thesis banner; on `"hook"` → `pop-in` SFX + stat cards; on `"narration"` → `chime-positive` SFX + handwritten annotation.

> **Brand sting** — after `01-hook` · 2.0s · silent (no voiceover) · configured in `video.config.json → brandSting`

---

## Chapter 02 — Main Point (`02-main-point`, paragraphs: 2)

**Goal:** Illustrate the script-to-timeline sync pipeline visually using full-canvas diagrams and SFX.

- **Paragraph 2 — Sync Pipeline *(Full-Canvas Busy Diagram Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Here is the main point. Split your script into one paragraph per blank line so each paragraph maps to one voiceover clip and one Whisper timing sidecar."*
  - **Beat:** Show `content/voiceover.md` splitting into `public/voiceover/*.mp3` and `content/timings/*.json` (+ `content/subtitles.srt`).
  - **Visuals & Choreography:** Full-canvas 3-column flow on `<Stage>`'s open backdrop (no `SectionTitle`). **Start:** `CodePanel` (`content/voiceover.md`) centered → **on `"maps"`:** glide `CodePanel` left and draw two separated `<SvgLink>` lanes right → **on `"voiceover"` / `"Whisper"`:** reveal stacked `NodeBox` targets (`public/voiceover/*.mp3` + `content/timings/*.json` with `MeterBar`) and bottom `CheckRow` (`content/subtitles.srt`).
  - **Motion & `cueFrame` cues:** On `"Split"` → `slide` SFX + reveal `CodePanel`; on `"maps"` → `magnetic-snap` SFX + draw `SvgLink` connectors; on `"voiceover"` → `data-blip` SFX + `MP3` packet; on `"Whisper"` → `success-ding` SFX + `JSON` packet + `MeterBar` to 100% + `CheckRow` active.

---

## Chapter 03 — Outro (`03-outro`, paragraphs: 3)

**Goal:** Close with a clean Spokio Studio CTA (like, subscribe, comment, thanks for watching, see you in the next one) while leaving YouTube's right-hand end-screen card zone unobstructed.

- **Paragraph 3 — Spokio Studio Outro *(Reusable `<OutroScene />`)*:**
  - **Voiceover:** *"If this helped, hit like, subscribe to Spokio Studio, and drop a comment below. Thanks for watching, and see you in the next one."*
  - **Visuals:** `<OutroScene />` (`src/ui/OutroScene.tsx`) with Spokio Studio lockup + animated YouTube-style cursor clicking `Like`, `Subscribe → Subscribed` (with ringing bell), and `Comment` on the left, keeping the right side clean open space for YouTube end-screen elements (no visible placeholder boxes).
  - **Motion & `cueFrame` cues:** On `"like"` → `mouse-click` + `pop-in` + Like ripple; on `"subscribe"` → `mouse-click` + `success-ding` + Subscribed flip & bell wiggle; on `"comment"` → `mouse-click` + `bubble-pop` + comment toast; on `"next"` → `chime-positive` + brighten handwritten sign-off.
