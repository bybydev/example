import React from "react";
import { Clock, Cpu, Globe, Laptop, Sparkles, Zap } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { MeterBar, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const IntelligenceAndSpeedChapter: React.FC<ChapterComponentProps> = ({
  chapter,
  clips,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // P4 — Closed Frontier Crown
  const c4 = clips[0];
  const r4 = clipRange(c4, chapter.startFrame, 0, 930);
  const w4 = sceneWindow(frame, r4.start, r4.end);

  const crownCue = cueFrame(c4, "crown", 210, chapter.startFrame);
  const codingCue = cueFrame(c4, "coding", 340, chapter.startFrame);
  const billionsCue = cueFrame(c4, "billions", 560, chapter.startFrame);
  const ceilingCue = cueFrame(c4, "ceiling", 740, chapter.startFrame);
  const tinkeringCue = cueFrame(c4, "tinkering", 840, chapter.startFrame);

  // P5 — Open-Weight Leap & Mixture of Experts
  const c5 = clips[1];
  const r5 = clipRange(c5, chapter.startFrame, r4.end, 850);
  const w5 = sceneWindow(frame, r5.start, r5.end);

  const twistCue = cueFrame(c5, "twist", 35, chapter.startFrame);
  const shrunkCue = cueFrame(c5, "shrunk", 120, chapter.startFrame);
  const mixtureCue = cueFrame(c5, "Mixture", 420, chapter.startFrame);
  const sliceCue = cueFrame(c5, "slice", 590, chapter.startFrame);
  const supercomputerCue = cueFrame(c5, "supercomputer", 730, chapter.startFrame);

  // P6 — Cloud Throughput vs Local Latency
  const c6 = clips[2];
  const r6 = clipRange(c6, chapter.startFrame, r5.end, 870);
  const w6 = sceneWindow(frame, r6.start, r6.end, { keepAtEnd: true });

  const internetCue = cueFrame(c6, "internet", 260, chapter.startFrame);
  const queueCue = cueFrame(c6, "queue", 320, chapter.startFrame);
  const laptopCue = cueFrame(c6, "laptop", 470, chapter.startFrame);
  const focusedCue = cueFrame(c6, "focused", 660, chapter.startFrame);
  const outrunsCue = cueFrame(c6, "outruns", 780, chapter.startFrame);

  // P4 progress
  const curveDraw = progressBetween(frame, r4.start + 12, crownCue + 25);
  const crownGlow = fadeIn(frame, crownCue, 14);
  const barsProgress = progressBetween(frame, codingCue, codingCue + 40);
  const clusterBadge = fadeIn(frame, billionsCue, 14);
  const ceilingBoost = progressBetween(frame, ceilingCue, ceilingCue + 30);
  const tinkeringNote = fadeIn(frame, tinkeringCue, 14);

  // P5 progress
  const twistFade = fadeIn(frame, twistCue, 12);
  const openGapSurge = progressBetween(frame, shrunkCue, shrunkCue + 42);
  const routerActive = fadeIn(frame, mixtureCue, 14);
  const expertLit = fadeIn(frame, sliceCue, 14);
  const moePulse = pulse(frame, sliceCue, 52);
  const superNote = fadeIn(frame, supercomputerCue, 14);

  // P6 progress
  const cloudPacket = pulse(frame, internetCue, 90);
  const queueBlink = fadeIn(frame, queueCue, 10);
  const localActive = fadeIn(frame, laptopCue, 14);
  const localPacket = pulse(frame, laptopCue, 34);
  const focusedFade = fadeIn(frame, focusedCue, 12);
  const outrunsFade = fadeIn(frame, outrunsCue, 14);

  const experts = [
    { id: 1, label: "Vision", active: false, x: 1040, y: 80 },
    { id: 2, label: "Code Expert", active: true, x: 1040, y: 195 },
    { id: 3, label: "Translation", active: false, x: 1040, y: 310 },
    { id: 4, label: "Summary", active: false, x: 1040, y: 425 },
    { id: 5, label: "Creative", active: false, x: 1380, y: 80 },
    { id: 6, label: "History", active: false, x: 1380, y: 195 },
    { id: 7, label: "Logic Expert", active: true, x: 1380, y: 310 },
    { id: 8, label: "Grammar", active: false, x: 1380, y: 425 },
  ];

  return (
    <Stage chapterIndex="03" chapterTitle="Intelligence, Reasoning & Speed" tone="cyan">
      {/* P4 SFX */}
      <Sfx name="chime-positive" from={crownCue} durationInFrames={36} volume={0.28} />
      <Sfx name="scale-up" from={codingCue} durationInFrames={36} volume={0.26} />
      <Sfx name="data-blip" from={billionsCue} volume={0.28} />
      <Sfx name="riser-short" from={ceilingCue} durationInFrames={54} volume={0.2} />
      <Sfx name="success-ding" from={tinkeringCue} durationInFrames={34} volume={0.28} />

      {/* P5 SFX */}
      <Sfx name="swish" from={twistCue} volume={0.28} />
      <Sfx name="scale-up" from={shrunkCue} durationInFrames={38} volume={0.28} />
      <Sfx name="magnetic-snap" from={mixtureCue} volume={0.3} />
      <Sfx name="data-blip" from={sliceCue} volume={0.3} />
      <Sfx name="chime-positive" from={supercomputerCue} durationInFrames={36} volume={0.26} />

      {/* P6 SFX */}
      <Sfx name="data-blip" from={internetCue} volume={0.28} />
      <Sfx name="clock-tick" from={queueCue} durationInFrames={42} volume={0.18} />
      <Sfx name="pop-in" from={laptopCue} volume={0.32} />
      <Sfx name="click-subtle" from={focusedCue} volume={0.28} />
      <Sfx name="success-ding" from={outrunsCue} durationInFrames={36} volume={0.3} />

      {/* BEAT 1 (P4): Frontier Capability Ceiling — Full-Canvas Open Viz */}
      <SceneBeat window={w4}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.15fr 0.85fr",
            gap: 48,
            alignItems: "center",
            height: "100%",
          }}
        >
          {/* Left: Rising Frontier Curve + Flagship Medallions */}
          <div style={{ position: "relative", height: 760 }}>
            <div
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                fontWeight: 700,
                letterSpacing: "0.08em",
                color: TOKENS.colors.accent,
                marginBottom: 14,
              }}
            >
              FRONTIER CAPABILITY CEILING · CLOSED FLAGSHIPS
            </div>

            <svg width="960" height="650" viewBox="0 0 960 650" style={{ overflow: "visible" }}>
              {/* Axes */}
              <line
                x1="70"
                y1="570"
                x2="910"
                y2="570"
                stroke={TOKENS.colors.borderStrong}
                strokeWidth="2"
              />
              <line
                x1="70"
                y1="70"
                x2="70"
                y2="570"
                stroke={TOKENS.colors.borderStrong}
                strokeWidth="2"
              />
              {/* Horizontal ceiling dashed line nudging upward */}
              <line
                x1="70"
                y1={120 - ceilingBoost * 34}
                x2="910"
                y2={120 - ceilingBoost * 34}
                stroke={TOKENS.colors.accent}
                strokeWidth="2"
                strokeDasharray="10 8"
                opacity={0.45 + ceilingBoost * 0.45}
              />
              <text
                x="895"
                y={104 - ceilingBoost * 34}
                textAnchor="end"
                fill={TOKENS.colors.accent}
                fontFamily={TOKENS.fonts.mono}
                fontSize="16"
                fontWeight="700"
              >
                FRONTIER CEILING ↑
              </text>

              {/* Rising curve */}
              <SvgPathDraw
                d={`M 90 520 C 280 480, 440 310, 620 215 C 720 165, 810 ${145 - ceilingBoost * 30}, 890 ${125 - ceilingBoost * 34}`}
                progress={curveDraw}
                tone="cyan"
                strokeWidth={6}
              />

              {/* Axis Labels */}
              <text
                x="490"
                y="620"
                textAnchor="middle"
                fill={TOKENS.colors.textMuted}
                fontFamily={TOKENS.fonts.mono}
                fontSize="17"
              >
                TASK COMPLEXITY &amp; LONG-HORIZON AUTONOMY →
              </text>
              <text
                x="34"
                y="320"
                textAnchor="middle"
                fill={TOKENS.colors.textMuted}
                fontFamily={TOKENS.fonts.mono}
                fontSize="17"
                transform="rotate(-90 34 320)"
              >
                ACCURACY
              </text>
            </svg>

            {/* 3 Flagship Logo Medallions pinned along the peak */}
            {[
              {
                logo: "openai" as const,
                name: "GPT-6.2 Astra",
                x: 560,
                y: 120 - ceilingBoost * 24,
              },
              {
                logo: "claude" as const,
                name: "Claude Fable 5.2",
                x: 340,
                y: 235 - ceilingBoost * 14,
              },
              {
                logo: "gemini" as const,
                name: "Gemini 4 Argon",
                x: 150,
                y: 360,
              },
            ].map((item) => (
              <div
                key={item.name}
                style={{
                  position: "absolute",
                  left: item.x,
                  top: item.y,
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 14,
                  padding: "12px 20px",
                  borderRadius: 18,
                  backgroundColor: TOKENS.colors.surfaceElevated,
                  border: `2px solid rgba(56, 189, 248, ${0.3 + crownGlow * 0.6})`,
                  boxShadow:
                    crownGlow > 0.2 ? `0 0 32px ${TOKENS.colors.accentGlow}` : "none",
                  opacity: 0.45 + crownGlow * 0.55,
                }}
              >
                <BrandLogo name={item.logo} size={34} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 22,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                    whiteSpace: "nowrap",
                  }}
                >
                  {item.name}
                </span>
              </div>
            ))}
          </div>

          {/* Right: Where Closed Models Lead */}
          <div style={{ display: "flex", flexDirection: "column", gap: 30 }}>
            <div style={slideUpStyle(frame, fps, r4.start + 6, 14)}>
              <Pill tone="cyan" size="md">
                <Sparkles size={18} />
                WHERE CLOSED MODELS HOLD THE CROWN
              </Pill>
            </div>

            <div style={{ display: "flex", flexDirection: "column", gap: 28 }}>
              <MeterBar
                label="Multi-Hour Coding Agents"
                percent={22 + barsProgress * 74}
                tone="cyan"
                valueLabel="Frontier"
                height={26}
              />
              <MeterBar
                label="Deep Scientific & Math Reasoning"
                percent={20 + barsProgress * 75}
                tone="cyan"
                valueLabel="Top Tier"
                height={26}
              />
              <MeterBar
                label="Autonomous Computer Use"
                percent={18 + barsProgress * 74}
                tone="cyan"
                valueLabel="Best-in-Class"
                height={26}
              />
            </div>

            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: 14,
                padding: "16px 22px",
                borderRadius: 18,
                backgroundColor: "rgba(56, 189, 248, 0.08)",
                border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                opacity: 0.25 + clusterBadge * 0.75,
              }}
            >
              <Cpu size={26} color={TOKENS.colors.accent} />
              <div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 700,
                    color: TOKENS.colors.accent,
                  }}
                >
                  100,000+ GPU CLUSTERS · CUSTOM RL
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                  Billions invested in frontier post-training
                </div>
              </div>
            </div>

            <div
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 38,
                fontWeight: 700,
                color: TOKENS.colors.accentWarm,
                opacity: tinkeringNote,
                transform: `translateY(${interpolate(tinkeringNote, [0, 1], [10, 0])}px)`,
              }}
            >
              Zero tinkering · Maximum frontier accuracy
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P5): Open-Weight Leap & Mixture of Experts SVG — No SectionTitle */}
      <SceneBeat window={w5}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 24,
          }}
        >
          {/* Top Closing-Gap Comparison Bars */}
          <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  color: TOKENS.colors.textSecondary,
                  letterSpacing: "0.06em",
                }}
              >
                FRONTIER BENCHMARK GAP
              </span>
              <Pill tone="emerald" size="sm" style={{ opacity: 0.3 + twistFade * 0.7 }}>
                GAP CLOSING FAST
              </Pill>
            </div>

            <div style={{ display: "grid", gridTemplateColumns: "330px 1fr", gap: 20, alignItems: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <BrandLogo name="openai" size={26} />
                <BrandLogo name="claude" size={26} />
                <BrandLogo name="gemini" size={26} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700 }}>
                  Closed Frontier
                </span>
              </div>
              <div
                style={{
                  height: 30,
                  borderRadius: 999,
                  backgroundColor: "rgba(255,255,255,0.06)",
                  overflow: "hidden",
                }}
              >
                <div
                  style={{
                    width: "96%",
                    height: "100%",
                    borderRadius: 999,
                    backgroundColor: TOKENS.colors.accent,
                  }}
                />
              </div>

              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <BrandLogo name="deepseek" size={26} />
                <BrandLogo name="qwen" size={26} />
                <BrandLogo name="meta" size={26} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 22,
                    fontWeight: 700,
                    color: TOKENS.colors.accentEmerald,
                  }}
                >
                  Open-Weight
                </span>
              </div>
              <div
                style={{
                  height: 30,
                  borderRadius: 999,
                  backgroundColor: "rgba(255,255,255,0.06)",
                  overflow: "hidden",
                }}
              >
                <div
                  style={{
                    width: `${Math.round(58 + openGapSurge * 33)}%`,
                    height: "100%",
                    borderRadius: 999,
                    backgroundColor: TOKENS.colors.accentEmerald,
                    boxShadow: `0 0 22px ${TOKENS.colors.accentEmeraldGlow}`,
                  }}
                />
              </div>
            </div>
          </div>

          {/* Main Centerpiece: Bespoke Mixture-of-Experts Routing SVG */}
          <div
            style={{
              flex: 1,
              position: "relative",
              borderTop: `1px solid ${TOKENS.colors.border}`,
              paddingTop: 18,
            }}
          >
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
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
                The Secret: Mixture of Experts (MoE)
              </span>
              <div style={{ display: "flex", gap: 10 }}>
                <BrandChip name="deepseek" label="DeepSeek V4" size={20} tone="emerald" />
                <BrandChip name="qwen" label="Qwen 3.8" size={20} tone="emerald" />
                <BrandChip name="meta" label="Llama 4" size={20} tone="emerald" />
              </div>
            </div>

            <svg width="1760" height="530" viewBox="0 0 1760 530" style={{ width: "100%", height: 530 }}>
              {/* Prompt -> Router Link */}
              <SvgLink
                x1={290}
                y1={260}
                x2={530}
                y2={260}
                progress={0.4 + routerActive * 0.6}
                tone="emerald"
                strokeWidth={4}
                arrow
              />

              {/* Router -> All 8 Experts */}
              {experts.map((exp) => {
                const isLive = exp.active && expertLit > 0.2;
                return (
                  <g key={`link-${exp.id}`}>
                    <SvgLink
                      x1={760}
                      y1={260}
                      x2={exp.x}
                      y2={exp.y + 34}
                      progress={1}
                      tone={isLive ? "emerald" : "neutral"}
                      strokeWidth={isLive ? 4 : 1.5}
                      dashed={!isLive}
                      arrow={isLive}
                      opacity={isLive ? 0.95 : 0.22}
                    />
                    {isLive ? (
                      <SvgPacket
                        x1={760}
                        y1={260}
                        x2={exp.x}
                        y2={exp.y + 34}
                        progress={moePulse}
                        tone="emerald"
                        radius={8}
                      />
                    ) : null}
                  </g>
                );
              })}

              {/* Prompt Box */}
              <g>
                <rect
                  x="40"
                  y="206"
                  width="250"
                  height="108"
                  rx="20"
                  fill={TOKENS.colors.surface}
                  stroke={TONE_STYLES.cyan.border}
                  strokeWidth="2"
                />
                <text
                  x="165"
                  y="252"
                  textAnchor="middle"
                  fill={TOKENS.colors.accent}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize="16"
                  fontWeight="700"
                >
                  INCOMING TOKEN
                </text>
                <text
                  x="165"
                  y="286"
                  textAnchor="middle"
                  fill={TOKENS.colors.textPrimary}
                  fontFamily={TOKENS.fonts.display}
                  fontSize="24"
                  fontWeight="700"
                >
                  “Fix SQL bug”
                </text>
              </g>

              {/* Router Circle/Pill */}
              <g>
                <rect
                  x="530"
                  y="196"
                  width="230"
                  height="128"
                  rx="28"
                  fill={routerActive > 0.2 ? TONE_STYLES.emerald.bg : TOKENS.colors.surface}
                  stroke={
                    routerActive > 0.2 ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong
                  }
                  strokeWidth="2.5"
                />
                <text
                  x="645"
                  y="250"
                  textAnchor="middle"
                  fill={TOKENS.colors.accentEmerald}
                  fontFamily={TOKENS.fonts.display}
                  fontSize="28"
                  fontWeight="800"
                >
                  MoE Router
                </text>
                <text
                  x="645"
                  y="286"
                  textAnchor="middle"
                  fill={TOKENS.colors.textSecondary}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize="16"
                  fontWeight="700"
                >
                  Wakes 2 of 8 experts
                </text>
              </g>

              {/* 8 Expert Nodes */}
              {experts.map((exp) => {
                const isLive = exp.active && expertLit > 0.2;
                return (
                  <g key={exp.id} opacity={isLive ? 1 : 0.34}>
                    <rect
                      x={exp.x}
                      y={exp.y}
                      width="270"
                      height="68"
                      rx="16"
                      fill={isLive ? TONE_STYLES.emerald.bg : TOKENS.colors.surface}
                      stroke={isLive ? TOKENS.colors.accentEmerald : TOKENS.colors.border}
                      strokeWidth={isLive ? 2.5 : 1.5}
                    />
                    <text
                      x={exp.x + 22}
                      y={exp.y + 42}
                      fill={isLive ? TOKENS.colors.textPrimary : TOKENS.colors.textMuted}
                      fontFamily={TOKENS.fonts.display}
                      fontSize="22"
                      fontWeight="700"
                    >
                      {exp.label}
                    </text>
                    <text
                      x={exp.x + 248}
                      y={exp.y + 41}
                      textAnchor="end"
                      fill={isLive ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize="14"
                      fontWeight="800"
                    >
                      {isLive ? "ACTIVE" : "SLEEP"}
                    </text>
                  </g>
                );
              })}
            </svg>
          </div>

          <div
            style={{
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 38,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
              opacity: 0.2 + superNote * 0.8,
            }}
          >
            Massive total knowledge · Tiny active compute per word
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3 (P6): Cloud Throughput vs Local Latency Race — No SectionTitle */}
      <SceneBeat window={w6}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 28,
            paddingTop: 18,
            paddingBottom: 14,
          }}
        >
          {/* Top Lane: Cloud API */}
          <div
            style={{
              padding: "30px 36px",
              borderRadius: 24,
              backgroundColor: "rgba(28, 40, 66, 0.58)",
              border: `2px solid ${TONE_STYLES.cyan.border}`,
              display: "flex",
              flexDirection: "column",
              gap: 20,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <Pill tone="cyan" size="md">
                <Globe size={18} />
                CLOSED CLOUD API PATH
              </Pill>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  color: queueBlink > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.textSecondary,
                  fontWeight: 700,
                }}
              >
                Fast streaming · Internet hop + shared queue
              </span>
            </div>

            <svg width="1680" height="140" viewBox="0 0 1680 140" style={{ width: "100%" }}>
              <SvgLink x1={230} y1={70} x2={560} y2={70} progress={1} tone="cyan" strokeWidth={3.5} arrow />
              <SvgLink x1={770} y1={70} x2={980} y2={70} progress={1} tone="amber" strokeWidth={3.5} dashed arrow />
              <SvgLink x1={1200} y1={70} x2={1410} y2={70} progress={1} tone="cyan" strokeWidth={3.5} arrow />

              <SvgPacket x1={230} y1={70} x2={1410} y2={70} progress={cloudPacket} tone="cyan" radius={10} label="HTTPS" />

              {/* Nodes */}
              <rect x="20" y="28" width="210" height="84" rx="18" fill={TOKENS.colors.surfaceElevated} stroke={TONE_STYLES.cyan.border} strokeWidth="2" />
              <text x="125" y="78" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="24" fontWeight="700">Your App</text>

              <rect x="560" y="28" width="210" height="84" rx="18" fill={TOKENS.colors.surface} stroke={TONE_STYLES.cyan.border} strokeWidth="2" />
              <text x="665" y="78" textAnchor="middle" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize="20" fontWeight="700">Internet Hop</text>

              <rect
                x="980"
                y="28"
                width="220"
                height="84"
                rx="18"
                fill={queueBlink > 0.2 ? TONE_STYLES.amber.bg : TOKENS.colors.surface}
                stroke={queueBlink > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.border}
                strokeWidth="2.5"
              />
              <text x="1090" y="78" textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize="20" fontWeight="800">Shared Queue</text>

              <rect x="1410" y="28" width="250" height="84" rx="18" fill={TONE_STYLES.cyan.bg} stroke={TOKENS.colors.accent} strokeWidth="2" />
              <text x="1535" y="78" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="23" fontWeight="700">Cloud Cluster</text>
            </svg>
          </div>

          {/* Bottom Lane: Local Open-Weight */}
          <div
            style={{
              padding: "30px 36px",
              borderRadius: 24,
              backgroundColor: `rgba(28, 40, 66, ${0.52 + localActive * 0.35})`,
              border: `2px solid rgba(52, 211, 153, ${0.25 + localActive * 0.6})`,
              boxShadow:
                localActive > 0.2 ? `0 0 40px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              display: "flex",
              flexDirection: "column",
              gap: 20,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <Pill tone="emerald" size="md">
                <Laptop size={18} />
                LOCAL OPEN-WEIGHT PATH
              </Pill>
              <div style={{ display: "flex", gap: 12, alignItems: "center" }}>
                <BrandChip name="apple" label="Apple Silicon" size={20} tone="neutral" />
                <BrandChip name="deepmind" label="Gemma 4" size={20} tone="emerald" />
                <BrandChip name="qwen" label="Qwen 3.8 Small" size={20} tone="emerald" />
              </div>
            </div>

            <svg width="1680" height="140" viewBox="0 0 1680 140" style={{ width: "100%" }}>
              <SvgLink x1={230} y1={70} x2={520} y2={70} progress={1} tone="emerald" strokeWidth={5} arrow />
              {localActive > 0.2 ? (
                <SvgPacket x1={230} y1={70} x2={520} y2={70} progress={localPacket} tone="emerald" radius={10} label="LOCAL" />
              ) : null}

              <rect x="20" y="28" width="210" height="84" rx="18" fill={TOKENS.colors.surfaceElevated} stroke={TONE_STYLES.emerald.border} strokeWidth="2" />
              <text x="125" y="78" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="24" fontWeight="700">Your App</text>

              <rect x="520" y="22" width="460" height="96" rx="20" fill={TONE_STYLES.emerald.bg} stroke={TOKENS.colors.accentEmerald} strokeWidth="2.5" />
              <text x="750" y="65" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="26" fontWeight="800">Local Model on Your Machine</text>
              <text x="750" y="96" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="17" fontWeight="700">0 ms network hop · Predictable latency</text>

              <g opacity={0.2 + outrunsFade * 0.8}>
                <rect x="1080" y="28" width="580" height="84" rx="18" fill={TONE_STYLES.emerald.bg} stroke={TOKENS.colors.accentEmerald} strokeWidth="2.5" />
                <text x="1370" y="79" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="24" fontWeight="800">
                  ⚡ INSTANT FOR FOCUSED TASKS
                </text>
              </g>
            </svg>
          </div>

          {/* Focused Task Chips */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 24,
              opacity: 0.25 + focusedFade * 0.75,
            }}
          >
            {[
              { icon: Zap, label: "Structured JSON Extraction" },
              { icon: Clock, label: "Support Ticket Routing" },
              { icon: Laptop, label: "Offline Autocomplete" },
            ].map((task) => {
              const Icon = task.icon;
              return (
                <div
                  key={task.label}
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 12,
                    padding: "12px 24px",
                    borderRadius: 999,
                    backgroundColor: TONE_STYLES.emerald.bg,
                    border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 22,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  <Icon size={22} color={TOKENS.colors.accentEmerald} />
                  {task.label}
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
