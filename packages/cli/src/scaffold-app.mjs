import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { APPS_DIR, parseCliArgs, REPO_ROOT } from "./lib/workspace.mjs";
import { syncWorkflowsAndRoot } from "./sync-workflows.mjs";

function printUsage() {
  console.log(`Usage:
  node packages/cli/src/scaffold-app.mjs --slug <slug> --name "<DisplayName>" [options]

Options:
  --slug <slug>             Lowercase folder/CLI slug (e.g. "clipmate")
  --name "<DisplayName>"    Human-readable app name (e.g. "ClipMate")
  --tagline "<text>"        Short app tagline (optional)
  --platforms <list>        Comma-separated: ios,ipad,macos (default: "ios,macos")
  --version <ver>           Initial version string (default: "1.0")
  --variants <list>         Comma-separated visual variants (default: "default")
  --no-sync                 Skip syncing workflow choice options and root package.json`);
}

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  if (args.help || args.h) {
    printUsage();
    return;
  }

  const slug = String(args.slug ?? "").trim();
  const displayName = String(args.name ?? "").trim();
  const tagline = String(
    args.tagline ?? `Fast native experience with ${displayName || slug}.`
  ).trim();
  const version = String(args.version ?? "1.0").trim();
  const rawPlatforms = String(args.platforms ?? "ios,macos")
    .split(",")
    .map((p) => p.trim().toLowerCase())
    .filter(Boolean);
  const variants = String(args.variants ?? "default")
    .split(",")
    .map((v) => v.trim())
    .filter(Boolean);

  if (!slug || !displayName) {
    printUsage();
    throw new Error("Missing required flags: --slug and --name.");
  }
  if (!/^[a-z][a-z0-9-]{1,30}$/.test(slug)) {
    throw new Error(
      `Invalid --slug "${slug}". Use lowercase letters, numbers, and hyphens (2-31 chars, starting with a letter).`
    );
  }
  if (rawPlatforms.length === 0) {
    throw new Error("At least one platform must be specified (ios, ipad, macos).");
  }
  for (const p of rawPlatforms) {
    if (!["ios", "ipad", "macos"].includes(p)) {
      throw new Error(`Unknown platform "${p}". Expected ios, ipad, or macos.`);
    }
  }

  const targetDir = path.join(APPS_DIR, slug);
  if (fs.existsSync(targetDir)) {
    throw new Error(`App workspace already exists: apps/${slug}`);
  }

  const templateDir = path.join(APPS_DIR, "_template");
  if (!fs.existsSync(templateDir)) {
    throw new Error("Missing apps/_template directory.");
  }

  const platforms = {
    iOS: rawPlatforms.includes("ios"),
    iPadOS: rawPlatforms.includes("ipad"),
    macOS: rawPlatforms.includes("macos"),
  };

  // Create directory skeleton
  fs.mkdirSync(path.join(targetDir, "src"), { recursive: true });
  fs.mkdirSync(path.join(targetDir, "public/shared"), { recursive: true });
  fs.mkdirSync(path.join(targetDir, "public/fonts"), { recursive: true });
  fs.mkdirSync(path.join(targetDir, "public/recordings"), { recursive: true });
  fs.writeFileSync(path.join(targetDir, "public/shared/.gitkeep"), "");
  fs.writeFileSync(path.join(targetDir, "public/recordings/.gitkeep"), "");

  const activeVersion = {};
  const versionsMap = {};
  const variantsMap = { marketing: ["default"] };

  for (const [platform, enabled] of Object.entries(platforms)) {
    if (!enabled) continue;
    activeVersion[platform] = version;
    versionsMap[platform] = [version];
    variantsMap[platform] = variants;
    const capDir = path.join(targetDir, "public", platform, version);
    fs.mkdirSync(capDir, { recursive: true });
    fs.writeFileSync(path.join(capDir, ".gitkeep"), "");
  }

  const icons = platforms.macOS ? ["icon", "icon-mac"] : ["icon"];
  const videos = {};
  if (platforms.iOS) {
    videos["ios-preview"] = {
      enabled: false,
      formats: ["portrait"],
      recordingFile: "recordings/ios-preview.mp4",
    };
  }
  if (platforms.macOS) {
    videos["mac-preview"] = {
      enabled: false,
      formats: ["landscape"],
      recordingFile: "recordings/mac-preview.mp4",
    };
  }
  videos.promo = {
    enabled: false,
    formats: ["portrait", "landscape", "square"],
  };

  const appConfig = {
    slug,
    displayName,
    tagline,
    activeVersion,
    versions: versionsMap,
    platforms,
    variants: variantsMap,
    stills: {
      icons,
      social: ["social-square", "social-portrait", "social-wide"],
      web: ["og-image"],
      youtube: ["yt-thumbnail"],
    },
    videos,
  };

  // Copy static config files from template
  fs.copyFileSync(
    path.join(templateDir, "tsconfig.json"),
    path.join(targetDir, "tsconfig.json")
  );
  fs.copyFileSync(
    path.join(templateDir, "remotion.config.ts"),
    path.join(targetDir, "remotion.config.ts")
  );
  fs.copyFileSync(
    path.join(templateDir, "src/index.ts"),
    path.join(targetDir, "src/index.ts")
  );

  // Write package.json & app.config.json
  fs.writeFileSync(
    path.join(targetDir, "package.json"),
    `${JSON.stringify(
      {
        name: `@promo-kit/app-${slug}`,
        version: "1.0.0",
        private: true,
        dependencies: { "@promo-kit/core": "*" },
      },
      null,
      2
    )}\n`
  );
  fs.writeFileSync(
    path.join(targetDir, "app.config.json"),
    `${JSON.stringify(appConfig, null, 2)}\n`
  );

  // Seed APP.md facts sheet from template
  const templateAppMd = fs.readFileSync(path.join(templateDir, "APP.md"), "utf8");
  fs.writeFileSync(
    path.join(targetDir, "APP.md"),
    templateAppMd
      .replaceAll("MyApp", displayName)
      .replaceAll("myapp", slug)
      .replace("Fast native experience for iPhone and Mac.", tagline)
  );

  // Generate tailored src/Root.tsx
  const platformBadge = [
    platforms.iOS ? "iPhone" : null,
    platforms.iPadOS ? "iPad" : null,
    platforms.macOS ? "Mac" : null,
  ]
    .filter(Boolean)
    .join(" & ");

  const screenshotBlocks = Object.entries(platforms)
    .filter(([, enabled]) => enabled)
    .flatMap(([platform]) =>
      variants.map(
        (variant) => `  {
    app: config.displayName,
    platform: "${platform}",
    version: "${version}",${variant !== "default" ? `\n    variant: "${variant}",` : ""}
    slides: [
      createSlide({
        slug: "hero",
        component: PlaceholderShot,
        props: {
          eyebrow: \`\${config.displayName} for ${platform}\`,
          headline: "Hero Feature Headline.",
          subtitle: config.tagline,
        },
      }),
    ],
  },`
      )
    )
    .join("\n");

  const rootTsx = `import React from "react";
import {
  AppPromoRoot,
  createSlide,
  createStandaloneStill,
  OgImageTemplate,
  SHARED_FONTS,
  SHARED_FONT_FAMILIES,
  SocialCardTemplate,
  ThumbnailBackground,
  useAppFonts,
  YtThumbnailTemplate,
  type AppPromoConfig,
  type ScreenshotTarget,
} from "@promo-kit/core";
import rawConfig from "../app.config.json";

const config = rawConfig as unknown as AppPromoConfig;

type PlaceholderShotProps = {
  eyebrow: string;
  headline: string;
  subtitle: string;
};

const PlaceholderShot: React.FC<PlaceholderShotProps> = ({
  eyebrow,
  headline,
  subtitle,
}) => {
  useAppFonts(SHARED_FONTS);
  return (
    <ThumbnailBackground
      glowA="#4F6BFF"
      glowB="#38BDF8"
      style={{ fontFamily: SHARED_FONT_FAMILIES.sans, color: "#F8FAFC" }}
    >
      <div
        style={{
          width: "100%",
          height: "100%",
          padding: 120,
          boxSizing: "border-box",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          textAlign: "center",
          gap: 28,
        }}
      >
        <div
          style={{
            padding: "12px 28px",
            borderRadius: 999,
            border: "2px solid rgba(79, 107, 255, 0.55)",
            backgroundColor: "rgba(79, 107, 255, 0.18)",
            fontSize: 28,
            fontWeight: 700,
            letterSpacing: 2,
            textTransform: "uppercase",
          }}
        >
          {eyebrow}
        </div>
        <h1 style={{ margin: 0, fontSize: 104, fontWeight: 800, letterSpacing: -3 }}>
          {headline}
        </h1>
        <p style={{ margin: 0, fontSize: 38, color: "#CBD5E1", maxWidth: 1100 }}>
          {subtitle}
        </p>
      </div>
    </ThumbnailBackground>
  );
};

const SCREENSHOTS: readonly ScreenshotTarget[] = [
${screenshotBlocks}
];

const STANDALONE_STILLS = [
  createStandaloneStill({
    id: "social-square",
    component: SocialCardTemplate,
    props: {
      appName: config.displayName,
      eyebrow: "${platformBadge}",
      headline: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "social-portrait",
    component: SocialCardTemplate,
    props: {
      appName: config.displayName,
      eyebrow: "${platformBadge}",
      headline: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "social-wide",
    component: SocialCardTemplate,
    props: {
      appName: config.displayName,
      eyebrow: "${platformBadge}",
      headline: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "og-image",
    component: OgImageTemplate,
    props: {
      appName: config.displayName,
      platformBadge: "${platformBadge}",
      headline: config.displayName,
      subtitle: config.tagline,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
  createStandaloneStill({
    id: "yt-thumbnail",
    component: YtThumbnailTemplate,
    props: {
      appName: config.displayName,
      badge: "${platformBadge}",
      headlineLines: ["INTRODUCING", config.displayName.toUpperCase()] as const,
      accentColor: "#4F6BFF",
      secondaryGlowColor: "#38BDF8",
    },
  }),
];

export const RemotionRoot: React.FC = () => (
  <AppPromoRoot
    config={config}
    screenshots={SCREENSHOTS}
    stills={STANDALONE_STILLS}
  />
);
`;

  fs.writeFileSync(path.join(targetDir, "src/Root.tsx"), rootTsx);
  console.log(`Scaffolded new app workspace at ${path.relative(REPO_ROOT, targetDir)}`);

  if (!args["no-sync"]) {
    const syncRes = syncWorkflowsAndRoot();
    if (syncRes.changed.length > 0) {
      console.log(`Auto-synced:\n  - ${syncRes.changed.join("\n  - ")}`);
    }
  }
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
