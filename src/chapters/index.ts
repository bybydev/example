import type React from "react";
import type { ChapterInfo, ClipInfo } from "../lib/timeline";
import { HookChapter } from "./01-hook";
import { A2aVsMcpChapter } from "./02-a2a-vs-mcp";
import { AgentCardChapter } from "./03-agent-card";
import { CorePrimitivesChapter } from "./04-core-primitives";
import { CommunicationChapter } from "./05-communication";
import { BuildYourFirstChapter } from "./06-build-your-first";
import { EcosystemChapter } from "./07-ecosystem";
import { SecurityLimitsChapter } from "./08-security-limits";
import { OutroChapter } from "./09-outro";

export type ChapterComponentProps = {
  chapter: ChapterInfo;
  clips: ClipInfo[];
};

export const CHAPTER_COMPONENTS: Record<string, React.FC<ChapterComponentProps>> = {
  "01-hook": HookChapter,
  "02-a2a-vs-mcp": A2aVsMcpChapter,
  "03-agent-card": AgentCardChapter,
  "04-core-primitives": CorePrimitivesChapter,
  "05-communication": CommunicationChapter,
  "06-build-your-first": BuildYourFirstChapter,
  "07-ecosystem": EcosystemChapter,
  "08-security-limits": SecurityLimitsChapter,
  "09-outro": OutroChapter,
};
