import React from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, progressBetween, sceneWindow, slideUpStyle } from "../../ui/motion";
import { AnimatedNumber, Card, Pill, SceneBeat } from "../../ui/primitives";
import { SvgLink, SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const NODES: Array<[number, number]> = [
  [110, 70], [330, 150], [560, 80], [640, 260], [430, 330], [200, 300], [90, 200],
];
const LINKS: Array<[number, number, boolean]> = [
  [0, 1, false], [1, 2, false], [1, 3, true], [2, 3, false], [3, 4, true], [4, 5, false], [5, 6, true], [6, 0, false], [5, 1, true], [4, 2, true],
];

export const WriteOnlyChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c2 = clips[0];
  const c3 = clips[1];
  const b2 = clipRange(c2, chapter.startFrame, 0, chapter.durationInFrames);
  const b3 = clipRange(c3, chapter.startFrame, 0, chapter.durationInFrames);

  const changesCue = cueFrame(c2, "changes", 222, chapter.startFrame);
  const blocksCue = cueFrame(c2, "blocks", 358, chapter.startFrame);
  const copiedCue = cueFrame(c2, "copied", 727, chapter.startFrame);
  const modeCue = cueFrame(c2, "repositories", 955, chapter.startFrame) - 30;
  const movedCue = cueFrame(c2, "moved", 535, chapter.startFrame);
  const parallelCue = cueFrame(c3, "parallel", 700, chapter.startFrame);

  const connectivityCue = cueFrame(c3, "connectivity", 156, chapter.startFrame);
  const legacyCue = cueFrame(c3, "legacy", 431, chapter.startFrame);
  const surfaceCue = cueFrame(c3, "surface", 781, chapter.startFrame);
  const velocityCue = cueFrame(c3, "velocity", 923, chapter.startFrame) - 28;

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end, { keepAtEnd: true });

  const blocksProgress = progressBetween(frame, blocksCue, blocksCue + 42);
  const linesProgress = progressBetween(frame, copiedCue, copiedCue + 85);
  const movedProgress = progressBetween(frame, movedCue, copiedCue + 70);
  const severProgress = progressBetween(frame, connectivityCue + 12, connectivityCue + 42);
  const surfaceProgress = progressBetween(frame, surfaceCue, surfaceCue + 40);

  const copyPath = "M 130 292 L 490 253 L 850 209 L 1210 175 L 1520 138";
  const movedPath = "M 490 204 L 850 302 L 1210 375 L 1520 429";

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={changesCue} volume={0.3} />
      <Sfx name="scale-up" from={blocksCue} volume={0.3} />
      <Sfx name="marker-draw" from={copiedCue} volume={0.28} />
      <Sfx name="data-blip" from={movedCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={Math.max(copiedCue + 80, modeCue)} volume={0.28} />
      <Sfx name="glitch-short" from={connectivityCue} volume={0.3} />
      <Sfx name="slide" from={legacyCue} volume={0.26} />
      <Sfx name="scale-up" from={surfaceCue} volume={0.28} />
      <Sfx name="thud-low" from={velocityCue} volume={0.3} />

      {/* ---------- Paragraph 2: crossover chart ---------- */}
      <SceneBeat window={w2}>
        <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", height: 64 }}>
            <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>Write-Only Mode: copy/paste vs. refactoring</div>
              <div style={slideUpStyle(frame, fps, changesCue, 18)}>
                <Pill tone="cyan" size="md">GITCLEAR 2026 · 623M CHANGES · 2023–2026</Pill>
              </div>
            </div>
            <div style={{ ...slideUpStyle(frame, fps, blocksCue, 18), display: "flex", alignItems: "baseline", gap: 14 }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentWarm }}>DUPLICATED BLOCKS / 1M LINES</span>
              <AnimatedNumber from={40.3} to={73.0} progress={blocksProgress} decimals={1} tone="amber" size={52} />
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.accentRose }}>+81%</span>
            </div>
          </div>

          <div style={{ position: "relative", height: 570, width: 1680, margin: "0 auto" }}>
            <svg width={1680} height={570} viewBox="0 0 1680 570" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
              {[0, 1, 2, 3, 4].map((i) => (
                <line key={i} x1={90} y1={120 + i * 100} x2={1600} y2={120 + i * 100} stroke="rgba(255,255,255,0.07)" strokeWidth={1.5} />
              ))}
              <SvgPathDraw d={copyPath} progress={linesProgress} tone="rose" strokeWidth={7} />
              <SvgPathDraw d={movedPath} progress={movedProgress} tone="amber" strokeWidth={7} />
              <circle cx={1520} cy={138} r={10} fill={TOKENS.colors.accentRose} opacity={linesProgress > 0.92 ? 1 : 0} />
              <circle cx={1520} cy={429} r={10} fill={TOKENS.colors.accentWarm} opacity={movedProgress > 0.92 ? 1 : 0} />
              {["2023", "2024", "2025", "2026"].map((y, i) => (
                <text key={y} x={[490, 850, 1210, 1520][i]} y={545} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={21} fontWeight={700}>{y}</text>
              ))}
              <text x={112} y={545} textAnchor="middle" fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={19} fontWeight={700}>2022</text>
            </svg>
            <div style={{ position: "absolute", right: 8, top: 36, opacity: fadeIn(frame, copiedCue + 55, 14) }}>
              <Pill tone="rose" size="md">COPY / PASTE&nbsp;→&nbsp;15.7%</Pill>
            </div>
            <div style={{ position: "absolute", right: 8, top: 456, opacity: fadeIn(frame, movedCue + 110, 14) }}>
              <Pill tone="amber" size="md">MOVED / REFACTORED&nbsp;→&nbsp;3.8%</Pill>
            </div>
          </div>

          <div style={{ height: 72, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, modeCue, 18)}>
              <Card tone="rose" glow padding={18} style={{ textAlign: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 900, letterSpacing: "0.04em", color: TOKENS.colors.accentRose }}>
                  ~4–5× MORE DUPLICATION THAN REFACTORING · WRITE-ONLY MODE
                </span>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---------- Paragraph 3: two signals ---------- */}
      <SceneBeat window={w3}>
        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, height: 590 }}>
            {/* Signal 1 */}
            <Card tone="cyan" padding={26}>
              <div style={{ height: 44, display: "flex", alignItems: "center" }}>
                <div style={slideUpStyle(frame, fps, connectivityCue, 14)}>
                  <Pill tone="amber" size="md">−35% CROSS-FILE FUNCTION CONNECTIVITY</Pill>
                </div>
              </div>
              <svg width={760} height={410} viewBox="0 0 760 410" style={{ overflow: "visible", marginTop: 6 }}>
                {LINKS.map(([a, b, severed], i) => (
                  <SvgLink key={i} x1={NODES[a][0]} y1={NODES[a][1]} x2={NODES[b][0]} y2={NODES[b][1]} progress={1} tone={severed ? "amber" : "cyan"} strokeWidth={3} opacity={severed ? 1 - severProgress : 0.9} />
                ))}
                {NODES.map(([x, y], i) => (
                  <g key={i} transform={`translate(${(i % 3 - 1) * 12 * severProgress} ${(i % 2 === 0 ? -1 : 1) * 9 * severProgress})`}>
                    <circle cx={x} cy={y} r={26} fill={TOKENS.colors.surfaceElevated} stroke={TONE_STYLES.cyan.border} strokeWidth={2.5} />
                    <circle cx={x} cy={y} r={8} fill={TOKENS.colors.accent} />
                  </g>
                ))}
              </svg>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>Fresh code stops calling shared methods — links sever into islands.</div>
            </Card>

            {/* Signal 2 */}
            <div style={{ ...slideUpStyle(frame, fps, legacyCue, 20), height: 590 }}>
            <Card tone="rose" padding={26} style={{ height: 590 }}>
              <div style={{ height: 44, display: "flex", alignItems: "center" }}>
                <div style={slideUpStyle(frame, fps, legacyCue, 14)}>
                  <Pill tone="rose" size="md">−74% LEGACY MAINTENANCE EDITS</Pill>
                </div>
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: 16, marginTop: 14 }}>
                {["new/feature-a.ts", "new/feature-b.ts", "new/feature-c.ts"].map((f, i) => (
                  <div key={f} style={{ ...slideUpStyle(frame, fps, parallelCue + i * 12, 18), height: 76, borderRadius: 14, border: `1.5px solid ${TONE_STYLES.amber.border}`, backgroundColor: TONE_STYLES.amber.bg, display: "flex", alignItems: "center", padding: "0 20px", fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.accentWarm }}>
                    {f}
                  </div>
                ))}
                <div style={{ height: 80, borderRadius: 14, backgroundColor: "#26314D", border: `1.5px solid ${TOKENS.colors.borderStrong}`, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.textSecondary }}>LEGACY · &gt;12 MONTHS OLD</span>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.textMuted }}>❄ FROZEN</span>
                </div>
              </div>
              <div style={{ marginTop: 24, display: "flex", alignItems: "baseline", gap: 14 }}>
                <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>Total maintenance surface:</span>
                <AnimatedNumber from={28} to={100} progress={surfaceProgress} suffix="%" tone="amber" size={36} />
              </div>
              <div style={{ height: 18, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", overflow: "hidden", marginTop: 8 }}>
                <div style={{ width: `${28 + surfaceProgress * 72}%`, height: "100%", backgroundColor: TOKENS.colors.accentWarm, borderRadius: 999 }} />
              </div>
            </Card>
            </div>
          </div>

          <div style={{ display: "flex", justifyContent: "center", gap: 24, height: 76, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, velocityCue, 16)}>
              <Pill tone="emerald" size="md">SPRINT VELOCITY&nbsp;↑</Pill>
            </div>
            <div style={slideUpStyle(frame, fps, velocityCue + 10, 16)}>
              <Pill tone="rose" size="md">SYSTEM COHESION&nbsp;↓</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
