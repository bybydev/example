import React from "react";
import { Compass, Layers, Lock, Workflow } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS } from "../../theme/tokens";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import { NodeBox } from "../../ui/diagrams";
import { clipRange, cueFrame, sceneWindow, slideUpStyle } from "../../ui/motion";
import { SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const OutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p25, p26] = clips;
  const b25 = clipRange(p25, chapter.startFrame, 0, 620);

  // Beat 25 cues (P25)
  const verticallyCue = cueFrame(p25, "vertically", 130, chapter.startFrame);
  const discoveryCue = cueFrame(p25, "discovery", 270, chapter.startFrame);
  const statefulCue = cueFrame(p25, "stateful", 400, chapter.startFrame);
  const opacityCue = cueFrame(p25, "opacity", 530, chapter.startFrame);

  const w25 = sceneWindow(frame, b25.start, b25.end);

  const rules = [
    {
      num: "01",
      tag: "COMPLEMENTARY AXES",
      title: "MCP Vertical · A2A Horizontal",
      subtitle: "MCP connects an agent down to tools; A2A connects independent peers across teams.",
      tone: "amber" as const,
      icon: <Layers size={28} color={TOKENS.colors.accentWarm} />,
      active: frame >= verticallyCue,
    },
    {
      num: "02",
      tag: "OPEN DISCOVERY",
      title: "Agent Card Passport",
      subtitle: "Publish skills, modalities, capabilities & auth metadata at /.well-known/agent-card.json.",
      tone: "cyan" as const,
      icon: <Compass size={28} color={TOKENS.colors.accent} />,
      active: frame >= discoveryCue,
    },
    {
      num: "03",
      tag: "ASYNC FIRST",
      title: "Stateful Tasks & Artifacts",
      subtitle: "Track submitted → working ⇄ input-required → completed over JSON-RPC, SSE, or push webhooks.",
      tone: "cyan" as const,
      icon: <Workflow size={28} color={TOKENS.colors.accent} />,
      active: frame >= statefulCue,
    },
    {
      num: "04",
      tag: "ENTERPRISE TRUST",
      title: "Opaque & Secure by Design",
      subtitle: "Internal prompts and tool secrets stay sealed behind OAuth, mTLS & validated schemas.",
      tone: "emerald" as const,
      icon: <Lock size={28} color={TOKENS.colors.accentEmerald} />,
      active: frame >= opacityCue,
    },
  ];

  return (
    <Stage chapterIndex="09" chapterTitle="Recap & Next Steps" tone="emerald">
      {/* Beat 25 SFX */}
      <Sfx name="pop-in" from={verticallyCue} volume={0.28} />
      <Sfx name="pop-in" from={discoveryCue} volume={0.28} />
      <Sfx name="pop-in" from={statefulCue} volume={0.28} />
      <Sfx name="chime-positive" from={opacityCue} durationInFrames={38} volume={0.3} />

      {/* BEAT 25: 4-Rule Mental Model Recap */}
      <SceneBeat window={w25}>
        <div style={slideUpStyle(frame, fps, b25.start + 2, 14)}>
          <SectionTitle title="A2A Mental Model in Four Rules" tone="emerald" align="center" style={{ marginBottom: 36 }} />
        </div>

        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            gap: 32,
            width: 1620,
            margin: "0 auto",
          }}
        >
          {rules.map((r) => (
            <div key={r.num} style={{ opacity: r.active ? 1 : 0.36 }}>
              <NodeBox
                tag={`${r.num} · ${r.tag}`}
                title={r.title}
                subtitle={r.subtitle}
                tone={r.tone}
                glow={r.active}
                style={{ minHeight: 215 }}
              >
                <div style={{ marginTop: 16 }}>{r.icon}</div>
              </NodeBox>
            </div>
          ))}
        </div>
      </SceneBeat>

      {/* BEAT 26: Reusable Spokio Studio Evergreen Outro (keepAtEnd built in) */}
      <OutroScene
        clip={p26}
        chapterStartFrame={chapter.startFrame}
        durationInFrames={chapter.durationInFrames}
        likeWord="like"
        subscribeWord="subscribe"
        commentWord="comment"
        signoffWord="next"
        headline="Thanks for watching!"
        signoff="See you in the next one!"
      />
    </Stage>
  );
};
