import React from "react";
import { BellRing, Cpu, Laptop, Puzzle, Radio } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const CommunicationChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p11, p12, p13] = clips;
  const b11 = clipRange(p11, chapter.startFrame, 0, 820);
  const b12 = clipRange(p12, chapter.startFrame, b11.end, 760);
  const b13 = clipRange(p13, chapter.startFrame, b12.end, 780);

  // Beat 11 cues (P11)
  const plumbingCue = cueFrame(p11, "plumbing", 170, chapter.startFrame);
  const roundCue = cueFrame(p11, "round", 430, chapter.startFrame);
  const lookupCue = cueFrame(p11, "lookup", 650, chapter.startFrame);

  // Beat 12 cues (P12)
  const spinnerCue = cueFrame(p12, "spinner", 180, chapter.startFrame);
  const channelCue = cueFrame(p12, "channel", 360, chapter.startFrame);
  const chunksCue = cueFrame(p12, "chunks", 520, chapter.startFrame);
  const smoothlyCue = cueFrame(p12, "smoothly", 660, chapter.startFrame);

  // Beat 13 cues (P13)
  const laptopCue = cueFrame(p13, "laptop", 160, chapter.startFrame);
  const callbackCue = cueFrame(p13, "callback", 460, chapter.startFrame);
  const binaryCue = cueFrame(p13, "binary", 610, chapter.startFrame);
  const extensionsCue = cueFrame(p13, "extensions", 700, chapter.startFrame);

  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end);
  const w13 = sceneWindow(frame, b13.start, b13.end, { keepAtEnd: true });

  const sendPkt = progressBetween(frame, roundCue - 20, roundCue + 18);
  const pollPkt = progressBetween(frame, lookupCue - 8, lookupCue + 32);

  const sseOpen = progressBetween(frame, channelCue, channelCue + 26);
  const c1 = progressBetween(frame, chunksCue, chunksCue + 22);
  const c2 = progressBetween(frame, chunksCue + 18, chunksCue + 40);
  const c3 = progressBetween(frame, chunksCue + 36, chunksCue + 58);
  const sseDone = frame >= smoothlyCue;

  const webhookPkt = progressBetween(frame, callbackCue, callbackCue + 34);

  const rpcLines: CodeLine[] = [
    { text: "POST /a2a HTTP/1.1", tone: "cyan", highlight: frame >= plumbingCue && frame < lookupCue },
    { text: "Content-Type: application/json", tone: "neutral" },
    { text: "{", tone: "neutral" },
    { text: '  "jsonrpc": "2.0",', tone: "cyan" },
    { text: '  "id": "req-101",', tone: "neutral" },
    {
      text: frame >= lookupCue ? '  "method": "tasks/get",' : '  "method": "message/send",',
      tone: frame >= lookupCue ? "emerald" : "amber",
      highlight: true,
    },
    { text: '  "params": {', tone: "neutral" },
    {
      text: frame >= lookupCue ? '    "id": "task_8f2a"' : '    "message": {',
      tone: frame >= lookupCue ? "emerald" : "neutral",
    },
    ...(frame >= lookupCue
      ? []
      : [
          { text: '      "role": "user",', tone: "cyan" as const },
          { text: '      "parts": [{ "kind": "text", "text": "..." }]', tone: "cyan" as const },
          { text: "    }", tone: "neutral" as const },
        ]),
    { text: "  }", tone: "neutral" },
    { text: "}", tone: "neutral" },
  ];

  return (
    <Stage chapterIndex="05" chapterTitle="Async Communication" tone="cyan">
      {/* Beat 11 SFX */}
      <Sfx name="pop-in" from={plumbingCue} volume={0.28} />
      <Sfx name="data-blip" from={roundCue} volume={0.28} />
      <Sfx name="success-ding" from={lookupCue} durationInFrames={34} volume={0.28} />

      {/* Beat 12 SFX */}
      <Sfx name="clock-tick" from={spinnerCue} durationInFrames={28} volume={0.2} />
      <Sfx name="power-up" from={channelCue} durationInFrames={36} volume={0.25} />
      <Sfx name="tick-digital" from={chunksCue} volume={0.26} />
      <Sfx name="tick-digital" from={chunksCue + 18} volume={0.26} />
      <Sfx name="tick-digital" from={chunksCue + 36} volume={0.26} />
      <Sfx name="chime-positive" from={smoothlyCue} durationInFrames={36} volume={0.28} />

      {/* Beat 13 SFX */}
      <Sfx name="toggle-off" from={laptopCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={callbackCue} volume={0.3} />
      <Sfx name="pop-in" from={binaryCue} volume={0.28} />
      <Sfx name="click-subtle" from={extensionsCue} volume={0.28} />

      {/* BEAT 11: Split Wire Sequence + JSON-RPC 2.0 Payload (No SectionTitle) */}
      <SceneBeat window={w11}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            gap: 48,
            width: 1680,
            margin: "0 auto",
            alignItems: "center",
          }}
        >
          {/* Left: Sequence diagram */}
          <div style={{ position: "relative", height: 640 }}>
            <svg width={790} height={640} viewBox="0 0 790 640" style={{ position: "absolute", inset: 0 }}>
              {/* Vertical lifelines */}
              <line x1={150} y1={110} x2={150} y2={600} stroke={TOKENS.colors.borderStrong} strokeWidth={2.5} strokeDasharray="8 8" />
              <line x1={640} y1={110} x2={640} y2={600} stroke={TOKENS.colors.borderStrong} strokeWidth={2.5} strokeDasharray="8 8" />

              {/* 1. message/send */}
              <SvgLink x1={155} y1={210} x2={635} y2={210} progress={0.25 + sendPkt * 0.75} tone="cyan" strokeWidth={4.5} arrow />
              <SvgPacket x1={155} y1={210} x2={635} y2={210} progress={sendPkt} tone="cyan" radius={9} />

              {/* 2. Response / working handle */}
              <SvgLink x1={635} y1={310} x2={155} y2={310} progress={sendPkt} tone="amber" strokeWidth={4} arrow />

              {/* 3. tasks/get poll */}
              <SvgLink x1={155} y1={440} x2={635} y2={440} progress={pollPkt} tone="cyan" strokeWidth={4} dashed arrow />
              <SvgPacket x1={155} y1={440} x2={635} y2={440} progress={pollPkt} tone="cyan" radius={9} />

              {/* 4. completed task + artifacts */}
              <SvgLink x1={635} y1={540} x2={155} y2={540} progress={progressBetween(frame, lookupCue + 12, lookupCue + 40)} tone="emerald" strokeWidth={4.5} arrow />
            </svg>

            <div style={{ position: "absolute", left: 30, top: 20, width: 240 }}>
              <NodeBox title="Client Agent" tone="cyan" compact />
            </div>
            <div style={{ position: "absolute", left: 520, top: 20, width: 240 }}>
              <NodeBox title="A2A Server" tone="emerald" compact />
            </div>

            <div style={{ position: "absolute", left: 280, top: 162 }}>
              <Pill tone="cyan" size="sm">1. message/send (HTTPS)</Pill>
            </div>
            <div style={{ position: "absolute", left: 268, top: 262, opacity: 0.35 + sendPkt * 0.65 }}>
              <Pill tone="amber" size="sm">2. working handle (taskId)</Pill>
            </div>
            <div style={{ position: "absolute", left: 282, top: 392, opacity: frame >= lookupCue ? 1 : 0.25 }}>
              <Pill tone="cyan" size="sm">3. tasks/get(task_8f2a)</Pill>
            </div>
            <div style={{ position: "absolute", left: 256, top: 492, opacity: fadeIn(frame, lookupCue + 14, 14) }}>
              <Pill tone="emerald" size="sm">4. completed + Artifacts[]</Pill>
            </div>
          </div>

          {/* Right: JSON-RPC CodePanel */}
          <div style={slideUpStyle(frame, fps, b11.start + 6, 16)}>
            <CodePanel
              title="HTTP / JSON-RPC 2.0"
              badge={frame >= lookupCue ? "POLLING" : "SYNC SEND"}
              tone={frame >= lookupCue ? "emerald" : "cyan"}
              lines={rpcLines}
              fontSize={22}
            />
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 12: Full-Canvas Live SSE Streaming Waterfall (No SectionTitle) */}
      <SceneBeat window={w12}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.95fr 1.15fr",
            gap: 48,
            width: 1680,
            margin: "0 auto",
            alignItems: "center",
          }}
        >
          {/* Left: Live User-Facing UI Preview */}
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${sseDone ? TOKENS.colors.accentEmerald : sseOpen > 0.3 ? TOKENS.colors.accent : TOKENS.colors.borderStrong}`,
              borderRadius: 26,
              padding: "30px 34px",
              boxShadow: sseOpen > 0.3 ? `0 0 40px ${TOKENS.colors.accentGlow}` : "none",
              minHeight: 540,
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
            }}
          >
            <div>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 24 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Radio size={26} color={sseOpen > 0.3 ? TOKENS.colors.accent : TOKENS.colors.accentWarm} />
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                    Client Live Stream UI
                  </span>
                </div>
                <Pill tone={sseDone ? "emerald" : sseOpen > 0.3 ? "cyan" : "amber"} size="sm">
                  {sseDone ? "STREAM CLOSED" : sseOpen > 0.3 ? "SSE OPEN" : "WAITING..."}
                </Pill>
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 16, fontFamily: TOKENS.fonts.mono, fontSize: 19 }}>
                <div style={{ color: TOKENS.colors.accent, opacity: sseOpen > 0.2 ? 1 : 0.2 }}>
                  ● Status: working — parsing Q4 vendor ledger...
                </div>
                <div style={{ color: TOKENS.colors.textPrimary, opacity: c1 }}>
                  ▸ Chunk 1: Verified 48/50 line items ($142,800)
                </div>
                <div style={{ color: TOKENS.colors.textPrimary, opacity: c2 }}>
                  ▸ Chunk 2: Flagged 2 duplicate shipping charges
                </div>
                <div style={{ color: TOKENS.colors.textPrimary, opacity: c3 }}>
                  ▸ Chunk 3: Generated signed reconciliation table
                </div>
                <div
                  style={{
                    marginTop: 10,
                    padding: "14px 18px",
                    borderRadius: 14,
                    backgroundColor: TONE_STYLES.emerald.bg,
                    border: `1.5px solid ${TOKENS.colors.accentEmerald}`,
                    color: TOKENS.colors.accentEmerald,
                    fontWeight: 700,
                    opacity: fadeIn(frame, smoothlyCue, 12),
                  }}
                >
                  ✓ Status: completed (final: true)
                </div>
              </div>
            </div>

            <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
              Zero frozen spinners — live tokens & milestones over plain HTTP SSE.
            </div>
          </div>

          {/* Right: SSE Event Waterfall */}
          <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 4 }}>
              <Pill tone="cyan" size="md">method: "message/stream"</Pill>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textSecondary }}>
                Content-Type: text/event-stream
              </span>
            </div>

            {[
              {
                evt: "TaskStatusUpdateEvent",
                payload: '{ "state": "working", "message": "Scanning ledger" }',
                tone: "cyan" as const,
                vis: sseOpen,
              },
              {
                evt: "TaskArtifactUpdateEvent #1",
                payload: '{ "artifactId": "rep_1", "append": false, "parts": [...] }',
                tone: "cyan" as const,
                vis: c1,
              },
              {
                evt: "TaskArtifactUpdateEvent #2",
                payload: '{ "artifactId": "rep_1", "append": true, "parts": [...] }',
                tone: "cyan" as const,
                vis: c2,
              },
              {
                evt: "TaskArtifactUpdateEvent #3",
                payload: '{ "artifactId": "rep_1", "lastChunk": true }',
                tone: "emerald" as const,
                vis: c3,
              },
              {
                evt: "TaskStatusUpdateEvent (final)",
                payload: '{ "state": "completed", "final": true }',
                tone: "emerald" as const,
                vis: fadeIn(frame, smoothlyCue, 12),
              },
            ].map((row) => {
              const t = TONE_STYLES[row.tone];
              return (
                <div
                  key={row.evt}
                  style={{
                    padding: "16px 22px",
                    borderRadius: 16,
                    backgroundColor: row.vis > 0.2 ? t.bg : "rgba(255,255,255,0.03)",
                    border: `1.5px solid ${row.vis > 0.2 ? t.border : TOKENS.colors.border}`,
                    opacity: 0.22 + row.vis * 0.78,
                  }}
                >
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: t.main }}>
                    data: {row.evt}
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                    {row.payload}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 13: Spacious 3-Lane Showcase — Push Webhooks, gRPC & Extensions (Keep at End) */}
      <SceneBeat window={w13}>
        <div style={slideUpStyle(frame, fps, b13.start + 2, 14)}>
          <SectionTitle title="Beyond Streaming: Push, gRPC & Extensions" tone="cyan" align="center" style={{ marginBottom: 36 }} />
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 26, width: 1640, margin: "0 auto" }}>
          {/* Lane 1: Webhook Push */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 22,
              backgroundColor: frame >= callbackCue ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
              border: `2px solid ${frame >= callbackCue ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong}`,
              display: "grid",
              gridTemplateColumns: "0.9fr 1.1fr",
              gap: 32,
              alignItems: "center",
            }}
          >
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 8 }}>
                <BellRing size={28} color={TOKENS.colors.accentEmerald} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                  Signed Push Webhooks
                </span>
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                For hour-long research or compliance runs after the user closes their laptop.
              </div>
            </div>

            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 16 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10, opacity: frame >= laptopCue && frame < callbackCue ? 0.45 : 1 }}>
                <Laptop size={28} color={TOKENS.colors.textSecondary} />
                <Pill tone={frame >= callbackCue ? "emerald" : "amber"} size="sm">
                  {frame >= callbackCue ? "CALLBACK RECEIVED" : "CLIENT OFFLINE"}
                </Pill>
              </div>
              <svg width={260} height={44} viewBox="0 0 260 44">
                <SvgLink x1={250} y1={22} x2={12} y2={22} progress={0.2 + webhookPkt * 0.8} tone="emerald" strokeWidth={4} arrow />
                <SvgPacket x1={250} y1={22} x2={12} y2={22} progress={webhookPkt} tone="emerald" radius={8} />
              </svg>
              <Pill tone="cyan" size="sm">POST /webhook (signed)</Pill>
            </div>
          </div>

          {/* Lane 2: gRPC / Protobuf Binary Transport */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 22,
              backgroundColor: frame >= binaryCue ? TONE_STYLES.cyan.bg : TOKENS.colors.surface,
              border: `2px solid ${frame >= binaryCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
              opacity: frame >= binaryCue ? 1 : 0.4,
              display: "grid",
              gridTemplateColumns: "0.9fr 1.1fr",
              gap: 32,
              alignItems: "center",
            }}
          >
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 8 }}>
                <Cpu size={28} color={TOKENS.colors.accent} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                  Multi-Transport + gRPC Binding
                </span>
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                Same task & card semantics over JSON-RPC, HTTP REST, or strongly-typed Protobuf gRPC.
              </div>
            </div>

            <div style={{ display: "flex", gap: 14, flexWrap: "wrap", justifyContent: "flex-end" }}>
              <Pill tone="neutral" size="md">JSON-RPC 2.0</Pill>
              <Pill tone="neutral" size="md">HTTP + REST</Pill>
              <Pill tone="cyan" size="md">gRPC · SendStreamingMessage</Pill>
            </div>
          </div>

          {/* Lane 3: Protocol Extensions */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 22,
              backgroundColor: frame >= extensionsCue ? TONE_STYLES.amber.bg : TOKENS.colors.surface,
              border: `2px solid ${frame >= extensionsCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
              opacity: frame >= extensionsCue ? 1 : 0.4,
              display: "grid",
              gridTemplateColumns: "0.9fr 1.1fr",
              gap: 32,
              alignItems: "center",
            }}
          >
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 8 }}>
                <Puzzle size={28} color={TOKENS.colors.accentWarm} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                  Modular Protocol Extensions
                </span>
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                Declare versioned domain extensions cleanly inside the Agent Card without forking core A2A.
              </div>
            </div>

            <div style={{ display: "flex", gap: 12, justifyContent: "flex-end" }}>
              <Pill tone="amber" size="md">extensions: ["uri:corp/audit-v1"]</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
