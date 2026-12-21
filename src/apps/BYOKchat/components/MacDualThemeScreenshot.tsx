import React from "react";
import { AbsoluteFill, Img } from "remotion";
import { resolveVariantAsset } from "../../../shared/assets";
import { useAppFonts } from "../../../shared/fonts";
import { ThumbnailBackground } from "../../../shared/ThumbnailBackground";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "../theme";
import type { MacVisualVariant } from "./MacScreenshot";

export type MacDualThemeScreenshotProps = {
  variant: MacVisualVariant;
  eyebrow: string;
  headline: string;
  subtitle: string;
  assetDir: string;
  leftLabel: string;
  leftImageFile: string;
  rightLabel: string;
  rightImageFile: string;
};

export const MacDualThemeScreenshot: React.FC<MacDualThemeScreenshotProps> = ({
  variant,
  eyebrow,
  headline,
  subtitle,
  assetDir,
  leftLabel,
  leftImageFile,
  rightLabel,
  rightImageFile,
}) => {
  useAppFonts(BYOKCHAT_FONTS);
  const { colors, fontFamily } = BYOKCHAT_THEME;

  const leftSrc = resolveVariantAsset(assetDir, leftImageFile, variant);
  const rightSrc = resolveVariantAsset(assetDir, rightImageFile, variant);

  const isLight = variant === "light";
  const isFancy = variant === "fancy";

  const canvasBackground = isLight
    ? `linear-gradient(155deg, ${colors.sunriseStart} 0%, ${colors.sunriseMid} 54%, ${colors.sunriseEnd} 100%)`
    : isFancy
      ? "linear-gradient(135deg, #16102B 0%, #241545 48%, #3B1849 82%, #241336 100%)"
      : colors.studioDark;

  const headlineColor = isLight ? colors.warmInk : "#FFFFFF";
  const subtitleColor = isLight
    ? colors.warmSecondary
    : isFancy
      ? "rgba(241, 245, 249, 0.84)"
      : "#94A3B8";

  const renderWindowCard = (
    src: string,
    label: string,
    pillStyle: React.CSSProperties,
    borderColor: string
  ) => (
    <div
      style={{
        width: 1280,
        display: "flex",
        flexDirection: "column",
        alignItems: "flex-start",
      }}
    >
      <div
        style={{
          marginBottom: 20,
          padding: "9px 22px",
          borderRadius: 999,
          fontSize: 23,
          fontWeight: 700,
          letterSpacing: 2,
          textTransform: "uppercase",
          ...pillStyle,
        }}
      >
        {label}
      </div>

      {isFancy ? (
        <div
          style={{
            boxSizing: "border-box",
            width: 1280,
            padding: 16,
            borderRadius: 34,
            background:
              "linear-gradient(145deg, rgba(255, 255, 255, 0.28) 0%, rgba(255, 255, 255, 0.08) 100%)",
            border: "2px solid rgba(255, 255, 255, 0.34)",
            boxShadow: "0 44px 120px rgba(6, 3, 20, 0.62)",
          }}
        >
          <div
            style={{
              width: "100%",
              borderRadius: 20,
              overflow: "hidden",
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
        </div>
      ) : (
        <div
          style={{
            width: 1280,
            borderRadius: 24,
            overflow: "hidden",
            border: `1.5px solid ${borderColor}`,
            boxShadow: isLight
              ? "0 38px 100px rgba(48, 25, 10, 0.20), 0 10px 28px rgba(48, 25, 10, 0.12)"
              : "0 40px 100px rgba(0, 0, 0, 0.55)",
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
      )}
    </div>
  );

  const useThumbnailBackdrop = !isLight;

  const content = (
    <>
      {/* Header */}
      <div
        style={{
          position: "relative",
          zIndex: 1,
          textAlign: "center",
          maxWidth: 2200,
        }}
      >
        <div
          style={{
            display: "inline-block",
            padding: "11px 28px",
            borderRadius: 999,
            border: isLight
              ? `2px solid ${colors.coral}45`
              : "1.5px solid rgba(255, 255, 255, 0.24)",
            backgroundColor: isLight
              ? `${colors.coral}14`
              : "rgba(255, 255, 255, 0.10)",
            color: isLight ? colors.coral : "#E2E8F0",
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
            color: headlineColor,
          }}
        >
          {headline}
        </h1>

        <p
          style={{
            margin: "20px auto 0 auto",
            fontSize: 36,
            lineHeight: 1.35,
            fontWeight: 500,
            color: subtitleColor,
            maxWidth: 1860,
          }}
        >
          {subtitle}
        </p>
      </div>

      {/* Side-by-side 1280x1040 Theme Windows */}
      <div
        style={{
          position: "relative",
          zIndex: 1,
          marginTop: 58,
          display: "flex",
          justifyContent: "center",
          gap: 96,
          width: "100%",
        }}
      >
        {renderWindowCard(
          leftSrc,
          leftLabel,
          isLight
            ? {
                backgroundColor: "rgba(79, 107, 255, 0.12)",
                border: "1.5px solid rgba(79, 107, 255, 0.32)",
                color: "#3730A3",
              }
            : {
                backgroundColor: "rgba(99, 102, 241, 0.22)",
                border: "1.5px solid rgba(129, 140, 248, 0.45)",
                color: "#C7D2FE",
              },
          isLight ? "rgba(33, 25, 21, 0.18)" : "rgba(255, 255, 255, 0.16)"
        )}

        {renderWindowCard(
          rightSrc,
          rightLabel,
          isLight
            ? {
                backgroundColor: "rgba(236, 72, 153, 0.12)",
                border: "1.5px solid rgba(236, 72, 153, 0.34)",
                color: "#9D174D",
              }
            : {
                backgroundColor: "rgba(236, 72, 153, 0.22)",
                border: "1.5px solid rgba(244, 114, 182, 0.50)",
                color: "#FBCFE8",
              },
          isLight ? "rgba(120, 74, 42, 0.18)" : "rgba(255, 255, 255, 0.24)"
        )}
      </div>
    </>
  );

  if (useThumbnailBackdrop) {
    return (
      <ThumbnailBackground
        glowA={colors.blossomPink}
        glowB={colors.byokBlue}
        style={{ fontFamily, color: headlineColor }}
      >
        <AbsoluteFill
          style={{
            boxSizing: "border-box",
            padding: "104px 112px 0 112px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
          }}
        >
          {content}
        </AbsoluteFill>
      </ThumbnailBackground>
    );
  }

  return (
    <AbsoluteFill
      style={{
        boxSizing: "border-box",
        background: canvasBackground,
        fontFamily,
        color: headlineColor,
        overflow: "hidden",
        padding: "104px 112px 0 112px",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
      }}
    >
      {/* Left cool indigo/blue halo behind Dark Themes window */}
      <div
        style={{
          position: "absolute",
          width: 1500,
          height: 1500,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(79, 107, 255, 0.20) 0%, transparent 68%)",
          bottom: -240,
          left: -120,
        }}
      />

      {/* Right warm Blossom rose halo behind Light Theme window */}
      <div
        style={{
          position: "absolute",
          width: 1500,
          height: 1500,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(236, 72, 153, 0.20) 0%, transparent 68%)",
          bottom: -240,
          right: -120,
        }}
      />

      {content}
    </AbsoluteFill>
  );
};
