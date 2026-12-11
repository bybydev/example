import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow } from "../../ui/motion";
import { AnimatedNumber, GaugeRing, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BarRow, BOX_STYLE, Reveal, Tag } from "../shared";

/**
 * 01-hook — The AI Speed Paradox (P1, full-canvas).
 * Frame 0 opens alive on the 90% adoption gauge; telemetry bars land on
 * "contradiction"/"slipped"; the LEVEL 1 stamp lands on "trapped" and holds
 * calmly under the config-only brand sting (keepAtEnd).
 */
export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);

  const fasterCue = cueFrame(clip, "faster", 169, chapter.startFrame);
  const contradictionCue = cueFrame(clip, "contradiction", 290, chapter.startFrame);
  const slippedCue = cueFrame(clip, "slipped", 512, chapter.startFrame);
  const trappedCue = cueFrame(clip, "trapped", 749, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, {
    fadeInFrames: 0,
    keepAtEnd: true,
  });

  const gaugeProgress = progressBetween(frame, beat.start + 8, beat.start + 150);
  const clusterGlide = interpolate(
    progressBetween(frame, fasterCue, fasterCue + 34),
    [0, 1],
    [0, -350]
  );
  const telemetryProgress = progressBetween(frame, contradictionCue, contradictionCue + 46);
  const prSizeProgress = progressBetween(frame, contradictionCue + 6, contradictionCue + 56);
  const reviewWaitProgress = progressBetween(frame, contradictionCue + 20, contradictionCue + 78);
  const deploysProgress = progressBetween(frame, slippedCue, slippedCue + 52);
  const trappedProgress = progressBetween(frame, trappedCue, trappedCue + 10);
  const telemetryOpacity = interpolate(trappedProgress, [0, 1], [1, 0.38]);
  const clusterOpacity = interpolate(trappedProgress, [0, 1], [1, 0.5]);

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={fasterCue} volume={0.3} />
      <Sfx name="slide" from={contradictionCue} volume={0.24} />
      <Sfx name="thud-low" from={slippedCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={trappedCue} volume={0.32} />

      <SceneBeat window={window}>
        <div style={BOX_STYLE}>
          {/* Adoption cluster: centered at frame 0, glides left on "faster"/"contradiction" */}
          <div
            style={{
              position: "absolute",
              left: 640,
              top: 400,
              width: 400,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 18,
              opacity: clusterOpacity,
              transform: `translateX(${clusterGlide}px)`,
            }}
          >
            <GaugeRing
              percent={90}
              progress={gaugeProgress}
              tone="emerald"
              size={330}
              strokeWidth={20}
              label="AI ADOPTION · DORA 2025"
            />
            {frame >= fasterCue ? (
              <Reveal frame={frame} fps={fps} start={fasterCue} distance={16}>
                <Tag tone="emerald" size={22}>
                  &gt;80% feel faster
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 44 }} />
            )}
          </div>

          {/* Telemetry panel: springs in on "contradiction" */}
          {frame >= contradictionCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={contradictionCue}
              distance={30}
              style={{ position: "absolute", left: 950, top: 150, width: 690, height: 540 }}
            >
              <div
                style={{
                  height: "100%",
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TOKENS.colors.borderStrong}`,
                  borderRadius: 24,
                  padding: "30px 34px",
                  opacity: telemetryOpacity,
                  boxShadow: "0 18px 44px rgba(0,0,0,0.4)",
                  display: "flex",
                  flexDirection: "column",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "baseline",
                    marginBottom: 8,
                  }}
                >
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 30,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Faros AI telemetry
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 19,
                      color: TOKENS.colors.textMuted,
                    }}
                  >
                    n = 22,000 devs
                  </span>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 17,
                    color: TOKENS.colors.textMuted,
                    marginBottom: 30,
                  }}
                >
                  lowest-AI quarter → highest-AI quarter
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 34 }}>
                  <BarRow
                    label="PR size"
                    valueLabel=""
                    percent={37 * prSizeProgress}
                    tone="amber"
                    labelWidth={230}
                  />
                  <div style={{ marginTop: -22, display: "flex", justifyContent: "flex-end" }}>
                    <AnimatedNumber
                      to={51}
                      progress={prSizeProgress}
                      prefix="+"
                      suffix="%"
                      tone="amber"
                      size={34}
                    />
                  </div>
                  <BarRow
                    label="Time in review"
                    valueLabel=""
                    percent={100 * reviewWaitProgress}
                    tone="rose"
                    labelWidth={230}
                  />
                  <div style={{ marginTop: -22, display: "flex", justifyContent: "flex-end" }}>
                    <AnimatedNumber
                      to={441}
                      progress={reviewWaitProgress}
                      prefix="+"
                      suffix="%"
                      tone="rose"
                      size={34}
                    />
                  </div>
                  {frame >= slippedCue ? (
                    <>
                      <BarRow
                        label="Weekly deploys"
                        valueLabel=""
                        percent={26 * deploysProgress}
                        tone="rose"
                        labelWidth={230}
                      />
                      <div style={{ marginTop: -22, display: "flex", justifyContent: "flex-end" }}>
                        <AnimatedNumber
                          to={-11.7}
                          progress={deploysProgress}
                          decimals={1}
                          suffix="%"
                          tone="rose"
                          size={34}
                        />
                      </div>
                    </>
                  ) : null}
                </div>
                <div style={{ marginTop: "auto" }}>
                  <Tag tone="rose" size={18}>
                    faster code · slower factory
                  </Tag>
                </div>
              </div>
            </Reveal>
          ) : null}

          {/* LEVEL 1 bottleneck stamp on "trapped" */}
          {frame >= trappedCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={trappedCue}
              distance={10}
              style={{
                position: "absolute",
                left: 560,
                top: 330,
                width: 560,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 20,
              }}
            >
              <div
                style={{
                  transform: "rotate(-5deg)",
                  padding: "22px 54px",
                  borderRadius: 18,
                  border: `5px solid ${TOKENS.colors.accentWarm}`,
                  backgroundColor: "rgba(245,158,11,0.14)",
                  boxShadow: `0 0 44px ${TOKENS.colors.accentWarmGlow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 72,
                  fontWeight: 800,
                  letterSpacing: "0.06em",
                  color: TOKENS.colors.accentWarm,
                }}
              >
                LEVEL 1
              </div>
              <div
                style={{
                  fontSize: 26,
                  fontWeight: 600,
                  color: TOKENS.colors.textSecondary,
                  textAlign: "center",
                }}
              >
                Code generated faster than humans can verify
              </div>
            </Reveal>
          ) : null}

          {/* small source note, calm under the sting */}
          <div
            style={{
              position: "absolute",
              left: 0,
              bottom: 6,
              width: "100%",
              textAlign: "center",
              fontFamily: TOKENS.fonts.mono,
              fontSize: 17,
              color: TOKENS.colors.textMuted,
              opacity: 0.8 * telemetryProgress,
            }}
          >
            adoption &amp; amplifier: DORA 2025 · telemetry: Faros AI Engineering Report 2026
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
