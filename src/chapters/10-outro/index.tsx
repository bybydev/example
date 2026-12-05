import React from "react";
import { FolderCode, Layers, Network } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, sceneWindow, slideUpStyle } from "../../ui/motion";
import { OutroScene } from "../../ui/OutroScene";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const OutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p29 = clips[0];
  const p30 = clips[1];

  const b29 = clipRange(p29, chapter.startFrame, 0, 680);
  const b30 = clipRange(p30, chapter.startFrame, b29.end, 440);
  const w29 = sceneWindow(frame, b29.start, b29.end);
  const w30 = sceneWindow(frame, b30.start, b30.end, { keepAtEnd: true });

  const progCue = cueFrame(p29, "Progressive", 130, chapter.startFrame);
  const foldersCue = cueFrame(p29, "folders", 290, chapter.startFrame);
  const composeCue = cueFrame(p29, "compose", 430, chapter.startFrame);
  const smallCue = cueFrame(p29, "small", 570, chapter.startFrame);

  return (
    <Stage chapterIndex="10" chapterTitle="Recap & Outro" tone="emerald">
      {/* Beat 29 SFX */}
      <Sfx name="pop-in" from={progCue} volume={0.3} />
      <Sfx name="pop-in" from={foldersCue} volume={0.3} />
      <Sfx name="pop-in" from={composeCue} volume={0.3} />
      <Sfx name="chime-positive" from={smallCue} durationInFrames={46} volume={0.32} />

      {/* BEAT 29: Three-Pillar Mental Model Recap */}
      <SceneBeat window={w29}>
        <div style={{ display: "flex", flexDirection: "column", gap: 46 }}>
          <div style={slideUpStyle(frame, fps, b29.start + 2, 16)}>
            <SectionTitle
              align="center"
              title="Agent Skills in Three Ideas"
              tone="emerald"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 40 }}>
            {[
              {
                num: "01",
                title: "Progressive Disclosure",
                badge: "~80 TOK IDLE",
                desc: "Keep a tiny metadata catalog in memory and pull full instructions only when a task matches.",
                tone: "cyan" as const,
                icon: <Layers size={42} color={TOKENS.colors.accent} />,
                active: frame >= progCue,
              },
              {
                num: "02",
                title: "Folders + Scripts",
                badge: "VERSIONED IN GIT",
                desc: "Package lean playbooks alongside deterministic scripts, references, and templates in plain files.",
                tone: "emerald" as const,
                icon: <FolderCode size={42} color={TOKENS.colors.accentEmerald} />,
                active: frame >= foldersCue,
              },
              {
                num: "03",
                title: "Clean Composition",
                badge: "FULL AGENT STACK",
                desc: "Pair Skills with MCP for external tools, Rules for universal conventions, and Subagents for isolation.",
                tone: "amber" as const,
                icon: <Network size={42} color={TOKENS.colors.accentWarm} />,
                active: frame >= composeCue,
              },
            ].map((p) => {
              const t = TONE_STYLES[p.tone];
              return (
                <div
                  key={p.num}
                  style={{
                    borderTop: `5px solid ${p.active ? t.main : TOKENS.colors.border}`,
                    backgroundColor: p.active ? TOKENS.colors.surface : "rgba(28,40,66,0.45)",
                    borderRadius: "8px 8px 26px 26px",
                    padding: "34px 32px",
                    boxShadow: p.active ? `0 0 42px ${t.glow}` : "none",
                    opacity: p.active ? 1 : 0.42,
                    display: "flex",
                    flexDirection: "column",
                    gap: 20,
                  }}
                >
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    {p.icon}
                    <Pill tone={p.tone} size="sm">
                      {p.badge}
                    </Pill>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                    {p.title}
                  </div>
                  <div style={{ fontSize: 21, lineHeight: 1.5, color: TOKENS.colors.textSecondary }}>
                    {p.desc}
                  </div>
                </div>
              );
            })}
          </div>

          <div
            style={{
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 44,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
              opacity: fadeIn(frame, smallCue, 14),
            }}
          >
            Start small: turn 1 repetitive workflow from your week into a clean, tested skill!
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 30: Reusable Evergreen Spokio Studio Outro */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          pointerEvents: w30.visible ? "auto" : "none",
        }}
      >
        <OutroScene
          clip={p30}
          chapterStartFrame={chapter.startFrame}
          durationInFrames={chapter.durationInFrames}
          likeWord="like"
          subscribeWord="subscribe"
          commentWord="comment"
          signoffWord="next"
          headline="Thanks for watching!"
          signoff="See you in the next one!"
        />
      </div>
    </Stage>
  );
};
