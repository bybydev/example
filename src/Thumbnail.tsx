import React from "react";
import { Bot, Database, Wrench } from "lucide-react";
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
      {/* Dual-tone radial lighting + subtle technical grid */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 16% 24%, rgba(56, 189, 248, 0.34), transparent 46%),
            radial-gradient(circle at 82% 30%, rgba(52, 211, 153, 0.24), transparent 46%),
            radial-gradient(circle at 62% 76%, rgba(245, 158, 11, 0.26), transparent 44%),
            linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
        }}
      />

      {/* Safe-padded 1280x720 layout (bottom-right 250x110 duration badge zone kept clear) */}
      <AbsoluteFill
        style={{
          padding: "54px 58px 54px 62px",
          display: "grid",
          gridTemplateColumns: "1.02fr 0.98fr",
          gap: 36,
          alignItems: "center",
        }}
      >
        {/* Left: Ultra-legible 3-4 word display headline */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div
            style={{
              display: "inline-flex",
              alignSelf: "flex-start",
              alignItems: "center",
              gap: 10,
              padding: "9px 20px",
              borderRadius: 999,
              backgroundColor: TONE_STYLES.cyan.bg,
              border: `2px solid ${TONE_STYLES.cyan.border}`,
              color: TOKENS.colors.accent,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 21,
              fontWeight: 800,
              letterSpacing: "0.08em",
              marginBottom: 24,
            }}
          >
            AGENT2AGENT PROTOCOL
          </div>

          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 106,
              fontWeight: 800,
              lineHeight: 0.96,
              letterSpacing: "-0.04em",
              textShadow: "0 14px 38px rgba(0, 0, 0, 0.58)",
            }}
          >
            <div style={{ color: TOKENS.colors.accent }}>A2A</div>
            <div style={{ color: TOKENS.colors.textPrimary }}>Explained</div>
          </div>

          <div
            style={{
              marginTop: 30,
              display: "flex",
              alignItems: "center",
              gap: 14,
              flexWrap: "wrap",
            }}
          >
            <span
              style={{
                padding: "10px 18px",
                borderRadius: 14,
                backgroundColor: TONE_STYLES.amber.bg,
                border: `2px solid ${TOKENS.colors.accentWarm}`,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 22,
                fontWeight: 800,
                color: TOKENS.colors.accentWarm,
              }}
            >
              MCP = TOOLS
            </span>
            <span
              style={{
                padding: "10px 18px",
                borderRadius: 14,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 22,
                fontWeight: 800,
                color: TOKENS.colors.accentEmerald,
              }}
            >
              A2A = AGENTS
            </span>
          </div>
        </div>

        {/* Right: High-contrast focal A2A vs. MCP topology (shifted upward so bottom-right stays unobstructed) */}
        <div
          style={{
            position: "relative",
            width: 570,
            height: 520,
            marginBottom: 72,
          }}
        >
          <svg
            width={570}
            height={520}
            viewBox="0 0 570 520"
            style={{ position: "absolute", inset: 0 }}
          >
            {/* Glowing Horizontal A2A Beam */}
            <line
              x1={222}
              y1={146}
              x2={348}
              y2={146}
              stroke={TOKENS.colors.accent}
              strokeWidth={10}
              strokeLinecap="round"
            />
            <polygon points="354,146 334,134 334,158" fill={TOKENS.colors.accent} />
            <line
              x1={348}
              y1={180}
              x2={222}
              y2={180}
              stroke={TOKENS.colors.accentEmerald}
              strokeWidth={10}
              strokeLinecap="round"
            />
            <polygon points="216,180 236,168 236,192" fill={TOKENS.colors.accentEmerald} />

            {/* Vertical Amber MCP Connectors under Agent A */}
            <line
              x1={110}
              y1={250}
              x2={64}
              y2={394}
              stroke={TOKENS.colors.accentWarm}
              strokeWidth={6}
              strokeDasharray="10 8"
              strokeLinecap="round"
            />
            <line
              x1={110}
              y1={250}
              x2={176}
              y2={394}
              stroke={TOKENS.colors.accentWarm}
              strokeWidth={6}
              strokeDasharray="10 8"
              strokeLinecap="round"
            />
          </svg>

          {/* Center A2A Bridge Badge */}
          <div
            style={{
              position: "absolute",
              left: 238,
              top: 76,
              padding: "8px 18px",
              borderRadius: 999,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `2.5px solid ${TOKENS.colors.accent}`,
              boxShadow: `0 0 28px ${TOKENS.colors.accentGlow}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 900,
              color: TOKENS.colors.accent,
            }}
          >
            A2A
          </div>

          {/* Agent A Card */}
          <div
            style={{
              position: "absolute",
              left: 0,
              top: 76,
              width: 214,
              padding: "22px 20px",
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accent}`,
              boxShadow: `0 0 38px ${TOKENS.colors.accentGlow}, 0 20px 36px rgba(0,0,0,0.45)`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 10,
            }}
          >
            <Bot size={48} color={TOKENS.colors.accent} />
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 800 }}>
              Agent A
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 700, color: TOKENS.colors.accent }}>
              PLANNER
            </div>
          </div>

          {/* Agent B Card */}
          <div
            style={{
              position: "absolute",
              left: 356,
              top: 76,
              width: 214,
              padding: "22px 20px",
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentEmerald}`,
              boxShadow: `0 0 38px ${TOKENS.colors.accentEmeraldGlow}, 0 20px 36px rgba(0,0,0,0.45)`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 10,
            }}
          >
            <Bot size={48} color={TOKENS.colors.accentEmerald} />
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 800 }}>
              Agent B
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
              SPECIALIST
            </div>
          </div>

          {/* MCP Vertical Label */}
          <div
            style={{
              position: "absolute",
              left: 72,
              top: 298,
              padding: "6px 14px",
              borderRadius: 999,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `2px solid ${TOKENS.colors.accentWarm}`,
              display: "inline-flex",
              alignItems: "center",
              gap: 8,
            }}
          >
            <BrandLogo name="mcp" size={20} />
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
              MCP
            </span>
          </div>

          {/* Bottom-left MCP Tool Chips (bottom-right stays 100% clear for timestamp) */}
          <div
            style={{
              position: "absolute",
              left: 4,
              top: 396,
              width: 112,
              padding: "14px 10px",
              borderRadius: 16,
              backgroundColor: TONE_STYLES.amber.bg,
              border: `2px solid ${TOKENS.colors.accentWarm}`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 6,
            }}
          >
            <Database size={28} color={TOKENS.colors.accentWarm} />
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
              SQL DB
            </span>
          </div>

          <div
            style={{
              position: "absolute",
              left: 132,
              top: 396,
              width: 112,
              padding: "14px 10px",
              borderRadius: 16,
              backgroundColor: TONE_STYLES.amber.bg,
              border: `2px solid ${TOKENS.colors.accentWarm}`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 6,
            }}
          >
            <Wrench size={28} color={TOKENS.colors.accentWarm} />
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
              APIs
            </span>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
