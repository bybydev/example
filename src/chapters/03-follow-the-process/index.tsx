import { makeChapter } from "../Scenes";

export const Chapter3 = makeChapter([
  {
    layout: "flow", title: "", cues: ["test", "child"],
    labels: ["Shell", "Test runner", "Helper"],
  },
  {
    layout: "fork", title: "OS sandbox", cues: ["scripts", "output"],
    labels: ["Processes", "Source · read", "+Output · write"],
  },
  {
    layout: "fork", title: "File requests", cues: ["saved", "refuses"],
    labels: ["Test suite", "+Report saved", "!Notes denied"],
  },
]);
