import React from "react";
import { AbsoluteFill, Img } from "remotion";
import { resolveVariantAsset } from "../../../shared/assets";
import { useAppFonts } from "../../../shared/fonts";
import { ThumbnailBackground } from "../../../shared/ThumbnailBackground";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "../theme";

export type MacScreenshotLayout = "centered" | "split-left" | "split-right";
export type MacVisualVariant = "light" | "dark" | "fancy";

export type MacScreenshotProps = {
  layout: MacScreenshotLayout;
  variant: MacVisualVariant;
  eyebrow: string;
  headline: string;
  subtitle: string;
  badges: string[];
  accentColor: string;
  secondaryGlowColor?: string;
  /** Asset directory relative to public/, e.g. "apps/BYOKchat/macOS/1.0" */
  assetDir: string;
  /** File name inside assetDir (or assetDir/<variant>/), e.g. "01-chat-main.png" */
  imageFile: string;
};

type VariantStyleTokens = {
  canvasBackground: string;
  headlineColor: string;
  subtitleColor: string;
  eyebrowBg: string;
  eyebrowBorder: string;
  eyebrowText: string;
  badgeBg: string;
  badgeBorder: string;
  badgeText: string;
  badgeShadow: string;
  windowBorder: string;
  windowShadow: string;
  windowSurfaceBg: string;
  useGlassBezel: boolean;
  useGridOverlay: boolean;
  primaryGlowOpacity: string;
  secondaryGlowOpacity: string;
};

function getVariantStyles(
  variant: MacVisualVariant,
  accentColor: string
): VariantStyleTokens {
  const { colors } = BYOKCHAT_THEME;

  if (variant === "dark") {
    return {
      canvasBackground:
        "linear-gradient(155deg, #0A0E19 0%, #111827 54%, #0D1424 100%)",
      headlineColor: "#FFFFFF",
      subtitleColor: "#94A3B8",
      eyebrowBg: `${accentColor}24`,
      eyebrowBorder: `${accentColor}66`,
      eyebrowText: "#FDBA74",
      badgeBg: "rgba(255, 255, 255, 0.07)",
      badgeBorder: "rgba(255, 255, 255, 0.16)",
      badgeText: "#F1F5F9",
      badgeShadow: "0 8px 24px rgba(0, 0, 0, 0.28)",
      windowBorder: "rgba(255, 255, 255, 0.18)",
      windowShadow:
        "0 48px 135px rgba(0, 0, 0, 0.65), 0 14px 36px rgba(0, 0, 0, 0.42)",
      windowSurfaceBg: "#111622",
      useGlassBezel: false,
      useGridOverlay: false,
      primaryGlowOpacity: "36",
      secondaryGlowOpacity: "2C",
    };
  }

  if (variant === "fancy") {
    return {
      canvasBackground:
        "linear-gradient(135deg, #16102B 0%, #241545 45%, #3B1849 78%, #2B1538 100%)",
      headlineColor: "#FFFFFF",
      subtitleColor: "rgba(241, 245, 249, 0.84)",
      eyebrowBg: "rgba(255, 255, 255, 0.14)",
      eyebrowBorder: "rgba(255, 255, 255, 0.32)",
      eyebrowText: "#FFE4D6",
      badgeBg: "rgba(255, 255, 255, 0.13)",
      badgeBorder: "rgba(255, 255, 255, 0.28)",
      badgeText: "#FFFFFF",
      badgeShadow: "0 10px 28px rgba(10, 6, 26, 0.34)",
      windowBorder: "rgba(255, 255, 255, 0.36)",
      windowShadow:
        "0 54px 150px rgba(8, 4, 24, 0.68), 0 16px 40px rgba(8, 4, 24, 0.45)",
      windowSurfaceBg: "#1A1330",
      useGlassBezel: true,
      useGridOverlay: true,
      primaryGlowOpacity: "55",
      secondaryGlowOpacity: "4C",
    };
  }

  return {
    canvasBackground: `linear-gradient(155deg, ${colors.sunriseStart} 0%, ${colors.sunriseMid} 54%, ${colors.sunriseEnd} 100%)`,
    headlineColor: colors.warmInk,
    subtitleColor: colors.warmSecondary,
    eyebrowBg: `${accentColor}14`,
    eyebrowBorder: `${accentColor}45`,
    eyebrowText: accentColor,
    badgeBg: colors.warmSurface,
    badgeBorder: colors.warmBorder,
    badgeText: colors.warmInk,
    badgeShadow: "0 4px 16px rgba(48, 25, 10, 0.06)",
    windowBorder: colors.warmBorder,
    windowShadow:
      "0 44px 120px rgba(48, 25, 10, 0.22), 0 12px 32px rgba(48, 25, 10, 0.12)",
    windowSurfaceBg: "#FAF3EA",
    useGlassBezel: false,
    useGridOverlay: false,
    primaryGlowOpacity: "26",
    secondaryGlowOpacity: "1E",
  };
}

export const MacScreenshot: React.FC<MacScreenshotProps> = ({
  layout,
  variant,
  eyebrow,
  headline,
  subtitle,
  badges,
  accentColor,
  secondaryGlowColor = BYOKCHAT_THEME.colors.byokBlue,
  assetDir,
  imageFile,
}) => {
  useAppFonts(BYOKCHAT_FONTS);
  const { fontFamily } = BYOKCHAT_THEME;
  const styles = getVariantStyles(variant, accentColor);
  const imageSrc = resolveVariantAsset(assetDir, imageFile, variant);

  const isSplit = layout === "split-left" || layout === "split-right";
  const isSplitRight = layout === "split-right";

  const renderFramedWindow = (
    width: number,
    extraStyle?: React.CSSProperties
  ) => {
    if (styles.useGlassBezel) {
      return (
        <div
          style={{
            boxSizing: "border-box",
            width,
            padding: 18,
            borderRadius: 40,
            background:
              "linear-gradient(145deg, rgba(255, 255, 255, 0.30) 0%, rgba(255, 255, 255, 0.08) 100%)",
            border: `2px solid ${styles.windowBorder}`,
            boxShadow: styles.windowShadow,
            ...extraStyle,
          }}
        >
          <div
            style={{
              width: "100%",
              borderRadius: 24,
              overflow: "hidden",
              backgroundColor: styles.windowSurfaceBg,
            }}
          >
            <Img
              src={imageSrc}
              style={{
                width: "100%",
                height: "auto",
                display: "block",
              }}
            />
          </div>
        </div>
      );
    }

    return (
      <div
        style={{
          width,
          borderRadius: 28,
          overflow: "hidden",
          border: `1.5px solid ${styles.windowBorder}`,
          boxShadow: styles.windowShadow,
          backgroundColor: styles.windowSurfaceBg,
          ...extraStyle,
        }}
      >
        <Img
          src={imageSrc}
          style={{
            width: "100%",
            height: "auto",
            display: "block",
          }}
        />
      </div>
    );
  };

  const useThumbnailBackdrop = variant !== "light";

  const content = (
    <>
      {!isSplit ? (
        /* Centered Hero / Analytics Layout */
        <div
          style={{
            boxSizing: "border-box",
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
            padding: "82px 120px 0 120px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
          }}
        >
          <div style={{ textAlign: "center", maxWidth: 2240 }}>
            <div
              style={{
                display: "inline-block",
                padding: "11px 28px",
                borderRadius: 999,
                border: `2px solid ${styles.eyebrowBorder}`,
                backgroundColor: styles.eyebrowBg,
                color: styles.eyebrowText,
                fontSize: 26,
                fontWeight: 700,
                letterSpacing: 3,
                textTransform: "uppercase",
                marginBottom: 24,
              }}
            >
              {eyebrow}
            </div>

            <h1
              style={{
                margin: 0,
                fontSize: 96,
                lineHeight: 1.06,
                fontWeight: 800,
                letterSpacing: -3,
                color: styles.headlineColor,
              }}
            >
              {headline}
            </h1>

            <p
              style={{
                margin: "18px auto 0 auto",
                fontSize: 36,
                lineHeight: 1.35,
                fontWeight: 500,
                color: styles.subtitleColor,
                maxWidth: 1840,
              }}
            >
              {subtitle}
            </p>

            <div
              style={{
                display: "flex",
                justifyContent: "center",
                gap: 18,
                marginTop: 28,
              }}
            >
              {badges.map((badge) => (
                <div
                  key={badge}
                  style={{
                    padding: "11px 26px",
                    borderRadius: 999,
                    backgroundColor: styles.badgeBg,
                    border: `1.5px solid ${styles.badgeBorder}`,
                    boxShadow: styles.badgeShadow,
                    fontSize: 25,
                    fontWeight: 600,
                    color: styles.badgeText,
                  }}
                >
                  {badge}
                </div>
              ))}
            </div>
          </div>

          {renderFramedWindow(2060, { marginTop: 42 })}
        </div>
      ) : (
        /* Asymmetric Split Layout (split-left or split-right) */
        <div
          style={{
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
          }}
        >
          {/* Copy Column */}
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: isSplitRight ? undefined : 120,
              right: isSplitRight ? 120 : undefined,
              width: 920,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "flex-start",
            }}
          >
            <div
              style={{
                display: "inline-block",
                padding: "11px 26px",
                borderRadius: 999,
                border: `2px solid ${styles.eyebrowBorder}`,
                backgroundColor: styles.eyebrowBg,
                color: styles.eyebrowText,
                fontSize: 25,
                fontWeight: 700,
                letterSpacing: 3,
                textTransform: "uppercase",
                marginBottom: 30,
              }}
            >
              {eyebrow}
            </div>

            <h1
              style={{
                margin: 0,
                fontSize: 92,
                lineHeight: 1.07,
                fontWeight: 800,
                letterSpacing: -3,
                color: styles.headlineColor,
                whiteSpace: "pre-line",
              }}
            >
              {headline}
            </h1>

            <p
              style={{
                margin: "30px 0 0 0",
                fontSize: 36,
                lineHeight: 1.42,
                fontWeight: 500,
                color: styles.subtitleColor,
              }}
            >
              {subtitle}
            </p>

            <div
              style={{
                display: "flex",
                flexWrap: "wrap",
                gap: 16,
                marginTop: 44,
              }}
            >
              {badges.map((badge) => (
                <div
                  key={badge}
                  style={{
                    padding: "13px 26px",
                    borderRadius: 18,
                    backgroundColor: styles.badgeBg,
                    border: `1.5px solid ${styles.badgeBorder}`,
                    boxShadow: styles.badgeShadow,
                    fontSize: 26,
                    fontWeight: 600,
                    color: styles.badgeText,
                  }}
                >
                  {badge}
                </div>
              ))}
            </div>
          </div>

          {/* Anchored Native macOS Window (clean outer-edge bleed) */}
          {renderFramedWindow(1960, {
            position: "absolute",
            top: "50%",
            left: isSplitRight ? -190 : 1110,
            transform: styles.useGlassBezel
              ? `translateY(-50%) rotate(${isSplitRight ? "1.1deg" : "-1.1deg"})`
              : "translateY(-50%)",
          })}
        </div>
      )}
    </>
  );

  if (useThumbnailBackdrop) {
    return (
      <ThumbnailBackground
        glowA={accentColor}
        glowB={secondaryGlowColor}
        style={{ fontFamily, color: styles.headlineColor }}
      >
        {content}
      </ThumbnailBackground>
    );
  }

  return (
    <AbsoluteFill
      style={{
        background: styles.canvasBackground,
        fontFamily,
        color: styles.headlineColor,
        overflow: "hidden",
      }}
    >
      {/* Ambient glows (light variant keeps the warm sunrise backdrop) */}
      <div
        style={{
          position: "absolute",
          width: 1450,
          height: 1450,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${accentColor}${styles.primaryGlowOpacity} 0%, transparent 66%)`,
          top: -540,
          left: isSplitRight ? -320 : 140,
        }}
      />
      <div
        style={{
          position: "absolute",
          width: 1350,
          height: 1350,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${secondaryGlowColor}${styles.secondaryGlowOpacity} 0%, transparent 68%)`,
          bottom: -520,
          right: isSplitRight ? 120 : -260,
        }}
      />
      {content}
    </AbsoluteFill>
  );
};
