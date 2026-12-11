import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { FromPromptsChapter } from "./02-from-prompts-to-harnesses";
import { GuidesAndSensorsChapter } from "./03-guides-and-sensors";
import { AnatomyChapter } from "./04-anatomy-of-a-14-point-gain";
import { SteeringLoopChapter } from "./05-the-steering-loop";
import { FirstOuterHarnessChapter } from "./06-your-first-outer-harness";
import { RecapOutroChapter } from "./07-recap-and-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-from-prompts-to-harnesses": FromPromptsChapter,
  "03-guides-and-sensors": GuidesAndSensorsChapter,
  "04-anatomy-of-a-14-point-gain": AnatomyChapter,
  "05-the-steering-loop": SteeringLoopChapter,
  "06-your-first-outer-harness": FirstOuterHarnessChapter,
  "07-recap-and-outro": RecapOutroChapter,
};
