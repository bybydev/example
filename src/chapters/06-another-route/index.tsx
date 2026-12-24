import { makeChapter } from "../Scenes";

export const Chapter6 = makeChapter([
  {
    layout: "fork", title: "Private notebook", cues: ["switch", "predict"],
    labels: ["!Shell denied", "?Built-in Read", "?Access?"],
  },
  {
    layout: "fork", title: "Same file", cues: ["around", "rules"],
    labels: ["Notebook", "!Shell policy", "?Reader rules"],
  },
  {
    layout: "flow", title: "", cues: ["branch", "credential"],
    labels: ["Hosted Git", "?Branch check", "+Credential"],
  },
]);
