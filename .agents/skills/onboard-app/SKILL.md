---
name: onboard-app
description: >-
  Use this skill when bootstrapping a brand-new app workspace in `apps/<slug>/` or refreshing
  `apps/<slug>/APP.md` with verified facts from an official app or website repository.
---

# Onboard New App or Refresh `APP.md` Runbook

Use this runbook to add a new app (up to ~3 active apps) or keep an existing app's canonical `APP.md` accurate.

## 1. Bootstrap a New App Workspace
Run the zero-dependency scaffolder (creates `apps/<slug>/`, seeds `APP.md`, and auto-syncs workflow `choice` dropdowns and root `package.json`):
```bash
node packages/cli/src/scaffold-app.mjs \
  --slug <slug> \
  --name "<DisplayName>" \
  --tagline "<One-line tagline>" \
  --platforms ios,macos \
  --version 1.0 \
  --variants default
```
- Include `ipad` in `--platforms` **only** if the app officially ships on iPadOS.
- Confirm the slug matches lowercase `/^[a-z][a-z0-9-]{1,30}$/`.

## 2. Populate or Refresh `apps/<slug>/APP.md`
Inspect the app's official source repo and website repo (README, `project.yml`/`Info.plist`, pricing page, commerce docs, changelogs) and record **only verified facts** in `apps/<slug>/APP.md`:
1. **Identity & Links**: Exact user-facing display name/casing, tagline, website URL, App Store URL + platform query links, bundle ID.
2. **Supported Platforms & OS Requirements**: Exact minimum iOS/macOS versions, explicit note if iPadOS is NOT supported.
3. **Verified Core Features & Exact Numbers**: Only shipped capabilities and real counts (providers, voices, themes, formats).
4. **Pricing & Plans**: Free vs Pro limits, Universal Purchase status, reference US prices, and any key caveats (e.g. BYOK keys billed separately).
5. **Claims Guardrails ("Do Say / Never Say")**: Explicit boundaries to prevent hallucinated claims or policy rejections.
6. **Brand & Visual Direction**: Bundled font families, primary/secondary hex tokens, icon file path.
7. **Current Asset Inventory**: What exists under `apps/<slug>/public/` vs what is still pending.

Keep `APP.md` concise (~70–120 lines) so any agent can read it in one step.

## 3. Add Initial Assets & Customize `Root.tsx`
1. Place the 1024×1024 icon at `apps/<slug>/public/shared/icon.png` and raw captures under `apps/<slug>/public/<Platform>/<version>/`.
2. Update `apps/<slug>/src/Root.tsx` to register `icon`, `icon-mac` (if macOS), screenshots, and marketing stills.
3. Re-sync workflows whenever `versions`, `variants`, `stills`, or enabled `videos` change in `app.config.json`:
   ```bash
   node packages/cli/src/sync-workflows.mjs
   ```

## 4. Verification Gate (Required Before Finishing)
```bash
node packages/cli/src/sync-workflows.mjs --check
node packages/cli/src/validate.mjs
./node_modules/.bin/tsc -p packages/core/tsconfig.json --noEmit
./node_modules/.bin/tsc -p apps/<slug>/tsconfig.json --noEmit
```
