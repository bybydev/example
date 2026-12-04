import React from "react";
import type { ClipInfo } from "../lib/timeline";
import { ShortFrame } from "./ShortFrame";
import { resolveShortRange } from "./config";
import type { SocialShortSpec } from "./config";
import { Short01OpenWeightMyth } from "./shorts/Short01OpenWeightMyth";
import { Short02CostCrossover } from "./shorts/Short02CostCrossover";
import { Short03HybridRouter } from "./shorts/Short03HybridRouter";

export type SocialShortProps = {
  spec: SocialShortSpec;
};

type PortraitShortSceneProps = {
  clip: ClipInfo;
  startGlobal: number;
};

const SHORT_SCENES: Record<string, React.FC<PortraitShortSceneProps> | undefined> = {
  Short01OpenWeightMyth,
  Short02CostCrossover,
  Short03HybridRouter,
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
