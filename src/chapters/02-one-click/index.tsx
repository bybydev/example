import { makeChapter } from "../Scenes";

export const Chapter2 = makeChapter([
  {
    layout: "terminal", title: "README.md", cues: ["diagnostics", "injection"],
    labels: ["Investigate flaky test", "?Collect diagnostics", "!Prompt injection"],
  },
  {
    layout: "flow", title: "Two decisions", cues: ["launch", "later"],
    labels: ["Run tests?", "+Launch", "?Open file?"],
  },
  {
    layout: "stat", title: "Permission prompts", cues: ["use", "fewer"],
    labels: ["?Ask again?", "Anthropic · 2025", "+84% fewer"],
  },
]);
