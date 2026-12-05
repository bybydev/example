import React from "react";
import { BookOpen, Boxes, Cpu, FileCheck2, ShieldCheck, Wrench } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CheckRow, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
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
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const EcosystemMapChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p13 = clips[0];
  const p14 = clips[1];
  const p15 = clips[2];
  const p16 = clips[3];

  const b13 = clipRange(p13, chapter.startFrame, 0, 780);
  const b14 = clipRange(p14, chapter.startFrame, b13.end, 880);
  const b15 = clipRange(p15, chapter.startFrame, b14.end, 820);
  const b16 = clipRange(p16, chapter.startFrame, b15.end, 780);

  const w13 = sceneWindow(frame, b13.start, b13.end);
  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end);
  const w16 = sceneWindow(frame, b16.start, b16.end, { keepAtEnd: true });

  // Beat 13 cues
  const serversCue = cueFrame(p13, "servers", 160, chapter.startFrame);
  const rulesCue = cueFrame(p13, "rules", 210, chapter.startFrame);
  const subagentsCue = cueFrame(p13, "subagents", 270, chapter.startFrame);
  const mapCue = cueFrame(p13, "map", 630, chapter.startFrame);

  // Beat 14 cues
  const authCue = cueFrame(p14, "authenticated", 280, chapter.startFrame);
  const playbookCue = cueFrame(p14, "playbook", 440, chapter.startFrame);
  const queriesCue = cueFrame(p14, "queries", 620, chapter.startFrame);
  const rollbackCue = cueFrame(p14, "rollback", 790, chapter.startFrame);

  // Beat 15 cues
  const universalCue = cueFrame(p15, "universal", 180, chapter.startFrame);
  const quietCue = cueFrame(p15, "quiet", 400, chapter.startFrame);
  const isolatedCue = cueFrame(p15, "isolated", 640, chapter.startFrame);
  const sandboxCue = cueFrame(p15, "sandbox", 740, chapter.startFrame);

  // Beat 16 cues
  const conventionsCue = cueFrame(p16, "conventions", 220, chapter.startFrame);
  const diagnosticCue = cueFrame(p16, "diagnostic", 350, chapter.startFrame);
  const executionCue = cueFrame(p16, "execution", 470, chapter.startFrame);
  const summaryCue = cueFrame(p16, "summary", 640, chapter.startFrame);

  const pipe1 = progressBetween(frame, diagnosticCue - 6, diagnosticCue + 18);
  const pipe2 = progressBetween(frame, executionCue - 6, executionCue + 18);
  const pipe3 = progressBetween(frame, summaryCue - 20, summaryCue + 8);

  return (
    <Stage chapterIndex="05" chapterTitle="Skills vs. MCP vs. Rules vs. Subagents" tone="cyan">
      {/* Beat 13 SFX */}
      <Sfx name="pop-in" from={serversCue} volume={0.28} />
      <Sfx name="pop-in" from={rulesCue} volume={0.28} />
      <Sfx name="pop-in" from={subagentsCue} volume={0.28} />
      <Sfx name="chime-positive" from={mapCue} durationInFrames={46} volume={0.32} />

      {/* Beat 14 SFX */}
      <Sfx name="magnetic-snap" from={authCue} volume={0.32} />
      <Sfx name="magnetic-snap" from={playbookCue} volume={0.34} />
      <Sfx name="data-blip" from={queriesCue} volume={0.3} />
      <Sfx name="success-ding" from={rollbackCue} durationInFrames={36} volume={0.32} />

      {/* Beat 15 SFX */}
      <Sfx name="pop-in" from={universalCue} volume={0.3} />
      <Sfx name="toggle-on" from={quietCue} durationInFrames={32} volume={0.28} />
      <Sfx name="slide" from={isolatedCue} durationInFrames={30} volume={0.28} />
      <Sfx name="chime-positive" from={sandboxCue} durationInFrames={44} volume={0.32} />

      {/* Beat 16 SFX */}
      <Sfx name="click-subtle" from={conventionsCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={diagnosticCue} volume={0.32} />
      <Sfx name="data-blip" from={executionCue} volume={0.3} />
      <Sfx name="success-ding" from={summaryCue} durationInFrames={38} volume={0.32} />

      {/* BEAT 13: 2x2 Architecture Quadrant Map */}
      <SceneBeat window={w13}>
        <div style={{ position: "relative", width: "100%", height: 820 }}>
          {/* Crosshair Axes */}
          <svg
            width={1760}
            height={820}
            viewBox="0 0 1760 820"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            <line x1={880} y1={52} x2={880} y2={768} stroke="rgba(255,255,255,0.22)" strokeWidth={2} strokeDasharray="8 8" />
            <line x1={60} y1={410} x2={1700} y2={410} stroke="rgba(255,255,255,0.22)" strokeWidth={2} strokeDasharray="8 8" />
            <text x={880} y={32} textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize={18} fontWeight={800}>
              ▲ ALWAYS LOADED
            </text>
            <text x={880} y={804} textAnchor="middle" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize={18} fontWeight={800}>
              ▼ ON DEMAND
            </text>
            <text x={44} y={396} fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={17} fontWeight={700}>
              ◀ KNOWLEDGE &amp; WORKFLOW
            </text>
            <text x={1716} y={396} textAnchor="end" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={17} fontWeight={700}>
              TOOLS &amp; ISOLATED EXECUTION ▶
            </text>
          </svg>

          {/* 4 Quadrants */}
          <div
            style={{
              position: "absolute",
              inset: "68px 68px 68px 68px",
              display: "grid",
              gridTemplateColumns: "1fr 1fr",
              gridTemplateRows: "1fr 1fr",
              gap: 88,
            }}
          >
            {/* Top-Left: Always-On Rules */}
            <div style={slideUpStyle(frame, fps, b13.start + 4, 16)}>
              <NodeBox
                tag="ALWAYS ON · UNIVERSAL"
                title="Always-On Rules (AGENTS.md)"
                subtitle="Small repo-wide truths needed on every turn: build commands, code style, guardrails."
                tone="amber"
                glow={frame >= rulesCue}
                dim={frame < rulesCue}
                style={{ height: "100%", display: "flex", flexDirection: "column", justifyContent: "center" }}
              />
            </div>

            {/* Top-Right: MCP Servers */}
            <div style={slideUpStyle(frame, fps, b13.start + 8, 16)}>
              <NodeBox
                tag="LIVE PROTOCOL · EXTERNAL HANDS"
                title="MCP Servers"
                subtitle="Authenticated live connections to Postgres, GitHub, Slack, and external APIs."
                tone="emerald"
                glow={frame >= serversCue}
                dim={frame < serversCue}
                style={{ height: "100%", display: "flex", flexDirection: "column", justifyContent: "center" }}
              >
                <div style={{ marginTop: 14, display: "flex", gap: 10 }}>
                  <BrandChip name="mcp" size={20} tone="emerald" />
                  <BrandChip name="postgres" size={20} />
                  <BrandChip name="github" size={20} />
                </div>
              </NodeBox>
            </div>

            {/* Bottom-Left: Agent Skills */}
            <div style={slideUpStyle(frame, fps, b13.start + 12, 16)}>
              <NodeBox
                tag="ON DEMAND · PLAYBOOK + SCRIPTS"
                title="Agent Skills (SKILL.md)"
                subtitle="Specialized repeatable procedures, validators, and templates loaded only when relevant."
                tone="cyan"
                glow={frame >= mapCue}
                style={{
                  height: "100%",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "center",
                  borderWidth: frame >= mapCue ? 3 : 1.5,
                }}
              >
                <div style={{ marginTop: 14 }}>
                  <Pill tone="cyan" size="sm">
                    PROGRESSIVE DISCLOSURE
                  </Pill>
                </div>
              </NodeBox>
            </div>

            {/* Bottom-Right: Subagents */}
            <div style={slideUpStyle(frame, fps, b13.start + 16, 16)}>
              <NodeBox
                tag="ON DEMAND · FRESH WINDOW"
                title="Subagents"
                subtitle="Isolated context windows for heavy codebase search, parallel work, or verification."
                tone="rose"
                glow={frame >= subagentsCue}
                dim={frame < subagentsCue}
                style={{ height: "100%", display: "flex", flexDirection: "column", justifyContent: "center" }}
              />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 14: MCP = Hands vs. Skills = Playbook */}
      <SceneBeat window={w14}>
        <div style={{ display: "flex", flexDirection: "column", gap: 36 }}>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 44 }}>
            {/* Left: MCP = Hands */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= authCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                borderRadius: 28,
                padding: "34px 36px",
                boxShadow: frame >= authCue ? `0 0 44px ${TOKENS.colors.accentWarmGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 24,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <Wrench size={34} color={TOKENS.colors.accentWarm} />
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700 }}>
                    MCP = Hands
                  </span>
                </div>
                <BrandLogo name="mcp" size={38} badge tone="amber" />
              </div>

              <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                Client-server protocol exposing authenticated tools &amp; live data sources.
              </div>

              <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
                <BrandChip name="postgres" size={22} tone={frame >= queriesCue ? "amber" : "neutral"} />
                <BrandChip name="github" size={22} />
                <Pill tone="amber" size="md">
                  Slack API
                </Pill>
              </div>

              <div
                style={{
                  marginTop: 6,
                  padding: "16px 20px",
                  borderRadius: 16,
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  border: `1.5px solid ${
                    frame >= queriesCue ? TOKENS.colors.accentWarm : TOKENS.colors.border
                  }`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 20,
                  color: TOKENS.colors.accentWarm,
                }}
              >
                postgres.query(&quot;ALTER TABLE orders ...&quot;)
              </div>
            </div>

            {/* Right: Skill = Playbook */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= playbookCue ? TOKENS.colors.accent : TOKENS.colors.border
                }`,
                borderRadius: 28,
                padding: "34px 36px",
                boxShadow: frame >= playbookCue ? `0 0 44px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 20,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <BookOpen size={34} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700 }}>
                    Skill = Playbook
                  </span>
                </div>
                <Pill tone="cyan" size="sm">
                  safe-migration/SKILL.md
                </Pill>
              </div>

              <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                Encodes your team&apos;s safe operating discipline on top of those tools.
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                <CheckRow
                  label="1. Enforce lock_timeout guard"
                  status="REQUIRED"
                  tone="emerald"
                  active={frame >= rollbackCue - 40}
                />
                <CheckRow
                  label="2. Test staging preview first"
                  status="VERIFIED"
                  tone="emerald"
                  active={frame >= rollbackCue - 18}
                />
                <CheckRow
                  label="3. Write rollback SQL plan"
                  status="READY"
                  tone="emerald"
                  active={frame >= rollbackCue}
                />
              </div>
            </div>
          </div>

          {/* Bottom Synthesis Bridge */}
          <div
            style={{
              alignSelf: "center",
              padding: "18px 36px",
              borderRadius: 999,
              backgroundColor: TONE_STYLES.emerald.bg,
              border: `2px solid ${TOKENS.colors.accentEmerald}`,
              boxShadow: `0 0 36px ${TOKENS.colors.accentEmeraldGlow}`,
              fontFamily: TOKENS.fonts.display,
              fontSize: 30,
              fontWeight: 700,
              color: TOKENS.colors.textPrimary,
              opacity: fadeIn(frame, rollbackCue, 14),
            }}
          >
            <span style={{ color: TOKENS.colors.accentWarm }}>MCP</span> provides capability{" "}
            <span style={{ color: TOKENS.colors.textMuted }}>·</span>{" "}
            <span style={{ color: TOKENS.colors.accent }}>Skills</span> provide judgment
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 15: Rules vs. Skills vs. Subagents Decision Swimlanes */}
      <SceneBeat window={w15}>
        <div style={{ display: "flex", flexDirection: "column", gap: 28 }}>
          {[
            {
              title: "Always-On Rules (AGENTS.md)",
              trigger: "EVERY TURN",
              budget: "< 100 lines",
              desc: "Universal repo truths needed on almost every prompt: test command, TypeScript strictness.",
              tone: "amber" as const,
              icon: <FileCheck2 size={34} color={TOKENS.colors.accentWarm} />,
              active: frame >= universalCue,
              extra: null,
            },
            {
              title: "Agent Skills (SKILL.md)",
              trigger: "ON TASK MATCH",
              budget: "~80 tok idle",
              desc: "Specialized, repeatable multi-step workflows that stay completely quiet until relevant.",
              tone: "cyan" as const,
              icon: <Boxes size={34} color={TOKENS.colors.accent} />,
              active: frame >= quietCue,
              extra: null,
            },
            {
              title: "Subagents",
              trigger: "ISOLATED / PARALLEL",
              budget: "Fresh context window",
              desc: "Heavy codebase exploration, parallel audits, or verification without polluting the main thread.",
              tone: "emerald" as const,
              icon: <Cpu size={34} color={TOKENS.colors.accentEmerald} />,
              active: frame >= isolatedCue,
              extra:
                frame >= sandboxCue ? (
                  <Pill tone="cyan" size="sm">
                    + Can load its own SKILL.md inside sandbox!
                  </Pill>
                ) : null,
            },
          ].map((lane) => {
            const t = TONE_STYLES[lane.tone];
            return (
              <div
                key={lane.title}
                style={{
                  display: "grid",
                  gridTemplateColumns: "84px 1.25fr 0.75fr",
                  alignItems: "center",
                  gap: 24,
                  padding: "30px 34px",
                  borderRadius: 26,
                  backgroundColor: lane.active ? TOKENS.colors.surface : "rgba(28,40,66,0.45)",
                  border: `2px solid ${lane.active ? t.main : TOKENS.colors.border}`,
                  boxShadow: lane.active ? `0 0 38px ${t.glow}` : "none",
                  opacity: lane.active ? 1 : 0.42,
                }}
              >
                <div
                  style={{
                    width: 68,
                    height: 68,
                    borderRadius: 18,
                    backgroundColor: t.bg,
                    border: `1.5px solid ${t.border}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  {lane.icon}
                </div>

                <div>
                  <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 32,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      {lane.title}
                    </span>
                    {lane.extra}
                  </div>
                  <div
                    style={{
                      fontSize: 21,
                      color: TOKENS.colors.textSecondary,
                      marginTop: 8,
                      lineHeight: 1.4,
                    }}
                  >
                    {lane.desc}
                  </div>
                </div>

                <div
                  style={{
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "flex-end",
                    gap: 10,
                  }}
                >
                  <Pill tone={lane.tone} size="md">
                    {lane.trigger}
                  </Pill>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    Budget: {lane.budget}
                  </span>
                </div>
              </div>
            );
          })}
        </div>
      </SceneBeat>

      {/* BEAT 16: Composing All Four Layers in Production (keepAtEnd) */}
      <SceneBeat window={w16}>
        <div style={{ display: "flex", flexDirection: "column", gap: 38 }}>
          {/* Top Rail: AGENTS.md always active subtly */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              padding: "16px 28px",
              borderRadius: 18,
              backgroundColor:
                frame >= conventionsCue ? TONE_STYLES.amber.bg : "rgba(255,255,255,0.03)",
              border: `1.5px solid ${
                frame >= conventionsCue ? TOKENS.colors.accentWarm : TOKENS.colors.border
              }`,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <Pill tone="amber" size="sm">
                LAYER 1 · AGENTS.md
              </Pill>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textPrimary }}>
                Global repo conventions active across entire task
              </span>
            </div>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.accentWarm }}>
              Task: &quot;Fix slow checkout query &amp; open PR&quot;
            </span>
          </div>

          {/* 3-Stage Main Pipeline */}
          <div style={{ position: "relative", height: 470 }}>
            <svg
              width={1760}
              height={470}
              viewBox="0 0 1760 470"
              style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
            >
              <SvgLink x1={525} y1={225} x2={615} y2={225} progress={pipe1} tone="cyan" strokeWidth={4} arrow />
              <SvgPacket
                x1={525}
                y1={225}
                x2={615}
                y2={225}
                progress={frame >= diagnosticCue ? pulse(frame, diagnosticCue, 54) : 0}
                tone="cyan"
              />
              <SvgLink x1={1145} y1={225} x2={1235} y2={225} progress={pipe2} tone="emerald" strokeWidth={4} arrow />
              <SvgPacket
                x1={1145}
                y1={225}
                x2={1235}
                y2={225}
                progress={frame >= executionCue ? pulse(frame, executionCue, 54) : 0}
                tone="emerald"
              />
              {/* Return summary arc indicator along bottom */}
              <SvgLink
                x1={1490}
                y1={420}
                x2={280}
                y2={420}
                progress={pipe3}
                tone="emerald"
                strokeWidth={3.5}
                dashed
                arrow
              />
            </svg>

            <div
              style={{
                display: "grid",
                gridTemplateColumns: "520px 95px 520px 95px 520px",
                alignItems: "center",
                height: 400,
              }}
            >
              <NodeBox
                tag="LAYER 2 · AGENT SKILL"
                title="sql-tuning/SKILL.md"
                subtitle="Activates diagnostic checklist: inspect plan, verify index selectivity, draft migration."
                tone="cyan"
                glow={frame >= diagnosticCue}
                style={{ minHeight: 270, display: "flex", flexDirection: "column", justifyContent: "center" }}
              >
                <div style={{ marginTop: 14 }}>
                  <Pill tone="cyan" size="sm">
                    PLAYBOOK ACTIVE
                  </Pill>
                </div>
              </NodeBox>

              <div />

              <NodeBox
                tag="LAYER 3 · MCP SERVER"
                title="Postgres MCP"
                subtitle="Executes EXPLAIN ANALYZE against staging DB and streams index telemetry."
                tone="amber"
                glow={frame >= executionCue}
                style={{ minHeight: 270, display: "flex", flexDirection: "column", justifyContent: "center" }}
              >
                <div style={{ marginTop: 14, display: "flex", gap: 10 }}>
                  <BrandChip name="mcp" size={20} tone="amber" />
                  <BrandChip name="postgres" size={20} />
                </div>
              </NodeBox>

              <div />

              <NodeBox
                tag="LAYER 4 · ISOLATED SUBAGENT"
                title="Verifier Subagent"
                subtitle="Spins up clean context window, runs full test suite, returns compact result."
                tone="emerald"
                glow={frame >= summaryCue}
                style={{ minHeight: 270, display: "flex", flexDirection: "column", justifyContent: "center" }}
              >
                <div style={{ marginTop: 14, display: "flex", alignItems: "center", gap: 10 }}>
                  <ShieldCheck size={24} color={TOKENS.colors.accentEmerald} />
                  <Pill tone="emerald" size="sm">
                    ✓ 48/48 tests passed
                  </Pill>
                </div>
              </NodeBox>
            </div>

            {frame >= summaryCue ? (
              <div
                style={{
                  position: "absolute",
                  bottom: 6,
                  left: "50%",
                  transform: "translateX(-50%)",
                  padding: "6px 18px",
                  borderRadius: 999,
                  backgroundColor: TOKENS.colors.background,
                  border: `1.5px solid ${TOKENS.colors.accentEmerald}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                CLEAN SUMMARY RETURNED → MAIN THREAD STAYS SHARP
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
