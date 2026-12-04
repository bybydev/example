import React from "react";
import { Brain, Cloud, Code2, Database, Download, Lock, Scale, Unlock } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const TheRecipeChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Paragraph 2 — 3-Layer AI Model Anatomy (no transition SFX at start — plays under brand sting wipe-out)
  const c2 = clips[0];
  const r2 = clipRange(c2, chapter.startFrame, 0, 840);
  const w2 = sceneWindow(frame, r2.start, r2.end);

  const trapCue = cueFrame(c2, "trap", 90, chapter.startFrame);
  const codeCue = cueFrame(c2, "code", 340, chapter.startFrame);
  const datasetCue = cueFrame(c2, "dataset", 400, chapter.startFrame);
  const networkCue = cueFrame(c2, "network", 500, chapter.startFrame);
  const wallCue = cueFrame(c2, "wall", 600, chapter.startFrame);
  const downloadCue = cueFrame(c2, "download", 700, chapter.startFrame);
  const secretCue = cueFrame(c2, "secret", 790, chapter.startFrame);

  // Paragraph 3 — Licenses & Rules Spectrum
  const c3 = clips[1];
  const r3 = clipRange(c3, chapter.startFrame, r2.end, 850);
  const w3 = sceneWindow(frame, r3.start, r3.end, { keepAtEnd: true });

  const apacheCue = cueFrame(c3, "Apache", 260, chapter.startFrame);
  const communityCue = cueFrame(c3, "community", 460, chapter.startFrame);
  const skipCue = cueFrame(c3, "skip", 620, chapter.startFrame);
  const rentCue = cueFrame(c3, "rent", 740, chapter.startFrame);

  const trapFade = fadeIn(frame, trapCue, 12);
  const layer1Active = fadeIn(frame, codeCue, 10);
  const layer2Active = fadeIn(frame, datasetCue, 10);
  const layer3Active = fadeIn(frame, networkCue, 10);
  const closedLocked = fadeIn(frame, wallCue, 12);
  const openDownload = springAt(frame, fps, downloadCue, { damping: 14, stiffness: 170 });
  const secretDim = fadeIn(frame, secretCue, 12);

  const apacheActive = fadeIn(frame, apacheCue, 14);
  const communityActive = fadeIn(frame, communityCue, 14);
  const skipSweep = progressBetween(frame, skipCue, skipCue + 24);
  const rentActive = fadeIn(frame, rentCue, 14);

  const layers = [
    {
      icon: Code2,
      name: "1. Training Code",
      desc: "Architecture & training scripts",
      active: layer1Active,
      closedState: "locked" as const,
      openWeightState: "partial" as const,
      trueOpenState: "open" as const,
    },
    {
      icon: Database,
      name: "2. Training Dataset",
      desc: "Trillions of curated tokens",
      active: layer2Active,
      closedState: "locked" as const,
      openWeightState: "secret" as const,
      trueOpenState: "open" as const,
    },
    {
      icon: Brain,
      name: "3. Learned Weights",
      desc: "The finished neural network brain",
      active: layer3Active,
      closedState: "locked" as const,
      openWeightState: "download" as const,
      trueOpenState: "open" as const,
    },
  ];

  return (
    <Stage
      chapterIndex="02"
      chapterTitle="Open-Source vs Open-Weight vs Closed-Source"
      tone="emerald"
    >
      {/* Paragraph 2 SFX (no intro whoosh — brand sting handles chapter entry) */}
      <Sfx name="glitch-short" from={trapCue} volume={0.28} />
      <Sfx name="pop-in" from={codeCue} volume={0.28} />
      <Sfx name="pop-in" from={datasetCue} volume={0.28} />
      <Sfx name="data-blip" from={networkCue} volume={0.28} />
      <Sfx name="thud-low" from={wallCue} volume={0.34} />
      <Sfx name="success-ding" from={downloadCue} durationInFrames={36} volume={0.32} />
      <Sfx name="click-subtle" from={secretCue} volume={0.28} />

      {/* Paragraph 3 SFX */}
      <Sfx name="pop-in" from={apacheCue} volume={0.3} />
      <Sfx name="toggle-on" from={communityCue} durationInFrames={36} volume={0.28} />
      <Sfx name="swish" from={skipCue} volume={0.3} />
      <Sfx name="cash-chime" from={rentCue} durationInFrames={40} volume={0.26} />

      {/* BEAT 1 (P2): Full-Canvas 3-Layer Anatomy Matrix — No SectionTitle */}
      <SceneBeat window={w2}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 22,
          }}
        >
          {/* Top Naming-Trap Banner */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 22,
              paddingTop: 4,
            }}
          >
            <div
              style={{
                position: "relative",
                fontFamily: TOKENS.fonts.display,
                fontSize: 40,
                fontWeight: 700,
                color: trapFade > 0.2 ? TOKENS.colors.textMuted : TOKENS.colors.textPrimary,
              }}
            >
              “Open-Source AI”
              <div
                style={{
                  position: "absolute",
                  left: -6,
                  right: -6,
                  top: "52%",
                  height: 4,
                  borderRadius: 999,
                  backgroundColor: TOKENS.colors.accentRose,
                  transform: `scaleX(${trapFade})`,
                  transformOrigin: "left center",
                }}
              />
            </div>
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 32,
                color: TOKENS.colors.accentEmerald,
                opacity: trapFade,
              }}
            >
              →
            </span>
            <div
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 44,
                fontWeight: 800,
                color: TOKENS.colors.accentEmerald,
                padding: "6px 22px",
                borderRadius: 16,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `2px solid ${TONE_STYLES.emerald.border}`,
                opacity: 0.25 + trapFade * 0.75,
              }}
            >
              Open-Weight AI
            </div>
          </div>

          {/* 3-Row Open-Canvas Anatomy Table */}
          <div style={{ display: "flex", flexDirection: "column", gap: 16, flex: 1, justifyContent: "center" }}>
            {/* Column Headers */}
            <div
              style={{
                display: "grid",
                gridTemplateColumns: "1.35fr 1fr 1.15fr 0.9fr",
                gap: 20,
                padding: "0 18px 10px",
                borderBottom: `1.5px solid ${TOKENS.colors.border}`,
                alignItems: "end",
              }}
            >
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  fontWeight: 700,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.textMuted,
                }}
              >
                THE 3 MODEL LAYERS
              </div>
              <div style={{ textAlign: "center" }}>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 26,
                    fontWeight: 700,
                    color: TOKENS.colors.accent,
                  }}
                >
                  Closed-Source
                </div>
                <div
                  style={{
                    display: "flex",
                    justifyContent: "center",
                    gap: 10,
                    marginTop: 8,
                  }}
                >
                  <BrandLogo name="openai" size={24} />
                  <BrandLogo name="claude" size={24} />
                  <BrandLogo name="gemini" size={24} />
                </div>
              </div>
              <div style={{ textAlign: "center" }}>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 28,
                    fontWeight: 800,
                    color: TOKENS.colors.accentEmerald,
                  }}
                >
                  Open-Weight
                </div>
                <div
                  style={{
                    display: "flex",
                    justifyContent: "center",
                    gap: 10,
                    marginTop: 8,
                  }}
                >
                  <BrandLogo name="deepseek" size={24} />
                  <BrandLogo name="qwen" size={24} />
                  <BrandLogo name="meta" size={24} />
                  <BrandLogo name="deepmind" size={24} />
                </div>
              </div>
              <div style={{ textAlign: "center" }}>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 24,
                    fontWeight: 700,
                    color: TOKENS.colors.accentWarm,
                  }}
                >
                  True Open
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 13,
                    color: TOKENS.colors.textMuted,
                    marginTop: 10,
                  }}
                >
                  Rare (e.g. OLMo)
                </div>
              </div>
            </div>

            {/* Rows */}
            {layers.map((layer) => {
              const Icon = layer.icon;
              const isWeightsRow = layer.openWeightState === "download";
              return (
                <div
                  key={layer.name}
                  style={{
                    display: "grid",
                    gridTemplateColumns: "1.35fr 1fr 1.15fr 0.9fr",
                    gap: 20,
                    alignItems: "center",
                    padding: "20px 18px",
                    borderRadius: 20,
                    backgroundColor:
                      layer.active > 0.2
                        ? "rgba(28, 40, 66, 0.72)"
                        : "rgba(28, 40, 66, 0.35)",
                    border: `1.5px solid ${
                      isWeightsRow && openDownload > 0.2
                        ? TONE_STYLES.emerald.border
                        : layer.active > 0.2
                          ? TOKENS.colors.borderStrong
                          : TOKENS.colors.border
                    }`,
                  }}
                >
                  {/* Layer Label */}
                  <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
                    <div
                      style={{
                        width: 58,
                        height: 58,
                        borderRadius: 16,
                        backgroundColor:
                          layer.active > 0.2
                            ? TONE_STYLES.cyan.bg
                            : "rgba(255,255,255,0.04)",
                        border: `1.5px solid ${
                          layer.active > 0.2 ? TONE_STYLES.cyan.border : TOKENS.colors.border
                        }`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <Icon
                        size={28}
                        color={layer.active > 0.2 ? TOKENS.colors.accent : TOKENS.colors.textMuted}
                      />
                    </div>
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 27,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {layer.name}
                      </div>
                      <div
                        style={{
                          fontSize: 18,
                          color: TOKENS.colors.textSecondary,
                          marginTop: 4,
                        }}
                      >
                        {layer.desc}
                      </div>
                    </div>
                  </div>

                  {/* Closed-Source Cell */}
                  <div style={{ display: "flex", justifyContent: "center" }}>
                    <div
                      style={{
                        display: "inline-flex",
                        alignItems: "center",
                        gap: 10,
                        padding: "12px 22px",
                        borderRadius: 14,
                        backgroundColor:
                          closedLocked > 0.2
                            ? TONE_STYLES.rose.bg
                            : "rgba(255, 255, 255, 0.04)",
                        border: `1.5px solid ${
                          closedLocked > 0.2 ? TONE_STYLES.rose.border : TOKENS.colors.border
                        }`,
                        color:
                          closedLocked > 0.2
                            ? TOKENS.colors.accentRose
                            : TOKENS.colors.textMuted,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        fontWeight: 700,
                      }}
                    >
                      <Lock size={20} />
                      PRIVATE
                    </div>
                  </div>

                  {/* Open-Weight Cell */}
                  <div style={{ display: "flex", justifyContent: "center" }}>
                    {layer.openWeightState === "download" ? (
                      <div
                        style={{
                          display: "inline-flex",
                          alignItems: "center",
                          gap: 12,
                          padding: "14px 26px",
                          borderRadius: 16,
                          backgroundColor: TONE_STYLES.emerald.bg,
                          border: `2px solid ${TOKENS.colors.accentEmerald}`,
                          boxShadow:
                            openDownload > 0.1
                              ? `0 0 32px ${TOKENS.colors.accentEmeraldGlow}`
                              : "none",
                          transform: `scale(${interpolate(openDownload, [0, 1], [0.92, 1.06])})`,
                          color: TOKENS.colors.accentEmerald,
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 20,
                          fontWeight: 800,
                        }}
                      >
                        <Download size={22} strokeWidth={2.6} />
                        OPEN DOWNLOAD
                      </div>
                    ) : layer.openWeightState === "secret" ? (
                      <div
                        style={{
                          display: "inline-flex",
                          alignItems: "center",
                          gap: 10,
                          padding: "12px 22px",
                          borderRadius: 14,
                          backgroundColor:
                            secretDim > 0.2
                              ? TONE_STYLES.amber.bg
                              : "rgba(255, 255, 255, 0.04)",
                          border: `1.5px solid ${
                            secretDim > 0.2 ? TONE_STYLES.amber.border : TOKENS.colors.border
                          }`,
                          color:
                            secretDim > 0.2
                              ? TOKENS.colors.accentWarm
                              : TOKENS.colors.textMuted,
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 18,
                          fontWeight: 700,
                        }}
                      >
                        <Lock size={20} />
                        KEPT SECRET
                      </div>
                    ) : (
                      <div
                        style={{
                          display: "inline-flex",
                          alignItems: "center",
                          gap: 10,
                          padding: "12px 22px",
                          borderRadius: 14,
                          backgroundColor: "rgba(255, 255, 255, 0.04)",
                          border: `1.5px solid ${TOKENS.colors.border}`,
                          color: TOKENS.colors.textSecondary,
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 17,
                          fontWeight: 700,
                        }}
                      >
                        <Lock size={18} />
                        MOSTLY PRIVATE
                      </div>
                    )}
                  </div>

                  {/* True Open-Source Cell */}
                  <div style={{ display: "flex", justifyContent: "center" }}>
                    <div
                      style={{
                        display: "inline-flex",
                        alignItems: "center",
                        gap: 8,
                        padding: "10px 18px",
                        borderRadius: 14,
                        backgroundColor: "rgba(245, 158, 11, 0.09)",
                        border: `1.5px solid rgba(245, 158, 11, 0.35)`,
                        color: TOKENS.colors.accentWarm,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 17,
                        fontWeight: 700,
                      }}
                    >
                      <Unlock size={18} />
                      OPEN
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          {/* Handwritten Bottom Annotation */}
          <div
            style={{
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 38,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
              opacity: 0.25 + openDownload * 0.75,
            }}
          >
            You get the finished neural weights to run yourself — even when the training recipe stays private.
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P3): Spacious License Spectrum — Single-Line Title Only */}
      <SceneBeat window={w3}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            paddingTop: 10,
            paddingBottom: 16,
          }}
        >
          <SectionTitle
            title="Open-Weight Does Not Mean Zero Rules"
            align="center"
            tone="amber"
            style={{ marginBottom: 16 }}
          />

          {/* 3-Stop Horizontal Spectrum Track directly on open canvas */}
          <div style={{ position: "relative", padding: "20px 60px 16px" }}>
            <svg width="100%" height="64" viewBox="0 0 1600 64" style={{ overflow: "visible" }}>
              <defs>
                <linearGradient id="licenseGrad" x1="0%" y1="0%" x2="100%" y2="0%">
                  <stop offset="0%" stopColor={TOKENS.colors.accentEmerald} />
                  <stop offset="50%" stopColor={TOKENS.colors.accentWarm} />
                  <stop offset="100%" stopColor={TOKENS.colors.accent} />
                </linearGradient>
              </defs>
              <line
                x1="200"
                y1="32"
                x2="1400"
                y2="32"
                stroke="url(#licenseGrad)"
                strokeWidth="6"
                strokeLinecap="round"
                opacity={0.75}
              />
              {/* 3 Stops */}
              <circle
                cx="200"
                cy="32"
                r={14 + apacheActive * 5}
                fill={TOKENS.colors.accentEmerald}
                stroke={TOKENS.colors.textPrimary}
                strokeWidth="3"
              />
              <circle
                cx="800"
                cy="32"
                r={14 + communityActive * 5}
                fill={TOKENS.colors.accentWarm}
                stroke={TOKENS.colors.textPrimary}
                strokeWidth="3"
              />
              <circle
                cx="1400"
                cy="32"
                r={14 + rentActive * 5}
                fill={TOKENS.colors.accent}
                stroke={TOKENS.colors.textPrimary}
                strokeWidth="3"
              />
              {/* Sweep pulse moving right on "skip" */}
              {skipSweep > 0 && skipSweep < 1 ? (
                <circle
                  cx={interpolate(skipSweep, [0, 1], [800, 1400])}
                  cy="32"
                  r="11"
                  fill={TOKENS.colors.textPrimary}
                />
              ) : null}
            </svg>
          </div>

          {/* 3 Columns Underneath */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1fr 1fr 1fr",
              gap: 32,
              flex: 1,
              alignItems: "stretch",
            }}
          >
            {/* Column 1: Permissive Apache / MIT */}
            <div style={slideUpStyle(frame, fps, r3.start + 6, 16)}>
              <div
                style={{
                  height: "100%",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  padding: "28px 30px",
                  borderRadius: 24,
                  backgroundColor: `rgba(28, 40, 66, ${0.5 + apacheActive * 0.4})`,
                  border: `2px solid rgba(52, 211, 153, ${0.2 + apacheActive * 0.55})`,
                  boxShadow:
                    apacheActive > 0.2 ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  opacity: 0.5 + apacheActive * 0.5,
                }}
              >
                <div>
                  <Pill tone="emerald" size="md">
                    APACHE 2.0 / MIT
                  </Pill>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 32,
                      fontWeight: 700,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Permissive Open
                  </div>
                  <div
                    style={{
                      fontSize: 21,
                      lineHeight: 1.4,
                      color: TOKENS.colors.textSecondary,
                      marginTop: 10,
                    }}
                  >
                    Modify weights, ship commercial apps, and keep full control freely.
                  </div>
                </div>

                <div style={{ display: "flex", flexWrap: "wrap", gap: 10, marginTop: 22 }}>
                  <BrandChip name="qwen" label="Qwen 3.8" size={22} tone="emerald" />
                  <BrandChip name="deepmind" label="Gemma 4" size={22} tone="emerald" />
                  <BrandChip name="mistral" label="Mistral Large 3" size={22} tone="emerald" />
                  <BrandChip name="deepseek" label="DeepSeek V4" size={22} tone="emerald" />
                </div>
              </div>
            </div>

            {/* Column 2: Custom Community License */}
            <div style={slideUpStyle(frame, fps, r3.start + 12, 16)}>
              <div
                style={{
                  height: "100%",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  padding: "28px 30px",
                  borderRadius: 24,
                  backgroundColor: `rgba(28, 40, 66, ${0.5 + communityActive * 0.4})`,
                  border: `2px solid rgba(245, 158, 11, ${0.2 + communityActive * 0.55})`,
                  boxShadow:
                    communityActive > 0.2 ? `0 0 36px ${TOKENS.colors.accentWarmGlow}` : "none",
                  opacity: 0.48 + communityActive * 0.52,
                }}
              >
                <div>
                  <Pill tone="amber" size="md">
                    <Scale size={18} />
                    COMMUNITY LICENSE
                  </Pill>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 32,
                      fontWeight: 700,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Extra Scale Rules
                  </div>
                  <div
                    style={{
                      fontSize: 21,
                      lineHeight: 1.4,
                      color: TOKENS.colors.textSecondary,
                      marginTop: 10,
                    }}
                  >
                    Free for almost all startups, with extra commercial terms at massive MAU scale.
                  </div>
                </div>

                <div style={{ display: "flex", flexDirection: "column", gap: 12, marginTop: 22 }}>
                  <BrandChip name="meta" label="Meta Llama 4" size={26} tone="amber" />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      color: TOKENS.colors.accentWarm,
                    }}
                  >
                    Always check attribution & scale limits
                  </span>
                </div>
              </div>
            </div>

            {/* Column 3: Cloud API Terms of Service */}
            <div style={slideUpStyle(frame, fps, r3.start + 18, 16)}>
              <div
                style={{
                  height: "100%",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  padding: "28px 30px",
                  borderRadius: 24,
                  backgroundColor: `rgba(28, 40, 66, ${0.5 + rentActive * 0.4})`,
                  border: `2px solid rgba(56, 189, 248, ${0.2 + rentActive * 0.55})`,
                  boxShadow:
                    rentActive > 0.2 ? `0 0 36px ${TOKENS.colors.accentGlow}` : "none",
                  opacity: 0.48 + rentActive * 0.52,
                }}
              >
                <div>
                  <Pill tone="cyan" size="md">
                    <Cloud size={18} />
                    PROVIDER TERMS
                  </Pill>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 32,
                      fontWeight: 700,
                      marginTop: 18,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Rent per Request
                  </div>
                  <div
                    style={{
                      fontSize: 21,
                      lineHeight: 1.4,
                      color: TOKENS.colors.textSecondary,
                      marginTop: 10,
                    }}
                  >
                    No files to download — call an endpoint and pay per token under API terms.
                  </div>
                </div>

                <div style={{ display: "flex", flexWrap: "wrap", gap: 10, marginTop: 22 }}>
                  <BrandChip name="openai" label="GPT-6.2" size={22} tone="cyan" />
                  <BrandChip name="claude" label="Claude 5.5" size={22} tone="cyan" />
                  <BrandChip name="gemini" label="Gemini 4" size={22} tone="cyan" />
                </div>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
