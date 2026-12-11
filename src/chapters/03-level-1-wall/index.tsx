import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, CheckCircle2, GitPullRequest, User } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { NodeBox, SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

const MANUAL_STEPS = ["Open ticket", "Gather context", "Prompt edits", "Open PR"];

export const Level1WallChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const clipC = clips[2];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);
  const beatC = clipRange(clipC, chapter.startFrame, beatB.end, chapter.durationInFrames);

  // P4
  const infraCue = cueFrame(clipA, "infrastructure", 304, chapter.startFrame);
  const pluginCue = cueFrame(clipA, "plugin", 448, chapter.startFrame);
  const tribalCue = cueFrame(clipA, "tribal", 679, chapter.startFrame);
  const untouchedCue = cueFrame(clipA, "untouched", 892, chapter.startFrame);
  // P5
  const surgesCue = cueFrame(clipB, "surges", 222, chapter.startFrame);
  const backlogsCue = cueFrame(clipB, "backlogs", 331, chapter.startFrame);
  const rubberCue = cueFrame(clipB, "rubber", 440, chapter.startFrame);
  const amplifiesCue = cueFrame(clipB, "amplifies", 878, chapter.startFrame);
  // P6
  const simultaneouslyCue = cueFrame(clipC, "simultaneously", 206, chapter.startFrame);
  const saturateCue = cueFrame(clipC, "saturate", 404, chapter.startFrame);
  const valleyCue = cueFrame(clipC, "valley", 628, chapter.startFrame);
  const isolatedCue = cueFrame(clipC, "isolated", 894, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const windowB = sceneWindow(frame, beatB.start, beatB.end);
  const windowC = sceneWindow(frame, beatC.start, beatC.end, { keepAtEnd: true });

  const badgeY = interpolate(progressBetween(frame, pluginCue, pluginCue + 36), [0, 1], [0, -70]);
  const perimeterProgress = progressBetween(frame, untouchedCue, untouchedCue + 48);
  const diagramGlideX = glideX(frame, amplifiesCue, amplifiesCue + 44, -300);
  const surgeSize = interpolate(progressBetween(frame, surgesCue, surgesCue + 30), [0, 1], [7, 13]);
  const curveBase = progressBetween(frame, beatC.start + 6, simultaneouslyCue);
  const curvePlunge = progressBetween(frame, simultaneouslyCue + 10, valleyCue + 30);
  const curveRecover = progressBetween(frame, valleyCue + 24, isolatedCue + 70);

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="amber">
      <Sfx name="toggle-on" from={infraCue} volume={0.26} />
      <Sfx name="pop-in" from={pluginCue} volume={0.3} />
      <Sfx name="tick-digital" from={tribalCue} volume={0.32} />
      <Sfx name="tick-digital" from={tribalCue + 44} volume={0.22} />
      <Sfx name="marker-draw" from={untouchedCue} volume={0.26} />
      <Sfx name="riser-short" from={surgesCue} durationInFrames={36} volume={0.16} />
      <Sfx name="thud-low" from={backlogsCue} volume={0.3} />
      <Sfx name="error-buzz" from={rubberCue} volume={0.28} />
      <Sfx name="slide" from={amplifiesCue} volume={0.24} />
      <Sfx name="bubble-pop" from={simultaneouslyCue} volume={0.3} />
      <Sfx name="glitch-short" from={saturateCue} volume={0.28} />
      <Sfx name="power-down" from={valleyCue} durationInFrames={40} volume={0.22} />
      <Sfx name="power-up" from={isolatedCue} durationInFrames={40} volume={0.2} />

      {/* ---------- P4: why teams default to Level 1 (spacious thesis) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="LEVEL 1 · THE DEFAULT SETTING"
              title="Level 1: Assisted Coding"
              tone="amber"
              style={{ marginBottom: 0 }}
            />
          </div>

          {/* Level badge cluster lifts on "plugin" */}
          <div
            style={{
              position: "absolute",
              left: 470,
              top: 210,
              width: 740,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 18,
              transform: `translateY(${badgeY}px)`,
            }}
          >
            <div style={{ display: "flex", gap: 16, alignItems: "center" }}>
              <span
                style={{
                  padding: "14px 30px",
                  borderRadius: 16,
                  border: `3px solid ${TOKENS.colors.accentWarm}`,
                  backgroundColor: "rgba(245,158,11,0.14)",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 40,
                  fontWeight: 800,
                  color: TOKENS.colors.accentWarm,
                }}
              >
                LEVEL 1
              </span>
              <Tag tone="amber" size={22}>
                Enterprise AI seats
              </Tag>
            </div>
            {frame >= infraCue ? (
              <Reveal frame={frame} fps={fps} start={infraCue} distance={14}>
                <Tag tone="emerald" size={22}>
                  <CheckCircle2 size={22} /> 0 infrastructure changes
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 46 }} />
            )}
          </div>

          {/* Local workstation loop on "plugin" */}
          {frame >= pluginCue ? (
            <div
              style={{
                position: "absolute",
                left: 240,
                top: 420,
                width: 1200,
                display: "flex",
                alignItems: "center",
                gap: 26,
              }}
            >
              <Reveal frame={frame} fps={fps} start={pluginCue} style={{ flex: 1 }}>
                <NodeBox tag="STEP 1" title="IDE plugin / CLI agent" subtitle="installed on your machine" tone="cyan" style={{ height: 150 }} />
              </Reveal>
              <span style={{ fontSize: 44, color: TOKENS.colors.accent, fontFamily: TOKENS.fonts.mono }}>→</span>
              <Reveal frame={frame} fps={fps} start={pluginCue + 22} style={{ flex: 1 }}>
                <NodeBox tag="STEP 2" title="Local machine" subtitle="prompts run here, alone" tone="amber" style={{ height: 150 }} />
              </Reveal>
              <span style={{ fontSize: 44, color: TOKENS.colors.accentWarm, fontFamily: TOKENS.fonts.mono }}>→</span>
              <Reveal frame={frame} fps={fps} start={pluginCue + 44} style={{ flex: 1 }}>
                <NodeBox tag="STEP 3" title="Open a PR" subtitle="into the same old pipeline" tone="amber" style={{ height: 150 }} />
              </Reveal>
            </div>
          ) : null}

          {/* Manual handoff chain + untouched perimeter */}
          <div style={{ position: "absolute", left: 110, top: 620, width: 1460, height: 220 }}>
            {frame >= untouchedCue ? (
              <div
                style={{
                  position: "absolute",
                  left: 0,
                  top: 0,
                  width: 1460,
                  height: 220,
                  borderRadius: 20,
                  border: `3px dashed ${TONE_STYLES.amber.border}`,
                  opacity: perimeterProgress,
                }}
              >
                <div style={{ position: "absolute", left: 22, top: -19 }}>
                  <Tag tone="amber" size={18}>
                    LEGACY MANUAL HANDOFFS — UNCHANGED
                  </Tag>
                </div>
              </div>
            ) : null}
            <div style={{ display: "flex", gap: 18, padding: "44px 30px 0 30px" }}>
              {MANUAL_STEPS.map((step, i) =>
                frame >= tribalCue + i * 26 ? (
                  <Reveal
                    key={step}
                    frame={frame}
                    fps={fps}
                    start={tribalCue + i * 26}
                    distance={16}
                    style={{ flex: 1 }}
                  >
                    <div
                      style={{
                        height: 104,
                        borderRadius: 16,
                        backgroundColor: TOKENS.colors.surface,
                        border: `2px solid ${TOKENS.colors.borderStrong}`,
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 8,
                        padding: "0 16px",
                      }}
                    >
                      <User size={26} color={TOKENS.colors.accentWarm} />
                      <span style={{ fontSize: 23, fontWeight: 700, color: TOKENS.colors.textPrimary, textAlign: "center" }}>
                        {step}
                      </span>
                    </div>
                  </Reveal>
                ) : (
                  <div key={step} style={{ flex: 1, height: 104 }} />
                )
              )}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---------- P5: the review wall (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          <div
            style={{
              position: "absolute",
              left: 0,
              top: 0,
              width: 1680,
              height: 880,
              transform: `translateX(${diagramGlideX}px)`,
            }}
          >
            {/* agents */}
            <div style={{ position: "absolute", left: 30, top: 330, width: 380, height: 190 }}>
              <NodeBox tag="SOURCE" title="AI coding agents" subtitle="large diffs in minutes" tone="cyan" glow style={{ height: "100%" }} />
            </div>
            {/* senior reviewer gate */}
            <div
              style={{
                position: "absolute",
                left: 790,
                top: 220,
                width: 110,
                height: 430,
                borderRadius: 18,
                border: `3px solid ${TOKENS.colors.accentWarm}`,
                backgroundColor: "rgba(245,158,11,0.12)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              <span
                style={{
                  writingMode: "vertical-rl",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                  letterSpacing: "0.12em",
                  color: TOKENS.colors.accentWarm,
                }}
              >
                SENIOR REVIEWER
              </span>
            </div>
            <div
              style={{
                position: "absolute",
                left: 720,
                top: 668,
                width: 260,
                textAlign: "center",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                color: TOKENS.colors.accentWarm,
              }}
            >
              fixed bandwidth
            </div>
            {/* merged output */}
            <div style={{ position: "absolute", left: 1080, top: 330, width: 360, height: 190 }}>
              <NodeBox tag="OUTPUT" title="Merged PRs" subtitle="after the gate" tone="emerald" style={{ height: "100%" }} />
            </div>

            {/* packet lanes into the gate */}
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              {[335, 425, 515].map((y, i) => (
                <SvgPacket
                  key={y}
                  x1={416}
                  y1={425}
                  x2={784}
                  y2={y}
                  progress={pulse(frame, beatB.start + 16 + i * 14, 52)}
                  tone={frame >= surgesCue ? "amber" : "cyan"}
                  radius={surgeSize}
                />
              ))}
              <SvgLink x1={416} y1={425} x2={784} y2={425} progress={1} tone="cyan" strokeWidth={3} opacity={0.5} />
              <SvgLink x1={906} y1={425} x2={1074} y2={425} progress={1} tone="emerald" strokeWidth={3.5} arrow />
              {frame >= rubberCue ? (
                <>
                  <SvgPathDraw
                    d="M 220 525 C 420 720, 1180 720, 1260 530"
                    progress={progressBetween(frame, rubberCue, rubberCue + 50)}
                    tone="rose"
                    strokeWidth={4}
                  />
                  <SvgPacket x1={220} y1={525} x2={760} y2={640} progress={pulse(frame, rubberCue + 20, 70)} tone="rose" radius={10} label="+31.3% unreviewed" />
                </>
              ) : null}
            </svg>

            {/* queued PR cards behind the wall */}
            {frame >= backlogsCue
              ? [0, 1, 2, 3].map((i) => (
                  <Reveal
                    key={i}
                    frame={frame}
                    fps={fps}
                    start={backlogsCue + i * 18}
                    distance={12}
                    style={{
                      position: "absolute",
                      left: 470 + i * 22,
                      top: 270 + i * 36,
                      width: 210,
                      height: 92,
                      }}
                  >
                    <div
                      style={{
                        transform: `rotate(${-4 + i * 3}deg)`,
                        height: "100%",
                        borderRadius: 14,
                        backgroundColor: TOKENS.colors.surfaceElevated,
                        border: `2px solid ${TOKENS.colors.accentRose}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 10,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 19,
                        fontWeight: 700,
                        color: TOKENS.colors.accentRose,
                      }}
                    >
                      <GitPullRequest size={22} /> PR queued
                    </div>
                  </Reveal>
                ))
              : null}
            {frame >= backlogsCue + 40 ? (
              <Reveal frame={frame} fps={fps} start={backlogsCue + 40} distance={10} style={{ position: "absolute", left: 470, top: 140, width: 430 }}>
                <Tag tone="rose" size={21}>
                  +441% time in review
                </Tag>
              </Reveal>
            ) : null}
            {frame >= surgesCue ? (
              <Reveal frame={frame} fps={fps} start={surgesCue} distance={10} style={{ position: "absolute", left: 470, top: 202, width: 300 }}>
                <Tag tone="amber" size={20}>
                  +51% diff size
                </Tag>
              </Reveal>
            ) : null}
          </div>

          {/* DORA amplifier callout on "amplifies" */}
          {frame >= amplifiesCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={amplifiesCue}
              distance={24}
              style={{ position: "absolute", left: 1130, top: 190, width: 520, height: 420 }}
            >
              <div
                style={{
                  height: "100%",
                  borderRadius: 24,
                  border: `2.5px solid ${TOKENS.colors.accentRose}`,
                  backgroundColor: TOKENS.colors.surface,
                  boxShadow: `0 0 40px ${TOKENS.colors.accentRoseGlow}`,
                  padding: "32px 34px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                }}
              >
                <Tag tone="rose" size={19}>
                  DORA 2025 · n = 5,000
                </Tag>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 40, fontWeight: 700, lineHeight: 1.25, color: TOKENS.colors.textPrimary }}>
                  AI speed × <span style={{ color: TOKENS.colors.accentRose }}>fragile pipeline</span>
                </div>
                <div style={{ fontSize: 26, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                  = delivery instability, not shipping velocity
                </div>
                <div style={{ marginTop: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textMuted }}>
                  AI amplifies the system it lands in
                </div>
              </div>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P6: the adoption valley (J-curve) ---------- */}
      <SceneBeat window={windowC}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 120, top: 110, width: 1440, height: 620 }}>
            <svg width={1440} height={620} viewBox="0 0 1440 620" style={{ overflow: "visible" }}>
              {/* axes + baseline scaffold */}
              <SvgLink x1={70} y1={540} x2={1400} y2={540} progress={1} tone="neutral" strokeWidth={3} />
              <SvgLink x1={70} y1={540} x2={70} y2={40} progress={1} tone="neutral" strokeWidth={3} />
              <SvgLink x1={70} y1={330} x2={1400} y2={330} progress={1} tone="neutral" strokeWidth={2.5} dashed opacity={0.6} />
              <SvgPathDraw d="M 70 330 L 520 330" progress={curveBase} tone="neutral" strokeWidth={5} />
              <SvgPathDraw d="M 520 330 C 640 360, 700 470, 820 480" progress={curvePlunge} tone="rose" strokeWidth={6} />
              <SvgPathDraw d="M 820 480 C 1020 490, 1180 300, 1360 110" progress={curveRecover} tone="emerald" strokeWidth={6} />
              <text x={70} y={590} fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={21}>
                TIME →
              </text>
              <text x={86} y={70} fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={21}>
                TEAM DELIVERY THROUGHPUT
              </text>
              <text x={1352} y={316} fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={18}>
                baseline
              </text>
            </svg>

            {/* spawned local agents */}
            {frame >= simultaneouslyCue
              ? [0, 1, 2, 3].map((i) => (
                  <Reveal
                    key={i}
                    frame={frame}
                    fps={fps}
                    start={simultaneouslyCue + i * 16}
                    distance={14}
                    style={{ position: "absolute", left: 150 + i * 110, top: 240 + (i % 2) * 44, width: 92, height: 52 }}
                  >
                    <div
                      style={{
                        transform: `rotate(${-4 + i * 3}deg)`,
                        height: "100%",
                        borderRadius: 12,
                        border: `2px solid ${TOKENS.colors.accentWarm}`,
                        backgroundColor: "rgba(245,158,11,0.14)",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 6,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 17,
                        fontWeight: 700,
                        color: TOKENS.colors.accentWarm,
                      }}
                    >
                      <Bot size={20} /> A{i + 1}
                    </div>
                  </Reveal>
                ))
              : null}

            {frame >= saturateCue ? (
              <>
                <Reveal frame={frame} fps={fps} start={saturateCue} style={{ position: "absolute", left: 430, top: 360 }}>
                  <Tag tone="rose" size={20}>
                    CI saturated · flaky builds
                  </Tag>
                </Reveal>
                <Reveal frame={frame} fps={fps} start={saturateCue + 24} style={{ position: "absolute", left: 430, top: 424 }}>
                  <Tag tone="rose" size={20}>
                    PR overload
                  </Tag>
                </Reveal>
              </>
            ) : null}

            {frame >= valleyCue ? (
              <Reveal frame={frame} fps={fps} start={valleyCue} style={{ position: "absolute", left: 620, top: 520 }}>
                <div style={{ display: "flex", flexDirection: "column", gap: 10, alignItems: "flex-start" }}>
                  <Tag tone="rose" size={22}>
                    THE ADOPTION J-CURVE
                  </Tag>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textMuted }}>
                    - - teams retreat here - -
                  </span>
                </div>
              </Reveal>
            ) : null}

            {frame >= isolatedCue ? (
              <Reveal frame={frame} fps={fps} start={isolatedCue} style={{ position: "absolute", left: 900, top: 60 }}>
                <Tag tone="emerald" size={21}>
                  Sandbox + automated validation
                </Tag>
              </Reveal>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
