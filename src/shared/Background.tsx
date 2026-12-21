import React from "react";
import { AbsoluteFill, useCurrentFrame, useVideoConfig } from "remotion";

const PINK = "251,112,133";
const BLUE = "56,189,248";
const AMBER = "245,158,11";
const GREEN = "52,211,153";

/**
 * A single soft radial glow layer.
 * - x: horizontal center in screen widths (0 = left edge, 1 = right edge)
 * - y: vertical center in screen heights (0 = top edge, 1 = bottom edge)
 * - radius: gradient radius relative to the canvas's shorter side
 * - color: "r,g,b" triplet or hex string (e.g. "#38BDF8")
 * - strength: peak alpha from 0 to 1
 */
export type Glow = [
  x: number,
  y: number,
  radius: number,
  color: string,
  strength: number,
];

export const BACKGROUND_VARIANTS = {
  original: [
    [0.05, 0.22, 0.85, PINK, 0.13],
    [0.95, 0.12, 0.85, BLUE, 0.2],
  ],
  blue: [
    [0.9, 0.1, 1, BLUE, 0.26],
    [0, 0.85, 0.9, BLUE, 0.1],
  ],
  coral: [
    [0.1, 0.1, 1, PINK, 0.24],
    [1, 0.8, 0.9, PINK, 0.1],
  ],
  amber: [
    [0.9, 0.12, 1, AMBER, 0.19],
    [0, 0.85, 0.9, PINK, 0.1],
  ],
  green: [
    [0.1, 0.12, 1, GREEN, 0.18],
    [1, 0.82, 0.9, BLUE, 0.13],
  ],
  // one wide canvas, shown one screen at a time through the `panel` prop
  panorama: [
    [0.2, 0.18, 0.9, PINK, 0.18],
    [1.3, 0.85, 0.9, BLUE, 0.13],
    [2.4, 0.12, 1, BLUE, 0.22],
    [3.4, 0.82, 0.9, PINK, 0.12],
    [4.6, 0.16, 0.95, AMBER, 0.16],
  ],
} satisfies Record<string, Glow[]>;

export type BackgroundVariant = keyof typeof BACKGROUND_VARIANTS;

export type BackgroundProps = {
  /** Named glow preset. Ignored when `glows` is provided. */
  variant?: BackgroundVariant;
  /** Custom glow layers; overrides `variant` when provided. */
  glows?: readonly Glow[];
  /** 0-4, only used by the panorama variant */
  panel?: number;
  /** Subtle square grid overlay; defaults to true */
  grid?: boolean;
  /** Grid line color as an "r,g,b" triplet or hex string */
  gridColor?: string;
  /** Grid line alpha; defaults to 0.03 */
  gridOpacity?: number;
  /** Grid cell count along the shorter canvas side; defaults to 15 */
  gridDivisions?: number;
  /** Base CSS background painted under the glows (gradient, solid color, etc.) */
  base?: string;
  /** Alpha falloff curve for glows; defaults to GAUSSIAN_FALLOFF */
  falloff?: readonly (readonly [position: number, strength: number])[];
  /** slow glow drift for videos; leave off for stills */
  animate?: boolean;
  style?: React.CSSProperties;
  children?: React.ReactNode;
};

const DEFAULT_BASE = "linear-gradient(180deg, #282c44, #10192c)";
const DEFAULT_GRID_COLOR = "255,255,255";
const DEFAULT_GRID_OPACITY = 0.03;
const DEFAULT_GRID_DIVISIONS = 15;

// [position in %, share of peak strength]: approximates a soft gaussian falloff
export const GAUSSIAN_FALLOFF: readonly (readonly [number, number])[] = [
  [0, 1],
  [18, 0.87],
  [36, 0.58],
  [54, 0.29],
  [71, 0.11],
  [100, 0],
];

// [position in %, share of peak strength]: linear CSS-style fade to transparent
export const LINEAR_FALLOFF: readonly (readonly [number, number])[] = [
  [0, 1],
  [25, 0.75],
  [50, 0.5],
  [75, 0.25],
  [100, 0],
];

function toRgbTriplet(color: string): string {
  const value = color.trim();
  if (value.startsWith("#")) {
    const hex = value.slice(1);
    if (hex.length === 3 || hex.length === 6) {
      const expanded =
        hex.length === 3
          ? hex
              .split("")
              .map((char) => char + char)
              .join("")
          : hex;
      if (/^[0-9a-fA-F]{6}$/.test(expanded)) {
        const r = parseInt(expanded.slice(0, 2), 16);
        const g = parseInt(expanded.slice(2, 4), 16);
        const b = parseInt(expanded.slice(4, 6), 16);
        return `${r},${g},${b}`;
      }
    }
  }
  return value;
}

/**
 * Full-bleed ambient background (base gradient + soft glows + optional grid)
 * for Still screenshots and videos on any canvas aspect ratio.
 *
 * Glow coordinates are resolution-independent fractions of the canvas, so the
 * presets work on portrait iPhone canvases and landscape Mac canvases alike.
 *
 * @example Preset glows
 * <Background variant="blue" grid>
 *   <AbsoluteFill>...</AbsoluteFill>
 * </Background>
 *
 * @example Custom brand glows (hex or "r,g,b" colors)
 * <Background glows={[[0.24, 0.07, 0.24, "#38BDF8", 0.23]]}>
 *   ...
 * </Background>
 */
export const Background: React.FC<BackgroundProps> = ({
  variant = "original",
  glows,
  panel = 0,
  grid = true,
  gridColor = DEFAULT_GRID_COLOR,
  gridOpacity = DEFAULT_GRID_OPACITY,
  gridDivisions = DEFAULT_GRID_DIVISIONS,
  base = DEFAULT_BASE,
  falloff = GAUSSIAN_FALLOFF,
  animate = false,
  style,
  children,
}) => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const baseSize = Math.min(width, height);
  const offset = variant === "panorama" ? panel * width : 0;
  const phase = (frame / (fps || 30) / 14) * Math.PI * 2; // one loop every 14s

  const activeGlows: readonly Glow[] =
    glows ?? BACKGROUND_VARIANTS[variant];

  const glowLayers = activeGlows.map(([x, y, r, color, s], i) => {
    const drift = animate ? baseSize * 0.05 : 0;
    const cx = x * width - offset + Math.sin(phase + i * 2) * drift;
    const cy = y * height + Math.cos(phase + i * 2) * drift;
    const rgb = toRgbTriplet(color);
    const stops = falloff.map(
      ([pos, k]) => `rgba(${rgb},${s * k}) ${pos}%`
    );
    return `radial-gradient(circle ${r * baseSize * 1.4}px at ${cx}px ${cy}px, ${stops.join(", ")})`;
  });

  const step = baseSize / gridDivisions;
  const line = Math.max(1, baseSize / 600);
  const rgb = toRgbTriplet(gridColor);
  const lines = (dir: string) =>
    `linear-gradient(${dir}, rgba(${rgb},${gridOpacity}) ${line}px, transparent ${line}px)`;

  return (
    <AbsoluteFill style={{ overflow: "hidden", ...style }}>
      <AbsoluteFill style={{ background: base }} />
      {glowLayers.length > 0 ? (
        <AbsoluteFill
          style={{
            // CSS paints the first layer on top, so reverse to keep the draw order
            backgroundImage: [...glowLayers].reverse().join(", "),
          }}
        />
      ) : null}
      {grid ? (
        <AbsoluteFill
          style={{
            backgroundImage: `${lines("to right")}, ${lines("to bottom")}`,
            backgroundSize: `${step}px ${step}px`,
          }}
        />
      ) : null}
      <AbsoluteFill>{children}</AbsoluteFill>
    </AbsoluteFill>
  );
};
