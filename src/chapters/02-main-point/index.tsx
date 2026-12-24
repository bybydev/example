import React from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import {
  clipRange,
  cueFrame,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import {
  CheckRow,
  CodePanel,
  NodeBox,
  SvgLink,
  SvgPacket,
} from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import {
  DataChip,
  MeterBar,
  SceneBeat,
} from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const SCRIPT_LINES: CodeLine[] = [
  { text: "# content/voiceover.md", tone: "neutral" },
  { text: "" },
  { text: "Welcome to this video. Replace this", tone: "cyan", highlight: true },
  { text: "hook paragraph with your real narration.", tone: "cyan" },
  { text: "" },
  { text: "Here is the main point. Split your", tone: "amber", highlight: true },
  { text: "script into one paragraph per blank line.", tone: "amber" },
  { text: "" },
  { text: "If this helped, hit like, subscribe...", tone: "emerald", highlight: true },
];

/**
 * Example of a BUSY diagram beat:
 * - No static SectionTitle or eyebrow chrome — the diagram owns the full 1920x1080 canvas.
 * - Labels live cleanly inside the CodePanel, NodeBox, and CheckRow primitives.
 */
export const MainPointChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const firstClip = clips[0];
  const beat = clipRange(firstClip, chapter.startFrame, 0, chapter.durationInFrames);
  const splitCue = cueFrame(firstClip, "Split", 58, chapter.startFrame);
  const mapsCue = cueFrame(firstClip, "maps", 160, chapter.startFrame);
  const voiceoverCue = cueFrame(firstClip, "voiceover", 185, chapter.startFrame);
  const whisperCue = cueFrame(firstClip, "Whisper", 220, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { keepAtEnd: true });
  const codeReveal = progressBetween(frame, beat.start + 10, splitCue + 55);
  const linkProgress = progressBetween(frame, mapsCue, mapsCue + 24);
  const audioPacket = progressBetween(frame, voiceoverCue, voiceoverCue + 28);
  const timingPacket = progressBetween(frame, whisperCue, whisperCue + 28);
  const alignmentPercent = 100 * progressBetween(frame, whisperCue, whisperCue + 36);

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="amber">
      <Sfx name="slide" from={splitCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={mapsCue} volume={0.3} />
      <Sfx name="data-blip" from={voiceoverCue} volume={0.28} />
      <Sfx name="success-ding" from={whisperCue} volume={0.28} />

      <SceneBeat window={window}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.05fr 160px 1fr",
            alignItems: "center",
          }}
        >
          {/* Left: Source voiceover script */}
          <div style={slideUpStyle(frame, fps, beat.start + 6, 22)}>
            <CodePanel
              title="content/voiceover.md"
              badge="3 PARAGRAPHS"
              tone="cyan"
              lines={SCRIPT_LINES}
              revealProgress={codeReveal}
              fontSize={21}
            />
          </div>

          {/* Center: Animated SVG connectors & packets */}
          <svg
            width={160}
            height={380}
            viewBox="0 0 160 380"
            style={{ overflow: "visible" }}
          >
            <SvgLink
              x1={8}
              y1={174}
              x2={152}
              y2={92}
              progress={linkProgress}
              tone="amber"
              strokeWidth={3.5}
              arrow
            />
            <SvgLink
              x1={8}
              y1={206}
              x2={152}
              y2={288}
              progress={linkProgress}
              tone="emerald"
              strokeWidth={3.5}
              arrow
            />
            <SvgPacket
              x1={8}
              y1={174}
              x2={152}
              y2={92}
              progress={audioPacket}
              tone="amber"
              radius={10}
              label="MP3"
            />
            <SvgPacket
              x1={8}
              y1={206}
              x2={152}
              y2={288}
              progress={timingPacket}
              tone="emerald"
              radius={10}
              label="JSON"
            />
          </svg>

          {/* Right: Generated audio & timing outputs */}
          <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
            <div style={slideUpStyle(frame, fps, beat.start + 18, 20)}>
              <NodeBox
                tag="VOICEOVER CLIPS"
                title="public/voiceover/*.mp3"
                subtitle="Normalized narration clips sequenced by VoiceoverTrack"
                tone="amber"
                glow={frame >= voiceoverCue}
              >
                <div style={{ display: "flex", gap: 12, marginTop: 16 }}>
                  <DataChip label="001.mp3" sublabel="Hook" tone="amber" />
                  <DataChip label="002.mp3" sublabel="Main" tone="amber" />
                  <DataChip label="003.mp3" sublabel="Outro" tone="amber" />
                </div>
              </NodeBox>
            </div>

            <div style={slideUpStyle(frame, fps, beat.start + 28, 20)}>
              <NodeBox
                tag="WHISPER SIDECARS"
                title="content/timings/*.json"
                subtitle="Exact word frames compiled into src/generated/timeline.json"
                tone="emerald"
                glow={frame >= whisperCue}
              >
                <div style={{ marginTop: 16 }}>
                  <MeterBar
                    label="Word alignment"
                    percent={alignmentPercent}
                    tone="emerald"
                    height={22}
                  />
                </div>
              </NodeBox>
            </div>
          </div>
        </div>

        <div
          style={{
            marginTop: 30,
            ...slideUpStyle(frame, fps, beat.start + 36, 16),
          }}
        >
          <CheckRow
            label="content/subtitles.srt & content/youtube-chapters.txt"
            detail="Auto-generated by mycli remotion sync and uploaded by GitHub Actions"
            status={frame >= whisperCue ? "SYNCED" : "GENERATING"}
            tone="emerald"
            active={frame >= whisperCue}
          />
        </div>
      </SceneBeat>
    </Stage>
  );
};
