import React from "react";
import { interpolate } from "remotion";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import type { SemanticTone } from "../theme/tokens";
import { progressBetween, slideUpStyle } from "../ui/motion";

/** Fixed 1680x880 stage box centered inside the 1760x972 live <Stage> canvas. */
export const BOX_STYLE: React.CSSProperties = {
  position: "absolute",
  left: 40,
  top: 46,
  width: 1680,
  height: 880,
};

/** Fresh spring entrance anchored at `start` (opacity driven by the slide style itself). */
export const Reveal: React.FC<{
  frame: number;
  fps: number;
  start: number;
  distance?: number;
  style?: React.CSSProperties;
  children: React.ReactNode;
}> = ({ frame, fps, start, style, children, distance = 26 }) => (
  <div style={{ ...style, ...slideUpStyle(frame, fps, start, distance) }}>{children}</div>
);

/** Horizontal glide helper: 0 at `from`, 1 once `frame` passes `to`. */
export const glideProgress = (frame: number, from: number, to: number): number =>
  progressBetween(frame, from, Math.max(from + 1, to));

export const glideX = (frame: number, from: number, to: number, dx: number): number =>
  interpolate(glideProgress(frame, from, to), [0, 1], [0, dx]);

export const glideY = (frame: number, from: number, to: number, dy: number): number =>
  interpolate(glideProgress(frame, from, to), [0, 1], [0, dy]);

/** Small mono tone tag/pill used inside diagrams. */
export const Tag: React.FC<{
  tone?: SemanticTone;
  size?: number;
  style?: React.CSSProperties;
  children: React.ReactNode;
}> = ({ tone = "cyan", size = 19, style, children }) => {
  const t = TONE_STYLES[tone];
  return (
    <span
      style={{
        display: "inline-flex",
        alignItems: "center",
        gap: 8,
        padding: "8px 16px",
        borderRadius: 999,
        backgroundColor: t.bg,
        border: `1.5px solid ${t.border}`,
        color: t.main,
        fontFamily: TOKENS.fonts.mono,
        fontSize: size,
        fontWeight: 700,
        letterSpacing: "0.04em",
        whiteSpace: "nowrap",
        ...style,
      }}
    >
      {children}
    </span>
  );
};

/** Labelled horizontal bar with a caller-driven percent (0..100) for chart beats. */
export const BarRow: React.FC<{
  label: string;
  valueLabel: string;
  percent: number;
  tone: SemanticTone;
  height?: number;
  labelWidth?: number;
}> = ({ label, valueLabel, percent, tone, height = 34, labelWidth = 300 }) => {
  const t = TONE_STYLES[tone];
  const clamped = Math.max(0, Math.min(100, percent));
  return (
    <div style={{ display: "flex", alignItems: "center", gap: 18, width: "100%" }}>
      <span
        style={{
          width: labelWidth,
          flexShrink: 0,
          fontFamily: TOKENS.fonts.mono,
          fontSize: 20,
          fontWeight: 700,
          color: TOKENS.colors.textSecondary,
          letterSpacing: "0.03em",
        }}
      >
        {label}
      </span>
      <div
        style={{
          flex: 1,
          height,
          borderRadius: 999,
          backgroundColor: "rgba(255,255,255,0.07)",
          border: `1px solid ${TOKENS.colors.border}`,
          overflow: "hidden",
        }}
      >
        <div
          style={{
            width: `${clamped}%`,
            height: "100%",
            borderRadius: 999,
            backgroundColor: t.main,
            boxShadow: `0 0 16px ${t.glow}`,
          }}
        />
      </div>
      <span
        style={{
          width: 150,
          flexShrink: 0,
          textAlign: "right",
          fontFamily: TOKENS.fonts.mono,
          fontSize: 26,
          fontWeight: 800,
          color: t.main,
        }}
      >
        {valueLabel}
      </span>
    </div>
  );
};
