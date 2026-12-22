import React from "react";
import { useVideoConfig } from "remotion";

export type StageMode = "portrait" | "landscape" | "square";

export type BoxRect = {
  x: number;
  y: number;
  w: number;
  h: number;
};

export type PromoStageLayout = {
  mode: StageMode;
  width: number;
  height: number;
  /** Copy column / header zone */
  copy: BoxRect;
  copyAlign: "left" | "center";
  /** Visual showcase stage (phones, recreated SwiftUI cards, carousels) */
  stage: BoxRect;
  /** Safe centered zone for full-stage scenes (Hook, Montage, Finale) */
  safe: BoxRect;
  headlineSize: number;
  subSize: number;
  eyebrowSize: number;
};

/**
 * Computes responsive layout zones for all 3 standard formats:
 * - portrait  (1080x1920): clears top ~160px and bottom ~370px for Reels/Shorts/TikTok overlays
 * - landscape (1920x1080): asymmetric editorial split (copy left, visual stage right)
 * - square    (1080x1080): compact top copy + wide visual stage below
 */
export function usePromoLayout(): PromoStageLayout {
  const { width, height } = useVideoConfig();
  const ratio = width / height;

  if (ratio > 1.25) {
    return {
      mode: "landscape",
      width,
      height,
      copy: { x: 104, y: 120, w: 740, h: 840 },
      copyAlign: "left",
      stage: { x: 890, y: 68, w: 940, h: 944 },
      safe: { x: 96, y: 64, w: width - 192, h: height - 128 },
      headlineSize: 82,
      subSize: 28,
      eyebrowSize: 19,
    };
  }

  if (ratio < 0.8) {
    // 9:16 portrait — strict Reels/Shorts/TikTok safe zones (top >= 164px, bottom >= 372px)
    return {
      mode: "portrait",
      width,
      height,
      copy: { x: 76, y: 168, w: width - 152, h: 310 },
      copyAlign: "center",
      stage: { x: 56, y: 492, w: width - 112, h: 1048 },
      safe: { x: 64, y: 168, w: width - 128, h: height - 168 - 376 },
      headlineSize: 74,
      subSize: 29,
      eyebrowSize: 20,
    };
  }

  return {
    mode: "square",
    width,
    height,
    copy: { x: 72, y: 48, w: width - 144, h: 215 },
    copyAlign: "center",
    stage: { x: 52, y: 274, w: width - 104, h: 756 },
    safe: { x: 64, y: 56, w: width - 128, h: height - 112 },
    headlineSize: 60,
    subSize: 24,
    eyebrowSize: 17,
  };
}

/**
 * Scales a fixed design-space canvas (designW x designH) to fit cleanly and centered
 * inside any target BoxRect across portrait, landscape, and square formats.
 */
export const FitBox: React.FC<{
  box: BoxRect;
  designWidth: number;
  designHeight: number;
  maxScale?: number;
  children: React.ReactNode;
}> = ({ box, designWidth, designHeight, maxScale = 1.6, children }) => {
  const scale = Math.min(maxScale, box.w / designWidth, box.h / designHeight);
  const scaledW = designWidth * scale;
  const scaledH = designHeight * scale;
  const left = box.x + (box.w - scaledW) / 2;
  const top = box.y + (box.h - scaledH) / 2;

  return (
    <div
      style={{
        position: "absolute",
        left,
        top,
        width: designWidth,
        height: designHeight,
        transform: `scale(${scale})`,
        transformOrigin: "top left",
      }}
    >
      {children}
    </div>
  );
};
