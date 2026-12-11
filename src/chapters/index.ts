import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { DataGapChapter } from "./02-the-data-gap";
import { CognitiveCeilingChapter } from "./03-cognitive-ceiling";
import { BotsChapter } from "./04-why-ai-bots-arent-enough";
import { RedesigningReviewChapter } from "./05-redesigning-review";
import { MeasuringChapter } from "./06-measuring-what-matters";
import { RecapOutroChapter } from "./07-recap-and-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-the-data-gap": DataGapChapter,
  "03-cognitive-ceiling": CognitiveCeilingChapter,
  "04-why-ai-bots-arent-enough": BotsChapter,
  "05-redesigning-review": RedesigningReviewChapter,
  "06-measuring-what-matters": MeasuringChapter,
  "07-recap-and-outro": RecapOutroChapter,
};
