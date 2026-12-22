import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  createWebpackOverride,
  loadApp,
  parseCliArgs,
  stagePublicDir,
  STANDALONE_STILL_IDS,
  STILL_CATEGORIES,
} from "./lib/workspace.mjs";

const VALID_FORMATS = new Set(["png", "jpeg"]);

async function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const app = loadApp(String(args.app ?? ""));
  const target = String(args.target ?? "all-stills");
  const versionArg = String(args.version ?? "active");
  const variantArg = String(args.variant ?? "all");
  const format = String(args.format ?? "png");
  const outDir = path.resolve(
    String(args["out-dir"] ?? path.join("out", `${app.slug}-stills`))
  );

  if (!VALID_FORMATS.has(format)) {
    throw new Error(`Invalid --format "${format}". Expected png or jpeg.`);
  }
  if (
    target !== "all-stills" &&
    target !== "all-screenshots" &&
    target !== "all-marketing" &&
    !STILL_CATEGORIES.has(target) &&
    !STANDALONE_STILL_IDS.has(target)
  ) {
    throw new Error(`Unknown still --target "${target}".`);
  }

  const { bundle } = await import("@remotion/bundler");
  const { getCompositions, renderStill } = await import("@remotion/renderer");

  const entryPoint = path.join(app.dir, "src/index.ts");
  const publicDir = stagePublicDir(app.slug);

  console.log(`Bundling ${app.slug} stills from ${entryPoint}...`);
  const serveUrl = await bundle({
    entryPoint,
    publicDir,
    webpackOverride: createWebpackOverride(),
  });

  const compositions = await getCompositions(serveUrl);
  const allStills = compositions.filter(
    (comp) => comp.defaultProps?._promoMeta?.kind === "still"
  );

  const selected = allStills.filter((comp) => {
    const meta = comp.defaultProps._promoMeta;

    // 1. Target filter
    if (target === "all-screenshots") {
      if (!meta.platform) return false;
    } else if (target === "all-marketing") {
      if (meta.platform) return false;
    } else if (target !== "all-stills") {
      if (STILL_CATEGORIES.has(target)) {
        if (meta.category !== target) return false;
      } else if (meta.assetId !== target) {
        return false;
      }
    }

    // 2. Version filter (applies to versioned App Store screenshots)
    if (meta.version && meta.platform) {
      const wantedVersion =
        versionArg === "active"
          ? app.config.activeVersion?.[meta.platform]
          : versionArg;
      if (wantedVersion && meta.version !== wantedVersion) {
        return false;
      }
    }

    // 3. Variant filter
    if (variantArg !== "all") {
      if (meta.platform) {
        if (meta.variant !== variantArg) return false;
      } else {
        // Standalone icons/marketing stills fall back to "default" if no variant-specific still exists
        const hasExactVariant = allStills.some(
          (other) =>
            other.defaultProps._promoMeta.assetId === meta.assetId &&
            other.defaultProps._promoMeta.variant === variantArg
        );
        const expected = hasExactVariant ? variantArg : "default";
        if (meta.variant !== expected) return false;
      }
    }

    return true;
  });

  if (selected.length === 0) {
    throw new Error(
      `No matching stills for app="${app.slug}", target="${target}", version="${versionArg}", variant="${variantArg}".`
    );
  }

  selected.sort((a, b) => {
    const ma = a.defaultProps._promoMeta;
    const mb = b.defaultProps._promoMeta;
    if (ma.outputDir !== mb.outputDir) return ma.outputDir.localeCompare(mb.outputDir);
    if (ma.variant !== mb.variant) return ma.variant.localeCompare(mb.variant);
    return (ma.index ?? 0) - (mb.index ?? 0) || ma.assetId.localeCompare(mb.assetId);
  });

  // Determine which platform outputDirs have multiple variants or non-default variants
  const variantsByOutputDir = new Map();
  for (const comp of selected) {
    const meta = comp.defaultProps._promoMeta;
    if (!variantsByOutputDir.has(meta.outputDir)) {
      variantsByOutputDir.set(meta.outputDir, new Set());
    }
    variantsByOutputDir.get(meta.outputDir).add(meta.variant);
  }

  fs.rmSync(outDir, { recursive: true, force: true });
  fs.mkdirSync(outDir, { recursive: true });

  const ext = format === "jpeg" ? "jpg" : "png";
  const rendered = [];

  console.log(`Rendering ${selected.length} still(s) for ${app.slug} into ${outDir}...`);
  for (const comp of selected) {
    const meta = comp.defaultProps._promoMeta;
    const dirVariants = variantsByOutputDir.get(meta.outputDir);
    const useVariantSubdir =
      Boolean(meta.platform) &&
      (dirVariants.size > 1 || (dirVariants.size === 1 && meta.variant !== "default"));

    const relDir = useVariantSubdir
      ? path.join(meta.outputDir, meta.variant)
      : meta.outputDir;
    const relPath = path.join(relDir, `${meta.canonicalFileName}.${ext}`);
    const absPath = path.join(outDir, relPath);

    fs.mkdirSync(path.dirname(absPath), { recursive: true });

    await renderStill({
      composition: comp,
      serveUrl,
      output: absPath,
      imageFormat: format,
      ...(format === "jpeg" ? { jpegQuality: 92 } : {}),
    });

    console.log(`  ✓ ${relPath} (${comp.width}x${comp.height}) [${comp.id}]`);
    rendered.push({
      app: app.slug,
      assetId: meta.assetId,
      compositionId: comp.id,
      category: meta.category,
      kind: "still",
      platform: meta.platform ?? null,
      version: meta.version ?? null,
      variant: meta.variant,
      width: comp.width,
      height: comp.height,
      format,
      disallowAlpha: Boolean(meta.disallowAlpha),
      maxBytes: meta.maxBytes ?? null,
      relativePath: relPath.split(path.sep).join("/"),
    });
  }

  fs.writeFileSync(
    path.join(outDir, "render-meta.json"),
    JSON.stringify({ app: app.slug, target, version: versionArg, variant: variantArg, assets: rendered }, null, 2)
  );
  console.log(`Done. Rendered ${rendered.length} still(s).`);
}

main().catch((err) => {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
});
