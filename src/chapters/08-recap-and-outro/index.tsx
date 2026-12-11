import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { CheckCircle2 } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { SceneBeat, SectionTitle } from "../../ui/primitives";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, Reveal, Tag } from "../shared";

const ROWS: {
  level: string;
  name: string;
  detail: string;
  tone: SemanticTone;
}[] = [
  { level: "L1", name: "Assisted Coding", detail: "fix the review wall", tone: "amber" },
  { level: "L2", name: "Verification Loops", detail: "win: automated polish", tone: "cyan" },
  { level: "L3", name: "Event Pipelines", detail: "win: signal-driven scale", tone: "cyan" },
  { level: "L4", name: "Dark Factory", detail: "needs holdouts + twins", tone: "emerald" },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);

  const buriedCue = cueFrame(clipA, "buried", 220, chapter.startFrame);
  const noiseCue = cueFrame(clipA, "noise", 409, chapter.startFrame);
  const blueprintsCue = cueFrame(clipA, "blueprints", 547, chapter.startFrame);
  const twinsCue = cueFrame(clipA, "twins", 809, chapter.startFrame);
  const sandboxCue = cueFrame(clipA, "sandbox", 987, chapter.startFrame, 0);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const rowCues = [buriedCue, noiseCue, blueprintsCue, twinsCue];
  const dimLaterRows = interpolate(progressBetween(frame, sandboxCue, sandboxCue + 30), [0, 1], [1, 0.55]);

  return (
    <Stage chapterIndex="08" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={buriedCue} volume={0.28} />
      <Sfx name="pop-in" from={noiseCue} volume={0.26} />
      <Sfx name="pop-in" from={blueprintsCue} volume={0.26} />
      <Sfx name="pop-in" from={twinsCue} volume={0.28} />
      <Sfx name="success-ding" from={sandboxCue} volume={0.3} />

      {/* ---------- P18: diagnostic recap scorecard (spacious thesis) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="DIAGNOSTIC SCORECARD"
              title="Diagnostic Recap & First Step"
              tone="emerald"
              style={{ marginBottom: 0 }}
            />
          </div>

          {/* fixed-height rows, flex-start so earlier rows never jump */}
          <div
            style={{
              position: "absolute",
              left: 240,
              top: 170,
              width: 1200,
              display: "flex",
              flexDirection: "column",
              gap: 18,
            }}
          >
            {ROWS.map((row, i) => {
              const t = TONE_STYLES[row.tone];
              const rowOpacity = i >= 2 ? dimLaterRows : 1;
              return (
                <div key={row.level} style={{ height: 104 }}>
                  {frame >= rowCues[i] ? (
                    <Reveal frame={frame} fps={fps} start={rowCues[i]} distance={18} style={{ height: "100%" }}>
                      <div
                        style={{
                          height: "100%",
                          borderRadius: 18,
                          border: `2px solid ${t.border}`,
                          backgroundColor: TOKENS.colors.surface,
                          boxShadow: `0 0 24px ${t.glow}`,
                          padding: "0 30px",
                          display: "flex",
                          alignItems: "center",
                          gap: 26,
                          opacity: rowOpacity,
                        }}
                      >
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 36,
                            fontWeight: 800,
                            color: t.main,
                            width: 86,
                            flexShrink: 0,
                          }}
                        >
                          {row.level}
                        </span>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.display,
                            fontSize: 29,
                            fontWeight: 700,
                            color: TOKENS.colors.textPrimary,
                            width: 430,
                            flexShrink: 0,
                          }}
                        >
                          {row.name}
                        </span>
                        <span style={{ fontSize: 23, color: TOKENS.colors.textSecondary }}>{row.detail}</span>
                      </div>
                    </Reveal>
                  ) : null}
                </div>
              );
            })}
          </div>

          {/* first-step action banner on "sandbox" */}
          <div style={{ position: "absolute", left: 190, top: 700, width: 1300, height: 120 }}>
            {frame >= sandboxCue ? (
              <Reveal frame={frame} fps={fps} start={sandboxCue} distance={20} style={{ height: "100%" }}>
                <div
                  style={{
                    height: "100%",
                    borderRadius: 20,
                    border: `2.5px solid ${TOKENS.colors.accentEmerald}`,
                    backgroundColor: "rgba(52,211,153,0.12)",
                    boxShadow: `0 0 40px ${TOKENS.colors.accentEmeraldGlow}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 16,
                    padding: "0 36px",
                    textAlign: "center",
                  }}
                >
                  <CheckCircle2 size={34} color={TOKENS.colors.accentEmerald} />
                  <span style={{ fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary, lineHeight: 1.35 }}>
                    First move: one reproducible sandbox + turn top review comments into CI rules
                  </span>
                </div>
              </Reveal>
            ) : (
              <div style={{ height: "100%", display: "flex", alignItems: "center", justifyContent: "center" }}>
                <span style={{ opacity: 0.55 + 0.45 * pulse(frame, beatA.start + 12, 54) }}>
                  <Tag tone="neutral" size={19}>
                    where does your team sit?
                  </Tag>
                </span>
              </div>
            )}
          </div>
        </div>
      </SceneBeat>

      {/* ---------- P19: CTA-only outro ---------- */}
      <OutroScene
        clip={clipB}
        chapterStartFrame={chapter.startFrame}
        durationInFrames={chapter.durationInFrames}
        startFrame={beatB.start}
      />
    </Stage>
  );
};
