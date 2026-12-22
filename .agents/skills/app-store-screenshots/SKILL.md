---
name: app-store-screenshots
description: >-
  Use this skill when creating, editing, or versioning App Store, iPadOS, or Mac App Store
  screenshots (`ios-shot-*`, `ipad-shot-*`, `mac-shot-*`) or adding visual variants (`default`,
  `light`, `dark`, `fancy`) for an app in `apps/<slug>/`.
---

# App Store Screenshots Runbook

Follow these exact steps whenever adding or updating App Store screenshots for an app.

## 1. Read Canonical Truth First
1. Read `apps/<slug>/APP.md` (verified features, exact numbers, brand tokens, and "Do Say / Never Say" guardrails).
2. Read `apps/<slug>/app.config.json` (enabled platforms, `activeVersion`, `versions`, `variants`).
3. **Never** create `ipad-shot-*` if `platforms.iPadOS` is `false`. **Never** invent claims not in `APP.md`.

## 2. Canvas & Compliance Specs
| Platform | Canonical IDs | Size (px) | Rules |
|---|---|---|---|
| iOS | `ios-shot-01`..`N` | `1320 × 2868` | Opaque full-bleed background (CI strips & rejects alpha) |
| iPadOS | `ipad-shot-01`..`N` | `2064 × 2752` | Opaque full-bleed background; only when `platforms.iPadOS: true` |
| macOS | `mac-shot-01`..`N` | `2880 × 1800` | Opaque full-bleed background; clean app window framing |

- Default starter set is `01`–`05` (hero first, then one focused feature per slide), up to Apple's max of 10.
- Use `<Img src={staticFile("...")} />` (never `<img>`) and bundled fonts via `useAppFonts(...)`.

## 3. Add a New Version or Variant
1. Place raw captures under `apps/<slug>/public/<Platform>/<version>/`.
   - Optional per-variant overrides go in `apps/<slug>/public/<Platform>/<version>/<variant>/`.
   - Components resolve captures via `resolveVariantAsset(assetDir, imageFile, variant)` from `@promo-kit/core` (auto-falls back to the default folder).
2. Create or edit `apps/<slug>/src/screenshots/<Platform>/<version>/index.ts`:
   - Copy the latest existing version folder in that app as a starting template.
   - Wrap every slide with `createSlide({ slug, component, props })` from `@promo-kit/core`.
   - Keep `assetDir` and `mainImage` relative to `apps/<slug>/public/` (e.g. `"iOS/1.9/01-hero.png"` — never `"public/..."` or `"apps/<App>/..."`).
3. Import and register the target(s) in `apps/<slug>/src/Root.tsx` inside `<AppPromoRoot screenshots={[...]} />`.
4. Update `apps/<slug>/app.config.json`:
   - Add `<version>` to `versions.<Platform>` (and `activeVersion.<Platform>` if making it the active version).
   - Add any new variant name to `variants.<Platform>`.
5. Sync GitHub workflow `choice` dropdowns so the new version/variant can be picked manually:
   ```bash
   node packages/cli/src/sync-workflows.mjs
   ```

## 4. Verification Gate (Required Before Finishing)
Never run Remotion renders locally. Run these lightweight checks and fix every error:
```bash
node packages/cli/src/sync-workflows.mjs --check
node packages/cli/src/validate.mjs --app <slug>
node packages/cli/src/validate.mjs
./node_modules/.bin/tsc -p apps/<slug>/tsconfig.json --noEmit
```
