import React from "react";
import { Sequence, useVideoConfig } from "remotion";
import { brandSting } from "../lib/timeline";
import { BrandSting } from "./BrandSting";

/**
 * Global, timeline-driven Spokio Studio brand sting layer.
 *
 * Mounted once in `src/Video.tsx` above chapters and Stage chrome.
 * Do NOT import or mount manually inside any chapter — configure via
 * `video.config.json -> brandSting` and run `mycli remotion timeline`.
 */
export const BrandStingLayer: React.FC<{ offsetFrame?: number }> = ({
  offsetFrame = 0,
}) => {
  const { durationInFrames: compositionFrames } = useVideoConfig();

  if (!brandSting) {
    return null;
  }

  const localStart = brandSting.startFrame - offsetFrame;
  const localEnd = localStart + brandSting.durationInFrames;
  if (localEnd <= 0 || localStart >= compositionFrames) {
    return null;
  }

  return (
    <Sequence
      from={localStart}
      durationInFrames={brandSting.durationInFrames}
      name="Brand Sting"
    >
      <BrandSting
        durationInFrames={brandSting.durationInFrames}
        exitFrames={brandSting.exitOverlapFrames}
        sound={brandSting.sound}
        volume={brandSting.volume}
      />
    </Sequence>
  );
};
