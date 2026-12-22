import React from "react";
import { AbsoluteFill } from "remotion";
import { BackgroundMusic, useAppFonts } from "@promo-kit/core";
import { BYOKCHAT_FONTS } from "../../theme";
import { Atmosphere } from "./components";
import { V2LandscapeComposition } from "./landscape";
import { V2, V2_FPS, V2_TOTAL_FRAMES } from "./theme";

/**
 * BYOK Chat iOS 1.8 Promo Video v2 (35.0s @ 30fps = 1050 frames).
 *
 * Landscape-only story-first cut kept separate from `ios-1-8-promo` so the
 * original 60s film remains intact for comparison.
 */
export const ByokIos18PromoV2Video: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <AbsoluteFill style={{ background: V2.bg, overflow: "hidden" }}>
      <Atmosphere />
      <V2LandscapeComposition />
      <BackgroundMusic
        src="audio/music.mp3"
        volume={0.36}
        fadeInFrames={18}
        fadeOutFrames={45}
        loop
      />
    </AbsoluteFill>
  );
};

export { V2_FPS, V2_TOTAL_FRAMES };
