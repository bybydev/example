import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Lock, Snowflake, TrendingDown, TrendingUp } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { AnimatedNumber, Card, Pill, SceneBeat } from "../../ui/primitives";
import { SvgLink, SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

// Signal 1: Interconnected module graph centered inside 760x380 viewBox
const GRAPH_NODES: Array<{ x: number; y: number; label: string; driftX: number; driftY: number }> = [
  { x: 130, y: 84, label: "auth", driftX: -14, driftY: -10 },
  { x: 375, y: 158, label: "shared", driftX: 0, driftY: 0 },
  { x: 625, y: 86, label: "orders", driftX: 16, driftY: -10 },
  { x: 650, y: 278, label: "billing", driftX: 18, driftY: 12 },
  { x: 385, y: 318, label: "pricing", driftX: 2, driftY: 14 },
  { x: 145, y: 292, label: "users", driftX: -16, driftY: 12 },
  { x: 96, y: 188, label: "api", driftX: -14, driftY: 2 },
];

const GRAPH_LINKS: Array<[number, number, boolean]> = [
  [0, 1, false],
  [1, 2, false],
  [1, 3, true],
  [2, 3, false],
  [3, 4, true],
  [4, 5, false],
  [5, 6, true],
  [6, 0, false],
  [5, 1, true],
  [4, 2, true],
];

// P2 Chart coordinate helpers: 0%..20% mapped to y=460..80 (19px per 1%)
const yPct = (pct: number) => 460 - pct * 19;
const YEARS = [
  { label: "2023", x: 240 },
  { label: "2024", x: 630 },
  { label: "2025", x: 1020 },
  { label: "H1 2026", x: 1410 },
];

const MOVED_PTS: Array<[number, number]> = [
  [240, yPct(13.0)],
  [630, yPct(9.2)],
  [1020, yPct(5.8)],
  [1410, yPct(3.8)],
];
const COPY_PTS: Array<[number, number]> = [
  [240, yPct(8.4)],
  [630, yPct(11.3)],
  [1020, yPct(13.8)],
  [1410, yPct(15.7)],
];

const toPath = (pts: Array<[number, number]>) =>
  pts.map(([x, y], i) => `${i === 0 ? "M" : "L"} ${x} ${y}`).join(" ");

const MOVED_PATH = toPath(MOVED_PTS);
const COPY_PATH = toPath(COPY_PTS);
// Crossover sits near x=478, y=266 (between 2023 and 2024)
const GAP_POLYGON = `478,266 630,${COPY_PTS[1][1]} 1020,${COPY_PTS[2][1]} 1410,${COPY_PTS[3][1]} 1410,${MOVED_PTS[3][1]} 1020,${MOVED_PTS[2][1]} 630,${MOVED_PTS[1][1]}`;

export const WriteOnlyChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c2 = clips[0];
  const c3 = clips[1];
  const b2 = clipRange(c2, chapter.startFrame, 0, chapter.durationInFrames);
  const b3 = clipRange(c3, chapter.startFrame, 0, chapter.durationInFrames);

  // P2 cues
  const changesCue = cueFrame(c2, "changes", 222, chapter.startFrame);
  const blocksCue = cueFrame(c2, "blocks", 358, chapter.startFrame);
  const movedCue = cueFrame(c2, "moved", 535, chapter.startFrame);
  const copiedCue = cueFrame(c2, "copied", 727, chapter.startFrame);
  const gapCue = cueFrame(c2, "four", 841, chapter.startFrame);

  // P3 cues
  const connectivityCue = cueFrame(c3, "connectivity", 1177, chapter.startFrame);
  const droppedCue = cueFrame(c3, "dropped", 1333, chapter.startFrame);
  const legacyCue = cueFrame(c3, "legacy", 1452, chapter.startFrame);
  const parallelCue = cueFrame(c3, "parallel", 1721, chapter.startFrame);
  const surfaceCue = cueFrame(c3, "surface", 1802, chapter.startFrame);
  const velocityCue = cueFrame(c3, "even", 1907, chapter.startFrame, 1);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end, { keepAtEnd: true });

  // P2 animation progress
  const blocksProgress = progressBetween(frame, blocksCue, blocksCue + 45);
  const movedProgress = interpolate(frame, [movedCue, movedCue + 95], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const copyProgress = interpolate(frame, [copiedCue, copiedCue + 80], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const gapOpacity = fadeIn(frame, gapCue, 18);

  // P3 animation progress & smooth centered -> split reframing
  const severProgress = interpolate(frame, [droppedCue, droppedCue + 36], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const splitSpring = springAt(frame, fps, legacyCue, { damping: 20, stiffness: 115, mass: 1 });
  // Grid is 2x 866px columns + 28px gap = 1760px -> center offset for left card is +447px
  const signal1OffsetX = interpolate(splitSpring, [0, 1], [447, 0]);
  const surfaceProgress = progressBetween(frame, surfaceCue, surfaceCue + 42);

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={changesCue} volume={0.3} />
      <Sfx name="scale-up" from={blocksCue} volume={0.3} />
      <Sfx name="data-blip" from={movedCue} volume={0.26} />
      <Sfx name="marker-draw" from={copiedCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={gapCue} volume={0.28} />
      <Sfx name="glitch-short" from={droppedCue} volume={0.3} />
      <Sfx name="slide" from={legacyCue} volume={0.26} />
      <Sfx name="scale-up" from={surfaceCue} volume={0.28} />
      <Sfx name="thud-low" from={velocityCue} volume={0.3} />

      {/* ---------- Paragraph 2: Copy-Paste vs. Refactoring Crossover Chart ---------- */}
      <SceneBeat window={w2}>
        <div style={{ display: "flex", flexDirection: "column", gap: 18, paddingTop: 26 }}>
          {/* Top metadata header (clear of transient top: 26 badge) */}
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", minHeight: 74 }}>
            <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, letterSpacing: "-0.015em" }}>
                Write-Only Mode: Copy/Paste Overtakes Refactoring
              </div>
              <div style={slideUpStyle(frame, fps, changesCue, 14)}>
                <Pill tone="cyan" size="sm">GITCLEAR 2026 · 623M CODE CHANGES · 2023–H1 2026</Pill>
              </div>
            </div>

            <div style={slideUpStyle(frame, fps, blocksCue, 16)}>
              <Card
                tone="amber"
                glow={frame >= blocksCue}
                padding={16}
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 16,
                  paddingLeft: 22,
                  paddingRight: 22,
                  borderRadius: 18,
                }}
              >
                <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    DUPLICATED BLOCKS / 1M LINES
                  </span>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textMuted }}>
                    40.3 → 73.0
                  </span>
                </div>
                <AnimatedNumber from={40.3} to={73.0} progress={blocksProgress} decimals={1} tone="amber" size={46} />
                <Pill tone="rose" size="sm">+81%</Pill>
              </Card>
            </div>
          </div>

          {/* Full-canvas structured SVG chart */}
          <div
            style={{
              position: "relative",
              height: 540,
              width: 1680,
              margin: "0 auto",
              backgroundColor: "rgba(28, 40, 66, 0.45)",
              border: `1.5px solid ${TOKENS.colors.border}`,
              borderRadius: 24,
            }}
          >
            <svg width={1680} height={540} viewBox="0 0 1680 540" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
              <defs>
                <linearGradient id="ch2-gap-grad" x1="0%" y1="0%" x2="0%" y2="100%">
                  <stop offset="0%" stopColor={TOKENS.colors.accentRose} stopOpacity={0.28} />
                  <stop offset="100%" stopColor={TOKENS.colors.accentWarm} stopOpacity={0.08} />
                </linearGradient>
              </defs>

              {/* Y-axis gridlines & labels (0%, 5%, 10%, 15%, 20%) */}
              {[0, 5, 10, 15, 20].map((pct) => {
                const y = yPct(pct);
                return (
                  <g key={pct}>
                    <line
                      x1={140}
                      y1={y}
                      x2={1460}
                      y2={y}
                      stroke={pct === 0 ? "rgba(255,255,255,0.22)" : "rgba(255,255,255,0.07)"}
                      strokeWidth={pct === 0 ? 2 : 1.5}
                    />
                    <text
                      x={120}
                      y={y + 6}
                      textAnchor="end"
                      fill={TOKENS.colors.textMuted}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize={18}
                      fontWeight={700}
                    >
                      {pct}%
                    </text>
                  </g>
                );
              })}

              {/* Vertical year guides & X-axis labels */}
              {YEARS.map((yr) => (
                <g key={yr.label}>
                  <line
                    x1={yr.x}
                    y1={80}
                    x2={yr.x}
                    y2={460}
                    stroke="rgba(255,255,255,0.05)"
                    strokeWidth={1.5}
                    strokeDasharray="6 6"
                  />
                  <text
                    x={yr.x}
                    y={502}
                    textAnchor="middle"
                    fill={TOKENS.colors.textSecondary}
                    fontFamily={TOKENS.fonts.mono}
                    fontSize={20}
                    fontWeight={700}
                  >
                    {yr.label}
                  </text>
                </g>
              ))}

              {/* Shaded divergence gap spotlight */}
              {gapOpacity > 0.01 ? (
                <polygon points={GAP_POLYGON} fill="url(#ch2-gap-grad)" opacity={gapOpacity} />
              ) : null}

              {/* Moved / Refactored plunging line (amber) */}
              <SvgPathDraw d={MOVED_PATH} progress={movedProgress} tone="amber" strokeWidth={14} opacity={0.14} />
              <SvgPathDraw d={MOVED_PATH} progress={movedProgress} tone="amber" strokeWidth={6} />

              {/* Copy / Paste rising line (rose) */}
              <SvgPathDraw d={COPY_PATH} progress={copyProgress} tone="rose" strokeWidth={14} opacity={0.15} />
              <SvgPathDraw d={COPY_PATH} progress={copyProgress} tone="rose" strokeWidth={6} />

              {/* Crossover point highlight */}
              {copyProgress > 0.25 ? (
                <g opacity={fadeIn(frame, copiedCue + 18, 12)}>
                  <circle cx={478} cy={266} r={16} fill={TOKENS.colors.accentRoseGlow} />
                  <circle cx={478} cy={266} r={6} fill={TOKENS.colors.textPrimary} stroke={TOKENS.colors.accentRose} strokeWidth={3} />
                  <text
                    x={478}
                    y={238}
                    textAnchor="middle"
                    fill={TOKENS.colors.textSecondary}
                    fontFamily={TOKENS.fonts.mono}
                    fontSize={14}
                    fontWeight={800}
                  >
                    CROSSOVER
                  </text>
                </g>
              ) : null}

              {/* Start & end data points for Moved/Refactored */}
              {movedProgress > 0.02 ? (
                <g>
                  <circle cx={MOVED_PTS[0][0]} cy={MOVED_PTS[0][1]} r={7} fill={TOKENS.colors.accentWarm} />
                  <text x={MOVED_PTS[0][0] - 14} y={MOVED_PTS[0][1] - 14} textAnchor="end" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize={19} fontWeight={800}>
                    13.0%
                  </text>
                </g>
              ) : null}
              {movedProgress > 0.94 ? (
                <g>
                  <circle cx={MOVED_PTS[3][0]} cy={MOVED_PTS[3][1]} r={9} fill={TOKENS.colors.accentWarm} stroke={TOKENS.colors.textPrimary} strokeWidth={2.5} />
                  <text x={MOVED_PTS[3][0] + 18} y={MOVED_PTS[3][1] + 6} fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize={22} fontWeight={900}>
                    3.8%
                  </text>
                </g>
              ) : null}

              {/* Start & end data points for Copy/Paste */}
              {copyProgress > 0.02 ? (
                <g>
                  <circle cx={COPY_PTS[0][0]} cy={COPY_PTS[0][1]} r={7} fill={TOKENS.colors.accentRose} />
                  <text x={COPY_PTS[0][0] - 14} y={COPY_PTS[0][1] + 24} textAnchor="end" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={19} fontWeight={800}>
                    8.4%
                  </text>
                </g>
              ) : null}
              {copyProgress > 0.94 ? (
                <g>
                  <circle cx={COPY_PTS[3][0]} cy={COPY_PTS[3][1]} r={9} fill={TOKENS.colors.accentRose} stroke={TOKENS.colors.textPrimary} strokeWidth={2.5} />
                  <text x={COPY_PTS[3][0] + 18} y={COPY_PTS[3][1] + 6} fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={22} fontWeight={900}>
                    15.7%
                  </text>
                </g>
              ) : null}

              {/* 4-5x Divergence bracket at 2026 */}
              {gapOpacity > 0.01 ? (
                <g opacity={gapOpacity}>
                  <line x1={1515} y1={COPY_PTS[3][1]} x2={1532} y2={COPY_PTS[3][1]} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} />
                  <line x1={1532} y1={COPY_PTS[3][1]} x2={1532} y2={MOVED_PTS[3][1]} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} strokeDasharray="6 5" />
                  <line x1={1515} y1={MOVED_PTS[3][1]} x2={1532} y2={MOVED_PTS[3][1]} stroke={TOKENS.colors.accentWarm} strokeWidth={2.5} />
                  <rect x={1546} y={248} width={114} height={54} rx={12} fill={TONE_STYLES.rose.bg} stroke={TONE_STYLES.rose.border} strokeWidth={1.5} />
                  <text x={1603} y={282} textAnchor="middle" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={24} fontWeight={900}>
                    4–5×
                  </text>
                </g>
              ) : null}
            </svg>

            {/* Line series pills */}
            <div style={{ position: "absolute", right: 26, top: 26, opacity: fadeIn(frame, copiedCue + 36, 14) }}>
              <Pill tone="rose" size="md">COPY / PASTE · 15.7% ↑</Pill>
            </div>
            <div style={{ position: "absolute", right: 26, bottom: 26, opacity: fadeIn(frame, movedCue + 52, 14) }}>
              <Pill tone="amber" size="md">MOVED / REFACTORED · 3.8% ↓</Pill>
            </div>
          </div>

          {/* Bottom write-only summary */}
          <div style={{ height: 74, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, gapCue, 18)}>
              <Card tone="rose" glow padding={16} style={{ paddingLeft: 32, paddingRight: 32, borderRadius: 18 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 23, fontWeight: 900, letterSpacing: "0.04em", color: TOKENS.colors.accentRose }}>
                  ~4–5× MORE DUPLICATION THAN REFACTORING · REPOS ENTER WRITE-ONLY MODE
                </span>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---------- Paragraph 3: Two Deeper Signals (Start Centered -> Reframe Split) ---------- */}
      <SceneBeat window={w3}>
        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, height: 610 }}>
            {/* Signal 1: starts centered horizontally, glides left when Signal 2 enters */}
            <div style={{ transform: `translateX(${signal1OffsetX}px)`, height: 610 }}>
              <Card tone={frame >= droppedCue ? "amber" : "cyan"} glow={frame < legacyCue} padding={26} style={{ height: 610, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", height: 46 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    SIGNAL 01 · FUNCTION REUSE GRAPH
                  </span>
                  <div style={slideUpStyle(frame, fps, connectivityCue, 12)}>
                    <Pill tone="amber" size="sm">−35% CROSS-FILE CONNECTIVITY</Pill>
                  </div>
                </div>

                <svg width="100%" height={410} viewBox="0 0 760 390" style={{ overflow: "visible" }}>
                  {/* Dependency edges */}
                  {GRAPH_LINKS.map(([a, b, severed], i) => {
                    const na = GRAPH_NODES[a];
                    const nb = GRAPH_NODES[b];
                    const ax = na.x + na.driftX * severProgress;
                    const ay = na.y + na.driftY * severProgress;
                    const bx = nb.x + nb.driftX * severProgress;
                    const by = nb.y + nb.driftY * severProgress;
                    const mx = (ax + bx) / 2;
                    const my = (ay + by) / 2;
                    return (
                      <g key={i}>
                        <SvgLink
                          x1={ax}
                          y1={ay}
                          x2={bx}
                          y2={by}
                          progress={1}
                          tone={severed && severProgress > 0.1 ? "rose" : "cyan"}
                          strokeWidth={severed ? 3 : 2.5}
                          dashed={severed && severProgress > 0.15}
                          opacity={severed ? Math.max(0.14, 1 - severProgress * 0.86) : 0.85}
                        />
                        {severed && severProgress > 0.25 ? (
                          <g opacity={Math.min(1, (severProgress - 0.25) * 1.6)}>
                            <circle cx={mx} cy={my} r={11} fill={TOKENS.colors.background} stroke={TOKENS.colors.accentRose} strokeWidth={2} />
                            <line x1={mx - 4.5} y1={my - 4.5} x2={mx + 4.5} y2={my + 4.5} stroke={TOKENS.colors.accentRose} strokeWidth={2.2} strokeLinecap="round" />
                            <line x1={mx + 4.5} y1={my - 4.5} x2={mx - 4.5} y2={my + 4.5} stroke={TOKENS.colors.accentRose} strokeWidth={2.2} strokeLinecap="round" />
                          </g>
                        ) : null}
                      </g>
                    );
                  })}

                  {/* Module nodes */}
                  {GRAPH_NODES.map((n, i) => {
                    const nx = n.x + n.driftX * severProgress;
                    const ny = n.y + n.driftY * severProgress;
                    const isHub = i === 1;
                    return (
                      <g key={n.label}>
                        <circle
                          cx={nx}
                          cy={ny}
                          r={isHub ? 36 : 30}
                          fill={TOKENS.colors.surfaceElevated}
                          stroke={isHub ? TOKENS.colors.accent : severProgress > 0.3 ? TONE_STYLES.amber.border : TONE_STYLES.cyan.border}
                          strokeWidth={2.5}
                        />
                        <text
                          x={nx}
                          y={ny + 5}
                          textAnchor="middle"
                          fill={isHub ? TOKENS.colors.accent : TOKENS.colors.textPrimary}
                          fontFamily={TOKENS.fonts.mono}
                          fontSize={14}
                          fontWeight={700}
                        >
                          {n.label}
                        </text>
                      </g>
                    );
                  })}
                </svg>

                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                  Fresh code stops calling existing shared methods — modules fracture into isolated islands.
                </div>
              </Card>
            </div>

            {/* Signal 2: Frozen Legacy Strata + Expanding Parallel Surface */}
            <div style={{ ...slideUpStyle(frame, fps, legacyCue, 24), height: 610 }}>
              <Card tone="rose" glow={frame >= legacyCue} padding={26} style={{ height: 610, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", height: 46 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    SIGNAL 02 · LAYER STACK
                  </span>
                  <Pill tone="rose" size="sm">−74% LEGACY EDITS</Pill>
                </div>

                {/* Stack area: frozen base anchored cleanly, parallel feature layers stack on top when spoken */}
                <div style={{ display: "flex", flexDirection: "column", justifyContent: "flex-end", gap: 14, flex: 1, paddingTop: 14, paddingBottom: 14 }}>
                  <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 12 }}>
                    {[
                      { file: "feature-a.ts", tag: "NEW" },
                      { file: "feature-b.ts", tag: "NEW" },
                      { file: "feature-c.ts", tag: "NEW" },
                    ].map((item, i) => (
                      <div
                        key={item.file}
                        style={{
                          ...slideUpStyle(frame, fps, parallelCue + i * 10, 18),
                          height: 112,
                          borderRadius: 16,
                          border: `1.5px solid ${TONE_STYLES.amber.border}`,
                          backgroundColor: TONE_STYLES.amber.bg,
                          display: "flex",
                          flexDirection: "column",
                          alignItems: "center",
                          justifyContent: "center",
                          gap: 8,
                          padding: "0 10px",
                        }}
                      >
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 800, color: TOKENS.colors.accentWarm, letterSpacing: "0.08em" }}>
                          + PARALLEL {item.tag}
                        </span>
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                          {item.file}
                        </span>
                      </div>
                    ))}
                  </div>

                  {/* Intermediate aging layer */}
                  <div
                    style={{
                      height: 76,
                      borderRadius: 16,
                      backgroundColor: "rgba(148, 163, 184, 0.08)",
                      border: `1.5px solid ${TOKENS.colors.border}`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      padding: "0 22px",
                    }}
                  >
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                      PRIOR QUARTER MODULES (3–12M)
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 700, color: TOKENS.colors.textMuted }}>
                      RARELY REFACTORED
                    </span>
                  </div>

                  {/* Frozen Legacy Base (>12 months) */}
                  <div
                    style={{
                      height: 92,
                      borderRadius: 16,
                      background: "linear-gradient(135deg, rgba(30, 58, 95, 0.72), rgba(23, 33, 56, 0.92))",
                      border: `2px solid rgba(147, 197, 253, 0.42)`,
                      boxShadow: "inset 0 0 24px rgba(56, 189, 248, 0.14)",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      padding: "0 22px",
                    }}
                  >
                    <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                      <Snowflake size={26} color="#93C5FD" />
                      <div>
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                          LEGACY CORE · &gt;12 MONTHS OLD
                        </div>
                        <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                          Still live in production · untouched by agents
                        </div>
                      </div>
                    </div>
                    <div style={{ display: "inline-flex", alignItems: "center", gap: 7, padding: "6px 14px", borderRadius: 999, backgroundColor: "rgba(147, 197, 253, 0.14)", border: "1px solid rgba(147, 197, 253, 0.4)", fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: "#93C5FD" }}>
                      <Lock size={15} />
                      <span>FROZEN</span>
                    </div>
                  </div>
                </div>

                {/* Expanding maintenance surface meter */}
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>
                      TOTAL MAINTENANCE SURFACE AREA
                    </span>
                    <AnimatedNumber from={32} to={100} progress={surfaceProgress} suffix="%" tone="amber" size={32} />
                  </div>
                  <div style={{ height: 18, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", border: `1px solid ${TOKENS.colors.border}`, overflow: "hidden", marginTop: 8 }}>
                    <div
                      style={{
                        width: `${32 + surfaceProgress * 68}%`,
                        height: "100%",
                        background: `linear-gradient(90deg, ${TOKENS.colors.accentWarm}, ${TOKENS.colors.accentRose})`,
                        borderRadius: 999,
                      }}
                    />
                  </div>
                </div>
              </Card>
            </div>
          </div>

          {/* Bottom Velocity vs Cohesion contrast */}
          <div style={{ display: "flex", justifyContent: "center", gap: 28, height: 76, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, velocityCue, 16)}>
              <Pill tone="emerald" size="lg">
                <TrendingUp size={24} />
                <span>SPRINT VELOCITY · UP</span>
              </Pill>
            </div>
            <div style={slideUpStyle(frame, fps, velocityCue + 10, 16)}>
              <Pill tone="rose" size="lg">
                <TrendingDown size={24} />
                <span>SYSTEM COHESION · DOWN</span>
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
