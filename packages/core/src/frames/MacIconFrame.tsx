import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";

export type AppIconStillProps = {
  /** Path relative to app public/ for the 1024x1024 artwork (e.g. "shared/icon.png") */
  iconFile: string;
  /** "ios" renders full-bleed opaque 1024x1024; "macos" renders an 824x824 squircle + drop shadow on transparent 1024x1024 */
  treatment: "ios" | "macos";
  /** Background fallback under the icon (opaque for iOS) */
  backgroundColor?: string;
};

/**
 * Renders either the full-bleed iOS icon copy (`icon`) or the macOS framed squircle copy (`icon-mac`)
 * from the same source mark so both treatments stay visually locked in sync.
 */
export const AppIconStill: React.FC<AppIconStillProps> = ({
  iconFile,
  treatment,
  backgroundColor = "#0B1020",
}) => {
  if (treatment === "ios") {
    return (
      <AbsoluteFill style={{ backgroundColor }}>
        <Img
          src={staticFile(iconFile)}
          style={{ width: "100%", height: "100%", objectFit: "cover", display: "block" }}
        />
      </AbsoluteFill>
    );
  }

  // macOS Big Sur–Sequoia App Icon grid: 824x824 squircle centered in 1024x1024 (~100px margin) with downward shadow.
  return (
    <AbsoluteFill
      style={{
        backgroundColor: "transparent",
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
      }}
    >
      <div
        style={{
          width: 824,
          height: 824,
          borderRadius: 186,
          overflow: "hidden",
          boxShadow:
            "0 28px 54px rgba(0, 0, 0, 0.34), 0 8px 18px rgba(0, 0, 0, 0.22), inset 0 1px 0 rgba(255, 255, 255, 0.22)",
        }}
      >
        <Img
          src={staticFile(iconFile)}
          style={{ width: "100%", height: "100%", objectFit: "cover", display: "block" }}
        />
      </div>
    </AbsoluteFill>
  );
};
