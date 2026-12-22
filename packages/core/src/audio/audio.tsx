import React from "react";
import { Audio, Sequence, interpolate, staticFile, useVideoConfig } from "remotion";

export const SHARED_SFX_NAMES = [
  "whoosh-soft",
  "whoosh-fast",
  "swish",
  "pop-in",
  "pop-out",
  "click-subtle",
  "slide",
  "magnetic-snap",
  "toggle-on",
  "toggle-off",
  "ping-radar",
  "data-blip",
  "power-up",
  "power-down",
  "tick-digital",
  "typing-loop",
  "cash-chime",
  "scale-up",
  "scale-down",
  "clock-tick",
  "chime-positive",
  "thud-low",
  "riser-short",
  "bass-drop",
  "tape-stop",
  "glitch-short",
  "error-buzz",
  "success-ding",
  "mouse-click",
  "camera-shutter",
  "page-turn",
  "marker-draw",
  "bubble-pop",
] as const;

export type SharedSfxName = (typeof SHARED_SFX_NAMES)[number];

/** Plays a bundled SFX from @promo-kit/media (`_shared/sfx/<name>.mp3`). */
export const SharedSfx: React.FC<{
  name: SharedSfxName;
  from: number;
  volume?: number;
  durationInFrames?: number;
  playbackRate?: number;
  loop?: boolean;
}> = ({
  name,
  from,
  volume = 0.35,
  durationInFrames,
  playbackRate = 1,
  loop = false,
}) => (
  <Sequence
    from={Math.max(0, Math.round(from))}
    durationInFrames={
      durationInFrames !== undefined
        ? Math.max(1, Math.round(durationInFrames))
        : undefined
    }
    layout="none"
    name={`SFX: ${name}`}
  >
    <Audio
      src={staticFile(`_shared/sfx/${name}.mp3`)}
      volume={volume}
      playbackRate={playbackRate}
      loop={loop}
    />
  </Sequence>
);

/** Looping ambient music bed with optional ducking spans under voiceover. */
export const BackgroundMusic: React.FC<{
  src?: string;
  volume?: number;
  duckFactor?: number;
  duckSpans?: readonly (readonly [startFrame: number, endFrame: number])[];
  fadeInFrames?: number;
  fadeOutFrames?: number;
  startFrom?: number;
  loop?: boolean;
}> = ({
  src = "_shared/music/bg-ambient.mp3",
  volume = 0.1,
  duckFactor = 0.36,
  duckSpans = [],
  fadeInFrames = 24,
  fadeOutFrames = 36,
  startFrom = 0,
  loop = true,
}) => {
  const { durationInFrames } = useVideoConfig();

  if (volume <= 0) {
    return null;
  }

  return (
    <Audio
      src={staticFile(src)}
      startFrom={Math.max(0, Math.round(startFrom))}
      loop={loop}
      volume={(f) => {
        let duck = 1;
        for (const [a, b] of duckSpans) {
          duck = Math.min(
            duck,
            interpolate(f, [a - 10, a + 4, b - 2, b + 16], [1, duckFactor, duckFactor, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            })
          );
        }
        const fadeIn =
          fadeInFrames > 0
            ? interpolate(f, [0, fadeInFrames], [0, 1], {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
              })
            : 1;
        const fadeOutStart = Math.max(0, durationInFrames - fadeOutFrames);
        const fadeOut =
          fadeOutFrames > 0 && durationInFrames > fadeOutStart
            ? interpolate(f, [fadeOutStart, durationInFrames], [1, 0], {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
              })
            : 1;
        return volume * duck * Math.min(fadeIn, fadeOut);
      }}
    />
  );
};
