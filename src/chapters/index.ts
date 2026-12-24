import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { RowChapter } from "./02-row";
import { TilesChapter } from "./03-tiles";
import { MergeChapter } from "./04-merge";
import { PayoffChapter } from "./05-payoff";
import { OutroChapter } from "./06-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-row": RowChapter,
  "03-tiles": TilesChapter,
  "04-merge": MergeChapter,
  "05-payoff": PayoffChapter,
  "06-outro": OutroChapter,
};
