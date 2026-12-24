import { makeChapter } from "../Scenes";

export const Chapter5 = makeChapter([
  {
    layout: "mount", title: "Bind mount", cues: ["share", "save"],
    labels: ["Host", "Container", "+Saved on both"],
  },
  {
    layout: "mount", title: "Read-only source", cues: ["rejects", "separate"],
    labels: ["Source", "!Edit denied", "+Output folder"],
  },
]);
