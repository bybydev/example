import React from "react";
import { Folder, Sparkles } from "lucide-react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { cueFrame, progressBetween } from "../../ui/motion";
import { AnimatedNumber, MeterBar, Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const StartupTokenMathShort: React.FC<PortraitShortSceneProps> = ({
  clip,
  startGlobal,
}) => {
  const frame = useCurrentFrame();

  const scansCue = cueFrame(clip, "scans", 90, startGlobal);
  const eightyCue = cueFrame(clip, "eighty", 320, startGlobal);
  const thirtyCue = cueFrame(clip, "thirty", 440, startGlobal);
  const ninetyCue = cueFrame(clip, "ninety", 650, startGlobal);

  const scanProgress = progressBetween(frame, scansCue, scansCue + 64);
  const barProgress = progressBetween(frame, thirtyCue, thirtyCue + 46);
  const heroProgress = progressBetween(frame, ninetyCue, ninetyCue + 34);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 30, width: "100%" }}>
      <Sfx name="ping-radar" from={scansCue} durationInFrames={44} volume={0.26} />
      <Sfx name="tick-digital" from={eightyCue} volume={0.28} />
      <Sfx name="scale-up" from={thirtyCue} durationInFrames={40} volume={0.26} />
      <Sfx name="chime-positive" from={ninetyCue} durationInFrames={44} volume={0.3} />

      {/* Top: 30 Skill Folders Radar Scan Grid */}
      <div
        style={{
          position: "relative",
          backgroundColor: TOKENS.colors.surfaceMuted,
          border: `2px solid ${TOKENS.colors.borderStrong}`,
          borderRadius: 26,
          padding: 24,
          overflow: "hidden",
        }}
      >
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            marginBottom: 16,
            fontFamily: TOKENS.fonts.mono,
            fontSize: 18,
            fontWeight: 700,
          }}
        >
          <span style={{ color: TOKENS.colors.textSecondary }}>30 INSTALLED SKILLS</span>
          <span style={{ color: TOKENS.colors.accent }}>YAML HEADER ONLY</span>
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "repeat(6, 1fr)", gap: 10 }}>
          {Array.from({ length: 30 }).map((_, idx) => {
            const col = idx % 6;
            const scanned = scanProgress >= col / 6;
            return (
              <div
                key={idx}
                style={{
                  height: 50,
                  borderRadius: 12,
                  backgroundColor: scanned ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                  border: `1.5px solid ${
                    scanned ? TONE_STYLES.cyan.border : "rgba(255,255,255,0.08)"
                  }`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 6,
                }}
              >
                <Folder size={18} color={scanned ? TOKENS.colors.accent : TOKENS.colors.textMuted} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 15,
                    fontWeight: 700,
                    color: scanned ? TOKENS.colors.accent : TOKENS.colors.textMuted,
                  }}
                >
                  S{String(idx + 1).padStart(2, "0")}
                </span>
              </div>
            );
          })}
        </div>

        {scanProgress > 0 && scanProgress < 1 ? (
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: `${scanProgress * 100}%`,
              width: 6,
              backgroundColor: TOKENS.colors.accent,
              boxShadow: `0 0 28px 8px ${TOKENS.colors.accentGlow}`,
            }}
          />
        ) : null}
      </div>

      {/* Middle: Compact Tier 1 Metadata Strip */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "20px 26px",
          borderRadius: 22,
          backgroundColor: frame >= eightyCue ? TONE_STYLES.cyan.bg : TOKENS.colors.surface,
          border: `2px solid ${
            frame >= eightyCue ? TOKENS.colors.accent : TOKENS.colors.border
          }`,
        }}
      >
        <div>
          <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accent }}>
            Tier 1 Catalog Entry
          </div>
          <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
            name + trigger description only
          </div>
        </div>
        <Pill tone="cyan" size="md">
          ~80 tok / skill
        </Pill>
      </div>

      {/* Bottom: Token Comparison Bars + Hero -94% Card */}
      <div
        style={{
          backgroundColor: TOKENS.colors.surface,
          border: `1.5px solid ${TOKENS.colors.borderStrong}`,
          borderRadius: 26,
          padding: "28px 28px",
          display: "flex",
          flexDirection: "column",
          gap: 24,
        }}
      >
        <MeterBar
          label="Mega-Prompt (30 Workflows)"
          percent={barProgress * 100}
          tone="rose"
          valueLabel={`${Math.round(barProgress * 40000).toLocaleString("en-US")} tok`}
          height={32}
        />
        <MeterBar
          label="Tier 1 Catalog (30 Skills)"
          percent={barProgress * 6}
          tone="cyan"
          valueLabel={`${Math.round(barProgress * 2400).toLocaleString("en-US")} tok`}
          height={32}
        />

        <div
          style={{
            marginTop: 6,
            padding: "22px 26px",
            borderRadius: 22,
            backgroundColor: TONE_STYLES.emerald.bg,
            border: `2px solid ${TOKENS.colors.accentEmerald}`,
            boxShadow:
              frame >= ninetyCue ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
            opacity: frame >= ninetyCue ? 1 : 0.3,
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <Sparkles size={34} color={TOKENS.colors.accentEmerald} />
            <span
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 30,
                fontWeight: 700,
                color: TOKENS.colors.textPrimary,
              }}
            >
              Startup Context Saved
            </span>
          </div>
          <AnimatedNumber
            from={0}
            to={94}
            progress={heroProgress}
            prefix="-"
            suffix="%"
            tone="emerald"
            size={64}
          />
        </div>
      </div>
    </div>
  );
};
