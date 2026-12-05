import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { BlueprintChapter } from "./02-blueprint";
import { SpecsContextChapter } from "./03-specs-context";
import { ExecutionChapter } from "./04-execution";
import { VerificationChapter } from "./05-verification";
import { BuildMiniFactoryChapter } from "./06-build-mini-factory";
import { EcosystemGuardrailsChapter } from "./07-ecosystem-guardrails";
import { OutroChapter } from "./08-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-blueprint": BlueprintChapter,
  "03-specs-context": SpecsContextChapter,
  "04-execution": ExecutionChapter,
  "05-verification": VerificationChapter,
  "06-build-mini-factory": BuildMiniFactoryChapter,
  "07-ecosystem-guardrails": EcosystemGuardrailsChapter,
  "08-outro": OutroChapter,
};
