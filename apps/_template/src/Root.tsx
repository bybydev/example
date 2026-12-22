import React from "react";
import {
  AppPromoRoot,
  createSlide,
  createStandaloneStill,
  OgImageTemplate,
  SHARED_FONTS,
  SHARED_FONT_FAMILIES,
  SocialCardTemplate,
  ThumbnailBackground,
  useAppFonts,
  YtThumbnailTemplate,
  type AppPromoConfig,
  type ScreenshotTarget,
} from "@promo-kit/core";
import rawConfig from "../app.config.json";

const config = rawConfig as unknown as AppPromoConfig;

type PlaceholderShotProps = {
  eyebrow: string;
  headline: string;
  subtitle: string;
};

const PlaceholderShot: React.FC<PlaceholderShotProps> = ({
  eyebrow,
  headline,
  subtitle,
}) => {
  useAppFonts(SHARED_FONTS);
  return (
    <ThumbnailBackground
      glowA="#4F6BFF"
      glowB="#38BDF8"
      style={{ fontFamily: SHARED_FONT_FAMILIES.sans, color: "#F8FAFC" }}
    >
      <div
        style={{
          width: "100%",
          height: "100%",
          padding: 120,
          boxSizing: "border-box",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          textAlign: "center",
          gap: 28,
        }}
      >
        <div
          style={{
            padding: "12px 28px",
            borderRadius: 999,
            border: "2px solid rgba(79, 107, 255, 0.55)",
            backgroundColor: "rgba(79, 107, 255, 0.18)",
            fontSize: 28,
            fontWeight: 700,
            letterSpacing: 2,
            textTransform: "uppercase",
          }}
        >
          {eyebrow}
        </div>
        <h1 style={{ margin: 0, fontSize: 104, fontWeight: 800, letterSpacing: -3 }}>
          {headline}
        </h1>
        <p style={{ margin: 0, fontSize: 38, color: "#CBD5E1", maxWidth: 1100 }}>
          {subtitle}
        </p>
      </div>
    </ThumbnailBackground>
  );
};

const SCREENSHOTS: readonly ScreenshotTarget[] = [
  {
    app: config.displayName,
    platform: "iOS",
    version: "1.0",
    slides: [
      createSlide({
        slug: "hero",
        component: PlaceholderShot,
        props: {
          eyebrow: `${config.displayName} for iOS`,
          headline: "Hero Feature Headline.",
          subtitle: config.tagline,
        },
      }),
    ],
  },
  {
    app: config.displayName,
    platform: "macOS",
    version: "1.0",
    slides: [
      createSlide({
        slug: "hero",
        component: PlaceholderShot,
        props: {
          eyebrow: `${config.displayName} for macOS`,
          headline: "Clean Desktop Workspace.",
          subtitle: config.tagline,
        },
      }),
    ],
  },
];

const STANDALONE_STILLS = [
  createStandaloneStill({
    id: "social-square",
    component: SocialCardTemplate,
    props: {
      appName: config.displayName,
      eyebrow: "iPhone & Mac",
      headline: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "og-image",
    component: OgImageTemplate,
    props: {
      appName: config.displayName,
      platformBadge: "iPhone & Mac",
      headline: config.displayName,
      subtitle: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "yt-thumbnail",
    component: YtThumbnailTemplate,
    props: {
      appName: config.displayName,
      badge: "New",
      headlineLines: ["INTRODUCING", config.displayName.toUpperCase()] as const,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
];

export const RemotionRoot: React.FC = () => (
  <AppPromoRoot
    config={config}
    screenshots={SCREENSHOTS}
    stills={STANDALONE_STILLS}
  />
);
