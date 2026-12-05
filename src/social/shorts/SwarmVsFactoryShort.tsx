import React from "react";
import { AlertTriangle, CheckCircle2, Flame, ShieldCheck, XCircle } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { cueFrame, fadeIn, progressBetween, springAt } from "../../ui/motion";
import { AnimatedNumber, Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const SwarmVsFactoryShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const morningCue = cueFrame(clip, "morning", 140, startGlobal);
  const trashedCue = cueFrame(clip, "trashed", 240, startGlobal);
  const assemblyCue = cueFrame(clip, "assembly", 460, startGlobal);
  const verifiedCue = cueFrame(clip, "verified", 640, startGlobal);

  const chaosActive = frame >= morningCue;
  const factoryActive = frame >= assemblyCue;
  const verifiedActive = frame >= verifiedCue;
  const billProgress = progressBetween(frame, morningCue, morningCue + 60);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 30, width: "100%" }}>
      <Sfx name="thud-low" from={morningCue} volume={0.3} />
      <Sfx name="glitch-short" from={trashedCue} volume={0.28} />
      <Sfx name="click-subtle" from={assemblyCue} volume={0.28} />
      <Sfx name="success-ding" from={verifiedCue} durationInFrames={34} volume={0.3} />

      {/* Top Portrait Card: Naive Swarm Disaster */}
      <div
        style={{
          padding: "30px 32px",
          borderRadius: 28,
          backgroundColor: chaosActive ? "rgba(251, 113, 133, 0.12)" : TOKENS.colors.surface,
          border: `2.5px solid ${chaosActive ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
          boxShadow: chaosActive ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
          opacity: factoryActive ? 0.58 : 1,
          display: "flex",
          flexDirection: "column",
          gap: 20,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <Pill tone="rose" size="md">
            <Flame size={18} />
            NAIVE 4-AGENT SWARM
          </Pill>
          <AnimatedNumber
            to={47.8}
            from={0}
            progress={billProgress}
            decimals={2}
            prefix="$"
            tone="rose"
            size={44}
          />
        </div>

        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
          <AlertTriangle size={34} color={TOKENS.colors.accentRose} />
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>
            Shared Folder → Trashed main Branch
          </div>
        </div>

        <div style={{ display: "flex", gap: 12, flexWrap: "wrap", opacity: frame >= trashedCue ? springAt(frame, fps, trashedCue) : 0.25 }}>
          {["12 Broken PRs", "Skipped Tests", "Lockfile Chaos"].map((tag) => (
            <span
              key={tag}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 6,
                padding: "8px 14px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.rose.bg,
                border: `1.5px solid ${TONE_STYLES.rose.border}`,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                fontWeight: 700,
                color: TOKENS.colors.accentRose,
              }}
            >
              <XCircle size={17} />
              {tag}
            </span>
          ))}
        </div>
      </div>

      {/* Bottom Portrait Card: Solo Software Factory Pipeline */}
      <div
        style={{
          padding: "32px 32px",
          borderRadius: 28,
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${
            verifiedActive
              ? TOKENS.colors.accentEmerald
              : factoryActive
                ? TOKENS.colors.accent
                : TOKENS.colors.border
          }`,
          boxShadow: verifiedActive ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
          opacity: factoryActive ? 1 : 0.3,
          display: "flex",
          flexDirection: "column",
          gap: 18,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <Pill tone={verifiedActive ? "emerald" : "cyan"} size="md">
            <ShieldCheck size={18} />
            SOLO SOFTWARE FACTORY
          </Pill>
          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
            $1.15 / night
          </span>
        </div>

        {[
          { step: "01", label: "Executable Spec + AGENTS.md", tone: "cyan" as const },
          { step: "02", label: "Isolated Worktree + Docker Pod", tone: "cyan" as const },
          { step: "03", label: "CI Gates + Holdout Twins", tone: "amber" as const },
          { step: "04", label: "Verified Green PR Ready", tone: "emerald" as const },
        ].map((row, idx) => {
          const rt = TONE_STYLES[row.tone];
          const lit = factoryActive && frame >= assemblyCue + idx * 14;
          return (
            <div
              key={row.step}
              style={{
                padding: "16px 20px",
                borderRadius: 16,
                backgroundColor: lit ? rt.bg : TOKENS.colors.surfaceMuted,
                border: `1.5px solid ${lit ? rt.main : TOKENS.colors.border}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: rt.main }}>
                  {row.step}
                </span>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                  {row.label}
                </span>
              </div>
              {row.step === "04" && verifiedActive ? (
                <CheckCircle2 size={28} color={TOKENS.colors.accentEmerald} />
              ) : null}
            </div>
          );
        })}

        <div
          style={{
            textAlign: "center",
            fontFamily: TOKENS.fonts.handwritten,
            fontSize: 38,
            fontWeight: 700,
            color: TOKENS.colors.accentEmerald,
            opacity: fadeIn(frame, verifiedCue, 14),
          }}
        >
          Pipeline &gt; Prompts
        </div>
      </div>
    </div>
  );
};
