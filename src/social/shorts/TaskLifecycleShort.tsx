import React from "react";
import { ArrowDown, CheckCircle2, HelpCircle, PlayCircle, XCircle } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { cueFrame, slideUpStyle } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const TaskLifecycleShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const submittedCue = cueFrame(clip, "submitted", 150, startGlobal);
  const workingCue = cueFrame(clip, "working", 230, startGlobal);
  const ambiguousCue = cueFrame(clip, "ambiguous", 390, startGlobal);
  const answeredCue = cueFrame(clip, "answered", 570, startGlobal);
  const completedCue = cueFrame(clip, "completed", 700, startGlobal);

  const stage =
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
              : "idle";

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 22, width: "100%" }}>
      <Sfx name="pop-in" from={submittedCue} volume={0.26} />
      <Sfx name="data-blip" from={workingCue} volume={0.26} />
      <Sfx name="bubble-pop" from={ambiguousCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={answeredCue} volume={0.28} />
      <Sfx name="success-ding" from={completedCue} durationInFrames={34} volume={0.3} />

      {/* 1. submitted */}
      <div style={slideUpStyle(frame, fps, 4, 14)}>
        <div
          style={{
            padding: "24px 30px",
            borderRadius: 24,
            backgroundColor: stage === "submitted" ? TONE_STYLES.cyan.bg : TOKENS.colors.surface,
            border: `2.5px solid ${frame >= submittedCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
          }}
        >
          <div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.accent }}>
              STATE 01
            </div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800 }}>submitted</div>
          </div>
          <Pill tone="cyan" size="md">taskId created</Pill>
        </div>
      </div>

      <div style={{ display: "flex", justifyContent: "center" }}>
        <ArrowDown size={30} color={TOKENS.colors.accent} />
      </div>

      {/* 2. working */}
      <div style={slideUpStyle(frame, fps, 8, 14)}>
        <div
          style={{
            padding: "24px 30px",
            borderRadius: 24,
            backgroundColor: stage === "working" || stage === "working2" ? TONE_STYLES.cyan.bg : TOKENS.colors.surface,
            border: `2.5px solid ${stage === "working" || stage === "working2" ? TOKENS.colors.accent : TOKENS.colors.borderStrong}`,
            boxShadow: stage === "working" || stage === "working2" ? `0 0 36px ${TOKENS.colors.accentGlow}` : "none",
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
            <PlayCircle size={38} color={TOKENS.colors.accent} />
            <div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800 }}>working</div>
              <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary }}>
                {stage === "working2" ? "Resumed with caller's answer!" : "Remote agent reasoning & running tools"}
              </div>
            </div>
          </div>
          <Pill tone="cyan" size="sm">ACTIVE</Pill>
        </div>
      </div>

      {/* 3. input-required (Hero multi-turn highlight) */}
      <div style={slideUpStyle(frame, fps, 12, 14)}>
        <div
          style={{
            padding: "28px 32px",
            borderRadius: 26,
            backgroundColor: stage === "input-required" ? TONE_STYLES.amber.bg : TOKENS.colors.surfaceMuted,
            border: `3px solid ${frame >= ambiguousCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
            boxShadow: stage === "input-required" ? `0 0 46px ${TOKENS.colors.accentWarmGlow}` : "none",
            opacity: frame >= ambiguousCue ? 1 : 0.42,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 10 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <HelpCircle size={38} color={TOKENS.colors.accentWarm} />
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                input-required
              </span>
            </div>
            <Pill tone="amber" size="md">⇄ MULTI-TURN</Pill>
          </div>
          <div style={{ fontSize: 22, color: TOKENS.colors.textPrimary, lineHeight: 1.4 }}>
            Pauses cleanly to ask for missing details — then loops right back to <strong style={{ color: TOKENS.colors.accent }}>working</strong> once answered.
          </div>
        </div>
      </div>

      <div style={{ display: "flex", justifyContent: "center" }}>
        <ArrowDown size={30} color={TOKENS.colors.accentEmerald} />
      </div>

      {/* 4. Terminal States Row */}
      <div style={{ display: "grid", gridTemplateColumns: "1.25fr 0.85fr 0.9fr", gap: 16 }}>
        <div
          style={{
            padding: "22px 20px",
            borderRadius: 22,
            backgroundColor: stage === "completed" ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
            border: `2.5px solid ${stage === "completed" ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
            boxShadow: stage === "completed" ? `0 0 38px ${TOKENS.colors.accentEmeraldGlow}` : "none",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 8,
          }}
        >
          <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} />
          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
            completed
          </span>
        </div>

        <div
          style={{
            padding: "22px 16px",
            borderRadius: 22,
            backgroundColor: TOKENS.colors.surface,
            border: `1.5px solid ${TONE_STYLES.rose.border}`,
            opacity: stage === "completed" ? 0.72 : 0.4,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 8,
          }}
        >
          <XCircle size={30} color={TOKENS.colors.accentRose} />
          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accentRose }}>
            failed
          </span>
        </div>

        <div
          style={{
            padding: "22px 16px",
            borderRadius: 22,
            backgroundColor: TOKENS.colors.surface,
            border: `1.5px solid ${TOKENS.colors.borderStrong}`,
            opacity: stage === "completed" ? 0.72 : 0.4,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "center",
            gap: 8,
          }}
        >
          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.textSecondary }}>
            canceled
          </span>
        </div>
      </div>
    </div>
  );
};
