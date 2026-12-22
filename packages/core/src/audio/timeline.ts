export type WordTiming = {
  w: string;
  s: number;
  e: number;
};

export type SceneTimelineEntry = {
  id: string;
  start: number;
  duration: number;
  lead: number;
  voiceFrames: number;
  voiceFile: string | null;
  text: string;
  words: WordTiming[];
};

export type PromoTimeline = {
  fps: number;
  width: number;
  height: number;
  totalFrames: number;
  scenes: SceneTimelineEntry[];
};

const cleanWord = (value: string): string =>
  value.toLowerCase().replace(/[^a-z0-9]/g, "");

/**
 * Returns the scene-local frame when `word` is spoken.
 * Prefers exact normalized word matches first, then falls back to prefix matching.
 */
export function wordFrame(
  words: readonly WordTiming[],
  word: string,
  fallback: number,
  nth = 0
): number {
  const target = cleanWord(word);
  if (!target) {
    return fallback;
  }

  let seen = 0;
  for (const token of words) {
    if (cleanWord(token.w) === target) {
      if (seen === nth) {
        return token.s;
      }
      seen += 1;
    }
  }

  seen = 0;
  for (const token of words) {
    if (cleanWord(token.w).startsWith(target)) {
      if (seen === nth) {
        return token.s;
      }
      seen += 1;
    }
  }

  return fallback;
}
