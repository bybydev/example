import type { FontSpec } from "@promo-kit/core";

/**
 * Bundled Google Fonts (WOFF2) stored under public/fonts/
 * so headless Chromium renders identically on GitHub Actions (Linux) and macOS.
 */
export const BYOKCHAT_FONTS: readonly FontSpec[] = [
  {
    family: "Plus Jakarta Sans",
    file: "fonts/PlusJakartaSans-Variable-latin.woff2",
    weight: "200 800",
    style: "normal",
    unicodeRange:
      "U+0000-00FF, U+0131, U+0152-0153, U+02BB-02BC, U+02C6, U+02DA, U+02DC, U+0304, U+0308, U+0329, U+2000-206F, U+20AC, U+2122, U+2191, U+2193, U+2212, U+2215, U+FEFF, U+FFFD",
  },
  {
    family: "Plus Jakarta Sans",
    file: "fonts/PlusJakartaSans-Variable-latin-ext.woff2",
    weight: "200 800",
    style: "normal",
    unicodeRange:
      "U+0100-02BA, U+02BD-02C5, U+02C7-02CC, U+02CE-02D7, U+02DD-02FF, U+0304, U+0308, U+0329, U+1D00-1DBF, U+1E00-1E9F, U+1EF2-1EFF, U+2020, U+20A0-20AB, U+20AD-20C4, U+2113, U+2C60-2C7F, U+A720-A7FF",
  },
  {
    family: "Plus Jakarta Sans",
    file: "fonts/PlusJakartaSans-Variable-vietnamese.woff2",
    weight: "200 800",
    style: "normal",
    unicodeRange:
      "U+0102-0103, U+0110-0111, U+0128-0129, U+0168-0169, U+01A0-01A1, U+01AF-01B0, U+0300-0301, U+0303-0304, U+0308-0309, U+0323, U+0329, U+1EA0-1EF9, U+20AB",
  },
  {
    family: "JetBrains Mono",
    file: "fonts/JetBrainsMono-Variable-latin.woff2",
    weight: "100 800",
    style: "normal",
    unicodeRange:
      "U+0000-00FF, U+0131, U+0152-0153, U+02BB-02BC, U+02C6, U+02DA, U+02DC, U+0304, U+0308, U+0329, U+2000-206F, U+20AC, U+2122, U+2191, U+2193, U+2212, U+2215, U+FEFF, U+FFFD",
  },
  {
    family: "Noto Sans Symbols 2",
    file: "fonts/NotoSansSymbols2-MacKeys.woff2",
    weight: "400",
    style: "normal",
    unicodeRange: "U+21A9, U+21E5, U+21E7, U+2303, U+2318, U+2325",
  },
];

export const BYOKCHAT_PROMO_FONTS: readonly FontSpec[] = [
  { family: "Inter", file: "fonts/Inter-Regular.otf", weight: "400" },
  { family: "Inter", file: "fonts/Inter-SemiBold.otf", weight: "600" },
  { family: "Inter", file: "fonts/Inter-Bold.otf", weight: "700" },
];

export const BYOKCHAT_THEME = {
  appName: "BYOKchat",
  fontFamily:
    '"Plus Jakarta Sans", "Noto Sans Symbols 2", -apple-system, BlinkMacSystemFont, sans-serif',
  monoFamily:
    '"JetBrains Mono", "Noto Sans Symbols 2", ui-monospace, monospace',
  colors: {
    // Dark tokens (used by iOS scaffold & dark macOS slides)
    background: "#070B16",
    surface: "#10172A",
    surfaceElevated: "#172038",
    border: "rgba(148, 163, 184, 0.22)",
    textPrimary: "#F8FAFC",
    textSecondary: "#94A3B8",
    textMuted: "#64748B",
    cyan: "#38BDF8",
    indigo: "#6366F1",
    emerald: "#34D399",

    // Authentic BYOKchat macOS Sunrise / Brand / Blossom tokens
    sunriseStart: "#FFF9F2",
    sunriseMid: "#FDEEE0",
    sunriseEnd: "#FBDCC0",
    warmInk: "#211915",
    warmSecondary: "#615047",
    warmSurface: "rgba(255, 252, 248, 0.86)",
    warmBorder: "rgba(120, 74, 42, 0.16)",
    coral: "#EA580C",
    byokBlue: "#4F6BFF",
    amber: "#D97706",
    teal: "#0D9488",
    studioDark: "#111520",
    blossomPink: "#EC4899",
  },
} as const;
