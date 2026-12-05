import React from "react";
import { Bot, CreditCard, Database, FileText, Globe, Wrench } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p1 = clips[0];
  const b1 = clipRange(p1, chapter.startFrame, 0, chapter.durationInFrames);

  const universalCue = cueFrame(p1, "universal", 60, chapter.startFrame);
  const apartCue = cueFrame(p1, "apart", 270, chapter.startFrame);
  const horizontalCue = cueFrame(p1, "horizontal", 560, chapter.startFrame);
  const collaboratorsCue = cueFrame(p1, "collaborators", 720, chapter.startFrame);

  const w1 = sceneWindow(frame, b1.start, b1.end, { keepAtEnd: true });

  const mcpDraw = progressBetween(frame, universalCue, universalCue + 24);
  const wallDrop = springAt(frame, fps, apartCue, { damping: 14, stiffness: 180 });
  const wallDissolve = progressBetween(frame, horizontalCue, horizontalCue + 18);
  const wallOpacity = wallDrop * (1 - wallDissolve);
  const a2aDraw = progressBetween(frame, horizontalCue + 6, horizontalCue + 32);
  const collabActive = frame >= collaboratorsCue;
  const noteOpacity = fadeIn(frame, collaboratorsCue, 16);

  const pkt1 = collabActive ? pulse(frame, collaboratorsCue, 54) : progressBetween(frame, horizontalCue + 16, horizontalCue + 52);
  const pkt2 = collabActive ? pulse(frame, collaboratorsCue + 24, 54) : 0;

  return (
    <Stage chapterIndex="01" chapterTitle="The Missing Half" tone="cyan">
      <Sfx name="magnetic-snap" from={universalCue} volume={0.3} />
      <Sfx name="thud-low" from={apartCue} volume={0.32} />
      <Sfx name="power-up" from={horizontalCue} durationInFrames={45} volume={0.26} />
      <Sfx name="chime-positive" from={collaboratorsCue} durationInFrames={42} volume={0.28} />

      <SceneBeat window={w1}>
        <div style={slideUpStyle(frame, fps, b1.start + 2, 16)}>
          <SectionTitle
            title="MCP solved tools. What connects agents?"
            tone="cyan"
            align="center"
            style={{ marginBottom: 18 }}
          />
        </div>

        {/* Open-canvas 1760x720 topology */}
        <div
          style={{
            position: "relative",
            width: 1760,
            height: 680,
            margin: "0 auto",
          }}
        >
          {/* SVG connections layer */}
          <svg
            width={1760}
            height={680}
            viewBox="0 0 1760 680"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* Vertical MCP links (Amber) under Agent 1 */}
            <SvgLink x1={310} y1={288} x2={165} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />
            <SvgLink x1={310} y1={288} x2={310} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />
            <SvgLink x1={310} y1={288} x2={455} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />

            {/* Vertical MCP links (Amber) under Agent 2 */}
            <SvgLink x1={880} y1={288} x2={790} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />
            <SvgLink x1={880} y1={288} x2={970} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />

            {/* Vertical MCP links (Amber) under Agent 3 */}
            <SvgLink x1={1450} y1={288} x2={1360} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />
            <SvgLink x1={1450} y1={288} x2={1540} y2={468} progress={mcpDraw} tone="amber" strokeWidth={3} arrow />

            {/* Horizontal A2A Bridges (Cyan) */}
            <SvgLink x1={488} y1={174} x2={700} y2={174} progress={a2aDraw} tone="cyan" strokeWidth={5} arrow />
            <SvgLink x1={700} y1={202} x2={488} y2={202} progress={a2aDraw} tone="cyan" strokeWidth={5} arrow />

            <SvgLink x1={1060} y1={174} x2={1272} y2={174} progress={a2aDraw} tone="cyan" strokeWidth={5} arrow />
            <SvgLink x1={1272} y1={202} x2={1060} y2={202} progress={a2aDraw} tone="cyan" strokeWidth={5} arrow />

            {/* Live A2A packets */}
            <SvgPacket x1={488} y1={174} x2={700} y2={174} progress={pkt1} tone="cyan" radius={8} label="A2A" />
            <SvgPacket x1={1060} y1={174} x2={1272} y2={174} progress={pkt1} tone="cyan" radius={8} />
            <SvgPacket x1={1272} y1={202} x2={1060} y2={202} progress={pkt2} tone="emerald" radius={7} />
            <SvgPacket x1={700} y1={202} x2={488} y2={202} progress={pkt2} tone="emerald" radius={7} />

            {/* Isolation barriers (Rose dashed walls between agents) */}
            {wallOpacity > 0.02 ? (
              <g opacity={wallOpacity}>
                {[594, 1166].map((wx) => (
                  <g key={wx} transform={`translate(${wx}, ${interpolate(wallDrop, [0, 1], [-40, 0])})`}>
                    <line
                      x1={0}
                      y1={82}
                      x2={0}
                      y2={300}
                      stroke={TOKENS.colors.accentRose}
                      strokeWidth={6}
                      strokeDasharray="14 10"
                      strokeLinecap="round"
                    />
                    <rect
                      x={-54}
                      y={166}
                      width={108}
                      height={36}
                      rx={10}
                      fill={TOKENS.colors.surfaceMuted}
                      stroke={TOKENS.colors.accentRose}
                      strokeWidth={2}
                    />
                    <text
                      x={0}
                      y={190}
                      textAnchor="middle"
                      fill={TOKENS.colors.accentRose}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize={16}
                      fontWeight={800}
                    >
                      ISOLATED
                    </text>
                  </g>
                ))}
              </g>
            ) : null}
          </svg>

          {/* Three Independent Agent Nodes */}
          {[
            {
              x: 130,
              name: "Planner Agent",
              team: "TEAM A · PYTHON",
              icon: <Bot size={32} color={TOKENS.colors.accent} />,
            },
            {
              x: 700,
              name: "Billing Agent",
              team: "TEAM B · ENTERPRISE",
              icon: <CreditCard size={32} color={TOKENS.colors.accent} />,
            },
            {
              x: 1270,
              name: "Cloud Ops Agent",
              team: "TEAM C · VENDOR",
              icon: <Globe size={32} color={TOKENS.colors.accent} />,
            },
          ].map((agent, idx) => (
            <div
              key={agent.name}
              style={{
                position: "absolute",
                left: agent.x,
                top: 96,
                width: 360,
                ...slideUpStyle(frame, fps, b1.start + 4 + idx * 5, 18),
              }}
            >
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${
                    a2aDraw > 0.3
                      ? TOKENS.colors.accent
                      : wallOpacity > 0.3
                        ? TONE_STYLES.rose.border
                        : TOKENS.colors.borderStrong
                  }`,
                  borderRadius: 22,
                  padding: "24px 26px",
                  boxShadow:
                    a2aDraw > 0.3
                      ? `0 0 36px ${TOKENS.colors.accentGlow}, 0 18px 36px rgba(0,0,0,0.35)`
                      : "0 16px 32px rgba(0,0,0,0.32)",
                  display: "flex",
                  alignItems: "center",
                  gap: 18,
                }}
              >
                <div
                  style={{
                    width: 64,
                    height: 64,
                    borderRadius: 16,
                    backgroundColor: TONE_STYLES.cyan.bg,
                    border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  {agent.icon}
                </div>
                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 13,
                      fontWeight: 700,
                      letterSpacing: "0.08em",
                      color: TOKENS.colors.accent,
                      marginBottom: 4,
                    }}
                  >
                    {agent.team}
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 28,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {agent.name}
                  </div>
                </div>
              </div>
            </div>
          ))}

          {/* Floating A2A Protocol Badge on bridges */}
          {a2aDraw > 0.5 ? (
            <>
              {[594, 1166].map((cx) => (
                <div
                  key={cx}
                  style={{
                    position: "absolute",
                    left: cx - 44,
                    top: 118,
                    opacity: progressBetween(frame, horizontalCue + 16, horizontalCue + 30),
                  }}
                >
                  <Pill tone="cyan" size="sm">
                    A2A
                  </Pill>
                </div>
              ))}
            </>
          ) : null}

          {/* MCP Vertical Label */}
          <div
            style={{
              position: "absolute",
              left: 254,
              top: 356,
              opacity: 0.35 + mcpDraw * 0.65,
            }}
          >
            <BrandChip name="mcp" label="MCP Tools" size={20} tone="amber" />
          </div>

          {/* Bottom Vertical Tools Row */}
          {[
            { x: 105, label: "Database", icon: <Database size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 250, label: "Files", icon: <FileText size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 395, label: "Dev Tools", icon: <Wrench size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 725, label: "Ledger", icon: <Database size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 905, label: "Invoices", icon: <FileText size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 1295, label: "Metrics", icon: <Database size={22} color={TOKENS.colors.accentWarm} /> },
            { x: 1475, label: "Deploy API", icon: <Wrench size={22} color={TOKENS.colors.accentWarm} /> },
          ].map((tool) => (
            <div
              key={`${tool.x}-${tool.label}`}
              style={{
                position: "absolute",
                left: tool.x,
                top: 478,
                width: 124,
                padding: "12px 10px",
                borderRadius: 14,
                backgroundColor: mcpDraw > 0.2 ? TONE_STYLES.amber.bg : "rgba(255,255,255,0.03)",
                border: `1.5px solid ${mcpDraw > 0.2 ? TONE_STYLES.amber.border : TOKENS.colors.border}`,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 6,
                opacity: 0.4 + mcpDraw * 0.6,
              }}
            >
              {tool.icon}
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 14,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                }}
              >
                {tool.label}
              </span>
            </div>
          ))}

          {/* Calm bottom handwritten thesis callout */}
          <div
            style={{
              position: "absolute",
              left: 0,
              right: 0,
              bottom: 12,
              display: "flex",
              justifyContent: "center",
              alignItems: "center",
              gap: 18,
              opacity: noteOpacity,
            }}
          >
            <span
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 44,
                fontWeight: 700,
                color: TOKENS.colors.accentEmerald,
              }}
            >
              Agent2Agent (A2A) — the open horizontal network for independent collaborators
            </span>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
