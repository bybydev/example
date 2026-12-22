import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";
import { discoverApps, parseCliArgs, REPO_ROOT } from "./lib/workspace.mjs";

const PREFERRED_VARIANT_ORDER = ["default", "light", "dark", "fancy"];
const BASE_STILL_TARGETS = [
  "all-stills",
  "icons",
  "app-store-ios",
  "app-store-ipad",
  "app-store-macos",
  "social",
  "web",
  "youtube",
];
const CANONICAL_STILL_IDS = [
  "icon",
  "icon-mac",
  "social-square",
  "social-portrait",
  "social-wide",
  "og-image",
  "yt-thumbnail",
];
const CANONICAL_VIDEO_TARGETS = [
  "all-videos",
  "ios-preview",
  "mac-preview",
  "promo-vertical",
  "demo-wide",
];

function compareVersionsDesc(a, b) {
  const pa = a.replace(/^v/i, "").split(".").map((n) => Number.parseInt(n, 10));
  const pb = b.replace(/^v/i, "").split(".").map((n) => Number.parseInt(n, 10));
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i += 1) {
    const na = Number.isFinite(pa[i]) ? pa[i] : 0;
    const nb = Number.isFinite(pb[i]) ? pb[i] : 0;
    if (na !== nb) return nb - na;
  }
  return a.localeCompare(b);
}

function formatYamlOption(value, { alwaysQuote = false } = {}) {
  if (alwaysQuote || /^[0-9]+(\.[0-9]+)*$/.test(value)) {
    return `"${value}"`;
  }
  return value;
}

/**
 * Replaces the `options:` list for specified `workflow_dispatch.inputs.<name>` blocks in a YAML file.
 */
function replaceWorkflowOptions(content, updates) {
  const lines = content.split(/\r?\n/);
  const out = [];
  let inDispatchInputs = false;
  let inputsIndent = -1;
  let currentInput = null;
  let skippingOptionsIndent = -1;

  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    const trimmed = line.trim();
    const indent = line.length - line.trimStart().length;

    if (skippingOptionsIndent !== -1) {
      if (trimmed && indent > skippingOptionsIndent && trimmed.startsWith("- ")) {
        continue;
      }
      skippingOptionsIndent = -1;
    }

    if (trimmed === "inputs:" && indent <= 4) {
      inDispatchInputs = true;
      inputsIndent = indent;
      currentInput = null;
      out.push(line);
      continue;
    }

    if (inDispatchInputs && trimmed && indent <= inputsIndent) {
      inDispatchInputs = false;
      currentInput = null;
    }

    if (inDispatchInputs && indent === inputsIndent + 2 && trimmed.endsWith(":")) {
      currentInput = trimmed.slice(0, -1);
      out.push(line);
      continue;
    }

    if (inDispatchInputs && currentInput && trimmed === "options:" && updates[currentInput]) {
      out.push(line);
      const { values, alwaysQuote } = updates[currentInput];
      const itemIndent = " ".repeat(indent + 2);
      for (const val of values) {
        out.push(`${itemIndent}- ${formatYamlOption(val, { alwaysQuote })}`);
      }
      skippingOptionsIndent = indent;
      continue;
    }

    out.push(line);
  }

  return out.join("\n");
}

export function syncWorkflowsAndRoot({ checkOnly = false } = {}) {
  const apps = discoverApps();
  if (apps.length === 0) {
    throw new Error("No apps discovered under apps/.");
  }

  const appSlugs = apps.map((a) => a.slug);

  const versionSet = new Set();
  const variantSet = new Set();
  const stillIdSet = new Set(CANONICAL_STILL_IDS);
  const videoTargetSet = new Set(CANONICAL_VIDEO_TARGETS);

  for (const app of apps) {
    for (const list of Object.values(app.config.versions ?? {})) {
      for (const v of list ?? []) versionSet.add(String(v));
    }
    for (const list of Object.values(app.config.variants ?? {})) {
      for (const v of list ?? []) variantSet.add(String(v));
    }
    for (const list of Object.values(app.config.stills ?? {})) {
      for (const id of list ?? []) stillIdSet.add(String(id));
    }
    for (const [videoId, vCfg] of Object.entries(app.config.videos ?? {})) {
      if (vCfg?.enabled) videoTargetSet.add(videoId);
    }
  }

  const versions = ["active", ...Array.from(versionSet).sort(compareVersionsDesc)];
  const orderedVariants = [
    ...PREFERRED_VARIANT_ORDER.filter((v) => variantSet.has(v)),
    ...Array.from(variantSet)
      .filter((v) => !PREFERRED_VARIANT_ORDER.includes(v))
      .sort(),
  ];
  const variants = ["all", ...orderedVariants];
  const stillTargets = [
    ...BASE_STILL_TARGETS,
    ...CANONICAL_STILL_IDS.filter((id) => stillIdSet.has(id)),
    ...Array.from(stillIdSet)
      .filter((id) => !CANONICAL_STILL_IDS.includes(id))
      .sort(),
  ];
  const videoTargets = [
    ...CANONICAL_VIDEO_TARGETS,
    ...Array.from(videoTargetSet)
      .filter((id) => !CANONICAL_VIDEO_TARGETS.includes(id))
      .sort(),
  ];

  const wfDir = path.join(REPO_ROOT, ".github/workflows");
  const workflowSpecs = [
    {
      file: path.join(wfDir, "render-stills.yml"),
      updates: {
        app: { values: appSlugs, alwaysQuote: false },
        target: { values: stillTargets, alwaysQuote: false },
        version: { values: versions, alwaysQuote: false },
        variant: { values: variants, alwaysQuote: false },
      },
    },
    {
      file: path.join(wfDir, "render-video.yml"),
      updates: {
        app: { values: appSlugs, alwaysQuote: false },
        target: { values: videoTargets, alwaysQuote: false },
      },
    },
    {
      file: path.join(wfDir, "render-launch-kit.yml"),
      updates: {
        app: { values: appSlugs, alwaysQuote: false },
        version: { values: versions, alwaysQuote: false },
        variant: { values: variants, alwaysQuote: false },
      },
    },
  ];

  const changed = [];

  for (const spec of workflowSpecs) {
    const before = fs.readFileSync(spec.file, "utf8");
    const after = replaceWorkflowOptions(before, spec.updates);
    if (before !== after) {
      changed.push(path.relative(REPO_ROOT, spec.file));
      if (!checkOnly) {
        fs.writeFileSync(spec.file, after);
      }
    }
  }

  // Sync root package.json scripts (`dev:<slug>` and `typecheck`)
  const rootPkgPath = path.join(REPO_ROOT, "package.json");
  const rootBefore = fs.readFileSync(rootPkgPath, "utf8");
  const rootPkg = JSON.parse(rootBefore);
  rootPkg.scripts = rootPkg.scripts ?? {};

  for (const slug of appSlugs) {
    rootPkg.scripts[`dev:${slug}`] = `node packages/cli/src/studio.mjs --app ${slug}`;
  }

  const tsconfigTargets = [
    "packages/core/tsconfig.json",
    ...appSlugs.map((slug) => `apps/${slug}/tsconfig.json`),
    ...(fs.existsSync(path.join(REPO_ROOT, "apps/_template/tsconfig.json"))
      ? ["apps/_template/tsconfig.json"]
      : []),
  ];
  rootPkg.scripts.typecheck = tsconfigTargets
    .map((cfg) => `tsc -p ${cfg} --noEmit`)
    .join(" && ");

  const rootAfter = `${JSON.stringify(rootPkg, null, 2)}\n`;
  if (rootBefore !== rootAfter) {
    changed.push("package.json");
    if (!checkOnly) {
      fs.writeFileSync(rootPkgPath, rootAfter);
    }
  }

  return { changed, appSlugs, versions, variants, stillTargets, videoTargets };
}

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const checkOnly = Boolean(args.check);
  const res = syncWorkflowsAndRoot({ checkOnly });

  if (checkOnly) {
    if (res.changed.length > 0) {
      console.error(
        `Workflows or package.json are out of sync with apps/*/app.config.json:\n  - ${res.changed.join("\n  - ")}\nRun: node packages/cli/src/sync-workflows.mjs`
      );
      process.exit(1);
    }
    console.log("Workflows and root package.json are in sync.");
    return;
  }

  if (res.changed.length === 0) {
    console.log("Already in sync (no files changed).");
  } else {
    console.log(`Synced:\n  - ${res.changed.join("\n  - ")}`);
  }
}

const isMain =
  process.argv[1] &&
  path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));

if (isMain) {
  try {
    main();
  } catch (err) {
    console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
    process.exit(1);
  }
}
