import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { CodePanel } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { AnimatedNumber, MeterBar, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const CLEAN_CODE: CodeLine[] = [
  { text: "export function charge(user, cart) {", tone: "emerald" },
  { text: "  const total = cart.items", tone: "neutral" },
  { text: "    .reduce((sum, item) => sum + item.price, 0)", tone: "neutral" },
  { text: "  if (user.isGuest) {", tone: "neutral" },
  { text: "    return checkout(total)", tone: "neutral" },
  { text: "  }", tone: "neutral" },
  { text: "  return pay(user, total)", tone: "neutral" },
  { text: "}", tone: "emerald" },
];

const CurveChart: React.FC<{
  frame: number;
  ceilingCue: number;
  skimmingCue: number;
  assistedCue: number;
  brainsCue: number;
}> = ({ frame, ceilingCue, skimmingCue, assistedCue, brainsCue }) => {
  // Plot area: x 90..1420 maps 0..800 LOC; y 540..60 maps 0..100%
  const xForLoc = (loc: number) => 90 + (loc / 800) * 1330;
  const yForPct = (pct: number) => 540 - (pct / 100) * 480;
  const curveD = [
    `M ${xForLoc(0)} ${yForPct(52)}`,
    `C ${xForLoc(120)} ${yForPct(72)}, ${xForLoc(200)} ${yForPct(86)}, ${xForLoc(300)} ${yForPct(90)}`,
    `C ${xForLoc(360)} ${yForPct(89)}, ${xForLoc(420)} ${yForPct(80)}, ${xForLoc(500)} ${yForPct(60)}`,
    `C ${xForLoc(580)} ${yForPct(44)}, ${xForLoc(700)} ${yForPct(30)}, ${xForLoc(800)} ${yForPct(24)}`,
  ].join(" ");
  const drawP = progressBetween(frame, ceilingCue, skimmingCue);
  const skimP = fadeIn(frame, skimmingCue, 24);
  const assistP = fadeIn(frame, assistedCue, 16);
  const pillPulse = frame >= brainsCue ? 1 + Math.sin((frame - brainsCue) * 0.18) * 0.045 * Math.exp(-(frame - brainsCue) / 90) : 1;
  const peakX = xForLoc(300);
  const peakY = yForPct(90);

  return (
    <svg width={1500} height={630} viewBox="0 0 1500 630" style={{ overflow: "visible", display: "block", margin: "0 auto" }}>
      {/* Optimal band scaffold + zone */}
      <rect x={xForLoc(200)} y="60" width={xForLoc(400) - xForLoc(200)} height="480" fill="rgba(52,211,153,0.14)" />
      {skimP > 0.01 ? (
        <rect x={xForLoc(400)} y="60" width={1420 - xForLoc(400)} height="480" fill={TONE_STYLES.rose.bg} opacity={skimP} />
      ) : null}
      {/* Gridlines */}
      {[0, 25, 50, 75, 100].map((p) => (
        <line key={p} x1="90" x2="1420" y1={yForPct(p)} y2={yForPct(p)} stroke="rgba(255,255,255,0.08)" strokeWidth="1" />
      ))}
      <line x1="90" x2="1420" y1="540" y2="540" stroke="rgba(255,255,255,0.28)" strokeWidth="2" />
      <line x1="90" x2="90" y1="60" y2="540" stroke="rgba(255,255,255,0.28)" strokeWidth="2" />
      {[0, 200, 400, 600, 800].map((loc) => (
        <text key={loc} x={xForLoc(loc)} y="575" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="20">
          {loc}
        </text>
      ))}
      {[0, 50, 100].map((p) => (
        <text key={p} x="72" y={yForPct(p) + 7} textAnchor="end" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="19">
          {p}%
        </text>
      ))}
      <text x="755" y="612" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="20" letterSpacing="2">
        LINES REVIEWED IN ONE SITTING
      </text>
      <text x={xForLoc(300)} y="38" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="22" fontWeight="800">
        200–400 LOC · 70–90% BUGS CAUGHT
      </text>
      {/* Curve via pathLength dash trick (local, avoids SvgPathDraw import timing) */}
      <path
        d={curveD}
        fill="none"
        stroke={TOKENS.colors.accent}
        strokeWidth="5"
        strokeLinecap="round"
        pathLength={1}
        strokeDasharray={1}
        strokeDashoffset={1 - drawP}
      />
      {frame < ceilingCue ? (
        <g opacity={0.85}>
          <line x1={xForLoc(200 + ((frame % 150) / 150) * 200)} x2={xForLoc(200 + ((frame % 150) / 150) * 200)} y1="60" y2="540" stroke={TOKENS.colors.accentEmerald} strokeWidth="3" strokeDasharray="6 6" />
        </g>
      ) : null}
      {drawP > 0.35 ? (
        <g>
          <circle cx={peakX} cy={peakY} r="11" fill={TOKENS.colors.accentEmerald} stroke="#fff" strokeWidth="3" />
          <text x={peakX} y={peakY - 22} textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="20" fontWeight="800">
            PEAK
          </text>
        </g>
      ) : null}
      {skimP > 0.01 ? (
        <text x={xForLoc(610)} y="105" textAnchor="middle" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize="21" fontWeight="800" opacity={skimP}>
          &gt;500 LOC/hr → SKIMMING · RUBBER-STAMP ZONE
        </text>
      ) : null}
      {assistP > 0.01 ? (
        <g opacity={assistP}>
          <line x1={xForLoc(408)} x2={xForLoc(408)} y1="60" y2="540" stroke={TOKENS.colors.accentWarm} strokeWidth="4" strokeDasharray="10 8" />
          <circle cx={xForLoc(408)} cy={yForPct(87)} r="12" fill={TOKENS.colors.accentWarm} stroke="#fff" strokeWidth="3" />
          <text x={xForLoc(408) + 18} y="148" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize="22" fontWeight="800">
            408 LOC · AI-ASSISTED P75 · LinearB
          </text>
          <g transform={`translate(${xForLoc(408) + 18} ${yForPct(70)}) scale(${pillPulse})`}>
            <rect x="0" y="0" width="470" height="52" rx="14" fill="rgba(245,158,11,0.18)" stroke={TOKENS.colors.accentWarm} strokeWidth="2" />
            <text x="235" y="34" textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize="20" fontWeight="800">
              Volume exceeds inspection bandwidth
            </text>
          </g>
        </g>
      ) : null}
    </svg>
  );
};

export const CognitiveCeilingChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [clip4, clip5, clip6] = clips;
  const beat4 = clipRange(clip4, chapter.startFrame, 0, chapter.durationInFrames);
  const beat5 = clipRange(clip5, chapter.startFrame, 0, chapter.durationInFrames);
  const beat6 = clipRange(clip6, chapter.startFrame, 0, chapter.durationInFrames);

  const ceilingCue = cueFrame(clip4, "ceiling", 299, chapter.startFrame);
  const skimmingCue = cueFrame(clip4, "skimming", 724, chapter.startFrame);
  const assistedCue = cueFrame(clip4, "assisted", 796, chapter.startFrame);
  const brainsCue = cueFrame(clip4, "brains", 964, chapter.startFrame);

  const illusionCue = cueFrame(clip5, "illusion", 190, chapter.startFrame);
  const auditedCue = cueFrame(clip5, "audited", 574, chapter.startFrame);
  const logicCue = cueFrame(clip5, "logic", 794, chapter.startFrame);
  const performanceCue = cueFrame(clip5, "performance", 1012, chapter.startFrame);

  const reconstructCue = cueFrame(clip6, "reconstruct", 555, chapter.startFrame);
  const blurredCue = cueFrame(clip6, "trust", 668, chapter.startFrame);
  const spotlessCue = cueFrame(clip5, "spotless", 407, chapter.startFrame);
  const hesitateCue = cueFrame(clip6, "hesitate", 777, chapter.startFrame);

  const window4 = sceneWindow(frame, beat4.start, beat4.end, {});
  const window5 = sceneWindow(frame, beat5.start, beat5.end, {});
  const window6 = sceneWindow(frame, beat6.start, beat6.end, { keepAtEnd: true });

  const codeReveal = progressBetween(frame, beat5.start + 10, illusionCue + 30);
  const illusionP = springAt(frame, fps, illusionCue);
  const glide5P = progressBetween(frame, auditedCue, auditedCue + 40);
  const defectBars: Array<{ label: string; value: string; pct: number; tone: "rose" | "amber" }> = [
    { label: "Logic & Correctness", value: "+75%", pct: 58, tone: "rose" },
    { label: "Error Handling & Concurrency", value: "~2x", pct: 74, tone: "amber" },
    { label: "Readability", value: ">3x", pct: 86, tone: "amber" },
    { label: "Performance Inefficiencies", value: "~8x", pct: 100, tone: "rose" },
  ];
  const perfP = springAt(frame, fps, performanceCue);

  const swapped = frame >= reconstructCue;
  const blurredP = springAt(frame, fps, blurredCue);
  const hesitateP = springAt(frame, fps, hesitateCue);
  const packetP = frame >= beat6.start + 120 ? ((frame - beat6.start - 120) % 90) / 90 : 0;

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="rose">
      <Sfx name="marker-draw" from={ceilingCue} volume={0.3} />
      <Sfx name="power-down" from={skimmingCue} durationInFrames={60} volume={0.24} />
      <Sfx name="ping-radar" from={assistedCue} volume={0.3} />
      <Sfx name="thud-low" from={brainsCue} volume={0.32} />
      <Sfx name="glitch-short" from={illusionCue} volume={0.3} />
      <Sfx name="slide" from={auditedCue} volume={0.26} />
      <Sfx name="pop-in" from={logicCue} volume={0.3} />
      <Sfx name="pop-in" from={logicCue + 70} volume={0.22} />
      <Sfx name="pop-in" from={logicCue + 140} volume={0.22} />
      <Sfx name="pop-in" from={logicCue + 210} volume={0.22} />
      <Sfx name="thud-low" from={performanceCue} volume={0.32} />
      <Sfx name="slide" from={reconstructCue} volume={0.26} />
      <Sfx name="pop-in" from={blurredCue} volume={0.3} />
      <Sfx name="clock-tick" from={hesitateCue} durationInFrames={60} volume={0.16} />

      <SceneBeat window={window4}>
        <div style={{ width: "100%", maxWidth: 1620, margin: "0 auto" }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 8, padding: "0 90px" }}>
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 40, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
              The 200–400 Line Biological Ceiling
            </span>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textSecondary }}>
              SmartBear / Cisco · 2,500 Reviews · 3.2M LOC
            </span>
          </div>
          <CurveChart frame={frame} ceilingCue={ceilingCue} skimmingCue={skimmingCue} assistedCue={assistedCue} brainsCue={brainsCue} />
        </div>
      </SceneBeat>

      <SceneBeat window={window5}>
        <div style={{ position: "relative", width: "100%", height: 760 }}>
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: 60,
              width: 860,
              marginLeft: -430,
              transform: `translateX(${interpolate(glide5P, [0, 1], [0, -430])}px)`,
            }}
          >
            <div style={slideUpStyle(frame, fps, beat5.start + 8, 20)}>
              <CodePanel title="checkout.ts — spotless idiomatic syntax" badge="LOOKS CLEAN ✓" tone="emerald" lines={CLEAN_CODE} revealProgress={codeReveal} fontSize={21} />
            </div>
            <div style={{ minHeight: 128, marginTop: 20 }}>
              {illusionP > 0.01 ? (
                <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                  <div style={{ opacity: illusionP }}>
                    <Pill tone="rose" size="md">Hidden: logic flaw in total calculation</Pill>
                  </div>
                  <div style={{ opacity: springAt(frame, fps, spotlessCue) }}>
                    <Pill tone="rose" size="md">Hidden: missing null check on user</Pill>
                  </div>
                </div>
              ) : null}
            </div>
          </div>

          <div
            style={{
              position: "absolute",
              left: 1010,
              top: 60,
              width: 700,
              opacity: springAt(frame, fps, auditedCue + 26),
            }}
          >
            {frame >= auditedCue ? (
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${frame >= performanceCue ? TONE_STYLES.rose.main : TONE_STYLES.amber.border}`,
                  borderRadius: 26,
                  padding: "28px 32px",
                  boxShadow: frame >= performanceCue ? `0 0 42px ${TONE_STYLES.rose.glow}` : "none",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentWarm, marginBottom: 10 }}>
                  CODERABBIT · 470 PR AUDIT
                </div>
                <div style={{ display: "flex", alignItems: "baseline", gap: 18, marginBottom: 24 }}>
                  <AnimatedNumber from={0} to={10.83} decimals={2} progress={progressBetween(frame, auditedCue, auditedCue + 180)} tone="neutral" size={52} />
                  <span style={{ fontSize: 22, color: TOKENS.colors.textSecondary }}>vs 6.45 issues/PR</span>
                  <span style={{ opacity: springAt(frame, fps, logicCue), fontFamily: TOKENS.fonts.mono, fontSize: 30, fontWeight: 800, color: TOKENS.colors.accentWarm }}>~1.7x</span>
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
                  {defectBars.map((bar, idx) => {
                    const p = progressBetween(frame, logicCue + idx * 70, logicCue + idx * 70 + 44);
                    const t = TONE_STYLES[bar.tone];
                    return (
                      <div key={bar.label}>
                        <div style={{ display: "flex", justifyContent: "space-between", marginBottom: 7 }}>
                          <span style={{ fontSize: 21, color: TOKENS.colors.textSecondary }}>{bar.label}</span>
                          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: t.main }}>{bar.value}</span>
                        </div>
                        <div style={{ height: 20, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", overflow: "hidden" }}>
                          <div style={{ width: `${bar.pct * p}%`, height: "100%", backgroundColor: t.main, borderRadius: 999 }} />
                        </div>
                      </div>
                    );
                  })}
                </div>
                {perfP > 0.01 ? (
                  <div
                    style={{
                      opacity: perfP,
                      marginTop: 24,
                      textAlign: "center",
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 28,
                      fontWeight: 800,
                      color: TOKENS.colors.accentRose,
                    }}
                  >
                    Subtle bugs behind polished syntax
                  </div>
                ) : (
                  <div style={{ height: 52 }} />
                )}
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window6}>
        <div style={{ width: "100%", maxWidth: 1560, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat6.start + 6, 18)}>
            <SectionTitle title="Accountability Without Authorship" tone="rose" style={{ marginBottom: 26 }} />
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1fr 300px 1fr",
              gap: 20,
              alignItems: "center",
              minHeight: 300,
            }}
          >
            {!swapped ? (
              <div style={slideUpStyle(frame, fps, beat6.start + 16, 20)}>
                <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.emerald.border}`, borderRadius: 24, padding: "28px 30px", minHeight: 220 }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentEmerald, marginBottom: 10 }}>HUMAN AUTHOR</div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Writes from scratch</div>
                  <div style={{ marginTop: 16 }}>
                    <MeterBar label="Mental model" percent={100 * progressBetween(frame, beat6.start + 40, reconstructCue - 180)} tone="emerald" height={18} />
                  </div>
                </div>
              </div>
            ) : (
              <div style={slideUpStyle(frame, fps, reconstructCue, 20)}>
                <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, borderRadius: 24, padding: "28px 30px", minHeight: 220 }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentWarm, marginBottom: 10 }}>AGENT DUMP → AUTHOR SKIMS</div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Hundreds of lines dropped in</div>
                  <div style={{ marginTop: 14, color: TOKENS.colors.accentWarm, fontSize: 24 }}>Mental model 25%</div>
                </div>
              </div>
            )}

            <svg width="300" height="220" viewBox="0 0 300 220" style={{ overflow: "visible" }}>
              <line x1="10" x2="290" y1="110" y2="110" stroke={swapped ? TOKENS.colors.accentRose : TOKENS.colors.accent} strokeWidth={swapped ? 7 : 4} strokeLinecap="round" />
              <polygon points="290,110 268,98 268,122" fill={swapped ? TOKENS.colors.accentRose : TOKENS.colors.accent} />
              {frame >= beat6.start + 120 ? (
                <g>
                  <circle cx={interpolate(packetP, [0, 1], [20, 270])} cy="110" r="26" fill={swapped ? TONE_STYLES.rose.glow : TONE_STYLES.cyan.glow} />
                  <circle cx={interpolate(packetP, [0, 1], [20, 270])} cy="110" r="11" fill={swapped ? TOKENS.colors.accentRose : TOKENS.colors.accent} stroke="#fff" strokeWidth="2" />
                </g>
              ) : null}
              <text x="150" y="175" textAnchor="middle" fill={swapped ? TOKENS.colors.accentRose : TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="19" fontWeight="700">
                {swapped ? "RECONSTRUCT FROM ZERO" : "SHARED CONTEXT"}
              </text>
            </svg>

            <div style={slideUpStyle(frame, fps, beat6.start + 24, 20)}>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${swapped ? TONE_STYLES.rose.border : TONE_STYLES.cyan.border}`,
                  borderRadius: 24,
                  padding: "28px 30px",
                  minHeight: 220,
                  boxShadow: swapped ? `0 0 34px ${TONE_STYLES.rose.glow}` : "none",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: swapped ? TOKENS.colors.accentRose : TOKENS.colors.accent, marginBottom: 10 }}>REVIEWER</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                  {swapped ? "Starts from zero" : "Shares the context"}
                </div>
                <div style={{ marginTop: 14, fontSize: 24, color: TOKENS.colors.textSecondary }}>
                  {swapped ? "Rebuilds system intent alone" : "Reviews tradeoffs already understood"}
                </div>
              </div>
            </div>
          </div>

          <div style={{ minHeight: 64, marginTop: 22, display: "flex", justifyContent: "center" }}>
            {blurredP > 0.01 ? (
              <div style={{ opacity: blurredP, transform: `scale(${interpolate(blurredP, [0, 1], [0.9, 1])})` }}>
                <Pill tone="amber" size="lg">Qodo finding · Lower peer trust · Unclear authorship</Pill>
              </div>
            ) : null}
          </div>

          <div style={{ minHeight: 150, marginTop: 10 }}>
            {hesitateP > 0.01 ? (
              <div
                style={{
                  opacity: hesitateP,
                  transform: `translateY(${interpolate(hesitateP, [0, 1], [20, 0])}px)`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.rose.border}`,
                  borderRadius: 22,
                  padding: "22px 30px",
                }}
              >
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                    Untouched 400-line PR in the queue
                  </div>
                  <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>Fear of missing a silent production outage</div>
                </div>
                <div style={{ display: "flex", alignItems: "center", gap: 12, color: TOKENS.colors.accentRose, fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800 }}>
                  <span
                    style={{
                      display: "inline-block",
                      width: 18,
                      height: 18,
                      borderRadius: "50%",
                      backgroundColor: TOKENS.colors.accentRose,
                      opacity: 0.45 + Math.abs(Math.sin((frame - hesitateCue) * 0.12)) * 0.55,
                    }}
                  />
                  WAITING…
                </div>
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
