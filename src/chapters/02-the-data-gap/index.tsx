import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { AnimatedNumber, GaugeRing, MeterBar, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const PanelTitle: React.FC<{ children: React.ReactNode; tone: SemanticTone }> = ({ children, tone }) => (
  <div
    style={{
      fontFamily: TOKENS.fonts.mono,
      fontSize: 24,
      fontWeight: 800,
      letterSpacing: "0.08em",
      color: TONE_STYLES[tone].main,
      marginBottom: 22,
    }}
  >
    {children}
  </div>
);

const BarRow: React.FC<{
  label: string;
  valueLabel: string;
  targetPct: number;
  progress: number;
  tone: SemanticTone;
}> = ({ label, valueLabel, targetPct, progress, tone }) => (
  <div style={{ marginBottom: 4 }}>
    <MeterBar label={label} percent={targetPct * progress} tone={tone} valueLabel={valueLabel} height={26} />
  </div>
);

export const DataGapChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clip2 = clips[0];
  const clip3 = clips[1];
  const beat2 = clipRange(clip2, chapter.startFrame, 0, chapter.durationInFrames);
  const beat3 = clipRange(clip3, chapter.startFrame, 0, chapter.durationInFrames);

  const doubledCue = cueFrame(clip2, "doubled", 348, chapter.startFrame);
  const waitedCue = cueFrame(clip2, "waited", 441, chapter.startFrame);
  const harvardCue = cueFrame(clip2, "Harvard", 536, chapter.startFrame);
  const stretchedCue = cueFrame(clip2, "stretched", 887, chapter.startFrame);

  const rankingCue = cueFrame(clip3, "ranking", 431, chapter.startFrame);
  const paceCue = cueFrame(clip3, "four", 661, chapter.startFrame);
  const fortyCue = cueFrame(clip2, "forty", 739, chapter.startFrame);
  const thirtyCue = cueFrame(clip2, "thirty", 776, chapter.startFrame);
  const manualCue = cueFrame(clip3, "manual", 918, chapter.startFrame);

  const window2 = sceneWindow(frame, beat2.start, beat2.end, {});
  const window3 = sceneWindow(frame, beat3.start, beat3.end, { keepAtEnd: true });

  const throughputP = progressBetween(frame, beat2.start + 60, doubledCue);
  const sizeP = progressBetween(frame, beat2.start + 150, doubledCue + 30);
  const sizeStampP = springAt(frame, fps, doubledCue);
  const waitP = springAt(frame, fps, waitedCue);
  const glideP = progressBetween(frame, harvardCue, harvardCue + 36);
  const harvardPanelP = springAt(frame, fps, harvardCue + 20);
  const mergeHighlight = frame >= stretchedCue;

  const chipsLabels = ["Trusting AI", "Integration", "Security", "Cost"] as const;
  const gaugeP = springAt(frame, fps, paceCue + 24);
  const manualP = springAt(frame, fps, manualCue);

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={doubledCue} volume={0.32} />
      <Sfx name="error-buzz" from={waitedCue} volume={0.3} />
      <Sfx name="slide" from={harvardCue} volume={0.26} />
      <Sfx name="thud-low" from={stretchedCue} volume={0.34} />
      <Sfx name="data-blip" from={rankingCue} volume={0.3} />
      <Sfx name="data-blip" from={rankingCue + 28} volume={0.22} />
      <Sfx name="data-blip" from={rankingCue + 56} volume={0.22} />
      <Sfx name="scale-down" from={paceCue} volume={0.3} />
      <Sfx name="thud-low" from={manualCue} volume={0.34} />

      <SceneBeat window={window2}>
        <div style={{ position: "relative", width: "100%", height: 800 }}>
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: 70,
              width: 880,
              marginLeft: -440,
              transform: `translateX(${interpolate(glideP, [0, 1], [0, -440])}px)`,
            }}
          >
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${TONE_STYLES.emerald.border}`,
                borderRadius: 26,
                padding: "30px 34px",
                height: 560,
                boxShadow: `0 0 40px ${TONE_STYLES.emerald.glow}`,
              }}
            >
              <PanelTitle tone="emerald">DX 2026 · 500+ ORGANIZATIONS</PanelTitle>
              <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
                <BarRow label="Weekly TrueThroughput" valueLabel="+75.5%" targetPct={75} progress={throughputP} tone="emerald" />
                <div>
                  <BarRow label="Median PR Size" valueLabel="+122%" targetPct={96} progress={sizeP} tone="emerald" />
                  {sizeStampP > 0.01 ? (
                    <div style={{ opacity: sizeStampP, marginTop: 10 }}>
                      <Pill tone="amber" size="lg">+122% Size — more than doubled</Pill>
                    </div>
                  ) : (
                    <div style={{ height: 40, marginTop: 10 }} />
                  )}
                </div>
                <div style={{ minHeight: 104 }}>
                  {waitP > 0.01 ? (
                    <div
                      style={{
                        opacity: waitP,
                        transform: `translateY(${interpolate(waitP, [0, 1], [18, 0])}px)`,
                        backgroundColor: TONE_STYLES.rose.bg,
                        border: `2px solid ${TONE_STYLES.rose.border}`,
                        borderRadius: 18,
                        padding: "20px 24px",
                      }}
                    >
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                        +105% First-Review Wait
                      </div>
                      <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                        Teams with 80%+ AI-authored code vs. 20–40%
                      </div>
                    </div>
                  ) : null}
                </div>
              </div>
            </div>
          </div>

          {harvardPanelP > 0.01 ? (
            <div
              style={{
                position: "absolute",
                left: 1090,
                top: 70,
                width: 620,
                opacity: harvardPanelP,
                transform: `translateX(${interpolate(harvardPanelP, [0, 1], [40, 0])}px)`,
              }}
            >
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.amber.border}`,
                  borderRadius: 26,
                  padding: "30px 34px",
                  height: 560,
                }}
              >
                <PanelTitle tone="amber">HARVARD / JELLYFISH · 655 FIRMS</PanelTitle>
                <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textSecondary }}>LINES OF CODE</div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 56, fontWeight: 800, color: frame >= fortyCue ? TOKENS.colors.accentEmerald : TOKENS.colors.textPrimary }}>+44%</div>
                  </div>
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textSecondary }}>PRs OPENED</div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 56, fontWeight: 800, color: frame >= thirtyCue ? TOKENS.colors.accentWarm : TOKENS.colors.textPrimary }}>+35.7%</div>
                  </div>
                  <div
                    style={{
                      backgroundColor: mergeHighlight ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.03)",
                      border: `2px solid ${mergeHighlight ? TONE_STYLES.rose.main : TOKENS.colors.border}`,
                      borderRadius: 18,
                      padding: "20px 24px",
                      boxShadow: mergeHighlight ? `0 0 34px ${TONE_STYLES.rose.glow}` : "none",
                    }}
                  >
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                      +56.1% Time to Merge
                    </div>
                    <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>+1.99 days, submission to merge</div>
                  </div>
                </div>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      <SceneBeat window={window3}>
        <div style={{ width: "100%", maxWidth: 1560, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat3.start + 6, 18)}>
            <SectionTitle title="The #1 Delivery Constraint" tone="cyan" style={{ marginBottom: 30 }} />
          </div>

          <div style={{ position: "relative", height: 400 }}>
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: 10,
                width: 1040,
                marginLeft: -520,
                transform: `translateX(${interpolate(progressBetween(frame, paceCue, paceCue + 44), [0, 1], [0, -270])}px)`,
              }}
            >
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  borderRadius: 26,
                  padding: "28px 34px",
                }}
              >
                <div style={{ textAlign: "center", fontFamily: TOKENS.fonts.mono, fontSize: 20, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary, marginBottom: 18 }}>
                  QODO 2026 · STATE OF AI CODE QUALITY
                </div>
                <div style={{ display: "flex", justifyContent: "space-around", alignItems: "center" }}>
                  <div style={{ textAlign: "center" }}>
                    <AnimatedNumber from={0} to={26} suffix="%" progress={progressBetween(frame, beat3.start + 40, rankingCue - 30)} tone="cyan" size={64} />
                    <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary }}>Developers</div>
                  </div>
                  <div
                    style={{
                      opacity: springAt(frame, fps, rankingCue),
                      transform: `scale(${interpolate(springAt(frame, fps, rankingCue), [0, 1], [0.85, 1])})`,
                      padding: "16px 26px",
                      borderRadius: 18,
                      backgroundColor: TONE_STYLES.cyan.bg,
                      border: `2px solid ${TONE_STYLES.cyan.main}`,
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 32,
                      fontWeight: 800,
                      color: TOKENS.colors.textPrimary,
                      textAlign: "center",
                    }}
                  >
                    #1 Review
                    <br />
                    &amp; Validation
                  </div>
                  <div style={{ textAlign: "center" }}>
                    <AnimatedNumber from={0} to={26} suffix="%" progress={progressBetween(frame, beat3.start + 40, rankingCue - 30)} tone="cyan" size={64} />
                    <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary }}>Leaders</div>
                  </div>
                </div>
                <div style={{ display: "flex", gap: 14, justifyContent: "center", marginTop: 26, minHeight: 48, flexWrap: "wrap" }}>
                  {chipsLabels.map((label, idx) => {
                    const chipP = springAt(frame, fps, rankingCue + idx * 28);
                    return (
                      <span
                        key={label}
                        style={{
                          opacity: chipP,
                          transform: `translateY(${interpolate(chipP, [0, 1], [12, 0])}px)`,
                          padding: "10px 20px",
                          borderRadius: 999,
                          backgroundColor: "rgba(255,255,255,0.05)",
                          border: `1.5px solid ${TOKENS.colors.border}`,
                          color: TOKENS.colors.textSecondary,
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 20,
                          fontWeight: 700,
                        }}
                      >
                        {label}
                      </span>
                    );
                  })}
                </div>
              </div>
            </div>

            {gaugeP > 0.01 ? (
              <div
                style={{
                  position: "absolute",
                  right: 30,
                  top: 40,
                  width: 380,
                  opacity: gaugeP,
                  transform: `translateX(${interpolate(gaugeP, [0, 1], [36, 0])}px)`,
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 12,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.rose.border}`,
                  borderRadius: 24,
                  padding: "26px 20px",
                }}
              >
                <GaugeRing percent={3.7} progress={progressBetween(frame, paceCue + 24, paceCue + 72)} tone="rose" size={190} valueLabel="3.7%" />
                <div style={{ textAlign: "center", fontSize: 21, color: TOKENS.colors.textSecondary, lineHeight: 1.35 }}>
                  Leaders: existing processes sufficient as agents scale
                </div>
              </div>
            ) : null}
          </div>

          <div style={{ minHeight: 104, marginTop: 8 }}>
            {manualP > 0.01 ? (
              <div
                style={{
                  opacity: manualP,
                  transform: `translateY(${interpolate(manualP, [0, 1], [20, 0])}px)`,
                  backgroundColor: TONE_STYLES.amber.bg,
                  border: `2px solid ${TONE_STYLES.amber.border}`,
                  borderRadius: 20,
                  padding: "24px 30px",
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                  50%+ protecting quality via unscalable manual effort
                </span>
                <span style={{ fontFamily: TOKENS.fonts.handwritten, fontSize: 34, color: TOKENS.colors.accentWarm }}>cannot stretch further</span>
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
