import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  createWebpackOverride,
  loadApp,
  parseCliArgs,
  stagePublicDir,
  VIDEO_IDS,
} from "./lib/workspace.mjs";

const QUALITY_CRF = {
  high: 16,
  standard: 18,
  draft: 24,
};

async function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const app = loadApp(String(args.app ?? ""));
  const target = String(args.target ?? "all-videos");
  const quality = String(args.quality ?? "high");
  const captions = String(args.captions ?? "auto");
  const outDir = path.resolve(
    String(args["out-dir"] ?? path.join("out", `${app.slug}-video-${target}`))
  );

  if (!(quality in QUALITY_CRF)) {
    throw new Error(`Invalid --quality "${quality}". Expected high, standard, or draft.`);
  }
  if (!["auto", "on", "off"].includes(captions)) {
    throw new Error(`Invalid --captions "${captions}". Expected auto, on, or off.`);
  }
  if (target !== "all-videos" && !VIDEO_IDS.has(target)) {
    throw new Error(`Unknown video --target "${target}".`);
  }

  const { bundle } = await import("@remotion/bundler");
  const { getCompositions, renderMedia } = await import("@remotion/renderer");

  const entryPoint = path.join(app.dir, "src/index.ts");
  const publicDir = stagePublicDir(app.slug);

  console.log(`Bundling ${app.slug} video(s) from ${entryPoint}...`);
  const serveUrl = await bundle({
    entryPoint,
    publicDir,
    webpackOverride: createWebpackOverride(),
  });

  const inputProps =
    captions === "auto" ? {} : { showCaptions: captions === "on" };

  const compositions = await getCompositions(serveUrl, { inputProps });
  const allVideos = compositions.filter(
    (comp) => comp.defaultProps?._promoMeta?.kind === "video"
  );

  const selected = allVideos.filter((comp) => {
    const meta = comp.defaultProps._promoMeta;
    if (target === "all-videos") return true;
    return meta.assetId === target || comp.id === target;
  });

  if (selected.length === 0) {
    throw new Error(
      `No registered/enabled video composition matching "${target}" for app "${app.slug}".`
    );
  }

  fs.rmSync(outDir, { recursive: true, force: true });
  fs.mkdirSync(outDir, { recursive: true });

  const crf = QUALITY_CRF[quality];
  const rendered = [];

  for (const comp of selected) {
    const meta = comp.defaultProps._promoMeta;
    const relPath = path.join(meta.outputDir, `${meta.canonicalFileName}.mp4`);
    const absPath = path.join(outDir, relPath);
    fs.mkdirSync(path.dirname(absPath), { recursive: true });

    console.log(
      `Rendering ${comp.id} (${comp.width}x${comp.height}, ${comp.durationInFrames}f @ ${comp.fps}fps, crf=${crf}) -> ${relPath}`
    );

    await renderMedia({
      composition: comp,
      serveUrl,
      codec: "h264",
      audioCodec: "aac",
      pixelFormat: "yuv420p",
      imageFormat: "jpeg",
      crf,
      outputLocation: absPath,
      inputProps,
    });

    const entry = {
      app: app.slug,
      assetId: meta.assetId,
      compositionId: comp.id,
      category: meta.category,
      kind: "video",
      platform: meta.platform ?? null,
      variant: meta.variant ?? "default",
      width: comp.width,
      height: comp.height,
      fps: comp.fps,
      durationInFrames: comp.durationInFrames,
      format: "mp4",
      relativePath: relPath.split(path.sep).join("/"),
      srtRelativePath: null,
    };

    if (meta.srtFile) {
      const srtSrc = path.join(app.dir, meta.srtFile);
      if (fs.existsSync(srtSrc) && fs.statSync(srtSrc).size > 0) {
        const srtRel = path.join(meta.outputDir, `${meta.canonicalFileName}.srt`);
        fs.copyFileSync(srtSrc, path.join(outDir, srtRel));
        entry.srtRelativePath = srtRel.split(path.sep).join("/");
      }
    }

    rendered.push(entry);
    console.log(`  ✓ ${relPath}`);
  }

  fs.writeFileSync(
    path.join(outDir, "render-meta.json"),
    JSON.stringify({ app: app.slug, target, quality, captions, assets: rendered }, null, 2)
  );
  console.log(`Done. Rendered ${rendered.length} video(s).`);
}

main().catch((err) => {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
});
