import React from "react";
import { AbsoluteFill, Img, OffthreadVideo, staticFile, useVideoConfig } from "remotion";
import { BackgroundMusic } from "../audio/audio";
import { ThumbnailBackground } from "../backgrounds/ThumbnailBackground";
import { SHARED_FONTS, SHARED_FONT_FAMILIES, useAppFonts } from "../fonts";
import type { FontSpec } from "../types";

export type SocialCardTemplateProps = {
  appName: string;
  eyebrow: string;
  headline: string;
  subtitle?: string;
  iconFile?: string;
  /** Primary device/app capture relative to app public/ */
  primaryImage?: string;
  /** Optional secondary capture (e.g. iPhone alongside Mac window on social-wide) */
  secondaryImage?: string;
  accentColor: string;
  secondaryGlowColor: string;
  baseBackground?: string;
  fonts?: readonly FontSpec[];
  fontFamily?: string;
};

/**
 * Adaptive marketing still template for:
 * - social-square (1080x1080)
 * - social-portrait (1080x1350)
 * - social-wide (1600x900)
 */
export const SocialCardTemplate: React.FC<SocialCardTemplateProps> = ({
  appName,
  eyebrow,
  headline,
  subtitle,
  iconFile,
  primaryImage,
  secondaryImage,
  accentColor,
  secondaryGlowColor,
  baseBackground,
  fonts = SHARED_FONTS,
  fontFamily = SHARED_FONT_FAMILIES.sans,
}) => {
  useAppFonts(fonts);
  const { width, height } = useVideoConfig();
  const isWide = width / height > 1.25;
  const isPortrait = height > width;

  return (
    <ThumbnailBackground
      base={baseBackground}
      glowA={accentColor}
      glowB={secondaryGlowColor}
      glowAOpacity={0.3}
      glowBOpacity={0.24}
      style={{ fontFamily, color: "#F8FAFC" }}
    >
      {isWide ? (
        <div
          style={{
            boxSizing: "border-box",
            width: "100%",
            height: "100%",
            padding: "64px 72px",
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            gap: 48,
          }}
        >
          <div style={{ width: 580, display: "flex", flexDirection: "column", gap: 22 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
              {iconFile ? (
                <Img
                  src={staticFile(iconFile)}
                  style={{ width: 64, height: 64, borderRadius: 16, boxShadow: "0 10px 26px rgba(0,0,0,0.4)" }}
                />
              ) : null}
              <div style={{ fontSize: 28, fontWeight: 700, color: "#E2E8F0" }}>{appName}</div>
            </div>
            <div
              style={{
                display: "inline-block",
                alignSelf: "flex-start",
                padding: "8px 18px",
                borderRadius: 999,
                backgroundColor: `${accentColor}26`,
                border: `1.5px solid ${accentColor}66`,
                color: "#FFFFFF",
                fontSize: 18,
                fontWeight: 700,
                letterSpacing: 1.8,
                textTransform: "uppercase",
              }}
            >
              {eyebrow}
            </div>
            <h1 style={{ margin: 0, fontSize: 64, lineHeight: 1.06, fontWeight: 800, letterSpacing: -2.2 }}>
              {headline}
            </h1>
            {subtitle ? (
              <p style={{ margin: 0, fontSize: 24, lineHeight: 1.4, color: "#CBD5E1" }}>
                {subtitle}
              </p>
            ) : null}
          </div>

          <div style={{ position: "relative", flex: 1, height: "100%", display: "flex", alignItems: "center", justifyContent: "center" }}>
            {primaryImage ? (
              <div
                style={{
                  width: secondaryImage ? 760 : 820,
                  borderRadius: 20,
                  overflow: "hidden",
                  border: "1.5px solid rgba(255,255,255,0.22)",
                  boxShadow: "0 32px 84px rgba(0,0,0,0.62)",
                }}
              >
                <Img src={staticFile(primaryImage)} style={{ width: "100%", height: "auto", display: "block" }} />
              </div>
            ) : null}
            {secondaryImage ? (
              <div
                style={{
                  position: "absolute",
                  right: 12,
                  bottom: 18,
                  width: 224,
                  borderRadius: 34,
                  overflow: "hidden",
                  border: "5px solid #1E293B",
                  boxShadow: "0 24px 60px rgba(0,0,0,0.7)",
                }}
              >
                <Img src={staticFile(secondaryImage)} style={{ width: "100%", height: "auto", display: "block" }} />
              </div>
            ) : null}
          </div>
        </div>
      ) : (
        <div
          style={{
            boxSizing: "border-box",
            width: "100%",
            height: "100%",
            padding: isPortrait ? "76px 68px 0 68px" : "58px 64px 0 64px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            textAlign: "center",
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 22 }}>
            {iconFile ? (
              <Img
                src={staticFile(iconFile)}
                style={{ width: 52, height: 52, borderRadius: 13, boxShadow: "0 8px 20px rgba(0,0,0,0.4)" }}
              />
            ) : null}
            <div style={{ fontSize: 26, fontWeight: 700, color: "#E2E8F0" }}>{appName}</div>
            <span style={{ opacity: 0.4 }}>·</span>
            <div style={{ fontSize: 20, fontWeight: 700, letterSpacing: 1.6, textTransform: "uppercase", color: accentColor }}>
              {eyebrow}
            </div>
          </div>

          <h1
            style={{
              margin: 0,
              fontSize: isPortrait ? 72 : 64,
              lineHeight: 1.06,
              fontWeight: 800,
              letterSpacing: -2.2,
              maxWidth: 940,
            }}
          >
            {headline}
          </h1>

          {subtitle ? (
            <p style={{ margin: "16px 0 0 0", fontSize: 26, lineHeight: 1.38, color: "#CBD5E1", maxWidth: 860 }}>
              {subtitle}
            </p>
          ) : null}

          {primaryImage ? (
            <div
              style={{
                marginTop: isPortrait ? 44 : 32,
                width: isPortrait ? 520 : 760,
                borderRadius: 28,
                overflow: "hidden",
                border: "2px solid rgba(255,255,255,0.22)",
                boxShadow: "0 32px 90px rgba(0,0,0,0.65)",
              }}
            >
              <Img src={staticFile(primaryImage)} style={{ width: "100%", height: "auto", display: "block" }} />
            </div>
          ) : null}
        </div>
      )}
    </ThumbnailBackground>
  );
};

export type OgImageTemplateProps = {
  appName: string;
  platformBadge: string;
  headline: string;
  subtitle: string;
  iconFile?: string;
  previewImage?: string;
  accentColor: string;
  secondaryGlowColor: string;
  baseBackground?: string;
  fonts?: readonly FontSpec[];
  fontFamily?: string;
};

/** 1200x630 Open Graph / link preview card ("Icon, name, iPhone and Mac") */
export const OgImageTemplate: React.FC<OgImageTemplateProps> = ({
  appName,
  platformBadge,
  headline,
  subtitle,
  iconFile,
  previewImage,
  accentColor,
  secondaryGlowColor,
  baseBackground,
  fonts = SHARED_FONTS,
  fontFamily = SHARED_FONT_FAMILIES.sans,
}) => {
  useAppFonts(fonts);

  return (
    <ThumbnailBackground
      base={baseBackground}
      glowA={accentColor}
      glowB={secondaryGlowColor}
      glowAOpacity={0.32}
      glowBOpacity={0.26}
      style={{ fontFamily, color: "#F8FAFC" }}
    >
      <div
        style={{
          boxSizing: "border-box",
          width: "100%",
          height: "100%",
          padding: "56px 64px",
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          gap: 44,
        }}
      >
        <div style={{ flex: 1, display: "flex", flexDirection: "column", gap: 20 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
            {iconFile ? (
              <Img
                src={staticFile(iconFile)}
                style={{ width: 84, height: 84, borderRadius: 20, boxShadow: "0 14px 34px rgba(0,0,0,0.45)" }}
              />
            ) : null}
            <div>
              <div style={{ fontSize: 38, fontWeight: 800, letterSpacing: -1 }}>{appName}</div>
              <div
                style={{
                  marginTop: 6,
                  display: "inline-block",
                  padding: "5px 14px",
                  borderRadius: 999,
                  backgroundColor: `${accentColor}28`,
                  border: `1px solid ${accentColor}77`,
                  fontSize: 16,
                  fontWeight: 700,
                  letterSpacing: 1.2,
                  textTransform: "uppercase",
                  color: "#FFFFFF",
                }}
              >
                {platformBadge}
              </div>
            </div>
          </div>

          <h1 style={{ margin: 0, fontSize: 54, lineHeight: 1.08, fontWeight: 800, letterSpacing: -2 }}>
            {headline}
          </h1>

          <p style={{ margin: 0, fontSize: 22, lineHeight: 1.4, color: "#CBD5E1", maxWidth: 580 }}>
            {subtitle}
          </p>
        </div>

        {previewImage ? (
          <div
            style={{
              width: 440,
              borderRadius: 20,
              overflow: "hidden",
              border: "1.5px solid rgba(255,255,255,0.22)",
              boxShadow: "0 28px 70px rgba(0,0,0,0.6)",
              flexShrink: 0,
            }}
          >
            <Img src={staticFile(previewImage)} style={{ width: "100%", height: "auto", display: "block" }} />
          </div>
        ) : null}
      </div>
    </ThumbnailBackground>
  );
};

export type YtThumbnailTemplateProps = {
  appName: string;
  headlineLines: readonly [string, string];
  badge?: string;
  iconFile?: string;
  previewImage?: string;
  accentColor: string;
  secondaryGlowColor: string;
  baseBackground?: string;
  fonts?: readonly FontSpec[];
  fontFamily?: string;
};

/** 1280x720 high-contrast YouTube thumbnail (verified < 2 MB in CI) */
export const YtThumbnailTemplate: React.FC<YtThumbnailTemplateProps> = ({
  appName,
  headlineLines,
  badge,
  iconFile,
  previewImage,
  accentColor,
  secondaryGlowColor,
  baseBackground,
  fonts = SHARED_FONTS,
  fontFamily = SHARED_FONT_FAMILIES.sans,
}) => {
  useAppFonts(fonts);

  return (
    <ThumbnailBackground
      base={baseBackground}
      glowA={accentColor}
      glowB={secondaryGlowColor}
      glowAOpacity={0.36}
      glowBOpacity={0.28}
      style={{ fontFamily, color: "#FFFFFF" }}
    >
      <div
        style={{
          boxSizing: "border-box",
          width: "100%",
          height: "100%",
          padding: "54px 64px",
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          gap: 40,
        }}
      >
        <div style={{ width: 640, display: "flex", flexDirection: "column", gap: 22 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
            {iconFile ? (
              <Img
                src={staticFile(iconFile)}
                style={{ width: 70, height: 70, borderRadius: 18, boxShadow: "0 12px 30px rgba(0,0,0,0.45)" }}
              />
            ) : null}
            <div style={{ fontSize: 32, fontWeight: 800 }}>{appName}</div>
            {badge ? (
              <div
                style={{
                  padding: "7px 16px",
                  borderRadius: 999,
                  backgroundColor: accentColor,
                  color: "#FFFFFF",
                  fontSize: 18,
                  fontWeight: 800,
                  letterSpacing: 1,
                  textTransform: "uppercase",
                }}
              >
                {badge}
              </div>
            ) : null}
          </div>

          <h1
            style={{
              margin: 0,
              fontSize: 88,
              lineHeight: 1.02,
              fontWeight: 900,
              letterSpacing: -3,
              textShadow: "0 10px 30px rgba(0,0,0,0.5)",
            }}
          >
            <span style={{ display: "block" }}>{headlineLines[0]}</span>
            <span
              style={{
                display: "block",
                backgroundImage: `linear-gradient(92deg, #FFFFFF 0%, ${accentColor} 65%, ${secondaryGlowColor} 100%)`,
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                color: "transparent",
              }}
            >
              {headlineLines[1]}
            </span>
          </h1>
        </div>

        {previewImage ? (
          <div
            style={{
              width: 490,
              borderRadius: 22,
              overflow: "hidden",
              border: "2px solid rgba(255,255,255,0.28)",
              boxShadow: "0 30px 80px rgba(0,0,0,0.65)",
              transform: "rotate(-1.8deg)",
              flexShrink: 0,
            }}
          >
            <Img src={staticFile(previewImage)} style={{ width: "100%", height: "auto", display: "block" }} />
          </div>
        ) : null}
      </div>
    </ThumbnailBackground>
  );
};

export type AppPreviewVideoProps = {
  /** Path to real screen recording under app public/ (e.g. "recordings/ios-preview.mp4") */
  recordingFile?: string;
  /** Optional subtle music bed; defaults to shared ambient bed so App Store Connect always sees an AAC audio stream */
  musicSrc?: string;
  musicVolume?: number;
  /** Optional placeholder title shown only if no recordingFile is supplied yet */
  placeholderTitle?: string;
  accentColor?: string;
  backgroundColor?: string;
};

/**
 * Lightweight App Store Preview wrapper for real iPhone (`ios-preview`, 886x1920)
 * and real Mac (`mac-preview`, 1920x1080) recordings.
 * Always includes a subtle AAC audio track to satisfy App Store Connect requirements.
 */
export const AppPreviewVideo: React.FC<AppPreviewVideoProps> = ({
  recordingFile,
  musicSrc = "_shared/music/bg-ambient.mp3",
  musicVolume = 0.08,
  placeholderTitle = "Drop real app recording in public/recordings/",
  accentColor = "#4F6BFF",
  backgroundColor = "#0B1020",
}) => {
  return (
    <AbsoluteFill style={{ backgroundColor, overflow: "hidden" }}>
      {recordingFile ? (
        <OffthreadVideo
          src={staticFile(recordingFile)}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      ) : (
        <AbsoluteFill
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "center",
            padding: 64,
            textAlign: "center",
            fontFamily: SHARED_FONT_FAMILIES.sans,
            color: "#F8FAFC",
            gap: 20,
          }}
        >
          <div
            style={{
              padding: "10px 22px",
              borderRadius: 999,
              border: `2px solid ${accentColor}`,
              color: accentColor,
              fontSize: 22,
              fontWeight: 700,
              letterSpacing: 1.5,
              textTransform: "uppercase",
            }}
          >
            App Preview Placeholder
          </div>
          <div style={{ fontSize: 42, fontWeight: 700, maxWidth: 720, lineHeight: 1.25 }}>
            {placeholderTitle}
          </div>
        </AbsoluteFill>
      )}
      <BackgroundMusic src={musicSrc} volume={musicVolume} fadeInFrames={18} fadeOutFrames={24} />
    </AbsoluteFill>
  );
};
