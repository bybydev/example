import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  discoverApps,
  isDirectory,
  loadApp,
  parseCliArgs,
  REPO_ROOT,
  VIDEO_IDS,
} from "./lib/workspace.mjs";

const WARN_FILE_BYTES = 20 * 1024 * 1024; // 20 MiB
const MAX_FILE_BYTES = 50 * 1024 * 1024; // 50 MiB (standard Git guardrail)

function walkFiles(dirPath) {
  const out = [];
  if (!isDirectory(dirPath)) return out;
  const stack = [dirPath];
  while (stack.length > 0) {
    const current = stack.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      if (entry.name === ".DS_Store") continue;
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

/**
 * Extracts `options:` lists under `workflow_dispatch.inputs.<inputName>` from a workflow YAML file.
 * Keeps zero third-party YAML dependency so validation runs fast in plain Node.
 */
function parseWorkflowChoiceOptions(workflowPath) {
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

function validateApp(app, errors, warnings) {
  const { slug, dir, config } = app;

  if (config.slug !== slug) {
    errors.push(`[${slug}] app.config.json slug "${config.slug}" must match directory name "${slug}".`);
  }

  for (const reqFile of ["package.json", "tsconfig.json", "src/index.ts", "src/Root.tsx"]) {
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

  // Check enabled video prerequisites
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
      const tlJson = path.join(tlDir, "timeline.json");
      if (!fs.existsSync(tlJson)) {
        errors.push(
          `[${slug}] Enabled video "${videoId}" is missing timeline.json: ${path.relative(REPO_ROOT, tlJson)}`
        );
      }
    }
  }

  // Enforce standard-Git binary size guardrails inside public/
  const publicFiles = walkFiles(path.join(dir, "public"));
  for (const file of publicFiles) {
    const bytes = fs.statSync(file).size;
    const rel = path.relative(REPO_ROOT, file);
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
  }
}

function validateWorkflowParity(apps, errors) {
  const wfDir = path.join(REPO_ROOT, ".github/workflows");
  const stillsWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-stills.yml"));
  const videoWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-video.yml"));
  const kitWf = parseWorkflowChoiceOptions(path.join(wfDir, "render-launch-kit.yml"));

  // Check zero free-text string inputs in manual render workflows
  for (const wfName of ["render-stills.yml", "render-video.yml", "render-launch-kit.yml"]) {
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

  for (const app of apps) {
    const { slug, config } = app;

    for (const [name, opts] of [
      ["render-stills.yml", stillsWf.app],
      ["render-video.yml", videoWf.app],
      ["render-launch-kit.yml", kitWf.app],
    ]) {
      if (opts && !opts.includes(slug)) {
        errors.push(`App "${slug}" is not registered in ${name} -> inputs.app.options.`);
      }
    }

    // All declared versions must be registered in render-stills.yml & render-launch-kit.yml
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

  if (!args["skip-workflow-check"]) {
    validateWorkflowParity(targetApps, errors);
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

  console.log(
    `Validated ${targetApps.length} app(s) successfully: ${targetApps.map((a) => a.slug).join(", ")}`
  );
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
