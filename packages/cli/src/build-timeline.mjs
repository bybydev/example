import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { loadApp, parseCliArgs } from "./lib/workspace.mjs";

function wavSeconds(file) {
  const b = fs.readFileSync(file);
  if (b.toString("ascii", 0, 4) !== "RIFF") return null;
  let o = 12;
  let rate = 0;
  let ch = 1;
  let bits = 16;
  let data = 0;
  while (o + 8 <= b.length) {
    const id = b.toString("ascii", o, o + 4);
    const size = b.readUInt32LE(o + 4);
    if (id === "fmt ") {
      ch = b.readUInt16LE(o + 10);
      rate = b.readUInt32LE(o + 12);
      bits = b.readUInt16LE(o + 22);
    }
    if (id === "data") {
      data = Math.min(size, b.length - o - 8);
      break;
    }
    o += 8 + size + (size % 2);
  }
  return rate > 0 ? data / (rate * ch * (bits / 8)) : null;
}

function audioSeconds(file) {
  if (file.toLowerCase().endsWith(".wav")) {
    const d = wavSeconds(file);
    if (d !== null) return d;
  }
  const out = execFileSync(
    "ffprobe",
    ["-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", file],
    { encoding: "utf8" }
  ).trim();
  const parsed = Number(out);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    throw new Error(`Could not determine audio duration for ${file}`);
  }
  return parsed;
}

function estimateWords(text, dur) {
  const toks = text.split(/\s+/).filter(Boolean);
  const weights = toks.map(
    (t) =>
      t.replace(/[^\w]/g, "").length +
      1.5 +
      (/[.!?]$/.test(t) ? 3 : /[,:;]$/.test(t) ? 1.5 : 0)
  );
  const total = weights.reduce((a, b) => a + b, 0) || 1;
  const t0 = 0.04;
  const span = Math.max(0.2, dur - 0.16);
  let acc = 0;
  return toks.map((t, i) => {
    const s = t0 + (acc / total) * span;
    acc += weights[i];
    const trail = /[.!?]$/.test(t) ? 3 : /[,:;]$/.test(t) ? 1.5 : 0;
    const e = t0 + ((acc - trail) / total) * span;
    return { w: t, s, e };
  });
}

function sidecarWords(file) {
  if (!fs.existsSync(file)) return null;
  try {
    const j = JSON.parse(fs.readFileSync(file, "utf8"));
    const arr = Array.isArray(j)
      ? j
      : j.words || (j.segments || []).flatMap((s) => s.words || []);
    const out = arr
      .map((x) => ({
        w: String(x.word ?? x.text ?? "").trim(),
        s: Number(x.start),
        e: Number(x.end),
      }))
      .filter((x) => x.w && Number.isFinite(x.s) && Number.isFinite(x.e));
    return out.length ? out : null;
  } catch {
    return null;
  }
}

function formatSrtTime(seconds) {
  const ms = Math.max(0, Math.round(seconds * 1000));
  const h = Math.floor(ms / 3600000);
  const m = Math.floor((ms % 3600000) / 60000);
  const s = Math.floor((ms % 60000) / 1000);
  const rem = ms % 1000;
  return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")},${String(rem).padStart(3, "0")}`;
}

function buildSrt(scenes, fps) {
  const blocks = [];
  let idx = 1;
  for (const sc of scenes) {
    if (!sc.text || !sc.voiceFrames) continue;
    const startSec = (sc.start + sc.lead) / fps;
    const endSec = (sc.start + sc.lead + sc.voiceFrames) / fps;
    blocks.push(
      `${idx}\n${formatSrtTime(startSec)} --> ${formatSrtTime(endSec)}\n${sc.text}\n`
    );
    idx += 1;
  }
  return blocks.join("\n");
}

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const app = loadApp(String(args.app ?? ""));
  const contentDir = path.join(
    app.dir,
    String(args["content-dir"] ?? "content/promo")
  );
  const scenesConfigPath = path.join(contentDir, "scenes.json");
  if (!fs.existsSync(scenesConfigPath)) {
    throw new Error(`Missing scenes.json at ${scenesConfigPath}`);
  }

  const cfg = JSON.parse(fs.readFileSync(scenesConfigPath, "utf8"));
  const fps = cfg.fps ?? 30;
  const scriptPath = path.join(contentDir, cfg.scriptFile ?? "script.txt");
  const voRelDir = cfg.voiceoverDir ?? "voiceover";
  const voAbsDir = path.join(app.dir, "public", voRelDir);

  const paras = fs
    .readFileSync(scriptPath, "utf8")
    .split(/\n\s*\n/)
    .map((p) => p.trim())
    .filter(Boolean);

  let cursor = 0;
  const scenes = cfg.scenes.map((sc, i) => {
    const text = paras[i] ?? "";
    const num = String(i + 1).padStart(3, "0");
    const wavPath = path.join(voAbsDir, `${num}.wav`);
    const mp3Path = path.join(voAbsDir, `${num}.mp3`);
    const audioPath = fs.existsSync(wavPath)
      ? wavPath
      : fs.existsSync(mp3Path)
        ? mp3Path
        : null;
    const dur = audioPath ? audioSeconds(audioPath) : 0;
    const lead = Math.round((sc.lead ?? 0.5) * fps);
    const voFrames = Math.ceil(dur * fps);
    const duration = Math.max(
      Math.round((sc.min ?? 3) * fps),
      lead + voFrames + Math.round((sc.tail ?? 0.6) * fps)
    );
    const words = (
      audioPath
        ? sidecarWords(path.join(voAbsDir, `${num}.json`)) ?? estimateWords(text, dur)
        : []
    ).map((w) => ({
      w: w.w,
      s: lead + Math.round(w.s * fps),
      e: lead + Math.max(Math.round(w.e * fps), Math.round(w.s * fps) + 2),
    }));

    const scene = {
      id: sc.id,
      start: cursor,
      duration,
      lead,
      voiceFrames: voFrames,
      voiceFile: audioPath ? `${voRelDir}/${path.basename(audioPath)}` : null,
      text,
      words,
    };
    cursor += duration;
    return scene;
  });

  const timeline = {
    fps,
    width: cfg.width ?? 1080,
    height: cfg.height ?? 1920,
    totalFrames: cursor,
    scenes,
  };

  fs.writeFileSync(
    path.join(contentDir, "timeline.json"),
    JSON.stringify(timeline, null, 2)
  );
  fs.writeFileSync(path.join(contentDir, "subtitles.srt"), buildSrt(scenes, fps));
  console.log(
    `Built timeline for ${app.slug} (${scenes.length} scenes, ${cursor} frames = ${(cursor / fps).toFixed(1)}s)`
  );
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
