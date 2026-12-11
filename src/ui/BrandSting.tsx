import React from "react";
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { Sfx } from "../lib/audio";

/** Official Spokio Studio brand palette from Spokio-Studio-Media-Kit. */
export const SPOKIO_BRAND = {
  ink: "#2B2420",
  teal: "#7FB5A6",
  mustard: "#E9B949",
  coral: "#E8825E",
  cream: "#F6EFE4",
  peach: "#F7D9C4",
  blush: "#F4B8A0",
} as const;

export const BRAND_STING_DEFAULT_FRAMES = 60;

export type BrandStingProps = {
  /** Total duration of the sting in frames (defaults to 60 = 2.0s at 30fps). */
  durationInFrames?: number;
  /** Exit wipe duration in frames (matches `brandSting.exitOverlapFrames` in timeline.json). */
  exitFrames?: number;
  /** Sonic sting style: friendly chime, deeper MKBHD-style bass thump, or silent. */
  sound?: "chime" | "bass" | "none";
  /** Base SFX volume (0–1). Defaults to 0.32. */
  volume?: number;
};

/**
 * Reusable 2-second Spokio Studio brand sting.
 *
 * Do NOT mount manually inside chapters — mounted globally by `<BrandStingLayer />`
 * in `src/Video.tsx` from `src/generated/timeline.json` (configured via
 * `video.config.json -> brandSting`). Preview standalone via the `BrandSting` composition.
 * Follows the Spokio Studio brand guide: full mascot with clear space and no recoloring,
 * stretching, rotation, or drop shadows.
 */
export const BrandSting: React.FC<BrandStingProps> = ({
  durationInFrames,
  exitFrames,
  sound = "bass",
  volume = 0.32,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const total = Math.max(36, Math.round(durationInFrames ?? BRAND_STING_DEFAULT_FRAMES));

  // Key transition windows
  const enterEnd = Math.min(12, Math.round(total * 0.2));
  const defaultExit = Math.min(12, Math.round(total * 0.2));
  const requestedExit =
    exitFrames !== undefined && exitFrames > 0 ? Math.round(exitFrames) : defaultExit;
  const exitDuration = Math.max(1, Math.min(requestedExit, Math.floor(total / 3)));
  const exitStart = Math.min(total - 1, Math.max(enterEnd + 16, total - exitDuration));

  // Geometric wipe-in (left -> right curtain reveal) and wipe-out (left -> right exit)
  const enterWipe = interpolate(frame, [0, enterEnd], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  const exitWipe = interpolate(frame, [exitStart, total], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.in(Easing.cubic),
  });

  // Main warm Cream canvas clip: expands in from left on entry, sweeps out to right on exit
  const canvasLeftPct = exitWipe * 100;
  const canvasRightPct = (1 - enterWipe) * 100;

  // Staggered accent ribbons leading the wipe-in and trailing the wipe-out
  const ribbonColors = [SPOKIO_BRAND.teal, SPOKIO_BRAND.mustard, SPOKIO_BRAND.coral] as const;

  // Soft Peach lockup card reveal (flat, crisp, no shadow per brand guide)
  const cardSpring = spring({
    frame: Math.max(0, frame - 4),
    fps,
    config: { damping: 18, stiffness: 160, mass: 0.85 },
  });
  const cardScale = interpolate(cardSpring, [0, 1], [0.94, 1]);
  const cardOpacity = interpolate(frame, [3, 11, exitStart, exitStart + 6], [0, 1, 1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Mascot ("Bleep"): pure uniform scale + subtle vertical lift — NO rotation, stretch, or shadow
  const mascotSpring = spring({
    frame: Math.max(0, frame - 7),
    fps,
    config: { damping: 14, stiffness: 190, mass: 0.75 },
  });
  const mascotScale = interpolate(mascotSpring, [0, 1], [0.76, 1]);
  const mascotY = interpolate(mascotSpring, [0, 1], [22, 0]);
  const mascotOpacity = interpolate(frame, [6, 12], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Wordmark slides smoothly from behind a clean horizontal clip mask beside the mascot
  const wordmarkSpring = spring({
    frame: Math.max(0, frame - 12),
    fps,
    config: { damping: 17, stiffness: 155, mass: 0.85 },
  });
  const wordmarkX = interpolate(wordmarkSpring, [0, 1], [-84, 0]);
  const wordmarkOpacity = interpolate(frame, [12, 18], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Tri-color kinetic accent bar drawing beneath the wordmark
  const accentDraw = interpolate(frame, [16, 30], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  const stingTailFrames = Math.max(12, total - 16);

  return (
    <AbsoluteFill style={{ overflow: "hidden", pointerEvents: "none" }}>
      {/* Sonic sting (trimmed to stay crisp within the 2s window) */}
      {sound !== "none" && volume > 0 ? (
        <>
          <Sfx name="whoosh-fast" from={0} durationInFrames={16} volume={volume * 0.85} />
          {sound === "bass" ? (
            <>
              <Sfx name="thud-low" from={8} durationInFrames={18} volume={volume * 0.95} />
              <Sfx
                name="bass-drop"
                from={10}
                durationInFrames={stingTailFrames}
                volume={volume * 0.85}
              />
            </>
          ) : (
            <>
              <Sfx name="pop-in" from={8} durationInFrames={14} volume={volume} />
              <Sfx
                name="chime-positive"
                from={12}
                durationInFrames={stingTailFrames}
                volume={volume * 0.85}
              />
            </>
          )}
          <Sfx
            name="swish"
            from={exitStart}
            durationInFrames={Math.max(1, total - exitStart)}
            volume={volume * 0.75}
          />
        </>
      ) : null}

      {/* Main Spokio Studio warm Cream canvas clipped by entry/exit wipe */}
      <AbsoluteFill
        style={{
          backgroundColor: SPOKIO_BRAND.cream,
          clipPath: `inset(0% ${canvasRightPct}% 0% ${canvasLeftPct}%)`,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        {/* Subtle geometric corner accents in brand palette */}
        <div
          style={{
            position: "absolute",
            top: 0,
            left: 0,
            right: 0,
            height: 10,
            display: "flex",
          }}
        >
          <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.teal }} />
          <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.mustard }} />
          <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.coral }} />
        </div>

        {/* Center Peach brand lockup stage (matches brand-guide.png header proportions) */}
        <div
          style={{
            opacity: cardOpacity,
            transform: `scale(${cardScale})`,
            backgroundColor: SPOKIO_BRAND.peach,
            borderRadius: 48,
            padding: "76px 112px",
            display: "flex",
            alignItems: "center",
            gap: 52,
          }}
        >
          {/* Mascot ("Bleep"): uniform scale + translateY only, zero rotation/shadow */}
          <div
            style={{
              width: 224,
              height: 224,
              flexShrink: 0,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              opacity: mascotOpacity,
              transform: `translateY(${mascotY}px) scale(${mascotScale})`,
            }}
          >
            <Img
              src={staticFile("assets/brand/spokio-mascot.svg")}
              style={{
                width: 224,
                height: 224,
                display: "block",
              }}
            />
          </div>

          {/* Wordmark + tri-color accent rule inside a crisp horizontal clip mask */}
          <div
            style={{
              overflow: "hidden",
              display: "flex",
              flexDirection: "column",
              alignItems: "flex-start",
              justifyContent: "center",
              paddingRight: 8,
            }}
          >
            <div
              style={{
                opacity: wordmarkOpacity,
                transform: `translateX(${wordmarkX}px)`,
              }}
            >
              <Img
                src={staticFile("assets/brand/spokio-wordmark.svg")}
                style={{
                  width: 620,
                  height: 142,
                  display: "block",
                }}
              />
            </div>

            {/* Tri-color accent bar */}
            <div
              style={{
                marginTop: 14,
                marginLeft: 12,
                display: "flex",
                alignItems: "center",
              }}
            >
              <div
                style={{
                  width: 210 * accentDraw,
                  height: 8,
                  borderRadius: 999,
                  overflow: "hidden",
                  display: "flex",
                }}
              >
                <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.teal }} />
                <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.mustard }} />
                <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.coral }} />
              </div>
            </div>
          </div>
        </div>
      </AbsoluteFill>

      {/* Leading geometric color ribbons on wipe-in */}
      {frame < enterEnd + 4
        ? ribbonColors.map((color, idx) => {
            const delay = idx * 1.5;
            const p = interpolate(frame, [delay, enterEnd + delay], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: Easing.out(Easing.cubic),
            });
            const x = interpolate(p, [0, 1], [-120, 1980]);
            const ribbonOpacity = interpolate(p, [0, 0.15, 0.85, 1], [0, 1, 1, 0]);
            return (
              <div
                key={`in-${color}`}
                style={{
                  position: "absolute",
                  top: -80,
                  bottom: -80,
                  left: x,
                  width: 44 - idx * 8,
                  backgroundColor: color,
                  opacity: ribbonOpacity,
                  transform: "skewX(-10deg)",
                }}
              />
            );
          })
        : null}

      {/* Trailing geometric color ribbons on wipe-out */}
      {frame >= exitStart - 2
        ? [...ribbonColors].reverse().map((color, idx) => {
            const delay = idx * 1.2;
            const p = interpolate(frame, [exitStart + delay, total + delay], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: Easing.in(Easing.cubic),
            });
            const x = interpolate(p, [0, 1], [-120, 1980]);
            const ribbonOpacity = interpolate(p, [0, 0.15, 0.85, 1], [0, 1, 1, 0]);
            return (
              <div
                key={`out-${color}`}
                style={{
                  position: "absolute",
                  top: -80,
                  bottom: -80,
                  left: x,
                  width: 44 - idx * 8,
                  backgroundColor: color,
                  opacity: ribbonOpacity,
                  transform: "skewX(-10deg)",
                }}
              />
            );
          })
        : null}
    </AbsoluteFill>
  );
};
