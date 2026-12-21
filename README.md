# Remotion App Screenshots

Generate App Store and Mac App Store marketing screenshots with Remotion across multiple apps, platforms (`iOS` and `macOS`), versions, and visual variants (`light`, `dark`, `fancy`, etc.). Each app manages its own theme, components, bundled Google Fonts, and raw screen captures.

## Project Structure

```text
public/fonts/                 # Shared bundled fonts reused by any app/component
public/apps/<App>/
  fonts/                      # Bundled .woff2/.ttf/.otf fonts (renders identically in Linux CI)
  shared/                     # App icons and shared graphics
  <Platform>/<Version>/       # Default raw UI captures
    <variant>/                # Optional per-variant raw captures (auto-falls back to default)

src/
  shared/
    types.ts                  # Shared types & createSlide helper
    presets.ts                # Default canvas sizes per platform
    ids.ts                    # Canonical target keys & Remotion-safe Still IDs
    assets.ts                 # resolveVariantAsset() with automatic fallback via getStaticFiles()
    fonts.ts                  # useAppFonts() + SHARED_FONTS / SHARED_FONT_FAMILIES
    Background.tsx            # Reusable glow/grid canvas background (any platform)
    ThumbnailBackground.tsx   # Thumbnail-style blueprint backdrop for macOS screens
  apps/
    registry.ts               # Central registry of all screenshot targets
    BYOKchat/
      theme.ts                # Brand colors, typography, and bundled Google Fonts
      components/             # BYOKchat macOS (light/dark/fancy) & iOS layouts
      macOS/1.0/index.ts      # BYOKchat_macOS_1.0 (variants: light, dark, fancy)
      iOS/1.4/index.ts        # BYOKchat_iOS_1.4 (default variant)
      iOS/1.8/index.ts        # BYOKchat_iOS_1.8 (variants: default, fancy; 9 slides each)
  Root.tsx                    # Registers all <Still>s grouped into Studio <Folder>s

scripts/
  render-screenshots.mjs      # Target validation & single/all-variant render script

.github/workflows/
  render.yml                  # Manual-only GitHub Actions render & prerelease workflow
```

## Default Canvas Sizes

Configured in `src/shared/presets.ts`:

- **iOS**: `1320 × 2868` (6.9" iPhone App Store screenshot)
- **macOS**: `2880 × 1800` (16:10 Retina Mac App Store screenshot)

## Current Targets

- `BYOKchat_macOS_1.0` (`src/apps/BYOKchat/macOS/1.0/index.ts`) — variants: `light`, `dark`, `fancy` (5 slides each)
- `BYOKchat_iOS_1.4` (`src/apps/BYOKchat/iOS/1.4/index.ts`) — default variant (3 slides)
- `BYOKchat_iOS_1.8` (`src/apps/BYOKchat/iOS/1.8/index.ts`) — variants: `default`, `fancy` (9 slides each)
- `Spokio_macOS_1.14` (`src/apps/Spokio/macOS/1.14/index.ts`) — variants: `light`, `dark` (7 slides each)

## Variant Raw-Image Fallback

Components resolve raw images with `resolveVariantAsset(assetDir, imageFile, variant)`:

1. If `public/<assetDir>/<variant>/<imageFile>` exists (e.g. `public/apps/BYOKchat/macOS/1.0/dark/01-chat-main.png`), that capture is used automatically.
2. Otherwise it falls back cleanly to `public/<assetDir>/<imageFile>`.

## Rendering via GitHub Actions (Manual Only)

The workflow in `.github/workflows/render.yml` runs **only on manual trigger** (`workflow_dispatch`):

1. Open **Actions → Render App Screenshots → Run workflow**.
2. Choose **App name** (`BYOKchat`), **Platform** (`macOS` or `iOS`), **Version** (`1.0`, `1.4`, or `1.8`), **Variant** (`all`, `light`, `dark`, `fancy`, or `default`), and **Format** (`png` or `jpeg`).
3. The workflow renders the selected variant(s) and publishes a **new GitHub prerelease** tagged `remotion-build-<OutputSlug>-<run_id>-<attempt>` containing:
   - All individual screenshot files (`*.png` / `*.jpg`)
   - A `.zip` bundle (`<OutputSlug>_screenshots.zip`)

### Downloading Rendered Screenshots

Release tags use the `remotion-build-` prefix so they work directly with `mycli`:

```bash
mycli remotion download --all
```

Or download the zip bundle with GitHub CLI:

```bash
gh release download <tag> --pattern '*.zip'
```

## CLI Usage

```bash
# List all discovered targets
npm run list

# Render all variants for BYOKchat macOS 1.0
npm run render -- --app BYOKchat --platform macOS --version 1.0 --variant all

# Render only the dark variant
npm run render -- --app BYOKchat --platform macOS --version 1.0 --variant dark

# Preview all apps/versions/variants in Remotion Studio
npm run dev
```
