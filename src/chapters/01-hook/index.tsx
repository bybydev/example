import { makeChapter } from "../Scenes";

export const Chapter1 = makeChapter([
  {
    layout: "terminal", title: "$ test --diagnostics", cues: ["report", "denied"],
    labels: ["+42 tests passed", "+report.txt saved", "!/private/notes   Permission denied"],
  },
  {
    layout: "fork", title: "One click", cues: ["decided", "sandbox"],
    labels: ["?Allow tests", "+Write report", "!Read notes"],
  },
]);
