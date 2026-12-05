import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const configPath = path.resolve("content/social-assets.json");
if (!fs.existsSync(configPath)) {
  console.log("No content/social-assets.json found — skipping social assets.");
  process.exit(0);
}

const config = JSON.parse(fs.readFileSync(configPath, "utf8"));
const stills = Array.isArray(config.stills) ? config.stills : [];
const shorts = Array.isArray(config.shorts) ? config.shorts : [];

if (stills.length === 0 && shorts.length === 0) {
  console.log("content/social-assets.json has no stills or shorts configured — skipping.");
  process.exit(0);
}

const outDir = path.resolve("out/social");
fs.mkdirSync(outDir, { recursive: true });

const npxCmd = process.platform === "win32" ? "npx.cmd" : "npx";

for (const still of stills) {
  const outFile = path.join("out/social", `${still.slug}.png`);
  console.log(`Rendering social still: ${still.id} -> ${outFile}`);
  execFileSync(npxCmd, ["remotion", "still", "src/index.ts", still.id, outFile], {
    stdio: "inherit",
  });
}

for (const short of shorts) {
  const outFile = path.join("out/social", `${short.slug}.mp4`);
  console.log(`Rendering vertical Short: ${short.id} -> ${outFile}`);
  execFileSync(npxCmd, ["remotion", "render", "src/index.ts", short.id, outFile], {
    stdio: "inherit",
  });
}
