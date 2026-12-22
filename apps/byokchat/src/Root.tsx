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
import { byokchatIOS14 } from "./screenshots/iOS/1.4";
import { byokchatIOS18Targets } from "./screenshots/iOS/1.8";
import { byokchatMacOS10Targets } from "./screenshots/macOS/1.0";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "./theme";
import { ByokIos18PromoVideo } from "./videos/ios18/Video";
import { PROMO_FPS, PROMO_TOTAL_FRAMES } from "./videos/ios18/theme";
import { Video as ByokPromoVideo } from "./videos/promo/Video";
import { timeline as promoTimeline } from "./videos/promo/timeline";

const config = rawConfig as unknown as AppPromoConfig;

const STANDALONE_STILLS = [
  createStandaloneStill({
    id: "icon",
    component: AppIconStill,
    props: {
      iconFile: "shared/icon.png",
      treatment: "ios",
      backgroundColor: "#0A1426",
    },
  }),
  createStandaloneStill({
    id: "icon-mac",
    component: AppIconStill,
    props: {
      iconFile: "shared/icon.png",
      treatment: "macos",
    },
  }),
  createStandaloneStill({
    id: "social-square",
    component: SocialCardTemplate,
    props: {
      appName: "BYOKchat",
      eyebrow: "iPhone & Mac",
      headline: "Your AI. Your Keys.",
      subtitle: "Chat directly with OpenAI, Claude, Gemini, DeepSeek & local models.",
      iconFile: "shared/icon.png",
      primaryImage: "macOS/1.0/01-chat-main.png",
      accentColor: BYOKCHAT_THEME.colors.byokBlue,
      secondaryGlowColor: BYOKCHAT_THEME.colors.coral,
      fonts: BYOKCHAT_FONTS,
      fontFamily: BYOKCHAT_THEME.fontFamily,
    },
  }),
  createStandaloneStill({
    id: "social-portrait",
    component: SocialCardTemplate,
    props: {
      appName: "BYOKchat",
      eyebrow: "Native iOS & macOS",
      headline: "All your AI models in one app.",
      subtitle: "Apple Keychain security, MCP tools, projects & live token cost tracking.",
      iconFile: "shared/icon.png",
      primaryImage: "iOS/1.8/01-chat-hero.png",
      accentColor: "#B783F2",
      secondaryGlowColor: BYOKCHAT_THEME.colors.byokBlue,
      fonts: BYOKCHAT_FONTS,
      fontFamily: BYOKCHAT_THEME.fontFamily,
    },
  }),
  createStandaloneStill({
    id: "social-wide",
    component: SocialCardTemplate,
    props: {
      appName: "BYOKchat",
      eyebrow: "iPhone & Mac",
      headline: "Native AI Workspace. Zero Subscriptions.",
      subtitle: "Bring your own API keys across cloud and local models with MCP tools.",
      iconFile: "shared/icon.png",
      primaryImage: "macOS/1.0/01-chat-main.png",
      secondaryImage: "iOS/1.8/01-chat-hero.png",
      accentColor: BYOKCHAT_THEME.colors.coral,
      secondaryGlowColor: BYOKCHAT_THEME.colors.byokBlue,
      fonts: BYOKCHAT_FONTS,
      fontFamily: BYOKCHAT_THEME.fontFamily,
    },
  }),
  createStandaloneStill({
    id: "og-image",
    component: OgImageTemplate,
    props: {
      appName: "BYOKchat",
      platformBadge: "iPhone & Mac",
      headline: "Your AI. Your Own Keys.",
      subtitle: "Fast native chat with Claude, GPT, Gemini, DeepSeek, Ollama, and MCP tools.",
      iconFile: "shared/icon.png",
      previewImage: "macOS/1.0/01-chat-main.png",
      accentColor: BYOKCHAT_THEME.colors.byokBlue,
      secondaryGlowColor: BYOKCHAT_THEME.colors.coral,
      fonts: BYOKCHAT_FONTS,
      fontFamily: BYOKCHAT_THEME.fontFamily,
    },
  }),
  createStandaloneStill({
    id: "yt-thumbnail",
    component: YtThumbnailTemplate,
    props: {
      appName: "BYOKchat",
      badge: "iPhone + Mac",
      headlineLines: ["ONE AI APP.", "YOUR OWN KEYS."] as const,
      iconFile: "shared/icon.png",
      previewImage: "macOS/1.0/01-chat-main.png",
      accentColor: BYOKCHAT_THEME.colors.coral,
      secondaryGlowColor: BYOKCHAT_THEME.colors.byokBlue,
      fonts: BYOKCHAT_FONTS,
      fontFamily: BYOKCHAT_THEME.fontFamily,
    },
  }),
];

const VIDEOS = [
  createVideoTarget({
    id: "ios-1-8-promo",
    component: ByokIos18PromoVideo,
    durationInFrames: PROMO_TOTAL_FRAMES,
    fps: PROMO_FPS,
    formats: ["portrait", "landscape", "square"],
  }),
  createVideoTarget({
    id: "promo",
    component: ByokPromoVideo,
    durationInFrames: promoTimeline.totalFrames,
    fps: promoTimeline.fps,
    formats: ["portrait", "landscape", "square"],
    props: { showCaptions: true },
    srtFile: "content/promo/subtitles.srt",
  }),
  createVideoTarget({
    id: "ios-preview",
    component: AppPreviewVideo,
    durationInFrames: 24 * 30,
    fps: 30,
    formats: ["portrait"],
    props: {
      recordingFile: config.videos["ios-preview"]?.recordingFile,
      placeholderTitle: "BYOKchat iOS App Preview (15–30s real iPhone recording)",
      accentColor: BYOKCHAT_THEME.colors.byokBlue,
    },
  }),
  createVideoTarget({
    id: "mac-preview",
    component: AppPreviewVideo,
    durationInFrames: 24 * 30,
    fps: 30,
    formats: ["landscape"],
    props: {
      recordingFile: config.videos["mac-preview"]?.recordingFile,
      placeholderTitle: "BYOKchat macOS App Preview (15–30s real Mac recording)",
      accentColor: BYOKCHAT_THEME.colors.coral,
    },
  }),
];

export const RemotionRoot: React.FC = () => (
  <AppPromoRoot
    config={config}
    screenshots={[...byokchatMacOS10Targets, byokchatIOS14, ...byokchatIOS18Targets]}
    stills={STANDALONE_STILLS}
    videos={VIDEOS}
  />
);
