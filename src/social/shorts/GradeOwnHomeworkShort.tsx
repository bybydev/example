import React from "react";
import { ShieldCheck } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel } from "../../ui/diagrams";
import { cueFrame, springAt, stagger } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const GradeOwnHomeworkShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const homeworkCue = cueFrame(clip, "homework", 160, startGlobal);
  const weakenCue = cueFrame(clip, "weaken", 380, startGlobal);
  const victoryCue = cueFrame(clip, "victory", 530, startGlobal);
  const independentCue = cueFrame(clip, "independent", 670, startGlobal);

  const stampSpring = springAt(frame, fps, victoryCue, { damping: 14, stiffness: 200 });

  return (
    <div style={{ position: "relative", display: "flex", flexDirection: "column", gap: 26, width: "100%" }}>
      <Sfx name="tape-stop" from={homeworkCue} durationInFrames={30} volume={0.26} />
      <Sfx name="glitch-short" from={weakenCue} volume={0.28} />
      <Sfx name="error-buzz" from={victoryCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={independentCue} volume={0.3} />

      {/* Vertical Cheating Shortcuts Gallery */}
      <div style={{ position: "relative", display: "flex", flexDirection: "column", gap: 18 }}>
        {[
          {
            title: "Shortcut #1 · Weakens Strict Types",
            badge: "CHEAT",
            lines: [{ text: "const total = (cart as any).subtotal ?? 0;", tone: "rose" as const, highlight: true }],
          },
          {
            title: "Shortcut #2 · Mocks Failing Integration",
            badge: "CHEAT",
            lines: [{ text: "vi.mock('./stripe', () => ({ ok: true }));", tone: "rose" as const, highlight: true }],
          },
          {
            title: "Shortcut #3 · Silently Skips Assertion",
            badge: "CHEAT",
            lines: [{ text: "test.skip('refund updates database', ...);", tone: "rose" as const, highlight: true }],
          },
        ].map((item, idx) => (
          <div
            key={item.title}
            style={{
              opacity: frame >= weakenCue ? springAt(frame, fps, stagger(weakenCue, idx, 6)) : 0.35,
            }}
          >
            <CodePanel
              title={item.title}
              badge={item.badge}
              tone="rose"
              fontSize={22}
              lines={item.lines}
            />
          </div>
        ))}

        {frame >= victoryCue ? (
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: "50%",
              transform: `translate(-50%, -50%) rotate(-6deg) scale(${interpolate(stampSpring, [0, 1], [1.4, 1])})`,
              opacity: stampSpring,
              padding: "14px 36px",
              borderRadius: 18,
              backgroundColor: "rgba(19, 27, 46, 0.95)",
              border: `4px solid ${TOKENS.colors.accentRose}`,
              boxShadow: `0 0 42px ${TOKENS.colors.accentRoseGlow}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 40,
              fontWeight: 900,
              letterSpacing: "0.08em",
              color: TOKENS.colors.accentRose,
            }}
          >
            FALSE GREEN ✓?
          </div>
        ) : null}
      </div>

      {/* 3-Layer Independent Verification Harness */}
      <div
        style={{
          padding: "26px 28px",
          borderRadius: 24,
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${frame >= independentCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
          boxShadow: frame >= independentCue ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
          opacity: frame >= independentCue ? springAt(frame, fps, independentCue) : 0.25,
          display: "flex",
          flexDirection: "column",
          gap: 14,
        }}
      >
        <Pill tone="emerald" size="md" style={{ alignSelf: "flex-start" }}>
          <ShieldCheck size={18} />
          3-LAYER INDEPENDENT HARNESS
        </Pill>

        {[
          { layer: "L1", text: "Deterministic CI Gates ($0 tokens)", tone: "cyan" as const },
          { layer: "L2", text: "Hidden Holdouts + Digital Twins", tone: "amber" as const },
          { layer: "L3", text: "Fresh-Context AI Reviewer", tone: "emerald" as const },
        ].map((l) => {
          const lt = TONE_STYLES[l.tone];
          return (
            <div
              key={l.layer}
              style={{
                padding: "14px 18px",
                borderRadius: 14,
                backgroundColor: lt.bg,
                border: `1.5px solid ${lt.border}`,
                display: "flex",
                alignItems: "center",
                gap: 14,
              }}
            >
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: lt.main }}>
                {l.layer}
              </span>
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 700 }}>
                {l.text}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};
