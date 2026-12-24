import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { BackgroundMusic, VoiceoverTrack } from "../lib/audio";
import type { ClipInfo } from "../lib/timeline";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import { SPOKIO_BRAND } from "../ui/BrandSting";
import { springAt } from "../ui/motion";
import type { SocialShortSpec } from "./config";

/**
 * Refined, editorial portrait captions positioned near the bottom safe zone:
 * medium weight, gentle highlight on the spoken word, frosted translucent scrim.
 */
const BeautifulCaptions: React.FC<{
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

  // Hold briefly during natural micro-pauses between words so text feels serene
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

  // Calm 6-word phrasing window for smooth eye movement
  const chunkSize = 6;
  const chunkIndex = Math.floor(activeIndex / chunkSize);
  const startIdx = chunkIndex * chunkSize;
  const chunkWords = activeClip.words.slice(startIdx, startIdx + chunkSize);

  return (
    <div
      style={{
        display: "inline-flex",
        flexWrap: "wrap",
        justifyContent: "center",
        alignItems: "baseline",
        columnGap: 10,
        rowGap: 6,
        maxWidth: 860,
        padding: "13px 24px",
        borderRadius: 18,
        backgroundColor: "rgba(11, 17, 32, 0.6)",
        border: "1px solid rgba(255, 255, 255, 0.08)",
        boxShadow: "0 10px 28px rgba(0, 0, 0, 0.3)",
      }}
    >
      {chunkWords.map((word, idx) => {
        const wordIdx = startIdx + idx;
        const isCurrent = wordIdx === activeIndex;
        const isSpoken = wordIdx < activeIndex;
        return (
          <span
            key={`${word.s}-${idx}`}
            style={{
              fontFamily: TOKENS.fonts.sans,
              fontSize: 34,
              fontWeight: isCurrent ? 600 : 500,
              lineHeight: 1.35,
              letterSpacing: "-0.01em",
              color: isCurrent
                ? accentColor
                : isSpoken
                  ? TOKENS.colors.textPrimary
                  : "rgba(226, 232, 240, 0.68)",
              textShadow: isCurrent ? `0 0 16px ${accentColor}44` : "0 1px 6px rgba(0,0,0,0.4)",
              borderBottom: isCurrent ? `2px solid ${accentColor}` : "2px solid transparent",
              paddingBottom: 2,
            }}
          >
            {word.w}
          </span>
        );
      })}
    </div>
  );
};

export const ShortFrame: React.FC<{
  spec: SocialShortSpec;
  clips: ClipInfo[];
  startGlobal: number;
  durationInFrames: number;
  children: React.ReactNode;
}> = ({ spec, clips, startGlobal, durationInFrames, children }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const tone = TONE_STYLES[spec.tone];

  const headerSpring = springAt(frame, fps, 2, { damping: 18, stiffness: 150 });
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
      {/* Reused voiceover clip + fresh ambient bed (start at 0 to avoid Loop overflow) */}
      <BackgroundMusic volume={0.07} />
      <VoiceoverTrack clips={clips} offsetFrame={startGlobal} />

      {/* Rich portrait dark engineering canvas */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 20% 12%, ${tone.glow}, transparent 40%),
            radial-gradient(circle at 84% 72%, rgba(56, 189, 248, 0.14), transparent 42%),
            linear-gradient(rgba(255, 255, 255, 0.04) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.04) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 56px 56px, 56px 56px, 100% 100%",
        }}
      />

      {/* Subtle top progress hairline */}
      <div
        style={{
          position: "absolute",
          top: 0,
          left: 0,
          right: 0,
          height: 6,
          backgroundColor: "rgba(255, 255, 255, 0.07)",
        }}
      >
        <div
          style={{
            width: `${progressPct}%`,
            height: "100%",
            backgroundColor: tone.main,
          }}
        />
      </div>

      {/* Top Portrait Header + Quiet Brand Mark (y: 66..310) */}
      <div
        style={{
          position: "absolute",
          top: 66,
          left: 52,
          right: 52,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
          gap: 14,
          opacity: headerSpring,
          transform: `translateY(${interpolate(headerSpring, [0, 1], [14, 0])}px)`,
        }}
      >
        <div style={{ display: "inline-flex", alignItems: "center", gap: 12 }}>
          <div
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 8,
              padding: "5px 14px 5px 6px",
              borderRadius: 999,
              backgroundColor: "rgba(15, 23, 42, 0.72)",
              border: "1px solid rgba(255, 255, 255, 0.1)",
            }}
          >
            <div
              style={{
                width: 24,
                height: 24,
                borderRadius: "50%",
                backgroundColor: SPOKIO_BRAND.peach,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              <Img
                src={staticFile("assets/brand/spokio-mascot.svg")}
                style={{ width: 18, height: 18, display: "block" }}
              />
            </div>
            <span
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 17,
                fontWeight: 700,
                color: TOKENS.colors.textSecondary,
              }}
            >
              Spokio Studio
            </span>
          </div>
          <div
            style={{
              display: "inline-flex",
              alignItems: "center",
              padding: "6px 16px",
              borderRadius: 999,
              backgroundColor: tone.bg,
              border: `1.5px solid ${tone.border}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 17,
              fontWeight: 700,
              letterSpacing: "0.08em",
              color: tone.main,
            }}
          >
            {spec.eyebrow}
          </div>
        </div>

        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 64,
            fontWeight: 800,
            lineHeight: 1.04,
            letterSpacing: "-0.03em",
            textShadow: "0 10px 28px rgba(0, 0, 0, 0.45)",
          }}
        >
          <div style={{ color: TOKENS.colors.textPrimary }}>{spec.hookLine1}</div>
          <div style={{ color: tone.main }}>{spec.hookLine2}</div>
        </div>
      </div>

      {/* Native Portrait Visual Stage (y: 318..1488) */}
      <div
        style={{
          position: "absolute",
          top: 318,
          left: 48,
          right: 48,
          height: 1170,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
        }}
      >
        {children}
      </div>

      {/* Beautiful Understated Captions Near Bottom (cleanly above Shorts description chrome) */}
      <div
        style={{
          position: "absolute",
          left: 48,
          right: 112,
          bottom: 224,
          minHeight: 128,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        <BeautifulCaptions clips={clips} offsetFrame={startGlobal} accentColor={tone.main} />
      </div>
    </AbsoluteFill>
  );
};
