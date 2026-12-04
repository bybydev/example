import React from "react";
import { Cloud, GitBranch, ShieldCheck } from "lucide-react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../../lib/audio";
import type { ClipInfo } from "../../lib/timeline";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import { cueFrame, fadeIn, progressBetween, pulse } from "../../ui/motion";
import { Pill } from "../../ui/primitives";

export const Short03HybridRouter: React.FC<{
  clip: ClipInfo;
  startGlobal: number;
}> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();

  const budgetCue = cueFrame(clip, "budget", 160, startGlobal);
  const secretCue = cueFrame(clip, "secret", 315, startGlobal);
  const routerCue = cueFrame(clip, "router", 495, startGlobal);
  const taggingCue = cueFrame(clip, "tagging", 590, startGlobal);
  const escalateCue = cueFrame(clip, "escalate", 760, startGlobal);

  const budgetFade = fadeIn(frame, budgetCue, 12);
  const routerGlow = fadeIn(frame, secretCue, 14);
  const pipesDraw = progressBetween(frame, routerCue, routerCue + 24);
  const fastPacket1 = pulse(frame, taggingCue, 34);
  const fastPacket2 = pulse(frame, taggingCue + 17, 34);
  const escalateActive = fadeIn(frame, escalateCue, 12);
  const escalatePacket = pulse(frame, escalateCue, 64);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 18, width: "100%", alignItems: "center" }}>
      <Sfx name="cash-chime" from={budgetCue} durationInFrames={36} volume={0.26} />
      <Sfx name="swish" from={secretCue} volume={0.26} />
      <Sfx name="magnetic-snap" from={routerCue} volume={0.3} />
      <Sfx name="data-blip" from={taggingCue} volume={0.28} />
      <Sfx name="chime-positive" from={escalateCue} durationInFrames={36} volume={0.28} />

      {/* Top Trigger Pill */}
      <Pill tone="amber" size="md" style={{ opacity: 0.4 + budgetFade * 0.6 }}>
        NOT AN ALL-OR-NOTHING CHOICE
      </Pill>

      {/* Native Vertical Top-Down Y-Fork SVG Diagram */}
      <svg width="960" height="470" viewBox="0 0 960 470" style={{ width: "100%", height: 470 }}>
        {/* App -> Router vertical arrow */}
        <SvgLink x1={480} y1={108} x2={480} y2={190} progress={1} tone="amber" strokeWidth={5} arrow />

        {/* Router -> Left 90% Open-Weight Branch */}
        <SvgLink x1={410} y1={314} x2={245} y2={458} progress={pipesDraw} tone="emerald" strokeWidth={8} arrow />
        {pipesDraw > 0.7 ? (
          <>
            <SvgPacket x1={410} y1={314} x2={245} y2={458} progress={fastPacket1} tone="emerald" radius={10} />
            <SvgPacket x1={410} y1={314} x2={245} y2={458} progress={fastPacket2} tone="emerald" radius={9} />
          </>
        ) : null}

        {/* Router -> Right 10% Frontier Cloud Branch */}
        <SvgLink x1={550} y1={314} x2={715} y2={458} progress={pipesDraw} tone="cyan" strokeWidth={5} arrow />
        {escalateActive > 0.2 ? (
          <SvgPacket
            x1={550}
            y1={314}
            x2={715}
            y2={458}
            progress={escalatePacket}
            tone="cyan"
            radius={10}
          />
        ) : null}

        {/* Node 1: Your App */}
        <rect
          x="265"
          y="8"
          width="430"
          height="100"
          rx="24"
          fill={TOKENS.colors.surface}
          stroke={TOKENS.colors.borderStrong}
          strokeWidth="2"
        />
        <text
          x="480"
          y="53"
          textAnchor="middle"
          fill={TOKENS.colors.textPrimary}
          fontFamily={TOKENS.fonts.display}
          fontSize="32"
          fontWeight="800"
        >
          Your Production App
        </text>
        <text
          x="480"
          y="87"
          textAnchor="middle"
          fill={TOKENS.colors.textSecondary}
          fontFamily={TOKENS.fonts.mono}
          fontSize="19"
        >
          100% of Incoming User Prompts
        </text>

        {/* Node 2: Smart Router Hub */}
        <rect
          x="215"
          y="190"
          width="530"
          height="124"
          rx="28"
          fill={routerGlow > 0.2 ? TONE_STYLES.amber.bg : TOKENS.colors.surface}
          stroke={routerGlow > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong}
          strokeWidth="3"
        />
        <text
          x="480"
          y="246"
          textAnchor="middle"
          fill={TOKENS.colors.accentWarm}
          fontFamily={TOKENS.fonts.display}
          fontSize="36"
          fontWeight="800"
        >
          Hybrid Smart Router
        </text>
        <text
          x="480"
          y="286"
          textAnchor="middle"
          fill={TOKENS.colors.textSecondary}
          fontFamily={TOKENS.fonts.mono}
          fontSize="20"
        >
          Checks Task Difficulty &amp; Privacy
        </text>

        {/* Branch Percentage Labels */}
        <text
          x="220"
          y="392"
          textAnchor="middle"
          fill={TOKENS.colors.accentEmerald}
          fontFamily={TOKENS.fonts.mono}
          fontSize="26"
          fontWeight="800"
          opacity={pipesDraw}
        >
          90% TRAFFIC
        </text>
        <text
          x="742"
          y="392"
          textAnchor="middle"
          fill={TOKENS.colors.accent}
          fontFamily={TOKENS.fonts.mono}
          fontSize="26"
          fontWeight="800"
          opacity={pipesDraw}
        >
          10% HARDEST
        </text>
      </svg>

      {/* Bottom Split Destination Cards (Side-by-Side Portrait Columns) */}
      <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 20, width: "100%" }}>
        {/* Left: 90% Open-Weight Pool */}
        <div
          style={{
            padding: "26px 24px",
            borderRadius: 26,
            backgroundColor: TONE_STYLES.emerald.bg,
            border: `2.5px solid ${TOKENS.colors.accentEmerald}`,
            boxShadow: pipesDraw > 0.6 ? `0 0 38px ${TOKENS.colors.accentEmeraldGlow}` : "none",
            display: "flex",
            flexDirection: "column",
            gap: 16,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
            <ShieldCheck size={28} color={TOKENS.colors.accentEmerald} />
            <span
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 30,
                fontWeight: 800,
                color: TOKENS.colors.textPrimary,
              }}
            >
              Open-Weight
            </span>
          </div>
          <div style={{ fontSize: 21, lineHeight: 1.4, color: TOKENS.colors.textSecondary }}>
            Tagging, summarizing &amp; local PII privacy filtering at tiny cost.
          </div>
          <div style={{ display: "flex", flexWrap: "wrap", gap: 10, marginTop: 4 }}>
            <BrandChip name="deepmind" label="Gemma 4" size={20} tone="emerald" />
            <BrandChip name="qwen" label="Qwen 3.8" size={20} tone="emerald" />
            <BrandChip name="deepseek" label="DeepSeek V4" size={20} tone="emerald" />
          </div>
        </div>

        {/* Right: 10% Closed Frontier API */}
        <div
          style={{
            padding: "26px 24px",
            borderRadius: 26,
            backgroundColor: TONE_STYLES.cyan.bg,
            border: `2.5px solid ${
              escalateActive > 0.2 ? TOKENS.colors.accent : TONE_STYLES.cyan.border
            }`,
            boxShadow: escalateActive > 0.2 ? `0 0 38px ${TOKENS.colors.accentGlow}` : "none",
            opacity: 0.48 + escalateActive * 0.52,
            display: "flex",
            flexDirection: "column",
            gap: 16,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
            <Cloud size={28} color={TOKENS.colors.accent} />
            <span
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 30,
                fontWeight: 800,
                color: TOKENS.colors.textPrimary,
              }}
            >
              Frontier API
            </span>
          </div>
          <div style={{ fontSize: 21, lineHeight: 1.4, color: TOKENS.colors.textSecondary }}>
            Escalated deep reasoning &amp; complex multi-step coding agents.
          </div>
          <div style={{ display: "flex", flexWrap: "wrap", gap: 10, marginTop: 4 }}>
            <BrandChip name="openai" label="GPT-6.2" size={20} tone="cyan" />
            <BrandChip name="claude" label="Claude 5.5" size={20} tone="cyan" />
            <BrandChip name="gemini" label="Gemini 4" size={20} tone="cyan" />
          </div>
        </div>
      </div>

      {/* Bottom Summary Line */}
      <div
        style={{
          display: "inline-flex",
          alignItems: "center",
          gap: 10,
          marginTop: 4,
          fontFamily: TOKENS.fonts.handwritten,
          fontSize: 38,
          fontWeight: 700,
          color: TOKENS.colors.accentWarm,
          opacity: 0.25 + escalateActive * 0.75,
        }}
      >
        <GitBranch size={26} color={TOKENS.colors.accentWarm} />
        Best speed, lowest cost &amp; peak frontier IQ!
      </div>
    </div>
  );
};
