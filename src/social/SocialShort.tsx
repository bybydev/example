import React from "react";
import type { ClipInfo } from "../lib/timeline";
import { ShortFrame } from "./ShortFrame";
import { resolveShortRange } from "./config";
import type { SocialShortSpec } from "./config";
import { McpVsSkillsShort } from "./shorts/McpVsSkillsShort";
import { StartupTokenMathShort } from "./shorts/StartupTokenMathShort";
import { ZeroContextScriptsShort } from "./shorts/ZeroContextScriptsShort";

export type SocialShortProps = {
  spec: SocialShortSpec;
};

export type PortraitShortSceneProps = {
  clip: ClipInfo;
  startGlobal: number;
};

/**
 * Register bespoke native 1080x1920 portrait Short scenes under `src/social/shorts/`
 * keyed by their `id` from `content/social-assets.json`.
 * Always keep `| undefined` in the map value type to avoid TS2774.
 */
const SHORT_SCENES: Record<string, React.FC<PortraitShortSceneProps> | undefined> = {
  Short01StartupTokenMath: StartupTokenMathShort,
  Short02McpVsSkills: McpVsSkillsShort,
  Short03ZeroContextScripts: ZeroContextScriptsShort,
};

/**
 * Native 1080x1920 vertical Short renderer.
 * Reuses only the voiceover MP3 + Whisper word timings from timeline.json while
 * rendering a bespoke portrait-first visual layout and refined bottom captions.
 */
export const SocialShort: React.FC<SocialShortProps> = ({ spec }) => {
  const { clips, startGlobal, durationInFrames } = resolveShortRange(spec);
  const Scene = SHORT_SCENES[spec.id];
  const primaryClip = clips[0];

  return (
    <ShortFrame
      spec={spec}
      clips={clips}
      startGlobal={startGlobal}
      durationInFrames={durationInFrames}
    >
      {Scene && primaryClip ? <Scene clip={primaryClip} startGlobal={startGlobal} /> : null}
    </ShortFrame>
  );
};
