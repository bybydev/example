import React from "react";
import {
  Archive,
  Clock,
  FileJson,
  FileText,
  MessageSquare,
  Paperclip,
  XOctagon,
} from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { MeterBar, Pill, SceneBeat } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const CorePrimitivesChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p8, p9, p10] = clips;
  const b8 = clipRange(p8, chapter.startFrame, 0, 860);
  const b9 = clipRange(p9, chapter.startFrame, b8.end, 850);
  const b10 = clipRange(p10, chapter.startFrame, b9.end, 860);

  // Beat 8 cues (P8)
  const msCue = cueFrame(p8, "milliseconds", 160, chapter.startFrame);
  const hoursCue = cueFrame(p8, "hours", 420, chapter.startFrame);
  const durableCue = cueFrame(p8, "durable", 620, chapter.startFrame);

  // Beat 9 cues (P9)
  const submittedCue = cueFrame(p9, "submitted", 160, chapter.startFrame);
  const workingCue = cueFrame(p9, "working", 240, chapter.startFrame);
  const ambiguousCue = cueFrame(p9, "ambiguous", 400, chapter.startFrame);
  const answeredCue = cueFrame(p9, "answered", 580, chapter.startFrame);
  const completedCue = cueFrame(p9, "completed", 720, chapter.startFrame);

  // Beat 10 cues (P10)
  const dialogueCue = cueFrame(p10, "dialogue", 190, chapter.startFrame);
  const typedCue = cueFrame(p10, "typed", 410, chapter.startFrame);
  const deliverableCue = cueFrame(p10, "deliverable", 640, chapter.startFrame);

  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end);
  const w10 = sceneWindow(frame, b10.start, b10.end, { keepAtEnd: true });

  // Beat 8 motion
  const rpcPct =
    frame < hoursCue
      ? progressBetween(frame, msCue, msCue + 24) * 35
      : 35 + progressBetween(frame, hoursCue - 30, hoursCue + 12) * 65;
  const timedOut = frame >= hoursCue + 10;
  const durableActive = frame >= durableCue;

  // Beat 9 state machine packets
  const pSubToWork = progressBetween(frame, workingCue - 12, workingCue + 24);
  const pWorkToInput = progressBetween(frame, ambiguousCue, ambiguousCue + 30);
  const pInputToWork = progressBetween(frame, answeredCue - 10, answeredCue + 24);
  const pWorkToDone = progressBetween(frame, completedCue - 14, completedCue + 20);

  const activeState =
    frame >= completedCue
      ? "completed"
      : frame >= answeredCue
        ? "working2"
        : frame >= ambiguousCue
          ? "input-required"
          : frame >= workingCue
            ? "working"
            : frame >= submittedCue
              ? "submitted"
              : "none";

  // Beat 10 motion
  const msgActive = frame >= dialogueCue;
  const partActive = frame >= typedCue;
  const artActive = frame >= deliverableCue;

  return (
    <Stage chapterIndex="04" chapterTitle="Core Primitives" tone="cyan">
      {/* Beat 8 SFX */}
      <Sfx name="tick-digital" from={msCue} volume={0.3} />
      <Sfx name="clock-tick" from={hoursCue - 20} durationInFrames={32} volume={0.2} />
      <Sfx name="error-buzz" from={hoursCue + 10} volume={0.28} />
      <Sfx name="chime-positive" from={durableCue} durationInFrames={38} volume={0.28} />

      {/* Beat 9 SFX */}
      <Sfx name="pop-in" from={submittedCue} volume={0.28} />
      <Sfx name="data-blip" from={workingCue} volume={0.28} />
      <Sfx name="bubble-pop" from={ambiguousCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={answeredCue} volume={0.28} />
      <Sfx name="success-ding" from={completedCue} durationInFrames={36} volume={0.32} />

      {/* Beat 10 SFX */}
      <Sfx name="pop-in" from={dialogueCue} volume={0.28} />
      <Sfx name="swish" from={typedCue} volume={0.28} />
      <Sfx name="chime-positive" from={deliverableCue} durationInFrames={38} volume={0.3} />

      {/* BEAT 8: Split Timeline Comparison — Classic RPC Timeout vs. Stateful A2A Task (No SectionTitle) */}
      <SceneBeat window={w8}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            gap: 56,
            width: 1640,
            margin: "0 auto",
          }}
        >
          {/* Top Lane: Classic Synchronous RPC */}
          <div
            style={{
              padding: "36px 40px",
              borderRadius: 26,
              backgroundColor: timedOut ? "rgba(251, 113, 133, 0.08)" : TOKENS.colors.surface,
              border: `2px solid ${timedOut ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong}`,
              ...slideUpStyle(frame, fps, b8.start + 4, 16),
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 22 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <Clock size={30} color={timedOut ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                  Classic Synchronous Request / Response
                </span>
              </div>
              {timedOut ? (
                <Pill tone="rose" size="md">
                  <XOctagon size={18} /> 504 GATEWAY TIMEOUT
                </Pill>
              ) : (
                <Pill tone="amber" size="md">ASSUMES MILLISECONDS</Pill>
              )}
            </div>

            <MeterBar
              label="Waiting on vendor research + 50 spreadsheet audits + manager approval..."
              percent={rpcPct}
              tone={timedOut ? "rose" : "amber"}
              valueLabel={timedOut ? "30.0s · FAILED" : "200ms..."}
              height={32}
            />
          </div>

          {/* Bottom Lane: Stateful A2A Task */}
          <div
            style={{
              padding: "36px 40px",
              borderRadius: 26,
              backgroundColor: durableActive ? "rgba(56, 189, 248, 0.08)" : TOKENS.colors.surface,
              border: `2px solid ${durableActive ? TOKENS.colors.accent : TOKENS.colors.border}`,
              boxShadow: durableActive ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
              opacity: durableActive ? 1 : 0.42,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 28 }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                A2A Stateful Task Primitive
              </div>
              <div style={{ display: "flex", gap: 12 }}>
                <Pill tone="cyan" size="md">taskId: "task_8f2a"</Pill>
                <Pill tone="emerald" size="md">contextId: "ctx_91"</Pill>
              </div>
            </div>

            <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 20 }}>
              {[
                { step: "01 · 00:00", title: "Submitted", desc: "Durable handle issued immediately", tone: "cyan" as const },
                { step: "02 · 00:08", title: "Working", desc: "Agent audits 50 files async", tone: "cyan" as const },
                { step: "03 · 14:20", title: "Paused / Wait", desc: "Survives network drops & approvals", tone: "amber" as const },
                { step: "04 · 42:05", title: "Resumed → Done", desc: "Clean artifact persisted by ID", tone: "emerald" as const },
              ].map((col) => {
                const t = TONE_STYLES[col.tone];
                return (
                  <div
                    key={col.title}
                    style={{
                      padding: "20px 22px",
                      borderRadius: 18,
                      backgroundColor: t.bg,
                      border: `1.5px solid ${t.border}`,
                    }}
                  >
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 700, color: t.main, marginBottom: 6 }}>
                      {col.step}
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, marginBottom: 6 }}>
                      {col.title}
                    </div>
                    <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, lineHeight: 1.35 }}>
                      {col.desc}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 9: Full-Canvas Non-Overlapping Task State Machine (No SectionTitle) */}
      <SceneBeat window={w9}>
        <div style={{ position: "relative", width: 1760, height: 880, margin: "0 auto" }}>
          <svg
            width={1760}
            height={880}
            viewBox="0 0 1760 880"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* submitted -> working */}
            <SvgLink x1={380} y1={280} x2={680} y2={280} progress={0.3 + pSubToWork * 0.7} tone="cyan" strokeWidth={4.5} arrow />
            <SvgPacket x1={380} y1={280} x2={680} y2={280} progress={pSubToWork} tone="cyan" radius={10} />

            {/* working -> input-required (RIGHT side of vertical loop, never overlaps return) */}
            <SvgLink x1={960} y1={360} x2={960} y2={600} progress={0.25 + pWorkToInput * 0.75} tone="amber" strokeWidth={4.5} arrow />
            <SvgPacket x1={960} y1={360} x2={960} y2={600} progress={pWorkToInput} tone="amber" radius={10} label="clarify?" />

            {/* input-required -> working (LEFT side of vertical loop) */}
            <SvgLink x1={760} y1={600} x2={760} y2={360} progress={0.25 + pInputToWork * 0.75} tone="cyan" strokeWidth={4.5} arrow />
            <SvgPacket x1={760} y1={600} x2={760} y2={360} progress={pInputToWork} tone="cyan" radius={10} label="answer" />

            {/* working -> 3 terminal states */}
            <SvgLink x1={1040} y1={240} x2={1350} y2={155} progress={0.3 + pWorkToDone * 0.7} tone="emerald" strokeWidth={4.5} arrow />
            <SvgLink x1={1040} y1={280} x2={1350} y2={355} progress={frame >= completedCue ? 1 : 0.3} tone="rose" strokeWidth={3.5} arrow />
            <SvgLink x1={1040} y1={315} x2={1350} y2={555} progress={frame >= completedCue ? 1 : 0.3} tone="neutral" strokeWidth={3.5} arrow />
            <SvgPacket x1={1040} y1={240} x2={1350} y2={155} progress={pWorkToDone} tone="emerald" radius={10} />
          </svg>

          {/* State: submitted */}
          <div style={{ position: "absolute", left: 80, top: 210, width: 300 }}>
            <NodeBox
              tag="INITIAL"
              title="submitted"
              subtitle="Task queued & ID created"
              tone="cyan"
              glow={activeState === "submitted"}
            />
          </div>

          {/* State: working */}
          <div style={{ position: "absolute", left: 680, top: 200, width: 360 }}>
            <NodeBox
              tag="ACTIVE EXECUTION"
              title="working"
              subtitle="Reasoning & running private tools"
              tone="cyan"
              glow={activeState === "working" || activeState === "working2"}
            />
          </div>

          {/* State: input-required (Amber multi-turn loop) */}
          <div style={{ position: "absolute", left: 660, top: 604, width: 400 }}>
            <NodeBox
              tag="MULTI-TURN PAUSE"
              title="input-required"
              subtitle="Asks caller for missing details instead of guessing"
              tone="amber"
              glow={activeState === "input-required"}
            />
          </div>

          {/* Edge labels for loop */}
          <div style={{ position: "absolute", left: 980, top: 460 }}>
            <Pill tone="amber" size="sm">needs info</Pill>
          </div>
          <div style={{ position: "absolute", left: 560, top: 460 }}>
            <Pill tone="cyan" size="sm">caller replies</Pill>
          </div>

          {/* Terminal states on right */}
          <div style={{ position: "absolute", left: 1354, top: 96, width: 320 }}>
            <NodeBox
              tag="TERMINAL · SUCCESS"
              title="completed"
              subtitle="Artifacts finalized"
              tone="emerald"
              glow={activeState === "completed"}
            />
          </div>
          <div style={{ position: "absolute", left: 1354, top: 296, width: 320 }}>
            <NodeBox
              tag="TERMINAL · ERROR"
              title="failed"
              subtitle="Unrecoverable error"
              tone="rose"
              dim={activeState !== "completed"}
            />
          </div>
          <div style={{ position: "absolute", left: 1354, top: 496, width: 320 }}>
            <NodeBox
              tag="TERMINAL · ABORTED"
              title="canceled"
              subtitle="Stopped via tasks/cancel"
              tone="neutral"
              dim={activeState !== "completed"}
            />
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 10: Full-Canvas Messages, Parts & Artifacts Anatomy (No SectionTitle, Keep at End) */}
      <SceneBeat window={w10}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.35fr 0.95fr",
            gap: 44,
            width: 1700,
            margin: "0 auto",
            alignItems: "stretch",
          }}
        >
          {/* Left: Task Container with Messages[] -> Parts[] */}
          <div
            style={{
              backgroundColor: "rgba(28, 40, 66, 0.72)",
              border: `2px solid ${TONE_STYLES.cyan.border}`,
              borderRadius: 28,
              padding: "30px 34px",
              display: "flex",
              flexDirection: "column",
              gap: 24,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accent }}>
                Task {"{ id: \"task_8f2a\" }"}
              </div>
              <Pill tone="cyan" size="sm">CONVERSATION LAYER</Pill>
            </div>

            {/* Messages[] block */}
            <div
              style={{
                padding: "22px 24px",
                borderRadius: 20,
                backgroundColor: msgActive ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                border: `1.5px solid ${msgActive ? TOKENS.colors.accent : TOKENS.colors.border}`,
                opacity: msgActive ? 1 : 0.42,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 14 }}>
                <MessageSquare size={24} color={TOKENS.colors.accent} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>
                  Messages[]
                </span>
                <Pill tone="neutral" size="sm">role: "user" | "agent"</Pill>
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: 10, fontFamily: TOKENS.fonts.mono, fontSize: 17 }}>
                <div style={{ color: TOKENS.colors.textPrimary }}>
                  <span style={{ color: TOKENS.colors.accent }}>user →</span> "Audit Q4 vendor invoice PDF"
                </div>
                <div style={{ color: TOKENS.colors.textSecondary }}>
                  <span style={{ color: TOKENS.colors.accentWarm }}>agent →</span> "Which cost center should I validate?"
                </div>
              </div>
            </div>

            {/* Parts[] 3-column fan out */}
            <div style={{ opacity: partActive ? 1 : 0.36 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.accentWarm, marginBottom: 14, letterSpacing: "0.08em" }}>
                EACH MESSAGE CONTAINS TYPED PARTS[]
              </div>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: 16 }}>
                {[
                  {
                    icon: <FileText size={26} color={TOKENS.colors.accent} />,
                    name: "TextPart",
                    sample: '"Audit Q4..."',
                    tone: "cyan" as const,
                  },
                  {
                    icon: <Paperclip size={26} color={TOKENS.colors.accentWarm} />,
                    name: "FilePart",
                    sample: "invoice.pdf / URI",
                    tone: "amber" as const,
                  },
                  {
                    icon: <FileJson size={26} color={TOKENS.colors.accentEmerald} />,
                    name: "DataPart",
                    sample: '{ "costCenter": 42 }',
                    tone: "emerald" as const,
                  },
                ].map((pt) => {
                  const t = TONE_STYLES[pt.tone];
                  return (
                    <div
                      key={pt.name}
                      style={{
                        padding: "18px 16px",
                        borderRadius: 16,
                        backgroundColor: t.bg,
                        border: `1.5px solid ${t.border}`,
                        display: "flex",
                        flexDirection: "column",
                        gap: 10,
                      }}
                    >
                      {pt.icon}
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: t.main }}>
                        {pt.name}
                      </div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
                        {pt.sample}
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>

          {/* Right: Immutable Artifacts Output Tray */}
          <div
            style={{
              backgroundColor: artActive ? "rgba(52, 211, 153, 0.08)" : TOKENS.colors.surface,
              border: `2px solid ${artActive ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
              borderRadius: 28,
              padding: "30px 34px",
              boxShadow: artActive ? `0 0 44px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              opacity: artActive ? 1 : 0.38,
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
            }}
          >
            <div>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 20 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Archive size={28} color={TOKENS.colors.accentEmerald} />
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                    Artifacts[]
                  </span>
                </div>
                <Pill tone="emerald" size="sm">IMMUTABLE OUTPUT</Pill>
              </div>

              <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, lineHeight: 1.45, marginBottom: 26 }}>
                Finished deliverables live outside chat turns so downstream pipelines archive & reuse them cleanly.
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
                {[
                  { id: "art_report_01", name: "audit_summary.json", meta: "DataPart · Verified Totals" },
                  { id: "art_chart_02", name: "variance_chart.png", meta: "FilePart · 142 KB" },
                  { id: "art_patch_03", name: "ledger_fix.diff", meta: "TextPart · Ready for PR" },
                ].map((art) => (
                  <div
                    key={art.id}
                    style={{
                      padding: "16px 20px",
                      borderRadius: 16,
                      backgroundColor: TOKENS.colors.surfaceMuted,
                      border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                    }}
                  >
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      {art.name}
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.accentEmerald, marginTop: 4 }}>
                      {art.id} · {art.meta}
                    </div>
                  </div>
                ))}
              </div>
            </div>

            <div
              style={{
                marginTop: 20,
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 34,
                fontWeight: 700,
                color: TOKENS.colors.accentEmerald,
                opacity: fadeIn(frame, deliverableCue, 14),
              }}
            >
              Chat stays transient — Artifacts stay durable!
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
