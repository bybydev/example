import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { clamp } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  KineticCopyBlock,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const WORKSPACE_SLIDES = [
  {
    image: "iOS/1.8/13-projects-list.png",
    finish: "burgundy" as const,
    tag: "PROJECTS",
    caption: "Shared instructions, files & model defaults",
    accent: "#B783F2",
  },
  {
    image: "iOS/1.8/08-project-detail.png",
    finish: "black" as const,
    tag: "PROJECT CONTEXT",
    caption: "Every related chat, file & preset together",
    accent: "#6E8BFF",
  },
  {
    image: "iOS/1.8/14-sidebar.png",
    finish: "burgundy" as const,
    tag: "INSTANT NAVIGATION",
    caption: "Pinned chats, providers, MCP & FTS5 search",
    accent: "#38BDF8",
  },
  {
    image: "iOS/1.8/15-library.png",
    finish: "black" as const,
    tag: "MEDIA & FILE LIBRARY",
    caption: "Search, preview & reuse every attachment",
    accent: "#34D399",
  },
] as const;

/**
 * Scene 5 (840-1065f, 7.5s):
 * Dynamic multi-phone slideshow gliding through 4 real iOS 1.8 workspace screens
 * (Projects List -> Project Detail -> Sidebar -> Library) with spotlight focus & depth parallax.
 */
export const WorkspacesScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  // Smooth stepped carousel index: 0 -> 1 -> 2 -> 3 across 225 frames (~54f per beat)
  const stepDuration = 54;
  const activeIdx = Math.min(3, Math.floor(frame / stepDuration));
  const s1 = spring({
    frame: frame - stepDuration,
    fps,
    config: { damping: 16, stiffness: 145, mass: 0.85 },
  });
  const s2 = spring({
    frame: frame - stepDuration * 2,
    fps,
    config: { damping: 16, stiffness: 145, mass: 0.85 },
  });
  const s3 = spring({
    frame: frame - stepDuration * 3,
    fps,
    config: { damping: 16, stiffness: 145, mass: 0.85 },
  });
  const focusPos = s1 + s2 + s3; // smoothly interpolates 0 -> 1 -> 2 -> 3

  const current = WORKSPACE_SLIDES[activeIdx];
  const floatY = Math.sin((frame / 30) * 2.0) * 6;

  return (
    <BeatTransition duration={225} enter="whip-left" exit="whip-up">
      <SfxCue name="whoosh-soft" at={2} volume={0.28} />
      <SfxCue name="slide" at={stepDuration} volume={0.28} />
      <SfxCue name="slide" at={stepDuration * 2} volume={0.28} />
      <SfxCue name="slide" at={stepDuration * 3} volume={0.28} />

      <KineticCopyBlock
        eyebrow="Organized Workspace"
        headlineLines={["Projects, Sidebar", "& File Library."]}
        highlightLine={1}
        subtitle="Keep chats, instructions, files, and screenshots structured and searchable across every session."
        chips={["Projects", "Pinned Chats", "FTS5 Search", "File Library"]}
        accent={current.accent}
        secondaryAccent="#B783F2"
      />

      <FitBox box={L.stage} designWidth={920} designHeight={880}>
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            overflow: "hidden",
            fontFamily: IOS18_FONT,
          }}
        >
          {/* Fanned Horizontal Phone Carousel */}
          {WORKSPACE_SLIDES.map((slide, idx) => {
            const dist = idx - focusPos; // 0 when centered
            const absDist = Math.abs(dist);
            const x = 276 + dist * 350;
            const y = 26 + absDist * 46 + (idx === activeIdx ? floatY : -floatY * 0.4);
            const scale = interpolate(absDist, [0, 1, 2], [1, 0.8, 0.65], clamp);
            const opacity = interpolate(absDist, [0, 1.15, 2.2], [1, 0.56, 0.12], clamp);
            const rotate = dist * 5.2;
            const zIndex = Math.round(10 - absDist * 3);

            return (
              <div
                key={slide.image}
                style={{
                  position: "absolute",
                  left: x,
                  top: y,
                  transform: `scale(${scale}) rotate(${rotate}deg)`,
                  transformOrigin: "center top",
                  opacity,
                  zIndex,
                }}
              >
                <FramedPhone
                  image={slide.image}
                  width={368}
                  finish={slide.finish}
                  glowColor={
                    absDist < 0.45 ? `${slide.accent}66` : "rgba(0,0,0,0.2)"
                  }
                />
              </div>
            );
          })}

          {/* Active Slide Floating Caption Pill */}
          <div
            style={{
              position: "absolute",
              left: "50%",
              bottom: 18,
              transform: "translateX(-50%)",
              zIndex: 20,
              padding: "14px 26px",
              borderRadius: 999,
              background: "rgba(21, 15, 30, 0.92)",
              border: `1.5px solid ${current.accent}88`,
              boxShadow: "0 18px 46px rgba(0,0,0,0.65)",
              display: "flex",
              alignItems: "center",
              gap: 14,
              whiteSpace: "nowrap",
            }}
          >
            <span
              style={{
                padding: "4px 12px",
                borderRadius: 999,
                background: current.accent,
                color: "#130E1B",
                fontFamily: IOS18_MONO,
                fontSize: 13,
                fontWeight: 800,
                letterSpacing: 1,
              }}
            >
              {current.tag}
            </span>
            <span
              style={{
                fontSize: 18,
                fontWeight: 600,
                color: AUBERGINE.ink,
              }}
            >
              {current.caption}
            </span>
          </div>

          {/* 4-dot progress rail */}
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: 4,
              transform: "translateX(-50%)",
              zIndex: 20,
              display: "flex",
              gap: 8,
            }}
          >
            {WORKSPACE_SLIDES.map((s, idx) => {
              const active = idx === activeIdx;
              return (
                <div
                  key={s.tag}
                  style={{
                    width: active ? 32 : 9,
                    height: 9,
                    borderRadius: 999,
                    background: active ? s.accent : "rgba(255,255,255,0.24)",
                  }}
                />
              );
            })}
          </div>
        </div>
      </FitBox>
    </BeatTransition>
  );
};
