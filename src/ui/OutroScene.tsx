import React from "react";
import { Bell, Check, MessageSquare, ThumbsUp } from "lucide-react";
import { Easing, Img, interpolate, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../lib/audio";
import type { ClipInfo } from "../lib/timeline";
import { TOKENS } from "../theme/tokens";
import { SPOKIO_BRAND } from "./BrandSting";
import { clipRange, cueFrame, fadeIn, sceneWindow, slideUpStyle, springAt } from "./motion";
import { SceneBeat } from "./primitives";

export type OutroSceneProps = {
  /** Voiceover clip for the outro narration (used to sync Like/Subscribe/Comment cues). */
  clip?: ClipInfo;
  chapterStartFrame: number;
  durationInFrames: number;
  /** Optional chapter-local frame when OutroScene enters (defaults to clip start). */
  startFrame?: number;
  likeWord?: string;
  subscribeWord?: string;
  commentWord?: string;
  signoffWord?: string;
  headline?: string;
  signoff?: string;
  /** Render optional dashed YouTube end-screen layout guides on the right (defaults to false). */
  showEndScreenGuides?: boolean;
};

/** Helper for a crisp button click dip (1 -> 0.91 -> 1.04 -> 1) anchored at `clickFrame`. */
const clickBounce = (frame: number, clickFrame: number): number => {
  if (frame < clickFrame) {
    return 1;
  }
  const dt = frame - clickFrame;
  if (dt < 4) {
    return interpolate(dt, [0, 4], [1, 0.91]);
  }
  if (dt < 10) {
    return interpolate(dt, [4, 10], [0.91, 1.05]);
  }
  if (dt < 16) {
    return interpolate(dt, [10, 16], [1.05, 1]);
  }
  return 1;
};

/**
 * Reusable Spokio Studio closing outro beat.
 *
 * - Displays Spokio Studio's mascot + wordmark on the left (strictly following brand guide:
 *   no recoloring, stretching, rotation, or shadows on the mascot).
 * - Animates a YouTube-style cursor clicking Like, Subscribe (+ ringing Bell), and Comment
 *   with crisp SFX (`mouse-click`, `pop-in`, `success-ding`, `bubble-pop`) synced to Whisper cues.
 * - Reserves the right-hand `680x360` end-screen card safe zones for YouTube end screens.
 */
export const OutroScene: React.FC<OutroSceneProps> = ({
  clip,
  chapterStartFrame,
  durationInFrames,
  startFrame,
  likeWord = "like",
  subscribeWord = "subscribe",
  commentWord = "comment",
  signoffWord = "next",
  headline = "Thanks for watching!",
  signoff = "See you in the next one!",
  showEndScreenGuides = false,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const beat = clipRange(clip, chapterStartFrame, 0, durationInFrames);
  const enterFrame = startFrame ?? beat.start;
  const likeCue = cueFrame(clip, likeWord, Math.round(beat.duration * 0.18), chapterStartFrame);
  const subscribeCue = cueFrame(
    clip,
    subscribeWord,
    Math.round(beat.duration * 0.34),
    chapterStartFrame
  );
  const commentCue = cueFrame(
    clip,
    commentWord,
    Math.round(beat.duration * 0.56),
    chapterStartFrame
  );
  const signoffCue = cueFrame(
    clip,
    signoffWord,
    Math.round(beat.duration * 0.78),
    chapterStartFrame
  );

  // Ensure strictly ascending cursor waypoints even if fallback offsets collide
  const c1 = likeCue;
  const c2 = Math.max(c1 + 14, subscribeCue);
  const c3 = Math.max(c2 + 14, commentCue);

  const window = sceneWindow(frame, enterFrame, beat.end, { keepAtEnd: true });
  const signoffOpacity = fadeIn(frame, signoffCue, 12);

  // Button states
  const liked = frame >= c1;
  const subscribed = frame >= c2;
  const commented = frame >= c3;

  // Bell wiggle animation right after Subscribe click
  const bellDt = Math.max(0, frame - c2);
  const bellRotate = subscribed
    ? Math.sin(bellDt * 0.85) * Math.exp(-bellDt * 0.12) * 20
    : 0;

  // Ripple ring progress on Like click
  const likeRipple = liked
    ? interpolate(frame, [c1, c1 + 18], [0, 1], {
        extrapolateLeft: "clamp",
        extrapolateRight: "clamp",
      })
    : 0;

  // Comment toast pop-in after Comment click
  const commentToastSpring = springAt(frame, fps, c3, { damping: 15, stiffness: 190, mass: 0.75 });

  // Animated cursor coordinates relative to the 900px YouTube action bar
  // Button centers: Like (132, 54), Subscribe (430, 54), Comment (748, 54)
  const cursorEnterStart = Math.max(enterFrame + 4, c1 - 16);
  const glide1Start = Math.max(c1 + 6, c2 - 12);
  const glide2Start = Math.max(c2 + 6, c3 - 12);
  const cursorExitStart = c3 + 12;

  let cursorX = 50;
  let cursorY = 135;

  if (frame < c1) {
    const p = interpolate(frame, [cursorEnterStart, c1], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    });
    cursorX = interpolate(p, [0, 1], [50, 132]);
    cursorY = interpolate(p, [0, 1], [135, 54]);
  } else if (frame < glide1Start) {
    cursorX = 132;
    cursorY = 54;
  } else if (frame < c2) {
    const p = interpolate(frame, [glide1Start, c2], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.cubic),
    });
    cursorX = interpolate(p, [0, 1], [132, 430]);
    cursorY = 54 - Math.sin(p * Math.PI) * 14;
  } else if (frame < glide2Start) {
    cursorX = 430;
    cursorY = 54;
  } else if (frame < c3) {
    const p = interpolate(frame, [glide2Start, c3], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.cubic),
    });
    cursorX = interpolate(p, [0, 1], [430, 748]);
    cursorY = 54 - Math.sin(p * Math.PI) * 14;
  } else {
    cursorX = 748;
    cursorY = 54;
  }

  const cursorOpacity = Math.min(
    interpolate(frame, [cursorEnterStart, cursorEnterStart + 6], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }),
    interpolate(frame, [cursorExitStart, cursorExitStart + 10], [1, 0], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    })
  );

  // Brief cursor press scale on each click
  const cursorClickScale = Math.min(
    clickBounce(frame, c1),
    clickBounce(frame, c2),
    clickBounce(frame, c3)
  );

  return (
    <>
      <Sfx name="slide" from={enterFrame} durationInFrames={28} volume={0.22} />
      <Sfx name="mouse-click" from={c1} volume={0.34} />
      <Sfx name="pop-in" from={c1 + 2} volume={0.26} />
      <Sfx name="mouse-click" from={c2} volume={0.34} />
      <Sfx name="success-ding" from={c2 + 2} durationInFrames={30} volume={0.28} />
      <Sfx name="mouse-click" from={c3} volume={0.34} />
      <Sfx name="bubble-pop" from={c3 + 2} volume={0.28} />
      <Sfx name="chime-positive" from={signoffCue} durationInFrames={36} volume={0.22} />

      <SceneBeat window={window}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 680px",
            alignItems: "center",
            gap: 60,
          }}
        >
          {/* Left side: Spokio Studio lockup + Headline + Interactive YouTube Action Bar */}
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              gap: 32,
            }}
          >
            {/* Spokio Studio Brand Lockup Card */}
            <div style={slideUpStyle(frame, fps, enterFrame + 2, 20)}>
              <div
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 28,
                  backgroundColor: SPOKIO_BRAND.peach,
                  borderRadius: 32,
                  padding: "24px 40px",
                }}
              >
                <Img
                  src={staticFile("assets/brand/spokio-mascot.svg")}
                  style={{ width: 96, height: 96, display: "block", flexShrink: 0 }}
                />
                <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
                  <Img
                    src={staticFile("assets/brand/spokio-wordmark.svg")}
                    style={{ width: 320, height: 74, display: "block" }}
                  />
                  <div
                    style={{
                      width: 140,
                      height: 6,
                      borderRadius: 999,
                      overflow: "hidden",
                      display: "flex",
                      marginLeft: 6,
                    }}
                  >
                    <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.teal }} />
                    <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.mustard }} />
                    <div style={{ flex: 1, backgroundColor: SPOKIO_BRAND.coral }} />
                  </div>
                </div>
              </div>
            </div>

            {/* Closing Headline & Sign-off */}
            <div style={slideUpStyle(frame, fps, enterFrame + 8, 18)}>
              <div
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 64,
                  fontWeight: 700,
                  lineHeight: 1.08,
                  letterSpacing: "-0.02em",
                  color: TOKENS.colors.textPrimary,
                }}
              >
                {headline}
              </div>
              <div
                style={{
                  marginTop: 10,
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 42,
                  fontWeight: 700,
                  color: SPOKIO_BRAND.mustard,
                  opacity: 0.35 + signoffOpacity * 0.65,
                }}
              >
                {signoff}
              </div>
            </div>

            {/* Interactive YouTube-style Action Bar + Animated Cursor */}
            <div style={slideUpStyle(frame, fps, enterFrame + 12, 18)}>
              <div
                style={{
                  position: "relative",
                  width: 900,
                  backgroundColor: TOKENS.colors.surface,
                  border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                  borderRadius: 28,
                  padding: "20px 24px",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  gap: 20,
                }}
              >
                {/* 1. Like Pill */}
                <div
                  style={{
                    position: "relative",
                    width: 216,
                    height: 68,
                    borderRadius: 999,
                    transform: `scale(${clickBounce(frame, c1)})`,
                    backgroundColor: liked
                      ? "rgba(127, 181, 166, 0.22)"
                      : "rgba(255, 255, 255, 0.06)",
                    border: `2px solid ${liked ? SPOKIO_BRAND.teal : TOKENS.colors.border}`,
                    boxShadow: liked ? "0 0 24px rgba(127, 181, 166, 0.28)" : "none",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  {likeRipple > 0 && likeRipple < 1 ? (
                    <div
                      style={{
                        position: "absolute",
                        inset: -6,
                        borderRadius: 999,
                        border: `2px solid ${SPOKIO_BRAND.teal}`,
                        opacity: 1 - likeRipple,
                        transform: `scale(${1 + likeRipple * 0.16})`,
                      }}
                    />
                  ) : null}
                  <ThumbsUp
                    size={26}
                    strokeWidth={2.4}
                    color={liked ? SPOKIO_BRAND.teal : TOKENS.colors.textSecondary}
                    fill={liked ? SPOKIO_BRAND.teal : "none"}
                  />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 700,
                      color: liked ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary,
                    }}
                  >
                    {liked ? "Liked" : "Like"}
                  </span>
                </div>

                {/* 2. Subscribe -> Subscribed + Ringing Bell Pill */}
                <div
                  style={{
                    width: 344,
                    height: 68,
                    borderRadius: 999,
                    transform: `scale(${clickBounce(frame, c2)})`,
                    backgroundColor: subscribed
                      ? TOKENS.colors.surfaceElevated
                      : SPOKIO_BRAND.coral,
                    border: `2px solid ${subscribed ? SPOKIO_BRAND.coral : SPOKIO_BRAND.coral}`,
                    boxShadow: subscribed
                      ? "0 0 26px rgba(232, 130, 94, 0.3)"
                      : "0 6px 20px rgba(232, 130, 94, 0.26)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  {subscribed ? (
                    <Check size={26} strokeWidth={3} color={SPOKIO_BRAND.coral} />
                  ) : null}
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 700,
                      color: subscribed ? TOKENS.colors.textPrimary : SPOKIO_BRAND.ink,
                    }}
                  >
                    {subscribed ? "Subscribed" : "Subscribe"}
                  </span>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      transform: `rotate(${bellRotate}deg)`,
                      transformOrigin: "50% 15%",
                    }}
                  >
                    <Bell
                      size={24}
                      strokeWidth={2.4}
                      color={subscribed ? SPOKIO_BRAND.mustard : SPOKIO_BRAND.ink}
                      fill={subscribed ? SPOKIO_BRAND.mustard : "none"}
                    />
                  </div>
                </div>

                {/* 3. Comment Pill */}
                <div
                  style={{
                    width: 248,
                    height: 68,
                    borderRadius: 999,
                    transform: `scale(${clickBounce(frame, c3)})`,
                    backgroundColor: commented
                      ? "rgba(233, 185, 73, 0.2)"
                      : "rgba(255, 255, 255, 0.06)",
                    border: `2px solid ${commented ? SPOKIO_BRAND.mustard : TOKENS.colors.border}`,
                    boxShadow: commented ? "0 0 24px rgba(233, 185, 73, 0.26)" : "none",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  <MessageSquare
                    size={25}
                    strokeWidth={2.4}
                    color={commented ? SPOKIO_BRAND.mustard : TOKENS.colors.textSecondary}
                    fill={commented ? SPOKIO_BRAND.mustard : "none"}
                  />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 700,
                      color: commented ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary,
                    }}
                  >
                    Comment
                  </span>
                </div>

                {/* Animated Mouse Cursor gliding & clicking across the 3 pills */}
                {cursorOpacity > 0.01 ? (
                  <svg
                    width={42}
                    height={42}
                    viewBox="0 0 36 36"
                    style={{
                      position: "absolute",
                      left: cursorX,
                      top: cursorY,
                      opacity: cursorOpacity,
                      transform: `scale(${cursorClickScale})`,
                      transformOrigin: "4px 4px",
                      pointerEvents: "none",
                      filter: "drop-shadow(0 4px 10px rgba(0, 0, 0, 0.45))",
                    }}
                  >
                    <path
                      d="M5 3 L5 28 L12 21 L17 31 L21 29 L16 19 L26 19 Z"
                      fill="#FFFFFF"
                      stroke="#0F172A"
                      strokeWidth={2.4}
                      strokeLinejoin="round"
                    />
                  </svg>
                ) : null}
              </div>

              {/* Mini comment prompt toast that pops in on the Comment click */}
              <div
                style={{
                  marginTop: 18,
                  height: 52,
                  display: "flex",
                  justifyContent: "flex-end",
                  width: 900,
                }}
              >
                {commented ? (
                  <div
                    style={{
                      opacity: commentToastSpring,
                      transform: `translateY(${interpolate(commentToastSpring, [0, 1], [12, 0])}px)`,
                      backgroundColor: TOKENS.colors.surfaceElevated,
                      border: `1.5px solid ${SPOKIO_BRAND.mustard}`,
                      borderRadius: 16,
                      padding: "10px 22px",
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 12,
                      fontFamily: TOKENS.fonts.sans,
                      fontSize: 20,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    <span style={{ color: SPOKIO_BRAND.mustard, fontWeight: 700 }}>💬</span>
                    <span>Drop your thoughts or questions in the comments below!</span>
                  </div>
                ) : null}
              </div>
            </div>
          </div>

          {/* Right side: Reserved YouTube End-Screen Card Safe Zones (680x360 each) */}
          <div style={{ display: "flex", flexDirection: "column", gap: 40, width: 680 }}>
            {showEndScreenGuides
              ? ["UP NEXT", "RECOMMENDED"].map((slotLabel) => (
                  <div
                    key={slotLabel}
                    style={{
                      width: 680,
                      height: 360,
                      borderRadius: 24,
                      border: "2px dashed rgba(255, 255, 255, 0.14)",
                      backgroundColor: "rgba(255, 255, 255, 0.02)",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                    }}
                  >
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        letterSpacing: "0.14em",
                        color: "rgba(168, 184, 206, 0.35)",
                      }}
                    >
                      {slotLabel}
                    </span>
                  </div>
                ))
              : null}
          </div>
        </div>
      </SceneBeat>
    </>
  );
};
