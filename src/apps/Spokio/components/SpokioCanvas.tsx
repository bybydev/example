import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import { useAppFonts } from "../../../shared/fonts";
import { ThumbnailBackground } from "../../../shared/ThumbnailBackground";
import { SPOKIO_FONTS, SPOKIO_THEME } from "../theme";

export type SpokioVisualVariant = "light" | "dark";

export type SpokioVariantStyles = {
  isDark: boolean;
  canvasBackground: string;
  headlineColor: string;
  subtitleColor: string;
  accent: string;
  eyebrowBg: string;
  eyebrowBorder: string;
  eyebrowText: string;
  badgeBg: string;
  badgeBorder: string;
  badgeText: string;
  badgeShadow: string;
  windowBorder: string;
  windowShadow: string;
  elevatedBorder: string;
  elevatedShadow: string;
  calloutBorder: string;
  calloutShadow: string;
  recessedOpacity: number;
  windowSurfaceBg: string;
  dotPatternColor: string;
  showAcousticRings: boolean;
  primaryGlowOpacity: string;
  secondaryGlowOpacity: string;
};

export function getSpokioVariantStyles(
  variant: SpokioVisualVariant,
  accentOverride?: string
): SpokioVariantStyles {
  const { colors } = SPOKIO_THEME;
  const isDark = variant === "dark";
  const accent =
    accentOverride ?? (isDark ? colors.darkAccent : colors.darkAccentBright);

  if (isDark) {
    return {
      isDark: true,
      canvasBackground: `linear-gradient(150deg, ${colors.darkCanvasStart} 0%, ${colors.darkCanvasMid} 52%, ${colors.darkCanvasEnd} 100%)`,
      headlineColor: colors.darkInk,
      subtitleColor: colors.darkSecondary,
      accent,
      eyebrowBg: `${accent}24`,
      eyebrowBorder: `${accent}66`,
      eyebrowText: "#D4BBFF",
      badgeBg: colors.darkSurface,
      badgeBorder: "rgba(255, 255, 255, 0.16)",
      badgeText: "#F2F0F7",
      badgeShadow: "0 8px 26px rgba(0, 0, 0, 0.34)",
      windowBorder: colors.darkWindowBorder,
      windowShadow:
        "0 52px 144px rgba(0, 0, 0, 0.70), 0 16px 40px rgba(0, 0, 0, 0.45)",
      elevatedBorder: "rgba(176, 130, 255, 0.34)",
      elevatedShadow:
        "0 54px 144px rgba(0, 0, 0, 0.78), 0 18px 44px rgba(0, 0, 0, 0.52)",
      calloutBorder: accent,
      calloutShadow:
        "0 36px 96px rgba(0, 0, 0, 0.78), 0 0 0 6px rgba(154, 99, 245, 0.18)",
      recessedOpacity: 0.44,
      windowSurfaceBg: "#201E29",
      dotPatternColor: "rgba(255, 255, 255, 0.035)",
      showAcousticRings: false,
      primaryGlowOpacity: "38",
      secondaryGlowOpacity: "2B",
    };
  }

  return {
    isDark: false,
    canvasBackground: `linear-gradient(145deg, ${colors.lightCanvasStart} 0%, ${colors.lightCanvasMid} 44%, ${colors.lightCanvasHighlight} 78%, ${colors.lightCanvasEnd} 100%)`,
    headlineColor: colors.lightInk,
    subtitleColor: colors.lightSecondary,
    accent,
    eyebrowBg: "rgba(255, 255, 255, 0.14)",
    eyebrowBorder: "rgba(255, 255, 255, 0.32)",
    eyebrowText: "#F5F3FF",
    badgeBg: colors.lightSurface,
    badgeBorder: colors.lightBorder,
    badgeText: "#FFFFFF",
    badgeShadow: "0 10px 28px rgba(12, 5, 42, 0.34)",
    windowBorder: colors.lightWindowBorder,
    windowShadow:
      "0 54px 150px rgba(10, 4, 34, 0.60), 0 18px 44px rgba(10, 4, 34, 0.36)",
    elevatedBorder: "rgba(255, 255, 255, 0.46)",
    elevatedShadow:
      "0 58px 154px rgba(10, 4, 34, 0.66), 0 20px 48px rgba(10, 4, 34, 0.40)",
    calloutBorder: "#C4B5FD",
    calloutShadow:
      "0 40px 104px rgba(10, 4, 34, 0.62), 0 0 0 6px rgba(196, 181, 253, 0.24)",
    recessedOpacity: 0.34,
    windowSurfaceBg: "#F7F6FA",
    dotPatternColor: "rgba(255, 255, 255, 0.055)",
    showAcousticRings: true,
    primaryGlowOpacity: "4C",
    secondaryGlowOpacity: "3E",
  };
}

type SpokioCanvasProps = {
  variant: SpokioVisualVariant;
  accentColor?: string;
  secondaryGlowColor?: string;
  glowFlip?: boolean;
  children: React.ReactNode;
};

export const SpokioCanvas: React.FC<SpokioCanvasProps> = ({
  variant,
  accentColor,
  secondaryGlowColor,
  glowFlip = false,
  children,
}) => {
  useAppFonts(SPOKIO_FONTS);
  const styles = getSpokioVariantStyles(variant, accentColor);
  const secondary =
    secondaryGlowColor ??
    (styles.isDark ? SPOKIO_THEME.colors.indigo : SPOKIO_THEME.colors.orchid);

  if (styles.isDark) {
    return (
      <ThumbnailBackground
        glowA={styles.accent}
        glowB={secondary}
        style={{
          fontFamily: SPOKIO_THEME.bodyFontFamily,
          color: styles.headlineColor,
        }}
      >
        {children}
      </ThumbnailBackground>
    );
  }

  return (
    <AbsoluteFill
      style={{
        background: styles.canvasBackground,
        fontFamily: SPOKIO_THEME.bodyFontFamily,
        color: styles.headlineColor,
        overflow: "hidden",
      }}
    >
      {/* Subtle radial dot texture */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          backgroundImage: `radial-gradient(${styles.dotPatternColor} 1.5px, transparent 1.5px)`,
          backgroundSize: "48px 48px",
        }}
      />

      {/* Primary ambient violet halo */}
      <div
        style={{
          position: "absolute",
          width: 1550,
          height: 1550,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${styles.accent}${styles.primaryGlowOpacity} 0%, transparent 66%)`,
          top: -580,
          left: glowFlip ? -280 : 180,
        }}
      />

      {/* Secondary ambient halo */}
      <div
        style={{
          position: "absolute",
          width: 1450,
          height: 1450,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${secondary}${styles.secondaryGlowOpacity} 0%, transparent 68%)`,
          bottom: -560,
          right: glowFlip ? 120 : -240,
        }}
      />

      {/* Subtle concentric acoustic rings echoing the Spokio app icon (Light UI on Vibrant Violet) */}
      {styles.showAcousticRings ? (
        <>
          <div
            style={{
              position: "absolute",
              width: 1120,
              height: 1120,
              borderRadius: "50%",
              border: "2px solid rgba(255, 255, 255, 0.075)",
              boxShadow: "inset 0 0 80px rgba(255, 255, 255, 0.03)",
              top: -320,
              right: glowFlip ? undefined : -260,
              left: glowFlip ? -260 : undefined,
            }}
          />
          <div
            style={{
              position: "absolute",
              width: 780,
              height: 780,
              borderRadius: "50%",
              border: "2px solid rgba(255, 255, 255, 0.095)",
              top: -150,
              right: glowFlip ? undefined : -90,
              left: glowFlip ? -90 : undefined,
            }}
          />
          <div
            style={{
              position: "absolute",
              width: 960,
              height: 960,
              borderRadius: "50%",
              border: "2px solid rgba(255, 255, 255, 0.065)",
              boxShadow: "inset 0 0 70px rgba(196, 181, 253, 0.05)",
              bottom: -360,
              left: glowFlip ? undefined : -240,
              right: glowFlip ? -240 : undefined,
            }}
          />
          <div
            style={{
              position: "absolute",
              width: 620,
              height: 620,
              borderRadius: "50%",
              border: "2px solid rgba(255, 255, 255, 0.085)",
              bottom: -190,
              left: glowFlip ? undefined : -70,
              right: glowFlip ? -70 : undefined,
            }}
          />
        </>
      ) : null}

      {children}
    </AbsoluteFill>
  );
};

export const EyebrowPill: React.FC<{
  label: string;
  styles: SpokioVariantStyles;
  showAppIcon?: boolean;
  marginBottom?: number;
}> = ({ label, styles, showAppIcon = false, marginBottom = 24 }) => (
  <div
    style={{
      display: "inline-flex",
      alignItems: "center",
      gap: 14,
      padding: showAppIcon ? "8px 26px 8px 10px" : "10px 26px",
      borderRadius: 999,
      border: `2px solid ${styles.eyebrowBorder}`,
      backgroundColor: styles.eyebrowBg,
      color: styles.eyebrowText,
      fontFamily: SPOKIO_THEME.bodyFontFamily,
      fontSize: 24,
      fontWeight: 700,
      letterSpacing: 2.8,
      textTransform: "uppercase",
      marginBottom,
    }}
  >
    {showAppIcon ? (
      <Img
        src={staticFile(SPOKIO_THEME.appIconFile)}
        style={{
          width: 40,
          height: 40,
          borderRadius: 10,
          display: "block",
          boxShadow: "0 4px 12px rgba(109, 60, 235, 0.32)",
        }}
      />
    ) : null}
    <span>{label}</span>
  </div>
);

export const FeatureBadges: React.FC<{
  badges: readonly string[];
  styles: SpokioVariantStyles;
  align?: "center" | "left";
  marginTop?: number;
  variantStyle?: "pill" | "chip";
}> = ({
  badges,
  styles,
  align = "left",
  marginTop = 32,
  variantStyle = "pill",
}) => (
  <div
    style={{
      display: "flex",
      flexWrap: "wrap",
      justifyContent: align === "center" ? "center" : "flex-start",
      gap: 16,
      marginTop,
    }}
  >
    {badges.map((badge) => (
      <div
        key={badge}
        style={{
          padding: variantStyle === "chip" ? "13px 26px" : "11px 26px",
          borderRadius: variantStyle === "chip" ? 18 : 999,
          backgroundColor: styles.badgeBg,
          border: `1.5px solid ${styles.badgeBorder}`,
          boxShadow: styles.badgeShadow,
          fontFamily: SPOKIO_THEME.bodyFontFamily,
          fontSize: 25,
          fontWeight: 600,
          color: styles.badgeText,
        }}
      >
        {badge}
      </div>
    ))}
  </div>
);
