import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { WriteOnlyChapter } from "./02-write-only-mode";
import { FourMutationsChapter } from "./03-four-debt-mutations";
import { DeathSpiralChapter } from "./04-the-ai-death-spiral";
import { PayingDownChapter } from "./05-paying-down-the-tax";
import { EconomicChapter } from "./06-the-economic-reframe";
import { RecapOutroChapter } from "./07-recap-and-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-write-only-mode": WriteOnlyChapter,
  "03-four-debt-mutations": FourMutationsChapter,
  "04-the-ai-death-spiral": DeathSpiralChapter,
  "05-paying-down-the-tax": PayingDownChapter,
  "06-the-economic-reframe": EconomicChapter,
  "07-recap-and-outro": RecapOutroChapter,
};
