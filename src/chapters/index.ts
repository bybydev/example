import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { TheRecipeChapter } from "./02-the-recipe";
import { IntelligenceAndSpeedChapter } from "./03-intelligence-and-speed";
import { CostAndHardwareChapter } from "./04-cost-and-hardware";
import { PrivacyAndControlChapter } from "./05-privacy-and-control";
import { EcosystemAndSetupChapter } from "./06-ecosystem-and-setup";
import { DecisionPlaybookChapter } from "./07-decision-playbook";
import { OutroChapter } from "./08-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-the-recipe": TheRecipeChapter,
  "03-intelligence-and-speed": IntelligenceAndSpeedChapter,
  "04-cost-and-hardware": CostAndHardwareChapter,
  "05-privacy-and-control": PrivacyAndControlChapter,
  "06-ecosystem-and-setup": EcosystemAndSetupChapter,
  "07-decision-playbook": DecisionPlaybookChapter,
  "08-outro": OutroChapter,
};
