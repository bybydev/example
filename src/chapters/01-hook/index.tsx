import React from "react";
import { AlertTriangle, Bot, CheckCircle2, Flame, GitBranch, ShieldCheck, XCircle } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { AnimatedNumber, Pill, SceneBeat } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);

  const morningCue = cueFrame(clip, "morning", 140, chapter.startFrame);
  const trashedCue = cueFrame(clip, "trashed", 240, chapter.startFrame);
  const assemblyCue = cueFrame(clip, "assembly", 460, chapter.startFrame);
  const verifiedCue = cueFrame(clip, "verified", 640, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { keepAtEnd: true });

  const chaosActive = frame >= morningCue;
  const trashedActive = frame >= trashedCue;
  const factoryActive = frame >= assemblyCue;
  const verifiedActive = frame >= verifiedCue;

  const billProgress = progressBetween(frame, morningCue, morningCue + 65);
  const dividerProgress = progressBetween(frame, assemblyCue - 8, assemblyCue + 18);
  const factoryLink1 = progressBetween(frame, assemblyCue, assemblyCue + 24);
  const factoryLink2 = progressBetween(frame, assemblyCue + 18, assemblyCue + 42);
  const factoryLink3 = progressBetween(frame, assemblyCue + 36, assemblyCue + 60);
  const packetLoop = pulse(frame, assemblyCue + 10, 75);
  const chaosPulse = pulse(frame, morningCue, 36);
  const noteOpacity = fadeIn(frame, verifiedCue + 6, 14);

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone={factoryActive ? "cyan" : "rose"}>
      {/* Synced SFX — no whoosh/swish at chapter end (brand sting follows) */}
      <Sfx name="thud-low" from={morningCue} volume={0.34} />
      <Sfx name="glitch-short" from={trashedCue} volume={0.32} />
      <Sfx name="click-subtle" from={assemblyCue} volume={0.3} />
      <Sfx name="success-ding" from={verifiedCue} durationInFrames={36} volume={0.32} />

      <SceneBeat window={window}>
        <div
          style={{
            position: "relative",
            width: "100%",
            height: 860,
            display: "grid",
            gridTemplateColumns: "1fr 4px 1fr",
            gap: 44,
            alignItems: "center",
          }}
        >
          {/* LEFT: Naive Multi-Agent Swarm (Rose / Amber chaos) */}
          <div style={slideUpStyle(frame, fps, beat.start + 4, 18)}>
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                gap: 24,
                opacity: factoryActive ? 0.62 : 1,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <Pill tone="rose" size="md">
                  <Flame size={18} />
                  NAIVE SWARM
                </Pill>
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 700,
                    color: chaosActive ? TOKENS.colors.accentRose : TOKENS.colors.textMuted,
                  }}
                >
                  07:00 AM · UNGUARDED RUN
                </span>
              </div>

              {/* SVG Tangle: 4 agents colliding on one shared MAIN node */}
              <div style={{ position: "relative", height: 390, width: "100%" }}>
                <svg width={810} height={390} viewBox="0 0 810 390" style={{ overflow: "visible" }}>
                  {[60, 150, 240, 330].map((y, idx) => (
                    <g key={y}>
                      <SvgLink
                        x1={238}
                        y1={y}
                        x2={500}
                        y2={195}
                        progress={progressBetween(frame, beat.start + 8 + idx * 6, beat.start + 34 + idx * 6)}
                        tone={chaosActive ? "rose" : "amber"}
                        strokeWidth={chaosActive ? 3.5 : 2.5}
                        dashed={idx % 2 === 1}
                        arrow
                      />
                      {chaosActive ? (
                        <SvgPacket
                          x1={238}
                          y1={y}
                          x2={500}
                          y2={195}
                          progress={(chaosPulse + idx * 0.25) % 1}
                          tone={idx % 2 === 0 ? "rose" : "amber"}
                          radius={7}
                        />
                      ) : null}
                    </g>
                  ))}

                  {/* Pulsing collision ring around MAIN */}
                  {chaosActive ? (
                    <circle
                      cx={640}
                      cy={195}
                      r={108 + chaosPulse * 24}
                      fill="none"
                      stroke={TOKENS.colors.accentRose}
                      strokeWidth={2.5}
                      opacity={1 - chaosPulse}
                    />
                  ) : null}
                </svg>

                {/* 4 Agent badges on left */}
                {[
                  { label: "Agent 01", task: "checkout.ts", y: 26 },
                  { label: "Agent 02", task: "auth.ts", y: 116 },
                  { label: "Agent 03", task: "package.json", y: 206 },
                  { label: "Agent 04", task: "schema.sql", y: 296 },
                ].map((agent, idx) => (
                  <div
                    key={agent.label}
                    style={{
                      position: "absolute",
                      left: 0,
                      top: agent.y,
                      width: 236,
                      padding: "12px 16px",
                      borderRadius: 14,
                      backgroundColor: TOKENS.colors.surface,
                      border: `1.5px solid ${
                        chaosActive ? TONE_STYLES.rose.border : TOKENS.colors.border
                      }`,
                      display: "flex",
                      alignItems: "center",
                      gap: 12,
                    }}
                  >
                    <Bot
                      size={22}
                      color={chaosActive ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm}
                    />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {agent.label}
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 13,
                          color: idx % 2 === 0 ? TOKENS.colors.accentWarm : TOKENS.colors.textMuted,
                        }}
                      >
                        {agent.task}
                      </div>
                    </div>
                  </div>
                ))}

                {/* Target MAIN node getting hammered */}
                <div
                  style={{
                    position: "absolute",
                    left: 510,
                    top: 105,
                    width: 260,
                    padding: "24px 22px",
                    borderRadius: 22,
                    backgroundColor: chaosActive ? "rgba(251, 113, 133, 0.14)" : TOKENS.colors.surface,
                    border: `2.5px solid ${
                      chaosActive ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
                    }`,
                    boxShadow: chaosActive ? `0 0 42px ${TOKENS.colors.accentRoseGlow}` : "none",
                    textAlign: "center",
                  }}
                >
                  <div style={{ display: "flex", justifyContent: "center", marginBottom: 10 }}>
                    {chaosActive ? (
                      <AlertTriangle size={38} color={TOKENS.colors.accentRose} />
                    ) : (
                      <GitBranch size={38} color={TOKENS.colors.textSecondary} />
                    )}
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 28,
                      fontWeight: 800,
                      color: chaosActive ? TOKENS.colors.accentRose : TOKENS.colors.textPrimary,
                    }}
                  >
                    main
                  </div>
                  <div
                    style={{
                      marginTop: 6,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 700,
                      color: trashedActive ? TOKENS.colors.accentRose : TOKENS.colors.textMuted,
                    }}
                  >
                    {trashedActive ? "12 MERGE CONFLICTS" : "SHARED WORKSPACE"}
                  </div>
                </div>
              </div>

              {/* Overnight Token Burn Ticker */}
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  padding: "18px 24px",
                  borderRadius: 18,
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  border: `1.5px solid ${
                    chaosActive ? TONE_STYLES.amber.border : TOKENS.colors.border
                  }`,
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 14,
                      fontWeight: 700,
                      letterSpacing: "0.08em",
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    OVERNIGHT TOKEN BILL
                  </div>
                  <div
                    style={{
                      fontSize: 16,
                      color: TOKENS.colors.textMuted,
                      marginTop: 2,
                    }}
                  >
                    Uncapped retries · 0 merged features
                  </div>
                </div>
                <AnimatedNumber
                  to={47.8}
                  from={0}
                  progress={billProgress}
                  decimals={2}
                  prefix="$"
                  tone={chaosActive ? "rose" : "amber"}
                  size={48}
                />
              </div>

              {/* Red failure chips popping on "trashed" */}
              <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
                {[
                  "12 Broken PRs",
                  "Tests Skipped",
                  "Lockfile Corrupted",
                ].map((label, idx) => {
                  const chipSpring = springAt(frame, fps, stagger(trashedCue, idx, 5));
                  return (
                    <div
                      key={label}
                      style={{
                        opacity: trashedActive ? chipSpring : 0.2,
                        transform: `translateY(${interpolate(chipSpring, [0, 1], [10, 0])}px)`,
                        display: "inline-flex",
                        alignItems: "center",
                        gap: 8,
                        padding: "9px 15px",
                        borderRadius: 12,
                        backgroundColor: TONE_STYLES.rose.bg,
                        border: `1.5px solid ${TONE_STYLES.rose.border}`,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 700,
                        color: TOKENS.colors.accentRose,
                      }}
                    >
                      <XCircle size={17} />
                      {label}
                    </div>
                  );
                })}
              </div>
            </div>
          </div>

          {/* CENTER: Luminous Divider */}
          <div
            style={{
              width: 3,
              height: `${Math.max(18, dividerProgress * 92)}%`,
              borderRadius: 999,
              background: `linear-gradient(180deg, transparent, ${TOKENS.colors.accent}, ${TOKENS.colors.accentEmerald}, transparent)`,
              opacity: 0.35 + dividerProgress * 0.65,
              alignSelf: "center",
            }}
          />

          {/* RIGHT: Engineered Solo AI Software Factory (Cyan → Emerald) */}
          <div style={slideUpStyle(frame, fps, beat.start + 10, 18)}>
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                gap: 24,
                opacity: factoryActive ? 1 : 0.28,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <Pill tone={verifiedActive ? "emerald" : "cyan"} size="md">
                  <ShieldCheck size={18} />
                  SOLO SOFTWARE FACTORY
                </Pill>
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 700,
                    color: verifiedActive ? TOKENS.colors.accentEmerald : TOKENS.colors.accent,
                  }}
                >
                  SPEC → VERIFIED PR
                </span>
              </div>

              {/* Clean 4-Stage Vertical Pipeline directly on open backdrop */}
              <div style={{ position: "relative", height: 550, width: "100%" }}>
                <svg width={810} height={550} viewBox="0 0 810 550" style={{ overflow: "visible" }}>
                  <SvgLink
                    x1={390}
                    y1={108}
                    x2={390}
                    y2={156}
                    progress={factoryLink1}
                    tone="cyan"
                    strokeWidth={3.5}
                    arrow
                  />
                  <SvgLink
                    x1={390}
                    y1={256}
                    x2={390}
                    y2={304}
                    progress={factoryLink2}
                    tone="cyan"
                    strokeWidth={3.5}
                    arrow
                  />
                  <SvgLink
                    x1={390}
                    y1={404}
                    x2={390}
                    y2={452}
                    progress={factoryLink3}
                    tone="emerald"
                    strokeWidth={3.5}
                    arrow
                  />

                  {factoryActive ? (
                    <>
                      <SvgPacket
                        x1={390}
                        y1={108}
                        x2={390}
                        y2={156}
                        progress={packetLoop}
                        tone="cyan"
                        radius={7}
                      />
                      <SvgPacket
                        x1={390}
                        y1={256}
                        x2={390}
                        y2={304}
                        progress={(packetLoop + 0.33) % 1}
                        tone="amber"
                        radius={7}
                      />
                      <SvgPacket
                        x1={390}
                        y1={404}
                        x2={390}
                        y2={452}
                        progress={(packetLoop + 0.66) % 1}
                        tone="emerald"
                        radius={7}
                      />
                    </>
                  ) : null}
                </svg>

                {[
                  {
                    step: "01",
                    title: "Executable Spec + AGENTS.md",
                    meta: "Scoped files · Clear acceptance criteria",
                    tone: "cyan" as const,
                    top: 12,
                    active: factoryActive,
                  },
                  {
                    step: "02",
                    title: "Isolated Worktree + Docker Pod",
                    meta: "Parallel branches · Zero collisions",
                    tone: "cyan" as const,
                    top: 160,
                    active: factoryActive && frame >= assemblyCue + 16,
                  },
                  {
                    step: "03",
                    title: "CI + Holdout Twin + AI Review",
                    meta: "Deterministic gates · Hidden E2E suite",
                    tone: "amber" as const,
                    top: 308,
                    active: factoryActive && frame >= assemblyCue + 32,
                  },
                  {
                    step: "04",
                    title: "Green Pull Request Ready",
                    meta: "main untouched · $1.15 overnight spend",
                    tone: "emerald" as const,
                    top: 456,
                    active: verifiedActive,
                  },
                ].map((stage) => {
                  const st = TONE_STYLES[stage.tone];
                  return (
                    <div
                      key={stage.step}
                      style={{
                        position: "absolute",
                        left: 50,
                        right: 50,
                        top: stage.top,
                        height: 92,
                        borderRadius: 18,
                        padding: "0 24px",
                        backgroundColor: stage.active ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted,
                        border: `2px solid ${stage.active ? st.main : TOKENS.colors.border}`,
                        boxShadow: stage.active ? `0 0 28px ${st.glow}` : "none",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                      }}
                    >
                      <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 20,
                            fontWeight: 800,
                            color: st.main,
                            backgroundColor: st.bg,
                            border: `1px solid ${st.border}`,
                            padding: "6px 12px",
                            borderRadius: 10,
                          }}
                        >
                          {stage.step}
                        </span>
                        <div>
                          <div
                            style={{
                              fontFamily: TOKENS.fonts.display,
                              fontSize: 24,
                              fontWeight: 700,
                              color: TOKENS.colors.textPrimary,
                            }}
                          >
                            {stage.title}
                          </div>
                          <div
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 14,
                              color: TOKENS.colors.textSecondary,
                              marginTop: 2,
                            }}
                          >
                            {stage.meta}
                          </div>
                        </div>
                      </div>
                      {stage.step === "04" && verifiedActive ? (
                        <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} />
                      ) : null}
                    </div>
                  );
                })}
              </div>

              {/* Handwritten Thesis Note */}
              <div
                style={{
                  textAlign: "center",
                  opacity: noteOpacity,
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 40,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                Pipeline &gt; Prompts — Ship while you sleep
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
