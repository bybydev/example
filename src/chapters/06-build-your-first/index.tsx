import React from "react";
import { ArrowRight, CheckCircle2, Database, Server, Terminal } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CodePanel, NodeBox } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { Pill, SceneBeat, StepperBar } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

const STEPS = [
  { label: "1. Agent Card" },
  { label: "2. Executor" },
  { label: "3. Server" },
  { label: "4. Client" },
];

export const BuildYourFirstChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p14, p15, p16, p17] = clips;
  const b14 = clipRange(p14, chapter.startFrame, 0, 740);
  const b15 = clipRange(p15, chapter.startFrame, b14.end, 760);
  const b16 = clipRange(p16, chapter.startFrame, b15.end, 720);
  const b17 = clipRange(p17, chapter.startFrame, b16.end, 700);

  // Beat 14 cues (P14)
  const declareCue = cueFrame(p14, "declare", 190, chapter.startFrame);
  const streamingCue = cueFrame(p14, "streaming", 390, chapter.startFrame);
  const contractCue = cueFrame(p14, "contract", 610, chapter.startFrame);

  // Beat 15 cues (P15)
  const bridgesCue = cueFrame(p15, "bridges", 120, chapter.startFrame);
  const queueCue = cueFrame(p15, "queue", 450, chapter.startFrame);
  const swapCue = cueFrame(p15, "swap", 620, chapter.startFrame);

  // Beat 16 cues (P16)
  const wrapperCue = cueFrame(p16, "wrapper", 120, chapter.startFrame);
  const launchCue = cueFrame(p16, "launch", 360, chapter.startFrame);
  const routeCue = cueFrame(p16, "route", 530, chapter.startFrame);
  const persistentCue = cueFrame(p16, "persistent", 660, chapter.startFrame);

  // Beat 17 cues (P17)
  const fetchesCue = cueFrame(p17, "fetches", 130, chapter.startFrame);
  const chunksCue = cueFrame(p17, "chunks", 390, chapter.startFrame);
  const sharedCue = cueFrame(p17, "shared", 600, chapter.startFrame);

  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end);
  const w16 = sceneWindow(frame, b16.start, b16.end);
  const w17 = sceneWindow(frame, b17.start, b17.end, { keepAtEnd: true });

  // Model cycling in Beat 15 after "swap"
  const swapIdx =
    frame < swapCue
      ? 0
      : Math.floor((frame - swapCue) / 28) % 3;
  const swapModels = [
    { logo: "gemini" as const, label: "Gemini" },
    { logo: "claude" as const, label: "Claude" },
    { logo: "openai" as const, label: "OpenAI" },
  ];
  const activeModel = swapModels[swapIdx];

  const cardCode: CodeLine[] = [
    { text: "from a2a.types import AgentCard, AgentCapabilities, AgentSkill", tone: "neutral" },
    { text: "", tone: "neutral" },
    { text: "card = AgentCard(", tone: "cyan", highlight: frame >= declareCue && frame < streamingCue },
    { text: '    name="PR Reviewer",', tone: "cyan" },
    { text: '    url="http://localhost:9999/",', tone: "cyan" },
    { text: "    capabilities=AgentCapabilities(streaming=True),", tone: "amber", highlight: frame >= streamingCue && frame < contractCue },
    { text: "    skills=[AgentSkill(", tone: "emerald" },
    { text: '        id="review_pr",', tone: "emerald" },
    { text: '        name="Review Pull Request",', tone: "emerald" },
    { text: '        description="Audits diffs for security & style",', tone: "emerald" },
    { text: "    )],", tone: "emerald" },
    { text: ")", tone: "cyan" },
  ];

  const execCode: CodeLine[] = [
    { text: "from a2a.server.agent_execution import AgentExecutor", tone: "neutral" },
    { text: "from a2a.utils import new_agent_text_message", tone: "neutral" },
    { text: "", tone: "neutral" },
    { text: "class ReviewerExecutor(AgentExecutor):", tone: "cyan", highlight: frame >= bridgesCue && frame < queueCue },
    { text: "    async def execute(self, context, event_queue):", tone: "cyan" },
    { text: "        prompt = context.get_user_input()", tone: "neutral" },
    { text: "        # Run ANY model, LangGraph, or Crew logic here", tone: "amber", highlight: frame >= swapCue },
    { text: "        summary = await run_my_reviewer(prompt)", tone: "amber", highlight: frame >= swapCue },
    { text: "        await event_queue.enqueue_event(", tone: "emerald", highlight: frame >= queueCue && frame < swapCue },
    { text: "            new_agent_text_message(summary)", tone: "emerald", highlight: frame >= queueCue && frame < swapCue },
    { text: "        )", tone: "emerald" },
  ];

  const serverCode: CodeLine[] = [
    { text: "import uvicorn", tone: "neutral" },
    { text: "from a2a.server.apps import A2AStarletteApplication", tone: "neutral" },
    { text: "from a2a.server.request_handlers import DefaultRequestHandler", tone: "neutral" },
    { text: "from a2a.server.tasks import InMemoryTaskStore", tone: "neutral" },
    { text: "", tone: "neutral" },
    { text: "handler = DefaultRequestHandler(", tone: "cyan", highlight: frame >= wrapperCue && frame < launchCue },
    { text: "    agent_executor=ReviewerExecutor(),", tone: "cyan" },
    { text: "    task_store=InMemoryTaskStore(),  # or PostgresTaskStore", tone: "amber", highlight: frame >= persistentCue },
    { text: ")", tone: "cyan" },
    { text: "app = A2AStarletteApplication(agent_card=card, http_handler=handler)", tone: "emerald", highlight: frame >= routeCue && frame < persistentCue },
    { text: 'uvicorn.run(app.build(), host="0.0.0.0", port=9999)', tone: "emerald", highlight: frame >= launchCue && frame < routeCue },
  ];

  const clientCode: CodeLine[] = [
    { text: "resolver = A2ACardResolver(httpx_client, base_url)", tone: "cyan", highlight: frame >= fetchesCue && frame < chunksCue },
    { text: "remote_card = await resolver.get_agent_card()", tone: "cyan", highlight: frame >= fetchesCue && frame < chunksCue },
    { text: "", tone: "neutral" },
    { text: "client = A2AClient(httpx_client, agent_card=remote_card)", tone: "neutral" },
    { text: "stream = client.send_message_streaming(request)", tone: "amber", highlight: frame >= chunksCue && frame < sharedCue },
    { text: "", tone: "neutral" },
    { text: "async for event in stream:", tone: "emerald", highlight: frame >= chunksCue },
    { text: "    print(event.model_dump(exclude_none=True))", tone: "emerald", highlight: frame >= chunksCue },
  ];

  const c1 = fadeIn(frame, chunksCue, 10);
  const c2 = fadeIn(frame, chunksCue + 16, 10);
  const c3 = fadeIn(frame, chunksCue + 32, 10);

  return (
    <Stage chapterIndex="06" chapterTitle="Build Your First A2A Agent" tone="cyan">
      {/* Beat 14 SFX */}
      <Sfx name="typing-loop" from={declareCue} durationInFrames={36} volume={0.14} />
      <Sfx name="toggle-on" from={streamingCue} durationInFrames={28} volume={0.26} />
      <Sfx name="pop-in" from={contractCue} volume={0.28} />

      {/* Beat 15 SFX */}
      <Sfx name="slide" from={bridgesCue} durationInFrames={26} volume={0.24} />
      <Sfx name="data-blip" from={queueCue} volume={0.28} />
      <Sfx name="swish" from={swapCue} volume={0.26} />

      {/* Beat 16 SFX */}
      <Sfx name="slide" from={wrapperCue} durationInFrames={26} volume={0.24} />
      <Sfx name="power-up" from={launchCue} durationInFrames={36} volume={0.25} />
      <Sfx name="pop-in" from={routeCue} volume={0.28} />
      <Sfx name="click-subtle" from={persistentCue} volume={0.26} />

      {/* Beat 17 SFX */}
      <Sfx name="data-blip" from={fetchesCue} volume={0.28} />
      <Sfx name="tick-digital" from={chunksCue} volume={0.26} />
      <Sfx name="tick-digital" from={chunksCue + 16} volume={0.26} />
      <Sfx name="tick-digital" from={chunksCue + 32} volume={0.26} />
      <Sfx name="success-ding" from={sharedCue} durationInFrames={36} volume={0.32} />

      {/* BEAT 14: Step 1 — AgentCard */}
      <SceneBeat window={w14}>
        <div style={{ width: 1700, margin: "0 auto" }}>
          <StepperBar steps={STEPS} activeStep={1} style={{ marginBottom: 28 }} />

          <div style={{ display: "grid", gridTemplateColumns: "1.45fr 0.85fr", gap: 36, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b14.start + 4, 14)}>
              <CodePanel
                title="agent_card.py"
                badge="pip install a2a-sdk"
                tone="cyan"
                lines={cardCode}
                revealProgress={progressBetween(frame, b14.start + 4, declareCue + 36)}
                fontSize={21}
              />
            </div>

            <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <BrandChip name="python" label="Python a2a-sdk" size={24} tone="cyan" />
                <Pill tone="emerald" size="sm">STEP 1 OF 4</Pill>
              </div>
              <NodeBox
                tag="GENERATED DISCOVERY CONTRACT"
                title="/.well-known/agent-card.json"
                subtitle="Automatically published for remote callers"
                tone={frame >= contractCue ? "emerald" : "cyan"}
                glow={frame >= contractCue}
              >
                <div style={{ marginTop: 18, display: "flex", flexWrap: "wrap", gap: 10 }}>
                  <Pill tone="cyan" size="sm">name: PR Reviewer</Pill>
                  <Pill tone={frame >= streamingCue ? "amber" : "neutral"} size="sm">
                    streaming: {frame >= streamingCue ? "true" : "..."}
                  </Pill>
                  <Pill tone="emerald" size="sm">skill: review_pr</Pill>
                </div>
              </NodeBox>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 15: Step 2 — AgentExecutor */}
      <SceneBeat window={w15}>
        <div style={{ width: 1700, margin: "0 auto" }}>
          <StepperBar steps={STEPS} activeStep={2} style={{ marginBottom: 28 }} />

          <div style={{ display: "grid", gridTemplateColumns: "1.45fr 0.85fr", gap: 36, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b15.start + 4, 14)}>
              <CodePanel title="executor.py" badge="DECOUPLED BRIDGE" tone="cyan" lines={execCode} fontSize={21} />
            </div>

            <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
              <NodeBox tag="INCOMING" title="RequestContext" subtitle="Parsed user message & taskId" tone="cyan" compact />
              <div style={{ display: "flex", justifyContent: "center" }}>
                <ArrowRight size={28} color={TOKENS.colors.accent} style={{ transform: "rotate(90deg)" }} />
              </div>

              <div
                style={{
                  padding: "22px 24px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.amber.bg,
                  border: `2px solid ${TOKENS.colors.accentWarm}`,
                  boxShadow: frame >= swapCue ? `0 0 32px ${TOKENS.colors.accentWarmGlow}` : "none",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 700, color: TOKENS.colors.accentWarm, marginBottom: 10 }}>
                  SWAPPABLE PRIVATE ENGINE
                </div>
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <BrandLogo name={activeModel.logo} size={36} badge tone="amber" />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>
                      {activeModel.label} / Any Graph
                    </span>
                  </div>
                  <Pill tone="amber" size="sm">PRIVATE</Pill>
                </div>
              </div>

              <div style={{ display: "flex", justifyContent: "center" }}>
                <ArrowRight size={28} color={TOKENS.colors.accentEmerald} style={{ transform: "rotate(90deg)" }} />
              </div>
              <NodeBox
                tag="OUTGOING"
                title="EventQueue"
                subtitle="Streams status & artifacts back to A2A"
                tone="emerald"
                compact
                glow={frame >= queueCue}
              />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 16: Step 3 — A2AStarletteApplication + Uvicorn */}
      <SceneBeat window={w16}>
        <div style={{ width: 1700, margin: "0 auto" }}>
          <StepperBar steps={STEPS} activeStep={3} style={{ marginBottom: 28 }} />

          <div style={{ display: "grid", gridTemplateColumns: "1.45fr 0.85fr", gap: 36, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b16.start + 4, 14)}>
              <CodePanel title="server.py" badge="ASGI SERVER" tone="emerald" lines={serverCode} fontSize={20} />
            </div>

            <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
              <NodeBox
                tag="RUNNING SERVER"
                title="Uvicorn · :9999"
                subtitle="Auto-wired Starlette ASGI endpoints"
                tone={frame >= launchCue ? "emerald" : "neutral"}
                glow={frame >= launchCue}
              >
                <div style={{ marginTop: 16, display: "flex", flexDirection: "column", gap: 10 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                    <Server size={20} color={TOKENS.colors.accentEmerald} />
                    <Pill tone={frame >= routeCue ? "cyan" : "neutral"} size="sm">
                      GET /.well-known/agent-card.json
                    </Pill>
                  </div>
                  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                    <Server size={20} color={TOKENS.colors.accentEmerald} />
                    <Pill tone={frame >= routeCue ? "emerald" : "neutral"} size="sm">
                      POST / (JSON-RPC + SSE)
                    </Pill>
                  </div>
                </div>
              </NodeBox>

              <NodeBox
                tag="TASK STATE STORE"
                title={frame >= persistentCue ? "PostgresTaskStore" : "InMemoryTaskStore"}
                subtitle={frame >= persistentCue ? "Production durable task persistence" : "Zero-config local dev store"}
                tone={frame >= persistentCue ? "amber" : "cyan"}
                glow={frame >= persistentCue}
                compact
              >
                <div style={{ marginTop: 12, display: "flex", alignItems: "center", gap: 10 }}>
                  {frame >= persistentCue ? (
                    <BrandChip name="postgres" label="PostgreSQL Ready" size={20} tone="amber" />
                  ) : (
                    <Pill tone="cyan" size="sm">
                      <Database size={16} /> RAM Dev Store
                    </Pill>
                  )}
                </div>
              </NodeBox>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 17: Step 4 — Streaming Client (Keep at End) */}
      <SceneBeat window={w17}>
        <div style={{ width: 1700, margin: "0 auto" }}>
          <StepperBar steps={STEPS} activeStep={frame >= sharedCue ? 5 : 4} style={{ marginBottom: 28 }} />

          <div style={{ display: "grid", gridTemplateColumns: "1.25fr 1fr", gap: 36, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b17.start + 4, 14)}>
              <CodePanel title="client.py" badge="ANY CALLER" tone="cyan" lines={clientCode} fontSize={21} />
            </div>

            <div
              style={{
                backgroundColor: TOKENS.colors.surfaceMuted,
                border: `2px solid ${frame >= sharedCue ? TOKENS.colors.accentEmerald : TONE_STYLES.cyan.border}`,
                borderRadius: 22,
                padding: "24px 28px",
                boxShadow: frame >= sharedCue ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 20 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <Terminal size={24} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800 }}>
                    LIVE WIRE STREAM
                  </span>
                </div>
                {frame >= sharedCue ? (
                  <Pill tone="emerald" size="sm">
                    <CheckCircle2 size={16} /> DECOUPLED
                  </Pill>
                ) : (
                  <Pill tone="cyan" size="sm">STREAMING</Pill>
                )}
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 14, fontFamily: TOKENS.fonts.mono, fontSize: 17 }}>
                <div style={{ color: TOKENS.colors.accent, opacity: frame >= fetchesCue ? 1 : 0.25 }}>
                  1. GET /.well-known/agent-card.json → 200 OK
                </div>
                <div style={{ color: TOKENS.colors.accentWarm, opacity: c1 }}>
                  2. event: status="working" (analyzing PR #412...)
                </div>
                <div style={{ color: TOKENS.colors.textPrimary, opacity: c2 }}>
                  3. event: chunk="No SQL injection found. 1 nit on retry."
                </div>
                <div style={{ color: TOKENS.colors.accentEmerald, fontWeight: 700, opacity: c3 }}>
                  4. event: status="completed" · final=true
                </div>
              </div>

              <div
                style={{
                  marginTop: 22,
                  paddingTop: 18,
                  borderTop: `1px solid ${TOKENS.colors.border}`,
                  fontSize: 18,
                  color: TOKENS.colors.textSecondary,
                  opacity: fadeIn(frame, sharedCue - 10, 14),
                }}
              >
                Zero framework imports. Zero model lock-in. Just open A2A wire messages.
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
