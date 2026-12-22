import React from "react";
import {
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  KineticCopyBlock,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const FEATURED_PROVIDERS = [
  {
    name: "Anthropic",
    model: "Claude Sonnet 5.5",
    icon: "shared/icons/provider-anthropic.svg",
    bg: "#D97757",
    badge: "Default",
  },
  {
    name: "OpenAI",
    model: "GPT & Reasoning",
    icon: "shared/icons/provider-openai.svg",
    bg: "#10A37F",
  },
  {
    name: "Google Gemini",
    model: "Gemini Pro & Flash",
    icon: "shared/icons/provider-gemini.svg",
    bg: "#3B82F6",
  },
  {
    name: "DeepSeek",
    model: "DeepSeek V4 & R1",
    icon: "shared/icons/provider-deepseek.svg",
    bg: "#4D6BFE",
  },
  {
    name: "Vercel AI Gateway",
    model: "New in iOS 1.8",
    icon: "shared/icons/provider-vercel-ai.svg",
    bg: "#18181B",
    badge: "NEW 1.8",
  },
  {
    name: "Ollama & LM Studio",
    model: "Local Wi-Fi Models",
    icon: "shared/icons/provider-ollama.svg",
    bg: "#7C3AED",
    badge: "LOCAL",
  },
] as const;

const EXTRA_ICONS = [
  { icon: "shared/icons/provider-xai.svg", bg: "#18181B" },
  { icon: "shared/icons/provider-mistral.svg", bg: "#F97316" },
  { icon: "shared/icons/provider-openrouter.svg", bg: "#6D28D9" },
  { icon: "shared/icons/provider-groq.svg", bg: "#E11D48" },
  { icon: "shared/icons/provider-qwen.svg", bg: "#6366F1" },
  { icon: "shared/icons/provider-nvidia.svg", bg: "#65A30D" },
  { icon: "shared/icons/provider-lmstudio.svg", bg: "#2563EB" },
] as const;

/**
 * Scene 3 (405-615f, 7.0s):
 * Hybrid real 04-providers.png iPhone + faithful recreated animated Provider Hub
 * with real bundled SVGs, live status dots, Vercel AI Gateway (new in 1.8), & Local AI.
 */
export const ProvidersScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.85 },
  });
  const floatY = Math.sin((frame / 30) * 1.9) * 7;

  return (
    <BeatTransition duration={210} enter="whip-left" exit="whip-up">
      <SfxCue name="whoosh-fast" at={2} volume={0.32} />
      {FEATURED_PROVIDERS.map((_, i) => (
        <SfxCue key={i} name="magnetic-snap" at={16 + i * 11} volume={0.22} />
      ))}
      <SfxCue name="chime-positive" at={96} volume={0.28} />

      <KineticCopyBlock
        eyebrow="18+ Providers · Cloud & Local"
        headlineLines={["All your AI.", "One fast app."]}
        highlightLine={1}
        subtitle="Connect Anthropic, OpenAI, Gemini, DeepSeek, Vercel AI Gateway, OpenRouter, Ollama & LM Studio."
        chips={["18+ Cloud", "Vercel Gateway", "Local Ollama", "Custom API"]}
        accent="#6E8BFF"
        secondaryAccent="#B783F2"
      />

      <FitBox box={L.stage} designWidth={890} designHeight={860}>
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            fontFamily: IOS18_FONT,
          }}
        >
          {/* Real 04-providers.png Phone */}
          <div
            style={{
              position: "absolute",
              left: 10,
              top: 30 + floatY,
              opacity: interpolate(phoneP, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - phoneP) * 70}px) rotate(${interpolate(phoneP, [0, 1], [-8, -2.2], clamp)}deg)`,
            }}
          >
            <FramedPhone
              image="iOS/1.8/04-providers.png"
              width={388}
              finish="black"
              glowColor="rgba(110, 139, 255, 0.38)"
            />
          </div>

          {/* Faithful Recreated Animated Provider Stack */}
          <div
            style={{
              position: "absolute",
              right: 8,
              top: 38,
              width: 468,
              display: "flex",
              flexDirection: "column",
              gap: 14,
            }}
          >
            {FEATURED_PROVIDERS.map((prov, idx) => {
              const p = spring({
                frame: frame - (16 + idx * 11),
                fps,
                config: { damping: 14, stiffness: 190, mass: 0.72 },
              });
              const op = interpolate(frame - (16 + idx * 11), [0, 6], [0, 1], clamp);
              return (
                <div
                  key={prov.name}
                  style={{
                    padding: "14px 18px",
                    borderRadius: 22,
                    background: "rgba(46, 36, 56, 0.92)",
                    border: `1.5px solid ${"badge" in prov && prov.badge === "NEW 1.8" ? "rgba(183,131,242,0.65)" : AUBERGINE.border}`,
                    boxShadow: "0 16px 36px rgba(0,0,0,0.45)",
                    display: "flex",
                    alignItems: "center",
                    gap: 15,
                    opacity: op,
                    transform: `translateX(${(1 - p) * 90}px) scale(${0.92 + 0.08 * p})`,
                  }}
                >
                  <div
                    style={{
                      width: 48,
                      height: 48,
                      borderRadius: 14,
                      background: prov.bg,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      flexShrink: 0,
                      boxShadow: `0 8px 20px ${prov.bg}55`,
                    }}
                  >
                    <Img
                      src={staticFile(prov.icon)}
                      style={{
                        width: 26,
                        height: 26,
                        filter: "brightness(0) invert(1)",
                        display: "block",
                      }}
                    />
                  </div>
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div
                      style={{
                        display: "flex",
                        alignItems: "center",
                        gap: 8,
                      }}
                    >
                      <span
                        style={{
                          fontSize: 20,
                          fontWeight: 800,
                          color: AUBERGINE.ink,
                        }}
                      >
                        {prov.name}
                      </span>
                      <span
                        style={{
                          width: 8,
                          height: 8,
                          borderRadius: 999,
                          background: "#34D399",
                          boxShadow: "0 0 10px #34D399",
                          display: "inline-block",
                        }}
                      />
                    </div>
                    <div
                      style={{
                        fontSize: 15,
                        color: AUBERGINE.sub,
                        marginTop: 2,
                      }}
                    >
                      {prov.model}
                    </div>
                  </div>
                  {"badge" in prov && prov.badge ? (
                    <div
                      style={{
                        padding: "5px 11px",
                        borderRadius: 999,
                        background:
                          prov.badge === "NEW 1.8"
                            ? "linear-gradient(135deg, #B783F2, #6E8BFF)"
                            : "rgba(183, 131, 242, 0.22)",
                        color: prov.badge === "NEW 1.8" ? "#130E1B" : "#EAD8FF",
                        fontFamily: IOS18_MONO,
                        fontSize: 12,
                        fontWeight: 800,
                        letterSpacing: 0.6,
                      }}
                    >
                      {prov.badge}
                    </div>
                  ) : null}
                </div>
              );
            })}

            {/* Extra Provider Icon Strip */}
            <div
              style={{
                marginTop: 8,
                padding: "14px 18px",
                borderRadius: 22,
                background: "rgba(255,255,255,0.06)",
                border: "1px solid rgba(255,255,255,0.14)",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                opacity: interpolate(frame, [90, 106], [0, 1], clamp),
                transform: `translateY(${interpolate(frame, [90, 106], [24, 0], clamp)}px)`,
              }}
            >
              <div style={{ display: "flex", gap: 10 }}>
                {EXTRA_ICONS.map((ex, i) => (
                  <div
                    key={i}
                    style={{
                      width: 38,
                      height: 38,
                      borderRadius: 11,
                      background: ex.bg,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                    }}
                  >
                    <Img
                      src={staticFile(ex.icon)}
                      style={{
                        width: 21,
                        height: 21,
                        filter: "brightness(0) invert(1)",
                      }}
                    />
                  </div>
                ))}
              </div>
              <div
                style={{
                  fontFamily: IOS18_MONO,
                  fontSize: 14,
                  fontWeight: 700,
                  color: "#EAD8FF",
                }}
              >
                + Custom
              </div>
            </div>
          </div>
        </div>
      </FitBox>
    </BeatTransition>
  );
};
