import type React from "react";
import type {
  AssetCategory,
  StillAssetId,
  VideoAssetId,
  VideoFormat,
} from "./catalog";

export type Platform = "iOS" | "iPadOS" | "macOS";

export type CanvasSize = {
  width: number;
  height: number;
};

export type FontSpec = {
  /** CSS font-family name used in styles */
  family: string;
  /** Path relative to public/, e.g. "fonts/PlusJakartaSans-Variable-latin.woff2" or "_shared/fonts/Inter-Variable.woff2" */
  file: string;
  /** Single weight (e.g. 700) or variable weight range (e.g. "200 800") */
  weight?: string | number;
  style?: "normal" | "italic" | "oblique";
  /** Optional unicode-range subset descriptor for multi-subset WOFF2 fonts */
  unicodeRange?: string;
};

/** Metadata attached to every registered <Still> or <Composition> for CLI discovery & verification */
export type PromoAssetMeta = {
  app: string;
  assetId: string;
  canonicalFileName: string;
  category: AssetCategory;
  kind: "still" | "video";
  platform?: Platform;
  version?: string;
  variant: string;
  videoFormat?: VideoFormat;
  index?: number;
  slug?: string;
  disallowAlpha?: boolean;
  maxBytes?: number;
  outputDir: string;
  /** Optional subtitle file relative to app root */
  srtFile?: string;
};

export type SlideDefinition<P extends Record<string, unknown>> = {
  /** URL/filename-safe slide identifier, e.g. "hero", "providers" */
  slug: string;
  component: React.ComponentType<P>;
  props: P;
  /** Optional per-slide override; defaults to platform canvas size */
  width?: number;
  height?: number;
};

export type AnySlideDefinition = {
  slug: string;
  component: React.ComponentType<Record<string, unknown>>;
  props: Record<string, unknown>;
  width?: number;
  height?: number;
};

export type ScreenshotTarget = {
  app: string;
  platform: Platform;
  version: string;
  /** Optional visual variant name (e.g. "light", "dark", "fancy"); defaults to "default" */
  variant?: string;
  /** Optional target-level override; defaults to platform canvas size */
  size?: CanvasSize;
  slides: readonly AnySlideDefinition[];
};

export type StandaloneStillTarget<P extends Record<string, unknown> = Record<string, unknown>> = {
  id: StillAssetId;
  variant?: string;
  component: React.ComponentType<P>;
  props: P;
};

export type AnyStandaloneStillTarget = {
  id: StillAssetId;
  variant?: string;
  component: React.ComponentType<Record<string, unknown>>;
  props: Record<string, unknown>;
};

export function createStandaloneStill<P extends Record<string, unknown>>(
  still: StandaloneStillTarget<P>
): AnyStandaloneStillTarget {
  return {
    id: still.id,
    variant: still.variant,
    component: still.component as React.ComponentType<Record<string, unknown>>,
    props: still.props,
  };
}

export type VideoAssetConfig = {
  enabled: boolean;
  /** Supported standard formats for this video ("portrait", "landscape", "square") */
  formats: readonly VideoFormat[];
  /** Optional timeline content directory relative to app root */
  timelineDir?: string;
  /** Optional recording file relative to app public/ */
  recordingFile?: string;
};

export type AppPromoConfig = {
  /** Workspace folder & CLI slug (lowercase, e.g. "byokchat", "spokio") */
  slug: string;
  displayName: string;
  tagline: string;
  activeVersion: Partial<Record<Platform, string>>;
  versions: Partial<Record<Platform, readonly string[]>>;
  platforms: {
    iOS: boolean;
    iPadOS: boolean;
    macOS: boolean;
  };
  variants: Partial<Record<Platform | "marketing", readonly string[]>>;
  stills: {
    icons?: readonly ("icon" | "icon-mac")[];
    social?: readonly ("social-square" | "social-portrait" | "social-wide")[];
    web?: readonly ("og-image")[];
    youtube?: readonly ("yt-thumbnail")[];
  };
  videos: Record<VideoAssetId, VideoAssetConfig>;
};

export function createSlide<P extends Record<string, unknown>>(
  slide: SlideDefinition<P>
): AnySlideDefinition {
  return {
    slug: slide.slug,
    component: slide.component as React.ComponentType<Record<string, unknown>>,
    props: slide.props,
    width: slide.width,
    height: slide.height,
  };
}
