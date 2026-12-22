# Agent Rules (`app-promo-kit`)

Follow these rules strictly. This repo is a plain npm-workspaces Remotion monorepo for generating App Store, Mac App Store, iPadOS, social, web, YouTube, and promo video launch kits for up to ~3 active apps.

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
  - `app.config.json` — single source of truth for platforms, versions, variants, stills, and videos.
  - `public/` — ONLY this app's captures, recordings, fonts, voiceovers, and shared icons.
  - `src/Root.tsx` — registers screenshots, standalone stills, and videos via `<AppPromoRoot>`.
- `.github/workflows/`:
  - `ci.yml` — fast PR/push validation + `sync-workflows --check` + `npm run typecheck` (no Chromium).
  - `render-stills.yml`, `render-video.yml`, `render-launch-kit.yml` — manual dispatch workflows (**`choice` / `boolean` inputs only; zero free-text `type: string` inputs**).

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
- **Promo videos** (`promo-vertical` `1080×1920`, `demo-wide` `1920×1080`):
  - May combine recreated animated React UI, real clips, voiceover, SFX, and captions.
  - On `promo-vertical` (9:16), keep key text/UI clear of the top ~150 px and bottom ~370 px (TikTok/Reels/Shorts overlays).
- **YouTube thumbnail** (`yt-thumbnail` `1280×720`):
  - Bold high-contrast typography (2–5 words), minimal noisy gradients so PNG stays **under 2 MB** (enforced in CI).

---

## 5. Step-by-Step Task Recipes

### Recipe A — Add a New App
1. Run:
   ```bash
   node packages/cli/src/scaffold-app.mjs --slug <slug> --name "<DisplayName>" --platforms ios,macos --version 1.0
   ```
2. Fill in `apps/<slug>/APP.md` with verified product facts, URLs, pricing, and claims guardrails.
3. Drop raw captures into `apps/<slug>/public/<Platform>/<version>/` and app icon into `apps/<slug>/public/shared/icon.png`.
4. Customize `apps/<slug>/src/Root.tsx` and `apps/<slug>/app.config.json`.
5. Run the **Before Finishing Gate** below.

### Recipe B — Add a New App Store Screenshot Version or Variant
1. Drop raw captures into `apps/<slug>/public/<Platform>/<new-version>/` (optional per-variant overrides go in `<new-version>/<variant>/`).
2. Create `apps/<slug>/src/screenshots/<Platform>/<new-version>/index.ts` exporting `ScreenshotTarget` / `ScreenshotTarget[]` (copy the latest existing version folder as a template).
3. Import and include it in `apps/<slug>/src/Root.tsx`.
4. Update `versions.<Platform>`, `activeVersion.<Platform>` (if making it active), and `variants.<Platform>` in `apps/<slug>/app.config.json`.
5. Run `node packages/cli/src/sync-workflows.mjs` so the new version/variant is registered in GitHub workflow `choice` dropdowns.
6. Run the **Before Finishing Gate** below.

### Recipe C — Add or Edit Marketing Stills (`icon`, `icon-mac`, `social-*`, `og-image`, `yt-thumbnail`)
1. Edit the corresponding `createStandaloneStill({ id: "...", ... })` entry in `apps/<slug>/src/Root.tsx` (or replace the template with a custom component under `apps/<slug>/src/components/`).
2. Ensure its ID is listed under `stills` in `apps/<slug>/app.config.json`.
3. Run the **Before Finishing Gate** below.

### Recipe D — Enable an App Preview (`ios-preview` / `mac-preview`)
1. Pre-encode the real recording (on a machine with `ffmpeg`, not heavy-encoded by agents):
   `sh packages/cli/src/prep-recording.sh ios-preview raw.mov apps/<slug>/public/recordings/ios-preview.mp4 0 24`
2. Set `videos["ios-preview"].enabled = true` in `apps/<slug>/app.config.json` and ensure `durationInFrames` in `apps/<slug>/src/Root.tsx` is between `15 * 30` (450) and `30 * 30` (900).
3. Run `node packages/cli/src/sync-workflows.mjs` and the **Before Finishing Gate** below.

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
