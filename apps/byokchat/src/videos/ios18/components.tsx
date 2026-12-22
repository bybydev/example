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
import {
  clamp,
  countUp,
  easeOut,
  SharedSfx,
  StreamText,
  typed,
  type SharedSfxName,
} from "@promo-kit/core";
import {
  ANALYTICS_DAILY_BARS,
  ANALYTICS_MODEL_SHARES,
  BUILT_IN_V18_TOOLS,
  CHAT_ANSWER_TEXT,
  CHAT_PROMPT_TEXT,
  EXTRA_PROVIDER_ICONS,
  PRIVACY_PILLARS,
  type McpServerItem,
  type SpotlightProvider,
} from "./data";
import { AUBERGINE, IOS18_FONT, IOS18_MONO, MORPH_THEMES } from "./theme";

const FRAME_ASSETS = {
  burgundy: "shared/frames/iphone-18-pro-burgundy-portrait.png",
  black: "shared/frames/iphone-18-pro-black-portrait.png",
} as const;

export type PhoneFinish = keyof typeof FRAME_ASSETS;
export type Density = "compact" | "standard" | "large";

/** Authentic iPhone 18 Pro portrait frame (1350x2760 source, screen hole 1206x2622 at 72,69). */
export const FramedPhone: React.FC<{
  image?: string;
  width: number;
  finish?: PhoneFinish;
  glowColor?: string;
  rotate?: number;
  style?: React.CSSProperties;
  children?: React.ReactNode;
}> = ({
  image,
  width,
  finish = "burgundy",
  glowColor = "rgba(183, 131, 242, 0.34)",
  rotate = 0,
  style,
  children,
}) => {
  const s = width / 1350;
  const height = Math.round(2760 * s);
  const screenLeft = Math.round(72 * s);
  const screenTop = Math.round(69 * s);
  const screenWidth = Math.round(1206 * s);
  const screenHeight = Math.round(2622 * s);
  const screenRadius = Math.round(165 * s);

  return (
    <div
      style={{
        position: "relative",
        width,
        height,
        transform: rotate !== 0 ? `rotate(${rotate}deg)` : undefined,
        transformOrigin: "center",
        flexShrink: 0,
        ...style,
      }}
    >
      <div
        style={{
          position: "absolute",
          left: screenLeft,
          top: screenTop,
          width: screenWidth,
          height: screenHeight,
          borderRadius: screenRadius,
          overflow: "hidden",
          background: "#130E1B",
        }}
      >
        {image ? (
          <Img
            src={staticFile(image)}
            style={{
              width: "100%",
              height: "100%",
              display: "block",
              objectFit: "cover",
            }}
          />
        ) : (
          children
        )}
      </div>

      <Img
        src={staticFile(FRAME_ASSETS[finish])}
        style={{
          position: "absolute",
          inset: 0,
          width: "100%",
          height: "100%",
          display: "block",
          pointerEvents: "none",
          filter: `drop-shadow(0 28px 46px rgba(0, 0, 0, 0.62)) drop-shadow(0 0 42px ${glowColor})`,
        }}
      />
    </div>
  );
};

/** Cropped high-res zoom card extracted directly from a 1206x2622 iOS 1.8 screenshot. */
export const RawCropCard: React.FC<{
  image: string;
  cropX: number;
  cropY: number;
  cropW: number;
  cropH: number;
  displayWidth: number;
  radius?: number;
  borderColor?: string;
  label?: string;
  accentColor?: string;
  style?: React.CSSProperties;
}> = ({
  image,
  cropX,
  cropY,
  cropW,
  cropH,
  displayWidth,
  radius = 24,
  borderColor = "rgba(216, 180, 254, 0.34)",
  label,
  accentColor = AUBERGINE.accent,
  style,
}) => {
  const scale = displayWidth / cropW;
  const displayHeight = Math.round(cropH * scale);

  return (
    <div style={{ position: "relative", width: displayWidth, ...style }}>
      {label ? (
        <div
          style={{
            position: "absolute",
            top: -15,
            left: 18,
            zIndex: 4,
            padding: "5px 14px",
            borderRadius: 999,
            background: accentColor,
            color: "#130E1B",
            fontFamily: IOS18_MONO,
            fontSize: 13,
            fontWeight: 800,
            letterSpacing: 1.1,
            textTransform: "uppercase",
            boxShadow: "0 8px 20px rgba(0,0,0,0.4)",
          }}
        >
          {label}
        </div>
      ) : null}
      <div
        style={{
          position: "relative",
          width: displayWidth,
          height: displayHeight,
          borderRadius: radius,
          overflow: "hidden",
          background: "#1E1629",
          boxShadow:
            "0 26px 60px rgba(0, 0, 0, 0.58), 0 0 0 1.5px rgba(255,255,255,0.08)",
        }}
      >
        <Img
          src={staticFile(image)}
          style={{
            position: "absolute",
            left: -cropX * scale,
            top: -cropY * scale,
            width: 1206 * scale,
            height: 2622 * scale,
            maxWidth: "none",
            display: "block",
          }}
        />
        <div
          style={{
            position: "absolute",
            inset: 0,
            borderRadius: radius,
            border: `1.5px solid ${borderColor}`,
            pointerEvents: "none",
          }}
        />
      </div>
    </div>
  );
};

/**
 * Minimal, filmic kinetic typography (zero screenshot pills, zero chip walls).
 * Lets the visuals breathe while giving clean narrative cadence.
 */
export const FilmTitle: React.FC<{
  kicker?: string;
  lines: readonly string[];
  highlightLine?: number;
  subline?: string;
  align: "left" | "center";
  size: number;
  subSize?: number;
  accent?: string;
  secondaryAccent?: string;
  ink?: string;
  subInk?: string;
  delay?: number;
  style?: React.CSSProperties;
}> = ({
  kicker,
  lines,
  highlightLine = lines.length - 1,
  subline,
  align,
  size,
  subSize = Math.round(size * 0.34),
  accent = AUBERGINE.accent,
  secondaryAccent = AUBERGINE.secondaryAccent,
  ink = AUBERGINE.ink,
  subInk = AUBERGINE.sub,
  delay = 3,
  style,
}) => {
  const frame = useCurrentFrame();

  const kickerP = interpolate(frame - delay, [0, 12], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const subP = interpolate(frame - (delay + 12), [0, 14], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: align === "left" ? "flex-start" : "center",
        textAlign: align,
        fontFamily: IOS18_FONT,
        ...style,
      }}
    >
      {kicker ? (
        <div
          style={{
            fontFamily: IOS18_MONO,
            fontSize: Math.max(14, Math.round(size * 0.21)),
            fontWeight: 700,
            letterSpacing: 2.6,
            textTransform: "uppercase",
            color: accent,
            opacity: kickerP,
            transform: `translateY(${(1 - kickerP) * 12}px)`,
            marginBottom: 12,
          }}
        >
          {kicker}
        </div>
      ) : null}

      <h1
        style={{
          margin: 0,
          fontSize: size,
          lineHeight: 1.02,
          fontWeight: 800,
          letterSpacing: size >= 70 ? -3.0 : -2.0,
          color: ink,
        }}
      >
        {lines.map((line, idx) => {
          const lineP = interpolate(frame - (delay + 3 + idx * 5), [0, 14], [0, 1], {
            ...clamp,
            easing: easeOut,
          });
          const isHighlight = idx === highlightLine;
          return (
            <span
              key={`${idx}-${line}`}
              style={{
                display: "block",
                opacity: lineP,
                transform: `translateY(${(1 - lineP) * 28}px)`,
                filter: `blur(${(1 - lineP) * 6}px)`,
                ...(isHighlight
                  ? {
                      paddingBottom: "0.08em",
                      marginBottom: "-0.08em",
                      backgroundImage: `linear-gradient(96deg, #FFFFFF 0%, ${accent} 52%, ${secondaryAccent} 100%)`,
                      WebkitBackgroundClip: "text",
                      backgroundClip: "text",
                      WebkitTextFillColor: "transparent",
                      color: "transparent",
                    }
                  : {}),
              }}
            >
              {line}
            </span>
          );
        })}
      </h1>

      {subline ? (
        <p
          style={{
            margin: "14px 0 0 0",
            fontSize: subSize,
            lineHeight: 1.38,
            fontWeight: 500,
            color: subInk,
            opacity: subP,
            transform: `translateY(${(1 - subP) * 12}px)`,
          }}
        >
          {subline}
        </p>
      ) : null}
    </div>
  );
};

/** Dynamic beat-to-beat transition wrapper (whip-slide, zoom-punch, lift-fade). */
export const BeatTransition: React.FC<{
  duration: number;
  enter?: "none" | "whip-left" | "whip-up" | "punch";
  exit?: "none" | "whip-left" | "whip-up" | "zoom-out";
  children: React.ReactNode;
}> = ({ duration, enter = "whip-up", exit = "whip-up", children }) => {
  const frame = useCurrentFrame();
  const inP =
    enter === "none"
      ? 1
      : interpolate(frame, [0, 11], [0, 1], { ...clamp, easing: easeOut });
  const outP =
    exit === "none"
      ? 0
      : interpolate(frame, [duration - 11, duration], [0, 1], {
          ...clamp,
          easing: easeOut,
        });

  let tx = 0;
  let ty = 0;
  let scale = 1;
  let blur = 0;

  if (enter === "whip-left") {
    tx += (1 - inP) * 110;
    blur += (1 - inP) * 7;
  } else if (enter === "whip-up") {
    ty += (1 - inP) * 56;
    scale *= 0.96 + 0.04 * inP;
    blur += (1 - inP) * 5;
  } else if (enter === "punch") {
    scale *= 1.12 - 0.12 * inP;
    blur += (1 - inP) * 8;
  }

  if (exit === "whip-left") {
    tx -= outP * 110;
    blur += outP * 7;
  } else if (exit === "whip-up") {
    ty -= outP * 48;
    scale *= 1 + outP * 0.03;
    blur += outP * 6;
  } else if (exit === "zoom-out") {
    scale *= 1 - outP * 0.08;
    blur += outP * 6;
  }

  return (
    <AbsoluteFill
      style={{
        opacity: Math.min(inP, 1 - outP),
        transform: `translate(${tx}px, ${ty}px) scale(${scale})`,
        filter: blur > 0.2 ? `blur(${blur.toFixed(1)}px)` : undefined,
      }}
    >
      {children}
    </AbsoluteFill>
  );
};

/** Authentic iOS 26 accent switch toggle. */
export const IosToggle: React.FC<{
  on: boolean;
  progress?: number;
  accent?: string;
}> = ({ on, progress, accent = AUBERGINE.accent }) => {
  const p = Math.max(0, Math.min(1, progress ?? (on ? 1 : 0)));
  const knobX = 3 + p * 22;
  return (
    <div
      style={{
        width: 52,
        height: 30,
        borderRadius: 999,
        background:
          p > 0.5
            ? `linear-gradient(135deg, ${accent}, #9B6BFF)`
            : "rgba(255,255,255,0.16)",
        position: "relative",
        flexShrink: 0,
        boxShadow: p > 0.5 ? `0 0 18px ${accent}66` : undefined,
      }}
    >
      <div
        style={{
          position: "absolute",
          top: 3,
          left: knobX,
          width: 24,
          height: 24,
          borderRadius: 999,
          background: "#FFFFFF",
          boxShadow: "0 2px 6px rgba(0,0,0,0.35)",
        }}
      />
    </div>
  );
};

/** Compact helper for beat-synced SFX from @promo-kit/media. */
export const SfxCue: React.FC<{
  name: SharedSfxName;
  at: number;
  volume?: number;
}> = ({ name, at, volume = 0.34 }) => (
  <SharedSfx name={name} from={at} volume={volume} />
);

/** Inline shield + lock glyph (Apple Keychain / on-device vault). */
export const KeychainGlyph: React.FC<{
  size?: number;
  color?: string;
}> = ({ size = 40, color = "#6EE7B7" }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" aria-hidden>
    <path
      d="M12 2.4 4.4 5.4v5.9c0 4.6 3.1 8.8 7.6 10.3 4.5-1.5 7.6-5.7 7.6-10.3V5.4L12 2.4Z"
      stroke={color}
      strokeWidth="1.7"
      strokeLinejoin="round"
    />
    <rect
      x="8.1"
      y="11.1"
      width="7.8"
      height="6.4"
      rx="1.6"
      stroke={color}
      strokeWidth="1.6"
    />
    <path
      d="M9.6 11.1V9.5a2.4 2.4 0 0 1 4.8 0v1.6"
      stroke={color}
      strokeWidth="1.6"
      strokeLinecap="round"
    />
    <circle cx="12" cy="14.2" r="1.05" fill={color} />
  </svg>
);

/** Animated vault core emblem that fills the privacy panel between pipeline and pillars. */
export const VaultCore: React.FC<{
  size?: number;
  style?: React.CSSProperties;
}> = ({ size = 180, style }) => {
  const frame = useCurrentFrame();
  const pulse = 0.5 + 0.5 * Math.sin((frame / 30) * 2.4);
  const rot = (frame * 0.85) % 360;
  const dotAngle = (frame * 1.9) % 360;

  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        minHeight: 0,
        ...style,
      }}
    >
      <div style={{ position: "relative", width: size, height: size }}>
        <div
          style={{
            position: "absolute",
            inset: -size * 0.2,
            borderRadius: "50%",
            background: `radial-gradient(circle, rgba(52,211,153,${0.15 + 0.1 * pulse}) 0%, rgba(110,139,255,${0.09 + 0.06 * pulse}) 44%, transparent 72%)`,
            filter: "blur(10px)",
          }}
        />
        <svg
          width={size}
          height={size}
          viewBox="0 0 200 200"
          style={{ position: "absolute", inset: 0, transform: `rotate(${rot}deg)` }}
        >
          <circle
            cx="100"
            cy="100"
            r="94"
            fill="none"
            stroke="rgba(52,211,153,0.34)"
            strokeWidth="1.4"
            strokeDasharray="3 9"
            strokeLinecap="round"
          />
        </svg>
        <svg
          width={size}
          height={size}
          viewBox="0 0 200 200"
          style={{ position: "absolute", inset: 0, transform: `rotate(${-rot * 0.6}deg)` }}
        >
          <circle
            cx="100"
            cy="100"
            r="77"
            fill="none"
            stroke="rgba(110,139,255,0.28)"
            strokeWidth="1.4"
            strokeDasharray="24 16"
            strokeLinecap="round"
          />
        </svg>
        <div
          style={{
            position: "absolute",
            inset: 0,
            transform: `rotate(${dotAngle}deg)`,
          }}
        >
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: size * 0.03,
              width: Math.max(5, size * 0.032),
              height: Math.max(5, size * 0.032),
              marginLeft: -Math.max(5, size * 0.032) / 2,
              borderRadius: 999,
              background: "#6EE7B7",
              boxShadow: "0 0 12px rgba(110,231,183,0.9)",
            }}
          />
        </div>
        <div
          style={{
            position: "absolute",
            left: "50%",
            top: "50%",
            width: size * 0.46,
            height: size * 0.46,
            transform: "translate(-50%, -50%)",
            borderRadius: size * 0.14,
            background: "linear-gradient(160deg, #1A2C2A 0%, #141E30 100%)",
            border: "1.5px solid rgba(52,211,153,0.55)",
            boxShadow: `0 16px 40px rgba(0,0,0,0.5), 0 0 28px rgba(52,211,153,${0.16 + 0.14 * pulse})`,
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          <KeychainGlyph size={size * 0.24} color="#6EE7B7" />
        </div>
      </div>
    </div>
  );
};

/* -------------------------------------------------------------------------- */
/*  Reusable High-Craft SwiftUI / Motion Modules                              */
/* -------------------------------------------------------------------------- */

export const LiveChatCard: React.FC<{
  density?: Density;
  style?: React.CSSProperties;
}> = ({ density = "standard", style }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const typedPrompt = typed(CHAT_PROMPT_TEXT, frame, 4, 66);
  const sent = frame >= 34;
  const msgSpring = spring({
    frame: frame - 34,
    fps,
    config: { damping: 15, stiffness: 180, mass: 0.7 },
  });
  const reasonSpring = spring({
    frame: frame - 42,
    fps,
    config: { damping: 16, stiffness: 165, mass: 0.7 },
  });
  const answerSpring = spring({
    frame: frame - 50,
    fps,
    config: { damping: 16, stiffness: 160, mass: 0.75 },
  });
  const codeSpring = spring({
    frame: frame - 84,
    fps,
    config: { damping: 16, stiffness: 150, mass: 0.8 },
  });

  const isLarge = density === "large";
  const isCompact = density === "compact";

  return (
    <div
      style={{
        borderRadius: isLarge ? 44 : 38,
        background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 42%, ${AUBERGINE.gradientEnd} 100%)`,
        border: `2px solid ${AUBERGINE.border}`,
        boxShadow:
          "0 36px 90px rgba(0,0,0,0.65), inset 0 1px 0 rgba(255,255,255,0.12)",
        padding: isLarge ? 40 : isCompact ? 26 : 32,
        boxSizing: "border-box",
        display: "flex",
        flexDirection: "column",
        justifyContent: "space-between",
        fontFamily: IOS18_FONT,
        ...style,
      }}
    >
      <div>
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            marginBottom: isLarge ? 32 : isCompact ? 18 : 26,
          }}
        >
          <div
            style={{
              width: isLarge ? 50 : 42,
              height: isLarge ? 50 : 42,
              borderRadius: 999,
              background: "rgba(255,255,255,0.09)",
              border: "1px solid rgba(255,255,255,0.18)",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              gap: 4,
            }}
          >
            {[0, 1, 2].map((r) => (
              <div
                key={r}
                style={{
                  width: 16,
                  height: 2,
                  borderRadius: 2,
                  background: AUBERGINE.ink,
                }}
              />
            ))}
          </div>

          <div
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 10,
              fontSize: isLarge ? 26 : 21,
              fontWeight: 700,
              color: AUBERGINE.ink,
            }}
          >
            <span
              style={{
                width: isLarge ? 32 : 28,
                height: isLarge ? 32 : 28,
                borderRadius: 8,
                background: "rgba(59, 130, 246, 0.25)",
                color: "#60A5FA",
                display: "inline-flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              <svg width={isLarge ? 14 : 12} height={isLarge ? 14 : 12} viewBox="0 0 14 12" fill="none">
                <path d="M7 1L13 11H1L7 1Z" fill="#60A5FA" />
              </svg>
            </span>
            <span>Product Launch</span>
          </div>

          <div
            style={{
              padding: isLarge ? "10px 20px" : "8px 16px",
              borderRadius: 999,
              background: "rgba(183, 131, 242, 0.20)",
              border: "1px solid rgba(216, 180, 254, 0.34)",
              fontFamily: IOS18_MONO,
              fontSize: isLarge ? 16 : 13,
              fontWeight: 700,
              color: "#EAD8FF",
            }}
          >
            Claude Sonnet 5.5
          </div>
        </div>

        {sent ? (
          <div
            style={{
              alignSelf: "flex-end",
              marginLeft: "auto",
              maxWidth: "84%",
              padding: isLarge ? "20px 26px" : "15px 20px",
              borderRadius: 24,
              background: AUBERGINE.elevated,
              border: `1px solid ${AUBERGINE.border}`,
              color: AUBERGINE.ink,
              fontSize: isLarge ? 24 : 19,
              lineHeight: 1.4,
              fontWeight: 500,
              opacity: interpolate(msgSpring, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - msgSpring) * 24}px)`,
              marginBottom: isLarge ? 26 : 16,
            }}
          >
            {CHAT_PROMPT_TEXT}
          </div>
        ) : null}

        {frame >= 42 ? (
          <div
            style={{
              opacity: interpolate(reasonSpring, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - reasonSpring) * 18}px)`,
              marginBottom: isLarge ? 26 : 16,
            }}
          >
            <div
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 10,
                color: AUBERGINE.sub,
                fontSize: isLarge ? 22 : 17,
                fontWeight: 600,
                marginBottom: 10,
              }}
            >
              <span
                style={{
                  display: "inline-block",
                  width: isLarge ? 13 : 10,
                  height: isLarge ? 13 : 10,
                  background: AUBERGINE.accent,
                  transform: "rotate(45deg)",
                  borderRadius: 2,
                }}
              />
              <span>Thought for 3s · 2 tools ›</span>
            </div>
            <div style={{ display: "flex", gap: 12 }}>
              {[
                { label: "Web Fetch", color: "#38BDF8" },
                { label: "Saved Memory", color: "#B783F2" },
              ].map((tool) => (
                <div
                  key={tool.label}
                  style={{
                    padding: isLarge ? "8px 16px" : "6px 13px",
                    borderRadius: 999,
                    background: `${tool.color}1C`,
                    border: `1px solid ${tool.color}55`,
                    color: tool.color,
                    fontFamily: IOS18_MONO,
                    fontSize: isLarge ? 16 : 13,
                    fontWeight: 700,
                  }}
                >
                  <span style={{ display: "inline-flex", alignItems: "center", gap: 6 }}>
                    <svg width="12" height="12" viewBox="0 0 12 12" fill="none">
                      <path d="M2 6.5L5 9.5L10 3" stroke={tool.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
                    </svg>
                    {tool.label}
                  </span>
                </div>
              ))}
            </div>
          </div>
        ) : null}

        {frame >= 50 ? (
          <div
            style={{
              opacity: interpolate(answerSpring, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - answerSpring) * 16}px)`,
            }}
          >
            <div
              style={{
                fontSize: isLarge ? 30 : 24,
                fontWeight: 800,
                color: AUBERGINE.ink,
                marginBottom: 10,
                letterSpacing: -0.5,
              }}
            >
              Edge Caching Rollout
            </div>
            <div
              style={{
                fontSize: isLarge ? 23 : 18,
                lineHeight: 1.48,
                color: "#E8DFF2",
                marginBottom: isLarge ? 26 : 16,
              }}
            >
              <StreamText
                text={CHAT_ANSWER_TEXT}
                start={52}
                wps={21}
                cursorColor={AUBERGINE.accent}
              />
            </div>
          </div>
        ) : null}

        {frame >= 84 ? (
          <div
            style={{
              borderRadius: 22,
              background: "#1B1325",
              border: `1px solid ${AUBERGINE.border}`,
              overflow: "hidden",
              opacity: interpolate(codeSpring, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - codeSpring) * 20}px)`,
            }}
          >
            <div
              style={{
                padding: isLarge ? "12px 20px" : "9px 16px",
                borderBottom: "1px solid rgba(255,255,255,0.08)",
                display: "flex",
                justifyContent: "space-between",
                fontFamily: IOS18_MONO,
                fontSize: isLarge ? 15 : 13,
                color: AUBERGINE.sub,
              }}
            >
              <span>• SWIFT</span>
              <span>Copy</span>
            </div>
            <div
              style={{
                padding: isLarge ? "18px 22px" : "13px 18px",
                fontFamily: IOS18_MONO,
                fontSize: isLarge ? 19 : 15,
                lineHeight: 1.55,
                color: "#F5EFFA",
              }}
            >
              <div>
                <span style={{ color: "#F472B6" }}>let</span> policy ={" "}
                <span style={{ color: "#C4B5FD" }}>GatewayCachePolicy</span>(
              </div>
              <div style={{ paddingLeft: 20 }}>
                maxAge: <span style={{ color: "#38BDF8" }}>.seconds(60)</span>,
              </div>
              <div style={{ paddingLeft: 20 }}>
                staleWhileRevalidate:{" "}
                <span style={{ color: "#38BDF8" }}>.seconds(300)</span>
              </div>
              <div>)</div>
            </div>
          </div>
        ) : null}
      </div>

      <div
        style={{
          padding: isLarge ? "16px 22px" : "13px 18px",
          borderRadius: 999,
          background: "rgba(255,255,255,0.07)",
          border: `1.5px solid ${AUBERGINE.border}`,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          gap: 14,
        }}
      >
        <span style={{ fontSize: isLarge ? 26 : 22, color: AUBERGINE.sub, fontWeight: 600 }}>
          +
        </span>
        <div
          style={{
            flex: 1,
            fontSize: isLarge ? 21 : 17,
            color: sent ? AUBERGINE.sub : AUBERGINE.ink,
            whiteSpace: "nowrap",
            overflow: "hidden",
            textOverflow: "ellipsis",
          }}
        >
          {sent ? "Message..." : typedPrompt || "Message..."}
        </div>
        <div
          style={{
            width: isLarge ? 42 : 36,
            height: isLarge ? 42 : 36,
            borderRadius: 999,
            background: sent ? "rgba(255,255,255,0.10)" : AUBERGINE.accent,
            color: sent ? AUBERGINE.ink : "#130E1B",
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
            fontSize: isLarge ? 18 : 16,
            fontWeight: 800,
          }}
        >
          ↑
        </div>
      </div>
    </div>
  );
};

/** Focused spotlight callout card for key provider moments (replaces redundant 6-card wall). */
export const SpotlightProviderBadge: React.FC<{
  provider: SpotlightProvider;
  density?: Density;
  style?: React.CSSProperties;
}> = ({ provider, density = "standard", style }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p = spring({
    frame: frame - provider.at,
    fps,
    config: { damping: 14, stiffness: 185, mass: 0.72 },
  });
  const op = interpolate(frame - provider.at, [0, 7], [0, 1], clamp);
  const isLarge = density === "large";
  const isNew = provider.badge === "NEW 1.8";

  return (
    <div
      style={{
        padding: isLarge ? "20px 24px" : "16px 20px",
        borderRadius: 24,
        background: "rgba(28, 20, 40, 0.94)",
        border: `1.5px solid ${isNew ? "rgba(183,131,242,0.78)" : "rgba(110,139,255,0.52)"}`,
        boxShadow: "0 22px 54px rgba(0,0,0,0.56)",
        display: "flex",
        alignItems: "center",
        gap: 16,
        opacity: op,
        transform: `translateY(${(1 - p) * 28}px) scale(${0.92 + 0.08 * p})`,
        fontFamily: IOS18_FONT,
        ...style,
      }}
    >
      <div
        style={{
          width: isLarge ? 54 : 46,
          height: isLarge ? 54 : 46,
          borderRadius: 15,
          background: provider.bg,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          flexShrink: 0,
          boxShadow: `0 8px 20px ${provider.bg}55`,
        }}
      >
        <Img
          src={staticFile(provider.icon)}
          style={{
            width: isLarge ? 28 : 24,
            height: isLarge ? 28 : 24,
            filter: "brightness(0) invert(1)",
          }}
        />
      </div>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div
          style={{
            fontSize: isLarge ? 22 : 19,
            fontWeight: 800,
            color: AUBERGINE.ink,
          }}
        >
          {provider.name}
        </div>
        <div style={{ fontSize: isLarge ? 16 : 14, color: AUBERGINE.sub, marginTop: 2 }}>
          {provider.model}
        </div>
      </div>
      <div
        style={{
          padding: "5px 12px",
          borderRadius: 999,
          background: isNew
            ? "linear-gradient(135deg, #B783F2, #6E8BFF)"
            : "rgba(183,131,242,0.22)",
          color: isNew ? "#130E1B" : "#EAD8FF",
          fontFamily: IOS18_MONO,
          fontSize: 12,
          fontWeight: 800,
          letterSpacing: 0.7,
          flexShrink: 0,
        }}
      >
        {provider.badge}
      </div>
    </div>
  );
};

export const ExtraProvidersBar: React.FC<{
  label?: string;
  iconSize?: number;
  style?: React.CSSProperties;
}> = ({ label = "18+ Cloud & Local", iconSize = 42, style }) => {
  const frame = useCurrentFrame();
  return (
    <div
      style={{
        padding: "14px 20px",
        borderRadius: 22,
        background: "rgba(24, 18, 34, 0.9)",
        border: `1.5px solid ${AUBERGINE.border}`,
        boxShadow: "0 18px 44px rgba(0,0,0,0.48)",
        display: "flex",
        alignItems: "center",
        justifyContent: "space-between",
        gap: 16,
        opacity: interpolate(frame, [88, 106], [0, 1], clamp),
        transform: `translateY(${interpolate(frame, [88, 106], [20, 0], clamp)}px)`,
        ...style,
      }}
    >
      <div style={{ display: "flex", gap: iconSize >= 44 ? 12 : 9 }}>
        {EXTRA_PROVIDER_ICONS.map((ex, i) => (
          <div
            key={i}
            style={{
              width: iconSize,
              height: iconSize,
              borderRadius: Math.round(iconSize * 0.29),
              background: ex.bg,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
            }}
          >
            <Img
              src={staticFile(ex.icon)}
              style={{
                width: Math.round(iconSize * 0.54),
                height: Math.round(iconSize * 0.54),
                filter: "brightness(0) invert(1)",
              }}
            />
          </div>
        ))}
      </div>
      <div
        style={{
          fontFamily: IOS18_MONO,
          fontSize: iconSize >= 44 ? 16 : 14,
          fontWeight: 800,
          color: "#EAD8FF",
          whiteSpace: "nowrap",
        }}
      >
        {label}
      </div>
    </div>
  );
};

export const BuiltInToolsSheet: React.FC<{
  density?: Density;
  style?: React.CSSProperties;
}> = ({ density = "standard", style }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const isLarge = density === "large";
  const isCompact = density === "compact";

  return (
    <div
      style={{
        borderRadius: 40,
        background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 55%, ${AUBERGINE.gradientEnd} 100%)`,
        border: `2px solid ${AUBERGINE.border}`,
        boxShadow: "0 36px 92px rgba(0,0,0,0.62)",
        padding: isLarge ? 44 : isCompact ? 28 : 36,
        boxSizing: "border-box",
        display: "flex",
        flexDirection: "column",
        justifyContent: "center",
        gap: isLarge ? 24 : isCompact ? 14 : 18,
        fontFamily: IOS18_FONT,
        ...style,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          marginBottom: isLarge ? 8 : 4,
        }}
      >
        <div
          style={{
            fontSize: isLarge ? 36 : isCompact ? 28 : 32,
            fontWeight: 800,
            color: AUBERGINE.ink,
          }}
        >
          AI &amp; Web Access
        </div>
        <div
          style={{
            padding: "6px 14px",
            borderRadius: 999,
            background: "rgba(183,131,242,0.22)",
            border: "1px solid rgba(216,180,254,0.36)",
            fontFamily: IOS18_MONO,
            fontSize: isLarge ? 15 : 13,
            fontWeight: 800,
            color: "#EAD8FF",
          }}
        >
          v1.8 UNIFIED
        </div>
      </div>

      {BUILT_IN_V18_TOOLS.map((item, idx) => {
        const enterP = spring({
          frame: frame - (6 + idx * 7),
          fps,
          config: { damping: 16, stiffness: 180, mass: 0.7 },
        });
        const toggleP = spring({
          frame: frame - item.flipAt,
          fps,
          config: { damping: 14, stiffness: 220, mass: 0.65 },
        });
        const isOn = frame >= item.flipAt;
        return (
          <div
            key={item.name}
            style={{
              padding: isLarge ? "28px 30px" : isCompact ? "18px 22px" : "22px 26px",
              borderRadius: 24,
              background: isOn
                ? "rgba(58, 45, 71, 0.96)"
                : "rgba(46, 36, 56, 0.78)",
              border: `1.5px solid ${isOn ? `${item.color}88` : AUBERGINE.border}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 18,
              opacity: interpolate(enterP, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - enterP) * 26}px)`,
            }}
          >
            <div style={{ flex: 1 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <span
                  style={{
                    fontSize: isLarge ? 27 : 23,
                    fontWeight: 800,
                    color: AUBERGINE.ink,
                  }}
                >
                  {item.name}
                </span>
                <span
                  style={{
                    padding: "3px 10px",
                    borderRadius: 999,
                    background: `${item.color}22`,
                    color: item.color,
                    fontFamily: IOS18_MONO,
                    fontSize: isLarge ? 13 : 11,
                    fontWeight: 800,
                  }}
                >
                  {item.tag}
                </span>
              </div>
              <div
                style={{
                  marginTop: 6,
                  fontSize: isLarge ? 20 : 16,
                  color: AUBERGINE.sub,
                }}
              >
                {item.desc}
              </div>
            </div>
            <IosToggle on={isOn} progress={toggleP} accent={item.color} />
          </div>
        );
      })}
    </div>
  );
};

export const McpApprovalRow: React.FC<{
  server: McpServerItem;
  index: number;
  density?: Density;
}> = ({ server, index, density = "standard" }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const p = spring({
    frame: frame - (124 + index * 8),
    fps,
    config: { damping: 14, stiffness: 190, mass: 0.7 },
  });
  const active = frame >= server.permAt;
  const isLarge = density === "large";

  return (
    <div
      style={{
        padding: isLarge ? "18px 22px" : "15px 18px",
        borderRadius: 22,
        background: "rgba(33, 25, 44, 0.95)",
        border: `1.5px solid ${active ? "rgba(183,131,242,0.72)" : AUBERGINE.border}`,
        boxShadow: "0 18px 44px rgba(0,0,0,0.58)",
        display: "flex",
        alignItems: "center",
        justifyContent: "space-between",
        gap: 14,
        opacity: interpolate(p, [0, 0.5], [0, 1], clamp),
        transform: `translateX(${(1 - p) * 64}px)`,
        fontFamily: IOS18_FONT,
      }}
    >
      <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
        <div
          style={{
            width: isLarge ? 46 : 42,
            height: isLarge ? 46 : 42,
            borderRadius: 13,
            background: "rgba(183, 131, 242, 0.16)",
            border: "1px solid rgba(216,180,254,0.28)",
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          <Img
            src={staticFile(server.icon)}
            style={{
              width: isLarge ? 26 : 22,
              height: isLarge ? 26 : 22,
              filter: "brightness(0) invert(1)",
            }}
          />
        </div>
        <span
          style={{
            fontSize: isLarge ? 22 : 19,
            fontWeight: 800,
            color: AUBERGINE.ink,
          }}
        >
          {server.name}
        </span>
      </div>

      <div
        style={{
          display: "flex",
          gap: 6,
          padding: 4,
          borderRadius: 999,
          background: "rgba(0,0,0,0.34)",
        }}
      >
        {(["Always", "Ask", "Off"] as const).map((mode) => {
          const selected = active ? mode === server.perm : mode === "Ask";
          return (
            <div
              key={mode}
              style={{
                padding: isLarge ? "6px 14px" : "5px 11px",
                borderRadius: 999,
                fontFamily: IOS18_MONO,
                fontSize: isLarge ? 14 : 12,
                fontWeight: 800,
                background: selected
                  ? mode === "Always"
                    ? "#B783F2"
                    : "#38BDF8"
                  : "transparent",
                color: selected ? "#130E1B" : AUBERGINE.sub,
              }}
            >
              {mode}
            </div>
          );
        })}
      </div>
    </div>
  );
};

/** Full-stage hero Analytics Telemetry Deck (no redundant phone needed). */
export const AnalyticsHeroDeck: React.FC<{
  density?: Density;
  style?: React.CSSProperties;
}> = ({ density = "standard", style }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const spend = countUp(frame, 14, 48, 16.56);
  const tokens = countUp(frame, 18, 48, 1.22);
  const requests = Math.round(countUp(frame, 22, 42, 47));
  const reliability = Math.round(countUp(frame, 26, 40, 100));
  const shareBarP = interpolate(frame, [64, 98], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  const isLarge = density === "large";
  const isCompact = density === "compact";

  return (
    <div
      style={{
        borderRadius: 40,
        background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 55%, ${AUBERGINE.gradientEnd} 100%)`,
        border: `2px solid ${AUBERGINE.border}`,
        boxShadow: "0 36px 96px rgba(0,0,0,0.65)",
        padding: isLarge ? 40 : isCompact ? 26 : 34,
        boxSizing: "border-box",
        display: "flex",
        flexDirection: "column",
        justifyContent: "space-between",
        gap: isLarge ? 26 : isCompact ? 16 : 20,
        fontFamily: IOS18_FONT,
        ...style,
      }}
    >
      {/* Top Range Bar */}
      <div
        style={{
          display: "flex",
          justifyContent: "space-between",
          padding: 6,
          borderRadius: 999,
          background: "rgba(0,0,0,0.34)",
          border: `1px solid ${AUBERGINE.border}`,
        }}
      >
        {["Today", "7D", "30D", "Month", "All"].map((tab) => {
          const active = tab === "30D";
          return (
            <div
              key={tab}
              style={{
                flex: 1,
                textAlign: "center",
                padding: isLarge ? "11px 0" : "8px 0",
                borderRadius: 999,
                fontSize: isLarge ? 19 : 15,
                fontWeight: 700,
                background: active ? AUBERGINE.elevated : "transparent",
                color: active ? AUBERGINE.ink : AUBERGINE.sub,
              }}
            >
              {tab}
            </div>
          );
        })}
      </div>

      {/* 2x2 Oversized KPI Grid */}
      <div
        style={{
          display: "grid",
          gridTemplateColumns: "1fr 1fr",
          gap: isLarge ? 18 : 14,
        }}
      >
        {[
          {
            label: "SPEND",
            value: `$${spend.toFixed(2)}`,
            sub: "55.2% of $30.00 mo budget",
            color: "#B783F2",
          },
          {
            label: "TOKENS",
            value: `${tokens.toFixed(2)}M`,
            sub: "1.06M in · 153.5K out",
            color: "#6E8BFF",
          },
          {
            label: "REQUESTS",
            value: String(requests),
            sub: "15 chats · 9 tools",
            color: "#38BDF8",
          },
          {
            label: "RELIABILITY",
            value: `${reliability}%`,
            sub: "760 ms TTFT · 89.4 tok/s",
            color: "#34D399",
          },
        ].map((kpi) => (
          <div
            key={kpi.label}
            style={{
              padding: isLarge ? "24px 26px" : isCompact ? "15px 18px" : "20px 22px",
              borderRadius: 24,
              background: "rgba(33, 26, 41, 0.88)",
              border: `1px solid ${AUBERGINE.border}`,
            }}
          >
            <div
              style={{
                fontFamily: IOS18_MONO,
                fontSize: isLarge ? 15 : 12,
                fontWeight: 800,
                letterSpacing: 1.2,
                color: kpi.color,
              }}
            >
              {kpi.label}
            </div>
            <div
              style={{
                marginTop: 6,
                fontSize: isLarge ? 56 : isCompact ? 36 : 44,
                fontWeight: 800,
                color: AUBERGINE.ink,
                letterSpacing: -1.8,
              }}
            >
              {kpi.value}
            </div>
            <div
              style={{
                marginTop: 4,
                fontSize: isLarge ? 18 : 14,
                color: AUBERGINE.sub,
              }}
            >
              {kpi.sub}
            </div>
          </div>
        ))}
      </div>

      {/* Animated Daily Spend Bar Chart */}
      <div
        style={{
          padding: isLarge ? "24px 28px" : isCompact ? "16px 20px" : "20px 24px",
          borderRadius: 26,
          background: "rgba(33, 26, 41, 0.88)",
          border: `1px solid ${AUBERGINE.border}`,
        }}
      >
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            marginBottom: 16,
          }}
        >
          <span
            style={{
              fontSize: isLarge ? 22 : 17,
              fontWeight: 700,
              color: AUBERGINE.ink,
            }}
          >
            Daily spend · Computed on-device
          </span>
          <span
            style={{
              fontFamily: IOS18_MONO,
              fontSize: isLarge ? 16 : 13,
              color: "#34D399",
              fontWeight: 700,
            }}
          >
            Prompt Cache Active
          </span>
        </div>
        <div
          style={{
            height: isLarge ? 220 : isCompact ? 128 : 168,
            display: "flex",
            alignItems: "flex-end",
            justifyContent: "space-between",
            gap: isLarge ? 18 : 12,
            paddingTop: 10,
          }}
        >
          {ANALYTICS_DAILY_BARS.map((val, i) => {
            const barP = spring({
              frame: frame - (32 + i * 3),
              fps,
              config: { damping: 14, stiffness: 170, mass: 0.7 },
            });
            return (
              <div
                key={i}
                style={{
                  flex: 1,
                  height: `${Math.max(8, val * 100 * barP)}%`,
                  borderRadius: "10px 10px 4px 4px",
                  background:
                    i === ANALYTICS_DAILY_BARS.length - 1
                      ? "linear-gradient(180deg, #D8B4FE, #B783F2)"
                      : "linear-gradient(180deg, #B783F2, #7C3AED)",
                  boxShadow:
                    i === ANALYTICS_DAILY_BARS.length - 1
                      ? "0 0 22px rgba(183,131,242,0.55)"
                      : undefined,
                }}
              />
            );
          })}
        </div>
      </div>

      {/* Model Share Bar + Legend */}
      <div
        style={{
          padding: isLarge ? "22px 26px" : isCompact ? "14px 18px" : "18px 22px",
          borderRadius: 24,
          background: "rgba(33, 26, 41, 0.88)",
          border: `1px solid ${AUBERGINE.border}`,
        }}
      >
        <div
          style={{
            height: isLarge ? 16 : 12,
            borderRadius: 999,
            overflow: "hidden",
            display: "flex",
            gap: 4,
            background: "rgba(255,255,255,0.06)",
            marginBottom: isLarge ? 18 : 12,
          }}
        >
          {ANALYTICS_MODEL_SHARES.map((m) => (
            <div
              key={m.name}
              style={{
                width: `${m.share * shareBarP}%`,
                height: "100%",
                background: m.color,
                borderRadius: 999,
              }}
            />
          ))}
        </div>

        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "space-between",
            gap: 10,
          }}
        >
          {ANALYTICS_MODEL_SHARES.map((m) => (
            <div
              key={m.name}
              style={{
                display: "flex",
                alignItems: "center",
                gap: 7,
                fontSize: isLarge ? 16 : 13,
                color: AUBERGINE.sub,
              }}
            >
              <span
                style={{
                  width: 10,
                  height: 10,
                  borderRadius: 999,
                  background: m.color,
                }}
              />
              <span style={{ color: AUBERGINE.ink, fontWeight: 700 }}>{m.name}</span>
              <span style={{ fontFamily: IOS18_MONO }}>{m.cost}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

export const LockGlyph: React.FC<{ size?: number; color?: string }> = ({
  size = 40,
  color = "currentColor",
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <rect x="5" y="10" width="14" height="10" rx="3" stroke={color} strokeWidth="2" />
    <path d="M8 10V7a4 4 0 018 0v3" stroke={color} strokeWidth="2" strokeLinecap="round" />
    <circle cx="12" cy="15" r="1.6" fill={color} />
  </svg>
);

export const SparkGlyph: React.FC<{ size?: number; color?: string }> = ({
  size = 34,
  color = "currentColor",
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="M12 2l2.4 7.6L22 12l-7.6 2.4L12 22l-2.4-7.6L2 12l7.6-2.4z" fill={color} />
  </svg>
);

export const ThemeSwatchPills: React.FC<{
  activeIndex: number;
  isLightCanvas: boolean;
  density?: Density;
}> = ({ activeIndex, isLightCanvas, density = "standard" }) => {
  const isLarge = density === "large";
  return (
    <div
      style={{
        display: "flex",
        flexWrap: "wrap",
        gap: isLarge ? 12 : 10,
        fontFamily: IOS18_FONT,
      }}
    >
      {MORPH_THEMES.map((t, idx) => {
        const selected = idx === activeIndex;
        return (
          <div
            key={t.id}
            style={{
              padding: isLarge ? "12px 20px" : "9px 15px",
              borderRadius: 999,
              background: selected
                ? isLightCanvas
                  ? "rgba(17,24,39,0.12)"
                  : "rgba(255,255,255,0.18)"
                : isLightCanvas
                  ? "rgba(17,24,39,0.05)"
                  : "rgba(255,255,255,0.06)",
              border: `1.5px solid ${
                selected
                  ? t.accent
                  : isLightCanvas
                    ? "rgba(17,24,39,0.14)"
                    : "rgba(255,255,255,0.14)"
              }`,
              display: "flex",
              alignItems: "center",
              gap: 9,
            }}
          >
            <span
              style={{
                width: isLarge ? 14 : 12,
                height: isLarge ? 14 : 12,
                borderRadius: 999,
                background: t.accent,
                boxShadow: selected ? `0 0 12px ${t.accent}` : undefined,
              }}
            />
            <span
              style={{
                fontSize: isLarge ? 18 : 15,
                fontWeight: 700,
                color: isLightCanvas ? "#111827" : "#F5EFFA",
              }}
            >
              {t.title}
            </span>
          </div>
        );
      })}
    </div>
  );
};

export const PrivacyPillarList: React.FC<{
  density?: Density;
}> = ({ density = "standard" }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const isLarge = density === "large";
  const isCompact = density === "compact";

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        gap: isLarge ? 20 : isCompact ? 12 : 16,
        fontFamily: IOS18_FONT,
      }}
    >
      {PRIVACY_PILLARS.map((row, idx) => {
        const rp = spring({
          frame: frame - (144 + idx * 10),
          fps,
          config: { damping: 15, stiffness: 175, mass: 0.75 },
        });
        return (
          <div
            key={row.title}
            style={{
              padding: isLarge ? "28px 30px" : isCompact ? "16px 22px" : "22px 26px",
              borderRadius: 24,
              background: "rgba(46, 36, 56, 0.76)",
              border: `1.5px solid ${AUBERGINE.border}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 18,
              opacity: interpolate(rp, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - rp) * 24}px)`,
            }}
          >
            <div>
              <div
                style={{
                  fontSize: isLarge ? 25 : isCompact ? 19 : 22,
                  fontWeight: 800,
                  color: AUBERGINE.ink,
                }}
              >
                {row.title}
              </div>
              <div
                style={{
                  fontSize: isLarge ? 19 : isCompact ? 15 : 16,
                  color: AUBERGINE.sub,
                  marginTop: 4,
                  lineHeight: 1.35,
                }}
              >
                {row.desc}
              </div>
            </div>
            <span
              style={{
                padding: isLarge ? "7px 14px" : "5px 12px",
                borderRadius: 999,
                background: "rgba(52,211,153,0.18)",
                border: "1px solid rgba(52,211,153,0.48)",
                color: "#6EE7B7",
                fontFamily: IOS18_MONO,
                fontSize: isLarge ? 14 : 12,
                fontWeight: 800,
                flexShrink: 0,
              }}
            >
              {row.badge}
            </span>
          </div>
        );
      })}
    </div>
  );
};
