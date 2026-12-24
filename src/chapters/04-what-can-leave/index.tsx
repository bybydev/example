import { makeChapter } from "../Scenes";

export const Chapter4 = makeChapter([
  {
    layout: "terminal", title: "report.txt", cues: ["names", "send"],
    labels: ["Failed assertion", "?/projects/aurora/internal", "!Upload blocked"],
  },
  {
    layout: "fork", title: "Network options", cues: ["offline", "proxy"],
    labels: ["Test suite", "!Offline", "?Proxy option"],
  },
  {
    layout: "fork", title: "Registry", cues: ["download", "contents"],
    labels: ["One site", "+Download", "?Inspect upload"],
  },
]);
