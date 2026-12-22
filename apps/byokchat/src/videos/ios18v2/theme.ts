export const V2_FPS = 30;

export const V2_TIMING = {
  hook: { start: 0, duration: 130 },
  chat: { start: 130, duration: 230 },
  render: { start: 360, duration: 210 },
  tools: { start: 570, duration: 190 },
  privacy: { start: 760, duration: 140 },
  finale: { start: 900, duration: 150 },
} as const;

export const V2_TOTAL_FRAMES = Object.values(V2_TIMING).reduce(
  (end, scene) => Math.max(end, scene.start + scene.duration),
  0,
); // 1050 = 35.0s @ 30fps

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
