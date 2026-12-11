import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { AnimatedNumber, MeterBar, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const Bar: React.FC<{
  label: string;
  targetPct: number;
  progress: number;
  tone: "emerald" | "rose";
  height?: number;
}> = ({ label, targetPct, progress, tone, height = 44 }) => {
  const t = TONE_STYLES[tone];
  return (
    <div style={{ width: "100%" }}>
      <div
        style={{
          display: "flex",
          justifyContent: "space-between",
          alignItems: "baseline",
          marginBottom: 10,
        }}
      >
        <span
          style={{
            fontFamily: TOKENS.fonts.mono,
            fontSize: 21,
            fontWeight: 800,
            letterSpacing: "0.08em",
            color: TOKENS.colors.textSecondary,
          }}
        >
          {label}
        </span>
      </div>
      <div
        style={{
          width: "100%",
          height,
          borderRadius: 999,
          backgroundColor: "rgba(255,255,255,0.07)",
          border: `1px solid ${TOKENS.colors.border}`,
          overflow: "hidden",
        }}
      >
        <div
          style={{
            width: `${targetPct * progress}%`,
            height: "100%",
            borderRadius: 999,
            backgroundColor: t.main,
            boxShadow: `0 0 22px ${t.glow}`,
          }}
        />
      </div>
    </div>
  );
};

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);
  const pickupCue = cueFrame(clip, "pickup", 277, chapter.startFrame);
  const eighteenCue = cueFrame(clip, "eighteen", 425, chapter.startFrame);
  const acceptedCue = cueFrame(clip, "accepted", 542, chapter.startFrame);
  const bottleneckCue = cueFrame(clip, "bottleneck", 806, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { fadeInFrames: 0, keepAtEnd: true });
  const badgeP = springAt(frame, fps, beat.start + 4);
  const thesisP = springAt(frame, fps, beat.start + 22);
  const humanProgress = progressBetween(frame, pickupCue, pickupCue + 42);
  const agenticProgress = progressBetween(frame, eighteenCue, eighteenCue + 52);
  const acceptProgress = progressBetween(frame, acceptedCue, acceptedCue + 38);
  const gateP = springAt(frame, fps, bottleneckCue);
  const fixedCue = cueFrame(clip, "fixed", 721, chapter.startFrame);
  const chipsP = springAt(frame, fps, pickupCue + 8);
  const agenticChipsP = springAt(frame, fps, eighteenCue + 30);

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={pickupCue} volume={0.32} />
      <Sfx name="scale-up" from={eighteenCue} volume={0.3} />
      <Sfx name="thud-low" from={acceptedCue} volume={0.34} />
      <Sfx name="magnetic-snap" from={bottleneckCue} volume={0.32} />

      <SceneBeat window={window}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 26,
            width: "100%",
            maxWidth: 1500,
            margin: "0 auto",
          }}
        >
          <div
            style={{
              opacity: badgeP,
              transform: `translateY(${interpolate(badgeP, [0, 1], [14, 0])}px)`,
              display: "inline-flex",
              alignItems: "center",
              gap: 14,
              padding: "12px 26px",
              borderRadius: 999,
              backgroundColor: TOKENS.colors.surface,
              border: `1.5px solid ${TONE_STYLES.cyan.border}`,
            }}
          >
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 22,
                fontWeight: 800,
                letterSpacing: "0.06em",
                color: TOKENS.colors.textPrimary,
              }}
            >
              LinearB 2026 · <AnimatedNumber from={0} to={8.1} decimals={1} suffix="M" progress={Math.min(1, frame / 240)} tone="cyan" size={24} /> Pull Requests
            </span>
          </div>

          <div
            style={{
              opacity: thesisP,
              transform: `translateY(${interpolate(thesisP, [0, 1], [16, 0])}px)`,
              fontFamily: TOKENS.fonts.display,
              fontSize: 44,
              fontWeight: 700,
              letterSpacing: "-0.02em",
              textAlign: "center",
              color: TOKENS.colors.textPrimary,
            }}
          >
            The real choke point in modern software engineering
          </div>

          <div style={{ width: "100%", display: "flex", flexDirection: "column", gap: 20, marginTop: 8 }}>
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `1.5px solid ${frame >= pickupCue ? TONE_STYLES.emerald.border : TOKENS.colors.border}`,
                borderRadius: 22,
                padding: "24px 30px",
              }}
            >
              <Bar label="UNASSISTED · HUMAN — PICKUP WAIT" targetPct={19} progress={humanProgress} tone="emerald" />
              {chipsP > 0.01 ? (
                <div style={{ opacity: chipsP, display: "flex", gap: 14, marginTop: 16 }}>
                  <Pill tone="emerald" size="lg">3.4h Pickup</Pill>
                  <Pill tone="emerald" size="lg">84.4% Merged</Pill>
                </div>
              ) : (
                <div style={{ height: 44, marginTop: 16 }} />
              )}
            </div>

            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `1.5px solid ${frame >= eighteenCue ? TONE_STYLES.rose.border : TOKENS.colors.border}`,
                borderRadius: 22,
                padding: "24px 30px",
                boxShadow: frame >= eighteenCue ? `0 0 36px ${TONE_STYLES.rose.glow}` : "none",
              }}
            >
              <Bar label="AGENTIC AI — PICKUP WAIT" targetPct={100} progress={agenticProgress} tone="rose" />
              {agenticChipsP > 0.01 ? (
                <div style={{ opacity: agenticChipsP, display: "flex", gap: 14, marginTop: 16, flexWrap: "wrap" }}>
                  <Pill tone="rose" size="lg">17.6h Pickup</Pill>
                  <Pill tone="rose" size="lg">5.2x Slower</Pill>
                  <Pill tone="amber" size="lg">2.6x Size</Pill>
                </div>
              ) : (
                <div style={{ height: 44, marginTop: 16 }} />
              )}
            </div>
          </div>

          <div style={{ width: "100%", minHeight: 150 }}>
            {frame >= beat.start + 24 ? (
              <div
                style={slideUpStyle(frame, fps, beat.start + 24, 18)}
              >
                <div
                  style={{
                    backgroundColor: TOKENS.colors.surface,
                    border: `1.5px solid ${TOKENS.colors.border}`,
                    borderRadius: 22,
                    padding: "22px 30px",
                    display: "grid",
                    gridTemplateColumns: "1fr 1fr",
                    gap: 36,
                  }}
                >
                  <MeterBar label="Human — 30-day acceptance" percent={84.4 * acceptProgress} tone="emerald" valueLabel={frame >= acceptedCue ? "84.4%" : "···"} height={24} />
                  <MeterBar label="Agentic AI — 30-day acceptance" percent={32.7 * acceptProgress} tone="rose" valueLabel={frame >= acceptedCue ? "32.7%" : "···"} height={24} />
                </div>
              </div>
            ) : (
              <div style={{ textAlign: "center", fontFamily: TOKENS.fonts.mono, fontSize: 20, letterSpacing: "0.08em", color: TOKENS.colors.textMuted, paddingTop: 30 }}>
                30-DAY ACCEPTANCE
              </div>
            )}
          </div>

          <div style={{ width: "100%", minHeight: 92, position: "relative" }}>
            {frame >= fixedCue && gateP < 0.98 ? (
              <div
                style={{
                  position: "absolute",
                  left: "50%",
                  top: 22,
                  transform: "translateX(-50%)",
                  opacity: springAt(frame, fps, fixedCue) * (1 - progressBetween(frame, bottleneckCue - 18, bottleneckCue)),
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 42,
                  color: TOKENS.colors.accentWarm,
                  whiteSpace: "nowrap",
                }}
              >
                — human attention stayed fixed
              </div>
            ) : null}
            {gateP > 0.01 ? (
              <div
                style={{
                  opacity: gateP,
                  transform: `scale(${interpolate(gateP, [0, 1], [0.92, 1])})`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 20,
                  padding: "20px 28px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.amber.bg,
                  border: `2px solid ${TONE_STYLES.amber.border}`,
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                  CODE REVIEW GATE
                </span>
                <span style={{ fontSize: 26, color: TOKENS.colors.textPrimary }}>
                  Writing got instant. Human attention stayed fixed.
                </span>
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
