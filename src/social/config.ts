import rawConfig from "../../content/social-assets.json";
import { chapterById, clipByParagraph } from "../lib/timeline";
import type { SemanticTone } from "../theme/tokens";

export type SocialStillSpec = {
  id: string;
  slug: string;
  chapterId: string;
  paragraph: number;
  progressInClip: number;
  caption: string;
};

export type SocialShortSpec = {
  id: string;
  slug: string;
  chapterId: string;
  paragraphs: number[];
  eyebrow: string;
  hookLine1: string;
  hookLine2: string;
  tone: SemanticTone;
};

export type SocialAssetsConfig = {
  schemaVersion: number;
  stills: SocialStillSpec[];
  shorts: SocialShortSpec[];
};

export const socialAssets = rawConfig as unknown as SocialAssetsConfig;

/** Resolves the chapter-local target frame for a social still. */
export const resolveStillFrame = (spec: SocialStillSpec): number => {
  const chapter = chapterById(spec.chapterId);
  const clip = clipByParagraph(spec.paragraph);
  const clamped = Math.max(0.05, Math.min(0.95, spec.progressInClip));
  const localStart = Math.max(0, clip.startFrame - chapter.startFrame);
  return Math.min(
    Math.max(0, chapter.durationInFrames - 2),
    localStart + Math.round(clip.durationInFrames * clamped)
  );
};

/** Resolves the contiguous local window and global timing for a vertical Short. */
export const resolveShortRange = (spec: SocialShortSpec) => {
  const chapter = chapterById(spec.chapterId);
  const clips = spec.paragraphs.map((p) => clipByParagraph(p));
  const firstClip = clips[0];
  const lastClip = clips[clips.length - 1];
  const startGlobal = firstClip.startFrame;
  const endGlobal = lastClip.startFrame + lastClip.durationInFrames;
  const localStart = Math.max(0, startGlobal - chapter.startFrame);
  const durationInFrames = Math.max(30, endGlobal - startGlobal);

  return {
    chapter,
    clips,
    startGlobal,
    localStart,
    durationInFrames,
  };
};
