import React from "react";
import { FileCheck2, GitBranch, ShieldCheck } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import { clipRange, cueFrame, fadeIn, sceneWindow, springAt } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const OutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);

  const specsCue = cueFrame(clip, "specifications", 140, chapter.startFrame);
  const isolatedCue = cueFrame(clip, "isolated", 220, chapter.startFrame);
  const verificationCue = cueFrame(clip, "verification", 310, chapter.startFrame);
  const likeCue = cueFrame(clip, "like", 580, chapter.startFrame);

  // Recap beat owns the first half of the outro paragraph, then hands off seamlessly to <OutroScene />
  const recapEnd = Math.max(verificationCue + 40, likeCue - 18);
  const recapWindow = sceneWindow(frame, beat.start, recapEnd, { fadeInFrames: 10, fadeOutFrames: 12 });
  const showOutroScene = frame >= recapEnd - 6;

  return (
    <Stage chapterIndex="08" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={specsCue} volume={0.28} />
      <Sfx name="pop-in" from={isolatedCue} volume={0.28} />
      <Sfx name="success-ding" from={verificationCue} durationInFrames={34} volume={0.3} />

      {/* First half: 3 Durable Habits Recap */}
      <SceneBeat window={recapWindow}>
        <div style={{ display: "flex", flexDirection: "column", gap: 44, alignItems: "center", width: "100%" }}>
          <SectionTitle
            eyebrow="THE SOLO FACTORY MENTAL MODEL"
            title="Three Habits That Ship While You Sleep"
            tone="emerald"
            align="center"
            style={{ marginBottom: 0 }}
          />

          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 36, width: "100%" }}>
            {[
              {
                num: "01",
                icon: FileCheck2,
                title: "Clear Specs",
                detail: "Scoped tickets + concise AGENTS.md bound every task before code starts.",
                tone: "cyan" as const,
                cue: specsCue,
              },
              {
                num: "02",
                icon: GitBranch,
                title: "Isolated Workers",
                detail: "Git worktrees, Docker pods, and smart model routing run cheaply in parallel.",
                tone: "cyan" as const,
                cue: isolatedCue,
              },
              {
                num: "03",
                icon: ShieldCheck,
                title: "Ruthless Verification",
                detail: "Deterministic CI, hidden holdouts, and clean-context review guard main.",
                tone: "emerald" as const,
                cue: verificationCue,
              },
            ].map((habit) => {
              const active = frame >= habit.cue;
              const sp = springAt(frame, fps, habit.cue);
              const ht = TONE_STYLES[habit.tone];
              return (
                <div
                  key={habit.num}
                  style={{
                    padding: "36px 32px",
                    borderRadius: 26,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2.5px solid ${active ? ht.main : TOKENS.colors.border}`,
                    boxShadow: active ? `0 0 36px ${ht.glow}` : "none",
                    transform: `translateY(${active ? interpolate(sp, [0, 1], [12, 0]) : 0}px)`,
                    opacity: active ? 1 : 0.35,
                    display: "flex",
                    flexDirection: "column",
                    gap: 18,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                    <Pill tone={habit.tone} size="md">
                      HABIT {habit.num}
                    </Pill>
                    <habit.icon size={32} color={ht.main} />
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                    {habit.title}
                  </div>
                  <div style={{ fontSize: 21, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                    {habit.detail}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* Second half: Official Spokio Studio OutroScene with YouTube End-Screen Safe Zones */}
      {showOutroScene ? (
        <div
          style={{
            position: "absolute",
            inset: 0,
            opacity: fadeIn(frame, recapEnd - 4, 12),
          }}
        >
          <OutroScene
            clip={clip}
            chapterStartFrame={chapter.startFrame}
            durationInFrames={chapter.durationInFrames}
            likeWord="like"
            subscribeWord="subscribe"
            commentWord="comments"
            signoffWord="next"
            headline="Thanks for watching!"
            signoff="See you in the next one!"
          />
        </div>
      ) : null}
    </Stage>
  );
};
