import React from "react";
import { AbsoluteFill, useCurrentFrame, useVideoConfig } from "remotion";

const PINK = "251,112,133";
const BLUE = "56,189,248";
const AMBER = "245,158,11";
const GREEN = "52,211,153";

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
  variant?: BackgroundVariant;
  glows?: readonly Glow[];
  panel?: number;
  grid?: boolean;
  gridColor?: string;
  gridOpacity?: number;
  gridDivisions?: number;
  base?: string;
  falloff?: readonly (readonly [position: number, strength: number])[];
  animate?: boolean;
  style?: React.CSSProperties;
  children?: React.ReactNode;
};

const DEFAULT_BASE = "linear-gradient(180deg, #282c44, #10192c)";
const DEFAULT_GRID_COLOR = "255,255,255";
const DEFAULT_GRID_OPACITY = 0.03;
const DEFAULT_GRID_DIVISIONS = 15;

export const GAUSSIAN_FALLOFF: readonly (readonly [number, number])[] = [
  [0, 1],
  [18, 0.87],
  [36, 0.58],
  [54, 0.29],
  [71, 0.11],
  [100, 0],
];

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
  const phase = (frame / (fps || 30) / 14) * Math.PI * 2;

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
