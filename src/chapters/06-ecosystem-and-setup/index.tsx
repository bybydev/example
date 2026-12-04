import React from "react";
import { Eye, Globe, Layers, Rocket, Terminal, Timer, Wrench } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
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
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const EcosystemAndSetupChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // P13 — 5-Line Cloud API Experience
  const c13 = clips[0];
  const r13 = clipRange(c13, chapter.startFrame, 0, 840);
  const w13 = sceneWindow(frame, r13.start, r13.end);

  const simplicityCue = cueFrame(c13, "simplicity", 180, chapter.startFrame);
  const pasteCue = cueFrame(c13, "paste", 310, chapter.startFrame);
  const minutesCue = cueFrame(c13, "minutes", 480, chapter.startFrame);
  const extrasCue = cueFrame(c13, "extras", 560, chapter.startFrame);
  const debuggingCue = cueFrame(c13, "debugging", 760, chapter.startFrame);

  // P14 — Open-Weight Stack: Hugging Face -> Ollama -> vLLM
  const c14 = clips[1];
  const r14 = clipRange(c14, chapter.startFrame, r13.end, 860);
  const w14 = sceneWindow(frame, r14.start, r14.end, { keepAtEnd: true });

  const intimidatingCue = cueFrame(c14, "intimidating", 95, chapter.startFrame);
  const githubCue = cueFrame(c14, "GitHub", 260, chapter.startFrame);
  const ollamaCue = cueFrame(c14, "Ollama", 390, chapter.startFrame);
  const terminalCue = cueFrame(c14, "terminal", 500, chapter.startFrame);
  const enginesCue = cueFrame(c14, "engines", 615, chapter.startFrame);
  const swapCue = cueFrame(c14, "swap", 760, chapter.startFrame);

  // P13 progress
  const simpleGlow = fadeIn(frame, simplicityCue, 12);
  const codeReveal = 0.25 + progressBetween(frame, pasteCue, pasteCue + 46) * 0.75;
  const twoMinGlow = fadeIn(frame, minutesCue, 12);
  const debugFade = fadeIn(frame, debuggingCue, 14);

  // P14 progress
  const stage1Active = fadeIn(frame, intimidatingCue, 12);
  const ghBadge = fadeIn(frame, githubCue, 12);
  const pipe12 = progressBetween(frame, ollamaCue, ollamaCue + 24);
  const ollamaActive = fadeIn(frame, ollamaCue, 12);
  const cmdReveal = 0.2 + progressBetween(frame, terminalCue, terminalCue + 36) * 0.8;
  const pipe23 = progressBetween(frame, enginesCue, enginesCue + 24);
  const vllmActive = fadeIn(frame, enginesCue, 12);
  const swapGlow = fadeIn(frame, swapCue, 14);
  const packet12 = pulse(frame, ollamaCue, 46);
  const packet23 = pulse(frame, enginesCue, 46);

  const bundledExtras = [
    { icon: Globe, title: "Built-In Web Search", desc: "Live citations without building a scraper" },
    { icon: Layers, title: "1M-Token Context Windows", desc: "Drop entire repos or PDFs right in" },
    { icon: Eye, title: "Native Vision & Audio", desc: "Multimodal inputs work out of the box" },
    { icon: Wrench, title: "Reliable Tool Calling", desc: "Structured JSON & agentic function calls" },
  ];

  return (
    <Stage chapterIndex="06" chapterTitle="Developer Experience & Setup" tone="cyan">
      {/* P13 SFX */}
      <Sfx name="pop-in" from={simplicityCue} volume={0.3} />
      <Sfx name="typing-loop" from={pasteCue} durationInFrames={48} volume={0.2} />
      <Sfx name="success-ding" from={minutesCue} durationInFrames={36} volume={0.3} />
      <Sfx name="click-subtle" from={extrasCue} volume={0.28} />
      <Sfx name="chime-positive" from={debuggingCue} durationInFrames={38} volume={0.28} />

      {/* P14 SFX */}
      <Sfx name="swish" from={intimidatingCue} volume={0.28} />
      <Sfx name="pop-in" from={githubCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={ollamaCue} volume={0.32} />
      <Sfx name="typing-loop" from={terminalCue} durationInFrames={42} volume={0.2} />
      <Sfx name="magnetic-snap" from={enginesCue} volume={0.32} />
      <Sfx name="success-ding" from={swapCue} durationInFrames={36} volume={0.3} />

      {/* BEAT 1 (P13): 5-Line Cloud API vs Bundled Extras — No SectionTitle */}
      <SceneBeat window={w13}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.06fr 0.94fr",
            gap: 44,
            alignItems: "center",
            height: "100%",
          }}
        >
          {/* Left: 5-Line CodePanel + Stopwatch */}
          <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <Pill tone="cyan" size="md" style={{ opacity: 0.4 + simpleGlow * 0.6 }}>
                <Rocket size={18} />
                DAY-ONE SIMPLICITY WINNER
              </Pill>
              <div style={{ display: "flex", gap: 10 }}>
                <BrandChip name="typescript" label="TypeScript" size={18} tone="cyan" />
                <BrandChip name="python" label="Python" size={18} tone="neutral" />
              </div>
            </div>

            <CodePanel
              title="app.ts — 5 lines to production AI"
              badge="CLOSED API"
              tone="cyan"
              fontSize={22}
              revealProgress={codeReveal}
              lines={[
                { text: 'import OpenAI from "openai";', tone: "cyan" },
                { text: "const client = new OpenAI();" },
                { text: "const res = await client.responses.create({", highlight: true, tone: "cyan" },
                { text: '  model: "gpt-6.2-sol",', tone: "emerald" },
                { text: '  input: "Extract totals from this invoice"', tone: "amber" },
                { text: "});" },
                { text: "console.log(res.output_text);", tone: "emerald" },
              ]}
            />

            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                padding: "18px 26px",
                borderRadius: 18,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                boxShadow:
                  twoMinGlow > 0.2 ? `0 0 32px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: 0.3 + twoMinGlow * 0.7,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <Timer size={28} color={TOKENS.colors.accentEmerald} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 22,
                    fontWeight: 800,
                    color: TOKENS.colors.accentEmerald,
                  }}
                >
                  &lt; 2 MIN TO FIRST RESPONSE
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 32,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                  opacity: debugFade,
                }}
              >
                Zero infra setup!
              </span>
            </div>
          </div>

          {/* Right: Polished Bundled Extras */}
          <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.textSecondary,
                }}
              >
                BUNDLED OUT OF THE BOX
              </span>
              <div style={{ display: "flex", gap: 12 }}>
                <BrandLogo name="openai" size={28} />
                <BrandLogo name="claude" size={28} />
                <BrandLogo name="gemini" size={28} />
              </div>
            </div>

            {bundledExtras.map((extra, idx) => {
              const Icon = extra.icon;
              const itemActive = fadeIn(frame, stagger(extrasCue, idx, 8), 10);
              return (
                <div
                  key={extra.title}
                  style={slideUpStyle(frame, fps, r13.start + 6 + idx * 4, 14)}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 18,
                      padding: "20px 24px",
                      borderRadius: 20,
                      backgroundColor: "rgba(28, 40, 66, 0.72)",
                      border: `1.5px solid ${
                        itemActive > 0.2 ? TONE_STYLES.cyan.border : TOKENS.colors.border
                      }`,
                      opacity: 0.45 + itemActive * 0.55,
                    }}
                  >
                    <div
                      style={{
                        width: 52,
                        height: 52,
                        borderRadius: 14,
                        backgroundColor: TONE_STYLES.cyan.bg,
                        border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <Icon size={26} color={TOKENS.colors.accent} />
                    </div>
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 25,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {extra.title}
                      </div>
                      <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 3 }}>
                        {extra.desc}
                      </div>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P14): Modern Open-Weight Stack (Hugging Face -> Ollama -> vLLM) — No SectionTitle */}
      <SceneBeat window={w14}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 20,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="emerald" size="lg">
              THE MODERN OPEN-WEIGHT DEVELOPER STACK
            </Pill>
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                color: TOKENS.colors.textSecondary,
              }}
            >
              DISCOVER → TEST LOCALLY → SERVE IN PRODUCTION
            </span>
          </div>

          {/* 3-Stage Pipeline SVG Connector Strip */}
          <div style={{ position: "relative", flex: 1, display: "flex", alignItems: "center" }}>
            {/* Connecting arrows behind cards */}
            <svg
              width="1760"
              height="120"
              viewBox="0 0 1760 120"
              style={{ position: "absolute", left: 0, top: "44%", width: "100%", pointerEvents: "none" }}
            >
              <SvgLink x1={536} y1={60} x2={610} y2={60} progress={pipe12} tone="emerald" strokeWidth={5} arrow />
              <SvgLink x1={1146} y1={60} x2={1220} y2={60} progress={pipe23} tone="emerald" strokeWidth={5} arrow />
              {pipe12 > 0.8 ? (
                <SvgPacket x1={536} y1={60} x2={610} y2={60} progress={packet12} tone="emerald" radius={8} />
              ) : null}
              {pipe23 > 0.8 ? (
                <SvgPacket x1={1146} y1={60} x2={1220} y2={60} progress={packet23} tone="emerald" radius={8} />
              ) : null}
            </svg>

            <div
              style={{
                display: "grid",
                gridTemplateColumns: "1fr 1fr 1fr",
                gap: 74,
                width: "100%",
                alignItems: "stretch",
              }}
            >
              {/* Stage 1: Hugging Face */}
              <div
                style={{
                  padding: "30px 28px",
                  borderRadius: 26,
                  backgroundColor: `rgba(28, 40, 66, ${0.52 + stage1Active * 0.36})`,
                  border: `2px solid rgba(52, 211, 153, ${0.25 + stage1Active * 0.6})`,
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  gap: 20,
                  minHeight: 540,
                }}
              >
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <Pill tone="emerald" size="sm">
                      STEP 1 · DISCOVER
                    </Pill>
                    <BrandLogo name="huggingface" size={44} />
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 34,
                      fontWeight: 800,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Hugging Face
                  </div>
                  <div
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 10,
                      marginTop: 14,
                      padding: "8px 16px",
                      borderRadius: 12,
                      backgroundColor: "rgba(255,255,255,0.05)",
                      border: `1px solid ${TOKENS.colors.border}`,
                      opacity: 0.35 + ghBadge * 0.65,
                    }}
                  >
                    <BrandLogo name="github" size={22} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textPrimary }}>
                      “GitHub for AI Weights”
                    </span>
                  </div>
                </div>

                <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
                  <BrandChip name="deepseek" label="DeepSeek V4" size={20} tone="emerald" />
                  <BrandChip name="qwen" label="Qwen 3.8" size={20} tone="emerald" />
                  <BrandChip name="meta" label="Llama 4" size={20} tone="emerald" />
                  <BrandChip name="deepmind" label="Gemma 4" size={20} tone="emerald" />
                </div>
              </div>

              {/* Stage 2: Ollama */}
              <div
                style={{
                  padding: "30px 28px",
                  borderRadius: 26,
                  backgroundColor: `rgba(28, 40, 66, ${0.46 + ollamaActive * 0.42})`,
                  border: `2px solid rgba(52, 211, 153, ${0.2 + ollamaActive * 0.65})`,
                  boxShadow:
                    ollamaActive > 0.2 ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  gap: 20,
                  minHeight: 540,
                }}
              >
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <Pill tone="emerald" size="sm">
                      STEP 2 · LAPTOP
                    </Pill>
                    <BrandLogo name="ollama" size={44} />
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 34,
                      fontWeight: 800,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Ollama
                  </div>
                  <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                    Download &amp; chat locally with one command.
                  </div>
                </div>

                <CodePanel
                  title="terminal"
                  badge="1 COMMAND"
                  tone="emerald"
                  fontSize={19}
                  revealProgress={cmdReveal}
                  lines={[
                    { text: "$ ollama run gemma4", tone: "emerald", highlight: true },
                    { text: "pulling weights... done" },
                    { text: ">>> Ready offline on laptop", tone: "cyan" },
                  ]}
                />

                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <Terminal size={20} color={TOKENS.colors.accentEmerald} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
                    Works on Mac, Windows &amp; Linux
                  </span>
                </div>
              </div>

              {/* Stage 3: vLLM Production */}
              <div
                style={{
                  padding: "30px 28px",
                  borderRadius: 26,
                  backgroundColor: `rgba(28, 40, 66, ${0.46 + vllmActive * 0.42})`,
                  border: `2px solid rgba(52, 211, 153, ${0.2 + vllmActive * 0.65})`,
                  boxShadow:
                    swapGlow > 0.2 ? `0 0 40px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  gap: 20,
                  minHeight: 540,
                }}
              >
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <Pill tone="emerald" size="sm">
                      STEP 3 · PRODUCTION
                    </Pill>
                    <BrandLogo name="vllm" size={44} />
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 34,
                      fontWeight: 800,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    vLLM Serving
                  </div>
                  <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                    High-throughput GPU server with drop-in OpenAI API format.
                  </div>
                </div>

                <CodePanel
                  title="config.ts"
                  badge="DROP-IN SWAP"
                  tone="cyan"
                  fontSize={18}
                  revealProgress={vllmActive > 0.2 ? 1 : 0.35}
                  lines={[
                    { text: "new OpenAI({", tone: "cyan" },
                    { text: '  baseURL: "https://my-gpu/v1"', tone: "emerald", highlight: swapGlow > 0.2 },
                    { text: "});" },
                  ]}
                />

                <div style={{ display: "flex", gap: 10, alignItems: "center" }}>
                  <BrandChip name="nvidia" label="NVIDIA" size={18} tone="neutral" />
                  <BrandChip name="aws" label="AWS" size={18} tone="neutral" />
                  <BrandChip name="gcp" label="GCP" size={18} tone="neutral" />
                </div>
              </div>
            </div>
          </div>

          <div
            style={{
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 38,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
              opacity: 0.25 + swapGlow * 0.75,
            }}
          >
            Swap closed APIs ↔ self-hosted open weights with one line of config!
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
