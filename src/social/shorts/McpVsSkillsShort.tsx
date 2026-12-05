import React from "react";
import { ArrowDown, BookOpen, Wrench } from "lucide-react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CheckRow } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import { cueFrame, fadeIn } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const McpVsSkillsShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();

  const authCue = cueFrame(clip, "authenticated", 260, startGlobal);
  const playbookCue = cueFrame(clip, "playbook", 420, startGlobal);
  const queriesCue = cueFrame(clip, "queries", 600, startGlobal);
  const rollbackCue = cueFrame(clip, "rollback", 760, startGlobal);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 24, width: "100%" }}>
      <Sfx name="magnetic-snap" from={authCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={playbookCue} volume={0.32} />
      <Sfx name="data-blip" from={queriesCue} volume={0.28} />
      <Sfx name="success-ding" from={rollbackCue} durationInFrames={36} volume={0.3} />

      {/* Top Card: MCP = Hands */}
      <div
        style={{
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${frame >= authCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
          borderRadius: 28,
          padding: "30px 32px",
          boxShadow: frame >= authCue ? `0 0 40px ${TOKENS.colors.accentWarmGlow}` : "none",
          display: "flex",
          flexDirection: "column",
          gap: 20,
        }}
      >
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <Wrench size={34} color={TOKENS.colors.accentWarm} />
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700 }}>
              MCP = Hands
            </span>
          </div>
          <BrandLogo name="mcp" size={38} badge tone="amber" />
        </div>

        <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
          <BrandChip name="postgres" size={24} tone={frame >= queriesCue ? "amber" : "neutral"} />
          <BrandChip name="github" size={24} />
          <Pill tone="amber" size="md">
            Slack API
          </Pill>
        </div>

        <div
          style={{
            padding: "16px 20px",
            borderRadius: 16,
            backgroundColor: TOKENS.colors.surfaceMuted,
            border: `1.5px solid ${
              frame >= queriesCue ? TOKENS.colors.accentWarm : TOKENS.colors.border
            }`,
            fontFamily: TOKENS.fonts.mono,
            fontSize: 21,
            color: TOKENS.colors.accentWarm,
          }}
        >
          postgres.query(&quot;ALTER TABLE orders ...&quot;)
        </div>
      </div>

      {/* Vertical Composition Connector */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          gap: 12,
          color: TOKENS.colors.accent,
          fontFamily: TOKENS.fonts.mono,
          fontSize: 18,
          fontWeight: 800,
        }}
      >
        <ArrowDown size={26} color={TOKENS.colors.accent} />
        <span>LAYER TEAM PLAYBOOK ON TOP</span>
        <ArrowDown size={26} color={TOKENS.colors.accent} />
      </div>

      {/* Bottom Card: Skill = Playbook */}
      <div
        style={{
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${frame >= playbookCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
          borderRadius: 28,
          padding: "30px 32px",
          boxShadow: frame >= playbookCue ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
          display: "flex",
          flexDirection: "column",
          gap: 18,
        }}
      >
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <BookOpen size={34} color={TOKENS.colors.accent} />
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700 }}>
              Skill = Playbook
            </span>
          </div>
          <Pill tone="cyan" size="sm">
            safe-migration/SKILL.md
          </Pill>
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <CheckRow
            label="1. Enforce lock_timeout guard"
            status="REQUIRED"
            tone="emerald"
            active={frame >= rollbackCue - 42}
          />
          <CheckRow
            label="2. Test staging preview first"
            status="VERIFIED"
            tone="emerald"
            active={frame >= rollbackCue - 18}
          />
          <CheckRow
            label="3. Write rollback SQL plan"
            status="READY"
            tone="emerald"
            active={frame >= rollbackCue}
          />
        </div>
      </div>

      {/* Bottom Synthesis Pill */}
      <div
        style={{
          alignSelf: "center",
          padding: "16px 30px",
          borderRadius: 999,
          backgroundColor: TONE_STYLES.emerald.bg,
          border: `2px solid ${TOKENS.colors.accentEmerald}`,
          fontFamily: TOKENS.fonts.display,
          fontSize: 28,
          fontWeight: 700,
          opacity: fadeIn(frame, rollbackCue, 14),
        }}
      >
        <span style={{ color: TOKENS.colors.accentWarm }}>MCP</span> = Capability ·{" "}
        <span style={{ color: TOKENS.colors.accent }}>Skills</span> = Judgment
      </div>
    </div>
  );
};
