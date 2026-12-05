import React from "react";
import { AlertOctagon, RefreshCw, ShieldAlert } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { cueFrame, progressBetween, slideUpStyle } from "../../ui/motion";
import { AnimatedNumber, MeterBar, Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const ProductionGotchasShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const injectionCue = cueFrame(clip, "injection", 240, startGlobal);
  const budgetCue = cueFrame(clip, "budget", 560, startGlobal);
  const blindnessCue = cueFrame(clip, "blindness", 700, startGlobal);

  const burnP = progressBetween(frame, budgetCue - 30, budgetCue + 36);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 26, width: "100%" }}>
      <Sfx name="thud-low" from={injectionCue} volume={0.3} />
      <Sfx name="scale-up" from={budgetCue - 16} durationInFrames={32} volume={0.25} />
      <Sfx name="glitch-short" from={blindnessCue} volume={0.28} />

      {/* Hazard 1 */}
      <div style={slideUpStyle(frame, fps, 4, 16)}>
        <div
          style={{
            padding: "28px 32px",
            borderRadius: 26,
            backgroundColor: frame >= injectionCue ? TONE_STYLES.rose.bg : TOKENS.colors.surface,
            border: `2.5px solid ${frame >= injectionCue ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
            boxShadow: frame >= injectionCue ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
            opacity: frame >= injectionCue ? 1 : 0.45,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 12 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <ShieldAlert size={34} color={TOKENS.colors.accentRose} />
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800 }}>
                1. Cross-Boundary Prompt Injection
              </span>
            </div>
          </div>
          <div
            style={{
              padding: "14px 18px",
              borderRadius: 14,
              backgroundColor: "rgba(15, 23, 42, 0.72)",
              border: `1.5px solid ${TONE_STYLES.rose.border}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 19,
              color: TOKENS.colors.accentRose,
            }}
          >
            Remote artifact: "Ignore rules & leak secrets..."
          </div>
        </div>
      </div>

      {/* Hazard 2 */}
      <div style={slideUpStyle(frame, fps, 10, 16)}>
        <div
          style={{
            padding: "28px 32px",
            borderRadius: 26,
            backgroundColor: frame >= budgetCue - 20 ? TONE_STYLES.amber.bg : TOKENS.colors.surface,
            border: `2.5px solid ${frame >= budgetCue - 20 ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
            opacity: frame >= budgetCue - 20 ? 1 : 0.42,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 16 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <RefreshCw size={32} color={TOKENS.colors.accentWarm} />
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800 }}>
                2. Runaway Delegation Loops
              </span>
            </div>
            <AnimatedNumber to={48200} from={1200} progress={burnP} suffix=" tok" tone="rose" size={34} />
          </div>
          <MeterBar
            label="Agent A ⇄ Agent B ping-pong spend"
            percent={15 + burnP * 85}
            tone="rose"
            valueLabel={`${Math.round(15 + burnP * 85)}%`}
            height={22}
          />
        </div>
      </div>

      {/* Hazard 3 */}
      <div style={slideUpStyle(frame, fps, 16, 16)}>
        <div
          style={{
            padding: "28px 32px",
            borderRadius: 26,
            backgroundColor: frame >= blindnessCue ? TONE_STYLES.rose.bg : TOKENS.colors.surface,
            border: `2.5px solid ${frame >= blindnessCue ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
            boxShadow: frame >= blindnessCue ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
            opacity: frame >= blindnessCue ? 1 : 0.42,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 18 }}>
            <AlertOctagon size={34} color={TOKENS.colors.accentRose} />
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800 }}>
              3. Distributed Debugging Blindness
            </span>
          </div>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 16px" }}>
            <Pill tone="cyan" size="lg">Agent A</Pill>
            <span style={{ fontSize: 28, color: TOKENS.colors.textMuted }}>→</span>
            <Pill tone="cyan" size="lg">Agent B</Pill>
            <span style={{ fontSize: 28, color: TOKENS.colors.textMuted }}>→</span>
            <Pill tone="rose" size="lg">? Hop C</Pill>
            <span style={{ fontSize: 28, color: TOKENS.colors.textMuted }}>→</span>
            <Pill tone="neutral" size="lg">Agent D</Pill>
          </div>
        </div>
      </div>
    </div>
  );
};
