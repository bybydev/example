# Visual Design, Motion, Toolkit & Step-4 Audit Guide

Read this guide before **Step 4** (`src/chapters/`) and **Step 5** (`src/Thumbnail.tsx`).

> **Toolkit, NOT a layout mold:** Starter chapters (`src/chapters/01-hook`, `02-main-point`) and `src/ui/` primitives are a starting toolkit and minimal demo — never a rigid layout template. Tailor bespoke SVG illustrations, diagrams, typography, and pacing to fit the video's topic and storyboard. Delete unused starter chapter folders once replaced.

---

## 1. Hard Invariants (Never Break)

- **No dimmed spoilers or ghost hacks:** Never pre-render upcoming panels, rows, or answers at dimmed opacity (`0.3`–`0.4`) or use ghost-opacity hacks (`Math.max(0.95, spring)`). Every element either belongs to the opening sentence from frame 0 or enters fresh (`0 → 1`) on its `cueFrame()` word. *(Bare structural scaffolds like axes or empty table headers are fine — never upcoming answers.)*
- **No CSS opacity overwrite bugs:** Never place `opacity: ...` *before* `...slideUpStyle(...)` in the same style object (`slideUpStyle` sets `opacity` and overwrites it). Drive `opacity` + `transform` directly from `springAt()`, or apply conditional opacity on an inner wrapper.
- **No jumping flex stacks:** Never conditionally mount elements inside a `justifyContent: "center"` flex stack — each new item makes earlier elements violently jump upward. Use fixed `top` coordinates or `justifyContent: "flex-start"` + smooth `translateY` reframing.
- **Lock geometry before drawing SVG connectors:**
  - Set explicit heights (or shared layout constants) on cards connected by vertical arrows so arrows start and end flush against card borders — never floating ~100px away from an auto-height box.
  - Separate forward and return arrows into distinct lanes (e.g., `y = 250` forward / `y = 355` return, or 4-node rectangle/diamond polygon loops) so straight `<SvgLink>` lines and `<SvgPacket>` labels never collide.
- **No `clipPath` split-wipes across full-width text blocks:** They slice sentences in half. Use side-by-side spatial reframing for *"Before vs. After"* or *"Human View vs. Raw Token View"* comparisons.
- **No permanent header/legend chrome:** `<Stage>` defaults to `transientHeader={true}` and `compactPadding={true}` (`54px` Y / `80px` X → **`1760×972` live canvas**). Never pin a permanent header bar or 4-dot legend strip across every chapter. Avoid placing top headers over the transient chapter badge (`top: 26`, fades by `~2.8s`) during a chapter's first `2.5s`.
- **Calm opening, chapter breath & beat persistence:**
  - Keep `video.config.json → timing` at `defaultLeadSeconds: 0.5` and `defaultTailSeconds: 0.3`.
  - In `01-hook`, keep frame 0 visually alive (`sceneWindow(..., { fadeInFrames: 0, ... })` with an immediately visible framing element) and avoid firing a `whoosh` SFX at frame 0.
  - Pass `{ keepAtEnd: true }` to `sceneWindow()` on the last paragraph of every chapter so visuals stay calm across `chapterGapSeconds` (`<OutroScene />` already applies `{ keepAtEnd: true }` internally).
- **Audio hygiene:** `<BackgroundMusic />` is mounted globally once in `src/Video.tsx` (never inside a chapter). Trim long SFX (`typing-loop`, `clock-tick`, `power-up`, `bass-drop`, `riser-short`) with `durationInFrames` and lower `volume`.

---

## 2. Strong Layout & Pacing Defaults (`1760×972` Live `<Stage>`)

Follow these defaults unless a specific scene genuinely calls for a different composition (e.g., a balanced full-canvas architecture map, timeline, or derivation established from frame 0):

1. **Group related rows by flow — avoid opposite-edge pinning:**
   - Avoid pinning `top: 30` + `bottom: 50` on beats whose combined content height is `< 750px` (creates a dead vertical gap in the middle).
   - Anchor Row 2 relative to Row 1 (e.g., `top: row1Bottom + 48`) or place both in a centered flex column (`40–64px` gap) so breathing room sits cleanly on the outer margins.
2. **Start centered, then reframe smoothly (for progressive / multi-subject beats):**
   - Open on Subject 1 centered horizontally and vertically — not pinned to the left edge beside ~70% blank space waiting for Subject 2.
   - When Subject 2 or Row 2 enters on its spoken cue, glide Subject 1 left or up via `interpolate(cueSpring, [0, 1], [centerOffset, finalOffset])` as Subject 2 springs in (`opacity: 0 → 1`, mounted once `p > 0.01`).
   - For progressive horizontal card rows (`1 → 2 → 3 → 4`), shift one shared wrapper by `translateX(centerOffset)` so the visible subset stays centered.
3. **Respect natural safe zones without wasting canvas:**
   - **Spacious / medium-height beats:** Centering naturally leaves `~150–220px` of clean bottom margin clear of YouTube's hover scrub bar (`~100px`) and optional CC (`~120–150px`). Keep a crisp single-line title (eyebrow only when introducing a new pillar/roadmap) and skip redundant subtitles.
   - **Full-canvas busy diagrams** (loops, pipelines, code + diagram splits, waterfalls, orbital diagrams, matrices): omit `<SectionTitle>` (or fade a brief setup title out before expanding) so the diagram owns the full `1760×972` stage, label inside the diagram itself, and keep critical small text out of the bottom `~60px`.
4. **Voiceover sync & pacing:**
   - Anchor cues to the start of a concept, not the final word of a beat — aim for at least `2.5–4s` on screen for major callouts/cards before fade-out (avoid anchoring big reveals at `>92%` into a clip).
   - For `6–10s` conceptual setups before Item #1 is spoken, use a clean centered opening sub-beat that hands off when Item #1 arrives, keeping max static holds under `~6–7s`.
5. **Lighter framing (use boxes sparingly):**
   - Lay big triangles, flow diagrams, SVGs, equations, bars, and hero headlines directly on `<Stage>`'s open grid backdrop with comfortable negative space rather than wrapping every label in a `<Card>`. Use `<Card>` selectively where grouping or contrast genuinely helps.

---

## 3. Shared Toolkit Quick-Index

- **Chapter isolation & assets:** One folder per chapter under `src/chapters/<id>/index.tsx`, registered in `src/chapters/index.ts` and `video.config.json`. Place custom chapter media under `public/assets/<chapter-id>/` and load via Remotion's `staticFile()`.
- **Tokens & fonts:** `src/theme/tokens.ts` (`TOKENS`, `SemanticTone`, `TONE_STYLES`, `YOUTUBE_SAFE_ZONES`), `src/theme/fonts.ts` (`TOKENS.fonts.sans/mono/display/handwritten` — see [public/fonts/README.md](../public/fonts/README.md)).
- **Layout & UI (`src/ui/`):** `Stage.tsx`, `primitives.tsx` (`SceneBeat`, `Card`, `Pill`, `SectionTitle`, `DataChip`, `MeterBar`, `AnimatedNumber`, `StatCallout`, `GaugeRing`, `StackedBar`, `StepperBar`), `OutroScene.tsx` (`startFrame`, `showEndScreenGuides`).
- **Diagrams (`src/ui/diagrams.tsx`):** `NodeBox`, `CodePanel`, `CheckRow`, `SvgLink`, `SvgPacket`, `SvgPathDraw`.
- **Math & LaTeX (`src/ui/math.tsx`):** `Latex`, `EquationBlock`, `EquationSteps`, `texTone`, `texColor` — synchronous `katex` rendering with automatic `delayRender()` font-load gating (tree-shaken out when unused; unboxed by default; prefer `String.raw` for LaTeX strings so `\f`/`\t`/`\n` aren't eaten by JS escapes).
- **Logos & icons:** `src/ui/logos.tsx` (`BrandLogo`, `BrandChip` — see [public/assets/logos/README.md](../public/assets/logos/README.md)) and `lucide-react`.
- **Timing & motion:** `src/lib/timeline.ts` (`chapterById`, `chapterClips`, `wordFrame` — exact match before prefix fallback) and `src/ui/motion.ts` (`clipRange`, `cueFrame`, `sceneWindow`, `fadeIn`, `progressBetween`, `springAt`, `slideUpStyle`, `stagger`, `pulse`).
- **Audio & SFX:** `src/lib/audio.tsx` (`<Sfx name="pop-in" from={cueFrame(...)} />`, `<BackgroundMusic />`), [public/sfx/README.md](../public/sfx/README.md), [public/music/README.md](../public/music/README.md).
- **Thumbnails (`src/Thumbnail.tsx`):** Primary `Thumbnail` (`1280×720` → `out/thumbnail.png`) plus optional `EXTRA_THUMBNAILS` (`{ id, slug, component }` using string literals) auto-registered in `src/Root.tsx` and rendered by `scripts/render-thumbnails.mjs`. Keep the bottom-right corner clear for YouTube's duration badge (`YOUTUBE_SAFE_ZONES.thumbnailDurationBadge`).

---

## 4. Mandatory Post-Step-4 Audit Rubric

Before advancing from Step 4 to Step 5, audit **every chapter and beat** against `src/generated/timeline.json` and the spoken clips, and fix every issue cleanly:

- [ ] **Pacing:** Reveals track narration smoothly (not bunched into a 2-second burst or rushed).
- [ ] **Empty screens:** Zero blank lead-ins, dead gaps between `sceneWindow()` windows, or unmounted frame-0 states.
- [ ] **Layout balance & vertical flow:** No opposite-edge `top`/`bottom` pinning creating vertical dead zones on `<750px` beats; progressive subjects start centered and reframe smoothly (including self-centering card rows); no conditional mounts inside `justifyContent: "center"` flex stacks; no header collision with `top: 26` chapter badge in the first `2.5s`.
- [ ] **SVG geometry & safe zones:** Explicit heights/shared coordinates keep arrows flush against borders; forward/return arrow lanes never collide; no `clipPath` split-wipes slicing text; bottom safe zones respected (`~60px` on busy diagrams, `~150–220px` naturally on medium beats).
- [ ] **Long static holds:** No extended dead stretches (`>6–7s`) without visual progression, emphasis, or motion while narration continues.
- [ ] **Premature spoilers:** No `opacity: 0.3` dimmed spoilers, `Math.max(0.95, spring)` ghost hacks, or elements appearing before their spoken cue.
- [ ] **Late / cut-off cues:** Major callouts land early enough for `>= 2.5–4s` settle time (not `>92%` into a clip or clipped by `fadeOutFrames`), and `{ keepAtEnd: true }` is set on each chapter's last beat.
- [ ] **Voiceover sync:** Every `cueFrame()` word exists in its exact clip, uses the right `nth` index when repeated, and lands on the intended spoken phrase (no silent fallback drift).

---

## 5. YouTube Thumbnail Rules (Step 5 — Primary + B/C Variants)

All thumbnails render at **`1280×720`** from `src/Thumbnail.tsx` using the channel's dark technical blueprint palette (`TOKENS` / `TONE_STYLES`).

### Primary `Thumbnail` (`out/thumbnail.png`) — Signature Channel Style *(Required)*
The primary `Thumbnail` export **must** follow the channel's signature 2-column split layout:
- **Left column — Title Keywords (~48–50% width, vertically centered, left-aligned):**
  - **Giant 2–3 line headline** containing the core **title keywords** — bold, high-contrast, and legible at mobile sizes (pick whatever color pairing/emphasis fits the topic rather than forcing one fixed color combo).
  - **Optional supporting accents** only when they strengthen the hook (e.g., a short eyebrow pill above, a compact metric/contrast pill below, or small relevant brand logo tiles + short descriptor).
- **Right column — Bespoke Illustration (~50–52% width):**
  - A crisp, high-contrast **custom illustration or SVG diagram** visually representing the core concept (clean geometry, clear icons, short 1–2 word labels, generous negative space — not a generic text-heavy card stack).
  - Keep critical labels well clear of the bottom-right duration badge.

### Variants B & C (`EXTRA_THUMBNAILS` → `out/thumbnail-b.png`, `out/thumbnail-c.png`) — Creative Exploration
- **Full creative freedom on composition and hook angle:** Variants B and C are for YouTube Test & Compare and should test genuinely different visual concepts and layouts rather than minor text tweaks of the primary thumbnail (e.g., dramatic benchmark/stat clash, bold before-vs-after split, centered hero visual, curiosity-gap hook, or editorial typography).
- Still keep headlines short (`2–5` large mobile-legible words), avoid dense small text, stay cohesive with the channel's dark technical palette, and keep every variant uncluttered.

### Hard Technical & Safe-Zone Invariants (All 3 Variants)
- **Bottom-right duration badge safe zone:** Keep `YOUTUBE_SAFE_ZONES.thumbnailDurationBadge` (`x: 1030..1280, y: 610..720` on `1280×720`) clear of text, numbers, badges, or crucial diagram labels on **every** variant.
- **CI AST-literal rules for `EXTRA_THUMBNAILS`:** `scripts/render-thumbnails.mjs` statically parses `src/Thumbnail.tsx` without executing it, so:
  - `EXTRA_THUMBNAILS` **must** be an exported **array literal** (no `.map()`, helper function, or variable reference).
  - Every entry **must** be an **object literal** with string-literal `id` (unique, never `"Thumbnail"`) and optional string-literal `slug` (unique, never `"thumbnail"`):
    ```tsx
    export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
      { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
      { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
    ];
    ```
  - No `src/Root.tsx` edits are required — `Root.tsx` auto-registers every entry in `EXTRA_THUMBNAILS`.
