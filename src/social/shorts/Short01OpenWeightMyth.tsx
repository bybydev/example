import React from "react";
import { Brain, Code2, Database, Download, Lock } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import type { ClipInfo } from "../../lib/timeline";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { BrandLogo } from "../../ui/logos";
import { cueFrame, fadeIn, springAt } from "../../ui/motion";

export const Short01OpenWeightMyth: React.FC<{
  clip: ClipInfo;
  startGlobal: number;
}> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const trapCue = cueFrame(clip, "trap", 90, startGlobal);
  const codeCue = cueFrame(clip, "code", 340, startGlobal);
  const datasetCue = cueFrame(clip, "dataset", 400, startGlobal);
  const networkCue = cueFrame(clip, "network", 500, startGlobal);
  const wallCue = cueFrame(clip, "wall", 600, startGlobal);
  const downloadCue = cueFrame(clip, "download", 700, startGlobal);
  const secretCue = cueFrame(clip, "secret", 790, startGlobal);

  const trapFade = fadeIn(frame, trapCue, 12);
  const layer1 = fadeIn(frame, codeCue, 10);
  const layer2 = fadeIn(frame, datasetCue, 10);
  const layer3 = fadeIn(frame, networkCue, 10);
  const closedLocked = fadeIn(frame, wallCue, 12);
  const openDownload = springAt(frame, fps, downloadCue, { damping: 14, stiffness: 170 });
  const secretDim = fadeIn(frame, secretCue, 12);

  const layers = [
    {
      icon: Code2,
      title: "1. Training Code",
      desc: "Architecture & training scripts",
      active: layer1,
      openTag: "MOSTLY PRIVATE",
      openKind: "muted" as const,
    },
    {
      icon: Database,
      title: "2. Training Dataset",
      desc: "Trillions of raw tokens",
      active: layer2,
      openTag: "KEPT SECRET",
      openKind: "secret" as const,
    },
    {
      icon: Brain,
      title: "3. Learned Weights",
      desc: "The finished neural network brain",
      active: layer3,
      openTag: "OPEN DOWNLOAD",
      openKind: "download" as const,
    },
  ];

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 26, width: "100%" }}>
      <Sfx name="glitch-short" from={trapCue} volume={0.26} />
      <Sfx name="pop-in" from={codeCue} volume={0.26} />
      <Sfx name="pop-in" from={datasetCue} volume={0.26} />
      <Sfx name="data-blip" from={networkCue} volume={0.26} />
      <Sfx name="thud-low" from={wallCue} volume={0.3} />
      <Sfx name="success-ding" from={downloadCue} durationInFrames={36} volume={0.3} />
      <Sfx name="click-subtle" from={secretCue} volume={0.26} />

      {/* Naming Trap Correction Banner */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          gap: 18,
          padding: "18px 24px",
          borderRadius: 22,
          backgroundColor: "rgba(28, 40, 66, 0.64)",
          border: `1.5px solid ${TOKENS.colors.border}`,
        }}
      >
        <div
          style={{
            position: "relative",
            fontFamily: TOKENS.fonts.display,
            fontSize: 34,
            fontWeight: 700,
            color: trapFade > 0.2 ? TOKENS.colors.textMuted : TOKENS.colors.textPrimary,
          }}
        >
          “Open-Source”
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
        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 30, color: TOKENS.colors.accentEmerald, opacity: trapFade }}>
          →
        </span>
        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 36,
            fontWeight: 800,
            color: TOKENS.colors.accentEmerald,
            padding: "6px 18px",
            borderRadius: 14,
            backgroundColor: TONE_STYLES.emerald.bg,
            border: `2px solid ${TONE_STYLES.emerald.border}`,
            opacity: 0.3 + trapFade * 0.7,
          }}
        >
          Open-Weight
        </div>
      </div>

      {/* Column Brand Strip */}
      <div
        style={{
          display: "grid",
          gridTemplateColumns: "1fr 1fr",
          gap: 18,
          padding: "0 6px",
        }}
      >
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "14px 20px",
            borderRadius: 18,
            backgroundColor: TONE_STYLES.cyan.bg,
            border: `1.5px solid ${TONE_STYLES.cyan.border}`,
          }}
        >
          <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, color: TOKENS.colors.accent }}>
            Closed-Source
          </span>
          <div style={{ display: "flex", gap: 10 }}>
            <BrandLogo name="openai" size={26} />
            <BrandLogo name="claude" size={26} />
            <BrandLogo name="gemini" size={26} />
          </div>
        </div>
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "14px 20px",
            borderRadius: 18,
            backgroundColor: TONE_STYLES.emerald.bg,
            border: `1.5px solid ${TONE_STYLES.emerald.border}`,
          }}
        >
          <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
            Open-Weight
          </span>
          <div style={{ display: "flex", gap: 10 }}>
            <BrandLogo name="deepseek" size={26} />
            <BrandLogo name="qwen" size={26} />
            <BrandLogo name="meta" size={26} />
          </div>
        </div>
      </div>

      {/* Tall Portrait 3-Layer Stack */}
      <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
        {layers.map((layer) => {
          const Icon = layer.icon;
          const isDownload = layer.openKind === "download";
          return (
            <div
              key={layer.title}
              style={{
                padding: "24px 26px",
                borderRadius: 26,
                backgroundColor:
                  layer.active > 0.2 ? "rgba(28, 40, 66, 0.84)" : "rgba(28, 40, 66, 0.45)",
                border: `2px solid ${
                  isDownload && openDownload > 0.2
                    ? TOKENS.colors.accentEmerald
                    : layer.active > 0.2
                      ? TOKENS.colors.borderStrong
                      : TOKENS.colors.border
                }`,
                boxShadow:
                  isDownload && openDownload > 0.2
                    ? `0 0 38px ${TOKENS.colors.accentEmeraldGlow}`
                    : "none",
                display: "flex",
                flexDirection: "column",
                gap: 18,
              }}
            >
              {/* Layer Header */}
              <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
                <div
                  style={{
                    width: 56,
                    height: 56,
                    borderRadius: 16,
                    backgroundColor:
                      layer.active > 0.2 ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.04)",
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
                      fontSize: 32,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                      lineHeight: 1.12,
                    }}
                  >
                    {layer.title}
                  </div>
                  <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, marginTop: 3 }}>
                    {layer.desc}
                  </div>
                </div>
              </div>

              {/* Closed vs Open Status Row */}
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 10,
                    padding: "14px 16px",
                    borderRadius: 16,
                    backgroundColor:
                      closedLocked > 0.2 ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.04)",
                    border: `1.5px solid ${
                      closedLocked > 0.2 ? TONE_STYLES.rose.border : TOKENS.colors.border
                    }`,
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 21,
                    fontWeight: 700,
                    color: closedLocked > 0.2 ? TOKENS.colors.accentRose : TOKENS.colors.textMuted,
                  }}
                >
                  <Lock size={21} />
                  PRIVATE
                </div>

                {layer.openKind === "download" ? (
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 10,
                      padding: "14px 16px",
                      borderRadius: 16,
                      backgroundColor: TONE_STYLES.emerald.bg,
                      border: `2px solid ${TOKENS.colors.accentEmerald}`,
                      transform: `scale(${interpolate(openDownload, [0, 1], [0.94, 1.04])})`,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 21,
                      fontWeight: 800,
                      color: TOKENS.colors.accentEmerald,
                    }}
                  >
                    <Download size={22} strokeWidth={2.6} />
                    {layer.openTag}
                  </div>
                ) : (
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 10,
                      padding: "14px 16px",
                      borderRadius: 16,
                      backgroundColor:
                        layer.openKind === "secret" && secretDim > 0.2
                          ? TONE_STYLES.amber.bg
                          : "rgba(255,255,255,0.04)",
                      border: `1.5px solid ${
                        layer.openKind === "secret" && secretDim > 0.2
                          ? TONE_STYLES.amber.border
                          : TOKENS.colors.border
                      }`,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 20,
                      fontWeight: 700,
                      color:
                        layer.openKind === "secret" && secretDim > 0.2
                          ? TOKENS.colors.accentWarm
                          : TOKENS.colors.textSecondary,
                    }}
                  >
                    <Lock size={20} />
                    {layer.openTag}
                  </div>
                )}
              </div>
            </div>
          );
        })}
      </div>

      {/* Handwritten Takeaway */}
      <div
        style={{
          textAlign: "center",
          fontFamily: TOKENS.fonts.handwritten,
          fontSize: 40,
          fontWeight: 700,
          color: TOKENS.colors.accentEmerald,
          opacity: 0.25 + openDownload * 0.75,
        }}
      >
        You get the finished brain — not the secret recipe!
      </div>
    </div>
  );
};
