import React from "react";
import { AbsoluteFill, Img, Sequence, staticFile } from "remotion";
import { CHAPTER_COMPONENTS } from "../chapters";
import { chapterById, chapterClips } from "../lib/timeline";
import { TOKENS } from "../theme/tokens";
import { SPOKIO_BRAND } from "../ui/BrandSting";
import { resolveStillFrame } from "./config";
import type { SocialStillSpec } from "./config";

export type SocialStillProps = {
  spec: SocialStillSpec;
};

/**
 * Renders a lossless 1920x1080 social share card at a peak diagram frame from an
 * existing chapter, stamped with a subtle Spokio Studio attribution pill inside
 * the bottom safe margin.
 *
 * Registered in `src/Root.tsx` as a 1-frame `<Composition>` at `fps={timeline.fps}`
 * (NOT `<Still>` + `<Freeze>`) so spring physics and frame math match the main timeline.
 */
export const SocialStill: React.FC<SocialStillProps> = ({ spec }) => {
  const chapter = chapterById(spec.chapterId);
  const clips = chapterClips(spec.chapterId);
  const Component = CHAPTER_COMPONENTS[spec.chapterId];
  const targetFrame = resolveStillFrame(spec);

  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background }}>
      {Component ? (
        <Sequence
          from={-targetFrame}
          durationInFrames={chapter.durationInFrames}
          layout="none"
        >
          <Component chapter={chapter} clips={clips} />
        </Sequence>
      ) : null}

      {/* Subtle Spokio Studio attribution badge inside the bottom safe margin */}
      <div
        style={{
          position: "absolute",
          right: 28,
          bottom: 14,
          display: "inline-flex",
          alignItems: "center",
          gap: 10,
          padding: "5px 14px 5px 8px",
          borderRadius: 999,
          backgroundColor: "rgba(15, 23, 42, 0.86)",
          border: `1px solid ${TOKENS.colors.borderStrong}`,
        }}
      >
        <div
          style={{
            width: 26,
            height: 26,
            borderRadius: "50%",
            backgroundColor: SPOKIO_BRAND.peach,
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
            flexShrink: 0,
          }}
        >
          <Img
            src={staticFile("assets/brand/spokio-mascot.svg")}
            style={{ width: 20, height: 20, display: "block" }}
          />
        </div>
        <span
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 15,
            fontWeight: 700,
            color: TOKENS.colors.textSecondary,
            letterSpacing: "0.02em",
          }}
        >
          Spokio Studio
        </span>
      </div>
    </AbsoluteFill>
  );
};
