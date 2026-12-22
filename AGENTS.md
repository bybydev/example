# Agent Rules (`app-promo-kit`)

## Hard Machine & Execution Rules

- **Never run `npm install`, `npm ci`, or any `npm` / `npx` command that requires `node_modules`** (no package installs, no `tsc`, no `remotion render`, no `remotion still`, no `remotion studio`, no local builds).
- **This machine has limited hardware — never run heavy operations locally** (no Chromium/headless browser, no video encoding/transcoding, no bundling, no large file processing). Compilation, typechecking, rendering, and heavy media verification run on **GitHub Actions**.
- **Allowed local validation & scaffolding (lightweight, zero-dependency only)**:
  - `node packages/cli/src/validate.mjs` (validates configs, raw PNG/JPEG headers, referenced static assets, media size limits, and workflow choice parity)
  - `node packages/cli/src/list-apps.mjs` (lists discovered apps, versions, and enabled videos)
  - `node packages/cli/src/sync-workflows.mjs` (syncs workflow `choice` dropdowns and root `package.json` scripts from `apps/*/app.config.json`)
  - `node packages/cli/src/scaffold-app.mjs` (bootstraps a new app workspace from `apps/_template`)
  - Lightweight stdlib-only Python (`python3`) or Node (`node`) static inspection scripts that do not install dependencies or do heavy CPU/memory work.

## Repository Conventions

- **No Git LFS**: Keep recordings pre-encoded as compact H.264 clips (`< 20 MiB` recommended, `< 50 MiB` hard limit enforced by `validate.mjs`).
- **No free-text inputs in manual GitHub workflows**: Every new app, version, variant, or asset ID must be registered in the `choice` options of:
  - `.github/workflows/render-stills.yml`
  - `.github/workflows/render-video.yml`
  - `.github/workflows/render-launch-kit.yml`
- **Single source of truth**: Every app declares its platforms, versions, variants, and enabled videos in `apps/<app>/app.config.json`.
- **CI verification**: Rely on `.github/workflows/ci.yml` (`validate.mjs` + `npm run typecheck`) and the manual render workflows for typechecking, asset compliance (App Store RGB24 no-alpha PNGs, `< 2 MB` YouTube thumbnails, H.264/30fps/AAC/15–30s App Previews), and prerelease publishing.
