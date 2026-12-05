import React from "react";
import { AlertTriangle, FolderOpen, Zap } from "lucide-react";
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
      {/* Dual-tone radial studio lighting + crisp engineering grid */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 16% 24%, rgba(56, 189, 248, 0.34), transparent 48%),
            radial-gradient(circle at 82% 24%, rgba(251, 113, 133, 0.28), transparent 42%),
            radial-gradient(circle at 76% 68%, rgba(52, 211, 153, 0.24), transparent 44%),
            linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
        }}
      />

      {/* Safe-padded 1280x720 composition (keeps bottom-right 250x110 duration badge completely clear) */}
      <AbsoluteFill
        style={{
          padding: "52px 60px 56px 60px",
          display: "grid",
          gridTemplateColumns: "1.08fr 0.92fr",
          gap: 44,
          alignItems: "center",
        }}
      >
        {/* Left: High-Contrast Mobile-Readable Headline */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div
            style={{
              display: "inline-flex",
              alignSelf: "flex-start",
              alignItems: "center",
              gap: 10,
              padding: "10px 22px",
              borderRadius: 999,
              backgroundColor: TONE_STYLES.cyan.bg,
              border: `2px solid ${TOKENS.colors.accent}`,
              color: TOKENS.colors.accent,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 23,
              fontWeight: 800,
              letterSpacing: "0.08em",
              marginBottom: 24,
              boxShadow: `0 0 28px ${TOKENS.colors.accentGlow}`,
            }}
          >
            SKILL.md · 3-TIER ENGINE
          </div>

          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 94,
              fontWeight: 700,
              lineHeight: 0.98,
              letterSpacing: "-0.04em",
              textShadow: "0 14px 40px rgba(0, 0, 0, 0.58)",
            }}
          >
            <div>AI AGENT</div>
            <div style={{ color: TOKENS.colors.accent }}>SKILLS</div>
            <div>EXPLAINED</div>
          </div>

          <div
            style={{
              marginTop: 30,
              display: "inline-flex",
              alignSelf: "flex-start",
              alignItems: "center",
              gap: 12,
              padding: "12px 22px",
              borderRadius: 16,
              backgroundColor: TONE_STYLES.emerald.bg,
              border: `2px solid ${TOKENS.colors.accentEmerald}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 26,
              fontWeight: 800,
              color: TOKENS.colors.accentEmerald,
              boxShadow: `0 0 28px ${TOKENS.colors.accentEmeraldGlow}`,
            }}
          >
            <Zap size={26} color={TOKENS.colors.accentEmerald} />
            <span>-94% CONTEXT TOKENS</span>
          </div>
        </div>

        {/* Right: Focal Visual Comparison (lifted above YouTube's bottom-right duration zone) */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            gap: 24,
            marginBottom: 84,
          }}
        >
          {/* Top Card: Bloated AGENTS.md */}
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentRose}`,
              borderRadius: 24,
              padding: "24px 28px",
              boxShadow: `0 0 40px ${TOKENS.colors.accentRoseGlow}, 0 20px 40px rgba(0,0,0,0.48)`,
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
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <AlertTriangle size={28} color={TOKENS.colors.accentRose} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 26,
                    fontWeight: 800,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  AGENTS.md
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 42,
                  fontWeight: 900,
                  color: TOKENS.colors.accentRose,
                }}
              >
                40K tok
              </span>
            </div>
            <div
              style={{
                height: 22,
                borderRadius: 999,
                backgroundColor: "rgba(255,255,255,0.08)",
                overflow: "hidden",
              }}
            >
              <div
                style={{
                  width: "94%",
                  height: "100%",
                  borderRadius: 999,
                  backgroundColor: TOKENS.colors.accentRose,
                  boxShadow: `0 0 18px ${TOKENS.colors.accentRoseGlow}`,
                }}
              />
            </div>
          </div>

          {/* Bottom Card: Sleek Agent Skill Folder */}
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accent}`,
              borderRadius: 26,
              padding: "26px 28px",
              boxShadow: `0 0 48px ${TOKENS.colors.accentGlow}, 0 24px 44px rgba(0,0,0,0.52)`,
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
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <FolderOpen size={32} color={TOKENS.colors.accent} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 28,
                    fontWeight: 800,
                    color: TOKENS.colors.accent,
                  }}
                >
                  SKILL.md
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 42,
                  fontWeight: 900,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                ~80 tok
              </span>
            </div>

            <div
              style={{
                backgroundColor: TOKENS.colors.surfaceMuted,
                borderRadius: 16,
                border: `1.5px solid ${TOKENS.colors.border}`,
                padding: "16px 20px",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 21,
                fontWeight: 700,
                lineHeight: 1.65,
              }}
            >
              <div style={{ color: TOKENS.colors.accent }}>├── SKILL.md (YAML + Steps)</div>
              <div style={{ color: TOKENS.colors.accentEmerald }}>├── scripts/ (0 tok code)</div>
              <div style={{ color: TOKENS.colors.accentWarm }}>└── references/ (on demand)</div>
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
