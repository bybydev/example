import type { FontSpec } from "@promo-kit/core";

/**
 * Bundled WOFF2 variable fonts stored under public/fonts/
 * so headless Chromium renders identically on GitHub Actions (Linux) and macOS.
 */
export const SPOKIO_FONTS: readonly FontSpec[] = [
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
    family: "Inter",
    file: "fonts/Inter-Variable-latin.woff2",
    weight: "100 900",
    style: "normal",
  },
  {
    family: "Inter",
    file: "fonts/Inter-Italic-Variable-latin.woff2",
    weight: "100 900",
    style: "italic",
  },
];

export const SPOKIO_THEME = {
  appName: "Spokio",
  displayFontFamily:
    '"Plus Jakarta Sans", "Inter", -apple-system, BlinkMacSystemFont, sans-serif',
  bodyFontFamily: '"Inter", -apple-system, BlinkMacSystemFont, sans-serif',
  appIconFile: "shared/app-icon.png",
  colors: {
    // Vibrant Spokio Brand-Violet studio backdrop for Light UI captures (inspired by Spokio app icon)
    lightAccent: "#6D3CEB",
    lightAccentDeep: "#5425C7",
    lightCanvasStart: "#1D1042",
    lightCanvasMid: "#3B1C8A",
    lightCanvasHighlight: "#5C2DD2",
    lightCanvasEnd: "#2A1363",
    lightInk: "#FFFFFF",
    lightSecondary: "rgba(237, 233, 254, 0.86)",
    lightSurface: "rgba(255, 255, 255, 0.13)",
    lightBorder: "rgba(255, 255, 255, 0.26)",
    lightWindowBorder: "rgba(255, 255, 255, 0.34)",

    // Authentic Spokio Dark plum-obsidian palette (from Spokio/Models/Theme.swift)
    darkAccent: "#9A63F5",
    darkAccentBright: "#B082FF",
    darkCanvasStart: "#12101B",
    darkCanvasMid: "#1C1929",
    darkCanvasEnd: "#151221",
    darkInk: "#F6F4FC",
    darkSecondary: "#A9A4B7",
    darkSurface: "rgba(255, 255, 255, 0.07)",
    darkBorder: "rgba(176, 130, 255, 0.24)",
    darkWindowBorder: "rgba(255, 255, 255, 0.15)",

    // Secondary accents for per-slide glow variety & theme swatches
    indigo: "#5B5AF7",
    orchid: "#C084FC",
    rose: "#DB4B87",
    sunrise: "#EA6A2A",
    githubBlue: "#539BF5",
    emerald: "#22C55E",
  },
} as const;
