import { createSlide, type ScreenshotTarget } from "@promo-kit/core";
import { MacDualThemeScreenshot } from "../../../components/MacDualThemeScreenshot";
import {
  MacScreenshot,
  type MacVisualVariant,
} from "../../../components/MacScreenshot";
import { BYOKCHAT_THEME } from "../../../theme";

const ASSET_DIR = "macOS/1.0";

export const BYOKCHAT_MACOS_10_VARIANTS: readonly MacVisualVariant[] = [
  "light",
  "dark",
  "fancy",
];

/**
 * Builds the 5 Mac App Store screenshots for BYOKchat macOS 1.0 under a given visual variant.
 * Any raw capture placed at public/apps/BYOKchat/macOS/1.0/<variant>/<file>.png
 * automatically overrides the default capture in public/apps/BYOKchat/macOS/1.0/<file>.png.
 */
export function buildByokchatMacOS10Target(
  variant: MacVisualVariant
): ScreenshotTarget {
  return {
    app: "BYOKchat",
    platform: "macOS",
    version: "1.0",
    variant,
    slides: [
      createSlide({
        slug: "hero",
        component: MacScreenshot,
        props: {
          layout: "centered",
          variant,
          eyebrow: "BYOKchat for macOS",
          headline: "Your Native AI Workspace. Your Own Keys.",
          subtitle:
            "Fast macOS chat with rich code blocks, math, diagrams, projects, and MCP tools.",
          badges: ["Code & Math", "MCP Servers", "⌘K Search"],
          accentColor: BYOKCHAT_THEME.colors.coral,
          secondaryGlowColor: BYOKCHAT_THEME.colors.byokBlue,
          assetDir: ASSET_DIR,
          imageFile: "01-chat-main.png",
        },
      }),
      createSlide({
        slug: "providers",
        component: MacScreenshot,
        props: {
          layout: "split-left",
          variant,
          eyebrow: "AI Providers",
          headline: "Connect Cloud,\nLocal & Custom\nProviders.",
          subtitle:
            "Bring your own API keys and switch across hundreds of models in seconds.",
          badges: [
            "DeepSeek",
            "OpenRouter · 567+ Models",
            "Cloud & Local",
            "Custom Endpoints",
          ],
          accentColor: BYOKCHAT_THEME.colors.coral,
          secondaryGlowColor: BYOKCHAT_THEME.colors.amber,
          assetDir: ASSET_DIR,
          imageFile: "02-ai-providers.png",
        },
      }),
      createSlide({
        slug: "analytics",
        component: MacScreenshot,
        props: {
          layout: "centered",
          variant,
          eyebrow: "Usage & Analytics",
          headline: "Track Spend, Tokens & Cache Hits Live.",
          subtitle:
            "Inspect exact API costs by hour, provider, model share, and reasoning token mix.",
          badges: ["Hourly Spend", "Model Share", "Cache Hit Rate"],
          accentColor: BYOKCHAT_THEME.colors.coral,
          secondaryGlowColor: BYOKCHAT_THEME.colors.teal,
          assetDir: ASSET_DIR,
          imageFile: "04-analytics.png",
        },
      }),
      createSlide({
        slug: "library",
        component: MacScreenshot,
        props: {
          layout: "split-right",
          variant,
          eyebrow: "Media & File Library",
          headline: "Keep Every File\n& Image Within\nReach.",
          subtitle:
            "Organize, filter, and reuse attachments across chats from a built-in media library.",
          badges: [
            "Instant Search",
            "Smart Filters",
            "Grid & List View",
            "One-Click Import",
          ],
          accentColor: BYOKCHAT_THEME.colors.byokBlue,
          secondaryGlowColor: BYOKCHAT_THEME.colors.coral,
          assetDir: ASSET_DIR,
          imageFile: "03-library.png",
        },
      }),
      createSlide({
        slug: "themes",
        component: MacDualThemeScreenshot,
        props: {
          variant,
          eyebrow: "Themes & Personalization",
          headline: "Light, Dark & 12+ Handcrafted Themes.",
          subtitle:
            "Preview any look live—from GitHub Dark, Midnight, and Ocean to Blossom and Sunrise.",
          assetDir: ASSET_DIR,
          leftLabel: "Dark Themes",
          leftImageFile: "05-theme-dark.png",
          rightLabel: "Light & Live Preview",
          rightImageFile: "06-theme-light.png",
        },
      }),
    ],
  };
}

export const byokchatMacOS10Targets: readonly ScreenshotTarget[] =
  BYOKCHAT_MACOS_10_VARIANTS.map((variant) =>
    buildByokchatMacOS10Target(variant)
  );
