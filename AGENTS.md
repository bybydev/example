# Agent Rules (`app-promo-kit`)

Follow these rules strictly. This repo is a plain npm-workspaces Remotion monorepo for generating App Store, Mac App Store, iPadOS, social, web, YouTube, and promo video launch kits across multiple apps.

---

## 1. Hard Machine & Execution Rules

This machine has limited hardware. Compilation/typechecking can run locally when `node_modules` is already installed, while **all rendering, browser automation, and heavy media processing run on GitHub Actions**.

### Allowed Locally (Lightweight Only)
- **Validation & lint** (zero-dependency, runs in `< 1 s`):
  - `node packages/cli/src/validate.mjs`
  - `node packages/cli/src/validate.mjs --app <slug>`
- **App discovery, scaffolding & workflow sync** (zero-dependency):
  - `node packages/cli/src/list-apps.mjs`
  - `node packages/cli/src/sync-workflows.mjs` (and `--check`)
  - `node packages/cli/src/scaffold-app.mjs --slug <slug> --name "<Name>" ...`
- **TypeScript typechecking** *(ONLY when `node_modules/.bin/tsc` already exists — never install packages if missing)*:
  - `./node_modules/.bin/tsc -p packages/core/tsconfig.json --noEmit`
  - `./node_modules/.bin/tsc -p apps/<slug>/tsconfig.json --noEmit`
  - `npm run typecheck`

### Strictly Forbidden Locally
- **Never install or modify packages**: no `npm install`, `npm ci`, `npm update`, `yarn`, `pnpm`, `npx` (which may auto-download packages), `pip install`, or `brew install`.
- **Never run Remotion renders, Studio, Chromium, bundling, or heavy `ffmpeg` locally**:
  - No `remotion render`, `remotion still`, `remotion studio`, `remotion browser ensure`, `render-stills.mjs`, `render-video.mjs`, or headless browsers.
  - All rendering and asset compliance verification happen in **GitHub Actions**.

---

## 2. Repository Map & Scope Boundaries

- `packages/core` (`@promo-kit/core`): Shared catalog, `<AppPromoRoot>`, frames, backgrounds, audio/motion, and marketing templates. **Do not edit `packages/core` when working on a single app unless explicitly asked.**
- `packages/media` (`@promo-kit/media`): Shared fonts, 33 SFX MP3s, and ambient music mounted at `_shared/` during bundling.
- `packages/cli` (`@promo-kit/cli`): Workspace validation, workflow sync, scaffolding, rendering, verification, and release packaging scripts.
- `apps/<slug>/`: Self-contained Remotion workspace per app:
  - `APP.md` — **canonical product facts, pricing, URLs, brand tokens, and "Do Say / Never Say" guardrails. ALWAYS read `APP.md` + `app.config.json` first before exploring or writing any copy/stills/videos — never invent claims not listed in `APP.md`.**
  - `app-store/ios.md` & `app-store/macos.md` — live official App Store listing snapshots (title, description, What's New, live screenshot order) per platform.
  - `launch/` — app-bound social & launch metadata (`README.md`, `PROFILE.md`, `x.md`, `reddit.md`, `hacker-news.md`, `product-hunt.md`, `youtube.md`), updated in place before each release.
  - `app.config.json` — single source of truth for platforms, versions, variants, stills, and videos.
  - `public/` — ONLY this app's captures, recordings, fonts, voiceovers, and shared icons.
  - `src/Root.tsx` — registers screenshots, standalone stills, and videos via `<AppPromoRoot>`.
- `.github/workflows/`:
  - `ci.yml` — fast PR/push validation + `sync-workflows --check` + `npm run typecheck` (no Chromium).
  - `render-screenshots.yml` (**Render Screenshots**) — dedicated App Store screenshots only (`ios-shot-*`, `ipad-shot-*`, `mac-shot-*`).
  - `render-stills.yml` (**Render Stills**) — dedicated marketing stills only (`icon`, `icon-mac`, `social-*`, `og-image`, `yt-thumbnail`).
  - `render-videos.yml` (**Render Videos**) — dedicated video renders only (`app`, `video` ID such as `promo`/`demo`/`youtube`/`shorts`/`ios-preview`/`mac-preview`, and standard `format`: `portrait` / `landscape` / `square`).
  - All manual dispatch workflows use **`choice` / `boolean` inputs only; zero free-text `type: string` inputs**.

---

## 3. Remotion & Code Rules (Anti-Footgun Checklist)

`validate.mjs` statically enforces most of these rules — violations fail both locally and in CI:

1. **Always use Remotion media tags**:
   - Use `<Img src={staticFile("...")} />` — **never** raw `<img>`.
   - Use `<OffthreadVideo src={staticFile("...")} />` — **never** raw `<video>`.
2. **Use correct `staticFile()` paths**:
   - Paths are relative to `apps/<slug>/public/` (e.g. `"iOS/1.8/01-chat-hero.png"`, `"shared/icon.png"`, `"fonts/MyFont.woff2"`).
   - Shared media from `packages/media/assets/` uses `"_shared/..."` (e.g. `"_shared/sfx/pop-in.mp3"`, `"_shared/music/bg-ambient.mp3"`).
   - **Never** add a leading `/`, `"public/..."`, or legacy `"apps/<App>/..."`.
3. **Always bundle fonts offline**:
   - Load fonts via `useAppFonts(...)` with local `.woff2`/`.otf` files (`SHARED_FONTS` or `public/fonts/`).
   - **Never** reference `fonts.googleapis.com` or rely on macOS-only system fonts (CI renders on Linux).
4. **Keep video renders 100% deterministic**:
   - Drive all motion from `useCurrentFrame()` / `spring()` / `interpolate()`.
   - **Never** use `Math.random()` (use `random("seed")` from `remotion`), `requestAnimationFrame`, or CSS `transition` / `animation`.
5. **Strict TypeScript helpers**:
   - Cast JSON config imports as `rawConfig as unknown as AppPromoConfig`.
   - Wrap slides/stills/videos with `createSlide(...)`, `createStandaloneStill(...)`, and `createVideoTarget(...)`.
   - Keep Remotion IDs strictly `/^[a-zA-Z0-9-]+$/` (no spaces, dots, or underscores).
6. **No Git LFS**:
   - Store compact H.264 clips (`< 20 MiB` recommended, `< 50 MiB` hard limit enforced by `validate.mjs`) in standard Git.

---

## 4. Visual & Store Compliance Rules

- **App Store screenshots** (`ios-shot-*` `1320×2868`, `ipad-shot-*` `2064×2752`, `mac-shot-*` `2880×1800`):
  - Always use an **opaque full-bleed background** (CI strips alpha to RGB24 and rejects alpha channels).
  - `ipad-shot-*` is only required when `platforms.iPadOS: true`.
- **Icons** (`icon` `1024×1024`, `icon-mac` `1024×1024`):
  - Design mockups / marketing copies (the shipping icon lives in Xcode). Use `<AppIconStill treatment="ios" | "macos" />` from `@promo-kit/core`.
- **App Store Preview videos** (`ios-preview` `886×1920`, `mac-preview` `1920×1080`):
  - Must use **real app screen recordings** (`<AppPreviewVideo>`), strictly **15–30 seconds**, **30 fps**, H.264 `yuv420p`, with an **AAC audio track** (App Store Connect rejects silent previews).
- **Promo / demo / YouTube / shorts videos** (`promo`, `demo`, `youtube`, `shorts`, or any custom slug):
  - Declare supported standard formats in `app.config.json` (`portrait` `1080×1920`, `landscape` `1920×1080`, `square` `1080×1080`); never ask for manual pixel sizes. Decide burned-in captions per video in code.
  - May combine recreated animated React UI, real clips, voiceover, SFX, and captions.
  - Format layout implementation is an **opaque internal choice per video** behind its single `createVideoTarget` entry: depending on the request, a video may use either a single responsive composition or dedicated per-format compositions (e.g., `formats/landscape.tsx`, `formats/portrait.tsx`, `formats/square.tsx` sharing data/theme/components). On `portrait` (9:16), fill the full `1080×1920` canvas cleanly with balanced margins (~64–96 px) unless explicitly authoring a Shorts/TikTok/Reels-overlay cut.
- **YouTube thumbnail** (`yt-thumbnail` `1280×720`):
  - Bold high-contrast typography (2–5 words), minimal noisy gradients so PNG stays **under 2 MB** (enforced in CI).

---

## 5. Workspace Skills & Task Recipes

Detailed, task-specific runbooks live under `.agents/skills/` (loaded on demand to save context):
- `.agents/skills/onboard-app/SKILL.md` — bootstrap a new app workspace or refresh `apps/<slug>/APP.md`
- `.agents/skills/app-store-screenshots/SKILL.md` — add/edit iOS, iPadOS, or macOS App Store screenshots, versions, and variants
- `.agents/skills/marketing-stills/SKILL.md` — add/edit `icon`, `icon-mac`, `social-*`, `og-image`, and `yt-thumbnail`
- `.agents/skills/promo-video/SKILL.md` — add/edit App Previews (`ios-preview`, `mac-preview`) and promo videos (`promo`, `demo`, `youtube`, `shorts`, etc.)
- `.agents/skills/launch-copy/SKILL.md` — create or update app-bound social launch metadata in `apps/<slug>/launch/` (X, Reddit, Hacker News, Product Hunt, YouTube, evergreen profile & FAQ)

### Quick Commands
- New app: `node packages/cli/src/scaffold-app.mjs --slug <slug> --name "<DisplayName>" --platforms ios,macos --version 1.0`
- Sync GitHub workflow dropdowns after adding an app/version/variant/video: `node packages/cli/src/sync-workflows.mjs`
- Pre-encode real recording for App Preview (on a machine with `ffmpeg`): `sh packages/cli/src/prep-recording.sh ios-preview raw.mov apps/<slug>/public/recordings/ios-preview.mp4 0 24`

---

## 6. Mandatory "Before Finishing" Gate

Before reporting any task complete, always run these lightweight commands and fix every error:

```bash
node packages/cli/src/sync-workflows.mjs --check
node packages/cli/src/validate.mjs
./node_modules/.bin/tsc -p packages/core/tsconfig.json --noEmit
./node_modules/.bin/tsc -p apps/<edited-app>/tsconfig.json --noEmit
```

*(Or `npm run typecheck` to check every workspace at once. Never finish with validation or typecheck errors remaining.)*
