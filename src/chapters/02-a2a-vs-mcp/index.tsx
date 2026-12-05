import React from "react";
import {
  AlertTriangle,
  Bot,
  Calendar,
  FileCheck2,
  ShieldCheck,
  Users,
  XCircle,
} from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CheckRow, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  stagger,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const A2aVsMcpChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p2, p3, p4] = clips;
  const b2 = clipRange(p2, chapter.startFrame, 0, 860);
  const b3 = clipRange(p3, chapter.startFrame, b2.end, 840);
  const b4 = clipRange(p4, chapter.startFrame, b3.end, 880);

  // Beat 2 cues (P2)
  const workflowCue = cueFrame(p2, "workflow", 60, chapter.startFrame);
  const tangledCue = cueFrame(p2, "tangled", 540, chapter.startFrame);
  const shatterCue = cueFrame(p2, "shatter", 740, chapter.startFrame);

  // Beat 3 cues (P3)
  const verticallyCue = cueFrame(p3, "vertically", 170, chapter.startFrame);
  const horizontallyCue = cueFrame(p3, "horizontally", 440, chapter.startFrame);
  const goalCue = cueFrame(p3, "goal", 720, chapter.startFrame);

  // Beat 4 cues (P4)
  const orchestratorCue = cueFrame(p4, "orchestrator", 220, chapter.startFrame);
  const delegateCue = cueFrame(p4, "delegate", 340, chapter.startFrame);
  const databaseCue = cueFrame(p4, "database", 540, chapter.startFrame);
  const summaryCue = cueFrame(p4, "summary", 720, chapter.startFrame);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end);
  const w4 = sceneWindow(frame, b4.start, b4.end, { keepAtEnd: true });

  const tangleDraw = progressBetween(frame, tangledCue, tangledCue + 36);
  const broken = frame >= shatterCue;

  const vertActive = frame >= verticallyCue;
  const horizActive = frame >= horizontallyCue;
  const goalPkt = frame >= goalCue ? pulse(frame, goalCue, 46) : 0;

  const orchActive = frame >= orchestratorCue;
  const a2aSend = progressBetween(frame, delegateCue, delegateCue + 40);
  const mcpQuery = progressBetween(frame, databaseCue, databaseCue + 40);
  const returnArt = progressBetween(frame, summaryCue, summaryCue + 42);

  return (
    <Stage chapterIndex="02" chapterTitle="A2A vs. MCP" tone="cyan">
      {/* Beat 2 SFX — no entry whoosh after BrandSting */}
      <Sfx name="pop-in" from={workflowCue} volume={0.28} />
      <Sfx name="data-blip" from={tangledCue} volume={0.25} />
      <Sfx name="glitch-short" from={shatterCue} volume={0.3} />

      {/* Beat 3 SFX */}
      <Sfx name="slide" from={verticallyCue} durationInFrames={28} volume={0.26} />
      <Sfx name="magnetic-snap" from={horizontallyCue} volume={0.32} />
      <Sfx name="bubble-pop" from={goalCue} volume={0.28} />

      {/* Beat 4 SFX */}
      <Sfx name="pop-in" from={orchestratorCue} volume={0.28} />
      <Sfx name="data-blip" from={delegateCue} volume={0.28} />
      <Sfx name="ping-radar" from={databaseCue} durationInFrames={36} volume={0.25} />
      <Sfx name="success-ding" from={summaryCue} durationInFrames={36} volume={0.3} />

      {/* BEAT 2: Full-Canvas N×M Silo Problem (No SectionTitle) */}
      <SceneBeat window={w2}>
        <div style={{ position: "relative", width: 1760, height: 880, margin: "0 auto" }}>
          <svg
            width={1760}
            height={880}
            viewBox="0 0 1760 880"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* 4-node complete N×M mesh of rose custom glue */}
            <SvgLink x1={520} y1={170} x2={1240} y2={170} progress={tangleDraw} tone="rose" dashed strokeWidth={3.5} />
            <SvgLink x1={520} y1={650} x2={1240} y2={650} progress={tangleDraw} tone="rose" dashed strokeWidth={3.5} />
            <SvgLink x1={320} y1={276} x2={320} y2={544} progress={tangleDraw} tone="rose" dashed strokeWidth={3.5} />
            <SvgLink x1={1440} y1={276} x2={1440} y2={544} progress={tangleDraw} tone="rose" dashed strokeWidth={3.5} />
            <SvgLink x1={500} y1={264} x2={1260} y2={556} progress={tangleDraw} tone="rose" dashed strokeWidth={3} />
            <SvgLink x1={1260} y1={264} x2={500} y2={556} progress={tangleDraw} tone="rose" dashed strokeWidth={3} />

            {/* Midpoint schema labels on custom connectors */}
            {tangleDraw > 0.6 ? (
              <g opacity={fadeIn(frame, tangledCue + 20, 12)}>
                <rect x={765} y={136} width={230} height={32} rx={8} fill={TOKENS.colors.surfaceMuted} stroke={TONE_STYLES.rose.border} />
                <text x={880} y={157} textAnchor="middle" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>
                  ad-hoc webhook v1
                </text>
                <rect x={755} y={662} width={250} height={32} rx={8} fill={TOKENS.colors.surfaceMuted} stroke={TONE_STYLES.rose.border} />
                <text x={880} y={683} textAnchor="middle" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>
                  bespoke polling /status
                </text>
              </g>
            ) : null}
          </svg>

          {/* 4 Specialist Agents in clean rectangle corners */}
          <div style={{ position: "absolute", left: 110, top: 82, width: 410, ...slideUpStyle(frame, fps, b2.start + 4, 18) }}>
            <NodeBox
              tag="RECRUITING TEAM"
              title="Recruiting Planner"
              subtitle="LangGraph orchestrator"
              tone={broken ? "rose" : "cyan"}
              glow={frame >= workflowCue}
            >
              <div style={{ marginTop: 14, display: "flex", alignItems: "center", gap: 10 }}>
                <BrandChip name="langgraph" size={20} tone="cyan" />
                {broken ? <Pill tone="rose" size="sm">SCHEMA CHANGED</Pill> : null}
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 1240, top: 82, width: 410, ...slideUpStyle(frame, fps, b2.start + 10, 18) }}>
            <NodeBox
              tag="COMPLIANCE TEAM"
              title="Background Screener"
              subtitle="CrewAI specialist pipeline"
              tone={broken ? "rose" : "amber"}
              glow={frame >= workflowCue}
            >
              <div style={{ marginTop: 14, display: "flex", alignItems: "center", gap: 10 }}>
                <Pill tone="amber" size="sm">
                  <ShieldCheck size={16} /> CrewAI
                </Pill>
                {broken ? <Pill tone="rose" size="sm">422 PARSE ERR</Pill> : null}
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 110, top: 548, width: 410, ...slideUpStyle(frame, fps, b2.start + 16, 18) }}>
            <NodeBox
              tag="IT OPS SERVICE"
              title="Calendar Scheduler"
              subtitle="Internal REST microservice"
              tone={broken ? "rose" : "emerald"}
              glow={frame >= workflowCue}
            >
              <div style={{ marginTop: 14 }}>
                <Pill tone="emerald" size="sm">
                  <Calendar size={16} /> Internal API
                </Pill>
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 1240, top: 548, width: 410, ...slideUpStyle(frame, fps, b2.start + 22, 18) }}>
            <NodeBox
              tag="FINANCE / HRIS"
              title="Offer & Payroll Agent"
              subtitle="Vendor SaaS endpoint"
              tone={broken ? "rose" : "neutral"}
              glow={frame >= workflowCue}
            >
              <div style={{ marginTop: 14 }}>
                <Pill tone="neutral" size="sm">
                  <Users size={16} /> HRIS Service
                </Pill>
              </div>
            </NodeBox>
          </div>

          {/* Center N×M Warning / Shatter Badge */}
          <div
            style={{
              position: "absolute",
              left: 690,
              top: 344,
              width: 380,
              opacity: 0.2 + tangleDraw * 0.8,
              textAlign: "center",
            }}
          >
            <div
              style={{
                backgroundColor: broken ? "rgba(251, 113, 133, 0.2)" : TOKENS.colors.surfaceMuted,
                border: `2px solid ${TOKENS.colors.accentRose}`,
                borderRadius: 20,
                padding: "20px 24px",
                boxShadow: broken ? `0 0 40px ${TOKENS.colors.accentRoseGlow}` : "none",
              }}
            >
              <div style={{ display: "flex", justifyContent: "center", alignItems: "center", gap: 10, marginBottom: 8 }}>
                {broken ? (
                  <XCircle size={28} color={TOKENS.colors.accentRose} />
                ) : (
                  <AlertTriangle size={26} color={TOKENS.colors.accentRose} />
                )}
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 28,
                    fontWeight: 800,
                    color: TOKENS.colors.accentRose,
                  }}
                >
                  {broken ? "SILENT BREAKAGE" : "N × M GLUE TRAP"}
                </span>
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                Custom retries, auth hacks & fragile payload schemas
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3: Spacious Vertical vs. Horizontal Comparison */}
      <SceneBeat window={w3}>
        <div style={slideUpStyle(frame, fps, b3.start + 2, 14)}>
          <SectionTitle title="Vertical Tools vs. Horizontal Peers" tone="cyan" align="center" style={{ marginBottom: 36 }} />
        </div>

        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 2px 1fr",
            gap: 48,
            alignItems: "stretch",
            width: 1680,
            margin: "0 auto",
          }}
        >
          {/* Left: Vertical MCP */}
          <div style={{ opacity: vertActive ? 1 : 0.42, display: "flex", flexDirection: "column", gap: 26 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <BrandChip name="mcp" label="MCP — Vertical Axis" size={26} tone="amber" />
              <Pill tone="amber" size="sm">AGENT ↔ TOOLS</Pill>
            </div>

            <svg width={760} height={320} viewBox="0 0 760 320">
              <rect x={280} y={18} width={200} height={74} rx={18} fill={TOKENS.colors.surface} stroke={TOKENS.colors.accentWarm} strokeWidth={2.5} />
              <text x={380} y={62} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={24} fontWeight={700}>
                Single Agent
              </text>

              <SvgLink x1={380} y1={92} x2={140} y2={220} progress={vertActive ? progressBetween(frame, verticallyCue, verticallyCue + 24) : 0.35} tone="amber" strokeWidth={3.5} arrow />
              <SvgLink x1={380} y1={92} x2={380} y2={220} progress={vertActive ? progressBetween(frame, verticallyCue, verticallyCue + 24) : 0.35} tone="amber" strokeWidth={3.5} arrow />
              <SvgLink x1={380} y1={92} x2={620} y2={220} progress={vertActive ? progressBetween(frame, verticallyCue, verticallyCue + 24) : 0.35} tone="amber" strokeWidth={3.5} arrow />

              {[
                { x: 55, label: "SQL / DB" },
                { x: 295, label: "REST API" },
                { x: 535, label: "Local Files" },
              ].map((item) => (
                <g key={item.label}>
                  <rect x={item.x} y={228} width={170} height={64} rx={14} fill={TONE_STYLES.amber.bg} stroke={TONE_STYLES.amber.border} strokeWidth={2} />
                  <text x={item.x + 85} y={267} textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize={20} fontWeight={700}>
                    {item.label}
                  </text>
                </g>
              ))}
            </svg>

            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <CheckRow label="Deterministic tool calls" detail="Exact function inputs & structured outputs" status="VERTICAL" tone="amber" active={vertActive} />
              <CheckRow label="Context & data access" detail="Queries databases, APIs, and local docs" status="LOCAL" tone="amber" active={vertActive} />
            </div>
          </div>

          {/* Divider */}
          <div style={{ backgroundColor: TOKENS.colors.border, borderRadius: 2 }} />

          {/* Right: Horizontal A2A */}
          <div style={{ opacity: horizActive ? 1 : 0.42, display: "flex", flexDirection: "column", gap: 26 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <Pill tone="cyan" size="md">A2A — Horizontal Axis</Pill>
              <Pill tone="cyan" size="sm">AGENT ↔ AGENT</Pill>
            </div>

            <svg width={760} height={320} viewBox="0 0 760 320">
              <rect x={24} y={110} width={220} height={116} rx={20} fill={TOKENS.colors.surface} stroke={TOKENS.colors.accent} strokeWidth={2.5} />
              <text x={134} y={158} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={24} fontWeight={700}>
                Agent A
              </text>
              <text x={134} y={192} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={15}>
                private memory
              </text>

              <rect x={516} y={110} width={220} height={116} rx={20} fill={TOKENS.colors.surface} stroke={TOKENS.colors.accent} strokeWidth={2.5} />
              <text x={626} y={158} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={24} fontWeight={700}>
                Agent B
              </text>
              <text x={626} y={192} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={15}>
                private tools
              </text>

              <SvgLink x1={248} y1={154} x2={512} y2={154} progress={horizActive ? progressBetween(frame, horizontallyCue, horizontallyCue + 24) : 0.25} tone="cyan" strokeWidth={4.5} arrow />
              <SvgLink x1={512} y1={186} x2={248} y2={186} progress={horizActive ? progressBetween(frame, horizontallyCue, horizontallyCue + 24) : 0.25} tone="emerald" strokeWidth={4.5} arrow />

              <SvgPacket x1={248} y1={154} x2={512} y2={154} progress={goalPkt} tone="cyan" radius={9} label="GOAL" />
            </svg>

            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <CheckRow label="Opaque autonomous peers" detail="Private prompts, memory & reasoning loops" status="HORIZONTAL" tone="cyan" active={horizActive} />
              <CheckRow label="High-level goal delegation" detail="Stateful multi-turn tasks & async replies" status="PEER-TO-PEER" tone="cyan" active={horizActive} />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 4: Full-Canvas Combined Stack (No SectionTitle, Keep at End) */}
      <SceneBeat window={w4}>
        <div style={{ position: "relative", width: 1760, height: 880, margin: "0 auto" }}>
          <svg
            width={1760}
            height={880}
            viewBox="0 0 1760 880"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* Private boundary dashed box around Finance Specialist + its MCP tools */}
            <rect
              x={990}
              y={90}
              width={720}
              height={720}
              rx={32}
              fill="rgba(56, 189, 248, 0.03)"
              stroke={TONE_STYLES.cyan.border}
              strokeWidth={2}
              strokeDasharray="12 10"
            />
            <text
              x={1026}
              y={132}
              fill={TOKENS.colors.textSecondary}
              fontFamily={TOKENS.fonts.mono}
              fontSize={16}
              fontWeight={700}
              letterSpacing="0.08em"
            >
              PRIVATE AGENT BOUNDARY (OPAQUE)
            </text>

            {/* User -> Orchestrator */}
            <SvgLink x1={240} y1={284} x2={400} y2={284} progress={orchActive ? 1 : 0.35} tone="neutral" strokeWidth={3.5} arrow />

            {/* Orchestrator -> Finance Specialist (Cyan A2A) */}
            <SvgLink x1={760} y1={264} x2={1060} y2={264} progress={0.25 + a2aSend * 0.75} tone="cyan" strokeWidth={5} arrow />
            <SvgPacket x1={760} y1={264} x2={1060} y2={264} progress={a2aSend} tone="cyan" radius={10} label="A2A Task" />

            {/* Finance Specialist -> Orchestrator Return (Emerald Artifact) */}
            <SvgLink x1={1060} y1={314} x2={760} y2={314} progress={returnArt} tone="emerald" strokeWidth={5} arrow />
            <SvgPacket x1={1060} y1={314} x2={760} y2={314} progress={returnArt} tone="emerald" radius={10} label="Verified Summary" />

            {/* Finance Specialist -> Vertical MCP Tools (Amber) */}
            <SvgLink x1={1260} y1={392} x2={1185} y2={586} progress={0.2 + mcpQuery * 0.8} tone="amber" strokeWidth={4} arrow />
            <SvgLink x1={1440} y1={392} x2={1515} y2={586} progress={0.2 + mcpQuery * 0.8} tone="amber" strokeWidth={4} arrow />
            <SvgPacket x1={1260} y1={392} x2={1185} y2={586} progress={mcpQuery} tone="amber" radius={9} label="MCP" />
            <SvgPacket x1={1440} y1={392} x2={1515} y2={586} progress={mcpQuery} tone="amber" radius={9} />
          </svg>

          {/* Customer pill */}
          <div style={{ position: "absolute", left: 40, top: 230, width: 200, ...slideUpStyle(frame, fps, b4.start + 2, 16) }}>
            <NodeBox title="Customer" subtitle="Invoice query" tone="neutral" compact />
          </div>

          {/* Front Desk Orchestrator */}
          <div style={{ position: "absolute", left: 404, top: 196, width: 356, ...slideUpStyle(frame, fps, b4.start + 6, 16) }}>
            <NodeBox
              tag="CLIENT AGENT"
              title="Front-Desk Orchestrator"
              subtitle="Delegates over A2A; never touches billing DB"
              tone={returnArt > 0.7 ? "emerald" : "cyan"}
              glow={orchActive}
            >
              <div style={{ marginTop: 12, display: "flex", gap: 10, alignItems: "center" }}>
                <Bot size={22} color={TOKENS.colors.accent} />
                <Pill tone={returnArt > 0.7 ? "emerald" : "cyan"} size="sm">
                  {returnArt > 0.7 ? "SUMMARY READY" : "A2A CLIENT"}
                </Pill>
              </div>
            </NodeBox>
          </div>

          {/* Horizontal Protocol Callout */}
          <div style={{ position: "absolute", left: 822, top: 196 }}>
            <Pill tone="cyan" size="md">A2A · Horizontal</Pill>
          </div>

          {/* Finance Specialist */}
          <div style={{ position: "absolute", left: 1064, top: 196, width: 576, ...slideUpStyle(frame, fps, b4.start + 10, 16) }}>
            <NodeBox
              tag="REMOTE A2A SERVER"
              title="Finance Specialist Agent"
              subtitle="Speaks A2A externally · speaks MCP internally"
              tone="cyan"
              glow={a2aSend > 0.5}
            />
          </div>

          {/* Vertical MCP badge */}
          <div style={{ position: "absolute", left: 1280, top: 468, opacity: 0.35 + mcpQuery * 0.65 }}>
            <BrandChip name="mcp" label="MCP · Vertical" size={22} tone="amber" />
          </div>

          {/* Internal MCP Tools */}
          <div
            style={{
              position: "absolute",
              left: 1055,
              top: 594,
              width: 260,
              ...slideUpStyle(frame, fps, stagger(b4.start + 14, 0), 14),
            }}
          >
            <NodeBox title="Billing DB" subtitle="SQL via MCP" tone="amber" compact glow={mcpQuery > 0.4}>
              <div style={{ marginTop: 10 }}>
                <BrandChip name="postgres" label="PostgreSQL" size={18} tone="amber" />
              </div>
            </NodeBox>
          </div>

          <div
            style={{
              position: "absolute",
              left: 1385,
              top: 594,
              width: 260,
              ...slideUpStyle(frame, fps, stagger(b4.start + 14, 1), 14),
            }}
          >
            <NodeBox title="Receipt Vault" subtitle="Signed PDFs" tone="amber" compact glow={mcpQuery > 0.4}>
              <div style={{ marginTop: 10 }}>
                <Pill tone="amber" size="sm">
                  <FileCheck2 size={15} /> Storage MCP
                </Pill>
              </div>
            </NodeBox>
          </div>

          {/* Bottom synthesis note */}
          <div
            style={{
              position: "absolute",
              left: 80,
              bottom: 66,
              width: 820,
              opacity: fadeIn(frame, summaryCue - 12, 16),
            }}
          >
            <CheckRow
              label="Zero internal tools exposed across the wire"
              detail="Orchestrator receives a clean emerald verified summary"
              status="A2A + MCP"
              tone="emerald"
              active={returnArt > 0.5}
            />
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
