import React from "react";
import { Bot, Database, FileText, Wrench } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import { cueFrame, progressBetween, pulse, slideUpStyle } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const McpVsA2aShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const verticallyCue = cueFrame(clip, "vertically", 140, startGlobal);
  const horizontallyCue = cueFrame(clip, "horizontally", 420, startGlobal);
  const goalCue = cueFrame(clip, "goal", 660, startGlobal);

  const vertActive = frame >= verticallyCue;
  const horizActive = frame >= horizontallyCue;
  const vertDraw = vertActive ? progressBetween(frame, verticallyCue, verticallyCue + 22) : 0.35;
  const horizDraw = horizActive ? progressBetween(frame, horizontallyCue, horizontallyCue + 22) : 0.25;
  const goalPkt = frame >= goalCue ? pulse(frame, goalCue, 44) : 0;

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 34, width: "100%" }}>
      <Sfx name="slide" from={verticallyCue} durationInFrames={24} volume={0.24} />
      <Sfx name="magnetic-snap" from={horizontallyCue} volume={0.3} />
      <Sfx name="bubble-pop" from={goalCue} volume={0.28} />

      {/* Top Portrait Panel: Vertical MCP */}
      <div style={slideUpStyle(frame, fps, 4, 16)}>
        <div
          style={{
            backgroundColor: TOKENS.colors.surface,
            border: `2.5px solid ${vertActive ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
            borderRadius: 28,
            padding: "30px 32px",
            boxShadow: vertActive ? `0 0 40px ${TOKENS.colors.accentWarmGlow}` : "none",
            opacity: vertActive ? 1 : 0.45,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 20 }}>
            <BrandChip name="mcp" label="MCP · Vertical Axis" size={26} tone="amber" />
            <Pill tone="amber" size="sm">AGENT ↔ TOOLS</Pill>
          </div>

          <svg width={916} height={240} viewBox="0 0 916 240" style={{ display: "block", margin: "0 auto" }}>
            <rect x={338} y={10} width={240} height={68} rx={18} fill={TOKENS.colors.surfaceElevated} stroke={TOKENS.colors.accentWarm} strokeWidth={2.5} />
            <text x={458} y={52} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={26} fontWeight={700}>
              Single Agent
            </text>

            <SvgLink x1={458} y1={78} x2={150} y2={166} progress={vertDraw} tone="amber" strokeWidth={4} arrow />
            <SvgLink x1={458} y1={78} x2={458} y2={166} progress={vertDraw} tone="amber" strokeWidth={4} arrow />
            <SvgLink x1={458} y1={78} x2={766} y2={166} progress={vertDraw} tone="amber" strokeWidth={4} arrow />
          </svg>

          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: 16, marginTop: -64 }}>
            {[
              { icon: <Database size={24} color={TOKENS.colors.accentWarm} />, label: "Databases" },
              { icon: <Wrench size={24} color={TOKENS.colors.accentWarm} />, label: "Functions" },
              { icon: <FileText size={24} color={TOKENS.colors.accentWarm} />, label: "Local Files" },
            ].map((item) => (
              <div
                key={item.label}
                style={{
                  padding: "16px 14px",
                  borderRadius: 16,
                  backgroundColor: TONE_STYLES.amber.bg,
                  border: `1.5px solid ${TONE_STYLES.amber.border}`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 10,
                }}
              >
                {item.icon}
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.accentWarm }}>
                  {item.label}
                </span>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Bottom Portrait Panel: Horizontal A2A */}
      <div style={slideUpStyle(frame, fps, 10, 16)}>
        <div
          style={{
            backgroundColor: TOKENS.colors.surface,
            border: `2.5px solid ${horizActive ? TOKENS.colors.accent : TOKENS.colors.border}`,
            borderRadius: 28,
            padding: "30px 32px",
            boxShadow: horizActive ? `0 0 44px ${TOKENS.colors.accentGlow}` : "none",
            opacity: horizActive ? 1 : 0.42,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 24 }}>
            <Pill tone="cyan" size="md">A2A · Horizontal Axis</Pill>
            <Pill tone="emerald" size="sm">AGENT ↔ AGENT</Pill>
          </div>

          <div style={{ position: "relative", height: 220 }}>
            <svg width={916} height={220} viewBox="0 0 916 220" style={{ position: "absolute", inset: 0 }}>
              <SvgLink x1={310} y1={92} x2={606} y2={92} progress={horizDraw} tone="cyan" strokeWidth={5.5} arrow />
              <SvgLink x1={606} y1={128} x2={310} y2={128} progress={horizDraw} tone="emerald" strokeWidth={5.5} arrow />
              <SvgPacket x1={310} y1={92} x2={606} y2={92} progress={goalPkt} tone="cyan" radius={10} label="GOAL" />
            </svg>

            <div
              style={{
                position: "absolute",
                left: 16,
                top: 26,
                width: 286,
                padding: "24px 20px",
                borderRadius: 22,
                backgroundColor: TOKENS.colors.surfaceElevated,
                border: `2px solid ${TOKENS.colors.accent}`,
                textAlign: "center",
              }}
            >
              <Bot size={36} color={TOKENS.colors.accent} style={{ margin: "0 auto 8px" }} />
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>Agent A</div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                Private memory & loop
              </div>
            </div>

            <div
              style={{
                position: "absolute",
                right: 16,
                top: 26,
                width: 286,
                padding: "24px 20px",
                borderRadius: 22,
                backgroundColor: TOKENS.colors.surfaceElevated,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                textAlign: "center",
              }}
            >
              <Bot size={36} color={TOKENS.colors.accentEmerald} style={{ margin: "0 auto 8px" }} />
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>Agent B</div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                Private toolkit & MCP
              </div>
            </div>
          </div>

          <div
            style={{
              marginTop: 12,
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 40,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
            }}
          >
            Delegate high-level goals — never micromanage tools!
          </div>
        </div>
      </div>
    </div>
  );
};
