import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp, easeOut } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import { BeatTransition, FramedPhone, SfxCue } from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const MONTAGE_BEATS = [
  { image: "iOS/1.8/01-chat-hero.png", word: "STREAM.", finish: "burgundy" as const, accent: "#B783F2" },
  { image: "iOS/1.8/03-chat-rich-render.png", word: "RENDER.", finish: "black" as const, accent: "#6E8BFF" },
  { image: "iOS/1.8/04-providers.png", word: "SWITCH.", finish: "burgundy" as const, accent: "#38BDF8" },
  { image: "iOS/1.8/07-chat-tools.png", word: "AUTOMATE.", finish: "black" as const, accent: "#F59E0B" },
  { image: "iOS/1.8/13-projects-list.png", word: "ORGANIZE.", finish: "burgundy" as const, accent: "#FB7185" },
  { image: "iOS/1.8/09-analytics.png", word: "MEASURE.", finish: "black" as const, accent: "#34D399" },
] as const;

/**
 * Scene 8 (1515-1800f, 9.5s):
 * - 0..72:   High-energy 6-beat rhythmic flash montage (12 frames per beat!)
 * - 72..285: Iconic final BYOK Chat end card with official 1024x1024 icon, App Store button, byok.pro
 */
export const FinaleCtaScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const inMontage = frame < 72;
  const beatIdx = Math.min(MONTAGE_BEATS.length - 1, Math.floor(frame / 12));
  const beatLocal = frame % 12;
  const beat = MONTAGE_BEATS[beatIdx];
  const beatPunch = interpolate(beatLocal, [0, 11], [1.09, 0.99], clamp);

  // CTA Reveal
  const ctaIconP = spring({
    frame: frame - 74,
    fps,
    config: { damping: 13, stiffness: 165, mass: 0.78 },
  });
  const ctaTitleP = interpolate(frame, [84, 102], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const ctaBtnP = spring({
    frame: frame - 104,
    fps,
    config: { damping: 14, stiffness: 180, mass: 0.75 },
  });
  const ctaPulse = 1 + Math.sin(((frame - 120) / 30) * 2.6) * 0.018;

  return (
    <BeatTransition duration={285} enter="punch" exit="none">
      {MONTAGE_BEATS.map((_, i) => (
        <SfxCue key={i} name="camera-shutter" at={i * 12} volume={0.22} />
      ))}
      <SfxCue name="bass-drop" at={72} volume={0.38} />
      <SfxCue name="chime-positive" at={86} volume={0.32} />
      <SfxCue name="success-ding" at={106} volume={0.28} />

      {/* Phase 1: Rapid 6-Beat Montage Flash */}
      {inMontage ? (
        <AbsoluteFill>
          <FitBox box={L.safe} designWidth={1020} designHeight={940}>
            <div
              style={{
                width: "100%",
                height: "100%",
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 24,
                fontFamily: IOS18_FONT,
              }}
            >
              <div
                style={{
                  fontSize: 94,
                  fontWeight: 900,
                  letterSpacing: -3.5,
                  lineHeight: 0.95,
                  color: beat.accent,
                  transform: `scale(${beatPunch})`,
                  textShadow: `0 12px 44px ${beat.accent}66`,
                }}
              >
                {beat.word}
              </div>
              <div
                style={{
                  transform: `scale(${beatPunch}) rotate(${beatIdx % 2 === 0 ? -2.4 : 2.4}deg)`,
                }}
              >
                <FramedPhone
                  image={beat.image}
                  width={380}
                  finish={beat.finish}
                  glowColor={`${beat.accent}66`}
                />
              </div>
            </div>
          </FitBox>
          <AbsoluteFill
            style={{
              background: beat.accent,
              opacity: interpolate(beatLocal, [0, 5], [0.18, 0], clamp),
              pointerEvents: "none",
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Phase 2: Iconic End Card */}
      {frame >= 72 ? (
        <AbsoluteFill>
          {/* Impact flash */}
          <AbsoluteFill
            style={{
              background: "#FFFFFF",
              opacity: interpolate(frame, [72, 82], [0.35, 0], clamp),
              pointerEvents: "none",
            }}
          />

          <FitBox box={L.safe} designWidth={980} designHeight={840}>
            <div
              style={{
                width: "100%",
                height: "100%",
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                textAlign: "center",
                fontFamily: IOS18_FONT,
              }}
            >
              {/* Official 1024x1024 Icon with Radiant Halo */}
              <div
                style={{
                  position: "relative",
                  marginBottom: 34,
                  transform: `scale(${0.45 + 0.55 * ctaIconP})`,
                  opacity: interpolate(ctaIconP, [0, 0.4], [0, 1], clamp),
                }}
              >
                <div
                  style={{
                    position: "absolute",
                    inset: -54,
                    borderRadius: "50%",
                    background:
                      "radial-gradient(circle, rgba(183,131,242,0.55) 0%, rgba(110,139,255,0.28) 46%, transparent 74%)",
                    filter: "blur(22px)",
                  }}
                />
                <Img
                  src={staticFile("shared/icon.png")}
                  style={{
                    position: "relative",
                    width: 212,
                    height: 212,
                    borderRadius: 50,
                    display: "block",
                    boxShadow:
                      "0 28px 72px rgba(0,0,0,0.65), 0 0 0 2px rgba(255,255,255,0.2)",
                  }}
                />
              </div>

              {/* Brand Name + Tagline */}
              <div
                style={{
                  opacity: ctaTitleP,
                  transform: `translateY(${(1 - ctaTitleP) * 28}px)`,
                }}
              >
                <div
                  style={{
                    fontSize: 96,
                    fontWeight: 900,
                    letterSpacing: -3.4,
                    lineHeight: 1.0,
                    color: AUBERGINE.ink,
                  }}
                >
                  BYOK Chat
                </div>
                <div
                  style={{
                    marginTop: 14,
                    fontSize: 42,
                    fontWeight: 800,
                    letterSpacing: -1.2,
                    backgroundImage:
                      "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 42%, #B783F2 72%, #6E8BFF 100%)",
                    WebkitBackgroundClip: "text",
                    backgroundClip: "text",
                    WebkitTextFillColor: "transparent",
                    color: "transparent",
                  }}
                >
                  Your AI. Your Keys.
                </div>
                <div
                  style={{
                    marginTop: 14,
                    fontFamily: IOS18_MONO,
                    fontSize: 22,
                    fontWeight: 600,
                    color: AUBERGINE.sub,
                    letterSpacing: 1.1,
                  }}
                >
                  iPhone &amp; Mac · Free to Start · iOS 1.8
                </div>
              </div>

              {/* App Store Pill CTA */}
              <div
                style={{
                  marginTop: 42,
                  padding: "22px 46px",
                  borderRadius: 999,
                  background: "linear-gradient(135deg, #FFFFFF 0%, #EAD8FF 100%)",
                  color: "#130E1B",
                  fontSize: 28,
                  fontWeight: 900,
                  letterSpacing: -0.5,
                  boxShadow:
                    "0 22px 60px rgba(183, 131, 242, 0.45), 0 0 0 1.5px rgba(255,255,255,0.6)",
                  opacity: interpolate(ctaBtnP, [0, 0.5], [0, 1], clamp),
                  transform: `translateY(${(1 - ctaBtnP) * 26}px) scale(${frame > 120 ? ctaPulse : 0.9 + 0.1 * ctaBtnP})`,
                }}
              >
                Download on the App Store
              </div>

              <div
                style={{
                  marginTop: 22,
                  fontFamily: IOS18_MONO,
                  fontSize: 24,
                  fontWeight: 700,
                  letterSpacing: 1.4,
                  color: "#D8B4FE",
                  opacity: interpolate(frame, [114, 130], [0, 1], clamp),
                }}
              >
                byok.pro
              </div>
            </div>
          </FitBox>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};
