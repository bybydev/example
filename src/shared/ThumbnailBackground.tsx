import React from "react";
import { useVideoConfig } from "remotion";
import { Background, LINEAR_FALLOFF, type Glow } from "./Background";

/**
 * Dark technical blueprint backdrop extracted from the ThumbFrame wrapper in
 * remotion-video-ai-engineer-roadmap-2027/src/Thumbnail.tsx.
 */
export const THUMBNAIL_BACKDROP = {
  color: "#131B2E",
  gradient: "linear-gradient(160deg, #19243D 0%, #131B2E 52%, #0F172A 100%)",
  gridColor: "255,255,255",
  gridOpacity: 0.045,
  /** 52px grid cells on the 1280x720 thumbnail (shorter side / 52). */
  gridDivisions: 720 / 52,
  /** Top-right glow center (x, y in canvas fractions) and transparent stop. */
  glowAPosition: [0.8, 0.18] as const,
  glowAStop: 0.46,
  /** Bottom-left glow center (x, y in canvas fractions) and transparent stop. */
  glowBPosition: [0.1, 0.88] as const,
  glowBStop: 0.44,
} as const;

/** The three glow pairs used by the source video's A/B/C thumbnail variants. */
export const THUMBNAIL_BACKDROP_VARIANTS = {
  /** Primary Thumbnail: rose top-right + cyan bottom-left */
  "rose-cyan": {
    glowA: "#FB7185",
    glowAOpacity: 0.2,
    glowB: "#38BDF8",
    glowBOpacity: 0.22,
  },
  /** ThumbnailB: cyan top-right + rose bottom-left */
  "cyan-rose": {
    glowA: "#38BDF8",
    glowAOpacity: 0.2,
    glowB: "#FB7185",
    glowBOpacity: 0.2,
  },
  /** ThumbnailC: emerald top-right + rose bottom-left */
  "emerald-rose": {
    glowA: "#34D399",
    glowAOpacity: 0.22,
    glowB: "#FB7185",
    glowBOpacity: 0.16,
  },
} as const;

export type ThumbnailBackdropVariant =
  keyof typeof THUMBNAIL_BACKDROP_VARIANTS;

export type ThumbnailBackgroundProps = {
  /** Named glow pair; defaults to the primary thumbnail's "rose-cyan". */
  variant?: ThumbnailBackdropVariant;
  /** Top-right glow color (hex or "r,g,b"); overrides the variant color. */
  glowA?: string;
  glowAOpacity?: number;
  /** Bottom-left glow color (hex or "r,g,b"); overrides the variant color. */
  glowB?: string;
  glowBOpacity?: number;
  /** Subtle blueprint grid; defaults to true */
  grid?: boolean;
  gridColor?: string;
  gridOpacity?: number;
  gridDivisions?: number;
  /** Base CSS background; defaults to the thumbnail navy gradient */
  base?: string;
  /** Slow glow drift for videos; leave off for stills */
  animate?: boolean;
  style?: React.CSSProperties;
  children?: React.ReactNode;
};

function glowRadiusFraction(
  x: number,
  y: number,
  stop: number,
  width: number,
  height: number,
  baseSize: number
): number {
  const cx = x * width;
  const cy = y * height;
  // CSS `radial-gradient(circle at x y, ...)` defaults to farthest-corner.
  const dx = Math.max(cx, width - cx);
  const dy = Math.max(cy, height - cy);
  const endRadius = Math.hypot(dx, dy) * stop;
  return endRadius / (baseSize * 1.4);
}

/**
 * Reusable thumbnail-style blueprint backdrop for macOS screenshots (and any
 * other canvas): navy diagonal gradient, subtle square grid, and two corner
 * glows. Glow colors/opacities can follow each app's accent palette.
 */
export const ThumbnailBackground: React.FC<ThumbnailBackgroundProps> = ({
  variant = "rose-cyan",
  glowA,
  glowAOpacity,
  glowB,
  glowBOpacity,
  grid = true,
  gridColor = THUMBNAIL_BACKDROP.gridColor,
  gridOpacity = THUMBNAIL_BACKDROP.gridOpacity,
  gridDivisions = THUMBNAIL_BACKDROP.gridDivisions,
  base = THUMBNAIL_BACKDROP.gradient,
  animate = false,
  style,
  children,
}) => {
  const { width, height } = useVideoConfig();
  const baseSize = Math.min(width, height);
  const preset = THUMBNAIL_BACKDROP_VARIANTS[variant];
  const [ax, ay] = THUMBNAIL_BACKDROP.glowAPosition;
  const [bx, by] = THUMBNAIL_BACKDROP.glowBPosition;

  const glows: Glow[] = [
    [
      ax,
      ay,
      glowRadiusFraction(
        ax,
        ay,
        THUMBNAIL_BACKDROP.glowAStop,
        width,
        height,
        baseSize
      ),
      glowA ?? preset.glowA,
      glowAOpacity ?? preset.glowAOpacity,
    ],
    [
      bx,
      by,
      glowRadiusFraction(
        bx,
        by,
        THUMBNAIL_BACKDROP.glowBStop,
        width,
        height,
        baseSize
      ),
      glowB ?? preset.glowB,
      glowBOpacity ?? preset.glowBOpacity,
    ],
  ];

  return (
    <Background
      base={base}
      glows={glows}
      falloff={LINEAR_FALLOFF}
      grid={grid}
      gridColor={gridColor}
      gridOpacity={gridOpacity}
      gridDivisions={gridDivisions}
      animate={animate}
      style={style}
    >
      {children}
    </Background>
  );
};
