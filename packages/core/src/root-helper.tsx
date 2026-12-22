import React from "react";
import { Composition, Folder, Still } from "remotion";
import { CANONICAL_ASSETS, SHOT_PRESETS, type VideoAssetId } from "./catalog";
import {
  buildCanonicalShotId,
  buildShotCompositionId,
  buildStandaloneStillId,
  DEFAULT_VARIANT,
  normalizeVariant,
  toRemotionId,
} from "./ids";
import { PLATFORM_DEFAULT_SIZE } from "./presets";
import type {
  AnyStandaloneStillTarget,
  AppPromoConfig,
  Platform,
  PromoAssetMeta,
  ScreenshotTarget,
} from "./types";

export type RegisteredVideoTarget<P extends Record<string, unknown> = Record<string, unknown>> = {
  id: VideoAssetId;
  component: React.ComponentType<P>;
  durationInFrames: number;
  fps?: number;
  width?: number;
  height?: number;
  props?: P;
  variant?: string;
  srtFile?: string;
};

export type AnyRegisteredVideoTarget = {
  id: VideoAssetId;
  component: React.ComponentType<Record<string, unknown>>;
  durationInFrames: number;
  fps?: number;
  width?: number;
  height?: number;
  props?: Record<string, unknown>;
  variant?: string;
  srtFile?: string;
};

export function createVideoTarget<P extends Record<string, unknown>>(
  video: RegisteredVideoTarget<P>
): AnyRegisteredVideoTarget {
  return {
    ...video,
    component: video.component as React.ComponentType<Record<string, unknown>>,
    props: video.props,
  };
}

export type AppPromoRootProps = {
  config: AppPromoConfig;
  screenshots: readonly ScreenshotTarget[];
  stills: readonly AnyStandaloneStillTarget[];
  videos?: readonly AnyRegisteredVideoTarget[];
};

function groupScreenshots(targets: readonly ScreenshotTarget[]) {
  const byPlatform = new Map<Platform, Map<string, ScreenshotTarget[]>>();
  for (const target of targets) {
    let byVersion = byPlatform.get(target.platform);
    if (!byVersion) {
      byVersion = new Map();
      byPlatform.set(target.platform, byVersion);
    }
    let list = byVersion.get(target.version);
    if (!list) {
      list = [];
      byVersion.set(target.version, list);
    }
    list.push(target);
  }
  return byPlatform;
}

/**
 * Shared Root composer for any app workspace.
 * Organizes Remotion Studio <Folder>s cleanly and attaches `_promoMeta` to every
 * <Still> and <Composition> so @promo-kit/cli can filter, render, verify, and package them.
 */
export const AppPromoRoot: React.FC<AppPromoRootProps> = ({
  config,
  screenshots,
  stills,
  videos = [],
}) => {
  const groupedScreenshots = groupScreenshots(screenshots);

  const iconStills = stills.filter((s) => CANONICAL_ASSETS[s.id].category === "icons");
  const marketingStills = stills.filter((s) => CANONICAL_ASSETS[s.id].category !== "icons");

  const renderShotTarget = (target: ScreenshotTarget, isActiveVersion: boolean) => {
    const resolvedVariant = normalizeVariant(target.variant);
    const defaultSize = target.size ?? PLATFORM_DEFAULT_SIZE[target.platform];
    const preset = SHOT_PRESETS[target.platform];

    return target.slides.map((slide, index) => {
      const canonicalId = buildCanonicalShotId(target.platform, index);
      const compId = buildShotCompositionId(
        target.platform,
        target.version,
        index,
        resolvedVariant,
        isActiveVersion
      );
      const meta: PromoAssetMeta = {
        app: config.slug,
        assetId: canonicalId,
        canonicalFileName: canonicalId,
        category: preset.category,
        kind: "still",
        platform: target.platform,
        version: target.version,
        variant: resolvedVariant,
        index,
        slug: slide.slug,
        disallowAlpha: preset.disallowAlpha,
        outputDir: preset.outputDir,
      };

      return (
        <Still
          key={compId}
          id={compId}
          component={slide.component}
          width={slide.width ?? defaultSize.width}
          height={slide.height ?? defaultSize.height}
          defaultProps={{
            ...slide.props,
            _promoMeta: meta,
          }}
        />
      );
    });
  };

  const renderStandaloneStill = (still: AnyStandaloneStillTarget) => {
    const spec = CANONICAL_ASSETS[still.id];
    const resolvedVariant = normalizeVariant(still.variant);
    const compId = buildStandaloneStillId(still.id, resolvedVariant);
    const meta: PromoAssetMeta = {
      app: config.slug,
      assetId: still.id,
      canonicalFileName: still.id,
      category: spec.category,
      kind: "still",
      variant: resolvedVariant,
      disallowAlpha: spec.disallowAlpha,
      maxBytes: spec.maxBytes,
      outputDir: spec.outputDir,
    };

    return (
      <Still
        key={compId}
        id={compId}
        component={still.component}
        width={spec.width}
        height={spec.height}
        defaultProps={{
          ...still.props,
          _promoMeta: meta,
        }}
      />
    );
  };

  const enabledVideos = videos.filter((video) => config.videos[video.id]?.enabled !== false);

  return (
    <>
      {iconStills.length > 0 ? (
        <Folder name="Icons">{iconStills.map(renderStandaloneStill)}</Folder>
      ) : null}

      {Array.from(groupedScreenshots.entries()).map(([platform, versions]) => (
        <Folder key={platform} name={toRemotionId(`AppStore-${platform}`)}>
          {Array.from(versions.entries()).map(([version, targets]) => {
            const isActiveVersion = config.activeVersion[platform] === version;
            const versionFolder = version.startsWith("v")
              ? toRemotionId(version)
              : toRemotionId(`v-${version}`);
            const hasOnlyDefault =
              targets.length === 1 &&
              normalizeVariant(targets[0].variant) === DEFAULT_VARIANT;

            return (
              <Folder key={`${platform}-${version}`} name={versionFolder}>
                {hasOnlyDefault
                  ? renderShotTarget(targets[0], isActiveVersion)
                  : targets.map((target) => {
                      const resolvedVariant = normalizeVariant(target.variant);
                      return (
                        <Folder
                          key={`${platform}-${version}-${resolvedVariant}`}
                          name={toRemotionId(resolvedVariant)}
                        >
                          {renderShotTarget(target, isActiveVersion)}
                        </Folder>
                      );
                    })}
              </Folder>
            );
          })}
        </Folder>
      ))}

      {marketingStills.length > 0 ? (
        <Folder name="Marketing">{marketingStills.map(renderStandaloneStill)}</Folder>
      ) : null}

      {enabledVideos.length > 0 ? (
        <Folder name="Videos">
          {enabledVideos.map((video) => {
            const spec = CANONICAL_ASSETS[video.id];
            const resolvedVariant = normalizeVariant(video.variant);
            const meta: PromoAssetMeta = {
              app: config.slug,
              assetId: video.id,
              canonicalFileName: video.id,
              category: spec.category,
              kind: "video",
              platform:
                video.id === "ios-preview"
                  ? "iOS"
                  : video.id === "mac-preview"
                    ? "macOS"
                    : undefined,
              variant: resolvedVariant,
              outputDir: spec.outputDir,
              srtFile: video.srtFile,
            };

            return (
              <Composition
                key={video.id}
                id={video.id}
                component={video.component}
                durationInFrames={Math.max(1, video.durationInFrames)}
                fps={video.fps ?? spec.fps ?? 30}
                width={video.width ?? spec.width}
                height={video.height ?? spec.height}
                defaultProps={{
                  ...(video.props ?? {}),
                  _promoMeta: meta,
                }}
              />
            );
          })}
        </Folder>
      ) : null}
    </>
  );
};
