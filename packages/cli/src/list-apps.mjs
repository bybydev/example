import process from "node:process";
import { discoverApps, loadApp, parseCliArgs } from "./lib/workspace.mjs";

function main() {
  const args = parseCliArgs(process.argv.slice(2));

  if (args["video-matrix"]) {
    const app = loadApp(String(args.app ?? ""));
    const target = String(args.target ?? "all-videos");
    const enabled = Object.entries(app.config.videos ?? {})
      .filter(([, cfg]) => cfg && cfg.enabled)
      .map(([id]) => id);

    const selected =
      target === "all-videos"
        ? enabled
        : enabled.includes(target)
          ? [target]
          : [];

    if (selected.length === 0) {
      throw new Error(
        `No enabled video target matching "${target}" for app "${app.slug}". Enabled videos: ${enabled.join(", ") || "(none)"}`
      );
    }

    process.stdout.write(JSON.stringify(selected));
    return;
  }

  const apps = discoverApps({ includeTemplate: Boolean(args["include-template"]) });
  if (args.json) {
    console.log(
      JSON.stringify(
        apps.map((a) => ({
          slug: a.slug,
          displayName: a.config.displayName,
          platforms: a.config.platforms,
          activeVersion: a.config.activeVersion,
          versions: a.config.versions,
          variants: a.config.variants,
          enabledVideos: Object.entries(a.config.videos ?? {})
            .filter(([, cfg]) => cfg && cfg.enabled)
            .map(([id]) => id),
        })),
        null,
        2
      )
    );
    return;
  }

  if (apps.length === 0) {
    console.log("No apps discovered under apps/.");
    return;
  }

  for (const app of apps) {
    const platforms = Object.entries(app.config.platforms ?? {})
      .filter(([, enabled]) => enabled)
      .map(([name]) => name)
      .join(", ");
    const videos = Object.entries(app.config.videos ?? {})
      .filter(([, cfg]) => cfg && cfg.enabled)
      .map(([id]) => id)
      .join(", ");
    const versions = Object.entries(app.config.versions ?? {})
      .map(([p, list]) => `${p}:[${list.join(",")}]`)
      .join(" ");
    console.log(
      `${app.slug}\t(${app.config.displayName}) platforms=[${platforms}] ${versions} videos=[${videos || "none"}]`
    );
  }
}

try {
  main();
} catch (err) {
  console.error(`Error: ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
}
