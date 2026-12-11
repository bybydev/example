import React from "react";
import { CheckCircle2 } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { MeterBar, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const MetricCard: React.FC<{
  num: string;
  title: string;
  sub: string;
  tone: SemanticTone;
  p: number;
  children?: React.ReactNode;
}> = ({ num, title, sub, tone, p, children }) => {
  const t = TONE_STYLES[tone];
  if (p < 0.02) {
    return (
      <div
        style={{
          height: 260,
          borderRadius: 24,
          border: "2px dashed rgba(255,255,255,0.16)",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          fontFamily: TOKENS.fonts.display,
          fontSize: 64,
          fontWeight: 800,
          color: "rgba(255,255,255,0.14)",
        }}
      >
        {num}
      </div>
    );
  }
  return (
    <div
      style={{
        opacity: p,
        transform: `translateY(${interpolate(p, [0, 1], [24, 0])}px)`,
        height: 260,
        borderRadius: 24,
        backgroundColor: TOKENS.colors.surface,
        border: `2px solid ${t.border}`,
        boxShadow: p > 0.5 ? `0 0 30px ${t.glow}` : "none",
        padding: "24px 28px",
      }}
    >
      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: t.main }}>
        METRIC {num}
      </div>
      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 33, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 10, lineHeight: 1.15 }}>{title}</div>
      <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 8 }}>{sub}</div>
      {children}
    </div>
  );
};

export const MeasuringChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [clip14, clip15, clip16] = clips;
  const beat14 = clipRange(clip14, chapter.startFrame, 0, chapter.durationInFrames);
  const beat15 = clipRange(clip15, chapter.startFrame, 0, chapter.durationInFrames);
  const beat16 = clipRange(clip16, chapter.startFrame, 0, chapter.durationInFrames);

  const formallyCue = cueFrame(clip14, "formally", 225, chapter.startFrame);
  const completionsCue = cueFrame(clip14, "Counting", 470, chapter.startFrame);
  const yetCue = cueFrame(clip14, "yet", 340, chapter.startFrame);
  const speedCue = cueFrame(clip14, "speed", 802, chapter.startFrame);

  const segmentCue = cueFrame(clip15, "segment", 53, chapter.startFrame);
  const separatelyCue = cueFrame(clip15, "separately", 415, chapter.startFrame);
  const togetherCue = cueFrame(clip15, "together", 322, chapter.startFrame);
  const abandonedCue = cueFrame(clip15, "abandoned", 674, chapter.startFrame);
  const watchCue = cueFrame(clip15, "watch", 731, chapter.startFrame);
  const escapedCue = cueFrame(clip15, "escaped", 883, chapter.startFrame);

  const cheaplyCue = cueFrame(clip16, "cheaply", 369, chapter.startFrame);
  const aliveCue = cueFrame(clip16, "alive", 594, chapter.startFrame);
  const questionCue = cueFrame(clip16, "question", 697, chapter.startFrame);

  const window14 = sceneWindow(frame, beat14.start, beat14.end, {});
  const window15 = sceneWindow(frame, beat15.start, beat15.end, {});
  const window16 = sceneWindow(frame, beat16.start, beat16.end, { keepAtEnd: true });

  const formallyP = springAt(frame, fps, formallyCue);
  const stampP = springAt(frame, fps, speedCue);

  const streamLabels = ["Unassisted", "AI-Assisted", "Agentic AI"] as const;
  const card1P = springAt(frame, fps, separatelyCue);
  const card2P = springAt(frame, fps, abandonedCue);
  const card3P = springAt(frame, fps, watchCue);
  const card4P = springAt(frame, fps, escapedCue);

  const automated = frame >= cheaplyCue;
  const glide16P = progressBetween(frame, cheaplyCue, cheaplyCue + 48);
  const pillars = ["Shared Mental Model", "Long-Term Maintainability", "System Judgment"] as const;
  const questionP = springAt(frame, fps, questionCue);

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={formallyCue} volume={0.3} />
      <Sfx name="data-blip" from={completionsCue} volume={0.3} />
      <Sfx name="thud-low" from={speedCue} volume={0.34} />
      <Sfx name="toggle-on" from={segmentCue} volume={0.3} />
      <Sfx name="pop-in" from={separatelyCue} volume={0.3} />
      <Sfx name="pop-in" from={abandonedCue} volume={0.3} />
      <Sfx name="pop-in" from={watchCue} volume={0.3} />
      <Sfx name="pop-in" from={escapedCue} volume={0.3} />
      <Sfx name="slide" from={cheaplyCue} volume={0.26} />
      <Sfx name="pop-in" from={aliveCue} volume={0.3} />
      <Sfx name="pop-in" from={aliveCue + 14} volume={0.22} />
      <Sfx name="pop-in" from={aliveCue + 28} volume={0.22} />
      <Sfx name="chime-positive" from={questionCue} durationInFrames={36} volume={0.26} />

      <SceneBeat window={window14}>
        <div style={{ width: "100%", maxWidth: 1560, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat14.start + 6, 18)}>
            <SectionTitle title="Measure Flow, Not Unreviewed Inventory" tone="amber" style={{ marginBottom: 24 }} />
          </div>

          <div style={{ minHeight: 230 }}>
            {frame < formallyCue ? (
              <div style={{ display: "flex", justifyContent: "center", paddingTop: 60 }}>
                <div style={slideUpStyle(frame, fps, beat14.start + 14, 18)}>
                  <div style={{ padding: "26px 36px", borderRadius: 999, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                    Are we measuring flow — or inventory?
                  </div>
                </div>
              </div>
            ) : (
              <div style={{ opacity: formallyP, display: "grid", gridTemplateColumns: "1fr 1fr", gap: 26 }}>
                <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, borderRadius: 24, padding: "26px 30px" }}>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 64, fontWeight: 800, color: TOKENS.colors.accentWarm }}>44.7%</div>
                  <div style={{ fontSize: 24, color: TOKENS.colors.textSecondary, marginTop: 8 }}>of organizations don&apos;t formally measure AI delivery impact</div>
                </div>
                <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${frame >= yetCue ? TOKENS.colors.accentRose : TONE_STYLES.rose.border}`, borderRadius: 24, padding: "26px 30px", boxShadow: frame >= yetCue ? `0 0 30px ${TONE_STYLES.rose.glow}` : "none" }}>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 64, fontWeight: 800, color: TOKENS.colors.accentRose }}>76.1%</div>
                  <div style={{ fontSize: 24, color: TOKENS.colors.textSecondary, marginTop: 8 }}>of leaders claim gains — from adoption signals alone</div>
                </div>
              </div>
            )}
          </div>

          <div style={{ position: "relative", minHeight: 330, marginTop: 18 }}>
            <div style={{ display: "flex", gap: 28, alignItems: "stretch" }}>
              <div style={{ flex: 1, display: "flex", gap: 14, flexWrap: "wrap", alignContent: "flex-start" }}>
                {["Lines generated", "Suggestions accepted", "Editor completions"].map((label, idx) => {
                  const p = springAt(frame, fps, completionsCue + idx * 16);
                  return p > 0.01 ? (
                    <span key={label} style={{ opacity: p, padding: "12px 20px", borderRadius: 999, backgroundColor: "rgba(255,255,255,0.05)", border: `1.5px solid ${TOKENS.colors.border}`, color: TOKENS.colors.textSecondary, fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700 }}>
                      {label} ↑
                    </span>
                  ) : null;
                })}
              </div>
              <div style={{ width: 340, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 12, padding: "18px", borderRadius: 20, backgroundColor: TONE_STYLES.amber.bg, border: `2px solid ${TONE_STYLES.amber.border}` }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentWarm }}>REVIEW GATE</span>
                <span style={{ fontSize: 20, color: TOKENS.colors.textSecondary, textAlign: "center" }}>fixed-width human QC</span>
              </div>
            </div>
            <div style={{ display: "flex", gap: 14, marginTop: 22, flexWrap: "wrap" }}>
              {[0, 1, 2, 3, 4, 5, 6, 7].map((i) => {
                const p = springAt(frame, fps, completionsCue + 30 + i * 12);
                return p > 0.01 ? (
                  <div
                    key={i}
                    style={{
                      opacity: p,
                      transform: `translateY(${interpolate(p, [0, 1], [18, 0])}px)`,
                      width: 92,
                      height: 72,
                      borderRadius: 12,
                      backgroundColor: "rgba(168,184,206,0.16)",
                      border: `1.5px solid ${TOKENS.colors.border}`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 17,
                      color: TOKENS.colors.textMuted,
                    }}
                  >
                    WIP-{i + 1}
                  </div>
                ) : (
                  <div key={i} style={{ width: 92, height: 72 }} />
                );
              })}
            </div>
            {stampP > 0.01 ? (
              <div
                style={{
                  position: "absolute",
                  left: "50%",
                  top: 120,
                  transform: `translateX(-50%) rotate(-3deg) scale(${interpolate(stampP, [0, 1], [1.35, 1])})`,
                  opacity: stampP,
                  padding: "20px 34px",
                  borderRadius: 16,
                  border: `3px solid ${TOKENS.colors.accentWarm}`,
                  backgroundColor: "rgba(245,158,11,0.16)",
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 36,
                  fontWeight: 800,
                  color: TOKENS.colors.accentWarm,
                  whiteSpace: "nowrap",
                }}
              >
                UNINSPECTED WIP = INVENTORY WASTE
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window15}>
        <div style={{ width: "100%", maxWidth: 1580, margin: "0 auto" }}>
          <div style={{ display: "flex", alignItems: "center", gap: 18, marginBottom: 26, minHeight: 84 }}>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accent, whiteSpace: "nowrap" }}>
              SEGMENT BY TYPE
            </span>
            <div style={{ display: "flex", gap: 14, flex: 1 }}>
              {streamLabels.map((label, idx) => {
                const p = springAt(frame, fps, segmentCue + idx * 55);
                const t: SemanticTone = idx === 0 ? "emerald" : idx === 1 ? "cyan" : "rose";
                return (
                  <div
                    key={label}
                    style={{
                      opacity: p,
                      transform: `translateY(${interpolate(p, [0, 1], [16, 0])}px)`,
                      flex: 1,
                      textAlign: "center",
                      padding: "16px 12px",
                      borderRadius: 16,
                      backgroundColor: TONE_STYLES[t].bg,
                      border: `2px solid ${TONE_STYLES[t].border}`,
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 800,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {label}
                  </div>
                );
              })}
            </div>
            <span style={{ opacity: fadeIn(frame, togetherCue, 16), fontFamily: TOKENS.fonts.handwritten, fontSize: 32, color: TOKENS.colors.accent }}>
              four signals together
            </span>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gridTemplateRows: "260px 260px", gap: 24 }}>
            <MetricCard num="1" title="Time to First Human Review" sub="Exclude bot comments — fast bots must not hide slow queues" tone="cyan" p={card1P}>
              {frame >= separatelyCue + 70 ? (
                <div style={{ opacity: fadeIn(frame, separatelyCue + 70, 14), marginTop: 16, display: "flex", gap: 12, alignItems: "center" }}>
                  <Pill tone="emerald" size="sm">Bot: 12s</Pill>
                  <span style={{ fontSize: 20, color: TOKENS.colors.textMuted }}>≠</span>
                  <Pill tone="rose" size="sm">Human: 17.6h</Pill>
                </div>
              ) : null}
            </MetricCard>
            <MetricCard num="2" title="30-Day Acceptance Rate" sub="Catch abandoned PRs hiding in review" tone="amber" p={card2P}>
              <div style={{ marginTop: 18 }}>
                <MeterBar label="Agentic acceptance" percent={32.7 * progressBetween(frame, abandonedCue, abandonedCue + 44)} tone="amber" valueLabel="32.7%" height={18} />
              </div>
            </MetricCard>
            <MetricCard num="3" title="Median PR Size" sub="Guard the 400-LOC cognitive ceiling" tone="emerald" p={card3P} />
            <MetricCard num="4" title="Rework & Escaped Defects" sub="By risk tier — catch automated lanes leaking bugs" tone="rose" p={card4P} />
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window16}>
        <div style={{ width: "100%", maxWidth: 1580, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat16.start + 6, 18)}>
            <SectionTitle title="The Real Job of Human Review" tone="emerald" style={{ marginBottom: 24 }} />
          </div>

          <div style={{ position: "relative", height: 430 }}>
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: 20,
                width: 900,
                marginLeft: -450,
                transform: `translateX(${interpolate(glide16P, [0, 1], [0, -340])}px)`,
              }}
            >
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${automated ? TONE_STYLES.cyan.border : TONE_STYLES.rose.border}`,
                  borderRadius: 24,
                  padding: "26px 30px",
                  minHeight: 300,
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, letterSpacing: "0.06em", color: automated ? TOKENS.colors.accent : TOKENS.colors.accentRose, marginBottom: 16 }}>
                  {automated ? "AUTOMATED PRE-REVIEW" : "OLD ROLE · MANUAL SPELLCHECKER"}
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  {["Formatting", "Boilerplate", "Routine syntax slips"].map((label, idx) => {
                    const p = automated ? 1 : springAt(frame, fps, beat16.start + 24 + idx * 110);
                    return (
                      <div key={label} style={{ opacity: p, display: "flex", alignItems: "center", gap: 12, fontSize: 27, color: automated ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary }}>
                        <CheckCircle2 size={26} color={automated ? TOKENS.colors.accent : TOKENS.colors.textMuted} />
                        <span style={{ position: "relative", textDecoration: automated ? "none" : "line-through", textDecorationColor: TOKENS.colors.accentRose, textDecorationThickness: 3 }}>
                          {label}
                        </span>
                      </div>
                    );
                  })}
                </div>
                {automated ? (
                  <div style={{ marginTop: 18, fontSize: 22, color: TOKENS.colors.accent }}>Machines handle this layer cheaply and consistently.</div>
                ) : null}
              </div>
            </div>

            {frame >= aliveCue ? (
              <div style={{ position: "absolute", right: 0, top: 20, width: 620 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentEmerald, marginBottom: 16 }}>
                  HUMAN REVIEW&apos;S CORE MANDATE
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  {pillars.map((label, idx) => {
                    const p = springAt(frame, fps, aliveCue + idx * 16);
                    return (
                      <div
                        key={label}
                        style={{
                          opacity: p,
                          transform: `translateX(${interpolate(p, [0, 1], [28, 0])}px)`,
                          padding: "18px 22px",
                          borderRadius: 16,
                          backgroundColor: TONE_STYLES.emerald.bg,
                          border: `2px solid ${TONE_STYLES.emerald.border}`,
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 29,
                          fontWeight: 800,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {label}
                      </div>
                    );
                  })}
                </div>
              </div>
            ) : null}
          </div>

          <div style={{ minHeight: 120, display: "flex", justifyContent: "center", alignItems: "center" }}>
            {questionP > 0.01 ? (
              <div
                style={{
                  opacity: questionP,
                  transform: `scale(${interpolate(questionP, [0, 1], [0.92, 1])})`,
                  textAlign: "center",
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 46,
                  fontWeight: 800,
                  letterSpacing: "-0.02em",
                  color: TOKENS.colors.textPrimary,
                  textShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`,
                }}
              >
                “Is this actually the right change for our system?”
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
