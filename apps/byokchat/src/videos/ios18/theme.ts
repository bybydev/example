export const PROMO_FPS = 30;
export const PROMO_TOTAL_FRAMES = 1800; // 60.0s @ 30fps

/**
 * Exact BYOK Chat iOS 1.8 theme palettes from BYOKchatThemes.swift
 * so recreated SwiftUI components and theme morphs match the shipping app.
 */
export type ByokIosTheme = {
  id: string;
  title: string;
  isDark: boolean;
  bg: string;
  gradientStart: string;
  gradientEnd: string;
  accent: string;
  secondaryAccent: string;
  ink: string;
  sub: string;
  surface: string;
  elevated: string;
  border: string;
};

export const AUBERGINE: ByokIosTheme = {
  id: "aubergine",
  title: "Aubergine",
  isDark: true,
  bg: "#211A29",
  gradientStart: "#3A2D47",
  gradientEnd: "#130E1B",
  accent: "#B783F2",
  secondaryAccent: "#6E8BFF",
  ink: "#F5EFFA",
  sub: "#C1B2CF",
  surface: "#2E2438",
  elevated: "#3A2D47",
  border: "#574267",
};

export const MORPH_THEMES: readonly ByokIosTheme[] = [
  AUBERGINE,
  {
    id: "midnight",
    title: "Midnight",
    isDark: true,
    bg: "#08111F",
    gradientStart: "#132642",
    gradientEnd: "#08111F",
    accent: "#5EA8FF",
    secondaryAccent: "#818CF8",
    ink: "#E6EDF7",
    sub: "#98A8BE",
    surface: "#101B2C",
    elevated: "#16243A",
    border: "#263753",
  },
  {
    id: "fjord",
    title: "Fjord",
    isDark: true,
    bg: "#081412",
    gradientStart: "#122D27",
    gradientEnd: "#081412",
    accent: "#34D399",
    secondaryAccent: "#38BDF8",
    ink: "#E8F5F0",
    sub: "#8FB2A6",
    surface: "#0F1F1C",
    elevated: "#162C27",
    border: "#24443D",
  },
  {
    id: "blossom",
    title: "Blossom",
    isDark: true,
    bg: "#170E14",
    gradientStart: "#331B29",
    gradientEnd: "#170E14",
    accent: "#FB7185",
    secondaryAccent: "#C084FC",
    ink: "#FBF0F4",
    sub: "#C49EAE",
    surface: "#23151E",
    elevated: "#2F1C28",
    border: "#4D2F41",
  },
  {
    id: "ember",
    title: "Ember",
    isDark: true,
    bg: "#16110D",
    gradientStart: "#2F2217",
    gradientEnd: "#16110D",
    accent: "#F59E0B",
    secondaryAccent: "#FB7185",
    ink: "#F7F1E8",
    sub: "#C2B29E",
    surface: "#221B15",
    elevated: "#2E241C",
    border: "#4A3A2D",
  },
  {
    id: "daylight",
    title: "Daylight",
    isDark: false,
    bg: "#F3F6FB",
    gradientStart: "#FFFFFF",
    gradientEnd: "#E6EEF8",
    accent: "#2563EB",
    secondaryAccent: "#7C3AED",
    ink: "#111827",
    sub: "#4B5563",
    surface: "#FFFFFF",
    elevated: "#F8FAFC",
    border: "#D8E1EE",
  },
];

const parseHex = (hex: string): [number, number, number] => {
  const clean = hex.replace("#", "");
  return [
    parseInt(clean.slice(0, 2), 16),
    parseInt(clean.slice(2, 4), 16),
    parseInt(clean.slice(4, 6), 16),
  ];
};

const toHex = (r: number, g: number, b: number): string =>
  `#${[r, g, b]
    .map((v) =>
      Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, "0")
    )
    .join("")}`;

const mixHex = (from: string, to: string, t: number): string => {
  const [r1, g1, b1] = parseHex(from);
  const [r2, g2, b2] = parseHex(to);
  return toHex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t);
};

const luminance = (hex: string): number => {
  const [r, g, b] = parseHex(hex);
  return (0.299 * r + 0.587 * g + 0.114 * b) / 255;
};

export type MorphThemeState = {
  palette: ByokIosTheme;
  themeIndex: number;
  isLightCanvas: boolean;
};

/**
 * Blends palette colors smoothly toward the active theme while the title pops
 * on each 19-frame beat (themeIndex changes at frames 6, 25, 44, 63, 82, 101).
 */
export const morphThemeAt = (frame: number): MorphThemeState => {
  const startFrame = 6;
  const stepFrames = 19;
  const pos = Math.max(0, (frame - startFrame) / stepFrames);
  const themeIndex = Math.min(MORPH_THEMES.length - 1, Math.floor(pos));
  const current = MORPH_THEMES[themeIndex];
  const previous = MORPH_THEMES[Math.max(0, themeIndex - 1)];
  const local =
    themeIndex === 0 ? 1 : Math.max(0, Math.min(1, pos - themeIndex));
  const eased = 1 - Math.pow(1 - local, 3);
  const bg = mixHex(previous.bg, current.bg, eased);
  const isLightCanvas = luminance(bg) > 0.56;

  return {
    palette: {
      ...current,
      bg,
      gradientStart: mixHex(previous.gradientStart, current.gradientStart, eased),
      gradientEnd: mixHex(previous.gradientEnd, current.gradientEnd, eased),
      accent: mixHex(previous.accent, current.accent, eased),
      secondaryAccent: mixHex(
        previous.secondaryAccent,
        current.secondaryAccent,
        eased
      ),
      ink: isLightCanvas ? "#111827" : "#F5EFFA",
      sub: isLightCanvas ? "#4B5563" : "#C1B2CF",
    },
    themeIndex,
    isLightCanvas,
  };
};

export const IOS18_FONT =
  '"Plus Jakarta Sans", -apple-system, BlinkMacSystemFont, sans-serif';
export const IOS18_MONO = '"JetBrains Mono", ui-monospace, monospace';

export const SCENE_TIMING = {
  hook: { start: 0, duration: 180 },
  liveChat: { start: 180, duration: 225 },
  providers: { start: 405, duration: 210 },
  tools: { start: 615, duration: 225 },
  workspaces: { start: 840, duration: 225 },
  analytics: { start: 1065, duration: 210 },
  themesPrivacy: { start: 1275, duration: 240 },
  finale: { start: 1515, duration: 285 },
} as const;
