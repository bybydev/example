import React from "react";
import {
  AppIconStill,
  AppPreviewVideo,
  AppPromoRoot,
  createStandaloneStill,
  createVideoTarget,
  OgImageTemplate,
  SocialCardTemplate,
  YtThumbnailTemplate,
  type AppPromoConfig,
} from "@promo-kit/core";
import rawConfig from "../app.config.json";
import { spokioMacOS114Targets } from "./screenshots/macOS/1.14";
import { SPOKIO_FONTS, SPOKIO_THEME } from "./theme";

const config = rawConfig as unknown as AppPromoConfig;

const STANDALONE_STILLS = [
  createStandaloneStill({
    id: "icon",
    component: AppIconStill,
    props: {
      iconFile: SPOKIO_THEME.appIconFile,
      treatment: "ios",
      backgroundColor: "#1D1042",
    },
  }),
  createStandaloneStill({
    id: "icon-mac",
    component: AppIconStill,
    props: {
      iconFile: SPOKIO_THEME.appIconFile,
      treatment: "macos",
    },
  }),
  createStandaloneStill({
    id: "social-square",
    component: SocialCardTemplate,
    props: {
      appName: "Spokio",
      eyebrow: "macOS · 100% Offline",
      headline: "Turn Docs & Books Into Natural Audio.",
      subtitle: "185+ built-in voices and local voice cloning—zero cloud uploads.",
      iconFile: SPOKIO_THEME.appIconFile,
      primaryImage: "macOS/1.14/dark/01-library.png",
      accentColor: SPOKIO_THEME.colors.darkAccent,
      secondaryGlowColor: SPOKIO_THEME.colors.indigo,
      fonts: SPOKIO_FONTS,
      fontFamily: SPOKIO_THEME.displayFontFamily,
    },
  }),
  createStandaloneStill({
    id: "social-portrait",
    component: SocialCardTemplate,
    props: {
      appName: "Spokio",
      eyebrow: "On-Device AI Voices",
      headline: "185 Built-In Voices. Local Voice Cloning.",
      subtitle: "Turn EPUBs, PDFs, and web articles into chaptered M4B audiobooks.",
      iconFile: SPOKIO_THEME.appIconFile,
      primaryImage: "macOS/1.14/light/04-voices.png",
      accentColor: SPOKIO_THEME.colors.lightAccent,
      secondaryGlowColor: SPOKIO_THEME.colors.rose,
      fonts: SPOKIO_FONTS,
      fontFamily: SPOKIO_THEME.displayFontFamily,
    },
  }),
  createStandaloneStill({
    id: "social-wide",
    component: SocialCardTemplate,
    props: {
      appName: "Spokio",
      eyebrow: "Offline TTS Studio for Mac",
      headline: "Offline Text-to-Speech. Studio Quality.",
      subtitle: "Batch synthesis queue, PDF chapter studio, and one-click audiobook export.",
      iconFile: SPOKIO_THEME.appIconFile,
      primaryImage: "macOS/1.14/dark/02-projects.png",
      accentColor: SPOKIO_THEME.colors.darkAccent,
      secondaryGlowColor: SPOKIO_THEME.colors.orchid,
      fonts: SPOKIO_FONTS,
      fontFamily: SPOKIO_THEME.displayFontFamily,
    },
  }),
  createStandaloneStill({
    id: "og-image",
    component: OgImageTemplate,
    props: {
      appName: "Spokio",
      platformBadge: "macOS",
      headline: "Offline Text-to-Speech for Mac.",
      subtitle: "Turn text, PDFs, EPUBs, and books into natural audio—100% on-device.",
      iconFile: SPOKIO_THEME.appIconFile,
      previewImage: "macOS/1.14/dark/01-library.png",
      accentColor: SPOKIO_THEME.colors.darkAccent,
      secondaryGlowColor: SPOKIO_THEME.colors.indigo,
      fonts: SPOKIO_FONTS,
      fontFamily: SPOKIO_THEME.displayFontFamily,
    },
  }),
  createStandaloneStill({
    id: "yt-thumbnail",
    component: YtThumbnailTemplate,
    props: {
      appName: "Spokio",
      badge: "100% Offline",
      headlineLines: ["OFFLINE AI", "VOICES ON MAC."] as const,
      iconFile: SPOKIO_THEME.appIconFile,
      previewImage: "macOS/1.14/dark/01-library.png",
      accentColor: SPOKIO_THEME.colors.darkAccent,
      secondaryGlowColor: SPOKIO_THEME.colors.rose,
      fonts: SPOKIO_FONTS,
      fontFamily: SPOKIO_THEME.displayFontFamily,
    },
  }),
];

const VIDEOS = [
  createVideoTarget({
    id: "mac-preview",
    component: AppPreviewVideo,
    durationInFrames: 24 * 30,
    fps: 30,
    formats: ["landscape"],
    props: {
      recordingFile: config.videos["mac-preview"]?.recordingFile,
      placeholderTitle: "Spokio macOS App Preview (15–30s real Mac recording)",
      accentColor: SPOKIO_THEME.colors.darkAccent,
    },
  }),
];

export const RemotionRoot: React.FC = () => (
  <AppPromoRoot
    config={config}
    screenshots={[...spokioMacOS114Targets]}
    stills={STANDALONE_STILLS}
    videos={VIDEOS}
  />
);
