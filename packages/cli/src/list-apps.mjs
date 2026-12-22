import process from "node:process";
import {
  discoverApps,
  loadApp,
  parseCliArgs,
  VIDEO_FORMATS,
} from "./lib/workspace.mjs";

function main() {
  const args = parseCliArgs(process.argv.slice(2));

  if (args["video-matrix"]) {
    const app = loadApp(String(args.app ?? ""));
    const videoArg = String(args.video ?? args.target ?? "all");
    const formatArg = String(args.format ?? "all");

    if (formatArg !== "all" && !VIDEO_FORMATS.has(formatArg)) {
      throw new Error(
        `Invalid --format "${formatArg}". Expected all, portrait, landscape, or square.`
      );
    }

    const entries = Object.entries(app.config.videos ?? {}).filter(
      ([, cfg]) => cfg && cfg.enabled
    );

    const matrix = [];
    for (const [videoId, cfg] of entries) {
      if (videoArg !== "all" && videoId !== videoArg) continue;
      const formats = Array.isArray(cfg.formats) && cfg.formats.length > 0
        ? cfg.formats
        : ["landscape"];
      for (const fmt of formats) {
        if (formatArg !== "all" && fmt !== formatArg) continue;
        matrix.push({ video: videoId, format: fmt });
      }
    }

    if (matrix.length === 0) {
      const enabledDesc =
        entries
          .map(([id, c]) => `${id}(${(c.formats ?? []).join("/")})`)
          .join(", ") || "(none)";
      throw new Error(
        `No enabled video matching video="${videoArg}" format="${formatArg}" for app "${app.slug}". Enabled: ${enabledDesc}`
      );
    }

    process.stdout.write(JSON.stringify(matrix));
    return;
  }

  const apps = discoverApps({
    includeTemplate: Boolean(args["include-template"]),
  });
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
            .map(([id, cfg]) => ({ id, formats: cfg.formats ?? [] })),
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
      .map(([id, cfg]) => `${id}(${(cfg.formats ?? []).join("/")})`)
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
