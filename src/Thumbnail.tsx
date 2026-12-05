import React from "react";
import { ArrowDown, CheckCircle2, Flame, ShieldCheck, XCircle } from "lucide-react";
import { AbsoluteFill } from "remotion";
import { TOKENS, TONE_STYLES } from "./theme/tokens";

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
      {/* Dual-tone lighting + subtle engineering grid */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 16% 24%, rgba(56, 189, 248, 0.34), transparent 46%),
            radial-gradient(circle at 80% 22%, rgba(251, 113, 133, 0.28), transparent 42%),
            radial-gradient(circle at 74% 66%, rgba(52, 211, 153, 0.26), transparent 46%),
            linear-gradient(rgba(255, 255, 255, 0.055) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.055) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
        }}
      />

      {/* Safe-padded 1280x720 layout — bottom-right timestamp corner kept clear */}
      <AbsoluteFill
        style={{
          padding: "50px 58px 72px 58px",
          display: "grid",
          gridTemplateColumns: "1.06fr 0.94fr",
          gap: 44,
          alignItems: "center",
        }}
      >
        {/* Left: Bold 3-4 word mobile-readable display headline */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div
            style={{
              display: "inline-flex",
              alignSelf: "flex-start",
              alignItems: "center",
              gap: 10,
              padding: "9px 22px",
              borderRadius: 999,
              backgroundColor: TONE_STYLES.cyan.bg,
              border: `2px solid ${TOKENS.colors.accent}`,
              color: TOKENS.colors.accent,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 800,
              letterSpacing: "0.08em",
              marginBottom: 24,
            }}
          >
            SOLO BUILDER BLUEPRINT
          </div>

          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 104,
              fontWeight: 800,
              lineHeight: 0.96,
              letterSpacing: "-0.04em",
              textShadow: "0 14px 38px rgba(0, 0, 0, 0.6)",
            }}
          >
            <div style={{ color: TOKENS.colors.textPrimary }}>AI</div>
            <div style={{ color: TOKENS.colors.textPrimary }}>SOFTWARE</div>
            <div style={{ color: TOKENS.colors.accent }}>FACTORY</div>
          </div>

          <div
            style={{
              marginTop: 28,
              display: "flex",
              alignItems: "center",
              gap: 14,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 24,
              fontWeight: 800,
            }}
          >
            <span style={{ color: TOKENS.colors.accentRose }}>ZERO BROKEN MAIN</span>
            <span style={{ color: TOKENS.colors.textMuted }}>·</span>
            <span style={{ color: TOKENS.colors.accentEmerald }}>SHIP ASLEEP</span>
          </div>
        </div>

        {/* Right: Swarm Burn vs. Solo Factory focal visual (marginBottom keeps y > 600 clear) */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "stretch",
            gap: 14,
            marginBottom: 56,
          }}
        >
          {/* Top Card: Naive Swarm Failure */}
          <div
            style={{
              backgroundColor: "rgba(28, 40, 66, 0.92)",
              border: `3px solid ${TOKENS.colors.accentRose}`,
              borderRadius: 24,
              padding: "22px 26px",
              boxShadow: `0 0 42px ${TOKENS.colors.accentRoseGlow}, 0 20px 42px rgba(0,0,0,0.5)`,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 12 }}>
              <span
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 8,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 900,
                  color: TOKENS.colors.accentRose,
                }}
              >
                <Flame size={24} />
                NAIVE SWARM
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 44,
                  fontWeight: 900,
                  color: TOKENS.colors.accentWarm,
                }}
              >
                $47.80
              </span>
            </div>
            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: 10,
                padding: "9px 14px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.rose.bg,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 20,
                fontWeight: 800,
                color: TOKENS.colors.accentRose,
              }}
            >
              <XCircle size={22} />
              12 BROKEN PRs · TRASHED MAIN
            </div>
          </div>

          {/* Center Pivot Arrow */}
          <div style={{ display: "flex", justifyContent: "center" }}>
            <div
              style={{
                width: 44,
                height: 44,
                borderRadius: "50%",
                backgroundColor: TONE_STYLES.cyan.bg,
                border: `2px solid ${TOKENS.colors.accent}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              <ArrowDown size={26} strokeWidth={3} color={TOKENS.colors.accent} />
            </div>
          </div>

          {/* Bottom Card: Verified Solo Factory (clear of bottom-right duration badge) */}
          <div
            style={{
              backgroundColor: "rgba(28, 40, 66, 0.94)",
              border: `3px solid ${TOKENS.colors.accentEmerald}`,
              borderRadius: 24,
              padding: "22px 26px",
              boxShadow: `0 0 46px ${TOKENS.colors.accentEmeraldGlow}, 0 22px 44px rgba(0,0,0,0.5)`,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 14 }}>
              <span
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 8,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 900,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                <ShieldCheck size={24} />
                SOLO FACTORY
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 44,
                  fontWeight: 900,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                $1.15
              </span>
            </div>

            <div
              style={{
                display: "grid",
                gridTemplateColumns: "repeat(3, 1fr)",
                gap: 10,
                marginBottom: 14,
              }}
            >
              {["SPECS", "WORKTREE", "CI + TWIN"].map((step) => (
                <div
                  key={step}
                  style={{
                    padding: "8px 6px",
                    borderRadius: 10,
                    backgroundColor: TONE_STYLES.cyan.bg,
                    border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                    textAlign: "center",
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 16,
                    fontWeight: 800,
                    color: TOKENS.colors.accent,
                  }}
                >
                  {step}
                </div>
              ))}
            </div>

            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: 10,
                padding: "9px 14px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.emerald.bg,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 20,
                fontWeight: 800,
                color: TOKENS.colors.accentEmerald,
              }}
            >
              <CheckCircle2 size={22} />
              GREEN PRs · MAIN 100% SAFE
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
