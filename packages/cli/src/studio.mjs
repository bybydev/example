import { spawn } from "node:child_process";
import path from "node:path";
import process from "node:process";
import { loadApp, parseCliArgs, stagePublicDir } from "./lib/workspace.mjs";

function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const app = loadApp(String(args.app ?? ""));
  const publicDir = stagePublicDir(app.slug);
  const entryPoint = path.join(app.dir, "src/index.ts");
  const configFile = path.join(app.dir, "remotion.config.ts");

  const cliArgs = [
    "remotion",
    "studio",
    entryPoint,
    "--public-dir",
    publicDir,
    "--config",
    configFile,
  ];

  console.log(`Launching Remotion Studio for ${app.slug}...`);
  const npxCmd = process.platform === "win32" ? "npx.cmd" : "npx";
  const child = spawn(npxCmd, cliArgs, { stdio: "inherit" });
  child.on("exit", (code) => process.exit(code ?? 0));
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
