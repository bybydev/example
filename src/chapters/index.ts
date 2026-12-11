import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { OrgVsDevChapter } from "./02-org-vs-dev";
import { Level1WallChapter } from "./03-level-1-wall";
import { Level2LoopsChapter } from "./04-level-2-loops";
import { Level3PipelinesChapter } from "./05-level-3-pipelines";
import { DarkFactoryChapter } from "./06-level-4-dark-factory";
import { RealCeilingChapter } from "./07-the-real-ceiling";
import { RecapOutroChapter } from "./08-recap-and-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-org-vs-dev": OrgVsDevChapter,
  "03-level-1-wall": Level1WallChapter,
  "04-level-2-loops": Level2LoopsChapter,
  "05-level-3-pipelines": Level3PipelinesChapter,
  "06-level-4-dark-factory": DarkFactoryChapter,
  "07-the-real-ceiling": RealCeilingChapter,
  "08-recap-and-outro": RecapOutroChapter,
};
