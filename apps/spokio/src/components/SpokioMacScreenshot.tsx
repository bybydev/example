import React from "react";
import { Img } from "remotion";
import { resolveVariantAsset } from "@promo-kit/core";
import { SPOKIO_THEME } from "../theme";
import {
  EyebrowPill,
  FeatureBadges,
  getSpokioVariantStyles,
  SpokioCanvas,
  type SpokioVisualVariant,
} from "./SpokioCanvas";

export type SpokioMacLayout =
  | "hero-centered"
  | "split-left"
  | "split-right-contained"
  | "centered-callout"
  | "layered-split-right"
  | "sheet-split-left";

export type SpokioMacScreenshotProps = {
  layout: SpokioMacLayout;
  variant: SpokioVisualVariant;
  eyebrow: string;
  headline: string;
  subtitle: string;
  badges: string[];
  showAppIcon?: boolean;
  accentColor?: string;
  secondaryGlowColor?: string;
  /** Asset directory relative to public/, e.g. "apps/Spokio/macOS/1.14" */
  assetDir: string;
  /** Primary raw or cropped image inside assetDir/<variant>/ */
  imageFile: string;
  /** Optional secondary image (e.g., zoomed callout card or recessed backdrop window) */
  secondaryImageFile?: string;
  /** Optional pill label shown above a floating callout card */
  calloutLabel?: string;
};

export const SpokioMacScreenshot: React.FC<SpokioMacScreenshotProps> = ({
  layout,
  variant,
  eyebrow,
  headline,
  subtitle,
  badges,
  showAppIcon = false,
  accentColor,
  secondaryGlowColor,
  assetDir,
  imageFile,
  secondaryImageFile,
  calloutLabel,
}) => {
  const styles = getSpokioVariantStyles(variant, accentColor);
  const primarySrc = resolveVariantAsset(assetDir, imageFile, variant);
  const secondarySrc = secondaryImageFile
    ? resolveVariantAsset(assetDir, secondaryImageFile, variant)
    : null;

  const isGlowFlipped =
    layout === "split-right-contained" || layout === "layered-split-right";

  const renderWindow = (
    src: string,
    width: number,
    radius: number,
    extraStyle?: React.CSSProperties
  ) => (
    <div
      style={{
        width,
        borderRadius: radius,
        overflow: "hidden",
        border: `1.5px solid ${styles.windowBorder}`,
        boxShadow: styles.windowShadow,
        backgroundColor: styles.windowSurfaceBg,
        ...extraStyle,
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
      accentColor={accentColor}
      secondaryGlowColor={secondaryGlowColor}
      glowFlip={isGlowFlipped}
    >
      {/* 1. Centered Hero Layout (Slide 01) */}
      {layout === "hero-centered" ? (
        <div
          style={{
            boxSizing: "border-box",
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
            padding: "64px 120px 0 120px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
          }}
        >
          <div style={{ textAlign: "center", maxWidth: 2240 }}>
            <EyebrowPill
              label={eyebrow}
              styles={styles}
              showAppIcon={showAppIcon}
              marginBottom={22}
            />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 94,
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
                fontSize: 35,
                lineHeight: 1.35,
                fontWeight: 500,
                color: styles.subtitleColor,
                maxWidth: 1860,
              }}
            >
              {subtitle}
            </p>

            <FeatureBadges
              badges={badges}
              styles={styles}
              align="center"
              marginTop={26}
              variantStyle="pill"
            />
          </div>

          {renderWindow(primarySrc, 1940, 28, { marginTop: 34 })}
        </div>
      ) : null}

      {/* 2. Split-Left Bleed Right (Slide 02 Projects Grid) */}
      {layout === "split-left" ? (
        <div
          style={{
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
          }}
        >
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: 116,
              width: 900,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "flex-start",
            }}
          >
            <EyebrowPill
              label={eyebrow}
              styles={styles}
              showAppIcon={showAppIcon}
              marginBottom={28}
            />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 90,
                lineHeight: 1.06,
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
                margin: "28px 0 0 0",
                fontSize: 35,
                lineHeight: 1.44,
                fontWeight: 500,
                color: styles.subtitleColor,
              }}
            >
              {subtitle}
            </p>

            <FeatureBadges
              badges={badges}
              styles={styles}
              align="left"
              marginTop={42}
              variantStyle="chip"
            />
          </div>

          {renderWindow(primarySrc, 1960, 28, {
            position: "absolute",
            top: "50%",
            left: 1090,
            transform: "translateY(-50%)",
          })}
        </div>
      ) : null}

      {/* 3. Split-Right Contained (Slide 03 PDF Chapter Studio — preserves left book cover & sections) */}
      {layout === "split-right-contained" ? (
        <div
          style={{
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
          }}
        >
          {renderWindow(primarySrc, 1710, 26, {
            position: "absolute",
            top: "50%",
            left: 92,
            transform: "translateY(-50%)",
          })}

          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              right: 112,
              width: 860,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "flex-start",
            }}
          >
            <EyebrowPill
              label={eyebrow}
              styles={styles}
              showAppIcon={showAppIcon}
              marginBottom={28}
            />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 88,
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
                margin: "28px 0 0 0",
                fontSize: 34,
                lineHeight: 1.44,
                fontWeight: 500,
                color: styles.subtitleColor,
              }}
            >
              {subtitle}
            </p>

            <FeatureBadges
              badges={badges}
              styles={styles}
              align="left"
              marginTop={40}
              variantStyle="chip"
            />
          </div>
        </div>
      ) : null}

      {/* 4. Centered Window + Floating Zoomed Voice Callout (Slide 04 Voices) */}
      {layout === "centered-callout" ? (
        <div
          style={{
            boxSizing: "border-box",
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
            padding: "70px 120px 0 120px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
          }}
        >
          <div style={{ textAlign: "center", maxWidth: 2320 }}>
            <EyebrowPill label={eyebrow} styles={styles} marginBottom={20} />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 90,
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
                lineHeight: 1.36,
                fontWeight: 500,
                color: styles.subtitleColor,
                maxWidth: 1860,
              }}
            >
              {subtitle}
            </p>
          </div>

          {renderWindow(primarySrc, 1920, 26, { marginTop: 36 })}

          {secondarySrc ? (
            <div
              style={{
                position: "absolute",
                bottom: 58,
                left: "50%",
                transform: "translateX(-50%)",
                width: 1680,
                zIndex: 4,
              }}
            >
              {calloutLabel ? (
                <div
                  style={{
                    position: "absolute",
                    top: -22,
                    right: 36,
                    zIndex: 5,
                    padding: "8px 22px",
                    borderRadius: 999,
                    background: `linear-gradient(135deg, ${SPOKIO_THEME.colors.lightAccent}, ${SPOKIO_THEME.colors.darkAccent})`,
                    color: "#FFFFFF",
                    fontSize: 21,
                    fontWeight: 700,
                    letterSpacing: 1.4,
                    textTransform: "uppercase",
                    boxShadow: "0 10px 26px rgba(109, 60, 235, 0.42)",
                  }}
                >
                  {calloutLabel}
                </div>
              ) : null}

              <div
                style={{
                  borderRadius: 24,
                  overflow: "hidden",
                  border: `2.5px solid ${styles.calloutBorder}`,
                  boxShadow: styles.calloutShadow,
                  backgroundColor: styles.windowSurfaceBg,
                }}
              >
                <Img
                  src={secondarySrc}
                  style={{
                    width: "100%",
                    height: "auto",
                    display: "block",
                  }}
                />
              </div>
            </div>
          ) : null}
        </div>
      ) : null}

      {/* 5. Layered Split-Right (Slide 05 Background Queue — recessed backdrop + enlarged cropped Queue popover) */}
      {layout === "layered-split-right" ? (
        <div
          style={{
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
          }}
        >
          {/* Recessed main window in background for spatial context */}
          {secondarySrc ? (
            <div
              style={{
                position: "absolute",
                top: 175,
                left: 88,
                width: 1460,
                borderRadius: 26,
                overflow: "hidden",
                border: `1.5px solid ${styles.windowBorder}`,
                boxShadow: styles.windowShadow,
                opacity: styles.recessedOpacity,
                filter: "blur(1.5px)",
              }}
            >
              <Img
                src={secondarySrc}
                style={{
                  width: "100%",
                  height: "auto",
                  display: "block",
                }}
              />
            </div>
          ) : null}

          {/* Popped-out cropped Queue popover */}
          <div
            style={{
              position: "absolute",
              top: 392,
              left: 274,
              width: 1430,
              zIndex: 3,
              borderRadius: 28,
              overflow: "hidden",
              border: `2px solid ${styles.elevatedBorder}`,
              boxShadow: styles.elevatedShadow,
              backgroundColor: styles.windowSurfaceBg,
            }}
          >
            <Img
              src={primarySrc}
              style={{
                width: "100%",
                height: "auto",
                display: "block",
              }}
            />
          </div>

          {/* Right Copy Column */}
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              right: 112,
              width: 900,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "flex-start",
            }}
          >
            <EyebrowPill
              label={eyebrow}
              styles={styles}
              showAppIcon={showAppIcon}
              marginBottom={28}
            />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 90,
                lineHeight: 1.06,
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
                margin: "28px 0 0 0",
                fontSize: 35,
                lineHeight: 1.44,
                fontWeight: 500,
                color: styles.subtitleColor,
              }}
            >
              {subtitle}
            </p>

            <FeatureBadges
              badges={badges}
              styles={styles}
              align="left"
              marginTop={42}
              variantStyle="chip"
            />
          </div>
        </div>
      ) : null}

      {/* 6. Split-Left Focused Cropped Sheet (Slide 06 Batch Export) */}
      {layout === "sheet-split-left" ? (
        <div
          style={{
            position: "relative",
            zIndex: 1,
            width: "100%",
            height: "100%",
          }}
        >
          {/* Left Copy Column */}
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: 116,
              width: 900,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "flex-start",
            }}
          >
            <EyebrowPill
              label={eyebrow}
              styles={styles}
              showAppIcon={showAppIcon}
              marginBottom={28}
            />

            <h1
              style={{
                margin: 0,
                fontFamily: SPOKIO_THEME.displayFontFamily,
                fontSize: 88,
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
                margin: "28px 0 0 0",
                fontSize: 35,
                lineHeight: 1.44,
                fontWeight: 500,
                color: styles.subtitleColor,
              }}
            >
              {subtitle}
            </p>

            <FeatureBadges
              badges={badges}
              styles={styles}
              align="left"
              marginTop={42}
              variantStyle="chip"
            />
          </div>

          {/* Enlarged Cropped Export Sheet */}
          <div
            style={{
              position: "absolute",
              top: "50%",
              right: 108,
              width: 1656,
              transform: "translateY(-50%)",
              borderRadius: 30,
              overflow: "hidden",
              border: `2px solid ${styles.elevatedBorder}`,
              boxShadow: styles.elevatedShadow,
              backgroundColor: styles.windowSurfaceBg,
            }}
          >
            <Img
              src={primarySrc}
              style={{
                width: "100%",
                height: "auto",
                display: "block",
              }}
            />
          </div>
        </div>
      ) : null}
    </SpokioCanvas>
  );
};
