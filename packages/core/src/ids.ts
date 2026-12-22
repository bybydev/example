import { SHOT_PRESETS } from "./catalog";
import type { Platform } from "./types";

export const DEFAULT_VARIANT = "default";

export function normalizeVariant(variant?: string): string {
  const trimmed = variant?.trim() ?? "";
  return trimmed.length > 0 ? trimmed : DEFAULT_VARIANT;
}

/**
 * Remotion requires <Still id>, <Composition id>, and <Folder name> to match /^[a-zA-Z0-9-]+$/.
 */
export function toRemotionId(value: string): string {
  const sanitized = value
    .replace(/[^a-zA-Z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
  return sanitized.length > 0 ? sanitized : "item";
}

export function formatSlideIndex(index: number): string {
  return String(index + 1).padStart(2, "0");
}

/** Canonical shot ID: "ios-shot-01", "ipad-shot-01", "mac-shot-01" */
export function buildCanonicalShotId(platform: Platform, index: number): string {
  const prefix = SHOT_PRESETS[platform].prefix;
  return `${prefix}-${formatSlideIndex(index)}`;
}

/**
 * Unique Remotion <Still id> inside an app's Root.tsx.
 * Active version + default variant uses the clean canonical ID ("ios-shot-01").
 * Other variants or archived versions append deterministic suffixes ("ios-shot-01-fancy", "ios-shot-01-v1-4").
 */
export function buildShotCompositionId(
  platform: Platform,
  version: string,
  index: number,
  variant: string,
  isActiveVersion: boolean
): string {
  const canonical = buildCanonicalShotId(platform, index);
  const resolvedVariant = normalizeVariant(variant);
  const parts = [canonical];
  if (!isActiveVersion) {
    parts.push(`v${version}`);
  }
  if (resolvedVariant !== DEFAULT_VARIANT) {
    parts.push(resolvedVariant);
  }
  return toRemotionId(parts.join("-"));
}

export function buildStandaloneStillId(id: string, variant?: string): string {
  const resolvedVariant = normalizeVariant(variant);
  if (resolvedVariant === DEFAULT_VARIANT) {
    return toRemotionId(id);
  }
  return toRemotionId(`${id}-${resolvedVariant}`);
}
