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
import { clamp, easeOut, SharedSfx, type SharedSfxName } from "@promo-kit/core";
import { usePromoLayout } from "./layout";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "./theme";

const FRAME_ASSETS = {
  burgundy: "shared/frames/iphone-18-pro-burgundy-portrait.png",
  black: "shared/frames/iphone-18-pro-black-portrait.png",
} as const;

export type PhoneFinish = keyof typeof FRAME_ASSETS;

/**
 * Authentic iPhone 18 Pro portrait frame (1350x2760 source, screen hole 1206x2622 at 72,69).
 * Scales proportionally to any width with zero corner leakage.
 */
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

/**
 * Cropped high-res zoom card extracted directly from a 1206x2622 iOS 1.8 screenshot.
 */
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
 * Responsive kinetic editorial copy block (eyebrow pill + staggered word headline + subtitle + chips).
 * Automatically aligns left on landscape and centered on portrait/square.
 */
export const KineticCopyBlock: React.FC<{
  eyebrow: string;
  headlineLines: readonly string[];
  highlightLine?: number;
  subtitle?: string;
  chips?: readonly string[];
  accent?: string;
  secondaryAccent?: string;
  ink?: string;
  subInk?: string;
  delay?: number;
}> = ({
  eyebrow,
  headlineLines,
  highlightLine = headlineLines.length - 1,
  subtitle,
  chips,
  accent = AUBERGINE.accent,
  secondaryAccent = AUBERGINE.secondaryAccent,
  ink = AUBERGINE.ink,
  subInk = AUBERGINE.sub,
  delay = 4,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const eyebrowP = spring({
    frame: frame - delay,
    fps,
    config: { damping: 16, stiffness: 180, mass: 0.7 },
  });

  const subP = interpolate(frame - (delay + 12), [0, 14], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  const alignItems = L.copyAlign === "left" ? "flex-start" : "center";

  return (
    <div
      style={{
        position: "absolute",
        left: L.copy.x,
        top: L.copy.y,
        width: L.copy.w,
        height: L.copy.h,
        display: "flex",
        flexDirection: "column",
        justifyContent: L.mode === "landscape" ? "center" : "flex-start",
        alignItems,
        textAlign: L.copyAlign,
        fontFamily: IOS18_FONT,
        zIndex: 5,
      }}
    >
      {/* Eyebrow pill */}
      <div
        style={{
          display: "inline-flex",
          alignItems: "center",
          gap: 10,
          padding: L.mode === "square" ? "7px 18px" : "9px 22px",
          borderRadius: 999,
          background: `${accent}22`,
          border: `1.5px solid ${accent}66`,
          color: accent,
          fontFamily: IOS18_MONO,
          fontSize: L.eyebrowSize,
          fontWeight: 700,
          letterSpacing: 1.8,
          textTransform: "uppercase",
          opacity: interpolate(eyebrowP, [0, 0.5], [0, 1], clamp),
          transform: `translateY(${(1 - eyebrowP) * 16}px) scale(${0.92 + 0.08 * eyebrowP})`,
          marginBottom: L.mode === "square" ? 12 : 18,
        }}
      >
        <span
          style={{
            width: 8,
            height: 8,
            borderRadius: 999,
            background: accent,
            boxShadow: `0 0 12px ${accent}`,
          }}
        />
        <span>{eyebrow}</span>
      </div>

      {/* Headline lines with staggered blur-slide reveal */}
      <h1
        style={{
          margin: 0,
          fontSize: L.headlineSize,
          lineHeight: 1.03,
          fontWeight: 800,
          letterSpacing: L.headlineSize >= 70 ? -2.8 : -2.1,
          color: ink,
        }}
      >
        {headlineLines.map((line, idx) => {
          const lineP = interpolate(frame - (delay + 4 + idx * 5), [0, 15], [0, 1], {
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
                transform: `translateY(${(1 - lineP) * 34}px)`,
                filter: `blur(${(1 - lineP) * 8}px)`,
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

      {subtitle ? (
        <p
          style={{
            margin: L.mode === "square" ? "12px 0 0 0" : "18px 0 0 0",
            fontSize: L.subSize,
            lineHeight: 1.36,
            fontWeight: 500,
            color: subInk,
            maxWidth: L.mode === "landscape" ? 680 : 860,
            opacity: subP,
            transform: `translateY(${(1 - subP) * 16}px)`,
          }}
        >
          {subtitle}
        </p>
      ) : null}

      {chips && chips.length > 0 && L.mode !== "square" ? (
        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: L.copyAlign === "left" ? "flex-start" : "center",
            gap: 12,
            marginTop: 22,
          }}
        >
          {chips.map((chip, i) => {
            const cp = spring({
              frame: frame - (delay + 18 + i * 4),
              fps,
              config: { damping: 15, stiffness: 180, mass: 0.7 },
            });
            return (
              <div
                key={chip}
                style={{
                  padding: "8px 18px",
                  borderRadius: 999,
                  background: "rgba(255, 255, 255, 0.07)",
                  border: "1px solid rgba(255, 255, 255, 0.16)",
                  color: ink,
                  fontFamily: IOS18_MONO,
                  fontSize: 16,
                  fontWeight: 600,
                  opacity: interpolate(cp, [0, 0.5], [0, 1], clamp),
                  transform: `translateY(${(1 - cp) * 14}px) scale(${0.9 + 0.1 * cp})`,
                }}
              >
                {chip}
              </div>
            );
          })}
        </div>
      ) : null}
    </div>
  );
};

/**
 * Dynamic beat-to-beat transition wrapper (whip-slide, zoom-punch, lift-fade).
 */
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

  const opacity = Math.min(inP, 1 - outP);

  return (
    <AbsoluteFill
      style={{
        opacity,
        transform: `translate(${tx}px, ${ty}px) scale(${scale})`,
        filter: blur > 0.2 ? `blur(${blur.toFixed(1)}px)` : undefined,
      }}
    >
      {children}
    </AbsoluteFill>
  );
};

/** Authentic iOS 26 purple/accent animated switch toggle */
export const IosToggle: React.FC<{
  on: boolean;
  progress?: number;
  accent?: string;
}> = ({ on, progress, accent = AUBERGINE.accent }) => {
  const p = progress ?? (on ? 1 : 0);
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

/** Compact helper for beat-synced SFX from @promo-kit/media */
export const SfxCue: React.FC<{
  name: SharedSfxName;
  at: number;
  volume?: number;
}> = ({ name, at, volume = 0.34 }) => (
  <SharedSfx name={name} from={at} volume={volume} />
);
