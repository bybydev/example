import { makeChapter } from "../Scenes";

export const Chapter7 = makeChapter([
  {
    layout: "flow", title: "Missing package", cues: ["fetch", "registry"],
    labels: ["?Test paused", "Fetch once", "+Registry"],
  },
  {
    layout: "terminal", title: "Review the change", cues: ["close", "diff"],
    labels: ["Package cached", "+Network closed", "?git diff"],
  },
]);
