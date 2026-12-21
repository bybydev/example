# Shared Fonts (`public/fonts/`)

Bundled variable `.woff2` fonts copied from `remotion-youtube-template` for offline-safe, deterministic rendering in Remotion Studio and GitHub Actions (`ubuntu-latest`). They are shared across all apps and can be used from any component.

## Available Fonts

| Token | Font Family | File | Weights | When to use |
| --- | --- | --- | --- | --- |
| `SHARED_FONT_FAMILIES.sans` | `Inter` | `Inter-Variable.woff2` | `100 900` | Body copy, UI labels, cards, and captions. |
| `SHARED_FONT_FAMILIES.mono` | `JetBrains Mono` | `JetBrainsMono-Variable.woff2` | `100 800` | Code blocks, terminal output, badges, and numeric counters. |
| `SHARED_FONT_FAMILIES.display` | `Space Grotesk` | `SpaceGrotesk-Variable.woff2` | `300 700` | Headlines, hero titles, big stats, and thumbnails. |
| `SHARED_FONT_FAMILIES.handwritten` | `Caveat` | `Caveat-Variable.woff2` | `400 700` | Handwritten-style margin notes, callouts, and labels. |

## Usage

```tsx
import { useAppFonts, SHARED_FONTS, SHARED_FONT_FAMILIES } from "../../shared/fonts";

export const MySlide: React.FC = () => {
  useAppFonts(SHARED_FONTS);

  return (
    <div style={{ fontFamily: SHARED_FONT_FAMILIES.display }}>
      Space Grotesk headline
    </div>
  );
};
```

`useAppFonts()` registers the `.woff2` files via the browser `FontFace` API + Remotion's `staticFile()` and uses `delayRender()` / `continueRender()` so rendering waits until the fonts are ready.

App-specific fonts remain under `public/apps/<App>/fonts/` and are loaded with that app's `FontSpec` list (e.g. `BYOKCHAT_FONTS`, `SPOKIO_FONTS`).
