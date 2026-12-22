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

const FLASH_SCREENS = [
  "iOS/1.8/01-chat-hero.png",
  "iOS/1.8/03-chat-rich-render.png",
  "iOS/1.8/04-providers.png",
  "iOS/1.8/09-analytics.png",
] as const;

/**
 * Scene 1 (0-180f, 6.0s):
 * - 0..64:   Icon punch + kinetic triad ("YOUR KEYS. / YOUR MODELS. / YOUR AI.")
 * - 64..92:  Rapid 4-frame rhythmic flash preview of real iOS 1.8 screens
 * - 92..180: Dynamic hero reveal with Burgundy iPhone 18 Pro (01-chat-hero.png) + iOS 1.8 badge
 */
export const HookScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  // Phase 1: Icon + triad (0..64)
  const iconSpring = spring({
    frame: frame - 4,
    fps,
    config: { damping: 13, stiffness: 170, mass: 0.75 },
  });
  const introFadeOut = interpolate(frame, [56, 65], [1, 0], clamp);

  // Phase 2: Rapid flash burst (64..92 — 7 frames per screen)
  const inFlash = frame >= 64 && frame < 92;
  const flashIdx = Math.min(
    FLASH_SCREENS.length - 1,
    Math.max(0, Math.floor((frame - 64) / 7))
  );
  const flashLocal = (frame - 64) % 7;
  const flashScale = interpolate(flashLocal, [0, 6], [1.08, 1.0], clamp);

  // Phase 3: Hero reveal (92..180)
  const heroP = spring({
    frame: frame - 92,
    fps,
    config: { damping: 14, stiffness: 150, mass: 0.85 },
  });
  const heroFloat = Math.sin(((frame - 92) / 30) * 1.8) * 8;
  const heroOpacity = interpolate(frame, [90, 96], [0, 1], clamp);

  const triad = [
    { text: "YOUR KEYS.", start: 14, accent: false },
    { text: "YOUR MODELS.", start: 26, accent: false },
    { text: "YOUR AI.", start: 38, accent: true },
  ];

  const isLandscape = L.mode === "landscape";

  return (
    <BeatTransition duration={180} enter="none" exit="whip-left">
      {/* Beat-synced SFX */}
      <SfxCue name="bass-drop" at={3} volume={0.34} />
      <SfxCue name="pop-in" at={14} volume={0.26} />
      <SfxCue name="pop-in" at={26} volume={0.28} />
      <SfxCue name="chime-positive" at={38} volume={0.32} />
      <SfxCue name="camera-shutter" at={64} volume={0.26} />
      <SfxCue name="tick-digital" at={71} volume={0.24} />
      <SfxCue name="tick-digital" at={78} volume={0.24} />
      <SfxCue name="tick-digital" at={85} volume={0.24} />
      <SfxCue name="whoosh-fast" at={90} volume={0.38} />
      <SfxCue name="magnetic-snap" at={96} volume={0.32} />

      {/* Phase 1: Icon + Kinetic Triad */}
      {frame < 68 ? (
        <FitBox box={L.safe} designWidth={920} designHeight={820}>
          <div
            style={{
              width: "100%",
              height: "100%",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              opacity: introFadeOut,
              transform: `scale(${0.92 + 0.08 * introFadeOut})`,
              fontFamily: IOS18_FONT,
            }}
          >
            {/* Glowing app icon */}
            <div
              style={{
                position: "relative",
                marginBottom: 38,
                transform: `scale(${0.4 + 0.6 * iconSpring}) rotate(${(1 - iconSpring) * -10}deg)`,
                opacity: interpolate(iconSpring, [0, 0.4], [0, 1], clamp),
              }}
            >
              <div
                style={{
                  position: "absolute",
                  inset: -44,
                  borderRadius: "50%",
                  background:
                    "radial-gradient(circle, rgba(183,131,242,0.52) 0%, rgba(110,139,255,0.22) 45%, transparent 72%)",
                  filter: "blur(18px)",
                }}
              />
              <Img
                src={staticFile("shared/icon.png")}
                style={{
                  position: "relative",
                  width: 196,
                  height: 196,
                  borderRadius: 46,
                  display: "block",
                  boxShadow:
                    "0 26px 64px rgba(0, 0, 0, 0.6), 0 0 0 2px rgba(255,255,255,0.16)",
                }}
              />
            </div>

            {/* Staggered Triad */}
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 6,
              }}
            >
              {triad.map((item) => {
                const p = spring({
                  frame: frame - item.start,
                  fps,
                  config: { damping: 14, stiffness: 210, mass: 0.7 },
                });
                const op = interpolate(frame - item.start, [0, 5], [0, 1], clamp);
                return (
                  <div
                    key={item.text}
                    style={{
                      fontSize: 108,
                      lineHeight: 0.98,
                      fontWeight: 900,
                      letterSpacing: -4.2,
                      opacity: op,
                      transform: `translateY(${(1 - p) * 44}px) scale(${0.86 + 0.14 * p})`,
                      ...(item.accent
                        ? {
                            backgroundImage:
                              "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 36%, #B783F2 68%, #6E8BFF 100%)",
                            WebkitBackgroundClip: "text",
                            backgroundClip: "text",
                            WebkitTextFillColor: "transparent",
                            color: "transparent",
                          }
                        : { color: AUBERGINE.ink }),
                    }}
                  >
                    {item.text}
                  </div>
                );
              })}
            </div>
          </div>
        </FitBox>
      ) : null}

      {/* Phase 2: Rhythmic 4-Screen Flash Burst */}
      {inFlash ? (
        <AbsoluteFill
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          <FitBox box={L.safe} designWidth={960} designHeight={960}>
            <div
              style={{
                width: "100%",
                height: "100%",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                gap: 28,
                transform: `scale(${flashScale}) rotate(${flashIdx % 2 === 0 ? -2.2 : 2.2}deg)`,
              }}
            >
              <FramedPhone
                image={FLASH_SCREENS[flashIdx]}
                width={420}
                finish={flashIdx % 2 === 0 ? "burgundy" : "black"}
              />
            </div>
          </FitBox>
          {/* Subtle strobe flash accent on cut frame */}
          <AbsoluteFill
            style={{
              background: "#B783F2",
              opacity: interpolate(flashLocal, [0, 4], [0.22, 0], clamp),
              pointerEvents: "none",
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Phase 3: Hero iPhone Reveal */}
      {frame >= 90 ? (
        <FitBox
          box={L.safe}
          designWidth={isLandscape ? 1680 : 960}
          designHeight={isLandscape ? 920 : 1240}
        >
          <div
            style={{
              width: "100%",
              height: "100%",
              display: "flex",
              flexDirection: isLandscape ? "row" : "column",
              alignItems: "center",
              justifyContent: "center",
              gap: isLandscape ? 96 : 44,
              opacity: heroOpacity,
              fontFamily: IOS18_FONT,
            }}
          >
            {/* Brand & Headline */}
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: isLandscape ? "flex-start" : "center",
                textAlign: isLandscape ? "left" : "center",
                maxWidth: isLandscape ? 760 : 860,
                transform: `translateY(${(1 - heroP) * 42}px)`,
              }}
            >
              <div
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 14,
                  padding: "10px 22px 10px 12px",
                  borderRadius: 999,
                  background: "rgba(183, 131, 242, 0.16)",
                  border: "1.5px solid rgba(216, 180, 254, 0.36)",
                  marginBottom: 24,
                }}
              >
                <Img
                  src={staticFile("shared/icon.png")}
                  style={{ width: 38, height: 38, borderRadius: 10, display: "block" }}
                />
                <span
                  style={{
                    fontFamily: IOS18_MONO,
                    fontSize: 22,
                    fontWeight: 700,
                    letterSpacing: 1.4,
                    color: "#EAD8FF",
                    textTransform: "uppercase",
                  }}
                >
                  BYOK Chat · iOS 1.8
                </span>
              </div>

              <h1
                style={{
                  margin: 0,
                  fontSize: isLandscape ? 96 : 86,
                  lineHeight: 1.0,
                  fontWeight: 900,
                  letterSpacing: -3.6,
                  color: AUBERGINE.ink,
                }}
              >
                <span style={{ display: "block" }}>Every AI model.</span>
                <span
                  style={{
                    display: "block",
                    backgroundImage:
                      "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 38%, #B783F2 70%, #6E8BFF 100%)",
                    WebkitBackgroundClip: "text",
                    backgroundClip: "text",
                    WebkitTextFillColor: "transparent",
                    color: "transparent",
                  }}
                >
                  Zero middleman.
                </span>
              </h1>

              <div
                style={{
                  display: "flex",
                  flexWrap: "wrap",
                  justifyContent: isLandscape ? "flex-start" : "center",
                  gap: 14,
                  marginTop: 28,
                }}
              >
                {["Direct API Keys", "Apple Keychain", "18+ Providers", "Local AI"].map(
                  (tag, i) => {
                    const tp = interpolate(
                      frame - (104 + i * 5),
                      [0, 12],
                      [0, 1],
                      { ...clamp, easing: easeOut }
                    );
                    return (
                      <div
                        key={tag}
                        style={{
                          padding: "10px 20px",
                          borderRadius: 999,
                          background: "rgba(255, 255, 255, 0.08)",
                          border: "1px solid rgba(255, 255, 255, 0.16)",
                          fontFamily: IOS18_MONO,
                          fontSize: 19,
                          fontWeight: 600,
                          color: AUBERGINE.ink,
                          opacity: tp,
                          transform: `translateY(${(1 - tp) * 14}px)`,
                        }}
                      >
                        {tag}
                      </div>
                    );
                  }
                )}
              </div>
            </div>

            {/* Burgundy iPhone 18 Pro Hero */}
            <div
              style={{
                transform: `translateY(${(1 - heroP) * 90 + heroFloat}px) scale(${0.86 + 0.14 * heroP}) rotate(${interpolate(heroP, [0, 1], [6, -2.5], clamp)}deg)`,
              }}
            >
              <FramedPhone
                image="iOS/1.8/01-chat-hero.png"
                width={isLandscape ? 420 : 450}
                finish="burgundy"
                glowColor="rgba(183, 131, 242, 0.45)"
              />
            </div>
          </div>
        </FitBox>
      ) : null}
    </BeatTransition>
  );
};
