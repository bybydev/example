import React from "react";
import { Lock, TrendingUp } from "lucide-react";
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
} from "../../ui/motion";
import { BrandChip } from "../../ui/logos";
import { AnimatedNumber, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const CHART_H = 264;
const TICK_COUNT = 24;

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);
  const d = clip?.durationInFrames ?? 300;

  const langChainCue = cueFrame(clip, "langchain", Math.round(d * 0.07), chapter.startFrame);
  const frozenCue = cueFrame(clip, "frozen", Math.round(d * 0.22), chapter.startFrame);
  const jumpedCue = cueFrame(clip, "jumped", Math.round(d * 0.36), chapter.startFrame);
  const fiveCue = cueFrame(clip, "five", Math.round(d * 0.47), chapter.startFrame);
  const swungCue = cueFrame(clip, "swung", Math.round(d * 0.65), chapter.startFrame);
  const harnessCue = cueFrame(clip, "harness", Math.round(d * 0.87), chapter.startFrame);
  const skillCue = cueFrame(clip, "skill", Math.round(d * 0.93), chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { fadeInFrames: 0, keepAtEnd: true });

  // Smooth spring transitions for spatial reframing (centered -> 2-col -> 3-band)
  const jumpSpring = springAt(frame, fps, jumpedCue, { damping: 20, stiffness: 105 });
  const swingSpring = springAt(frame, fps, swungCue, { damping: 20, stiffness: 105 });
  const harnessSpring = springAt(frame, fps, harnessCue, { damping: 18, stiffness: 130 });
  const frozenSpring = springAt(frame, fps, frozenCue, { damping: 16, stiffness: 150 });
  const fiveSpring = springAt(frame, fps, fiveCue, { damping: 16, stiffness: 140 });

  const jumpP = progressBetween(frame, jumpedCue, jumpedCue + 46);
  const swingP = progressBetween(frame, swungCue, swungCue + 44);
  const arcP = progressBetween(frame, jumpedCue + 16, jumpedCue + 52);

  // Model Core glides from dead-center (660, 240) -> left of lift chart (160, 175) -> compact top-left (160, 68)
  const coreLeft = interpolate(jumpSpring, [0, 1], [660, 160]);
  const coreTop =
    interpolate(jumpSpring, [0, 1], [240, 172]) +
    interpolate(swingSpring, [0, 1], [0, -104]);
  const coreScale = interpolate(swingSpring, [0, 1], [1, 0.88]);

  // Lift Chart starts vertically centered beside Core, then glides up cleanly for the spread bar
  const chartTop = interpolate(swingSpring, [0, 1], [166, 66]);
  const chartScale = interpolate(swingSpring, [0, 1], [1, 0.94]);

  // Continuous living motion on outer Wrapper Ring
  const ringAngle = frame * 0.32;
  const ringPulse = 0.5 + 0.5 * Math.sin(frame * 0.08);
  const ringHighlighted = frame >= harnessCue;
  const skillBoost = frame >= skillCue ? 1 : 0;

  const bar1H = (52.8 / 80) * CHART_H;
  const bar2Val = interpolate(jumpP, [0, 1], [52.8, 66.5]);
  const bar2H = (bar2Val / 80) * CHART_H;

  // 8 subtle harness positions spanning 68% -> 88%
  const harnessTicks = [68, 71, 74, 77, 79, 82, 85, 88];

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="magnetic-snap" from={frozenCue} volume={0.3} />
      <Sfx name="scale-up" from={jumpedCue} durationInFrames={45} volume={0.28} />
      <Sfx name="chime-positive" from={swungCue} durationInFrames={36} volume={0.26} />
      <Sfx name="pop-in" from={harnessCue} volume={0.3} />

      <SceneBeat window={window}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          {/* Centered top context pill entering on "LangChain" — clear of transient left badge */}
          {frame >= langChainCue ? (
            <div
              style={{
                position: "absolute",
                top: 8,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
                pointerEvents: "none",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, langChainCue, 14),
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 14,
                  padding: "6px 18px 6px 8px",
                  borderRadius: 999,
                  backgroundColor: "rgba(28, 40, 66, 0.85)",
                  border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                }}
              >
                <BrandChip name="langchain" label="LangChain" size={20} tone="cyan" />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 16,
                    fontWeight: 700,
                    letterSpacing: "0.08em",
                    color: TOKENS.colors.textSecondary,
                  }}
                >
                  TERMINAL-BENCH 2.0 · EARLY 2026
                </span>
              </div>
            </div>
          ) : null}

          {/* Bespoke SVG Engine & Concentric Wrapper Ring */}
          <div
            style={{
              position: "absolute",
              left: coreLeft,
              top: coreTop,
              width: 440,
              height: 440,
              transform: `scale(${coreScale})`,
              transformOrigin: "top center",
            }}
          >
            <svg
              width={440}
              height={440}
              viewBox="0 0 440 440"
              style={{ position: "absolute", inset: 0, overflow: "visible" }}
            >
              <defs>
                <radialGradient id="hookCoreGlow" cx="50%" cy="50%" r="50%">
                  <stop
                    offset="0%"
                    stopColor={TOKENS.colors.accent}
                    stopOpacity={ringHighlighted ? 0.34 : 0.2}
                  />
                  <stop offset="70%" stopColor={TOKENS.colors.accent} stopOpacity={0.05} />
                  <stop offset="100%" stopColor={TOKENS.colors.accent} stopOpacity={0} />
                </radialGradient>
              </defs>

              {/* Soft radial field */}
              <circle cx={220} cy={220} r={216} fill="url(#hookCoreGlow)" />

              {/* Outer Wrapper Ring — rotates gently, intensifies cyan on "harness"/"skill" */}
              <g transform={`rotate(${ringAngle} 220 220)`}>
                <circle
                  cx={220}
                  cy={220}
                  r={204}
                  fill="none"
                  stroke={ringHighlighted ? TOKENS.colors.accent : TONE_STYLES.cyan.border}
                  strokeWidth={ringHighlighted ? 4.5 + skillBoost : 3.5}
                  strokeDasharray={ringHighlighted ? "18 9" : "14 11"}
                />
              </g>

              {/* Secondary outer glow halo when wrapper is spotlighted */}
              {ringHighlighted ? (
                <circle
                  cx={220}
                  cy={220}
                  r={214 + ringPulse * 6}
                  fill="none"
                  stroke={TOKENS.colors.accent}
                  strokeWidth={2}
                  opacity={interpolate(harnessSpring, [0, 1], [0, 0.55 - ringPulse * 0.25])}
                />
              ) : null}

              {/* Precision radial blueprint ticks */}
              {Array.from({ length: TICK_COUNT }).map((_, i) => {
                const rad = (i / TICK_COUNT) * Math.PI * 2;
                const r1 = 178;
                const r2 = i % 3 === 0 ? 190 : 184;
                return (
                  <line
                    key={i}
                    x1={220 + Math.cos(rad) * r1}
                    y1={220 + Math.sin(rad) * r1}
                    x2={220 + Math.cos(rad) * r2}
                    y2={220 + Math.sin(rad) * r2}
                    stroke={
                      ringHighlighted ? TOKENS.colors.accent : "rgba(168, 184, 206, 0.35)"
                    }
                    strokeWidth={i % 3 === 0 ? 2 : 1.2}
                    strokeLinecap="round"
                  />
                );
              })}

              {/* Frozen lock ring snapping tightly around core */}
              {frame >= frozenCue ? (
                <circle
                  cx={220}
                  cy={220}
                  r={interpolate(frozenSpring, [0, 1], [174, 152])}
                  fill="none"
                  stroke={TOKENS.colors.accent}
                  strokeWidth={2.5}
                  opacity={frozenSpring * 0.85}
                />
              ) : null}

              {/* Wrapper label curved at top inside dashed ring */}
              <text
                x={220}
                y={40}
                textAnchor="middle"
                fill={ringHighlighted ? TOKENS.colors.accent : TOKENS.colors.textSecondary}
                fontFamily={TOKENS.fonts.mono}
                fontSize={14}
                fontWeight={800}
                letterSpacing="0.14em"
              >
                OUTER WRAPPER
              </text>
            </svg>

            {/* Central Model Core */}
            <div
              style={{
                position: "absolute",
                inset: 84,
                borderRadius: "50%",
                backgroundColor: TOKENS.colors.surfaceElevated,
                border: `3px solid ${TOKENS.colors.accent}`,
                boxShadow:
                  frame >= frozenCue
                    ? `0 0 46px ${TOKENS.colors.accentGlow}, inset 0 0 28px rgba(56, 189, 248, 0.16), 0 18px 40px rgba(0, 0, 0, 0.45)`
                    : `0 0 32px ${TOKENS.colors.accentGlow}, 0 18px 40px rgba(0, 0, 0, 0.4)`,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 6,
                textAlign: "center",
                padding: 18,
              }}
            >
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 15,
                  letterSpacing: "0.12em",
                  color: TOKENS.colors.accent,
                  fontWeight: 800,
                }}
              >
                MODEL CORE
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 25,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                }}
              >
                gpt-5.2-codex
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 15,
                  color:
                    frame >= frozenCue ? TOKENS.colors.accent : TOKENS.colors.textSecondary,
                  fontWeight: frame >= frozenCue ? 700 : 500,
                }}
              >
                {frame >= frozenCue ? "LOCKED · 0 WEIGHT EDITS" : "base foundation model"}
              </span>
            </div>

            {/* Frozen padlock pill — nested wrapper so translateX(-50%) never overwrites slideUp */}
            {frame >= frozenCue ? (
              <div
                style={{
                  position: "absolute",
                  bottom: -14,
                  left: "50%",
                  transform: "translateX(-50%)",
                }}
              >
                <div style={slideUpStyle(frame, fps, frozenCue, 18)}>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 10,
                      backgroundColor: "rgba(19, 27, 46, 0.96)",
                      border: `2px solid ${TOKENS.colors.accent}`,
                      borderRadius: 999,
                      padding: "9px 20px",
                      boxShadow: `0 0 28px ${TOKENS.colors.accentGlow}, 0 10px 24px rgba(0,0,0,0.4)`,
                      whiteSpace: "nowrap",
                    }}
                  >
                    <Lock size={18} color={TOKENS.colors.accent} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        fontWeight: 800,
                        color: TOKENS.colors.accent,
                      }}
                    >
                      Weights Frozen · 0 Changes
                    </span>
                  </div>
                </div>
              </div>
            ) : null}
          </div>

          {/* Right Panel: Terminal-Bench 2.0 Lift Chart */}
          {frame >= jumpedCue ? (
            <div
              style={{
                position: "absolute",
                left: 690,
                top: chartTop,
                width: 910,
                transform: `scale(${chartScale})`,
                transformOrigin: "top center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, jumpedCue, 26),
                  backgroundColor: "rgba(28, 40, 66, 0.72)",
                  border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                  borderRadius: 28,
                  padding: "26px 36px 28px",
                  boxShadow: `0 0 42px rgba(52, 211, 153, 0.14), 0 20px 44px rgba(0,0,0,0.35)`,
                }}
              >
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    marginBottom: 14,
                  }}
                >
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 800,
                        letterSpacing: "0.08em",
                        color: TOKENS.colors.textSecondary,
                      }}
                    >
                      TERMINAL-BENCH 2.0 · SAME FROZEN MODEL
                    </div>
                  </div>
                  <div
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 8,
                      backgroundColor: TONE_STYLES.emerald.bg,
                      border: `1.5px solid ${TONE_STYLES.emerald.main}`,
                      borderRadius: 999,
                      padding: "6px 16px",
                      opacity: arcP,
                      transform: `scale(${interpolate(arcP, [0, 1], [0.88, 1])})`,
                    }}
                  >
                    <TrendingUp size={18} color={TONE_STYLES.emerald.main} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 19,
                        fontWeight: 800,
                        color: TONE_STYLES.emerald.main,
                      }}
                    >
                      +13.7 pts
                    </span>
                  </div>
                </div>

                {/* Bar chart with subtle horizontal gridlines & curved delta arc */}
                <div style={{ position: "relative", height: CHART_H + 88, width: "100%" }}>
                  {/* Horizontal reference gridlines */}
                  {[25, 50, 75].map((pct) => {
                    const y = CHART_H + 22 - (pct / 80) * CHART_H;
                    return (
                      <div
                        key={pct}
                        style={{
                          position: "absolute",
                          left: 0,
                          right: 0,
                          top: y,
                          display: "flex",
                          alignItems: "center",
                          gap: 12,
                          pointerEvents: "none",
                        }}
                      >
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 14,
                            color: TOKENS.colors.textMuted,
                            width: 42,
                            textAlign: "right",
                          }}
                        >
                          {pct}%
                        </span>
                        <div
                          style={{
                            flex: 1,
                            height: 1,
                            backgroundColor: "rgba(255, 255, 255, 0.08)",
                          }}
                        />
                      </div>
                    );
                  })}

                  {/* Curved SVG lift arc connecting bar 1 -> bar 2 */}
                  <svg
                    width={838}
                    height={CHART_H + 40}
                    viewBox={`0 0 838 ${CHART_H + 40}`}
                    style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
                  >
                    <path
                      d={`M 260 ${CHART_H + 22 - bar1H - 12} Q 420 ${CHART_H + 22 - bar2H - 68} 556 ${CHART_H + 22 - bar2H - 14}`}
                      fill="none"
                      stroke={TONE_STYLES.emerald.main}
                      strokeWidth={3}
                      strokeDasharray="7 6"
                      pathLength={1}
                      strokeDashoffset={1 - arcP}
                      opacity={0.9}
                    />
                  </svg>

                  {/* Bars row */}
                  <div
                    style={{
                      position: "absolute",
                      left: 56,
                      right: 16,
                      top: 0,
                      height: CHART_H + 22,
                      display: "flex",
                      justifyContent: "space-around",
                      alignItems: "flex-end",
                      borderBottom: `2px solid ${TOKENS.colors.borderStrong}`,
                    }}
                  >
                    {/* Baseline Bar */}
                    <div
                      style={{
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "flex-end",
                        height: "100%",
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 32,
                          fontWeight: 800,
                          color: TONE_STYLES.amber.main,
                          marginBottom: 8,
                        }}
                      >
                        52.8%
                      </span>
                      <div
                        style={{
                          width: 150,
                          height: bar1H,
                          borderRadius: "14px 14px 0 0",
                          background:
                            "linear-gradient(180deg, rgba(245, 158, 11, 0.48) 0%, rgba(245, 158, 11, 0.16) 100%)",
                          border: `2px solid ${TONE_STYLES.amber.main}`,
                          borderBottom: "none",
                        }}
                      />
                    </div>

                    {/* Wrapped Bar */}
                    <div
                      style={{
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "flex-end",
                        height: "100%",
                      }}
                    >
                      <AnimatedNumber
                        from={52.8}
                        to={66.5}
                        progress={jumpP}
                        decimals={1}
                        suffix="%"
                        tone="emerald"
                        size={42}
                        style={{ marginBottom: 6 }}
                      />
                      <div
                        style={{
                          width: 150,
                          height: bar2H,
                          borderRadius: "14px 14px 0 0",
                          background:
                            "linear-gradient(180deg, rgba(52, 211, 153, 0.56) 0%, rgba(52, 211, 153, 0.18) 100%)",
                          border: `2.5px solid ${TONE_STYLES.emerald.main}`,
                          borderBottom: "none",
                          boxShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`,
                        }}
                      />
                    </div>
                  </div>

                  {/* X-axis rank labels */}
                  <div
                    style={{
                      position: "absolute",
                      left: 56,
                      right: 16,
                      top: CHART_H + 34,
                      display: "flex",
                      justifyContent: "space-around",
                    }}
                  >
                    <div style={{ textAlign: "center", width: 220 }}>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 21,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        Default Wrapper
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          color: TONE_STYLES.amber.main,
                          marginTop: 2,
                        }}
                      >
                        Outside Top 30
                      </div>
                    </div>
                    <div style={{ textAlign: "center", width: 240 }}>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 21,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        Engineered Harness
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 17,
                          fontWeight: 800,
                          color: TONE_STYLES.emerald.main,
                          marginTop: 2,
                          transform: `scale(${interpolate(fiveSpring, [0, 1], [0.92, 1.06])})`,
                        }}
                      >
                        Straight into Top 5
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          ) : null}

          {/* Middle Band: 8-Harness Spread Bar (68% amber base + 68%->88% emerald delta) */}
          {frame >= swungCue ? (
            <div
              style={{
                position: "absolute",
                top: 526,
                left: 160,
                width: 1440,
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, swungCue, 24),
                  backgroundColor: "rgba(28, 40, 66, 0.72)",
                  border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                  borderRadius: 24,
                  padding: "22px 32px 24px",
                  boxShadow: "0 16px 36px rgba(0, 0, 0, 0.32)",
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
                    SAME MODEL · 8 DIFFERENT WRAPPERS · 25 IDENTICAL CODING TASKS
                  </span>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800 }}>
                    <span style={{ color: TONE_STYLES.amber.main }}>68%</span>
                    <span style={{ color: TOKENS.colors.textMuted }}> → </span>
                    <span style={{ color: TONE_STYLES.emerald.main }}>
                      {Math.round(68 + 20 * swingP)}%
                    </span>
                    <span
                      style={{
                        color: TONE_STYLES.emerald.main,
                        fontSize: 19,
                        marginLeft: 10,
                      }}
                    >
                      (+20 pts)
                    </span>
                  </span>
                </div>

                {/* Segmented non-overlapping track */}
                <div
                  style={{
                    height: 44,
                    borderRadius: 999,
                    backgroundColor: "rgba(255, 255, 255, 0.05)",
                    border: `1.5px solid ${TOKENS.colors.border}`,
                    overflow: "hidden",
                    position: "relative",
                  }}
                >
                  {/* 0%..68% amber floor */}
                  <div
                    style={{
                      position: "absolute",
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: "68%",
                      background:
                        "linear-gradient(90deg, rgba(245, 158, 11, 0.22) 0%, rgba(245, 158, 11, 0.42) 100%)",
                      borderRight: `2.5px solid ${TONE_STYLES.amber.main}`,
                      display: "flex",
                      alignItems: "center",
                      paddingLeft: 18,
                    }}
                  >
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 15,
                        fontWeight: 700,
                        color: TONE_STYLES.amber.main,
                      }}
                    >
                      Worst Wrapper: 68%
                    </span>
                  </div>

                  {/* 68%..88% emerald wrapper gap */}
                  <div
                    style={{
                      position: "absolute",
                      left: "68%",
                      top: 0,
                      bottom: 0,
                      width: `${20 * swingP}%`,
                      background:
                        "linear-gradient(90deg, rgba(52, 211, 153, 0.42) 0%, rgba(52, 211, 153, 0.72) 100%)",
                      borderRight: `3px solid ${TONE_STYLES.emerald.main}`,
                      boxShadow: `0 0 24px ${TONE_STYLES.emerald.glow}`,
                    }}
                  />

                  {/* 8 harness tick markers spanning 68% -> 88% */}
                  {harnessTicks.map((pct, i) => {
                    const reached = 68 + 20 * swingP >= pct - 0.5;
                    return (
                      <div
                        key={pct}
                        style={{
                          position: "absolute",
                          left: `${pct}%`,
                          top: 8,
                          bottom: 8,
                          width: i === 0 || i === harnessTicks.length - 1 ? 3 : 2,
                          borderRadius: 2,
                          backgroundColor: reached
                            ? TOKENS.colors.textPrimary
                            : "rgba(255,255,255,0.2)",
                          opacity: reached ? 0.75 : 0.25,
                        }}
                      />
                    );
                  })}
                </div>
              </div>
            </div>
          ) : null}

          {/* Bottom Band: Hero Stamp */}
          {frame >= harnessCue ? (
            <div
              style={{
                position: "absolute",
                top: 722,
                left: 0,
                right: 0,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 12,
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, harnessCue, 22),
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 12,
                }}
              >
                <Pill tone="cyan" size="lg">
                  HARNESS ENGINEERING
                </Pill>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 48,
                    fontWeight: 700,
                    letterSpacing: "-0.02em",
                    color: TOKENS.colors.textPrimary,
                    textAlign: "center",
                  }}
                >
                  Why the Wrapper Beats the Model
                </div>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
