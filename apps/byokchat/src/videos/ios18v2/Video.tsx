import React from "react";
import { AbsoluteFill } from "remotion";
import { BackgroundMusic, useAppFonts } from "@promo-kit/core";
import { BYOKCHAT_FONTS } from "../../theme";
import { Atmosphere, FilmFinish } from "./components";
import { V2LandscapeComposition } from "./landscape";
import { V2, V2_FPS, V2_TOTAL_FRAMES } from "./theme";

/**
 * BYOK Chat iOS 1.8 Promo Video v2 (60.0s @ 30fps = 1800 frames).
 *
 * Landscape-only feature-complete cut kept separate from `ios-1-8-promo`
 * so the original film remains intact for comparison. Opaque-plate scene
 * dissolves, continuous camera glides, anamorphic cut light streaks, animated
 * grain, the upbeat `audio/music.mp3` bed, and beat-matched SFX keep the edit
 * moving like one continuous film.
 */
export const ByokIos18PromoV2Video: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <AbsoluteFill style={{ background: V2.bg, overflow: "hidden" }}>
      <Atmosphere />
      <V2LandscapeComposition />
      <FilmFinish />
      <BackgroundMusic
        src="audio/music.mp3"
        volume={0.42}
        fadeInFrames={12}
        fadeOutFrames={48}
        loop={false}
      />
    </AbsoluteFill>
  );
};

export { V2_FPS, V2_TOTAL_FRAMES };
