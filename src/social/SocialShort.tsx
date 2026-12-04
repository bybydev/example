import React from "react";
import {
  AbsoluteFill,
  Img,
  Sequence,
  interpolate,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CHAPTER_COMPONENTS } from "../chapters";
import { BackgroundMusic, VoiceoverTrack } from "../lib/audio";
import { chapterClips } from "../lib/timeline";
import type { ClipInfo } from "../lib/timeline";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import { SPOKIO_BRAND } from "../ui/BrandSting";
import { springAt } from "../ui/motion";
import { resolveShortRange } from "./config";
import type { SocialShortSpec } from "./config";

export type SocialShortProps = {
  spec: SocialShortSpec;
};

const ShortCaptions: React.FC<{
  clips: ClipInfo[];
  offsetFrame: number;
  accentColor: string;
}> = ({ clips, offsetFrame, accentColor }) => {
  const frame = useCurrentFrame();
  const globalFrame = frame + offsetFrame;

  const activeClip = clips.find(
    (clip) =>
      globalFrame >= clip.startFrame &&
      globalFrame < clip.startFrame + clip.durationInFrames
  );
  if (!activeClip || activeClip.words.length === 0) {
    return null;
  }

  const localFrame = globalFrame - activeClip.startFrame;
  let activeIndex = activeClip.words.findIndex(
    (word) => localFrame >= word.s && localFrame <= word.e
  );

  // Hold the last spoken word briefly during micro-pauses between words so captions don't flicker
  if (activeIndex < 0) {
    for (let i = activeClip.words.length - 1; i >= 0; i -= 1) {
      if (localFrame > activeClip.words[i].e && localFrame - activeClip.words[i].e <= 12) {
        activeIndex = i;
        break;
      }
    }
  }
  if (activeIndex < 0) {
    return null;
  }

  // Group into crisp 4-word chunks for effortless vertical reading
  const chunkSize = 4;
  const chunkIndex = Math.floor(activeIndex / chunkSize);
  const startIdx = chunkIndex * chunkSize;
  const chunkWords = activeClip.words.slice(startIdx, startIdx + chunkSize);

  return (
    <div
      style={{
        display: "flex",
        flexWrap: "wrap",
        justifyContent: "center",
        alignItems: "center",
        gap: "12px 18px",
        padding: "24px 34px",
        borderRadius: 28,
        backgroundColor: "rgba(9, 13, 22, 0.86)",
        border: `2px solid ${TOKENS.colors.borderStrong}`,
        maxWidth: 920,
        boxShadow: "0 18px 44px rgba(0, 0, 0, 0.48)",
      }}
    >
      {chunkWords.map((word, idx) => {
        const wordIdx = startIdx + idx;
        const isCurrent = wordIdx === activeIndex;
        return (
          <span
            key={`${word.s}-${idx}`}
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 54,
              fontWeight: 800,
              lineHeight: 1.15,
              color: isCurrent ? accentColor : TOKENS.colors.textPrimary,
              transform: isCurrent ? "scale(1.08)" : "scale(1)",
              textShadow: isCurrent ? `0 0 24px ${accentColor}` : "none",
              display: "inline-block",
            }}
          >
            {word.w}
          </span>
        );
      })}
    </div>
  );
};

/**
 * 1080x1920 vertical Short (YouTube Shorts / Reels / TikTok) built directly from an
 * existing chapter segment, complete with top hook typography, crisp scaled 16:9
 * stage viewport, synced Whisper karaoke captions, voiceover, SFX, and ambient bed.
 */
export const SocialShort: React.FC<SocialShortProps> = ({ spec }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const { chapter, clips, startGlobal, localStart, durationInFrames } = resolveShortRange(spec);
  const allChapterClips = chapterClips(chapter.id);
  const Component = CHAPTER_COMPONENTS[chapter.id];
  const tone = TONE_STYLES[spec.tone];

  const headerSpring = springAt(frame, fps, 2, { damping: 16, stiffness: 160 });
  const stageScale = 1000 / 1920; // 1000 x 562.5 viewport centered in 1080px width
  const progressPct = interpolate(frame, [0, Math.max(1, durationInFrames - 1)], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        backgroundColor: TOKENS.colors.background,
        color: TOKENS.colors.textPrimary,
        fontFamily: TOKENS.fonts.sans,
        overflow: "hidden",
      }}
    >
      {/* Audio: clipped voiceover + gentle ambient music (chapter SFX play inside shifted Sequence) */}
      <BackgroundMusic volume={0.07} startFrom={startGlobal} />
      <VoiceoverTrack clips={clips} offsetFrame={startGlobal} />

      {/* Vertical dark engineering backdrop matching main video */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 22% 14%, ${tone.glow}, transparent 42%),
            radial-gradient(circle at 82% 82%, rgba(56, 189, 248, 0.16), transparent 44%),
            linear-gradient(rgba(255, 255, 255, 0.045) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.045) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 56px 56px, 56px 56px, 100% 100%",
        }}
      />

      {/* Top thin progress bar */}
      <div
        style={{
          position: "absolute",
          top: 0,
          left: 0,
          right: 0,
          height: 8,
          backgroundColor: "rgba(255, 255, 255, 0.08)",
        }}
      >
        <div
          style={{
            width: `${progressPct}%`,
            height: "100%",
            backgroundColor: tone.main,
            boxShadow: `0 0 18px ${tone.glow}`,
          }}
        />
      </div>

      {/* Main Vertical Safe Layout (keeps y > 1600 clear for Shorts UI chrome) */}
      <AbsoluteFill
        style={{
          padding: "110px 40px 280px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "space-between",
        }}
      >
        {/* Top Hook Header */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            textAlign: "center",
            gap: 18,
            opacity: headerSpring,
            transform: `translateY(${interpolate(headerSpring, [0, 1], [18, 0])}px)`,
          }}
        >
          <div
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 10,
              padding: "9px 22px",
              borderRadius: 999,
              backgroundColor: tone.bg,
              border: `2px solid ${tone.border}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 800,
              letterSpacing: "0.08em",
              color: tone.main,
            }}
          >
            {spec.eyebrow}
          </div>

          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 74,
              fontWeight: 800,
              lineHeight: 1.04,
              letterSpacing: "-0.03em",
              textShadow: "0 10px 28px rgba(0, 0, 0, 0.5)",
            }}
          >
            <div style={{ color: TOKENS.colors.textPrimary }}>{spec.hookLine1}</div>
            <div style={{ color: tone.main }}>{spec.hookLine2}</div>
          </div>
        </div>

        {/* Center 16:9 Scaled Stage Viewport */}
        <div
          style={{
            width: 1000,
            height: 562,
            borderRadius: 28,
            overflow: "hidden",
            position: "relative",
            border: `2.5px solid ${tone.border}`,
            boxShadow: `0 0 48px ${tone.glow}, 0 24px 56px rgba(0, 0, 0, 0.55)`,
            backgroundColor: TOKENS.colors.background,
            flexShrink: 0,
          }}
        >
          <div
            style={{
              width: 1920,
              height: 1080,
              transform: `scale(${stageScale})`,
              transformOrigin: "top left",
              position: "relative",
            }}
          >
            {Component ? (
              <Sequence
                from={-localStart}
                durationInFrames={chapter.durationInFrames}
                layout="none"
              >
                <Component chapter={chapter} clips={allChapterClips} />
              </Sequence>
            ) : null}
          </div>
        </div>

        {/* Synced Karaoke Captions */}
        <div
          style={{
            minHeight: 190,
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
            width: "100%",
          }}
        >
          <ShortCaptions clips={clips} offsetFrame={startGlobal} accentColor={tone.main} />
        </div>

        {/* Bottom Brand CTA Pill (cleanly above Shorts description overlay) */}
        <div
          style={{
            display: "inline-flex",
            alignItems: "center",
            gap: 16,
            padding: "12px 26px 12px 14px",
            borderRadius: 999,
            backgroundColor: "rgba(28, 40, 66, 0.88)",
            border: `1.5px solid ${TOKENS.colors.borderStrong}`,
          }}
        >
          <div
            style={{
              width: 44,
              height: 44,
              borderRadius: "50%",
              backgroundColor: SPOKIO_BRAND.peach,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              flexShrink: 0,
            }}
          >
            <Img
              src={staticFile("assets/brand/spokio-mascot.svg")}
              style={{ width: 34, height: 34, display: "block" }}
            />
          </div>
          <span
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 26,
              fontWeight: 700,
              color: TOKENS.colors.textPrimary,
            }}
          >
            Full breakdown on <span style={{ color: SPOKIO_BRAND.mustard }}>Spokio Studio</span>
          </span>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
