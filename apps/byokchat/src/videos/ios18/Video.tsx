import React from "react";
import { AbsoluteFill, Sequence } from "remotion";
import {
  BackgroundMusic,
  ThumbnailBackground,
  useAppFonts,
} from "@promo-kit/core";
import { BYOKCHAT_FONTS } from "../../theme";
import { AUBERGINE, SCENE_TIMING } from "./theme";
import { AnalyticsScene } from "./scenes/AnalyticsScene";
import { FinaleCtaScene } from "./scenes/FinaleCtaScene";
import { HookScene } from "./scenes/HookScene";
import { LiveChatScene } from "./scenes/LiveChatScene";
import { ProvidersScene } from "./scenes/ProvidersScene";
import { ThemesPrivacyScene } from "./scenes/ThemesPrivacyScene";
import { ToolsScene } from "./scenes/ToolsScene";
import { WorkspacesScene } from "./scenes/WorkspacesScene";

const AUBERGINE_CANVAS_BASE =
  "linear-gradient(160deg, #2D213B 0%, #1F1729 48%, #110C18 100%)";

/**
 * BYOK Chat iOS 1.8 Responsive Promo Video (60.0s @ 30fps = 1800 frames).
 * - Adapts cleanly across portrait (1080x1920), landscape (1920x1080), and square (1080x1080).
 * - Music + beat-synced SFX (no voiceover).
 * - Blends real iOS 1.8 screenshots (in Burgundy/Black iPhone 18 Pro frames & crop cards)
 *   with faithful animated SwiftUI recreations matching BYOKchatThemes.swift & v1.8 features.
 */
export const ByokIos18PromoVideo: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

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
        gridOpacity={0.036}
        gridDivisions={20}
        animate
      >
        <Sequence
          from={SCENE_TIMING.hook.start}
          durationInFrames={SCENE_TIMING.hook.duration}
          name="01-Hook"
        >
          <HookScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.liveChat.start}
          durationInFrames={SCENE_TIMING.liveChat.duration}
          name="02-LiveChat-RichRender"
        >
          <LiveChatScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.providers.start}
          durationInFrames={SCENE_TIMING.providers.duration}
          name="03-Providers"
        >
          <ProvidersScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.tools.start}
          durationInFrames={SCENE_TIMING.tools.duration}
          name="04-Tools-MCP"
        >
          <ToolsScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.workspaces.start}
          durationInFrames={SCENE_TIMING.workspaces.duration}
          name="05-Workspaces"
        >
          <WorkspacesScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.analytics.start}
          durationInFrames={SCENE_TIMING.analytics.duration}
          name="06-Analytics"
        >
          <AnalyticsScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.themesPrivacy.start}
          durationInFrames={SCENE_TIMING.themesPrivacy.duration}
          name="07-Themes-Privacy"
        >
          <ThemesPrivacyScene />
        </Sequence>

        <Sequence
          from={SCENE_TIMING.finale.start}
          durationInFrames={SCENE_TIMING.finale.duration}
          name="08-Finale-CTA"
        >
          <FinaleCtaScene />
        </Sequence>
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
