export type AssetKind = "still" | "video";

export type VideoFormat = "portrait" | "landscape" | "square";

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

/** Any lowercase hyphenated video slug (e.g. "promo", "demo", "youtube", "shorts", "ios-preview", "mac-preview"). */
export type VideoAssetId = string;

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
  /** Subdirectory inside release zip */
  outputDir: string;
};

export const YOUTUBE_THUMBNAIL_MAX_BYTES = 2 * 1024 * 1024; // 2 MiB

/** Standard video canvas dimensions per format (never entered manually). */
export const VIDEO_FORMAT_SIZES: Record<
  VideoFormat,
  { width: number; height: number }
> = {
  portrait: { width: 1080, height: 1920 },
  landscape: { width: 1920, height: 1080 },
  square: { width: 1080, height: 1080 },
};

/** App Store Preview special dimensions (Apple App Store Connect requirement). */
export const APP_PREVIEW_VIDEO_SPECS = {
  "ios-preview": {
    width: 886,
    height: 1920,
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
    category: "app-store-ios" as const,
    outputDir: "app-store/ios",
  },
  "mac-preview": {
    width: 1920,
    height: 1080,
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
    category: "app-store-macos" as const,
    outputDir: "app-store/macos",
  },
} as const;

export function resolveVideoCanvasSize(
  videoId: string,
  format: VideoFormat
): { width: number; height: number } {
  if (videoId === "ios-preview") {
    return {
      width: APP_PREVIEW_VIDEO_SPECS["ios-preview"].width,
      height: APP_PREVIEW_VIDEO_SPECS["ios-preview"].height,
    };
  }
  if (videoId === "mac-preview") {
    return {
      width: APP_PREVIEW_VIDEO_SPECS["mac-preview"].width,
      height: APP_PREVIEW_VIDEO_SPECS["mac-preview"].height,
    };
  }
  return VIDEO_FORMAT_SIZES[format];
}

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

export const CANONICAL_ASSETS: Record<StillAssetId, AssetSpec> = {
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
