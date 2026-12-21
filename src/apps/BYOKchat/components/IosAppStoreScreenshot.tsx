import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import { useAppFonts } from "../../../shared/fonts";
import { ThumbnailBackground } from "../../../shared/ThumbnailBackground";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "../theme";

/**
 * Shared geometry for the iPhone 18 Pro — Burgundy portrait frame PNG
 * (1350×2760 asset, transparent screen hole 1206×2622 at offset 72,69).
 * Scaled by ~0.809 so the phone sits higher and larger on the 1320×2868 canvas
 * while keeping the full device visible with a clean ~96px bottom margin.
 */
const PHONE_GEOMETRY = {
  screenX: 172,
  screenY: 614,
  screenWidth: 976,
  screenHeight: 2121,
  /**
   * Scaled from R=165px in 1206×2622 source space (165 × 976/1206 ≈ 133px).
   * Keeps the rounded screenshot corners strictly underneath the opaque
   * bezel on all four corners so square corners never poke outside the frame.
   */
  screenRadius: 133,
  frameX: 114,
  frameY: 558,
  frameWidth: 1092,
  frameHeight: 2232,
  /** Visible top bezel edge on canvas (frameY + 22px transparent padding × 0.809). */
  visibleTopY: 576,
} as const;

const FRAME_IMAGE =
  "apps/BYOKchat/shared/frames/iphone-18-pro-burgundy-portrait.png";

const AUBERGINE_BASE =
  "linear-gradient(165deg, #2E223C 0%, #211A29 48%, #130E1B 100%)";

const DEFAULT_GLOW_A = "#B783F2";
const DEFAULT_GLOW_B = "#6E8BFF";

const INK = "#F8F2FD";
const INK_SECONDARY = "#CBBBDD";

const GRAIN_SVG = `<svg xmlns="http://www.w3.org/2000/svg" width="240" height="240"><filter id="n"><feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" stitchTiles="stitch"/><feColorMatrix type="saturate" values="0"/></filter><rect width="100%" height="100%" filter="url(#n)" opacity="0.6"/></svg>`;
const GRAIN_BACKGROUND = `url("data:image/svg+xml,${encodeURIComponent(GRAIN_SVG)}")`;

export type IosAppStoreScreenshotProps = {
  /** Consistent 2-line headline. */
  headlineLines: [string, string];
  /** Line index rendered with the accent gradient (defaults to line 1). */
  highlightLine?: number;
  /** Consistent 2-line subhead. */
  subheadLines: [string, string];
  /** Path relative to public/ for the 1206×2622 raw iPhone capture. */
  mainImage: string;
  /** Optional typography overrides for wider headlines. */
  headlineSize?: number;
  headlineLineHeight?: number;
  subheadSize?: number;
  /** Optional glow overrides; defaults to the consistent Hero Aubergine palette. */
  glowA?: string;
  glowB?: string;
};

/* -------------------------------------------------------------------------- */
/*                              Shared primitives                             */
/* -------------------------------------------------------------------------- */

export const TopCopy: React.FC<{
  headlineLines: [string, string];
  highlightLine?: number;
  subheadLines: [string, string];
  accentColor: string;
  secondaryAccent: string;
  headlineSize?: number;
  headlineLineHeight?: number;
  subheadSize?: number;
}> = ({
  headlineLines,
  highlightLine = 1,
  subheadLines,
  accentColor,
  secondaryAccent,
  headlineSize = 112,
  headlineLineHeight = 1.04,
  subheadSize = 37,
}) => {
  const { fontFamily } = BYOKCHAT_THEME;

  return (
    <div
      style={{
        position: "absolute",
        top: 0,
        left: 0,
        right: 0,
        height: PHONE_GEOMETRY.visibleTopY,
        zIndex: 6,
        padding: "44px 64px 28px",
        boxSizing: "border-box",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "center",
        textAlign: "center",
        fontFamily,
      }}
    >
      <h1
        style={{
          margin: 0,
          fontFamily,
          fontSize: headlineSize,
          lineHeight: headlineLineHeight,
          fontWeight: 800,
          letterSpacing: headlineSize <= 104 ? -3.4 : -3.8,
          color: INK,
          textShadow: "0 12px 44px rgba(8, 4, 16, 0.5)",
        }}
      >
        {headlineLines.map((line, index) =>
          index === highlightLine ? (
            <span
              key={`${index}-${line}`}
              style={{
                display: "block",
                paddingBottom: "0.16em",
                marginBottom: "-0.10em",
                backgroundImage: `linear-gradient(100deg, #F8F1FF 0%, #D9BBFF 32%, ${accentColor} 62%, ${secondaryAccent} 100%)`,
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                WebkitTextFillColor: "transparent",
                color: "transparent",
                filter: "drop-shadow(0 6px 32px rgba(183, 131, 242, 0.32))",
              }}
            >
              {line}
            </span>
          ) : (
            <span key={`${index}-${line}`} style={{ display: "block" }}>
              {line}
            </span>
          )
        )}
      </h1>

      <p
        style={{
          margin: "26px 0 0 0",
          fontFamily,
          fontSize: subheadSize,
          lineHeight: 1.36,
          fontWeight: 500,
          letterSpacing: -0.2,
          color: INK_SECONDARY,
          maxWidth: 1140,
        }}
      >
        {subheadLines.map((line, index) => (
          <span key={`${index}-${line}`} style={{ display: "block" }}>
            {line}
          </span>
        ))}
      </p>
    </div>
  );
};

export const PhoneMockup: React.FC<{
  image: string;
  accentColor: string;
  secondaryAccent: string;
}> = ({ image, accentColor, secondaryAccent }) => {
  const {
    screenX,
    screenY,
    screenWidth,
    screenHeight,
    screenRadius,
    frameX,
    frameY,
    frameWidth,
    frameHeight,
  } = PHONE_GEOMETRY;

  return (
    <>
      {/* Accent halo behind the device */}
      <div
        style={{
          position: "absolute",
          left: 60,
          top: 840,
          width: 1200,
          height: 1840,
          zIndex: 1,
          background: `radial-gradient(ellipse at 50% 46%, ${accentColor}55 0%, ${accentColor}20 42%, transparent 72%)`,
          filter: "blur(36px)",
        }}
      />

      {/* Rounded screen viewport clipped cleanly inside the iPhone bezel */}
      <div
        style={{
          position: "absolute",
          left: screenX,
          top: screenY,
          width: screenWidth,
          height: screenHeight,
          borderRadius: screenRadius,
          overflow: "hidden",
          background: "#130E1B",
          zIndex: 2,
        }}
      >
        <Img
          src={staticFile(image)}
          style={{
            width: "100%",
            height: "100%",
            borderRadius: screenRadius,
            display: "block",
          }}
        />
      </div>

      <Img
        src={staticFile(FRAME_IMAGE)}
        style={{
          position: "absolute",
          left: frameX,
          top: frameY,
          width: frameWidth,
          height: frameHeight,
          zIndex: 3,
          display: "block",
          filter: `drop-shadow(0 34px 44px rgba(0, 0, 0, 0.55)) drop-shadow(0 0 64px ${secondaryAccent}33)`,
        }}
      />
    </>
  );
};

/* -------------------------------------------------------------------------- */
/*                                  Root                                      */
/* -------------------------------------------------------------------------- */

export const IosAppStoreScreenshot: React.FC<IosAppStoreScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage,
  headlineSize,
  headlineLineHeight,
  subheadSize,
  glowA = DEFAULT_GLOW_A,
  glowB = DEFAULT_GLOW_B,
}) => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <ThumbnailBackground
      base={AUBERGINE_BASE}
      glowA={glowA}
      glowAOpacity={0.4}
      glowB={glowB}
      glowBOpacity={0.3}
      grid
      gridColor="255,255,255"
      gridOpacity={0.04}
      gridDivisions={24}
      style={{ fontFamily: BYOKCHAT_THEME.fontFamily }}
    >
      {/* Soft top-center aurora wash behind the headline */}
      <div
        style={{
          position: "absolute",
          left: -120,
          top: -240,
          width: 1560,
          height: 1180,
          zIndex: 0,
          background: `radial-gradient(ellipse at 50% 42%, ${glowA}30 0%, ${glowA}10 38%, transparent 70%)`,
          filter: "blur(10px)",
        }}
      />

      <TopCopy
        headlineLines={headlineLines}
        highlightLine={highlightLine}
        subheadLines={subheadLines}
        accentColor={glowA}
        secondaryAccent={glowB}
        headlineSize={headlineSize}
        headlineLineHeight={headlineLineHeight}
        subheadSize={subheadSize}
      />

      <PhoneMockup
        image={mainImage}
        accentColor={glowA}
        secondaryAccent={glowB}
      />

      {/* Film grain + vignette */}
      <AbsoluteFill
        style={{
          zIndex: 9,
          pointerEvents: "none",
          background: GRAIN_BACKGROUND,
          backgroundSize: "240px 240px",
          opacity: 0.11,
          mixBlendMode: "overlay",
        }}
      />
      <AbsoluteFill
        style={{
          zIndex: 10,
          pointerEvents: "none",
          background:
            "radial-gradient(ellipse 86% 78% at 50% 44%, rgba(7, 4, 11, 0) 54%, rgba(7, 4, 11, 0.42) 100%)",
        }}
      />
    </ThumbnailBackground>
  );
};
