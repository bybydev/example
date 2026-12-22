import { SHOT_PRESETS } from "./catalog";
import type { CanvasSize, Platform } from "./types";

/**
 * Default App Store / iPadOS / Mac App Store screenshot resolution per platform.
 * - iOS:    6.9" iPhone display (1320 x 2868)
 * - iPadOS: 13" iPad Pro display (2064 x 2752)
 * - macOS:  16:10 Retina Mac App Store display (2880 x 1800)
 */
export const PLATFORM_DEFAULT_SIZE: Record<Platform, CanvasSize> = {
  iOS: { width: SHOT_PRESETS.iOS.width, height: SHOT_PRESETS.iOS.height },
  iPadOS: {
    width: SHOT_PRESETS.iPadOS.width,
    height: SHOT_PRESETS.iPadOS.height,
  },
  macOS: { width: SHOT_PRESETS.macOS.width, height: SHOT_PRESETS.macOS.height },
};
