import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { parseCliArgs } from "./lib/workspace.mjs";

const GITHUB_RELEASE_MAX_BYTES = 2 * 1024 * 1024 * 1024; // 2 GiB

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const app = String(args.app ?? "");
  const slug = String(args.slug ?? "");
  const inDirs = String(args["in-dirs"] ?? args["in-dir"] ?? "")
    .split(",")
    .map((d) => d.trim())
    .filter(Boolean)
    .map((d) => path.resolve(d));
  const outDir = path.resolve(String(args["out-dir"] ?? "artifacts"));

  if (!app || !slug || inDirs.length === 0) {
    throw new Error(
      "Usage: node packages/cli/src/package-release.mjs --app <slug> --slug <release-slug> --in-dirs <dir1,dir2> [--out-dir artifacts]"
    );
  }

  const kitDir = path.join(outDir, slug);
  fs.rmSync(outDir, { recursive: true, force: true });
  fs.mkdirSync(kitDir, { recursive: true });

  const manifestAssets = [];
  const usedFlatNames = new Set();

  for (const dir of inDirs) {
    const metaPath = path.join(dir, "render-meta.json");
    if (!fs.existsSync(metaPath)) {
      throw new Error(`Missing render-meta.json in ${dir}`);
    }
    const meta = JSON.parse(fs.readFileSync(metaPath, "utf8"));
    for (const asset of meta.assets ?? []) {
      const src = path.join(dir, asset.relativePath);
      if (!fs.existsSync(src)) {
        throw new Error(`Missing rendered asset: ${src}`);
      }

      // 1. Copy into structured kit folder
      const kitDst = path.join(kitDir, asset.relativePath);
      fs.mkdirSync(path.dirname(kitDst), { recursive: true });
      fs.copyFileSync(src, kitDst);

      // 2. Copy flat individual file for GitHub Release preview/download
      const flatBase = asset.relativePath.replace(/[\\/]+/g, "_");
      let flatName = `${app}_${flatBase}`;
      if (usedFlatNames.has(flatName)) {
        flatName = `${app}_${asset.compositionId}_${path.basename(asset.relativePath)}`;
      }
      usedFlatNames.add(flatName);
      fs.copyFileSync(src, path.join(outDir, flatName));

      if (asset.srtRelativePath) {
        const srtSrc = path.join(dir, asset.srtRelativePath);
        if (fs.existsSync(srtSrc)) {
          const srtKitDst = path.join(kitDir, asset.srtRelativePath);
          fs.mkdirSync(path.dirname(srtKitDst), { recursive: true });
          fs.copyFileSync(srtSrc, srtKitDst);
          const srtFlat = `${app}_${asset.srtRelativePath.replace(/[\\/]+/g, "_")}`;
          fs.copyFileSync(srtSrc, path.join(outDir, srtFlat));
        }
      }

      manifestAssets.push({
        ...asset,
        bytes: fs.statSync(src).size,
        releaseFileName: flatName,
      });
    }
  }

  if (manifestAssets.length === 0) {
    throw new Error("No rendered assets found to package.");
  }

  const manifest = {
    app,
    slug,
    generatedAt: new Date().toISOString(),
    sha: process.env.GITHUB_SHA ?? null,
    count: manifestAssets.length,
    assets: manifestAssets,
  };
  fs.writeFileSync(path.join(kitDir, "manifest.json"), JSON.stringify(manifest, null, 2));
  fs.writeFileSync(path.join(outDir, "manifest.json"), JSON.stringify(manifest, null, 2));

  // Create structured zip bundle
  const zipPath = path.join(outDir, `${slug}.zip`);
  execFileSync("zip", ["-r", "-q", zipPath, slug], { cwd: outDir, stdio: "inherit" });

  // Remove unpacked staging folder so `artifacts/*` only contains release files
  fs.rmSync(kitDir, { recursive: true, force: true });

  // Validate GitHub Release asset limits
  const staged = fs
    .readdirSync(outDir)
    .map((name) => path.join(outDir, name))
    .filter((p) => fs.statSync(p).isFile());

  for (const file of staged) {
    const bytes = fs.statSync(file).size;
    if (bytes === 0) {
      throw new Error(`Staged release asset is empty: ${file}`);
    }
    if (bytes >= GITHUB_RELEASE_MAX_BYTES) {
      throw new Error(`Staged release asset exceeds 2 GiB GitHub limit: ${file}`);
    }
  }

  console.log(
    `Packaged ${manifestAssets.length} asset(s) + ${path.basename(zipPath)} + manifest.json into ${outDir}`
  );
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
