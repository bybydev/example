import React from "react";
import { Check } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { SceneBeat, SectionTitle } from "../../ui/primitives";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const ROWS: Array<{ num: string; title: string; sub: string; tone: SemanticTone; cue: string; fallback: number }> = [
  { num: "1", title: "Risk-Tiered Review Routing", sub: "Route by risk — not uniform ceremony", tone: "emerald", cue: "tier", fallback: 193 },
  { num: "2", title: "Dual-Pass Pre-PR AI Review + Base-Branch REVIEW.md", sub: "Shift checks left, govern from the base branch", tone: "cyan", cue: "policy", fallback: 421 },
  { num: "3", title: "Small Stacked Diffs (<400 LOC) + Execution Evidence", sub: "Slice big features, prove execution", tone: "cyan", cue: "stacked", fallback: 514 },
  { num: "4", title: "Review Specs & Test Diffs First", sub: "Intent before generation, tests before code", tone: "emerald", cue: "test", fallback: 703 },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const recapClip = clips[0];
  const beat = clipRange(recapClip, chapter.startFrame, 0, chapter.durationInFrames);
  const window = sceneWindow(frame, beat.start, beat.end, {});
  const cappedCue = cueFrame(recapClip, "capped", 889, chapter.startFrame);
  const bannerP = springAt(frame, fps, cappedCue);
  const cues = ROWS.map((row) => cueFrame(recapClip, row.cue, row.fallback, chapter.startFrame));

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={cues[0]} volume={0.3} />
      <Sfx name="pop-in" from={cues[1]} volume={0.3} />
      <Sfx name="pop-in" from={cues[2]} volume={0.3} />
      <Sfx name="pop-in" from={cues[3]} volume={0.3} />
      <Sfx name="success-ding" from={cappedCue} volume={0.3} />

      <SceneBeat window={window}>
        <div style={{ width: "100%", maxWidth: 1320, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat.start + 6, 18)}>
            <SectionTitle title="The Modern Review Playbook" tone="emerald" style={{ marginBottom: 28 }} />
          </div>
          <div style={{ display: "flex", flexDirection: "column", gap: 18, justifyContent: "flex-start", minHeight: 520, position: "relative" }}>
            {frame < cues[0] ? (
              <div style={{ position: "absolute", left: 0, right: 0, top: 170, display: "flex", justifyContent: "center", opacity: 1 - progressBetween(frame, cues[0] - 18, cues[0]) }}>
                <div style={slideUpStyle(frame, fps, beat.start + 14, 18)}>
                  <div style={{ padding: "24px 38px", borderRadius: 999, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.emerald.border}`, fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                    Unblock code review in an AI-first team
                  </div>
                </div>
              </div>
            ) : null}
            {ROWS.map((row, idx) => {
              const p = springAt(frame, fps, cues[idx]);
              const t = TONE_STYLES[row.tone];
              return (
                <div
                  key={row.num}
                  style={{
                    opacity: p,
                    transform: `translateY(${interpolate(p, [0, 1], [22, 0])}px)`,
                    minHeight: 112,
                    borderRadius: 20,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${t.border}`,
                    boxShadow: p > 0.6 ? `0 0 28px ${t.glow}` : "none",
                    padding: "22px 28px",
                    display: "flex",
                    alignItems: "center",
                    gap: 22,
                  }}
                >
                  <span
                    style={{
                      width: 64,
                      height: 64,
                      borderRadius: "50%",
                      backgroundColor: t.bg,
                      border: `2px solid ${t.main}`,
                      color: t.main,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 30,
                      fontWeight: 800,
                      flexShrink: 0,
                    }}
                  >
                    {row.num}
                  </span>
                  <div style={{ flex: 1 }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{row.title}</div>
                    <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>{row.sub}</div>
                  </div>
                  <Check size={34} color={t.main} />
                </div>
              );
            })}
          </div>
          <div style={{ minHeight: 110, marginTop: 20, display: "flex", justifyContent: "center" }}>
            {bannerP > 0.01 ? (
              <div
                style={{
                  opacity: bannerP,
                  transform: `scale(${interpolate(bannerP, [0, 1], [0.92, 1])})`,
                  padding: "24px 36px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 34,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                  textAlign: "center",
                }}
              >
                Delivery speed = how intelligently you allocate human attention
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>

      <OutroScene clip={clips[1]} chapterStartFrame={chapter.startFrame} durationInFrames={chapter.durationInFrames} />
    </Stage>
  );
};
