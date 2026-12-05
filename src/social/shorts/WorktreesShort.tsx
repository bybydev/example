import React from "react";
import { CheckCircle2, GitBranch, ShieldCheck } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { cueFrame, springAt } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const WorktreesShort: React.FC<PortraitShortSceneProps> = ({ clip, startGlobal }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const worktreesCue = cueFrame(clip, "worktrees", 40, startGlobal);
  const cachingCue = cueFrame(clip, "caching", 250, startGlobal);
  const onboardingCue = cueFrame(clip, "onboarding", 370, startGlobal);
  const databaseCue = cueFrame(clip, "database", 500, startGlobal);
  const deletesCue = cueFrame(clip, "deletes", 690, startGlobal);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 22, width: "100%" }}>
      <Sfx name="pop-in" from={worktreesCue} volume={0.28} />
      <Sfx name="data-blip" from={cachingCue} volume={0.3} />
      <Sfx name="data-blip" from={onboardingCue} volume={0.3} />
      <Sfx name="data-blip" from={databaseCue} volume={0.3} />
      <Sfx name="swish" from={deletesCue} volume={0.28} />

      {/* Top Shared .git Core */}
      <div
        style={{
          padding: "24px 28px",
          borderRadius: 24,
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${TOKENS.colors.accent}`,
          boxShadow: `0 0 32px ${TOKENS.colors.accentGlow}`,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
          <GitBranch size={36} color={TOKENS.colors.accent} />
          <div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 28, fontWeight: 800 }}>
              Shared .git Core
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
              1 repo history · 0 duplicate clones
            </div>
          </div>
        </div>
        <Pill tone="emerald" size="sm">
          <ShieldCheck size={16} />
          main SAFE
        </Pill>
      </div>

      {/* 3 Isolated Worktree Pods Stacked Vertically */}
      {[
        {
          dir: "../wt-cache",
          branch: "feat/checkout-cache",
          task: "Worker 1 · Checkout caching",
          cue: cachingCue,
        },
        {
          dir: "../wt-email",
          branch: "feat/onboarding-email",
          task: "Worker 2 · Onboarding emails",
          cue: onboardingCue,
        },
        {
          dir: "../wt-tests",
          branch: "test/db-coverage",
          task: "Worker 3 · Missing DB tests",
          cue: databaseCue,
        },
      ].map((pod) => {
        const active = frame >= pod.cue;
        const sp = springAt(frame, fps, pod.cue);
        return (
          <div
            key={pod.dir}
            style={{
              padding: "24px 28px",
              borderRadius: 22,
              backgroundColor: active ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted,
              border: `2px solid ${active ? TOKENS.colors.accent : TOKENS.colors.border}`,
              boxShadow: active ? `0 0 28px ${TOKENS.colors.accentGlow}` : "none",
              opacity: active ? sp : 0.25,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
            }}
          >
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 25, fontWeight: 800 }}>
                  {pod.dir}
                </span>
                <Pill tone="cyan" size="sm">
                  {pod.branch}
                </Pill>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.sans, fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                {pod.task} · own build &amp; tests
              </div>
            </div>
            {active ? <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} /> : null}
          </div>
        );
      })}

      {/* Bottom 1-Command Teardown */}
      <div
        style={{
          padding: "20px 26px",
          borderRadius: 18,
          backgroundColor: frame >= deletesCue ? TONE_STYLES.emerald.bg : TOKENS.colors.surfaceMuted,
          border: `2px solid ${frame >= deletesCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
          fontFamily: TOKENS.fonts.mono,
          fontSize: 20,
          fontWeight: 700,
          color: frame >= deletesCue ? TOKENS.colors.accentEmerald : TOKENS.colors.textSecondary,
          textAlign: "center",
        }}
      >
        $ git worktree remove ../wt-cache ✓
      </div>
    </div>
  );
};
