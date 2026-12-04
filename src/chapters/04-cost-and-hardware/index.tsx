import React from "react";
import { CheckCircle2, DollarSign, Moon, Server, XCircle, Zap } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgPathDraw } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  stagger,
} from "../../ui/motion";
import { AnimatedNumber, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const CostAndHardwareChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // P7 — Pay-Per-Token Zero Upfront
  const c7 = clips[0];
  const r7 = clipRange(c7, chapter.startFrame, 0, 820);
  const w7 = sceneWindow(frame, r7.start, r7.end);

  const surprisesCue = cueFrame(c7, "surprises", 75, chapter.startFrame);
  const penniesCue = cueFrame(c7, "pennies", 290, chapter.startFrame);
  const graphicsCue = cueFrame(c7, "graphics", 450, chapter.startFrame);
  const prototypesCue = cueFrame(c7, "prototypes", 610, chapter.startFrame);

  // P8 — Hardware Reality, Memory & Quantization
  const c8 = clips[1];
  const r8 = clipRange(c8, chapter.startFrame, r7.end, 860);
  const w8 = sceneWindow(frame, r8.start, r8.end);

  const flipCue = cueFrame(c8, "flip", 45, chapter.startFrame);
  const deskCue = cueFrame(c8, "desk", 225, chapter.startFrame);
  const quantizationCue = cueFrame(c8, "quantization", 450, chapter.startFrame);
  const dedicatedCue = cueFrame(c8, "dedicated", 640, chapter.startFrame);
  const idleCue = cueFrame(c8, "idle", 760, chapter.startFrame);

  // P9 — Cost Crossover Curve
  const c9 = clips[2];
  const r9 = clipRange(c9, chapter.startFrame, r8.end, 890);
  const w9 = sceneWindow(frame, r9.start, r9.end, { keepAtEnd: true });

  const crossoverCue = cueFrame(c9, "crossover", 180, chapter.startFrame);
  const climbsCue = cueFrame(c9, "climbs", 340, chapter.startFrame);
  const multiplyCue = cueFrame(c9, "multiply", 470, chapter.startFrame);
  const flattensCue = cueFrame(c9, "flattens", 650, chapter.startFrame);
  const savingsCue = cueFrame(c9, "savings", 820, chapter.startFrame);

  // P7 animations
  const upfrontGlow = fadeIn(frame, surprisesCue, 12);
  const penniesProgress = progressBetween(frame, penniesCue, penniesCue + 45);
  const protoFade = fadeIn(frame, prototypesCue, 14);

  // P8 animations
  const flipFade = fadeIn(frame, flipCue, 12);
  const deskGlow = fadeIn(frame, deskCue, 14);
  const quantProgress = progressBetween(frame, quantizationCue, quantizationCue + 36);
  const gpuActive = fadeIn(frame, dedicatedCue, 14);
  const idleWarn = fadeIn(frame, idleCue, 12);
  const idleClockTick = progressBetween(frame, idleCue, r8.end);

  // P9 animations
  const axisReady = fadeIn(frame, crossoverCue, 14);
  const apiLineDraw = progressBetween(frame, climbsCue, climbsCue + 55);
  const reasonLineDraw = progressBetween(frame, multiplyCue, multiplyCue + 38);
  const openLineDraw = progressBetween(frame, flattensCue, flattensCue + 52);
  const savingsGlow = fadeIn(frame, savingsCue, 18);

  const skippedItems = [
    { label: "No $3,000+ GPUs to buy up front", detail: "Zero hardware capex" },
    { label: "No Linux GPU servers to patch", detail: "Zero driver or CUDA headaches" },
    { label: "No 24/7 electricity bills to monitor", detail: "Pay strictly for tokens used" },
  ];

  return (
    <Stage chapterIndex="04" chapterTitle="True Cost & Hardware Reality" tone="amber">
      {/* P7 SFX */}
      <Sfx name="pop-in" from={surprisesCue} volume={0.3} />
      <Sfx name="cash-chime" from={penniesCue} durationInFrames={38} volume={0.28} />
      <Sfx name="click-subtle" from={graphicsCue} volume={0.28} />
      <Sfx name="success-ding" from={prototypesCue} durationInFrames={34} volume={0.3} />

      {/* P8 SFX */}
      <Sfx name="swish" from={flipCue} volume={0.28} />
      <Sfx name="pop-in" from={deskCue} volume={0.3} />
      <Sfx name="scale-down" from={quantizationCue} durationInFrames={38} volume={0.3} />
      <Sfx name="thud-low" from={dedicatedCue} volume={0.32} />
      <Sfx name="error-buzz" from={idleCue} volume={0.28} />

      {/* P9 SFX */}
      <Sfx name="slide" from={crossoverCue} durationInFrames={28} volume={0.26} />
      <Sfx name="scale-up" from={climbsCue} durationInFrames={40} volume={0.28} />
      <Sfx name="thud-low" from={multiplyCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={flattensCue} volume={0.32} />
      <Sfx name="chime-positive" from={savingsCue} durationInFrames={42} volume={0.3} />

      {/* BEAT 1 (P7): Pay-Per-Token Zero Upfront — Single-Line Title Only */}
      <SceneBeat window={w7}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            paddingTop: 10,
            paddingBottom: 16,
          }}
        >
          <SectionTitle
            title="Pay-Per-Token: Zero Upfront Friction"
            align="center"
            tone="cyan"
            style={{ marginBottom: 20 }}
          />

          <div
            style={{
              flex: 1,
              display: "grid",
              gridTemplateColumns: "0.95fr 1.05fr",
              gap: 48,
              alignItems: "center",
            }}
          >
            {/* Left: Live Meter Card */}
            <div style={slideUpStyle(frame, fps, r7.start + 6, 16)}>
              <div
                style={{
                  padding: "36px 38px",
                  borderRadius: 28,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid rgba(56, 189, 248, ${0.28 + upfrontGlow * 0.55})`,
                  boxShadow:
                    upfrontGlow > 0.2 ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  gap: 26,
                }}
              >
                <div style={{ display: "flex", gap: 14, alignItems: "center" }}>
                  <BrandLogo name="openai" size={34} badge tone="cyan" badgePadding={8} />
                  <BrandLogo name="claude" size={34} badge tone="cyan" badgePadding={8} />
                  <BrandLogo name="gemini" size={34} badge tone="cyan" badgePadding={8} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      fontWeight: 700,
                      color: TOKENS.colors.textSecondary,
                      marginLeft: 6,
                    }}
                  >
                    CLOSED CLOUD APIs
                  </span>
                </div>

                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 17,
                      fontWeight: 700,
                      letterSpacing: "0.08em",
                      color: TOKENS.colors.textMuted,
                    }}
                  >
                    UPFRONT HARDWARE COST
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 82,
                      fontWeight: 900,
                      color: TOKENS.colors.accent,
                      lineHeight: 1.05,
                      marginTop: 6,
                    }}
                  >
                    $0
                  </div>
                </div>

                <div
                  style={{
                    padding: "18px 22px",
                    borderRadius: 18,
                    backgroundColor: "rgba(19, 27, 46, 0.72)",
                    border: `1.5px solid ${TOKENS.colors.border}`,
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                  }}
                >
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        color: TOKENS.colors.textMuted,
                      }}
                    >
                      PROTOTYPE DAILY SPEND
                    </div>
                    <div
                      style={{
                        fontSize: 19,
                        color: TOKENS.colors.textSecondary,
                        marginTop: 4,
                      }}
                    >
                      A few dollars per 1M tokens
                    </div>
                  </div>
                  <AnimatedNumber
                    from={0.02}
                    to={0.18}
                    decimals={2}
                    prefix="$"
                    suffix="/day"
                    progress={penniesProgress}
                    tone="emerald"
                    size={40}
                  />
                </div>
              </div>
            </div>

            {/* Right: What You Skip + Best For */}
            <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.textMuted,
                }}
              >
                HEADACHES YOU SKIP ON DAY ONE
              </div>

              {skippedItems.map((item, idx) => {
                const itemFade = fadeIn(frame, stagger(graphicsCue, idx, 10), 10);
                return (
                  <div
                    key={item.label}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 18,
                      padding: "18px 24px",
                      borderRadius: 18,
                      backgroundColor: "rgba(28, 40, 66, 0.65)",
                      border: `1.5px solid ${
                        itemFade > 0.2 ? TONE_STYLES.amber.border : TOKENS.colors.border
                      }`,
                      opacity: 0.45 + itemFade * 0.55,
                    }}
                  >
                    <XCircle
                      size={30}
                      color={itemFade > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.textMuted}
                      strokeWidth={2.4}
                    />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 25,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {item.label}
                      </div>
                      <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                        {item.detail}
                      </div>
                    </div>
                  </div>
                );
              })}

              <div
                style={{
                  marginTop: 8,
                  display: "flex",
                  alignItems: "center",
                  gap: 16,
                  padding: "20px 26px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TOKENS.colors.accentEmerald}`,
                  boxShadow:
                    protoFade > 0.2 ? `0 0 32px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  opacity: 0.25 + protoFade * 0.75,
                }}
              >
                <CheckCircle2 size={30} color={TOKENS.colors.accentEmerald} strokeWidth={2.5} />
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 24,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  Unbeatable for prototypes, side projects &amp; early traffic
                </div>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P8): Hardware Reality, Memory & Quantization — No SectionTitle */}
      <SceneBeat window={w8}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 24,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <Pill tone="amber" size="lg" style={{ opacity: 0.35 + flipFade * 0.65 }}>
              <DollarSign size={22} />
              FREE WEIGHTS ≠ FREE COMPUTE
            </Pill>
            <span
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 34,
                fontWeight: 700,
                color: TOKENS.colors.textSecondary,
                opacity: 0.3 + deskGlow * 0.7,
              }}
            >
              RAM = desk space to keep the textbook open
            </span>
          </div>

          {/* Tier 1: Laptop + Quantization Shrinker */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 24,
              backgroundColor: "rgba(28, 40, 66, 0.66)",
              border: `2px solid ${TONE_STYLES.emerald.border}`,
              display: "flex",
              flexDirection: "column",
              gap: 20,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <BrandLogo name="apple" size={32} badge tone="neutral" badgePadding={8} />
                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 28,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Modern Laptop · 16–32 GB Unified Memory
                  </div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                    Small &amp; mid-size open models run right on your desk
                  </div>
                </div>
              </div>
              <div style={{ display: "flex", gap: 10 }}>
                <BrandChip name="deepmind" label="Gemma 4" size={20} tone="emerald" />
                <BrandChip name="qwen" label="Qwen 3.8 Small" size={20} tone="emerald" />
                <BrandChip name="mistral" label="Mistral Small" size={20} tone="emerald" />
              </div>
            </div>

            {/* Animated Memory Quantization Compression Bar */}
            <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  fontWeight: 700,
                }}
              >
                <span style={{ color: TOKENS.colors.textSecondary }}>
                  12B MODEL FOOTPRINT{" "}
                  {quantProgress > 0.3 ? "→ 4-BIT QUANTIZED" : "(FULL FP16 PRECISION)"}
                </span>
                <span style={{ color: TOKENS.colors.accentEmerald }}>
                  {Math.round(interpolate(quantProgress, [0, 1], [24, 6.5]) * 10) / 10} GB / 16 GB RAM
                </span>
              </div>
              <div
                style={{
                  position: "relative",
                  width: "100%",
                  height: 62,
                  borderRadius: 16,
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  border: `2px solid ${TOKENS.colors.borderStrong}`,
                  padding: 8,
                  overflow: "hidden",
                }}
              >
                {/* 16GB mark line */}
                <div
                  style={{
                    position: "absolute",
                    left: "66%",
                    top: 0,
                    bottom: 0,
                    width: 2,
                    borderLeft: `2px dashed ${TOKENS.colors.accentWarm}`,
                    zIndex: 5,
                  }}
                />
                <div
                  style={{
                    width: `${interpolate(quantProgress, [0, 1], [94, 29])}%`,
                    height: "100%",
                    borderRadius: 10,
                    background:
                      quantProgress > 0.45
                        ? TONE_STYLES.emerald.bg
                        : TONE_STYLES.rose.bg,
                    border: `2px solid ${
                      quantProgress > 0.45 ? TOKENS.colors.accentEmerald : TOKENS.colors.accentRose
                    }`,
                    display: "flex",
                    alignItems: "center",
                    paddingLeft: 18,
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 800,
                    color:
                      quantProgress > 0.45 ? TOKENS.colors.accentEmerald : TOKENS.colors.accentRose,
                    whiteSpace: "nowrap",
                  }}
                >
                  {quantProgress > 0.45 ? "4-BIT · FITS EASILY ✓" : "FP16 (24 GB) · TOO BIG FOR 16 GB"}
                </div>
              </div>
            </div>
          </div>

          {/* Tier 2: Dedicated GPU Server + Overnight Idle Burn */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 24,
              backgroundColor: `rgba(28, 40, 66, ${0.48 + gpuActive * 0.38})`,
              border: `2px solid ${
                idleWarn > 0.2
                  ? TOKENS.colors.accentRose
                  : gpuActive > 0.2
                    ? TONE_STYLES.amber.border
                    : TOKENS.colors.border
              }`,
              boxShadow:
                idleWarn > 0.2 ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
              display: "grid",
              gridTemplateColumns: "1.2fr 0.8fr",
              gap: 32,
              alignItems: "center",
            }}
          >
            <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <BrandLogo name="nvidia" size={34} badge tone="amber" badgePadding={8} />
                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 28,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Frontier Open Models · Dedicated Multi-GPU Servers
                  </div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                    Requires 80 GB+ VRAM cards or rented cloud GPU clusters
                  </div>
                </div>
              </div>
              <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
                <BrandChip name="deepseek" label="DeepSeek V4" size={20} tone="amber" />
                <BrandChip name="meta" label="Llama 4 Large" size={20} tone="amber" />
                <BrandChip name="aws" label="Cloud GPU VMs" size={20} tone="neutral" />
              </div>
            </div>

            {/* Overnight Idle Warning Box */}
            <div
              style={{
                padding: "20px 24px",
                borderRadius: 18,
                backgroundColor:
                  idleWarn > 0.2 ? TONE_STYLES.rose.bg : "rgba(255, 255, 255, 0.03)",
                border: `2px solid ${
                  idleWarn > 0.2 ? TOKENS.colors.accentRose : TOKENS.colors.border
                }`,
                opacity: 0.35 + idleWarn * 0.65,
                display: "flex",
                flexDirection: "column",
                gap: 10,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <Moon size={22} color={TOKENS.colors.accentRose} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 17,
                      fontWeight: 800,
                      color: TOKENS.colors.accentRose,
                    }}
                  >
                    3:00 AM · 0 USERS
                  </span>
                </div>
                <Server size={20} color={TOKENS.colors.accentRose} />
              </div>
              <div style={{ display: "flex", alignItems: "baseline", justifyContent: "space-between" }}>
                <span style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                  Idle GPU meter still ticks:
                </span>
                <AnimatedNumber
                  from={4.2}
                  to={12.8}
                  decimals={2}
                  prefix="$"
                  suffix="/hr"
                  progress={idleClockTick}
                  tone="rose"
                  size={34}
                />
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3 (P9): The Cost Crossover Curve — Full-Canvas SVG Graph */}
      <SceneBeat window={w9}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <div
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 38,
                fontWeight: 700,
                color: TOKENS.colors.textPrimary,
              }}
            >
              The Volume Crossover Curve
            </div>
            <div style={{ display: "flex", gap: 14 }}>
              <Pill tone="cyan" size="sm">
                Closed API (Per-Token)
              </Pill>
              <Pill tone="emerald" size="sm">
                Self-Hosted Open-Weight (Fixed GPU)
              </Pill>
            </div>
          </div>

          <svg
            width="1760"
            height="680"
            viewBox="0 0 1760 680"
            style={{ width: "100%", height: 680, overflow: "visible" }}
          >
            {/* Subtle horizontal gridlines */}
            {[140, 260, 380, 500].map((y) => (
              <line
                key={y}
                x1="140"
                y1={y}
                x2="1640"
                y2={y}
                stroke="rgba(255,255,255,0.06)"
                strokeWidth="1.5"
              />
            ))}

            {/* Shaded savings wedge on right side */}
            <polygon
              points="780,360 1600,115 1600,330"
              fill={TOKENS.colors.accentEmerald}
              opacity={savingsGlow * 0.16}
            />

            {/* Axes */}
            <line x1="140" y1="590" x2="1640" y2="590" stroke={TOKENS.colors.borderStrong} strokeWidth="3" />
            <line x1="140" y1="70" x2="140" y2="590" stroke={TOKENS.colors.borderStrong} strokeWidth="3" />

            {/* Axis labels */}
            <text
              x="890"
              y="648"
              textAnchor="middle"
              fill={TOKENS.colors.textSecondary}
              fontFamily={TOKENS.fonts.mono}
              fontSize="20"
              fontWeight="700"
              opacity={0.4 + axisReady * 0.6}
            >
              DAILY REQUEST VOLUME (PROTOTYPE → MILLIONS OF REQUESTS) →
            </text>
            <text
              x="70"
              y="330"
              textAnchor="middle"
              fill={TOKENS.colors.textSecondary}
              fontFamily={TOKENS.fonts.mono}
              fontSize="20"
              fontWeight="700"
              transform="rotate(-90 70 330)"
              opacity={0.4 + axisReady * 0.6}
            >
              MONTHLY COST ($)
            </text>

            {/* Closed API Line (Cyan) — starts at $0, climbs steadily */}
            <SvgPathDraw
              d="M 140 580 L 1600 115"
              progress={apiLineDraw}
              tone="cyan"
              strokeWidth={6}
            />

            {/* Reasoning Multiplier Branch (Amber dashed) */}
            <g opacity={reasonLineDraw}>
              <SvgPathDraw
                d="M 520 458 L 1220 75"
                progress={reasonLineDraw}
                tone="amber"
                strokeWidth={4}
              />
              <text
                x="1235"
                y="84"
                fill={TOKENS.colors.accentWarm}
                fontFamily={TOKENS.fonts.mono}
                fontSize="19"
                fontWeight="800"
              >
                + HEAVY REASONING TOKENS (3×)
              </text>
            </g>

            {/* Open-Weight Flat GPU Curve (Emerald) */}
            <SvgPathDraw
              d="M 140 380 L 780 360 L 1600 330"
              progress={openLineDraw}
              tone="emerald"
              strokeWidth={6}
            />

            {/* Crossover Dot */}
            {openLineDraw > 0.42 ? (
              <g>
                <circle
                  cx="780"
                  cy="360"
                  r="24"
                  fill={TOKENS.colors.accentWarmGlow}
                />
                <circle
                  cx="780"
                  cy="360"
                  r="11"
                  fill={TOKENS.colors.accentWarm}
                  stroke={TOKENS.colors.textPrimary}
                  strokeWidth="3"
                />
                <line
                  x1="780"
                  y1="382"
                  x2="780"
                  y2="590"
                  stroke={TOKENS.colors.accentWarm}
                  strokeWidth="2"
                  strokeDasharray="8 6"
                  opacity={0.7}
                />
                <text
                  x="780"
                  y="324"
                  textAnchor="middle"
                  fill={TOKENS.colors.accentWarm}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize="20"
                  fontWeight="800"
                >
                  ★ BREAK-EVEN CROSSOVER
                </text>
              </g>
            ) : null}

            {/* Line end labels */}
            <text
              x="1605"
              y="148"
              textAnchor="end"
              fill={TOKENS.colors.accent}
              fontFamily={TOKENS.fonts.display}
              fontSize="24"
              fontWeight="700"
              opacity={apiLineDraw}
            >
              Closed API (GPT · Claude · Gemini)
            </text>
            <text
              x="1605"
              y="374"
              textAnchor="end"
              fill={TOKENS.colors.accentEmerald}
              fontFamily={TOKENS.fonts.display}
              fontSize="24"
              fontWeight="700"
              opacity={openLineDraw}
            >
              Self-Hosted Open-Weight (DeepSeek · Qwen · Mistral)
            </text>

            {/* Savings Callout inside wedge */}
            <text
              x="1320"
              y="265"
              textAnchor="middle"
              fill={TOKENS.colors.accentEmerald}
              fontFamily={TOKENS.fonts.handwritten}
              fontSize="44"
              fontWeight="700"
              opacity={savingsGlow}
            >
              Massive savings at scale!
            </text>
          </svg>

          {/* Bottom Split Verdict Strip */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1fr 1fr",
              gap: 32,
              padding: "0 60px",
            }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                gap: 12,
                padding: "14px 24px",
                borderRadius: 16,
                backgroundColor: TONE_STYLES.cyan.bg,
                border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                fontFamily: TOKENS.fonts.display,
                fontSize: 22,
                fontWeight: 700,
                color: TOKENS.colors.textPrimary,
              }}
            >
              <Zap size={22} color={TOKENS.colors.accent} />
              Low / Spiky Traffic → Closed APIs Win
            </div>
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                gap: 12,
                padding: "14px 24px",
                borderRadius: 16,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                boxShadow: savingsGlow > 0.3 ? `0 0 28px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                fontFamily: TOKENS.fonts.display,
                fontSize: 22,
                fontWeight: 700,
                color: TOKENS.colors.textPrimary,
              }}
            >
              <DollarSign size={22} color={TOKENS.colors.accentEmerald} />
              Steady High Volume → Open-Weight Wins
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
