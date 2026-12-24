import React from "react";
import { AbsoluteFill } from "remotion";
import { timeline } from "./lib/timeline";
import { TOKENS } from "./theme/tokens";

export type ThumbnailVariant = {
  /** Unique Remotion <Still id="..." /> (must not be "Thumbnail"). */
  id: string;
  /** Optional output slug (e.g. "b" or "thumbnail-b" -> out/thumbnail-b.png). Defaults to kebab-case of id. */
  slug?: string;
  /** 1280x720 thumbnail component. */
  component: React.FC;
};

/**
 * Starter placeholder only — replace completely in Step 5 for every new video.
 * Follow `docs/visual-and-motion.md` Section 5 (do not inherit placeholder layout or colors):
 * - Primary `Thumbnail`: 2-column split (left giant 2–3 line title keywords with high-contrast
 *   color pop such as white + `TOKENS.colors.accentRose` `#FB7185`, right bespoke visual/SVG).
 * - `EXTRA_THUMBNAILS`: creative contrasting B/C variants for YouTube Test & Compare.
 * - Keep `YOUTUBE_SAFE_ZONES.thumbnailDurationBadge` (bottom-right) unobstructed on all variants.
 */
export const Thumbnail: React.FC = () => {
  return (
    <AbsoluteFill
      style={{
        backgroundColor: TOKENS.colors.background,
        backgroundImage: TOKENS.colors.backgroundGradient,
        color: TOKENS.colors.textPrimary,
        fontFamily: TOKENS.fonts.display,
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        padding: 72,
        textAlign: "center",
      }}
    >
      <div style={{ fontSize: 76, fontWeight: 700, letterSpacing: "-0.03em" }}>
        {timeline.title}
      </div>
    </AbsoluteFill>
  );
};

/**
 * Optional A/B/C thumbnail variants for YouTube Test & Compare (up to 3 total with `Thumbnail`).
 * Entries added here are auto-registered as 1280x720 `<Still>`s in `src/Root.tsx` and rendered
 * to `out/thumbnail-*.png` by `scripts/render-thumbnails.mjs`.
 *
 * Use string literals for `id` (and optional `slug`) so CI discovers every variant automatically:
 *
 * export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
 *   { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
 *   { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
 * ];
 */
export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [];
