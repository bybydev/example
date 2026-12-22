import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { getRuleForAssetId, parseCliArgs, REPO_ROOT } from "./lib/workspace.mjs";

function hasBin(bin) {
  try {
    execFileSync("which", [bin], { stdio: "ignore" });
    return true;
  } catch {
    return false;
  }
}

/**
 * Resolves `ffmpeg` / `ffprobe` from system PATH, falling back to Remotion's bundled
 * `@remotion/compositor-*` binary if system ffmpeg is not installed.
 */
function resolveMediaBin(name) {
  if (hasBin(name)) return name;
  const remotionScope = path.join(REPO_ROOT, "node_modules/@remotion");
  if (fs.existsSync(remotionScope)) {
    const binName = process.platform === "win32" ? `${name}.exe` : name;
    for (const entry of fs.readdirSync(remotionScope)) {
      if (!entry.startsWith("compositor-")) continue;
      const candidate = path.join(remotionScope, entry, binName);
      if (fs.existsSync(candidate)) return candidate;
    }
  }
  return name;
}

const FFMPEG_BIN = resolveMediaBin("ffmpeg");
const FFPROBE_BIN = resolveMediaBin("ffprobe");

function ffprobeJson(filePath) {
  const out = execFileSync(
    FFPROBE_BIN,
    [
      "-v",
      "error",
      "-show_entries",
      "format=duration,size:stream=codec_type,codec_name,width,height,pix_fmt,r_frame_rate",
      "-of",
      "json",
      filePath,
    ],
    { encoding: "utf8" }
  );
  return JSON.parse(out);
}

function parseFrameRate(rateStr) {
  if (!rateStr) return 0;
  const parts = String(rateStr).split("/");
  if (parts.length === 2) {
    const num = Number(parts[0]);
    const den = Number(parts[1]);
    return den ? num / den : 0;
  }
  return Number(rateStr) || 0;
}

function stripPngAlpha(filePath) {
  const tmpPath = `${filePath}.rgb24.png`;
  execFileSync(
    FFMPEG_BIN,
    ["-y", "-v", "error", "-i", filePath, "-vf", "format=rgb24", "-frames:v", "1", tmpPath],
    { stdio: "inherit" }
  );
  fs.renameSync(tmpPath, filePath);
}

function optimizePng(filePath, maxBytes) {
  if (fs.statSync(filePath).size < maxBytes) return;

  // 1. Lossless max-compression PNG first so quality never degrades unnecessarily
  const losslessTmp = `${filePath}.lossless.png`;
  try {
    execFileSync(
      FFMPEG_BIN,
      ["-y", "-v", "error", "-i", filePath, "-frames:v", "1", "-compression_level", "9", losslessTmp],
      { stdio: "inherit" }
    );
    if (fs.statSync(losslessTmp).size < fs.statSync(filePath).size) {
      fs.renameSync(losslessTmp, filePath);
    }
  } finally {
    fs.rmSync(losslessTmp, { force: true });
  }
  if (fs.statSync(filePath).size < maxBytes) return;

  if (hasBin("oxipng")) {
    execFileSync("oxipng", ["-o", "4", "--strip", "safe", filePath], {
      stdio: "inherit",
    });
  }
  if (fs.statSync(filePath).size < maxBytes) return;

  if (hasBin("pngquant")) {
    const tmpPath = `${filePath}.opt.png`;
    execFileSync(
      "pngquant",
      ["--force", "--quality=85-98", "--output", tmpPath, filePath],
      { stdio: "inherit" }
    );
    fs.renameSync(tmpPath, filePath);
  }
  if (fs.statSync(filePath).size < maxBytes) return;

  // Fallback lossless/palette compression via ffmpeg palettegen
  const palettePath = `${filePath}.palette.png`;
  const tmpPath = `${filePath}.pal.png`;
  try {
    execFileSync(
      FFMPEG_BIN,
      ["-y", "-v", "error", "-i", filePath, "-vf", "palettegen=max_colors=256", palettePath],
      { stdio: "inherit" }
    );
    execFileSync(
      FFMPEG_BIN,
      [
        "-y",
        "-v",
        "error",
        "-i",
        filePath,
        "-i",
        palettePath,
        "-lavfi",
        "paletteuse=dither=bayer",
        "-frames:v",
        "1",
        tmpPath,
      ],
      { stdio: "inherit" }
    );
    fs.renameSync(tmpPath, filePath);
  } finally {
    fs.rmSync(palettePath, { force: true });
    fs.rmSync(tmpPath, { force: true });
  }
}

function verifyStill(asset, filePath, errors) {
  const rule = getRuleForAssetId(asset.assetId);
  const isPng = filePath.toLowerCase().endsWith(".png");

  if ((asset.disallowAlpha || rule?.disallowAlpha) && isPng) {
    stripPngAlpha(filePath);
  }

  const maxBytes = asset.maxBytes ?? rule?.maxBytes ?? null;
  if (maxBytes && isPng) {
    optimizePng(filePath, maxBytes);
  }

  const bytes = fs.statSync(filePath).size;
  if (bytes === 0) {
    errors.push(`Empty file: ${asset.relativePath}`);
    return;
  }

  const probe = ffprobeJson(filePath);
  const vStream = (probe.streams ?? []).find((s) => s.codec_type === "video");
  if (!vStream) {
    errors.push(`Could not read image stream: ${asset.relativePath}`);
    return;
  }

  const expectedW = rule?.width ?? asset.width;
  const expectedH = rule?.height ?? asset.height;
  if (vStream.width !== expectedW || vStream.height !== expectedH) {
    errors.push(
      `Dimension mismatch for ${asset.relativePath}: got ${vStream.width}x${vStream.height}, expected ${expectedW}x${expectedH}`
    );
  }

  if ((asset.disallowAlpha || rule?.disallowAlpha) && isPng) {
    const pixFmt = String(vStream.pix_fmt ?? "");
    if (pixFmt.includes("a")) {
      errors.push(
        `Alpha channel still present in App Store PNG ${asset.relativePath} (pix_fmt=${pixFmt})`
      );
    }
  }

  if (maxBytes && bytes >= maxBytes) {
    errors.push(
      `File ${asset.relativePath} exceeds size limit: ${bytes} bytes >= ${maxBytes} bytes`
    );
  }

  console.log(
    `  ✓ still ${asset.relativePath} (${vStream.width}x${vStream.height}, ${vStream.pix_fmt}, ${(bytes / 1024).toFixed(0)} KiB)`
  );
}

function verifyVideo(asset, filePath, errors) {
  const rule = getRuleForAssetId(asset.assetId, asset.videoFormat);
  const bytes = fs.statSync(filePath).size;
  if (bytes === 0) {
    errors.push(`Empty video: ${asset.relativePath}`);
    return;
  }

  const probe = ffprobeJson(filePath);
  const vStream = (probe.streams ?? []).find((s) => s.codec_type === "video");
  const aStream = (probe.streams ?? []).find((s) => s.codec_type === "audio");
  const duration = Number(probe.format?.duration ?? 0);

  if (!vStream) {
    errors.push(`No video stream in ${asset.relativePath}`);
    return;
  }

  const expectedW = rule?.width ?? asset.width;
  const expectedH = rule?.height ?? asset.height;
  if (vStream.width !== expectedW || vStream.height !== expectedH) {
    errors.push(
      `Dimension mismatch for ${asset.relativePath}: got ${vStream.width}x${vStream.height}, expected ${expectedW}x${expectedH}`
    );
  }

  if (vStream.codec_name !== "h264") {
    errors.push(
      `Invalid video codec for ${asset.relativePath}: got ${vStream.codec_name}, expected h264`
    );
  }

  if (vStream.pix_fmt !== "yuv420p") {
    errors.push(
      `Invalid pixel format for ${asset.relativePath}: got ${vStream.pix_fmt}, expected yuv420p`
    );
  }

  const fps = parseFrameRate(vStream.r_frame_rate);
  const expectedFps = rule?.fps ?? 30;
  if (Math.abs(fps - expectedFps) > 0.5) {
    errors.push(
      `Unexpected FPS for ${asset.relativePath}: got ${fps.toFixed(2)}, expected ${expectedFps}`
    );
  }

  if (rule?.requireAudio) {
    if (!aStream) {
      errors.push(
        `Missing required AAC audio stream in ${asset.relativePath} (App Store Connect rejects silent App Previews)`
      );
    } else if (aStream.codec_name !== "aac") {
      errors.push(
        `Invalid audio codec in ${asset.relativePath}: got ${aStream.codec_name}, expected aac`
      );
    }
  }

  if (rule?.minSeconds && duration < rule.minSeconds - 0.1) {
    errors.push(
      `Video ${asset.relativePath} too short: ${duration.toFixed(2)}s < ${rule.minSeconds}s`
    );
  }
  if (rule?.maxSeconds && duration > rule.maxSeconds + 0.1) {
    errors.push(
      `Video ${asset.relativePath} too long: ${duration.toFixed(2)}s > ${rule.maxSeconds}s`
    );
  }

  console.log(
    `  ✓ video ${asset.relativePath} (${vStream.width}x${vStream.height}, ${fps.toFixed(0)}fps, ${duration.toFixed(1)}s, audio=${aStream?.codec_name ?? "none"}, ${(bytes / (1024 * 1024)).toFixed(2)} MiB)`
  );
}

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const rawDirs = String(args.dirs ?? args.dir ?? "");
  const dirs = rawDirs
    .split(",")
    .map((d) => d.trim())
    .filter(Boolean)
    .map((d) => path.resolve(d));

  if (dirs.length === 0) {
    throw new Error("Missing required --dir <path> (or --dirs <a,b>).");
  }

  const errors = [];
  let total = 0;

  for (const dir of dirs) {
    const metaPath = path.join(dir, "render-meta.json");
    if (!fs.existsSync(metaPath)) {
      errors.push(`Missing render-meta.json in ${dir}`);
      continue;
    }
    const meta = JSON.parse(fs.readFileSync(metaPath, "utf8"));
    console.log(`Verifying rendered assets in ${dir}...`);

    for (const asset of meta.assets ?? []) {
      const filePath = path.join(dir, asset.relativePath);
      if (!fs.existsSync(filePath)) {
        errors.push(`Missing rendered file: ${filePath}`);
        continue;
      }
      total += 1;
      if (asset.kind === "video") {
        verifyVideo(asset, filePath, errors);
      } else {
        verifyStill(asset, filePath, errors);
      }
    }
  }

  if (errors.length > 0) {
    for (const err of errors) {
      console.error(`ERROR: ${err}`);
    }
    process.exit(1);
  }

  console.log(`All ${total} rendered asset(s) passed compliance checks.`);
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
