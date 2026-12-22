import React from "react";
import { Img, staticFile } from "remotion";
import { SPOKIO_THEME } from "../theme";
import {
  EyebrowPill,
  getSpokioVariantStyles,
  SpokioCanvas,
  type SpokioVisualVariant,
} from "./SpokioCanvas";

export type SpokioThemesScreenshotProps = {
  variant: SpokioVisualVariant;
  eyebrow: string;
  headline: string;
  subtitle: string;
  /** Directory containing the 5 theme captures, e.g. "apps/Spokio/macOS/1.14/themes" */
  themesDir: string;
};

type ThemeSwatch = {
  name: string;
  dotColor: string;
};

const THEME_SWATCHES: readonly ThemeSwatch[] = [
  { name: "Spokio Light", dotColor: SPOKIO_THEME.colors.lightAccent },
  { name: "Spokio Dark", dotColor: SPOKIO_THEME.colors.darkAccent },
  { name: "GitHub Dark", dotColor: SPOKIO_THEME.colors.githubBlue },
  { name: "Sunrise", dotColor: SPOKIO_THEME.colors.sunrise },
  { name: "Blossom", dotColor: SPOKIO_THEME.colors.rose },
];

export const SpokioThemesScreenshot: React.FC<SpokioThemesScreenshotProps> = ({
  variant,
  eyebrow,
  headline,
  subtitle,
  themesDir,
}) => {
  const styles = getSpokioVariantStyles(variant);
  const cleanDir = themesDir.replace(/^\/+|\/+$/g, "");

  const sunriseSrc = staticFile(`${cleanDir}/sunrise.png`);
  const blossomSrc = staticFile(`${cleanDir}/blossom.png`);
  const githubDarkSrc = staticFile(`${cleanDir}/github-dark-dimmed.png`);
  const spokioLightSrc = staticFile(`${cleanDir}/spokio-light.png`);
  const spokioDarkSrc = staticFile(`${cleanDir}/spokio-dark.png`);

  // Put the active variant's signature Spokio theme in front, surrounded by contrasting palettes
  const midLeftSrc = styles.isDark ? spokioLightSrc : githubDarkSrc;
  const midRightSrc = styles.isDark ? githubDarkSrc : spokioDarkSrc;
  const frontHeroSrc = styles.isDark ? spokioDarkSrc : spokioLightSrc;

  const cardBaseShadow = styles.isDark
    ? "0 38px 104px rgba(0, 0, 0, 0.72), 0 12px 30px rgba(0, 0, 0, 0.45)"
    : "0 42px 112px rgba(10, 4, 34, 0.54), 0 14px 34px rgba(10, 4, 34, 0.34)";

  const frontHeroShadow = styles.isDark
    ? "0 54px 148px rgba(0, 0, 0, 0.84), 0 0 0 1.5px rgba(176, 130, 255, 0.34)"
    : "0 58px 156px rgba(10, 4, 34, 0.68), 0 0 0 2px rgba(255, 255, 255, 0.42)";

  const renderCascadeWindow = (
    src: string,
    style: React.CSSProperties,
    isHero = false
  ) => (
    <div
      style={{
        position: "absolute",
        borderRadius: isHero ? 26 : 22,
        overflow: "hidden",
        border: isHero
          ? `2px solid ${styles.elevatedBorder}`
          : `1.5px solid ${
              styles.isDark
                ? "rgba(255, 255, 255, 0.16)"
                : "rgba(255, 255, 255, 0.26)"
            }`,
        boxShadow: isHero ? frontHeroShadow : cardBaseShadow,
        backgroundColor: styles.windowSurfaceBg,
        ...style,
      }}
    >
      <Img
        src={src}
        style={{
          width: "100%",
          height: "auto",
          display: "block",
        }}
      />
    </div>
  );

  return (
    <SpokioCanvas
      variant={variant}
      accentColor={styles.accent}
      secondaryGlowColor={SPOKIO_THEME.colors.rose}
    >
      {/* Extra subtle warm sunrise glow on bottom-left */}
      <div
        style={{
          position: "absolute",
          width: 1200,
          height: 1200,
          borderRadius: "50%",
          background: styles.isDark
            ? "radial-gradient(circle, rgba(234, 106, 42, 0.20) 0%, transparent 68%)"
            : "radial-gradient(circle, rgba(234, 106, 42, 0.16) 0%, transparent 68%)",
          bottom: -360,
          left: -180,
        }}
      />

      {/* Header */}
      <div
        style={{
          boxSizing: "border-box",
          position: "relative",
          zIndex: 5,
          width: "100%",
          padding: "70px 120px 0 120px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
        }}
      >
        <EyebrowPill label={eyebrow} styles={styles} marginBottom={20} />

        <h1
          style={{
            margin: 0,
            fontFamily: SPOKIO_THEME.displayFontFamily,
            fontSize: 92,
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
            margin: "16px auto 0 auto",
            fontSize: 34,
            lineHeight: 1.35,
            fontWeight: 500,
            color: styles.subtitleColor,
            maxWidth: 1860,
          }}
        >
          {subtitle}
        </p>

        {/* Theme swatch legend pills */}
        <div
          style={{
            display: "flex",
            justifyContent: "center",
            alignItems: "center",
            flexWrap: "wrap",
            gap: 14,
            marginTop: 26,
          }}
        >
          {THEME_SWATCHES.map((swatch) => (
            <div
              key={swatch.name}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 11,
                padding: "9px 22px",
                borderRadius: 999,
                backgroundColor: styles.badgeBg,
                border: `1.5px solid ${styles.badgeBorder}`,
                boxShadow: styles.badgeShadow,
                fontSize: 22,
                fontWeight: 600,
                color: styles.badgeText,
              }}
            >
              <span
                style={{
                  width: 14,
                  height: 14,
                  borderRadius: "50%",
                  backgroundColor: swatch.dotColor,
                  display: "inline-block",
                  boxShadow: `0 0 0 3px ${swatch.dotColor}33`,
                }}
              />
              <span>{swatch.name}</span>
            </div>
          ))}
          <div
            style={{
              padding: "9px 22px",
              borderRadius: 999,
              backgroundColor: styles.eyebrowBg,
              border: `1.5px solid ${styles.eyebrowBorder}`,
              fontSize: 22,
              fontWeight: 700,
              color: styles.eyebrowText,
            }}
          >
            +10 More
          </div>
        </div>
      </div>

      {/* 5-Window Fanned Studio Cascade */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          zIndex: 2,
          pointerEvents: "none",
        }}
      >
        {/* Back-Left: Sunrise */}
        {renderCascadeWindow(sunriseSrc, {
          left: 48,
          top: 525,
          width: 1120,
          zIndex: 1,
          transform: "rotate(-2.4deg)",
        })}

        {/* Back-Right: Blossom */}
        {renderCascadeWindow(blossomSrc, {
          right: 48,
          top: 525,
          width: 1120,
          zIndex: 1,
          transform: "rotate(2.4deg)",
        })}

        {/* Mid-Left: Contrasting theme */}
        {renderCascadeWindow(midLeftSrc, {
          left: 280,
          top: 448,
          width: 1240,
          zIndex: 2,
          transform: "rotate(-1.1deg)",
        })}

        {/* Mid-Right: Contrasting theme */}
        {renderCascadeWindow(midRightSrc, {
          right: 280,
          top: 448,
          width: 1240,
          zIndex: 2,
          transform: "rotate(1.1deg)",
        })}

        {/* Front-Center Hero: Active variant's Spokio Light or Spokio Dark */}
        {renderCascadeWindow(
          frontHeroSrc,
          {
            left: "50%",
            top: 636,
            width: 1620,
            zIndex: 3,
            transform: "translateX(-50%)",
          },
          true
        )}
      </div>
    </SpokioCanvas>
  );
};
