import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import {
  Background,
  type BackgroundProps,
  type Glow,
} from "../../../shared/Background";
import { useAppFonts } from "../../../shared/fonts";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "../theme";

export type IosBackgroundOptions = Omit<BackgroundProps, "panel" | "children">;

export type IosScreenshotProps = {
  eyebrow: string;
  headline: string;
  subtitle: string;
  badges: string[];
  accentColor: string;
  /** Optional path relative to public/, e.g. "apps/BYOKchat/iOS/1.4/01-hero.png" */
  screenshotImage?: string;
  mockModel: string;
  mockPrompt: string;
  mockReply: string;
  /**
   * Optional overrides for the shared Background (variant, glows, grid, base...).
   * Defaults to glows derived from `accentColor` + the brand indigo.
   */
  background?: IosBackgroundOptions;
};

export const IosScreenshot: React.FC<IosScreenshotProps> = ({
  eyebrow,
  headline,
  subtitle,
  badges,
  accentColor,
  screenshotImage,
  mockModel,
  mockPrompt,
  mockReply,
  background,
}) => {
  useAppFonts(BYOKCHAT_FONTS);
  const { colors, fontFamily, monoFamily } = BYOKCHAT_THEME;

  const accentGlows: readonly Glow[] = [
    [0.235, 0.066, 0.2, accentColor, 0.23],
    [0.803, 0.909, 0.19, colors.indigo, 0.19],
  ];
  const useAccentGlows = !background?.variant && !background?.glows;

  return (
    <Background
      {...(background ?? {})}
      glows={background?.glows ?? (useAccentGlows ? accentGlows : undefined)}
    >
      <AbsoluteFill
        style={{
          fontFamily,
          color: colors.textPrimary,
          padding: "130px 92px 0 92px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
        }}
      >
        {/* Marketing copy */}
        <div
        style={{
          position: "relative",
          zIndex: 1,
          textAlign: "center",
          width: "100%",
        }}
      >
        <div
          style={{
            display: "inline-block",
            padding: "14px 32px",
            borderRadius: 999,
            border: `2px solid ${accentColor}66`,
            backgroundColor: `${accentColor}1A`,
            color: accentColor,
            fontSize: 32,
            fontWeight: 700,
            letterSpacing: 3,
            textTransform: "uppercase",
            marginBottom: 38,
          }}
        >
          {eyebrow}
        </div>

        <h1
          style={{
            margin: 0,
            fontSize: 104,
            lineHeight: 1.08,
            fontWeight: 800,
            letterSpacing: -3,
          }}
        >
          {headline}
        </h1>

        <p
          style={{
            margin: "32px auto 0 auto",
            fontSize: 42,
            lineHeight: 1.38,
            color: colors.textSecondary,
            maxWidth: 1060,
          }}
        >
          {subtitle}
        </p>

        <div
          style={{
            display: "flex",
            justifyContent: "center",
            flexWrap: "wrap",
            gap: 18,
            marginTop: 42,
          }}
        >
          {badges.map((badge) => (
            <div
              key={badge}
              style={{
                padding: "14px 28px",
                borderRadius: 18,
                backgroundColor: colors.surface,
                border: `1.5px solid ${colors.border}`,
                fontSize: 30,
                fontWeight: 600,
              }}
            >
              {badge}
            </div>
          ))}
        </div>
      </div>

      {/* iPhone Device Bezel */}
      <div
        style={{
          position: "relative",
          zIndex: 1,
          width: 1060,
          flex: 1,
          marginTop: 90,
          padding: "28px 28px 0 28px",
          borderTopLeftRadius: 120,
          borderTopRightRadius: 120,
          backgroundColor: "#1E293B",
          border: "4px solid rgba(255, 255, 255, 0.22)",
          borderBottom: "none",
          boxShadow: "0 -24px 120px rgba(0, 0, 0, 0.65)",
          display: "flex",
          flexDirection: "column",
        }}
      >
        <div
          style={{
            position: "relative",
            flex: 1,
            borderTopLeftRadius: 96,
            borderTopRightRadius: 96,
            backgroundColor: colors.surface,
            overflow: "hidden",
            display: "flex",
            flexDirection: "column",
          }}
        >
          {/* Dynamic Island */}
          <div
            style={{
              position: "absolute",
              top: 28,
              left: "50%",
              transform: "translateX(-50%)",
              width: 260,
              height: 68,
              borderRadius: 999,
              backgroundColor: "#000000",
              zIndex: 2,
            }}
          />

          {screenshotImage ? (
            <Img
              src={staticFile(screenshotImage)}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                objectPosition: "top center",
              }}
            />
          ) : (
            <div
              style={{
                flex: 1,
                padding: "140px 56px 56px 56px",
                display: "flex",
                flexDirection: "column",
                gap: 36,
              }}
            >
              {/* App top bar */}
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  paddingBottom: 28,
                  borderBottom: `1.5px solid ${colors.border}`,
                }}
              >
                <div style={{ fontSize: 42, fontWeight: 800 }}>BYOKchat</div>
                <div
                  style={{
                    padding: "12px 24px",
                    borderRadius: 16,
                    backgroundColor: `${accentColor}22`,
                    color: accentColor,
                    fontFamily: monoFamily,
                    fontSize: 28,
                    fontWeight: 700,
                  }}
                >
                  {mockModel}
                </div>
              </div>

              {/* User message */}
              <div
                style={{
                  alignSelf: "flex-end",
                  maxWidth: "85%",
                  padding: "32px 38px",
                  borderRadius: 34,
                  backgroundColor: `${accentColor}26`,
                  border: `1.5px solid ${accentColor}55`,
                  fontSize: 38,
                  lineHeight: 1.45,
                }}
              >
                {mockPrompt}
              </div>

              {/* Assistant message */}
              <div
                style={{
                  alignSelf: "flex-start",
                  maxWidth: "92%",
                  padding: "38px 42px",
                  borderRadius: 34,
                  backgroundColor: colors.surfaceElevated,
                  border: `1.5px solid ${colors.border}`,
                  fontSize: 38,
                  lineHeight: 1.5,
                }}
              >
                <div
                  style={{
                    fontSize: 26,
                    fontFamily: monoFamily,
                    color: accentColor,
                    marginBottom: 18,
                    fontWeight: 700,
                  }}
                >
                  {mockModel} · Keychain Verified
                </div>
                {mockReply}
              </div>
            </div>
          )}
        </div>
      </div>
      </AbsoluteFill>
    </Background>
  );
};
