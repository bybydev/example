import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { Chapter1 } from "./01-hook";
import { Chapter2 } from "./02-one-click";
import { Chapter3 } from "./03-follow-the-process";
import { Chapter4 } from "./04-what-can-leave";
import { Chapter5 } from "./05-the-shared-folder";
import { Chapter6 } from "./06-another-route";
import { Chapter7 } from "./07-before-you-approve";
import { Chapter8 } from "./08-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": Chapter1,
  "02-one-click": Chapter2,
  "03-follow-the-process": Chapter3,
  "04-what-can-leave": Chapter4,
  "05-the-shared-folder": Chapter5,
  "06-another-route": Chapter6,
  "07-before-you-approve": Chapter7,
  "08-outro": Chapter8,
};
