export const V2_FPS = 30;

export const V2_TIMING = {
  hook: { start: 0, duration: 105 },
  chat: { start: 105, duration: 225 },
  render: { start: 330, duration: 225 },
  tools: { start: 555, duration: 210 },
  mcp: { start: 765, duration: 210 },
  providers: { start: 975, duration: 225 },
  projects: { start: 1200, duration: 255 },
  library: { start: 1455, duration: 180 },
  search: { start: 1635, duration: 195 },
  analytics: { start: 1830, duration: 255 },
  themes: { start: 2085, duration: 210 },
  privacy: { start: 2295, duration: 225 },
  finale: { start: 2520, duration: 180 },
} as const;

export const V2_TOTAL_FRAMES = Object.values(V2_TIMING).reduce(
  (end, scene) => Math.max(end, scene.start + scene.duration),
  0,
); // 2700 = 90.0s @ 30fps

/** Restrained art direction: aubergine base, one violet/blue highlight, mint reserved for privacy. */
export const V2 = {
  bg: "#0E0A15",
  bgLift: "#1A1226",
  ink: "#F7F1FB",
  sub: "#BCAECB",
  faint: "#8E7EA0",
  violet: "#B783F2",
  blue: "#6E8BFF",
  mint: "#34D399",
  ivory: "#F3EDE3",
  ivoryCard: "#FFFBF4",
  ivoryInk: "#1B1520",
  ivorySub: "#5E5468",
  ivoryAccent: "#0F7F63",
  border: "rgba(255,255,255,0.10)",
  aubergineSurface: "#211A29",
  aubergineElevated: "#3A2D47",
} as const;

export const V2_FONT =
  '"Plus Jakarta Sans", -apple-system, BlinkMacSystemFont, sans-serif';
export const V2_MONO = '"JetBrains Mono", ui-monospace, monospace';

export const V2_GRADIENT_TEXT =
  "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 38%, #B783F2 72%, #6E8BFF 100%)";

export const V2_BURGUNDY_FRAME =
  "shared/frames/iphone-18-pro-burgundy-portrait.png";
export const V2_BLACK_FRAME =
  "shared/frames/iphone-18-pro-black-portrait.png";
