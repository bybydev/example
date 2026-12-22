import { createSlide, type ScreenshotTarget } from "@promo-kit/core";
import type { SpokioVisualVariant } from "../../../components/SpokioCanvas";
import { SpokioMacScreenshot } from "../../../components/SpokioMacScreenshot";
import { SpokioThemesScreenshot } from "../../../components/SpokioThemesScreenshot";
import { SPOKIO_THEME } from "../../../theme";

const ASSET_DIR = "macOS/1.14";
const THEMES_DIR = `${ASSET_DIR}/themes`;

export const SPOKIO_MACOS_114_VARIANTS: readonly SpokioVisualVariant[] = [
  "light",
  "dark",
];

/**
 * Builds the 7 Mac App Store screenshots for Spokio macOS 1.14 under a given visual variant.
 * Variant raw and cropped captures live under public/apps/Spokio/macOS/1.14/<variant>/.
 */
export function buildSpokioMacOS114Target(
  variant: SpokioVisualVariant
): ScreenshotTarget {
  const isDark = variant === "dark";
  const primaryAccent = isDark
    ? SPOKIO_THEME.colors.darkAccent
    : SPOKIO_THEME.colors.lightAccent;

  return {
    app: "Spokio",
    platform: "macOS",
    version: "1.14",
    variant,
    slides: [
      createSlide({
        slug: "hero",
        component: SpokioMacScreenshot,
        props: {
          layout: "split-left",
          variant,
          showAppIcon: true,
          eyebrow: "Spokio for macOS",
          headline: "Offline\nText-to-Speech\nfor Mac.",
          subtitle:
            "Turn text, docs, PDFs, and books into natural audio—100% on your device.",
          badges: ["100% Offline", "On-Device AI", "Zero Cloud Uploads"],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.indigo,
          assetDir: ASSET_DIR,
          imageFile: "01-library.png",
        },
      }),
      createSlide({
        slug: "projects",
        component: SpokioMacScreenshot,
        props: {
          layout: "hero-centered",
          variant,
          eyebrow: "Long-Form Projects",
          headline: "Turn Books, PDFs & Docs Into Audio.",
          subtitle:
            "Organize EPUBs, PDFs, web articles, and bulk files inside portable .spokio projects.",
          badges: ["PDF & EPUB", "Bulk Files", "Web Articles", "Free to Try"],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.orchid,
          assetDir: ASSET_DIR,
          imageFile: "02-projects.png",
        },
      }),
      createSlide({
        slug: "book-studio",
        component: SpokioMacScreenshot,
        props: {
          layout: "split-right-contained",
          variant,
          eyebrow: "Chapter Studio",
          headline: "Edit & Generate\nChapter by\nChapter.",
          subtitle:
            "Inspect extracted sections, refine text with PDF Reading Options, and build chaptered audiobooks.",
          badges: [
            "Reading Options",
            "Per-Chapter Control",
            "Chaptered M4B",
          ],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.githubBlue,
          assetDir: ASSET_DIR,
          imageFile: "03-pdf-project.png",
        },
      }),
      createSlide({
        slug: "voices",
        component: SpokioMacScreenshot,
        props: {
          layout: "centered-callout",
          variant,
          eyebrow: "185+ Voices & Cloning",
          headline: "185 Built-In Voices. Clone Any Voice Locally.",
          subtitle:
            "Multiple English accents ready offline, plus zero-shot voice cloning from a 6–10s sample.",
          badges: [],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.rose,
          assetDir: ASSET_DIR,
          imageFile: "04-voices.png",
          secondaryImageFile: "04-voice-card.png",
          calloutLabel: "185 Built-In + Local Voice Cloning",
        },
      }),
      createSlide({
        slug: "queue",
        component: SpokioMacScreenshot,
        props: {
          layout: "layered-split-right",
          variant,
          eyebrow: "Background Queue",
          headline: "Queue Everything.\nKeep Working.",
          subtitle:
            "Run long synthesis jobs in the background with job history, instant retry, and crash-safe recovery.",
          badges: [
            "Multi-Job Queue",
            "Retry & Resume",
            "Paragraph Cache",
            "Low RAM",
          ],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.emerald,
          assetDir: ASSET_DIR,
          imageFile: "05-queue-popover.png",
          secondaryImageFile: "01-library.png",
        },
      }),
      createSlide({
        slug: "export",
        component: SpokioMacScreenshot,
        props: {
          layout: "sheet-split-left",
          variant,
          eyebrow: "Batch & Audiobook Export",
          headline: "Export Folders\n& Audiobooks\nin One Click.",
          subtitle:
            "Cherry-pick individual clips or export entire folders and chaptered audiobooks ready for publishing.",
          badges: ["MP3", "WAV", "AIFF", "M4A", "M4B Chapters"],
          accentColor: primaryAccent,
          secondaryGlowColor: SPOKIO_THEME.colors.indigo,
          assetDir: ASSET_DIR,
          imageFile: "06-export-sheet.png",
        },
      }),
      createSlide({
        slug: "themes",
        component: SpokioThemesScreenshot,
        props: {
          variant,
          eyebrow: "Themes & Personalization",
          headline: "Make It Yours With 15 Crafted Themes.",
          subtitle:
            "Free System, Spokio Light & Dark, plus 12 Pro studio palettes with live preview.",
          themesDir: THEMES_DIR,
        },
      }),
    ],
  };
}

export const spokioMacOS114Targets: readonly ScreenshotTarget[] =
  SPOKIO_MACOS_114_VARIANTS.map((variant) =>
    buildSpokioMacOS114Target(variant)
  );
