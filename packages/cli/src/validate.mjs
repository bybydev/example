import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  discoverApps,
  isDirectory,
  loadApp,
  MEDIA_ASSETS_DIR,
  parseCliArgs,
  REPO_ROOT,
  STANDALONE_STILL_IDS,
  STILL_CATEGORIES,
  VIDEO_IDS,
} from "./lib/workspace.mjs";

const WARN_FILE_BYTES = 20 * 1024 * 1024; // 20 MiB
const MAX_FILE_BYTES = 50 * 1024 * 1024; // 50 MiB (standard Git guardrail)
const PNG_SIG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

function walkFiles(dirPath, { includeDotFiles = false } = {}) {
  const out = [];
  if (!isDirectory(dirPath)) return out;
  const stack = [dirPath];
  while (stack.length > 0) {
    const current = stack.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      if (entry.name === ".DS_Store") continue;
      if (!includeDotFiles && entry.name.startsWith(".")) continue;
      const full = path.join(current, entry.name);
      if (entry.isDirectory()) {
        stack.push(full);
      } else if (entry.isFile()) {
        out.push(full);
      }
    }
  }
  return out;
}

function stripComments(source) {
  return source
    .replace(/\/\*[\s\S]*?\*\//g, "")
    .replace(/(^|[^:\\])\/\/.*$/gm, "$1");
}

function resolvePublicOrShared(appDir, relPath) {
  const clean = relPath.replace(/^\/+/, "");
  if (clean.startsWith("_shared/")) {
    return path.join(MEDIA_ASSETS_DIR, clean.slice("_shared/".length));
  }
  return path.join(appDir, "public", clean);
}

/**
 * Extracts `options:` lists under `workflow_dispatch.inputs.<inputName>` from a workflow YAML file.
 */
export function parseWorkflowChoiceOptions(workflowPath) {
  if (!fs.existsSync(workflowPath)) return {};
  const lines = fs.readFileSync(workflowPath, "utf8").split(/\r?\n/);
  const result = {};
  let inDispatchInputs = false;
  let currentInput = null;
  let inOptions = false;
  let inputsIndent = -1;
  let optionsIndent = -1;

  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const indent = line.length - line.trimStart().length;

    if (trimmed === "inputs:" && indent <= 4) {
      inDispatchInputs = true;
      inputsIndent = indent;
      currentInput = null;
      inOptions = false;
      continue;
    }

    if (inDispatchInputs && indent <= inputsIndent) {
      inDispatchInputs = false;
      currentInput = null;
      inOptions = false;
      continue;
    }

    if (!inDispatchInputs) continue;

    if (indent === inputsIndent + 2 && trimmed.endsWith(":")) {
      currentInput = trimmed.slice(0, -1);
      inOptions = false;
      continue;
    }

    if (currentInput && trimmed === "options:") {
      inOptions = true;
      optionsIndent = indent;
      result[currentInput] = [];
      continue;
    }

    if (inOptions) {
      if (indent > optionsIndent && trimmed.startsWith("- ")) {
        const rawVal = trimmed.slice(2).trim().replace(/^["']|["']$/g, "");
        result[currentInput].push(rawVal);
      } else if (indent <= optionsIndent) {
        inOptions = false;
      }
    }
  }

  return result;
}

function validateRawMediaFile(slug, file, errors, warnings) {
  const rel = path.relative(REPO_ROOT, file);
  const bytes = fs.statSync(file).size;
  const ext = path.extname(file).toLowerCase();

  if (bytes === 0 && !path.basename(file).startsWith(".")) {
    errors.push(`[${slug}] Empty media file (0 bytes): ${rel}`);
    return;
  }

  const mb = (bytes / (1024 * 1024)).toFixed(1);
  if (bytes > MAX_FILE_BYTES) {
    errors.push(
      `[${slug}] Media file exceeds 50 MiB standard-Git limit (${mb} MiB): ${rel}. Compress with packages/cli/src/prep-recording.sh.`
    );
  } else if (bytes > WARN_FILE_BYTES) {
    warnings.push(
      `[${slug}] Media file is large (${mb} MiB > 20 MiB): ${rel}. Consider re-encoding smaller.`
    );
  }

  // Pure-Node binary header sanity checks for PNG & JPEG
  if (ext === ".png") {
    const fd = fs.openSync(file, "r");
    try {
      const header = Buffer.alloc(24);
      const read = fs.readSync(fd, header, 0, 24, 0);
      if (read < 24 || !header.subarray(0, 8).equals(PNG_SIG)) {
        errors.push(`[${slug}] Corrupt or invalid PNG header: ${rel}`);
      } else {
        const width = header.readUInt32BE(16);
        const height = header.readUInt32BE(20);
        if (width === 0 || height === 0) {
          errors.push(`[${slug}] Invalid PNG dimensions (${width}x${height}): ${rel}`);
        }
      }
    } finally {
      fs.closeSync(fd);
    }
  } else if (ext === ".jpg" || ext === ".jpeg") {
    const fd = fs.openSync(file, "r");
    try {
      const header = Buffer.alloc(2);
      const read = fs.readSync(fd, header, 0, 2, 0);
      if (read < 2 || header[0] !== 0xff || header[1] !== 0xd8) {
        errors.push(`[${slug}] Corrupt or invalid JPEG header: ${rel}`);
      }
    } finally {
      fs.closeSync(fd);
    }
  }
}

function resolveRelativeTsImport(fromFile, specifier) {
  const base = path.resolve(path.dirname(fromFile), specifier);
  const candidates = [
    base,
    `${base}.ts`,
    `${base}.tsx`,
    `${base}.d.ts`,
    `${base}.json`,
    path.join(base, "index.ts"),
    path.join(base, "index.tsx"),
  ];
  return candidates.some((c) => fs.existsSync(c) && fs.statSync(c).isFile());
}

const REMOTION_LINT_RULES = [
  {
    re: /<img(?:\s|>)/,
    message: 'Use Remotion `<Img src={staticFile("...")} />` instead of raw `<img>`.',
  },
  {
    re: /<video(?:\s|>)/,
    message: 'Use Remotion `<OffthreadVideo src={staticFile("...")} />` instead of raw `<video>`.',
  },
  {
    re: /fonts\.googleapis\.com|fonts\.gstatic\.com/,
    message: "External Google Fonts CDN URLs are forbidden; bundle `.woff2` fonts under `public/fonts/` and use `useAppFonts()`.",
  },
  {
    re: /\bstaticFile\(\s*["']\//,
    message: 'Remove the leading `/` in `staticFile("...")`.',
  },
  {
    re: /\bstaticFile\(\s*["']public\//,
    message: 'Remove the `public/` prefix in `staticFile("...")` (paths are relative to `public/`).',
  },
  {
    re: /\bstaticFile\(\s*["']apps\//,
    message: 'Remove legacy `apps/<App>/` prefix in `staticFile("...")` (paths are relative to this app\'s `public/`).',
  },
  {
    re: /\bMath\.random\s*\(/,
    message: 'Avoid `Math.random()` in Remotion compositions; use deterministic `random("seed")` from `"remotion"`.',
  },
  {
    re: /\brequestAnimationFrame\b/,
    message: "Avoid `requestAnimationFrame` in Remotion compositions; drive animations from `useCurrentFrame()`.",
  },
  {
    re: /\brawConfig\s+as\s+AppPromoConfig\b/,
    message: "Cast JSON config imports as `rawConfig as unknown as AppPromoConfig` for strict TypeScript.",
  },
];

function lintTypeScriptDirectory(label, dirPath, errors) {
  const tsFiles = walkFiles(dirPath).filter((f) => /\.(ts|tsx)$/.test(f));
  const IMPORT_RE = /(?:from|import)\s+["'](\.\.?\/[^"']+)["']/g;

  for (const file of tsFiles) {
    const rel = path.relative(REPO_ROOT, file);
    const code = stripComments(fs.readFileSync(file, "utf8"));

    for (const rule of REMOTION_LINT_RULES) {
      if (rule.re.test(code)) {
        errors.push(`[${label}] ${rel}: ${rule.message}`);
      }
    }

    for (const match of code.matchAll(IMPORT_RE)) {
      const specifier = match[1];
      if (!resolveRelativeTsImport(file, specifier)) {
        errors.push(`[${label}] ${rel}: Unresolved relative import "${specifier}".`);
      }
    }
  }
}

function validateCliScriptsSyntax(errors) {
  const cliDir = path.join(REPO_ROOT, "packages/cli/src");
  const scripts = walkFiles(cliDir).filter((f) => f.endsWith(".mjs"));
  for (const script of scripts) {
    try {
      execFileSync(process.execPath, ["--check", script], { stdio: "pipe" });
    } catch (err) {
      const rel = path.relative(REPO_ROOT, script);
      errors.push(`[cli] Syntax error in ${rel}: ${err.stderr?.toString().trim() || err.message}`);
    }
  }
}

function validateSourceAssetReferences(app, errors) {
  const { slug, dir, config } = app;
  const srcFiles = walkFiles(path.join(dir, "src")).filter((f) =>
    /\.(ts|tsx)$/.test(f)
  );

  // Known asset path roots inside public/ (or _shared/)
  const ASSET_PREFIX_RE =
    /^(?:_shared\/|fonts\/|shared\/|iOS\/|iPadOS\/|macOS\/|recordings\/|voiceover\/|audio\/)/;

  const LITERAL_PROP_RE =
    /\b(?:file|iconFile|appIconFile|mainImage|primaryImage|secondaryImage|previewImage|screenshotImage|icon|burgundy|black|image)\s*[:=]\s*["']([^"'`${}]+)["']/g;

  const STATIC_FILE_CALL_RE = /\bstaticFile\(\s*["']([^"'`${}]+)["']\s*\)/g;

  for (const file of srcFiles) {
    const relSrc = path.relative(REPO_ROOT, file);
    const code = stripComments(fs.readFileSync(file, "utf8"));
    const checked = new Set();

    const checkRef = (assetPath) => {
      if (checked.has(assetPath)) return;
      checked.add(assetPath);
      const abs = resolvePublicOrShared(dir, assetPath);
      if (!fs.existsSync(abs)) {
        errors.push(
          `[${slug}] Missing asset "${assetPath}" referenced in ${relSrc} (expected ${path.relative(REPO_ROOT, abs)})`
        );
      }
    };

    for (const match of code.matchAll(STATIC_FILE_CALL_RE)) {
      checkRef(match[1]);
    }

    for (const match of code.matchAll(LITERAL_PROP_RE)) {
      const candidate = match[1];
      if (ASSET_PREFIX_RE.test(candidate)) {
        checkRef(candidate);
      }
    }

    // Check variant-resolved screenshot captures: const ASSET_DIR = "..."; imageFile: "..."
    const assetDirMatch = code.match(/\bASSET_DIR\s*=\s*["']([^"']+)["']/);
    if (assetDirMatch) {
      const baseDir = assetDirMatch[1].replace(/^\/+|\/+$/g, "");
      const platform = baseDir.startsWith("iOS/")
        ? "iOS"
        : baseDir.startsWith("iPadOS/")
          ? "iPadOS"
          : baseDir.startsWith("macOS/")
            ? "macOS"
            : null;
      const variants = platform ? config.variants?.[platform] ?? ["default"] : ["default"];

      const IMAGE_FILE_RE =
        /\b(?:imageFile|secondaryImageFile|leftImageFile|rightImageFile)\s*:\s*["']([^"']+)["']/g;
      for (const m of code.matchAll(IMAGE_FILE_RE)) {
        const imgName = m[1];
        const fallbackPath = path.join(dir, "public", baseDir, imgName);
        if (fs.existsSync(fallbackPath)) continue;

        // If no default fallback exists, every declared variant must provide its own capture
        for (const variant of variants) {
          const variantPath = path.join(dir, "public", baseDir, variant, imgName);
          if (!fs.existsSync(variantPath)) {
            errors.push(
              `[${slug}] Missing screenshot capture "${baseDir}/${imgName}" (and variant override "${baseDir}/${variant}/${imgName}") referenced in ${relSrc}`
            );
          }
        }
      }
    }
  }
}

function validateApp(app, errors, warnings) {
  const { slug, dir, config } = app;

  if (config.slug !== slug) {
    errors.push(
      `[${slug}] app.config.json slug "${config.slug}" must match directory name "${slug}".`
    );
  }

  for (const reqFile of [
    "APP.md",
    "package.json",
    "tsconfig.json",
    "remotion.config.ts",
    "src/index.ts",
    "src/Root.tsx",
  ]) {
    const p = path.join(dir, reqFile);
    if (!fs.existsSync(p)) {
      errors.push(`[${slug}] Missing required file: ${path.relative(REPO_ROOT, p)}`);
    }
  }

  // Check active versions exist in versions list
  for (const [platform, activeVer] of Object.entries(config.activeVersion ?? {})) {
    const listed = config.versions?.[platform] ?? [];
    if (!listed.includes(activeVer)) {
      errors.push(
        `[${slug}] activeVersion.${platform}="${activeVer}" is not listed in versions.${platform} (${listed.join(", ")}).`
      );
    }
  }

  // Check enabled video prerequisites & timeline voiceover references
  for (const [videoId, vCfg] of Object.entries(config.videos ?? {})) {
    if (!VIDEO_IDS.has(videoId)) {
      errors.push(`[${slug}] Unknown video ID "${videoId}" in app.config.json.`);
      continue;
    }
    if (!vCfg?.enabled) continue;

    if (vCfg.recordingFile) {
      const recPath = path.join(dir, "public", vCfg.recordingFile);
      if (!fs.existsSync(recPath)) {
        errors.push(
          `[${slug}] Enabled video "${videoId}" references missing recording: ${path.relative(REPO_ROOT, recPath)}`
        );
      }
    }
    if (vCfg.timelineDir) {
      const tlDir = path.join(dir, vCfg.timelineDir);
      const tlJsonPath = path.join(tlDir, "timeline.json");
      if (!fs.existsSync(tlJsonPath)) {
        errors.push(
          `[${slug}] Enabled video "${videoId}" is missing timeline.json: ${path.relative(REPO_ROOT, tlJsonPath)}`
        );
      } else {
        try {
          const tl = JSON.parse(fs.readFileSync(tlJsonPath, "utf8"));
          for (const scene of tl.scenes ?? []) {
            if (scene.voiceFile) {
              const voAbs = path.join(dir, "public", scene.voiceFile);
              if (!fs.existsSync(voAbs)) {
                errors.push(
                  `[${slug}] Timeline "${vCfg.timelineDir}/timeline.json" scene "${scene.id}" references missing voiceover: ${path.relative(REPO_ROOT, voAbs)}`
                );
              }
            }
          }
        } catch (err) {
          errors.push(
            `[${slug}] Invalid JSON in ${path.relative(REPO_ROOT, tlJsonPath)}: ${err.message}`
          );
        }
      }
    }
  }

  // Validate all raw media files in public/
  const publicFiles = walkFiles(path.join(dir, "public"));
  for (const file of publicFiles) {
    validateRawMediaFile(slug, file, errors, warnings);
  }

  // Validate static asset references & Remotion/import lint inside src/
  validateSourceAssetReferences(app, errors);
  lintTypeScriptDirectory(slug, path.join(dir, "src"), errors);
}

function validateWorkflowAndRootParity(apps, errors) {
  const wfDir = path.join(REPO_ROOT, ".github/workflows");
  const stillsWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-stills.yml"));
  const videoWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-video.yml"));
  const kitWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-launch-kit.yml"));

  // Check zero free-text string inputs in manual render workflows
  for (const wfName of [
    "render-stills.yml",
    "render-video.yml",
    "render-launch-kit.yml",
  ]) {
    const wfPath = path.join(wfDir, wfName);
    if (!fs.existsSync(wfPath)) {
      errors.push(`Missing workflow file: .github/workflows/${wfName}`);
      continue;
    }
    const content = fs.readFileSync(wfPath, "utf8");
    if (/^\s*type:\s*string\b/m.test(content)) {
      errors.push(
        `Workflow .github/workflows/${wfName} contains a free-text \`type: string\` input; all manual render inputs must use registered \`choice\` or \`boolean\` options.`
      );
    }
  }

  // Check root package.json typecheck parity
  const rootPkgPath = path.join(REPO_ROOT, "package.json");
  const rootPkg = JSON.parse(fs.readFileSync(rootPkgPath, "utf8"));
  const typecheckCmd = String(rootPkg.scripts?.typecheck ?? "");

  for (const app of apps) {
    const { slug, config } = app;

    if (!typecheckCmd.includes(`apps/${slug}/tsconfig.json`)) {
      errors.push(
        `[${slug}] Missing "apps/${slug}/tsconfig.json" in root package.json scripts.typecheck. Run: node packages/cli/src/sync-workflows.mjs`
      );
    }

    for (const [name, opts] of [
      ["render-stills.yml", stillsWf.app],
      ["render-video.yml", videoWf.app],
      ["render-launch-kit.yml", kitWf.app],
    ]) {
      if (opts && !opts.includes(slug)) {
        errors.push(
          `App "${slug}" is not registered in ${name} -> inputs.app.options. Run: node packages/cli/src/sync-workflows.mjs`
        );
      }
    }

    // All declared versions must be registered
    const allVersions = new Set(
      Object.values(config.versions ?? {}).flatMap((list) => list ?? [])
    );
    for (const version of allVersions) {
      if (stillsWf.version && !stillsWf.version.includes(version)) {
        errors.push(
          `[${slug}] Version "${version}" is not registered in render-stills.yml -> inputs.version.options.`
        );
      }
      if (kitWf.version && !kitWf.version.includes(version)) {
        errors.push(
          `[${slug}] Version "${version}" is not registered in render-launch-kit.yml -> inputs.version.options.`
        );
      }
    }

    // All declared variants must be registered
    const allVariants = new Set(
      Object.values(config.variants ?? {}).flatMap((list) => list ?? [])
    );
    for (const variant of allVariants) {
      if (stillsWf.variant && !stillsWf.variant.includes(variant)) {
        errors.push(
          `[${slug}] Variant "${variant}" is not registered in render-stills.yml -> inputs.variant.options.`
        );
      }
      if (kitWf.variant && !kitWf.variant.includes(variant)) {
        errors.push(
          `[${slug}] Variant "${variant}" is not registered in render-launch-kit.yml -> inputs.variant.options.`
        );
      }
    }

    // All declared standalone still IDs must be registered in render-stills.yml
    const allStillIds = new Set(
      Object.values(config.stills ?? {}).flatMap((list) => list ?? [])
    );
    for (const stillId of allStillIds) {
      if (stillsWf.target && !stillsWf.target.includes(stillId)) {
        errors.push(
          `[${slug}] Still ID "${stillId}" is not registered in render-stills.yml -> inputs.target.options.`
        );
      }
    }

    // All enabled video IDs must be registered in render-video.yml
    for (const [videoId, vCfg] of Object.entries(config.videos ?? {})) {
      if (vCfg?.enabled && videoWf.target && !videoWf.target.includes(videoId)) {
        errors.push(
          `[${slug}] Video "${videoId}" is not registered in render-video.yml -> inputs.target.options.`
        );
      }
    }
  }
}

/**
 * Fail-fast pre-flight validation for CI render-stills dispatch inputs (runs before npm install / Chromium).
 */
function checkStillDispatch(app, args, errors) {
  const { slug, config } = app;
  const target = String(args.target ?? "all-stills");
  const version = String(args.version ?? "active");
  const variant = String(args.variant ?? "all");
  const format = String(args.format ?? "png");

  if (!["png", "jpeg"].includes(format)) {
    errors.push(`[${slug}] Invalid format "${format}" (expected png or jpeg).`);
  }

  if (
    target !== "all-stills" &&
    !STILL_CATEGORIES.has(target) &&
    !STANDALONE_STILL_IDS.has(target)
  ) {
    errors.push(`[${slug}] Unknown still target "${target}".`);
    return;
  }

  const platformByCategory = {
    "app-store-ios": "iOS",
    "app-store-ipad": "iPadOS",
    "app-store-macos": "macOS",
  };
  const targetPlatform = platformByCategory[target] ?? null;

  if (targetPlatform && !config.platforms?.[targetPlatform]) {
    errors.push(
      `[${slug}] Platform "${targetPlatform}" is disabled in apps/${slug}/app.config.json (cannot render "${target}").`
    );
    return;
  }

  const allStills = new Set(
    Object.values(config.stills ?? {}).flatMap((list) => list ?? [])
  );
  if (STANDALONE_STILL_IDS.has(target) && !allStills.has(target)) {
    errors.push(
      `[${slug}] Still "${target}" is not configured in apps/${slug}/app.config.json.`
    );
  }

  if (version !== "active") {
    const validVersions = targetPlatform
      ? new Set(config.versions?.[targetPlatform] ?? [])
      : new Set(Object.values(config.versions ?? {}).flatMap((list) => list ?? []));

    if (targetPlatform || target === "all-stills") {
      if (!validVersions.has(version)) {
        errors.push(
          `[${slug}] Version "${version}" is not available for ${targetPlatform ?? "this app"}. Available: ${Array.from(validVersions).join(", ") || "(none)"}`
        );
      }
    }
  }

  if (variant !== "all") {
    const validVariants = targetPlatform
      ? new Set(config.variants?.[targetPlatform] ?? ["default"])
      : new Set(
          Object.values(config.variants ?? {}).flatMap((list) => list ?? [])
        );
    if (!validVariants.has(variant)) {
      errors.push(
        `[${slug}] Variant "${variant}" is not available for ${targetPlatform ?? "this app"}. Available: ${Array.from(validVariants).join(", ") || "(none)"}`
      );
    }
  }
}

/**
 * Fail-fast pre-flight validation for CI render-video dispatch inputs.
 */
function checkVideoDispatch(app, args, errors) {
  const { slug, config } = app;
  const target = String(args.target ?? "all-videos");
  const quality = String(args.quality ?? "high");
  const captions = String(args.captions ?? "auto");

  if (!["high", "standard", "draft"].includes(quality)) {
    errors.push(`[${slug}] Invalid quality "${quality}".`);
  }
  if (!["auto", "on", "off"].includes(captions)) {
    errors.push(`[${slug}] Invalid captions "${captions}".`);
  }
  if (target !== "all-videos" && !VIDEO_IDS.has(target)) {
    errors.push(`[${slug}] Unknown video target "${target}".`);
    return;
  }

  const enabled = Object.entries(config.videos ?? {})
    .filter(([, cfg]) => cfg?.enabled)
    .map(([id]) => id);

  if (target === "all-videos") {
    if (enabled.length === 0) {
      errors.push(`[${slug}] No videos are enabled in apps/${slug}/app.config.json.`);
    }
  } else if (!enabled.includes(target)) {
    errors.push(
      `[${slug}] Video "${target}" is not enabled in apps/${slug}/app.config.json. Enabled: ${enabled.join(", ") || "(none)"}`
    );
  }
}

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const targetApps = args.app ? [loadApp(String(args.app))] : discoverApps();

  if (targetApps.length === 0) {
    throw new Error("No apps found under apps/.");
  }

  const errors = [];
  const warnings = [];

  for (const app of targetApps) {
    validateApp(app, errors, warnings);
  }

  if (args["check-still"]) {
    if (targetApps.length !== 1) {
      throw new Error("--check-still requires --app <slug>.");
    }
    checkStillDispatch(targetApps[0], args, errors);
  }

  if (args["check-video"]) {
    if (targetApps.length !== 1) {
      throw new Error("--check-video requires --app <slug>.");
    }
    checkVideoDispatch(targetApps[0], args, errors);
  }

  if (!args["skip-workflow-check"] && !args["check-still"] && !args["check-video"]) {
    lintTypeScriptDirectory("core", path.join(REPO_ROOT, "packages/core/src"), errors);
    validateCliScriptsSyntax(errors);
    validateWorkflowAndRootParity(targetApps, errors);
  }

  for (const warning of warnings) {
    console.warn(`WARN: ${warning}`);
  }

  if (errors.length > 0) {
    for (const error of errors) {
      console.error(`ERROR: ${error}`);
    }
    process.exit(1);
  }

  const mode = args["check-still"]
    ? "still dispatch pre-flight"
    : args["check-video"]
      ? "video dispatch pre-flight"
      : "full validation";

  console.log(
    `Passed ${mode} for ${targetApps.length} app(s): ${targetApps.map((a) => a.slug).join(", ")}`
  );
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
