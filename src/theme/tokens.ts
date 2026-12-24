export const TOKENS = {
  colors: {
    background: "#131B2E",
    backgroundGradient: "linear-gradient(160deg, #19243D 0%, #131B2E 52%, #0F172A 100%)",
    surface: "#1C2842",
    surfaceElevated: "#253456",
    surfaceMuted: "#172138",
    border: "rgba(255, 255, 255, 0.14)",
    borderStrong: "rgba(255, 255, 255, 0.24)",
    textPrimary: "#F8FAFC",
    textSecondary: "#A8B8CE",
    textMuted: "#7E90AA",
    accent: "#38BDF8",
    accentWarm: "#F59E0B",
    accentEmerald: "#34D399",
    accentRose: "#FB7185",
    accentGlow: "rgba(56, 189, 248, 0.24)",
    accentWarmGlow: "rgba(245, 158, 11, 0.24)",
    accentEmeraldGlow: "rgba(52, 211, 153, 0.24)",
    accentRoseGlow: "rgba(251, 113, 133, 0.26)",
  },
  fonts: {
    sans: 'Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
    mono: '"JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, monospace',
    display: '"Space Grotesk", Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
    handwritten: "Caveat, cursive",
  },
  layout: {
    safeMarginX: 120,
    safeMarginY: 80,
  },
} as const;

/** Pixel-accurate YouTube overlay safe zones for 1280×720 thumbnails and 1920×1080 closing beats. */
export const YOUTUBE_SAFE_ZONES = {
  /** Bottom-right duration badge area on a 1280×720 YouTube thumbnail. */
  thumbnailDurationBadge: { x: 1030, y: 610, width: 250, height: 110 },
  /** Right-side 2-card end-screen overlay zones on a 1920×1080 closing scene. */
  endScreenCards: [
    { x: 1120, y: 140, width: 680, height: 360 },
    { x: 1120, y: 540, width: 680, height: 360 },
  ],
} as const;

export type SemanticTone = "cyan" | "amber" | "emerald" | "rose" | "neutral";

export const TONE_STYLES: Record<
  SemanticTone,
  { main: string; bg: string; border: string; glow: string }
> = {
  cyan: {
    main: TOKENS.colors.accent,
    bg: "rgba(56, 189, 248, 0.12)",
    border: "rgba(56, 189, 248, 0.45)",
    glow: TOKENS.colors.accentGlow,
  },
  amber: {
    main: TOKENS.colors.accentWarm,
    bg: "rgba(245, 158, 11, 0.12)",
    border: "rgba(245, 158, 11, 0.45)",
    glow: TOKENS.colors.accentWarmGlow,
  },
  emerald: {
    main: TOKENS.colors.accentEmerald,
    bg: "rgba(52, 211, 153, 0.12)",
    border: "rgba(52, 211, 153, 0.45)",
    glow: TOKENS.colors.accentEmeraldGlow,
  },
  rose: {
    main: TOKENS.colors.accentRose,
    bg: "rgba(251, 113, 133, 0.14)",
    border: "rgba(251, 113, 133, 0.5)",
    glow: TOKENS.colors.accentRoseGlow,
  },
  neutral: {
    main: TOKENS.colors.textPrimary,
    bg: TOKENS.colors.surface,
    border: TOKENS.colors.border,
    glow: "rgba(148, 163, 184, 0.14)",
  },
};
