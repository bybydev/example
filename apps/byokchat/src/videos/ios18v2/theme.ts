export const V2_FPS = 30;

/**
 * 60.0s @ 30fps = 1800 frames. Adjacent scenes overlap by 10 frames
 * (0.33s) so the Sequence crossfades read as continuous film cuts.
 */
export const V2_TIMING = {
  hook: { start: 0, duration: 80 },
  chat: { start: 70, duration: 175 },
  render: { start: 235, duration: 170 },
  tools: { start: 395, duration: 150 },
  mcp: { start: 535, duration: 155 },
  providers: { start: 680, duration: 150 },
  projects: { start: 820, duration: 160 },
  library: { start: 970, duration: 135 },
  search: { start: 1095, duration: 135 },
  analytics: { start: 1220, duration: 160 },
  themes: { start: 1370, duration: 145 },
  privacy: { start: 1505, duration: 150 },
  finale: { start: 1645, duration: 155 },
} as const;

export const V2_TOTAL_FRAMES = Object.values(V2_TIMING).reduce(
  (end, scene) => Math.max(end, scene.start + scene.duration),
  0,
); // 1800 = 60.0s @ 30fps — fits the 71.6s `audio/music.mp3` bed cleanly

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
