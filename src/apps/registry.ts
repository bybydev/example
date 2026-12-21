import type { ScreenshotTarget } from "../shared/types";
import { byokchatIOS14 } from "./BYOKchat/iOS/1.4";
import { byokchatIOS18Targets } from "./BYOKchat/iOS/1.8";
import { byokchatMacOS10Targets } from "./BYOKchat/macOS/1.0";
import { spokioMacOS114Targets } from "./Spokio/macOS/1.14";

/**
 * Central registry of every (App, Platform, Version, Variant) screenshot target.
 *
 * When adding a new app or version:
 * 1. Create src/apps/<App>/<Platform>/<Version>/index.ts exporting ScreenshotTarget(s).
 * 2. Import and add them to SCREENSHOT_TARGETS below.
 * 3. If adding a brand-new app name, add it to the `app` choices in .github/workflows/render.yml.
 */
export const SCREENSHOT_TARGETS: readonly ScreenshotTarget[] = [
  ...byokchatMacOS10Targets,
  byokchatIOS14,
  ...byokchatIOS18Targets,
  ...spokioMacOS114Targets,
];
