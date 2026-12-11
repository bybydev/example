import React from "react";
import {
  ArrowUpRight,
  Clock3,
  Cpu,
  Repeat,
  Server,
  ShieldAlert,
  ShieldCheck,
  TriangleAlert,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import { AnimatedNumber, Pill, SceneBeat, StatCallout } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const BAR_H = 290;

const ParadoxBar: React.FC<{
  label: string;
  pct: number;
  tone: "amber" | "rose" | "emerald";
  sub: string;
  progress: number;
  glow?: boolean;
}> = ({ label, pct, tone, sub, progress, glow = false }) => {
  const t = TONE_STYLES[tone];
  const h = (pct / 75) * BAR_H * progress;
  const shownPct = pct * progress;

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "flex-end",
        height: "100%",
        width: 240,
      }}
    >
      <span
        style={{
          fontFamily: TOKENS.fonts.mono,
          fontSize: 34,
          fontWeight: 800,
          color: t.main,
          marginBottom: 8,
          opacity: progress > 0.05 ? 1 : 0,
        }}
      >
        {shownPct.toFixed(1)}%
      </span>
      <div
        style={{
          width: 148,
          height: Math.max(4, h),
          borderRadius: "14px 14px 0 0",
          background:
            tone === "emerald"
              ? "linear-gradient(180deg, rgba(52,211,153,0.55) 0%, rgba(52,211,153,0.16) 100%)"
              : tone === "rose"
                ? "linear-gradient(180deg, rgba(251,113,133,0.5) 0%, rgba(251,113,133,0.16) 100%)"
                : "linear-gradient(180deg, rgba(245,158,11,0.45) 0%, rgba(245,158,11,0.14) 100%)",
          border: `2.5px solid ${t.main}`,
          borderBottom: "none",
          boxShadow: glow ? `0 0 38px ${t.glow}` : "none",
        }}
      />
      <div
        style={{
          fontFamily: TOKENS.fonts.display,
          fontSize: 21,
          fontWeight: 700,
          color: TOKENS.colors.textPrimary,
          marginTop: 14,
          textAlign: "center",
          lineHeight: 1.2,
        }}
      >
        {label}
      </div>
      <div
        style={{
          fontFamily: TOKENS.fonts.mono,
          fontSize: 15,
          color: TOKENS.colors.textSecondary,
          marginTop: 4,
          textAlign: "center",
        }}
      >
        {sub}
      </div>
    </div>
  );
};

export const AnatomyChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c7, c8, c9] = clips;
  const b7 = clipRange(c7, chapter.startFrame, 0, chapter.durationInFrames);
  const b8 = clipRange(c8, chapter.startFrame, b7.end, chapter.durationInFrames);
  const b9 = clipRange(c9, chapter.startFrame, b8.end, chapter.durationInFrames);
  const d7 = c7?.durationInFrames ?? 300;
  const d8 = c8?.durationInFrames ?? 300;
  const d9 = c9?.durationInFrames ?? 300;

  // P7 cues
  const baselineCue = cueFrame(c7, "baseline", Math.round(d7 * 0.2), chapter.startFrame);
  const startupCue = cueFrame(c7, "startup", Math.round(d7 * 0.33), chapter.startFrame);
  const directoriesCue = cueFrame(c7, "directories", Math.round(d7 * 0.37), chapter.startFrame);
  const wastedCue = cueFrame(c7, "wasted", Math.round(d7 * 0.44), chapter.startFrame);
  const checklistCue = cueFrame(c7, "checklist", Math.round(d7 * 0.56), chapter.startFrame);
  const refineCue = cueFrame(c7, "refine", Math.round(d7 * 0.7), chapter.startFrame);
  const wrappersCue = cueFrame(c7, "wrappers", Math.round(d7 * 0.83), chapter.startFrame);

  // P8 cues — progressive bars (no premature 66.5% spoiler!)
  const detectorCue = cueFrame(c8, "detector", Math.round(d8 * 0.17), chapter.startFrame);
  const interruptsCue = cueFrame(c8, "interrupts", Math.round(d8 * 0.25), chapter.startFrame);
  const worseCue = cueFrame(c8, "worse", Math.round(d8 * 0.51), chapter.startFrame);
  const timeoutsCue = cueFrame(c8, "timeouts", Math.round(d8 * 0.61), chapter.startFrame);
  const disciplinedCue = cueFrame(c8, "disciplined", Math.round(d8 * 0.66), chapter.startFrame);
  const liftedCue = cueFrame(c8, "lifted", Math.round(d8 * 0.73), chapter.startFrame);
  const freedomCue = cueFrame(c8, "freedom", Math.round(d8 * 0.87), chapter.startFrame);
  const guardrailsCue = cueFrame(c8, "guardrails", Math.round(d8 * 0.94), chapter.startFrame);

  // P9 cues — accurate 5.8% strict card vs 0.5% headroom card, no spoiler
  const identicalCue = cueFrame(c9, "identical", Math.round(d9 * 0.27), chapter.startFrame);
  const strictCue = cueFrame(c9, "strict", Math.round(d9 * 0.37), chapter.startFrame);
  const swungCue = cueFrame(c9, "swung", Math.round(d9 * 0.46), chapter.startFrame);
  const fellCue = cueFrame(c9, "fell", Math.round(d9 * 0.58), chapter.startFrame);
  const killCue = cueFrame(c9, "kill", Math.round(d9 * 0.7), chapter.startFrame);
  const floorsCue = cueFrame(c9, "floors", Math.round(d9 * 0.84), chapter.startFrame);

  const w7 = sceneWindow(frame, b7.start, b7.end);
  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end, { keepAtEnd: true });

  // P7 progressive score lift: 52.8% (baseline) -> 59.5% (startup context) -> 66.5% (pre-completion checklist)
  const lift1 = progressBetween(frame, directoriesCue, directoriesCue + 40);
  const lift2 = progressBetween(frame, checklistCue + 10, refineCue + 24);
  const currentScore = 52.8 + lift1 * 6.7 + lift2 * 7.0;
  const entryLinkP = progressBetween(frame, startupCue + 6, startupCue + 26);
  const exitLinkP = progressBetween(frame, checklistCue + 6, checklistCue + 26);
  const returnDropP = progressBetween(frame, checklistCue + 18, checklistCue + 32);
  const returnBackP = progressBetween(frame, checklistCue + 28, checklistCue + 48);
  const returnUpP = progressBetween(frame, checklistCue + 44, checklistCue + 58);
  const refinePacketP = progressBetween(frame, refineCue, refineCue + 48);

  // P8 motion
  const worseSpring = springAt(frame, fps, worseCue, { damping: 20, stiffness: 105 });
  const loopCardLeft = interpolate(worseSpring, [0, 1], [540, 36]);
  const loopCardScale = interpolate(worseSpring, [0, 1], [1, 0.9]);
  const baseBarP = progressBetween(frame, worseCue, worseCue + 38);
  const highBarP = progressBetween(frame, disciplinedCue, liftedCue + 36);
  const loopAngle =
    frame < interruptsCue
      ? (frame - b8.start) * 4.5
      : (interruptsCue - b8.start) * 4.5;

  // P9 motion
  const compareSpring = springAt(frame, fps, strictCue, { damping: 20, stiffness: 105 });
  const errorDropP = progressBetween(frame, fellCue, fellCue + 42);
  const killProgress = progressBetween(frame, strictCue + 10, killCue);
  const taskBarPct = interpolate(killProgress, [0, 1], [14, 52]);

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="amber">
      {/* P7 SFX */}
      <Sfx name="pop-in" from={baselineCue} volume={0.28} />
      <Sfx name="slide" from={startupCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={checklistCue} volume={0.28} />
      <Sfx name="chime-positive" from={wrappersCue} durationInFrames={36} volume={0.26} />

      {/* P8 SFX */}
      <Sfx name="toggle-off" from={interruptsCue} volume={0.28} />
      <Sfx name="slide" from={worseCue} volume={0.24} />
      <Sfx name="error-buzz" from={timeoutsCue} volume={0.28} />
      <Sfx name="scale-up" from={liftedCue} durationInFrames={36} volume={0.26} />
      <Sfx name="success-ding" from={freedomCue} durationInFrames={32} volume={0.28} />

      {/* P9 SFX */}
      <Sfx name="magnetic-snap" from={identicalCue} volume={0.28} />
      <Sfx name="scale-up" from={swungCue} durationInFrames={42} volume={0.26} />
      <Sfx name="glitch-short" from={killCue} volume={0.28} />
      <Sfx name="pop-in" from={floorsCue} volume={0.28} />

      {/* P7 — Flush 3-Stage Middleware Pipeline + Animated Score Meter */}
      <SceneBeat window={w7}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          {/* Centered header chip */}
          <div
            style={{
              position: "absolute",
              top: 14,
              left: 0,
              right: 0,
              display: "flex",
              justifyContent: "center",
            }}
          >
            <div
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 14,
                padding: "6px 20px 6px 8px",
                borderRadius: 999,
                backgroundColor: "rgba(28, 40, 66, 0.85)",
                border: `1.5px solid ${TONE_STYLES.amber.border}`,
              }}
            >
              <BrandChip name="langchain" label="deepagents-cli" size={20} tone="amber" />
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  fontWeight: 800,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.textSecondary,
                }}
              >
                TERMINAL-BENCH 2.0 · 89 TASKS
              </span>
            </div>
          </div>

          {/* Flush SVG Connectors (explicit shared coordinates: Cards at y=132..442, mid y=287) */}
          <svg
            width={1760}
            height={972}
            viewBox="0 0 1760 972"
            style={{ position: "absolute", inset: 0, pointerEvents: "none", overflow: "visible" }}
          >
            {/* Middleware #1 (right edge 530) -> Baseline Agent (left edge 630) */}
            {frame >= startupCue ? (
              <SvgLink
                x1={530}
                y1={287}
                x2={628}
                y2={287}
                progress={entryLinkP}
                tone="cyan"
                strokeWidth={3.5}
                arrow
              />
            ) : null}

            {/* Baseline Agent (right edge 1130) -> Middleware #2 (left edge 1230) */}
            {frame >= checklistCue ? (
              <>
                <SvgLink
                  x1={1130}
                  y1={287}
                  x2={1228}
                  y2={287}
                  progress={exitLinkP}
                  tone="emerald"
                  strokeWidth={3.5}
                  arrow
                />
                {/* Clean 3-segment lower return loop: Exit Gate bottom (1475,442) -> (1475,520) -> (880,520) -> Agent bottom (880,442) */}
                <SvgLink
                  x1={1475}
                  y1={442}
                  x2={1475}
                  y2={520}
                  progress={returnDropP}
                  tone="emerald"
                  strokeWidth={3.5}
                />
                <SvgLink
                  x1={1475}
                  y1={520}
                  x2={880}
                  y2={520}
                  progress={returnBackP}
                  tone="emerald"
                  strokeWidth={3.5}
                />
                <SvgLink
                  x1={880}
                  y1={520}
                  x2={880}
                  y2={444}
                  progress={returnUpP}
                  tone="emerald"
                  strokeWidth={3.5}
                  arrow
                />
                <SvgPacket
                  x1={1475}
                  y1={520}
                  x2={880}
                  y2={520}
                  progress={refinePacketP}
                  tone="emerald"
                  radius={10}
                  label="REFINE PATCH"
                />
              </>
            ) : null}
          </svg>

          {/* Card 1: Middleware #1 · Entry (left: 40, width: 490, height: 310) */}
          {frame >= startupCue ? (
            <div style={{ position: "absolute", left: 40, top: 132, width: 490 }}>
              <div style={slideUpStyle(frame, fps, startupCue, 24)}>
                <NodeBox
                  tag="MIDDLEWARE #1 · ENTRY HOOK"
                  title="LocalContextMiddleware"
                  subtitle="Injects cwd, directory tree & installed runtimes on startup"
                  tone="cyan"
                  glow
                  style={{ height: 310, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
                >
                  {frame >= wastedCue ? (
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, wastedCue, 14),
                        display: "flex",
                        gap: 10,
                        flexWrap: "wrap",
                        marginTop: 14,
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 700,
                          color: TONE_STYLES.rose.main,
                          backgroundColor: TONE_STYLES.rose.bg,
                          border: `1px solid ${TONE_STYLES.rose.border}`,
                          borderRadius: 999,
                          padding: "5px 14px",
                          textDecoration: "line-through",
                        }}
                      >
                        Path Hallucinations
                      </span>
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 700,
                          color: TONE_STYLES.rose.main,
                          backgroundColor: TONE_STYLES.rose.bg,
                          border: `1px solid ${TONE_STYLES.rose.border}`,
                          borderRadius: 999,
                          padding: "5px 14px",
                          textDecoration: "line-through",
                        }}
                      >
                        Wasted Turns
                      </span>
                    </div>
                  ) : null}
                </NodeBox>
              </div>
            </div>
          ) : null}

          {/* Card 2: Center Baseline Agent (left: 630, width: 500, height: 310) — centered from frame 0 */}
          <div style={{ position: "absolute", left: 630, top: 132, width: 500 }}>
            <NodeBox
              tag="FROZEN MODEL AGENT"
              title="deepagents-cli"
              subtitle="Default prompts · Standard coding tools · Unchanged weights"
              tone={frame >= checklistCue ? "emerald" : "amber"}
              glow={frame >= baselineCue}
              style={{ height: 310, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
            >
              {frame >= baselineCue ? (
                <div
                  style={{
                    ...slideUpStyle(frame, fps, baselineCue, 16),
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    marginTop: 16,
                    padding: "14px 20px",
                    borderRadius: 16,
                    backgroundColor: "rgba(15, 23, 42, 0.65)",
                    border: `1.5px solid ${frame >= checklistCue ? TONE_STYLES.emerald.border : TONE_STYLES.amber.border}`,
                  }}
                >
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 17,
                      fontWeight: 700,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    {frame >= checklistCue ? "HARNESS SCORE" : "BASELINE SCORE"}
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 34,
                      fontWeight: 800,
                      color: frame >= checklistCue ? TONE_STYLES.emerald.main : TONE_STYLES.amber.main,
                    }}
                  >
                    {currentScore.toFixed(1)}%
                  </span>
                </div>
              ) : null}
            </NodeBox>
          </div>

          {/* Card 3: Middleware #2 · Exit Gate (left: 1230, width: 490, height: 310) */}
          {frame >= checklistCue ? (
            <div style={{ position: "absolute", left: 1230, top: 132, width: 490 }}>
              <div style={slideUpStyle(frame, fps, checklistCue, 24)}>
                <NodeBox
                  tag="MIDDLEWARE #2 · EXIT GATE"
                  title="PreCompletionChecklist"
                  subtitle="Forces pause & programmatic edge-case verification before exit"
                  tone="emerald"
                  glow
                  style={{ height: 310, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 10,
                      marginTop: 14,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      fontWeight: 700,
                      color: TONE_STYLES.emerald.main,
                    }}
                  >
                    <ShieldCheck size={20} color={TONE_STYLES.emerald.main} />
                    Blocks premature first-guess exits
                  </div>
                </NodeBox>
              </div>
            </div>
          ) : null}

          {/* Dedicated Spacious Terminal-Bench Score Lift Bar (y = 574..718, zero overflow!) */}
          {frame >= baselineCue ? (
            <div style={{ position: "absolute", top: 574, left: 220, width: 1320 }}>
              <div
                style={{
                  ...slideUpStyle(frame, fps, baselineCue, 20),
                  borderRadius: 24,
                  backgroundColor: TOKENS.colors.surface,
                  border: `1.5px solid ${frame >= checklistCue ? TONE_STYLES.emerald.border : TONE_STYLES.amber.border}`,
                  padding: "22px 30px",
                  boxShadow: "0 16px 36px rgba(0,0,0,0.34)",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "baseline",
                    marginBottom: 14,
                  }}
                >
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      letterSpacing: "0.07em",
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    TERMINAL-BENCH 2.0 ACCURACY PROGRESSION
                  </span>
                  <div style={{ display: "flex", alignItems: "baseline", gap: 14 }}>
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 32,
                        fontWeight: 800,
                        color:
                          frame >= checklistCue
                            ? TONE_STYLES.emerald.main
                            : frame >= directoriesCue
                              ? TOKENS.colors.accent
                              : TONE_STYLES.amber.main,
                      }}
                    >
                      {currentScore.toFixed(1)}%
                    </span>
                    {currentScore > 53.5 ? (
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 18,
                          fontWeight: 800,
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        (+{(currentScore - 52.8).toFixed(1)} pts)
                      </span>
                    ) : null}
                  </div>
                </div>
                <div
                  style={{
                    height: 30,
                    borderRadius: 999,
                    backgroundColor: "rgba(255,255,255,0.06)",
                    border: `1px solid ${TOKENS.colors.border}`,
                    overflow: "hidden",
                    position: "relative",
                  }}
                >
                  {/* Baseline 52.8% marker */}
                  <div
                    style={{
                      position: "absolute",
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: "52.8%",
                      backgroundColor: "rgba(245,158,11,0.36)",
                      borderRight: `2px solid ${TONE_STYLES.amber.main}`,
                    }}
                  />
                  {/* Middleware lift segment */}
                  {currentScore > 52.8 ? (
                    <div
                      style={{
                        position: "absolute",
                        left: "52.8%",
                        top: 0,
                        bottom: 0,
                        width: `${currentScore - 52.8}%`,
                        background:
                          "linear-gradient(90deg, rgba(56,189,248,0.6) 0%, rgba(52,211,153,0.75) 100%)",
                        borderRight: `2.5px solid ${TONE_STYLES.emerald.main}`,
                        boxShadow: `0 0 22px ${TONE_STYLES.emerald.glow}`,
                      }}
                    />
                  ) : null}
                </div>
              </div>
            </div>
          ) : null}

          {/* Closing zero fine-tuning badge */}
          {frame >= wrappersCue ? (
            <div
              style={{
                position: "absolute",
                top: 762,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, wrappersCue, 18),
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "14px 34px",
                  boxShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                  color: TONE_STYLES.emerald.main,
                }}
              >
                0 Model Fine-Tuning · Pure Harness Middleware
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P8 — Centered Loop Detection -> Smooth Glide Left + Progressive Constraint Paradox Chart */}
      <SceneBeat window={w8}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          {/* Middleware #3 Loop Detection Card — starts centered, smoothly glides left on "worse" */}
          <div
            style={{
              position: "absolute",
              left: loopCardLeft,
              top: 164,
              width: 680,
              transform: `scale(${loopCardScale})`,
              transformOrigin: "top left",
            }}
          >
            <div
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 17,
                fontWeight: 800,
                letterSpacing: "0.08em",
                color: TOKENS.colors.accent,
                marginBottom: 14,
              }}
            >
              MIDDLEWARE #3 · LOOP DETECTION
            </div>
            <div
              style={{
                position: "relative",
                height: 460,
                borderRadius: 28,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= interruptsCue ? TOKENS.colors.accent : TONE_STYLES.rose.border}`,
                boxShadow:
                  frame >= interruptsCue
                    ? `0 0 38px ${TOKENS.colors.accentGlow}`
                    : `0 0 30px ${TONE_STYLES.rose.glow}`,
                padding: "28px 32px",
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  width: "100%",
                }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 24,
                    fontWeight: 800,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  solver.py
                </span>
                <Pill tone={frame >= interruptsCue ? "cyan" : "rose"} size="sm">
                  {frame >= interruptsCue ? "INTERRUPTED" : "3× SAME FILE"}
                </Pill>
              </div>

              {/* Animated spinning edit loop SVG with escape vector on "interrupts" */}
              <svg width={560} height={240} viewBox="0 0 560 240" style={{ overflow: "visible" }}>
                {/* Dashed red cycle track */}
                <circle
                  cx={220}
                  cy={120}
                  r={78}
                  fill="none"
                  stroke={frame >= interruptsCue ? "rgba(251, 113, 133, 0.3)" : TONE_STYLES.rose.main}
                  strokeWidth={4}
                  strokeDasharray="16 10"
                />
                {/* 3 orbiting edit markers */}
                <g transform={`rotate(${loopAngle} 220 120)`}>
                  {[0, 120, 240].map((deg, idx) => {
                    const rad = (deg * Math.PI) / 180;
                    const x = 220 + Math.cos(rad) * 78;
                    const y = 120 + Math.sin(rad) * 78;
                    return (
                      <g key={deg}>
                        <circle
                          cx={x}
                          cy={y}
                          r={14}
                          fill={TOKENS.colors.surfaceElevated}
                          stroke={TONE_STYLES.rose.main}
                          strokeWidth={2.5}
                        />
                        <text
                          x={x}
                          y={y + 5}
                          textAnchor="middle"
                          fill={TONE_STYLES.rose.main}
                          fontFamily={TOKENS.fonts.mono}
                          fontSize={13}
                          fontWeight={800}
                        >
                          #{idx + 1}
                        </text>
                      </g>
                    );
                  })}
                </g>
                <text
                  x={220}
                  y={116}
                  textAnchor="middle"
                  fill={TOKENS.colors.textPrimary}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize={16}
                  fontWeight={800}
                >
                  EDIT LOOP
                </text>
                <text
                  x={220}
                  y={137}
                  textAnchor="middle"
                  fill={TOKENS.colors.textSecondary}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize={13}
                >
                  burning tokens
                </text>

                {/* Cyan Interrupt Gate + Emerald Escape Vector */}
                {frame >= interruptsCue ? (
                  <>
                    <line
                      x1={298}
                      y1={46}
                      x2={298}
                      y2={194}
                      stroke={TOKENS.colors.accent}
                      strokeWidth={4}
                      strokeLinecap="round"
                    />
                    <SvgLink
                      x1={304}
                      y1={120}
                      x2={495}
                      y2={74}
                      progress={progressBetween(frame, interruptsCue, interruptsCue + 28)}
                      tone="emerald"
                      strokeWidth={4}
                      arrow
                    />
                    <text
                      x={418}
                      y={52}
                      textAnchor="middle"
                      fill={TONE_STYLES.emerald.main}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize={16}
                      fontWeight={800}
                    >
                      FRESH PLAN
                    </text>
                  </>
                ) : null}
              </svg>

              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 10,
                  fontSize: 19,
                  color:
                    frame >= interruptsCue
                      ? TONE_STYLES.emerald.main
                      : TOKENS.colors.textSecondary,
                  fontWeight: frame >= interruptsCue ? 700 : 500,
                }}
              >
                {frame >= interruptsCue ? (
                  <>
                    <ArrowUpRight size={22} color={TONE_STYLES.emerald.main} />
                    <span>Loop broken → agent reconsiders strategy</span>
                  </>
                ) : (
                  <>
                    <Repeat size={20} color={TONE_STYLES.rose.main} />
                    <span>Repeated edits to the same file waste budget</span>
                  </>
                )}
              </div>

              {/* Floating Interrupt banner — appears on "detector" / "interrupts" */}
              {frame >= detectorCue ? (
                <div style={{ position: "absolute", top: -24, right: 24 }}>
                  <div style={slideUpStyle(frame, fps, detectorCue, 14)}>
                    <div
                      style={{
                        backgroundColor: TOKENS.colors.accent,
                        color: TOKENS.colors.background,
                        borderRadius: 999,
                        padding: "9px 22px",
                        boxShadow: `0 0 26px ${TOKENS.colors.accentGlow}`,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 17,
                        fontWeight: 800,
                        whiteSpace: "nowrap",
                      }}
                    >
                      Interrupt → Rethink Plan
                    </div>
                  </div>
                </div>
              ) : null}
            </div>
          </div>

          {/* Right Panel: Progressive Constraint Paradox Chart (no 66.5% spoiler!) */}
          {frame >= worseCue ? (
            <div style={{ position: "absolute", left: 700, top: 104, width: 1020 }}>
              <div
                style={{
                  ...slideUpStyle(frame, fps, worseCue, 26),
                  borderRadius: 28,
                  backgroundColor: "rgba(28, 40, 66, 0.76)",
                  border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                  padding: "30px 36px 32px",
                  boxShadow: "0 20px 44px rgba(0,0,0,0.36)",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    marginBottom: 18,
                  }}
                >
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 800,
                        letterSpacing: "0.08em",
                        color: TONE_STYLES.amber.main,
                      }}
                    >
                      THE CONSTRAINT PARADOX · GPT-5.2-CODEX FIXED
                    </div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 32,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                        marginTop: 4,
                      }}
                    >
                      More Reasoning Freedom ≠ Higher Accuracy
                    </div>
                  </div>
                  {frame >= liftedCue ? (
                    <div style={slideUpStyle(frame, fps, liftedCue, 14)}>
                      <Pill tone="emerald" size="md">
                        +12.6 pts vs xhigh
                      </Pill>
                    </div>
                  ) : null}
                </div>

                {/* 3-Bar Chart Container */}
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-around",
                    alignItems: "flex-end",
                    height: BAR_H + 148,
                    borderBottom: `2px solid ${TOKENS.colors.borderStrong}`,
                    paddingBottom: 18,
                    position: "relative",
                  }}
                >
                  <ParadoxBar
                    label="Baseline"
                    pct={52.8}
                    tone="amber"
                    sub="default wrapper"
                    progress={baseBarP}
                  />

                  <div
                    style={{
                      position: "relative",
                      display: "flex",
                      flexDirection: "column",
                      justifyContent: "flex-end",
                      height: "100%",
                    }}
                  >
                    <ParadoxBar
                      label="Max Reasoning"
                      pct={53.9}
                      tone="rose"
                      sub="xhigh · long chains"
                      progress={baseBarP}
                    />
                    {/* Timeout badge — nested wrapper avoids transform overwrite */}
                    {frame >= timeoutsCue ? (
                      <div
                        style={{
                          position: "absolute",
                          top: 10,
                          left: "50%",
                          transform: "translateX(-50%)",
                        }}
                      >
                        <div style={slideUpStyle(frame, fps, timeoutsCue, 14)}>
                          <div
                            style={{
                              display: "inline-flex",
                              alignItems: "center",
                              gap: 8,
                              backgroundColor: "rgba(19, 27, 46, 0.95)",
                              border: `2px solid ${TONE_STYLES.rose.main}`,
                              borderRadius: 999,
                              padding: "8px 18px",
                              boxShadow: `0 0 26px ${TONE_STYLES.rose.glow}`,
                              whiteSpace: "nowrap",
                            }}
                          >
                            <Clock3 size={18} color={TONE_STYLES.rose.main} />
                            <span
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 16,
                                fontWeight: 800,
                                color: TONE_STYLES.rose.main,
                              }}
                            >
                              TASK TIMEOUTS
                            </span>
                          </div>
                        </div>
                      </div>
                    ) : null}
                  </div>

                  {/* Bar 3 mounts ONLY on "disciplined" — zero premature spoiler! */}
                  <div style={{ width: 240, height: "100%" }}>
                    {frame >= disciplinedCue ? (
                      <ParadoxBar
                        label="Tight Harness"
                        pct={66.5}
                        tone="emerald"
                        sub="high + guardrails"
                        progress={highBarP}
                        glow={frame >= liftedCue}
                      />
                    ) : null}
                  </div>
                </div>

                {/* Takeaway pill entering on "freedom" (4.5s settle time) */}
                {frame >= freedomCue ? (
                  <div
                    style={{
                      marginTop: 26,
                      display: "flex",
                      justifyContent: "center",
                    }}
                  >
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, freedomCue, 18),
                        backgroundColor: TONE_STYLES.emerald.bg,
                        border: `2px solid ${TONE_STYLES.emerald.main}`,
                        borderRadius: 999,
                        padding: "13px 32px",
                        boxShadow:
                          frame >= guardrailsCue
                            ? `0 0 38px ${TONE_STYLES.emerald.glow}`
                            : `0 0 20px ${TONE_STYLES.emerald.glow}`,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 21,
                        fontWeight: 800,
                        color: TONE_STYLES.emerald.main,
                      }}
                    >
                      Less Freedom · Well-Placed Guardrails → Higher Reliability
                    </div>
                  </div>
                ) : null}
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P9 — Anthropic Container Resource Noise Study (5.8% Strict vs 0.5% Headroom, Zero Spoilers) */}
      <SceneBeat window={w9}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          {/* Top header bar with Anthropic logo + 3 frozen control chips */}
          <div
            style={{
              position: "absolute",
              top: 14,
              left: 40,
              right: 40,
              display: "flex",
              justifyContent: "space-between",
              alignItems: "center",
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <BrandChip name="anthropic" label="Anthropic Infra Noise Study" size={20} tone="cyan" />
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  fontWeight: 700,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                TERMINAL-BENCH 2.0
              </span>
            </div>

            {frame >= identicalCue ? (
              <div style={{ display: "flex", gap: 12 }}>
                {["Same Model", "Same Harness", "Same Tasks"].map((label, i) => (
                  <div key={label} style={slideUpStyle(frame, fps, stagger(identicalCue, i, 8), 14)}>
                    <Pill tone="cyan" size="sm">
                      ✓ {label}
                    </Pill>
                  </div>
                ))}
              </div>
            ) : null}
          </div>

          {/* Phase 1 (before "strict"): Centered Container Blueprint Card */}
          {compareSpring < 0.99 ? (
            <div
              style={{
                position: "absolute",
                top: 230,
                left: 380,
                width: 1000,
                opacity: 1 - compareSpring,
                transform: `scale(${interpolate(compareSpring, [0, 1], [1, 0.92])})`,
                pointerEvents: "none",
              }}
            >
              <div
                style={{
                  borderRadius: 30,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  boxShadow: `0 0 42px ${TOKENS.colors.accentGlow}`,
                  padding: "46px 52px",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  textAlign: "center",
                  gap: 18,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <Server size={36} color={TOKENS.colors.accent} />
                  <Cpu size={32} color={TONE_STYLES.amber.main} />
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 48,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  The Execution Container Is Part of Your Harness
                </div>
                <div style={{ fontSize: 23, color: TOKENS.colors.textSecondary }}>
                  Controlled variable: <strong style={{ color: TOKENS.colors.accent }}>Container RAM &amp; CPU Limits Only</strong>
                </div>
              </div>
            </div>
          ) : null}

          {/* Phase 2 ("strict" onward): 2-Column Controlled Container Comparison */}
          {compareSpring > 0.01 ? (
            <div
              style={{
                position: "absolute",
                top: 108,
                left: 40,
                right: 40,
                opacity: compareSpring,
                transform: `translateY(${interpolate(compareSpring, [0, 1], [24, 0])}px)`,
              }}
            >
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 36 }}>
                {/* LEFT CARD: 1× Strict Limit — ALWAYS stays accurately at 5.8% (bug fixed!) */}
                <div
                  style={{
                    height: 500,
                    borderRadius: 28,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${TONE_STYLES.rose.border}`,
                    boxShadow: frame >= killCue ? `0 0 40px ${TONE_STYLES.rose.glow}` : "none",
                    padding: "32px 36px",
                    display: "flex",
                    flexDirection: "column",
                    justifyContent: "space-between",
                  }}
                >
                  <div>
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        alignItems: "center",
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 32,
                          fontWeight: 700,
                          color: TONE_STYLES.rose.main,
                        }}
                      >
                        1× Strict Container Limit
                      </span>
                      <Pill tone="rose" size="sm">
                        BARE MINIMUM
                      </Pill>
                    </div>

                    <div style={{ marginTop: 22, display: "flex", alignItems: "baseline", gap: 16 }}>
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 64,
                          fontWeight: 800,
                          color: TONE_STYLES.rose.main,
                          lineHeight: 1,
                        }}
                      >
                        5.8%
                      </span>
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 19,
                          fontWeight: 700,
                          color: TOKENS.colors.textSecondary,
                        }}
                      >
                        INFRA CRASH RATE
                      </span>
                    </div>
                  </div>

                  {/* Live agent task bar sliced mid-task on "kill" */}
                  <div>
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 15,
                        color: TOKENS.colors.textSecondary,
                        marginBottom: 10,
                      }}
                    >
                      <span>AGENT TASK EXECUTION</span>
                      <span style={{ color: TONE_STYLES.rose.main, fontWeight: 800 }}>
                        {frame >= killCue ? "TERMINATED MID-TASK" : "RUNNING UNDER CEILING…"}
                      </span>
                    </div>
                    <div
                      style={{
                        height: 40,
                        borderRadius: 14,
                        backgroundColor: "rgba(255,255,255,0.06)",
                        border: `1.5px solid ${TOKENS.colors.border}`,
                        position: "relative",
                        overflow: "hidden",
                      }}
                    >
                      <div
                        style={{
                          width: `${taskBarPct}%`,
                          height: "100%",
                          background:
                            frame >= killCue
                              ? "linear-gradient(90deg, rgba(251,113,133,0.35), rgba(251,113,133,0.7))"
                              : "linear-gradient(90deg, rgba(56,189,248,0.35), rgba(245,158,11,0.55))",
                        }}
                      />
                      {frame >= killCue ? (
                        <div
                          style={{
                            position: "absolute",
                            top: 0,
                            bottom: 0,
                            left: `${taskBarPct}%`,
                            width: 5,
                            backgroundColor: TONE_STYLES.rose.main,
                            boxShadow: `0 0 18px ${TONE_STYLES.rose.main}`,
                          }}
                        />
                      ) : null}
                    </div>

                    {/* Hazard badges on "kill" — nested wrappers avoid transform overwrite */}
                    <div style={{ height: 58, marginTop: 18, display: "flex", gap: 14 }}>
                      {frame >= killCue
                        ? [
                            { label: "OOM Kill", rot: -2 },
                            { label: "Hard Timeout", rot: 2 },
                          ].map((h, i) => (
                            <div key={h.label} style={{ transform: `rotate(${h.rot}deg)` }}>
                              <div style={slideUpStyle(frame, fps, killCue + i * 9, 14)}>
                                <div
                                  style={{
                                    display: "inline-flex",
                                    alignItems: "center",
                                    gap: 8,
                                    backgroundColor: TONE_STYLES.rose.bg,
                                    border: `2px solid ${TONE_STYLES.rose.main}`,
                                    borderRadius: 999,
                                    padding: "8px 18px",
                                  }}
                                >
                                  <TriangleAlert size={17} color={TONE_STYLES.rose.main} />
                                  <span
                                    style={{
                                      fontFamily: TOKENS.fonts.mono,
                                      fontSize: 17,
                                      fontWeight: 800,
                                      color: TONE_STYLES.rose.main,
                                    }}
                                  >
                                    {h.label}
                                  </span>
                                </div>
                              </div>
                            </div>
                          ))
                        : null}
                    </div>
                  </div>
                </div>

                {/* RIGHT CARD: 3×–Uncapped Headroom — zero premature +6.0 pt spoiler */}
                <div
                  style={{
                    height: 500,
                    borderRadius: 28,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${frame >= swungCue ? TONE_STYLES.emerald.main : TONE_STYLES.emerald.border}`,
                    boxShadow: frame >= swungCue ? `0 0 44px ${TONE_STYLES.emerald.glow}` : "none",
                    padding: "32px 36px",
                    display: "flex",
                    flexDirection: "column",
                    justifyContent: "space-between",
                  }}
                >
                  <div>
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        alignItems: "center",
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 32,
                          fontWeight: 700,
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        3×–Uncapped Headroom
                      </span>
                      <Pill tone="emerald" size="sm">
                        GENEROUS RAM &amp; CPU
                      </Pill>
                    </div>

                    {frame >= fellCue ? (
                      <div
                        style={{
                          ...slideUpStyle(frame, fps, fellCue, 18),
                          marginTop: 22,
                          display: "flex",
                          alignItems: "baseline",
                          gap: 16,
                        }}
                      >
                        <AnimatedNumber
                          from={5.8}
                          to={0.5}
                          progress={errorDropP}
                          decimals={1}
                          suffix="%"
                          tone="emerald"
                          size={64}
                        />
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 19,
                            fontWeight: 700,
                            color: TOKENS.colors.textSecondary,
                          }}
                        >
                          INFRA CRASH RATE (↓11×)
                        </span>
                      </div>
                    ) : (
                      <div
                        style={{
                          marginTop: 34,
                          fontSize: 22,
                          color: TOKENS.colors.textSecondary,
                        }}
                      >
                        Same model, same scaffold — only container headroom raised…
                      </div>
                    )}
                  </div>

                  {/* Accuracy Swing Callout mounts ONLY on "swung" */}
                  <div style={{ minHeight: 164 }}>
                    {frame >= swungCue ? (
                      <div style={slideUpStyle(frame, fps, swungCue, 20)}>
                        <StatCallout
                          label="BENCHMARK ACCURACY SWING"
                          value="+6.0 pts"
                          detail="Pure container headroom — zero model or prompt edits"
                          tone="emerald"
                          glow
                        />
                      </div>
                    ) : null}
                  </div>
                </div>
              </div>
            </div>
          ) : null}

          {/* Closing Infrastructure Hygiene Strip — mounts on "floors" for 5.9s settle time */}
          {frame >= floorsCue ? (
            <div
              style={{
                position: "absolute",
                top: 678,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, floorsCue, 20),
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 14,
                  backgroundColor: TONE_STYLES.cyan.bg,
                  border: `2px solid ${TOKENS.colors.accent}`,
                  borderRadius: 999,
                  padding: "16px 34px",
                  boxShadow: `0 0 34px ${TOKENS.colors.accentGlow}`,
                }}
              >
                <ShieldAlert size={24} color={TOKENS.colors.accent} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 22,
                    fontWeight: 800,
                    color: TOKENS.colors.accent,
                  }}
                >
                  Pin Resource Floors + Report Infra Failures Separately
                </span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
