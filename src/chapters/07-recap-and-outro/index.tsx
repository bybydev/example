import React from "react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, sceneWindow, slideUpStyle } from "../../ui/motion";
import { OutroScene } from "../../ui/OutroScene";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import { useCurrentFrame, useVideoConfig } from "remotion";
import type { ChapterComponentProps } from "../index";

const ROWS: { text: string; tone: SemanticTone; cue: string }[] = [
  { text: "1. Thin ~100-Line Map, Not a Giant Manual", tone: "cyan", cue: "manual" },
  { text: "2. Pair Upfront Guides With Deterministic Sensors", tone: "cyan", cue: "sensors" },
  { text: "3. Trace Failures → Scripts & Actionable Linters", tone: "emerald", cue: "linters" },
  { text: "4. Pin Container Resources + Verify Live App", tone: "emerald", cue: "live" },
  { text: "5. Measure Cost & Delete Outdated Scaffolding", tone: "amber", cue: "delete" },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const c16 = clips[0];
  const c17 = clips[1];
  const b16 = clipRange(c16, chapter.startFrame, 0, chapter.durationInFrames);
  const b17 = clipRange(c17, chapter.startFrame, b16.end, chapter.durationInFrames);
  const d16 = c16?.durationInFrames ?? 300;

  const cues = ROWS.map((r, i) =>
    cueFrame(c16, r.cue, Math.round(d16 * (0.2 + i * 0.16)), chapter.startFrame)
  );

  const w16 = sceneWindow(frame, b16.start, b16.end);
  const deleteCue = cues[4];

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={cues[0]} volume={0.26} />
      <Sfx name="pop-in" from={cues[1]} volume={0.26} />
      <Sfx name="pop-in" from={cues[2]} volume={0.26} />
      <Sfx name="pop-in" from={cues[3]} volume={0.26} />
      <Sfx name="success-ding" from={deleteCue} durationInFrames={36} volume={0.28} />

      {/* Paragraph 16 — 5-rule playbook, fixed-height rows, flex-start so nothing jumps */}
      <SceneBeat window={w16}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "stretch", justifyContent: "flex-start", paddingTop: 20, width: 1320, margin: "0 auto" }}>
          <SectionTitle title="The 5-Rule Harness Engineering Playbook" tone="emerald" align="center" style={{ marginBottom: 26 }} />
          <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
            {ROWS.map((row, i) => {
              const cue = cues[i];
              const t = TONE_STYLES[row.tone];
              return (
                <div key={row.text} style={{ height: 92 }}>
                  {frame >= cue ? (
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, cue, 20),
                        height: 92,
                        borderRadius: 20,
                        backgroundColor: TOKENS.colors.surface,
                        border: `2px solid ${t.border}`,
                        boxShadow: `0 0 26px ${t.glow}`,
                        display: "flex",
                        alignItems: "center",
                        padding: "0 30px",
                      }}
                    >
                      <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, color: TOKENS.colors.textPrimary }}>{row.text}</span>
                    </div>
                  ) : (
                    <div style={{ height: 92, display: "flex", alignItems: "center", justifyContent: "center" }}>
                      {i === 0 ? <Pill tone="emerald" size="lg">THE PLAYBOOK — 5 RULES</Pill> : null}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
          {frame >= deleteCue ? (
            <div style={{ ...slideUpStyle(frame, fps, deleteCue + 14, 18), display: "flex", justifyContent: "center", marginTop: 26 }}>
              <Pill tone="emerald" size="lg">Well-Harnessed Agent &gt; Unconstrained Frontier Model</Pill>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* Paragraph 17 — CTA-only OutroScene */}
      <OutroScene clip={c17} chapterStartFrame={chapter.startFrame} durationInFrames={chapter.durationInFrames} startFrame={b17.start} />
    </Stage>
  );
};
