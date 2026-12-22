export type AssetKind = "still" | "video";

export type AssetCategory =
  | "icons"
  | "app-store-ios"
  | "app-store-ipad"
  | "app-store-macos"
  | "promo"
  | "social"
  | "web"
  | "youtube";

export type StillAssetId =
  | "icon"
  | "icon-mac"
  | "social-square"
  | "social-portrait"
  | "social-wide"
  | "og-image"
  | "yt-thumbnail";

export type VideoAssetId =
  | "ios-preview"
  | "mac-preview"
  | "promo-vertical"
  | "demo-wide";

export type AssetSpec = {
  id: string;
  category: AssetCategory;
  kind: AssetKind;
  width: number;
  height: number;
  format: "png" | "mp4";
  /** App Store PNGs must not contain an alpha channel */
  disallowAlpha?: boolean;
  /** Maximum file size in bytes (e.g. YouTube thumbnail < 2 MB) */
  maxBytes?: number;
  /** Video duration bounds in seconds */
  minSeconds?: number;
  maxSeconds?: number;
  /** Required FPS for videos */
  fps?: number;
  /** Whether an AAC audio stream is strictly required (App Store Previews) */
  requireAudio?: boolean;
  /** Subdirectory inside launch kit zip */
  outputDir: string;
};

export const YOUTUBE_THUMBNAIL_MAX_BYTES = 2 * 1024 * 1024; // 2 MiB

export const SHOT_PRESETS = {
  iOS: {
    category: "app-store-ios" as const,
    prefix: "ios-shot",
    width: 1320,
    height: 2868,
    disallowAlpha: true,
    outputDir: "app-store/ios",
  },
  iPadOS: {
    category: "app-store-ipad" as const,
    prefix: "ipad-shot",
    width: 2064,
    height: 2752,
    disallowAlpha: true,
    outputDir: "app-store/ipad",
  },
  macOS: {
    category: "app-store-macos" as const,
    prefix: "mac-shot",
    width: 2880,
    height: 1800,
    disallowAlpha: true,
    outputDir: "app-store/macos",
  },
} as const;

export const CANONICAL_ASSETS: Record<StillAssetId | VideoAssetId, AssetSpec> = {
  icon: {
    id: "icon",
    category: "icons",
    kind: "still",
    width: 1024,
    height: 1024,
    format: "png",
    disallowAlpha: true,
    outputDir: "icons",
  },
  "icon-mac": {
    id: "icon-mac",
    category: "icons",
    kind: "still",
    width: 1024,
    height: 1024,
    format: "png",
    disallowAlpha: false,
    outputDir: "icons",
  },
  "ios-preview": {
    id: "ios-preview",
    category: "app-store-ios",
    kind: "video",
    width: 886,
    height: 1920,
    format: "mp4",
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
    outputDir: "app-store/ios",
  },
  "mac-preview": {
    id: "mac-preview",
    category: "app-store-macos",
    kind: "video",
    width: 1920,
    height: 1080,
    format: "mp4",
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
    outputDir: "app-store/macos",
  },
  "promo-vertical": {
    id: "promo-vertical",
    category: "promo",
    kind: "video",
    width: 1080,
    height: 1920,
    format: "mp4",
    fps: 30,
    minSeconds: 10,
    maxSeconds: 90,
    requireAudio: false,
    outputDir: "promo",
  },
  "demo-wide": {
    id: "demo-wide",
    category: "promo",
    kind: "video",
    width: 1920,
    height: 1080,
    format: "mp4",
    fps: 30,
    minSeconds: 15,
    maxSeconds: 120,
    requireAudio: false,
    outputDir: "promo",
  },
  "social-square": {
    id: "social-square",
    category: "social",
    kind: "still",
    width: 1080,
    height: 1080,
    format: "png",
    outputDir: "social",
  },
  "social-portrait": {
    id: "social-portrait",
    category: "social",
    kind: "still",
    width: 1080,
    height: 1350,
    format: "png",
    outputDir: "social",
  },
  "social-wide": {
    id: "social-wide",
    category: "social",
    kind: "still",
    width: 1600,
    height: 900,
    format: "png",
    outputDir: "social",
  },
  "og-image": {
    id: "og-image",
    category: "web",
    kind: "still",
    width: 1200,
    height: 630,
    format: "png",
    outputDir: "web",
  },
  "yt-thumbnail": {
    id: "yt-thumbnail",
    category: "youtube",
    kind: "still",
    width: 1280,
    height: 720,
    format: "png",
    maxBytes: YOUTUBE_THUMBNAIL_MAX_BYTES,
    outputDir: "youtube",
  },
};
