import React from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS } from "../../theme/tokens";
import { clipRange, cueFrame, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import type { SemanticTone } from "../../theme/tokens";

const ROWS: Array<{ n: string; title: string; detail: string; tone: SemanticTone; cueWord: string; fallback: number }> = [
  { n: "1", title: "Machine-Enforced Boundaries Up Front", detail: "Automated import contracts — agents copy clean patterns from day one", tone: "cyan", cueWord: "boundaries", fallback: 241 },
  { n: "2", title: "Structural CI & IDE Tripwires", detail: "Duplication, reuse, and error-masking gates in CI and the editor", tone: "cyan", cueWord: "tripwires", fallback: 437 },
  { n: "3", title: "Dedicated Refactoring & Legacy Budget", detail: "Protected capacity so legacy modules stop calcifying untouched", tone: "amber", cueWord: "budget", fallback: 696 },
  { n: "4", title: "TDD-Guarded Generative Ref-AI-ctoring", detail: "Pay down existing debt instead of only shipping new layers", tone: "emerald", cueWord: "driven", fallback: 845 },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const recap = clips[0];
  const outro = clips[1];
  const b16 = clipRange(recap, chapter.startFrame, 0, chapter.durationInFrames);
  const cues = ROWS.map((r) => cueFrame(recap, r.cueWord, r.fallback, chapter.startFrame));
  const changeCue = cueFrame(recap, "change", 1150, chapter.startFrame) - 36;

  const w16 = sceneWindow(frame, b16.start, b16.end);

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={cues[0]} volume={0.28} />
      <Sfx name="pop-in" from={cues[1]} volume={0.28} />
      <Sfx name="pop-in" from={cues[2]} volume={0.28} />
      <Sfx name="pop-in" from={cues[3]} volume={0.28} />
      <Sfx name="success-ding" from={changeCue} volume={0.3} />

      <SceneBeat window={w16}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <SectionTitle title="The Anti-Debt Playbook for Autonomous Coding" tone="emerald" style={{ marginBottom: 0 }} />
          <div style={{ height: 42, display: "flex", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b16.start + 8, 16)}>
              <span style={{ fontSize: 24, color: TOKENS.colors.textSecondary }}>Want the speed without drowning in the hidden tax? Put four guardrails in place now:</span>
            </div>
          </div>
          <div style={{ display: "flex", flexDirection: "column", justifyContent: "flex-start", gap: 16 }}>
            {ROWS.map((row, i) => (
              <div key={row.n} style={slideUpStyle(frame, fps, cues[i], 20)}>
                <div style={{ height: 104, borderRadius: 18, border: `2px solid ${TOKENS.colors.borderStrong}`, backgroundColor: TOKENS.colors.surface, display: "flex", alignItems: "center", gap: 22, padding: "0 28px" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 30, fontWeight: 900, color: TOKENS.colors.textPrimary, width: 44, height: 44, borderRadius: 999, border: `2px solid ${TOKENS.colors.borderStrong}`, display: "flex", alignItems: "center", justifyContent: "center", flexShrink: 0 }}>{row.n}</span>
                  <div style={{ flex: 1 }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>{row.title}</div>
                    <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 3 }}>{row.detail}</div>
                  </div>
                  <Pill tone={row.tone} size="sm">{row.tone === "emerald" ? "PAY DOWN" : row.tone === "amber" ? "BUDGET" : "ENFORCE"}</Pill>
                </div>
              </div>
            ))}
          </div>
          <div style={{ height: 92 }}>
            <div style={slideUpStyle(frame, fps, changeCue, 20)}>
              <div style={{ height: 92, borderRadius: 18, border: `2px solid ${TOKENS.colors.accentEmerald}`, backgroundColor: "rgba(52,211,153,0.12)", boxShadow: `0 0 36px ${TOKENS.colors.accentEmeraldGlow}`, display: "flex", alignItems: "center", justifyContent: "center", padding: "0 32px", textAlign: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                  True speed = how fast you can still change code next year
                </span>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      <OutroScene clip={outro} chapterStartFrame={chapter.startFrame} durationInFrames={chapter.durationInFrames} />
    </Stage>
  );
};
