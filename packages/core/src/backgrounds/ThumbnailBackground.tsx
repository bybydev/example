import React from "react";
import { useVideoConfig } from "remotion";
import { Background, LINEAR_FALLOFF, type Glow } from "./Background";

export const THUMBNAIL_BACKDROP = {
  color: "#131B2E",
  gradient: "linear-gradient(160deg, #19243D 0%, #131B2E 52%, #0F172A 100%)",
  gridColor: "255,255,255",
  gridOpacity: 0.045,
  gridDivisions: 720 / 52,
  glowAPosition: [0.8, 0.18] as const,
  glowAStop: 0.46,
  glowBPosition: [0.1, 0.88] as const,
  glowBStop: 0.44,
} as const;

export const THUMBNAIL_BACKDROP_VARIANTS = {
  "rose-cyan": {
    glowA: "#FB7185",
    glowAOpacity: 0.2,
    glowB: "#38BDF8",
    glowBOpacity: 0.22,
  },
  "cyan-rose": {
    glowA: "#38BDF8",
    glowAOpacity: 0.2,
    glowB: "#FB7185",
    glowBOpacity: 0.2,
  },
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
  variant?: ThumbnailBackdropVariant;
  glowA?: string;
  glowAOpacity?: number;
  glowB?: string;
  glowBOpacity?: number;
  grid?: boolean;
  gridColor?: string;
  gridOpacity?: number;
  gridDivisions?: number;
  base?: string;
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
  const dx = Math.max(cx, width - cx);
  const dy = Math.max(cy, height - cy);
  const endRadius = Math.hypot(dx, dy) * stop;
  return endRadius / (baseSize * 1.4);
}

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
