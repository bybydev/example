import React from "react";
import { AbsoluteFill, useVideoConfig } from "remotion";
import {
  BackgroundMusic,
  ThumbnailBackground,
  useAppFonts,
} from "@promo-kit/core";
import { BYOKCHAT_FONTS } from "../../theme";
import { LandscapeIos18Composition } from "./formats/landscape";
import { PortraitIos18Composition } from "./formats/portrait";
import { SquareIos18Composition } from "./formats/square";
import { AUBERGINE } from "./theme";

const AUBERGINE_CANVAS_BASE =
  "linear-gradient(160deg, #2D213B 0%, #1F1729 48%, #110C18 100%)";

type PromoFormat = "landscape" | "portrait" | "square";

function detectFormat(width: number, height: number): PromoFormat {
  const ratio = width / height;
  if (ratio > 1.2) return "landscape";
  if (ratio < 0.85) return "portrait";
  return "square";
}

/**
 * BYOK Chat iOS 1.8 Promo Video (60.0s @ 30fps = 1800 frames).
 *
 * Opaque single entry point registered in Root.tsx for all declared formats
 * (`portrait`, `landscape`, `square`). Internally dispatches to dedicated
 * art-directed compositions per aspect ratio while sharing verified data,
 * themes, atomic SwiftUI components, and audio.
 */
export const ByokIos18PromoVideo: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);
  const { width, height } = useVideoConfig();
  const format = detectFormat(width, height);
  // Match remotion-youtube-template grid cell sizing (64px on landscape/square, 56px on portrait)
  // with higher opacity so crisp lines survive aubergine glows + H.264 video compression.
  const gridDivisions = format === "portrait" ? 1080 / 56 : 1080 / 64;

  return (
    <AbsoluteFill style={{ background: AUBERGINE.bg, overflow: "hidden" }}>
      <ThumbnailBackground
        base={AUBERGINE_CANVAS_BASE}
        glowA="#B783F2"
        glowAOpacity={0.34}
        glowB="#6E8BFF"
        glowBOpacity={0.26}
        grid
        gridColor="255,255,255"
        gridOpacity={0.075}
        gridDivisions={gridDivisions}
        animate
      >
        {format === "landscape" ? (
          <LandscapeIos18Composition />
        ) : format === "portrait" ? (
          <PortraitIos18Composition />
        ) : (
          <SquareIos18Composition />
        )}
      </ThumbnailBackground>

      {/* Upbeat promo music bed looping cleanly across the full 60s with smooth fade in/out */}
      <BackgroundMusic
        src="audio/music.mp3"
        volume={0.44}
        fadeInFrames={18}
        fadeOutFrames={48}
        loop
      />
    </AbsoluteFill>
  );
};
