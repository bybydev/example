import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const REPO_ROOT = path.resolve(__dirname, "../../../..");
export const APPS_DIR = path.join(REPO_ROOT, "apps");
export const MEDIA_ASSETS_DIR = path.join(REPO_ROOT, "packages/media/assets");
export const CORE_ENTRY = path.join(REPO_ROOT, "packages/core/src/index.ts");

export const SCREENSHOT_CATEGORIES = new Set([
  "app-store-ios",
  "app-store-ipad",
  "app-store-macos",
]);

export const MARKETING_CATEGORIES = new Set([
  "icons",
  "social",
  "web",
  "youtube",
]);

export const STILL_CATEGORIES = new Set([
  ...SCREENSHOT_CATEGORIES,
  ...MARKETING_CATEGORIES,
]);

export const STANDALONE_STILL_IDS = new Set([
  "icon",
  "icon-mac",
  "social-square",
  "social-portrait",
  "social-wide",
  "og-image",
  "yt-thumbnail",
]);

export const VIDEO_FORMATS = new Set(["portrait", "landscape", "square"]);

export const VIDEO_FORMAT_SIZES = {
  portrait: { width: 1080, height: 1920 },
  landscape: { width: 1920, height: 1080 },
  square: { width: 1080, height: 1080 },
};

export const VIDEO_ID_RE = /^[a-z][a-z0-9-]{1,40}$/;

export const ASSET_RULES = {
  icon: { width: 1024, height: 1024, disallowAlpha: true },
  "icon-mac": { width: 1024, height: 1024, disallowAlpha: false },
  "ios-shot": { width: 1320, height: 2868, disallowAlpha: true },
  "ipad-shot": { width: 2064, height: 2752, disallowAlpha: true },
  "mac-shot": { width: 2880, height: 1800, disallowAlpha: true },
  "ios-preview": {
    width: 886,
    height: 1920,
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
  },
  "mac-preview": {
    width: 1920,
    height: 1080,
    fps: 30,
    minSeconds: 15,
    maxSeconds: 30,
    requireAudio: true,
  },
  "social-square": { width: 1080, height: 1080, disallowAlpha: false },
  "social-portrait": { width: 1080, height: 1350, disallowAlpha: false },
  "social-wide": { width: 1600, height: 900, disallowAlpha: false },
  "og-image": { width: 1200, height: 630, disallowAlpha: false },
  "yt-thumbnail": {
    width: 1280,
    height: 720,
    disallowAlpha: false,
    maxBytes: 2 * 1024 * 1024,
  },
};

export function isDirectory(dirPath) {
  try {
    return fs.statSync(dirPath).isDirectory();
  } catch {
    return false;
  }
}

export function discoverApps({ includeTemplate = false } = {}) {
  if (!isDirectory(APPS_DIR)) {
    return [];
  }
  const entries = fs.readdirSync(APPS_DIR, { withFileTypes: true });
  const apps = [];

  for (const entry of entries) {
    if (!entry.isDirectory()) continue;
    if (!includeTemplate && entry.name.startsWith("_")) continue;
    const appDir = path.join(APPS_DIR, entry.name);
    const configPath = path.join(appDir, "app.config.json");
    if (!fs.existsSync(configPath)) continue;
    const config = JSON.parse(fs.readFileSync(configPath, "utf8"));
    apps.push({ slug: entry.name, dir: appDir, configPath, config });
  }

  apps.sort((a, b) => a.slug.localeCompare(b.slug));
  return apps;
}

export function loadApp(slug) {
  if (!slug) {
    throw new Error("Missing required --app <slug> argument.");
  }
  const appDir = path.join(APPS_DIR, slug);
  const configPath = path.join(appDir, "app.config.json");
  if (!fs.existsSync(configPath)) {
    const known = discoverApps().map((a) => a.slug).join(", ") || "(none)";
    throw new Error(`Unknown app "${slug}". Available apps: ${known}`);
  }
  const config = JSON.parse(fs.readFileSync(configPath, "utf8"));
  return { slug, dir: appDir, configPath, config };
}

/**
 * Stages a merged publicDir under `.remotion/staged-public/<slug>` by symlinking
 * every top-level entry in `apps/<slug>/public/` alongside `_shared -> packages/media/assets`.
 * Keeps each app's public/ isolated without duplicating shared fonts/SFX/music.
 */
export function stagePublicDir(slug) {
  const appPublic = path.join(APPS_DIR, slug, "public");
  const stagedDir = path.join(REPO_ROOT, ".remotion", "staged-public", slug);
  fs.rmSync(stagedDir, { recursive: true, force: true });
  fs.mkdirSync(stagedDir, { recursive: true });

  if (isDirectory(appPublic)) {
    for (const entry of fs.readdirSync(appPublic)) {
      if (entry === ".DS_Store" || entry === "_shared") continue;
      const src = path.join(appPublic, entry);
      const dst = path.join(stagedDir, entry);
      fs.symlinkSync(src, dst);
    }
  }

  if (isDirectory(MEDIA_ASSETS_DIR)) {
    fs.symlinkSync(MEDIA_ASSETS_DIR, path.join(stagedDir, "_shared"));
  }

  return stagedDir;
}

/**
 * Ensures Webpack resolves `@promo-kit/core` directly to its TS source outside node_modules
 * so Remotion's esbuild-loader always transpiles it cleanly.
 */
export function createWebpackOverride() {
  return (currentConfiguration) => {
    const existingAlias = currentConfiguration.resolve?.alias ?? {};
    return {
      ...currentConfiguration,
      resolve: {
        ...currentConfiguration.resolve,
        alias: {
          ...existingAlias,
          "@promo-kit/core": CORE_ENTRY,
        },
      },
    };
  };
}

export function parseCliArgs(argv) {
  const flags = {};
  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    if (!token.startsWith("--")) {
      throw new Error(`Unexpected positional argument: ${token}`);
    }
    const eqIndex = token.indexOf("=");
    if (eqIndex !== -1) {
      const key = token.slice(2, eqIndex);
      flags[key] = token.slice(eqIndex + 1);
      continue;
    }
    const key = token.slice(2);
    const next = argv[i + 1];
    if (next === undefined || next.startsWith("--")) {
      flags[key] = true;
    } else {
      flags[key] = next;
      i += 1;
    }
  }
  return flags;
}

export function getRuleForAssetId(assetId, videoFormat = null) {
  if (ASSET_RULES[assetId]) return ASSET_RULES[assetId];
  if (assetId.startsWith("ios-shot-")) return ASSET_RULES["ios-shot"];
  if (assetId.startsWith("ipad-shot-")) return ASSET_RULES["ipad-shot"];
  if (assetId.startsWith("mac-shot-")) return ASSET_RULES["mac-shot"];
  if (videoFormat && VIDEO_FORMAT_SIZES[videoFormat]) {
    return {
      ...VIDEO_FORMAT_SIZES[videoFormat],
      fps: 30,
      requireAudio: false,
    };
  }
  return null;
}
