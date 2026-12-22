import React from "react";
import {
  AppIconStill,
  AppPreviewVideo,
  AppPromoRoot,
  createStandaloneStill,
  createVideoTarget,
  type AppPromoConfig,
} from "@promo-kit/core";
import rawConfig from "../app.config.json";
import { byokchatIOS14 } from "./screenshots/iOS/1.4";
import { byokchatIOS18Targets } from "./screenshots/iOS/1.8";
import { byokchatMacOS10Targets } from "./screenshots/macOS/1.0";
import {
  ByokOgImageStill,
  ByokSocialPortraitStill,
  ByokSocialSquareStill,
  ByokSocialWideStill,
  ByokYtThumbnailStill,
} from "./stills/ByokMarketingStills";
import { BYOKCHAT_THEME } from "./theme";
import { ByokIos18PromoVideo } from "./videos/ios18/Video";
import { PROMO_FPS, PROMO_TOTAL_FRAMES } from "./videos/ios18/theme";
import { ByokIos18PromoV2Video } from "./videos/ios18v2/Video";
import { V2_FPS, V2_TOTAL_FRAMES } from "./videos/ios18v2/theme";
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
      backgroundColor: "#130E1B",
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
    component: ByokSocialSquareStill,
    props: {},
  }),
  createStandaloneStill({
    id: "social-portrait",
    component: ByokSocialPortraitStill,
    props: {},
  }),
  createStandaloneStill({
    id: "social-wide",
    component: ByokSocialWideStill,
    props: {},
  }),
  createStandaloneStill({
    id: "og-image",
    component: ByokOgImageStill,
    props: {},
  }),
  createStandaloneStill({
    id: "yt-thumbnail",
    component: ByokYtThumbnailStill,
    props: {},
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
    id: "ios-1-8-promo-v2",
    component: ByokIos18PromoV2Video,
    durationInFrames: V2_TOTAL_FRAMES,
    fps: V2_FPS,
    formats: ["landscape"],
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
