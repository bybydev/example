import React from "react";
import { Lock } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle } from "../../ui/motion";
import { AnimatedNumber, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const CHART_H = 330;

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);
  const d = clip?.durationInFrames ?? 300;
  const frozenCue = cueFrame(clip, "frozen", Math.round(d * 0.18), chapter.startFrame);
  const jumpedCue = cueFrame(clip, "jumped", Math.round(d * 0.42), chapter.startFrame);
  const swungCue = cueFrame(clip, "swung", Math.round(d * 0.68), chapter.startFrame);
  const skillCue = cueFrame(clip, "skill", Math.round(d * 0.9), chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { fadeInFrames: 0, keepAtEnd: true });
  const jumpP = progressBetween(frame, jumpedCue, jumpedCue + 42);
  const swingP = progressBetween(frame, swungCue, swungCue + 42);
  const coreShift = interpolate(jumpP, [0, 1], [0, -330]);
  const bar2H = interpolate(jumpP, [0, 1], [52.8, 66.5]) / 75 * CHART_H;

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="magnetic-snap" from={frozenCue} volume={0.3} />
      <Sfx name="scale-up" from={jumpedCue} durationInFrames={45} volume={0.28} />
      <Sfx name="chime-positive" from={swungCue} durationInFrames={36} volume={0.26} />
      <Sfx name="pop-in" from={skillCue} volume={0.3} />

      <SceneBeat window={window}>
        <div style={{ position: "relative", height: 900, width: "100%" }}>
          {/* Top row: Model Core glides left, lift chart mounts right */}
          <div
            style={{
              position: "absolute",
              top: 30,
              left: "50%",
              display: "flex",
              alignItems: "center",
              gap: 90,
              transform: `translateX(calc(-50% + ${coreShift}px))`,
            }}
          >
            {/* Model Core + dashed Wrapper Ring */}
            <div style={{ position: "relative", width: 430, height: 430, flexShrink: 0 }}>
              <div
                style={{
                  position: "absolute",
                  inset: 0,
                  borderRadius: "50%",
                  border: `4px dashed ${frame >= skillCue ? TOKENS.colors.accent : TONE_STYLES.cyan.border}`,
                  boxShadow: frame >= skillCue ? `0 0 54px ${TOKENS.colors.accentGlow}` : "none",
                }}
              />
              <div
                style={{
                  position: "absolute",
                  inset: 58,
                  borderRadius: "50%",
                  backgroundColor: TOKENS.colors.surfaceElevated,
                  border: `3px solid ${TOKENS.colors.accent}`,
                  boxShadow: `0 0 44px ${TOKENS.colors.accentGlow}, 0 18px 40px rgba(0,0,0,0.4)`,
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 8,
                  textAlign: "center",
                  padding: 20,
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, letterSpacing: "0.1em", color: TOKENS.colors.accent, fontWeight: 800 }}>
                  MODEL CORE
                </span>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 27, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                  gpt-5.2-codex
                </span>
                <span style={{ fontSize: 17, color: TOKENS.colors.textSecondary }}>frozen weights</span>
              </div>
              {frame >= frozenCue ? (
                <div style={{ ...slideUpStyle(frame, fps, frozenCue, 18), position: "absolute", bottom: -18, left: "50%", transform: `translateX(-50%)` }}>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 10,
                      backgroundColor: TONE_STYLES.cyan.bg,
                      border: `2px solid ${TOKENS.colors.accent}`,
                      borderRadius: 999,
                      padding: "10px 20px",
                      boxShadow: `0 0 28px ${TOKENS.colors.accentGlow}`,
                      whiteSpace: "nowrap",
                    }}
                  >
                    <Lock size={20} color={TOKENS.colors.accent} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accent }}>
                      Weights Frozen · 0 Changes
                    </span>
                  </div>
                </div>
              ) : null}
            </div>

            {/* Terminal-Bench lift chart */}
            {frame >= jumpedCue ? (
              <div style={{ ...slideUpStyle(frame, fps, jumpedCue, 26), width: 560, flexShrink: 0 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary, marginBottom: 18 }}>
                  TERMINAL-BENCH 2.0 LIFT · LANGCHAIN · FEB 2026
                </div>
                <div style={{ display: "flex", alignItems: "flex-end", gap: 56, height: CHART_H + 70, borderBottom: `2px solid ${TOKENS.colors.borderStrong}`, paddingBottom: 0 }}>
                  <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "flex-end", height: "100%" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 34, fontWeight: 800, color: TONE_STYLES.amber.main, marginBottom: 10 }}>52.8%</span>
                    <div style={{ width: 130, height: 52.8 / 75 * CHART_H, borderRadius: "14px 14px 0 0", backgroundColor: "rgba(245,158,11,0.35)", border: `2px solid ${TONE_STYLES.amber.main}` }} />
                    <span style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 12, textAlign: "center" }}>Outside Top 30</span>
                  </div>
                  <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "flex-end", height: "100%" }}>
                    <AnimatedNumber from={52.8} to={66.5} progress={jumpP} decimals={1} suffix="%" tone="emerald" size={44} />
                    <div style={{ width: 130, height: bar2H, borderRadius: "14px 14px 0 0", backgroundColor: "rgba(52,211,153,0.4)", border: `2px solid ${TONE_STYLES.emerald.main}`, boxShadow: `0 0 30px ${TONE_STYLES.emerald.glow}`, marginTop: 8 }} />
                    <span style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 12, textAlign: "center" }}>Top 5 · +13.7 pts</span>
                  </div>
                </div>
              </div>
            ) : null}
          </div>

          {/* Horizontal 8-harness spread bar */}
          {frame >= swungCue ? (
            <div style={{ ...slideUpStyle(frame, fps, swungCue, 24), position: "absolute", top: 600, left: 180, right: 180 }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 12 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>
                  SAME MODEL · 8 HARNESSES · 25 TASKS
                </span>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800 }}>
                  <span style={{ color: TONE_STYLES.amber.main }}>68%</span>
                  <span style={{ color: TOKENS.colors.textSecondary }}> → </span>
                  <span style={{ color: TONE_STYLES.emerald.main }}>88% · +20 pts</span>
                </span>
              </div>
              <div style={{ height: 44, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.06)", border: `1px solid ${TOKENS.colors.border}`, overflow: "hidden", position: "relative" }}>
                <div style={{ width: "68%", height: "100%", backgroundColor: "rgba(245,158,11,0.35)", borderRight: `2px solid ${TONE_STYLES.amber.main}` }} />
                <div style={{ position: "absolute", left: 0, top: 0, height: "100%", width: `${68 + 20 * swingP}%`, backgroundColor: "rgba(52,211,153,0.45)", borderRight: `2px solid ${TONE_STYLES.emerald.main}` }} />
              </div>
            </div>
          ) : null}

          {/* Hero stamp */}
          {frame >= skillCue ? (
            <div style={{ ...slideUpStyle(frame, fps, skillCue, 22), position: "absolute", top: 742, left: 0, right: 0, display: "flex", flexDirection: "column", alignItems: "center", gap: 14 }}>
              <Pill tone="cyan" size="lg">HARNESS ENGINEERING</Pill>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 46, fontWeight: 700, color: TOKENS.colors.textPrimary, textAlign: "center" }}>
                Why the Wrapper Beats the Model
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
