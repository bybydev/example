import React from "react";
import { Cloud, Download, Lock, ShieldCheck, Sparkles, Wallet } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { BrandChip, BrandLogo } from "../../ui/logos";
import type { BrandLogoName } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

type ModelRow = {
  logo: BrandLogoName;
  family: string;
  model: string;
  tag: string;
};

const OPEN_MODELS: ModelRow[] = [
  { logo: "deepseek", family: "DeepSeek", model: "DeepSeek V4", tag: "MoE · Reasoning" },
  { logo: "qwen", family: "Qwen", model: "Qwen 3.8", tag: "Apache 2.0 · All-Rounder" },
  { logo: "meta", family: "Meta", model: "Llama 4", tag: "Ecosystem Standard" },
  { logo: "deepmind", family: "Google DeepMind", model: "Gemma 4", tag: "Local & Edge" },
  { logo: "mistral", family: "Mistral AI", model: "Mistral Large 3", tag: "Enterprise · Apache" },
];

const CLOSED_MODELS: ModelRow[] = [
  { logo: "openai", family: "OpenAI", model: "GPT-6.2 Astra / Sol", tag: "Frontier Reasoning" },
  { logo: "claude", family: "Anthropic", model: "Claude Fable 5.2 / 5.5", tag: "Agentic Coding" },
  { logo: "gemini", family: "Google", model: "Gemini 4 Argon / Neon", tag: "Multimodal Cloud" },
];

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const c1 = clips[0];
  const r1 = clipRange(c1, chapter.startFrame, 0, chapter.durationInFrames);
  const w1 = sceneWindow(frame, r1.start, r1.end, { keepAtEnd: true });

  const downloadCue = cueFrame(c1, "download", 80, chapter.startFrame);
  const openaiCue = cueFrame(c1, "OpenAI", 330, chapter.startFrame);
  const differenceCue = cueFrame(c1, "difference", 600, chapter.startFrame);
  const smarterCue = cueFrame(c1, "smarter", 760, chapter.startFrame);

  const openActive = fadeIn(frame, downloadCue, 14);
  const closedActive = fadeIn(frame, openaiCue, 14);
  const vsSpring = springAt(frame, fps, openaiCue, { damping: 14, stiffness: 170 });
  const arrowFade = fadeIn(frame, differenceCue, 14);
  const takeawaysFade = fadeIn(frame, smarterCue, 14);
  const vsPulse = pulse(frame, openaiCue, 54);

  return (
    <Stage chapterIndex="01" chapterTitle="The Free vs Paid Paradox" tone="cyan">
      {/* No transition whoosh/swish at the end — Spokio brand sting owns the boundary */}
      <Sfx name="pop-in" from={downloadCue} volume={0.32} />
      <Sfx name="magnetic-snap" from={openaiCue} volume={0.32} />
      <Sfx name="marker-draw" from={differenceCue} volume={0.3} />
      <Sfx name="chime-positive" from={smarterCue} durationInFrames={42} volume={0.28} />

      <SceneBeat window={w1}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 28,
            paddingTop: 10,
            paddingBottom: 6,
          }}
        >
          {/* Main Open-Canvas Split Showdown */}
          <div
            style={{
              flex: 1,
              display: "grid",
              gridTemplateColumns: "1fr 140px 1fr",
              alignItems: "center",
              gap: 16,
            }}
          >
            {/* LEFT: Open-Weight (Emerald) */}
            <div style={slideUpStyle(frame, fps, r1.start + 4, 18)}>
              <div
                style={{
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                  padding: "28px 34px",
                  borderRadius: 28,
                  background: `linear-gradient(155deg, rgba(52, 211, 153, ${0.06 + openActive * 0.08}) 0%, rgba(28, 40, 66, 0.72) 100%)`,
                  border: `2px solid rgba(52, 211, 153, ${0.22 + openActive * 0.45})`,
                  boxShadow:
                    openActive > 0.1
                      ? `0 0 ${Math.round(openActive * 44)}px ${TOKENS.colors.accentEmeraldGlow}`
                      : "none",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <Download size={26} color={TOKENS.colors.accentEmerald} strokeWidth={2.5} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 32,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      Open-Weight
                    </span>
                  </div>
                  <BrandChip name="huggingface" label="Hugging Face" size={22} tone="emerald" />
                </div>

                {/* Model Rows */}
                <div style={{ display: "flex", flexDirection: "column", gap: 11 }}>
                  {OPEN_MODELS.map((m, i) => {
                    const rowActive = fadeIn(frame, stagger(downloadCue, i, 5), 10);
                    return (
                      <div
                        key={m.model}
                        style={{
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "space-between",
                          padding: "11px 16px",
                          borderRadius: 16,
                          backgroundColor: `rgba(19, 27, 46, ${0.55 + rowActive * 0.3})`,
                          border: `1.5px solid rgba(52, 211, 153, ${0.12 + rowActive * 0.38})`,
                          opacity: 0.48 + rowActive * 0.52,
                        }}
                      >
                        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                          <BrandLogo name={m.logo} size={30} />
                          <div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.display,
                                fontSize: 22,
                                fontWeight: 700,
                                color: TOKENS.colors.textPrimary,
                                lineHeight: 1.1,
                              }}
                            >
                              {m.model}
                            </div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 13,
                                color: TOKENS.colors.textSecondary,
                                marginTop: 2,
                              }}
                            >
                              {m.tag}
                            </div>
                          </div>
                        </div>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 14,
                            fontWeight: 700,
                            color: TOKENS.colors.accentEmerald,
                            padding: "4px 10px",
                            borderRadius: 999,
                            backgroundColor: TONE_STYLES.emerald.bg,
                          }}
                        >
                          FREE WEIGHTS
                        </span>
                      </div>
                    );
                  })}
                </div>

                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 6,
                    borderTop: `1px solid ${TOKENS.colors.border}`,
                  }}
                >
                  <Pill tone="emerald" size="md">
                    $0 DOWNLOAD · NO API KEY
                  </Pill>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    Run locally or self-host
                  </span>
                </div>
              </div>
            </div>

            {/* CENTER: VS Divider & Handwritten Paradox */}
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 20,
              }}
            >
              <div
                style={{
                  width: 3,
                  height: 150,
                  background: `linear-gradient(180deg, transparent, ${TOKENS.colors.borderStrong}, transparent)`,
                }}
              />
              <div
                style={{
                  position: "relative",
                  width: 96,
                  height: 96,
                  borderRadius: "50%",
                  backgroundColor: TOKENS.colors.surfaceElevated,
                  border: `2.5px solid ${
                    vsSpring > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong
                  }`,
                  boxShadow:
                    vsSpring > 0.2
                      ? `0 0 ${28 + Math.sin(vsPulse * Math.PI * 2) * 10}px ${TOKENS.colors.accentWarmGlow}`
                      : "none",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  transform: `scale(${interpolate(vsSpring, [0, 1], [0.85, 1.04])})`,
                }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 38,
                    fontWeight: 800,
                    letterSpacing: "-0.02em",
                    color: TOKENS.colors.accentWarm,
                  }}
                >
                  VS
                </span>
              </div>
              <div
                style={{
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 36,
                  fontWeight: 700,
                  color: TOKENS.colors.accentWarm,
                  textAlign: "center",
                  lineHeight: 1.05,
                  opacity: arrowFade,
                  transform: `translateY(${interpolate(arrowFade, [0, 1], [10, 0])}px)`,
                }}
              >
                Why still pay?
              </div>
              <div
                style={{
                  width: 3,
                  height: 150,
                  background: `linear-gradient(180deg, transparent, ${TOKENS.colors.borderStrong}, transparent)`,
                }}
              />
            </div>

            {/* RIGHT: Closed-Source (Cyan) */}
            <div style={slideUpStyle(frame, fps, r1.start + 8, 18)}>
              <div
                style={{
                  display: "flex",
                  flexDirection: "column",
                  gap: 20,
                  padding: "28px 34px",
                  borderRadius: 28,
                  background: `linear-gradient(205deg, rgba(56, 189, 248, ${0.06 + closedActive * 0.09}) 0%, rgba(28, 40, 66, 0.72) 100%)`,
                  border: `2px solid rgba(56, 189, 248, ${0.22 + closedActive * 0.48})`,
                  boxShadow:
                    closedActive > 0.1
                      ? `0 0 ${Math.round(closedActive * 44)}px ${TOKENS.colors.accentGlow}`
                      : "none",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <Lock size={26} color={TOKENS.colors.accent} strokeWidth={2.5} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 32,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      Closed-Source
                    </span>
                  </div>
                  <Pill tone="cyan" size="sm">
                    <Cloud size={17} />
                    CLOUD APIs
                  </Pill>
                </div>

                {/* Flagship Model Rows */}
                <div style={{ display: "flex", flexDirection: "column", gap: 18, padding: "12px 0" }}>
                  {CLOSED_MODELS.map((m, i) => {
                    const rowActive = fadeIn(frame, stagger(openaiCue, i, 7), 12);
                    return (
                      <div
                        key={m.model}
                        style={{
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "space-between",
                          padding: "18px 20px",
                          borderRadius: 18,
                          backgroundColor: `rgba(19, 27, 46, ${0.55 + rowActive * 0.3})`,
                          border: `1.5px solid rgba(56, 189, 248, ${0.14 + rowActive * 0.44})`,
                          opacity: 0.45 + rowActive * 0.55,
                        }}
                      >
                        <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                          <BrandLogo name={m.logo} size={38} badge tone="cyan" badgePadding={8} />
                          <div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.display,
                                fontSize: 25,
                                fontWeight: 700,
                                color: TOKENS.colors.textPrimary,
                                lineHeight: 1.12,
                              }}
                            >
                              {m.model}
                            </div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 14,
                                color: TOKENS.colors.textSecondary,
                                marginTop: 4,
                              }}
                            >
                              {m.family} · {m.tag}
                            </div>
                          </div>
                        </div>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 15,
                            fontWeight: 700,
                            color: TOKENS.colors.accent,
                            padding: "5px 12px",
                            borderRadius: 999,
                            backgroundColor: TONE_STYLES.cyan.bg,
                          }}
                        >
                          API / CLOUD
                        </span>
                      </div>
                    );
                  })}
                </div>

                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 8,
                    borderTop: `1px solid ${TOKENS.colors.border}`,
                  }}
                >
                  <Pill tone="cyan" size="md">
                    PAY PER TOKEN · INSTANT API
                  </Pill>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    Millions of devs daily
                  </span>
                </div>
              </div>
            </div>
          </div>

          {/* Bottom Takeaway Strip */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 28,
              opacity: 0.28 + takeawaysFade * 0.72,
              transform: `translateY(${interpolate(takeawaysFade, [0, 1], [10, 0])}px)`,
            }}
          >
            {[
              { icon: Wallet, label: "Save Money", tone: "amber" as const },
              { icon: ShieldCheck, label: "Protect Your Data", tone: "emerald" as const },
              { icon: Sparkles, label: "Build Smarter Apps", tone: "cyan" as const },
            ].map((item) => {
              const Icon = item.icon;
              const t = TONE_STYLES[item.tone];
              return (
                <div
                  key={item.label}
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 12,
                    padding: "12px 26px",
                    borderRadius: 999,
                    backgroundColor: t.bg,
                    border: `1.5px solid ${t.border}`,
                    boxShadow: takeawaysFade > 0.5 ? `0 0 24px ${t.glow}` : "none",
                  }}
                >
                  <Icon size={22} color={t.main} strokeWidth={2.4} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 22,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {item.label}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
