import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  random,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import {
  clamp,
  easeOut,
  SharedSfx,
  type SharedSfxName,
} from "@promo-kit/core";
import {
  V2,
  V2_BLACK_FRAME,
  V2_BURGUNDY_FRAME,
  V2_FONT,
  V2_GRADIENT_TEXT,
  V2_MONO,
  V2_TIMING,
  V2_TOTAL_FRAMES,
} from "./theme";

/* -------------------------------------------------------------------------- */
/*  Atmosphere & scene wrappers                                               */
/* -------------------------------------------------------------------------- */

/** Quiet aubergine canvas with two slow-drifting color glows (no grid, no noise). */
export const Atmosphere: React.FC = () => {
  const frame = useCurrentFrame();
  const driftA = Math.sin((frame / 240) * Math.PI * 2) * 46;
  const driftB = Math.cos((frame / 280) * Math.PI * 2) * 54;
  const breathe = 1 + Math.sin((frame / 180) * Math.PI) * 0.04;

  return (
    <AbsoluteFill style={{ background: V2.bg, overflow: "hidden" }}>
      <AbsoluteFill
        style={{
          background:
            "linear-gradient(150deg, #191024 0%, #0F0A17 46%, #09060F 100%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          width: 1300,
          height: 1300,
          right: -420 + driftA,
          top: -480 + driftB * 0.5,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${V2.violet}38 0%, ${V2.blue}14 38%, transparent 68%)`,
          transform: `scale(${breathe})`,
          filter: "blur(12px)",
        }}
      />
      <div
        style={{
          position: "absolute",
          width: 1100,
          height: 1100,
          left: -420 - driftB,
          bottom: -480 + driftA * 0.4,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${V2.blue}22 0%, transparent 64%)`,
          opacity: 0.8,
        }}
      />
      <AbsoluteFill
        style={{
          background:
            "radial-gradient(ellipse at 50% 48%, transparent 42%, rgba(0,0,0,0.34) 100%)",
        }}
      />
    </AbsoluteFill>
  );
};

/**
 * Film-dissolve scene shell. Every dark scene carries its own opaque
 * {@link Atmosphere} plate, so an incoming scene fading 0 → 1 composites as a
 * true dissolve over the still-opaque outgoing scene below it. Both scenes
 * glide in the same horizontal direction while the incoming scene settles
 * from 0.965 → 1.0 and the outgoing scene pushes toward 1.04, reading as one
 * continuous camera move across a cut rather than a slide transition.
 */
export const Scene: React.FC<{
  duration: number;
  fadeIn?: number;
  fadeOut?: number;
  push?: number;
  driftX?: number;
  backdrop?: boolean;
  children: React.ReactNode;
}> = ({
  duration,
  fadeIn = 10,
  fadeOut = 10,
  push = 0.018,
  driftX = 0,
  backdrop = true,
  children,
}) => {
  const frame = useCurrentFrame();
  const enterP =
    fadeIn > 0
      ? interpolate(frame, [0, fadeIn], [0, 1], { ...clamp, easing: easeOut })
      : 1;
  const exitP =
    fadeOut > 0
      ? interpolate(frame, [duration - fadeOut, duration], [0, 1], {
          ...clamp,
          easing: easeOut,
        })
      : 0;
  const progress = frame / Math.max(1, duration);
  const dir = driftX === 0 ? 0 : Math.sign(driftX);
  const scale = 1 - 0.035 * (1 - enterP) + progress * push + exitP * 0.04;
  const x =
    driftX * (progress - 0.5) + dir * ((1 - enterP) * 64 + exitP * 42);

  return (
    <AbsoluteFill
      style={{
        opacity: enterP,
        transform: `translate3d(${x.toFixed(2)}px, 0, 0) scale(${scale.toFixed(4)})`,
        transformOrigin: "50% 50%",
        overflow: "hidden",
      }}
    >
      {backdrop ? <Atmosphere /> : null}
      {children}
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*  Film finish — cut light leaks, lens vignette, animated grain              */
/* -------------------------------------------------------------------------- */

const CUT_STARTS: readonly number[] = Object.values(V2_TIMING)
  .slice(1)
  .map((scene) => scene.start);

const FILM_GRAIN_URL = `url("data:image/svg+xml,${encodeURIComponent(
  `<svg xmlns='http://www.w3.org/2000/svg' width='240' height='240'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='0.86' numOctaves='2' stitchTiles='stitch'/><feColorMatrix type='saturate' values='0'/></filter><rect width='100%' height='100%' filter='url(#n)'/></svg>`,
)}")`;

/**
 * Topmost cinematic finish: an anamorphic violet/blue light streak crossing
 * the frame on each overlapping cut, a soft lens vignette, and animated
 * monochrome grain. Entirely deterministic from the frame number.
 */
export const FilmFinish: React.FC = () => {
  const frame = useCurrentFrame();
  const grainX = Math.floor(random(`grain-x-${frame}`) * 240);
  const grainY = Math.floor(random(`grain-y-${frame}`) * 240);
  const closingFade = interpolate(
    frame,
    [V2_TOTAL_FRAMES - 12, V2_TOTAL_FRAMES - 1],
    [0, 1],
    clamp,
  );

  return (
    <AbsoluteFill style={{ pointerEvents: "none", overflow: "hidden" }}>
      {CUT_STARTS.map((cut, index) => {
        const local = frame - cut;
        if (local < 0 || local > 18) {
          return null;
        }
        const p = local / 18;
        const envelope = Math.sin(Math.PI * p);
        const dir = index % 2 === 0 ? 1 : -1;
        const left = dir > 0 ? -900 + p * 2820 : 1920 - p * 2820;

        return (
          <React.Fragment key={cut}>
            <div
              style={{
                position: "absolute",
                top: -160,
                bottom: -160,
                left,
                width: 900,
                transform: "skewX(-16deg)",
                opacity: envelope * 0.85,
                background:
                  "linear-gradient(90deg, rgba(183,131,242,0) 0%, rgba(183,131,242,0.10) 28%, rgba(247,236,255,0.22) 50%, rgba(110,139,255,0.10) 72%, rgba(110,139,255,0) 100%)",
                filter: "blur(10px)",
              }}
            />
            <div
              style={{
                position: "absolute",
                top: -160,
                bottom: -160,
                left: left + 320,
                width: 260,
                transform: "skewX(-16deg)",
                opacity: envelope * 0.7,
                background:
                  "linear-gradient(90deg, rgba(255,255,255,0) 0%, rgba(255,255,255,0.38) 50%, rgba(255,255,255,0) 100%)",
                filter: "blur(14px)",
              }}
            />
          </React.Fragment>
        );
      })}

      <AbsoluteFill
        style={{
          background:
            "radial-gradient(ellipse at 50% 48%, transparent 52%, rgba(4,2,8,0.28) 100%)",
        }}
      />
      <AbsoluteFill
        style={{
          backgroundImage: FILM_GRAIN_URL,
          backgroundSize: "240px 240px",
          backgroundPosition: `${grainX}px ${grainY}px`,
          opacity: 0.07,
          mixBlendMode: "overlay",
        }}
      />
      {closingFade > 0 ? (
        <AbsoluteFill
          style={{ background: "#07040C", opacity: closingFade }}
        />
      ) : null}
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*  Typography                                                               */
/* -------------------------------------------------------------------------- */

export const Kicker: React.FC<{
  children: React.ReactNode;
  color?: string;
  start?: number;
  align?: "left" | "center";
  style?: React.CSSProperties;
}> = ({ children, color = V2.violet, start = 0, align = "left", style }) => {
  const frame = useCurrentFrame();
  const p = interpolate(frame - start, [0, 14], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        justifyContent: align === "center" ? "center" : "flex-start",
        gap: 12,
        fontFamily: V2_MONO,
        fontSize: 17,
        fontWeight: 700,
        letterSpacing: 3.4,
        textTransform: "uppercase",
        color,
        opacity: p,
        transform: `translateY(${(1 - p) * 10}px)`,
        ...style,
      }}
    >
      <span
        style={{
          width: interpolate(p, [0, 1], [0, 28]),
          height: 2,
          borderRadius: 999,
          background: color,
        }}
      />
      {children}
    </div>
  );
};

/** Line-by-line masked headline reveal. */
export const Headline: React.FC<{
  lines: readonly string[];
  size: number;
  lineHeight?: number;
  letterSpacing?: number;
  align?: "left" | "center";
  start?: number;
  stagger?: number;
  highlightLine?: number;
  color?: string;
  gradient?: string;
  style?: React.CSSProperties;
}> = ({
  lines,
  size,
  lineHeight = 1.04,
  letterSpacing = size >= 80 ? -3.2 : -1.8,
  align = "left",
  start = 0,
  stagger = 7,
  highlightLine,
  color = V2.ink,
  gradient = V2_GRADIENT_TEXT,
  style,
}) => {
  const frame = useCurrentFrame();
  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: align === "center" ? "center" : "flex-start",
        textAlign: align,
        fontFamily: V2_FONT,
        ...style,
      }}
    >
      {lines.map((line, idx) => {
        const p = interpolate(frame - (start + idx * stagger), [0, 18], [0, 1], {
          ...clamp,
          easing: easeOut,
        });
        const isGradient = highlightLine === idx;
        return (
          <span
            key={`${idx}-${line}`}
            style={{
              display: "block",
              overflow: "hidden",
              paddingBottom: "0.14em",
              marginBottom: "-0.14em",
              paddingRight: "0.08em",
              marginRight: "-0.08em",
            }}
          >
            <span
              style={{
                display: "block",
                fontSize: size,
                lineHeight,
                fontWeight: 800,
                letterSpacing,
                color: isGradient ? "transparent" : color,
                transform: `translateY(${(1 - p) * 112}%)`,
                opacity: interpolate(p, [0, 0.15], [0, 1], clamp),
                ...(isGradient
                  ? {
                      backgroundImage: gradient,
                      WebkitBackgroundClip: "text",
                      backgroundClip: "text",
                      WebkitTextFillColor: "transparent",
                    }
                  : {}),
              }}
            >
              {line}
            </span>
          </span>
        );
      })}
    </div>
  );
};

export const BodyText: React.FC<{
  children: React.ReactNode;
  size?: number;
  color?: string;
  start?: number;
  width?: number | string;
  lineHeight?: number;
  align?: "left" | "center";
  weight?: number;
  style?: React.CSSProperties;
}> = ({
  children,
  size = 27,
  color = V2.sub,
  start = 24,
  width,
  lineHeight = 1.52,
  align = "left",
  weight = 500,
  style,
}) => {
  const frame = useCurrentFrame();
  const p = interpolate(frame - start, [0, 18], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  return (
    <p
      style={{
        margin: 0,
        maxWidth: width,
        fontFamily: V2_FONT,
        fontSize: size,
        lineHeight,
        fontWeight: weight,
        color,
        textAlign: align,
        opacity: p,
        transform: `translateY(${(1 - p) * 16}px)`,
        ...style,
      }}
    >
      {children}
    </p>
  );
};

/* -------------------------------------------------------------------------- */
/*  Product surfaces                                                         */
/* -------------------------------------------------------------------------- */

const FRAME_ASSETS = {
  burgundy: V2_BURGUNDY_FRAME,
  black: V2_BLACK_FRAME,
} as const;

/** Real iPhone 18 Pro frame (1350x2760 source, screen hole 1206x2622 at 72,69). */
export const Phone: React.FC<{
  image: string;
  width: number;
  finish?: keyof typeof FRAME_ASSETS;
  glowColor?: string;
  rotate?: number;
  style?: React.CSSProperties;
}> = ({
  image,
  width,
  finish = "burgundy",
  glowColor = "rgba(183, 131, 242, 0.30)",
  rotate = 0,
  style,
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
        <Img
          src={staticFile(image)}
          style={{
            width: "100%",
            height: "100%",
            display: "block",
            objectFit: "cover",
          }}
        />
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
          filter: `drop-shadow(0 34px 54px rgba(0, 0, 0, 0.62)) drop-shadow(0 0 54px ${glowColor})`,
        }}
      />
    </div>
  );
};

/** Editorial macro crop from a 1206x2622 iOS 1.8 capture. */
export const RawCropCard: React.FC<{
  image: string;
  cropX: number;
  cropY: number;
  cropW: number;
  cropH: number;
  displayWidth: number;
  label: string;
  accentColor?: string;
  style?: React.CSSProperties;
}> = ({
  image,
  cropX,
  cropY,
  cropW,
  cropH,
  displayWidth,
  label,
  accentColor = V2.violet,
  style,
}) => {
  const scale = displayWidth / cropW;
  const displayHeight = Math.round(cropH * scale);
  return (
    <div style={{ width: displayWidth, ...style }}>
      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: 10,
          marginBottom: 12,
          fontFamily: V2_MONO,
          fontSize: 14,
          fontWeight: 700,
          letterSpacing: 2.2,
          textTransform: "uppercase",
          color: V2.sub,
        }}
      >
        <span
          style={{
            width: 22,
            height: 2,
            borderRadius: 999,
            background: accentColor,
          }}
        />
        {label}
      </div>
      <div
        style={{
          position: "relative",
          width: displayWidth,
          height: displayHeight,
          borderRadius: 26,
          overflow: "hidden",
          background: "#1E1629",
          border: "1px solid rgba(255,255,255,0.12)",
          boxShadow:
            "0 30px 64px rgba(0, 0, 0, 0.52), 0 0 0 1px rgba(0,0,0,0.24)",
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
      </div>
    </div>
  );
};

/** Authentic iOS 26 accent switch. */
export const IosSwitch: React.FC<{
  progress: number;
  accent: string;
}> = ({ progress, accent }) => {
  const p = Math.max(0, Math.min(1, progress));
  return (
    <div
      style={{
        width: 64,
        height: 38,
        borderRadius: 999,
        background:
          p > 0.5
            ? `linear-gradient(135deg, ${accent}, ${accent}CC)`
            : "rgba(255,255,255,0.14)",
        position: "relative",
        flexShrink: 0,
        boxShadow: p > 0.5 ? `0 0 22px ${accent}55` : undefined,
      }}
    >
      <div
        style={{
          position: "absolute",
          top: 4,
          left: 4 + p * 26,
          width: 30,
          height: 30,
          borderRadius: 999,
          background: "#FFFFFF",
          boxShadow: "0 2px 8px rgba(0,0,0,0.35)",
        }}
      />
    </div>
  );
};

/* -------------------------------------------------------------------------- */
/*  Minimal inline glyphs (no system-glyph fallbacks)                        */
/* -------------------------------------------------------------------------- */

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

export const CheckGlyph: React.FC<{ size?: number; color?: string }> = ({
  size = 16,
  color = "currentColor",
}) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="none" aria-hidden="true">
    <path
      d="M3 8.4L6.4 11.8L13 4.6"
      stroke={color}
      strokeWidth="2.2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

/* -------------------------------------------------------------------------- */
/*  Privacy direct-connection diagram (light ivory canvas)                   */
/* -------------------------------------------------------------------------- */

export const DirectLinkDiagram: React.FC<{ start?: number }> = ({ start = 0 }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const leftP = spring({
    frame: frame - (start + 4),
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.85 },
  });
  const rightP = spring({
    frame: frame - (start + 12),
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.85 },
  });
  const drawP = interpolate(frame, [start + 20, start + 54], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const labelP = interpolate(frame - (start + 30), [0, 16], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  // Gentle cubic arc between the two nodes
  const P0 = { x: 288, y: 258 };
  const P1 = { x: 346, y: 190 };
  const P2 = { x: 414, y: 190 };
  const P3 = { x: 472, y: 258 };
  const bezier = (t: number) => {
    const u = 1 - t;
    return {
      x: u * u * u * P0.x + 3 * u * u * t * P1.x + 3 * u * t * t * P2.x + t * t * t * P3.x,
      y: u * u * u * P0.y + 3 * u * u * t * P1.y + 3 * u * t * t * P2.y + t * t * t * P3.y,
    };
  };

  const pulseActive = frame >= start + 52;
  const pulseT = pulseActive ? ((frame - (start + 52)) % 38) / 38 : 0;
  const pulsePos = bezier(pulseT);
  const pulseOpacity = pulseActive
    ? Math.min(1, Math.min(pulseT / 0.12, (1 - pulseT) / 0.12))
    : 0;

  const node = (
    p: number,
    x: number,
    glyph: React.ReactNode,
    title: string,
    sub: string,
  ) => (
    <div
      style={{
        position: "absolute",
        left: x,
        top: 258,
        transform: `translate(-50%, -50%) scale(${0.86 + 0.14 * p})`,
        opacity: interpolate(p, [0, 0.4], [0, 1], clamp),
      }}
    >
      <div
        style={{
          width: 176,
          height: 176,
          margin: "0 auto",
          borderRadius: "50%",
          background: V2.ivoryCard,
          border: "1.5px solid rgba(27,21,32,0.10)",
          boxShadow:
            "0 24px 54px rgba(52, 38, 62, 0.14), inset 0 1px 0 rgba(255,255,255,0.9)",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        {glyph}
      </div>
      <div
        style={{
          position: "absolute",
          left: "50%",
          top: 198,
          transform: "translateX(-50%)",
          width: 260,
          textAlign: "center",
          fontFamily: V2_FONT,
        }}
      >
        <div style={{ fontSize: 25, fontWeight: 800, color: V2.ivoryInk }}>{title}</div>
        <div
          style={{
            marginTop: 6,
            fontFamily: V2_MONO,
            fontSize: 13,
            fontWeight: 700,
            letterSpacing: 1.6,
            textTransform: "uppercase",
            color: V2.ivorySub,
          }}
        >
          {sub}
        </div>
      </div>
    </div>
  );

  return (
    <div style={{ position: "relative", width: 760, height: 560 }}>
      <svg
        width={760}
        height={560}
        viewBox="0 0 760 560"
        style={{ position: "absolute", inset: 0, overflow: "visible" }}
      >
        <defs>
          <linearGradient id="v2-direct-link" x1="0" y1="0" x2="1" y2="0">
            <stop offset="0%" stopColor={V2.ivoryAccent} />
            <stop offset="55%" stopColor="#5C7CFA" />
            <stop offset="100%" stopColor="#7C3AED" />
          </linearGradient>
        </defs>
        <path
          d={`M ${P0.x} ${P0.y} C ${P1.x} ${P1.y}, ${P2.x} ${P2.y}, ${P3.x} ${P3.y}`}
          fill="none"
          stroke="rgba(27,21,32,0.10)"
          strokeWidth="3"
          strokeLinecap="round"
        />
        <path
          d={`M ${P0.x} ${P0.y} C ${P1.x} ${P1.y}, ${P2.x} ${P2.y}, ${P3.x} ${P3.y}`}
          fill="none"
          stroke="url(#v2-direct-link)"
          strokeWidth="3.5"
          strokeLinecap="round"
          pathLength={1}
          strokeDasharray={1}
          strokeDashoffset={1 - drawP}
        />
        {pulseActive ? (
          <circle
            cx={pulsePos.x}
            cy={pulsePos.y}
            r={7}
            fill={V2.ivoryAccent}
            opacity={pulseOpacity}
          />
        ) : null}
        {pulseActive ? (
          <circle
            cx={pulsePos.x}
            cy={pulsePos.y}
            r={17}
            fill={V2.ivoryAccent}
            opacity={0.16 * pulseOpacity}
          />
        ) : null}
      </svg>

      {node(
        leftP,
        190,
        <LockGlyph size={64} color={V2.ivoryAccent} />,
        "iPhone",
        "Apple Keychain",
      )}
      {node(
        rightP,
        570,
        <SparkGlyph size={58} color="#7C3AED" />,
        "Your provider",
        "Cloud or local",
      )}

      <div
        style={{
          position: "absolute",
          left: "50%",
          top: 84,
          transform: `translate(-50%, ${(1 - labelP) * 10}px)`,
          opacity: labelP,
          fontFamily: V2_MONO,
          fontSize: 14,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          color: V2.ivorySub,
          whiteSpace: "nowrap",
        }}
      >
        Direct TLS · no proxy
      </div>
    </div>
  );
};

/* -------------------------------------------------------------------------- */
/*  Audio                                                                     */
/* -------------------------------------------------------------------------- */

export const SfxCue: React.FC<{
  name: SharedSfxName;
  at: number;
  volume?: number;
}> = ({ name, at, volume = 0.22 }) => (
  <SharedSfx name={name} from={at} volume={volume} />
);
