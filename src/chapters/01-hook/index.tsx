import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { timeline } from "../../lib/timeline";
import { TOKENS } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import {
  AnimatedNumber,
  Card,
  Pill,
  SceneBeat,
  SectionTitle,
  StatCallout,
} from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

/**
 * Example of a SPACIOUS thesis beat:
 * - Uses Stage's default transient chapter badge (fades out after ~2.5s, 0px layout cost).
 * - Uses a concise single-line SectionTitle (no redundant narration subtitle).
 * - If `brandSting.afterChapter` is this chapter (default in `video.config.json`), its final
 *   frame sits under the sting's wipe-in, so keep the last beat calm with `keepAtEnd: true`.
 */
export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const firstClip = clips[0];
  const beat = clipRange(firstClip, chapter.startFrame, 0, chapter.durationInFrames);
  const replaceCue = cueFrame(firstClip, "Replace", 42, chapter.startFrame);
  const hookCue = cueFrame(firstClip, "hook", 60, chapter.startFrame);
  const narrationCue = cueFrame(firstClip, "narration", 105, chapter.startFrame);

  // Keep frame 0 visually established (fadeInFrames: 0) while voiceover enters after ~0.5s lead.
  const window = sceneWindow(frame, beat.start, beat.end, {
    fadeInFrames: 0,
    keepAtEnd: true,
  });
  const heroScale = interpolate(frame, [beat.start, beat.start + 18], [0.985, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const statsProgress = progressBetween(frame, hookCue, hookCue + 36);
  const noteOpacity = fadeIn(frame, narrationCue, 14);

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      {/* Avoid a frame-0 transition whoosh on 01-hook so ambient music & voice enter cleanly. */}
      <Sfx name="pop-in" from={hookCue} volume={0.32} />
      <Sfx name="chime-positive" from={narrationCue} durationInFrames={36} volume={0.26} />

      <SceneBeat window={window}>
        <div style={{ transform: `scale(${heroScale})`, transformOrigin: "center center" }}>
          <SectionTitle title={timeline.title} tone="cyan" style={{ marginBottom: 32 }} />
        </div>

        <div style={slideUpStyle(frame, fps, replaceCue, 22)}>
          <Card
            tone="cyan"
            glow
            padding={34}
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 24,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
              <Pill tone="cyan" size="md">
                KEY THESIS
              </Pill>
              <span style={{ fontSize: 30, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                Anchor every visual &amp; SFX cue to speech via{" "}
                <span style={{ fontFamily: TOKENS.fonts.mono, color: TOKENS.colors.accent }}>
                  cueFrame()
                </span>
              </span>
            </div>
            <span
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 38,
                fontWeight: 700,
                color: TOKENS.colors.accentWarm,
                opacity: noteOpacity,
                whiteSpace: "nowrap",
              }}
            >
              ← synced to Whisper!
            </span>
          </Card>
        </div>

        <div
          style={{
            marginTop: 30,
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gap: 28,
            ...slideUpStyle(frame, fps, hookCue, 24),
          }}
        >
          <StatCallout
            label="Canvas & Fonts"
            value="1080p"
            detail="Space Grotesk, Inter, JetBrains Mono & Caveat"
            tone="cyan"
            glow
          />
          <StatCallout
            label="Bundled SFX"
            value={
              <AnimatedNumber
                from={0}
                to={33}
                progress={statsProgress}
                suffix=" clips"
                tone="amber"
                size={52}
              />
            }
            detail="Typed <Sfx /> helper + ambient music bed"
            tone="amber"
          />
          <StatCallout
            label="Synced Timeline"
            value={
              <AnimatedNumber
                from={0}
                to={timeline.totalSeconds}
                progress={statsProgress}
                decimals={1}
                suffix="s"
                tone="emerald"
                size={52}
              />
            }
            detail="Voiceover MP3s, word timings & YouTube SRT"
            tone="emerald"
            glow={frame >= narrationCue}
          />
        </div>
      </SceneBeat>
    </Stage>
  );
};
