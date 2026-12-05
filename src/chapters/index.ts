import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { ProblemChapter } from "./02-problem";
import { ProgressiveDisclosureChapter } from "./03-progressive-disclosure";
import { AnatomyChapter } from "./04-anatomy";
import { EcosystemMapChapter } from "./05-ecosystem-map";
import { AuthoringCraftChapter } from "./06-authoring-craft";
import { BuildFirstSkillChapter } from "./07-build-first-skill";
import { PopularGitHubSkillsChapter } from "./08-popular-github-skills";
import { PortabilitySecurityChapter } from "./09-portability-security";
import { OutroChapter } from "./10-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-problem": ProblemChapter,
  "03-progressive-disclosure": ProgressiveDisclosureChapter,
  "04-anatomy": AnatomyChapter,
  "05-ecosystem-map": EcosystemMapChapter,
  "06-authoring-craft": AuthoringCraftChapter,
  "07-build-first-skill": BuildFirstSkillChapter,
  "08-popular-github-skills": PopularGitHubSkillsChapter,
  "09-portability-security": PortabilitySecurityChapter,
  "10-outro": OutroChapter,
};
