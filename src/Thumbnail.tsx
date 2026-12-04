import React from "react";
import { Cloud, Download } from "lucide-react";
import { AbsoluteFill } from "remotion";
import { TOKENS, TONE_STYLES } from "./theme/tokens";
import { BrandLogo } from "./ui/logos";

export const Thumbnail: React.FC = () => {
  return (
    <AbsoluteFill
      style={{
        backgroundColor: TOKENS.colors.background,
        color: TOKENS.colors.textPrimary,
        fontFamily: TOKENS.fonts.sans,
        overflow: "hidden",
      }}
    >
      {/* High-contrast dual-tone lighting (Emerald left/top + Cyan right) + subtle grid */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 18% 22%, rgba(52, 211, 153, 0.30), transparent 46%),
            radial-gradient(circle at 82% 28%, rgba(56, 189, 248, 0.32), transparent 48%),
            radial-gradient(circle at 52% 86%, rgba(245, 158, 11, 0.20), transparent 44%),
            linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
        }}
      />

      {/* Safe-padded 1280x720 grid (keeps bottom-right 250x110 duration badge completely clear) */}
      <AbsoluteFill
        style={{
          padding: "48px 56px 56px 60px",
          display: "grid",
          gridTemplateColumns: "1.02fr 0.98fr",
          gap: 44,
          alignItems: "center",
        }}
      >
        {/* Left: Bold 4-Word Headline for instant mobile legibility */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div
            style={{
              display: "inline-flex",
              alignSelf: "flex-start",
              alignItems: "center",
              gap: 10,
              padding: "9px 20px",
              borderRadius: 999,
              backgroundColor: TONE_STYLES.amber.bg,
              border: `2px solid ${TONE_STYLES.amber.border}`,
              color: TOKENS.colors.accentWarm,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 800,
              letterSpacing: "0.08em",
              marginBottom: 22,
            }}
          >
            BEGINNER AI GUIDE
          </div>

          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 96,
              fontWeight: 800,
              lineHeight: 0.96,
              letterSpacing: "-0.04em",
              textShadow: "0 12px 36px rgba(0, 0, 0, 0.55)",
              display: "flex",
              flexDirection: "column",
              gap: 4,
            }}
          >
            <div>
              <span style={{ color: TOKENS.colors.accentEmerald }}>OPEN</span>{" "}
              <span style={{ color: TOKENS.colors.accentWarm, fontSize: 66 }}>vs</span>
            </div>
            <div style={{ color: TOKENS.colors.accent }}>CLOSED</div>
            <div style={{ color: TOKENS.colors.textPrimary, fontSize: 82 }}>AI MODELS</div>
          </div>

          <div
            style={{
              marginTop: 28,
              display: "flex",
              alignItems: "center",
              gap: 14,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 23,
              fontWeight: 800,
            }}
          >
            <span
              style={{
                color: TOKENS.colors.accentEmerald,
                padding: "7px 14px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `1.5px solid ${TONE_STYLES.emerald.border}`,
              }}
            >
              $0 WEIGHTS
            </span>
            <span style={{ color: TOKENS.colors.textMuted }}>OR</span>
            <span
              style={{
                color: TOKENS.colors.accent,
                padding: "7px 14px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.cyan.bg,
                border: `1.5px solid ${TONE_STYLES.cyan.border}`,
              }}
            >
              CLOUD API?
            </span>
          </div>
        </div>

        {/* Right: Real Brand Logo Showdown Cards (elevated so bottom-right timestamp zone stays clear) */}
        <div
          style={{
            position: "relative",
            display: "flex",
            flexDirection: "column",
            gap: 26,
            marginBottom: 74,
          }}
        >
          {/* Top Card: Open-Weight Logos */}
          <div
            style={{
              backgroundColor: "rgba(28, 40, 66, 0.92)",
              border: `3px solid ${TOKENS.colors.accentEmerald}`,
              borderRadius: 26,
              padding: "24px 28px",
              boxShadow: `0 0 42px ${TOKENS.colors.accentEmeraldGlow}, 0 20px 40px rgba(0,0,0,0.48)`,
              display: "flex",
              flexDirection: "column",
              gap: 18,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <Download size={26} color={TOKENS.colors.accentEmerald} strokeWidth={2.8} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 24,
                    fontWeight: 900,
                    color: TOKENS.colors.accentEmerald,
                    letterSpacing: "0.04em",
                  }}
                >
                  OPEN-WEIGHT
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  padding: "4px 12px",
                  borderRadius: 999,
                }}
              >
                FREE
              </span>
            </div>

            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <BrandLogo name="deepseek" size={56} badge tone="emerald" badgePadding={13} />
              <BrandLogo name="qwen" size={56} badge tone="emerald" badgePadding={13} />
              <BrandLogo name="meta" size={56} badge tone="emerald" badgePadding={13} />
              <BrandLogo name="huggingface" size={56} badge tone="amber" badgePadding={13} />
            </div>
          </div>

          {/* Center Floating VS Badge */}
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: "50%",
              transform: "translate(-50%, -50%)",
              zIndex: 10,
              width: 72,
              height: 72,
              borderRadius: "50%",
              backgroundColor: TOKENS.colors.background,
              border: `3px solid ${TOKENS.colors.accentWarm}`,
              boxShadow: `0 0 28px ${TOKENS.colors.accentWarmGlow}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontFamily: TOKENS.fonts.display,
              fontSize: 30,
              fontWeight: 900,
              color: TOKENS.colors.accentWarm,
            }}
          >
            VS
          </div>

          {/* Bottom Card: Closed-Source Logos */}
          <div
            style={{
              backgroundColor: "rgba(28, 40, 66, 0.92)",
              border: `3px solid ${TOKENS.colors.accent}`,
              borderRadius: 26,
              padding: "24px 28px",
              boxShadow: `0 0 42px ${TOKENS.colors.accentGlow}, 0 22px 44px rgba(0,0,0,0.5)`,
              display: "flex",
              flexDirection: "column",
              gap: 18,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <Cloud size={26} color={TOKENS.colors.accent} strokeWidth={2.8} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 24,
                    fontWeight: 900,
                    color: TOKENS.colors.accent,
                    letterSpacing: "0.04em",
                  }}
                >
                  CLOSED-SOURCE
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                  backgroundColor: TONE_STYLES.cyan.bg,
                  padding: "4px 12px",
                  borderRadius: 999,
                }}
              >
                API
              </span>
            </div>

            <div style={{ display: "flex", justifyContent: "space-around", alignItems: "center" }}>
              <BrandLogo name="openai" size={58} badge tone="cyan" badgePadding={13} />
              <BrandLogo name="claude" size={58} badge tone="cyan" badgePadding={13} />
              <BrandLogo name="gemini" size={58} badge tone="cyan" badgePadding={13} />
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
