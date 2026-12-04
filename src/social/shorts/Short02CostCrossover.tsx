import React from "react";
import { DollarSign, Zap } from "lucide-react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../../lib/audio";
import type { ClipInfo } from "../../lib/timeline";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgPathDraw } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
import { cueFrame, fadeIn, progressBetween } from "../../ui/motion";
import { Pill } from "../../ui/primitives";

export const Short02CostCrossover: React.FC<{
  clip: ClipInfo;
  startGlobal: number;
}> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();

  const crossoverCue = cueFrame(clip, "crossover", 180, startGlobal);
  const climbsCue = cueFrame(clip, "climbs", 340, startGlobal);
  const multiplyCue = cueFrame(clip, "multiply", 470, startGlobal);
  const flattensCue = cueFrame(clip, "flattens", 650, startGlobal);
  const savingsCue = cueFrame(clip, "savings", 820, startGlobal);

  const axisReady = fadeIn(frame, crossoverCue, 14);
  const apiLineDraw = progressBetween(frame, climbsCue, climbsCue + 52);
  const reasonLineDraw = progressBetween(frame, multiplyCue, multiplyCue + 36);
  const openLineDraw = progressBetween(frame, flattensCue, flattensCue + 50);
  const savingsGlow = fadeIn(frame, savingsCue, 16);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 24, width: "100%" }}>
      <Sfx name="slide" from={crossoverCue} durationInFrames={26} volume={0.24} />
      <Sfx name="scale-up" from={climbsCue} durationInFrames={38} volume={0.26} />
      <Sfx name="thud-low" from={multiplyCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={flattensCue} volume={0.3} />
      <Sfx name="chime-positive" from={savingsCue} durationInFrames={40} volume={0.28} />

      {/* Top Legend Pills */}
      <div style={{ display: "flex", justifyContent: "center", gap: 14, flexWrap: "wrap" }}>
        <Pill tone="cyan" size="md">
          Closed API (Per-Token)
        </Pill>
        <Pill tone="emerald" size="md">
          Open-Weight (Fixed GPU)
        </Pill>
      </div>

      {/* Tall Portrait SVG Crossover Chart (984 x 660) */}
      <div
        style={{
          padding: "24px 18px 18px",
          borderRadius: 28,
          backgroundColor: "rgba(28, 40, 66, 0.62)",
          border: `1.5px solid ${TOKENS.colors.borderStrong}`,
        }}
      >
        <svg width="948" height="620" viewBox="0 0 948 620" style={{ width: "100%", height: 620 }}>
          {/* Gridlines */}
          {[130, 240, 350, 460].map((y) => (
            <line
              key={y}
              x1="96"
              y1={y}
              x2="900"
              y2={y}
              stroke="rgba(255,255,255,0.07)"
              strokeWidth="1.5"
            />
          ))}

          {/* Shaded Savings Wedge */}
          <polygon
            points="440,350 886,105 886,320"
            fill={TOKENS.colors.accentEmerald}
            opacity={savingsGlow * 0.2}
          />

          {/* Axes */}
          <line x1="96" y1="542" x2="900" y2="542" stroke={TOKENS.colors.borderStrong} strokeWidth="3" />
          <line x1="96" y1="52" x2="96" y2="542" stroke={TOKENS.colors.borderStrong} strokeWidth="3" />

          {/* Axis Labels */}
          <text
            x="498"
            y="596"
            textAnchor="middle"
            fill={TOKENS.colors.textSecondary}
            fontFamily={TOKENS.fonts.mono}
            fontSize="21"
            fontWeight="700"
            opacity={0.45 + axisReady * 0.55}
          >
            DAILY REQUEST VOLUME →
          </text>
          <text
            x="40"
            y="300"
            textAnchor="middle"
            fill={TOKENS.colors.textSecondary}
            fontFamily={TOKENS.fonts.mono}
            fontSize="21"
            fontWeight="700"
            transform="rotate(-90 40 300)"
            opacity={0.45 + axisReady * 0.55}
          >
            MONTHLY COST ($)
          </text>

          {/* Closed API Line (Cyan) */}
          <SvgPathDraw d="M 96 534 L 886 105" progress={apiLineDraw} tone="cyan" strokeWidth={7} />

          {/* Heavy Reasoning 3x Spike Branch (Amber) */}
          <g opacity={reasonLineDraw}>
            <SvgPathDraw d="M 290 428 L 690 66" progress={reasonLineDraw} tone="amber" strokeWidth={5} />
            <text
              x="698"
              y="74"
              fill={TOKENS.colors.accentWarm}
              fontFamily={TOKENS.fonts.mono}
              fontSize="21"
              fontWeight="800"
            >
              3× REASONING
            </text>
          </g>

          {/* Open-Weight Flat GPU Curve (Emerald) */}
          <SvgPathDraw
            d="M 96 372 L 440 350 L 886 320"
            progress={openLineDraw}
            tone="emerald"
            strokeWidth={7}
          />

          {/* Break-Even Crossover Point */}
          {openLineDraw > 0.42 ? (
            <g>
              <circle cx="440" cy="350" r="24" fill={TOKENS.colors.accentWarmGlow} />
              <circle
                cx="440"
                cy="350"
                r="11"
                fill={TOKENS.colors.accentWarm}
                stroke={TOKENS.colors.textPrimary}
                strokeWidth="3"
              />
              <line
                x1="440"
                y1="372"
                x2="440"
                y2="542"
                stroke={TOKENS.colors.accentWarm}
                strokeWidth="2.5"
                strokeDasharray="8 6"
                opacity={0.75}
              />
              <text
                x="440"
                y="310"
                textAnchor="middle"
                fill={TOKENS.colors.accentWarm}
                fontFamily={TOKENS.fonts.mono}
                fontSize="21"
                fontWeight="800"
              >
                ★ CROSSOVER
              </text>
            </g>
          ) : null}

          {/* End Labels */}
          <text
            x="884"
            y="144"
            textAnchor="end"
            fill={TOKENS.colors.accent}
            fontFamily={TOKENS.fonts.display}
            fontSize="25"
            fontWeight="700"
            opacity={apiLineDraw}
          >
            Closed API Bill ↑
          </text>
          <text
            x="884"
            y="362"
            textAnchor="end"
            fill={TOKENS.colors.accentEmerald}
            fontFamily={TOKENS.fonts.display}
            fontSize="25"
            fontWeight="700"
            opacity={openLineDraw}
          >
            Self-Hosted Open-Weight
          </text>

          {/* Savings Callout */}
          <text
            x="725"
            y="258"
            textAnchor="middle"
            fill={TOKENS.colors.accentEmerald}
            fontFamily={TOKENS.fonts.handwritten}
            fontSize="44"
            fontWeight="700"
            opacity={savingsGlow}
          >
            Huge savings!
          </text>
        </svg>
      </div>

      {/* Stacked Portrait Verdict Cards */}
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "20px 26px",
            borderRadius: 20,
            backgroundColor: TONE_STYLES.cyan.bg,
            border: `2px solid ${TONE_STYLES.cyan.border}`,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <Zap size={28} color={TOKENS.colors.accent} />
            <div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 700 }}>
                Low / Early Traffic → Closed APIs Win
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                $0 upfront hardware · Pay pennies per day
              </div>
            </div>
          </div>
          <div style={{ display: "flex", gap: 10 }}>
            <BrandLogo name="openai" size={28} />
            <BrandLogo name="claude" size={28} />
            <BrandLogo name="gemini" size={28} />
          </div>
        </div>

        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "20px 26px",
            borderRadius: 20,
            backgroundColor: TONE_STYLES.emerald.bg,
            border: `2px solid ${
              savingsGlow > 0.2 ? TOKENS.colors.accentEmerald : TONE_STYLES.emerald.border
            }`,
            boxShadow:
              savingsGlow > 0.3 ? `0 0 34px ${TOKENS.colors.accentEmeraldGlow}` : "none",
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <DollarSign size={28} color={TOKENS.colors.accentEmerald} />
            <div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 700 }}>
                High Steady Volume → Open-Weight Wins
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.accentEmerald, marginTop: 2 }}>
                Fixed GPU baseline flattens your cost curve
              </div>
            </div>
          </div>
          <div style={{ display: "flex", gap: 10 }}>
            <BrandLogo name="deepseek" size={28} />
            <BrandLogo name="qwen" size={28} />
            <BrandLogo name="mistral" size={28} />
          </div>
        </div>
      </div>
    </div>
  );
};
