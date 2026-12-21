import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import { useAppFonts } from "../../../shared/fonts";
import { ThumbnailBackground } from "../../../shared/ThumbnailBackground";
import { BYOKCHAT_FONTS, BYOKCHAT_THEME } from "../theme";

const FRAME_ASSETS = {
  burgundy: "apps/BYOKchat/shared/frames/iphone-18-pro-burgundy-portrait.png",
  black: "apps/BYOKchat/shared/frames/iphone-18-pro-black-portrait.png",
} as const;

type FrameVariant = keyof typeof FRAME_ASSETS;

const GRAIN_SVG = `<svg xmlns="http://www.w3.org/2000/svg" width="240" height="240"><filter id="n"><feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" stitchTiles="stitch"/><feColorMatrix type="saturate" values="0"/></filter><rect width="100%" height="100%" filter="url(#n)" opacity="0.6"/></svg>`;
const GRAIN_BACKGROUND = `url("data:image/svg+xml,${encodeURIComponent(GRAIN_SVG)}")`;

export type FancySceneId =
  | "hero"
  | "providers"
  | "rich-render"
  | "tools"
  | "projects"
  | "analytics"
  | "themes"
  | "privacy"
  | "library";

export type IosFancyScreenshotProps = {
  scene: FancySceneId;
  headlineLines: string[];
  highlightLine?: number;
  subheadLines: string[];
  mainImage?: string;
};

/* -------------------------------------------------------------------------- */
/*                             Shared primitives                              */
/* -------------------------------------------------------------------------- */

/**
 * Resolution-independent iPhone 18 Pro frame (source 1350×2760, screen hole
 * 1206×2622 at (72, 69), verified corner clip radius R=165 in source space).
 * Supports cropping off any canvas edge and arbitrary tilt while keeping screen
 * and bezel locked together with zero corner leakage.
 */
const FramedPhone: React.FC<{
  image: string;
  x: number;
  y: number;
  frameWidth: number;
  rotate?: number;
  frame?: FrameVariant;
  shadowColor?: string;
  glowColor?: string;
  zIndex?: number;
}> = ({
  image,
  x,
  y,
  frameWidth,
  rotate = 0,
  frame = "burgundy",
  shadowColor = "rgba(0, 0, 0, 0.56)",
  glowColor,
  zIndex = 3,
}) => {
  const scale = frameWidth / 1350;
  const frameHeight = Math.round(2760 * scale);
  const screenLeft = Math.round(72 * scale);
  const screenTop = Math.round(69 * scale);
  const screenWidth = Math.round(1206 * scale);
  const screenHeight = Math.round(2622 * scale);
  const screenRadius = Math.round(165 * scale);

  return (
    <div
      style={{
        position: "absolute",
        left: x,
        top: y,
        width: frameWidth,
        height: frameHeight,
        zIndex,
        transform: rotate !== 0 ? `rotate(${rotate}deg)` : undefined,
        transformOrigin: "center",
      }}
    >
      <div
        style={{
          position: "absolute",
          left: screenLeft,
          top: screenTop,
          width: screenWidth,
          height: screenHeight,
          borderRadius: screenRadius,
          overflow: "hidden",
          background: "#130E1B",
        }}
      >
        <Img
          src={staticFile(image)}
          style={{
            width: "100%",
            height: "100%",
            borderRadius: screenRadius,
            display: "block",
          }}
        />
      </div>
      <Img
        src={staticFile(FRAME_ASSETS[frame])}
        style={{
          position: "absolute",
          inset: 0,
          width: "100%",
          height: "100%",
          display: "block",
          filter: glowColor
            ? `drop-shadow(0 38px 54px ${shadowColor}) drop-shadow(0 0 70px ${glowColor})`
            : `drop-shadow(0 38px 54px ${shadowColor})`,
        }}
      />
    </div>
  );
};

const RawCropCard: React.FC<{
  image: string;
  cropX: number;
  cropY: number;
  cropW: number;
  cropH: number;
  displayWidth: number;
  radius?: number;
  borderColor?: string;
  shadow?: string;
  sourceWidth?: number;
  sourceHeight?: number;
}> = ({
  image,
  cropX,
  cropY,
  cropW,
  cropH,
  displayWidth,
  radius = 36,
  borderColor = "rgba(255, 255, 255, 0.14)",
  shadow = "0 28px 64px rgba(0, 0, 0, 0.45)",
  sourceWidth = 1206,
  sourceHeight = 2622,
}) => {
  const scale = displayWidth / cropW;
  const displayHeight = Math.round(cropH * scale);

  return (
    <div
      style={{
        position: "relative",
        width: displayWidth,
        height: displayHeight,
        borderRadius: radius,
        overflow: "hidden",
        background: "#1E1629",
        boxShadow: shadow,
        flexShrink: 0,
      }}
    >
      <Img
        src={staticFile(image)}
        style={{
          position: "absolute",
          left: -cropX * scale,
          top: -cropY * scale,
          width: sourceWidth * scale,
          height: sourceHeight * scale,
          maxWidth: "none",
          display: "block",
        }}
      />
      <div
        style={{
          position: "absolute",
          inset: 0,
          borderRadius: radius,
          border: `1.5px solid ${borderColor}`,
          pointerEvents: "none",
        }}
      />
    </div>
  );
};

const EditorialCopy: React.FC<{
  headlineLines: string[];
  highlightLine?: number;
  subheadLines: string[];
  ink: string;
  subheadInk: string;
  highlightGradient: string;
  headlineSize?: number;
  lineHeight?: number;
  subheadSize?: number;
  align?: "left" | "center";
  textShadow?: string;
  pills?: readonly string[];
  pillStyle?: {
    bg: string;
    border: string;
    color: string;
  };
}> = ({
  headlineLines,
  highlightLine = headlineLines.length - 1,
  subheadLines,
  ink,
  subheadInk,
  highlightGradient,
  headlineSize = 114,
  lineHeight = 1.02,
  subheadSize = 36,
  align = "left",
  textShadow,
  pills,
  pillStyle,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: align === "center" ? "center" : "flex-start",
        textAlign: align,
        fontFamily,
      }}
    >
      <h1
        style={{
          margin: 0,
          fontFamily,
          fontSize: headlineSize,
          lineHeight,
          fontWeight: 800,
          letterSpacing: headlineSize >= 120 ? -4.2 : -3.5,
          color: ink,
          textShadow,
        }}
      >
        {headlineLines.map((line, idx) =>
          idx === highlightLine ? (
            <span
              key={`${idx}-${line}`}
              style={{
                display: "block",
                paddingBottom: "0.16em",
                marginBottom: "-0.10em",
                backgroundImage: highlightGradient,
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                WebkitTextFillColor: "transparent",
                color: "transparent",
              }}
            >
              {line}
            </span>
          ) : (
            <span key={`${idx}-${line}`} style={{ display: "block" }}>
              {line}
            </span>
          )
        )}
      </h1>

      <p
        style={{
          margin: "24px 0 0 0",
          fontFamily,
          fontSize: subheadSize,
          lineHeight: 1.38,
          fontWeight: 500,
          letterSpacing: -0.2,
          color: subheadInk,
        }}
      >
        {subheadLines.map((line, idx) => (
          <span key={`${idx}-${line}`} style={{ display: "block" }}>
            {line}
          </span>
        ))}
      </p>

      {pills && pills.length > 0 && pillStyle ? (
        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            gap: 14,
            marginTop: 30,
          }}
        >
          {pills.map((label) => (
            <div
              key={label}
              style={{
                padding: "11px 22px",
                borderRadius: 999,
                background: pillStyle.bg,
                border: `1.5px solid ${pillStyle.border}`,
                color: pillStyle.color,
                fontFamily: monoFamily,
                fontSize: 22,
                fontWeight: 700,
                letterSpacing: 1.1,
                textTransform: "uppercase",
                lineHeight: 1.15,
              }}
            >
              {label}
            </div>
          ))}
        </div>
      ) : null}
    </div>
  );
};

const GrainOverlay: React.FC<{ dark?: boolean }> = ({ dark = true }) => (
  <>
    <AbsoluteFill
      style={{
        zIndex: 9,
        pointerEvents: "none",
        background: GRAIN_BACKGROUND,
        backgroundSize: "240px 240px",
        opacity: dark ? 0.095 : 0.035,
        mixBlendMode: "overlay",
      }}
    />
    {dark ? (
      <AbsoluteFill
        style={{
          zIndex: 10,
          pointerEvents: "none",
          background:
            "radial-gradient(ellipse 88% 82% at 50% 46%, rgba(4, 2, 10, 0) 56%, rgba(4, 2, 10, 0.38) 100%)",
        }}
      />
    ) : null}
  </>
);

/* -------------------------------------------------------------------------- */
/*                      1. HERO — Aubergine Zoomed Crop                       */
/* -------------------------------------------------------------------------- */

const HeroFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/01-chat-hero.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(155deg, #2B1F3A 0%, #1C1426 48%, #100B17 100%)"
    glowA="#B783F2"
    glowAOpacity={0.38}
    glowB="#6E8BFF"
    glowBOpacity={0.28}
    grid
    gridColor="255,255,255"
    gridOpacity={0.038}
    gridDivisions={24}
  >
    <div
      style={{
        position: "absolute",
        left: 84,
        right: 84,
        top: 122,
        zIndex: 6,
      }}
    >
      <EditorialCopy
        headlineLines={headlineLines}
        highlightLine={highlightLine}
        subheadLines={subheadLines}
        ink="#F8F2FD"
        subheadInk="#CBBADE"
        highlightGradient="linear-gradient(96deg, #F8F1FF 0%, #D9BBFF 36%, #B783F2 68%, #6E8BFF 100%)"
        headlineSize={122}
        lineHeight={0.99}
        subheadSize={37}
        textShadow="0 14px 44px rgba(8, 4, 16, 0.52)"
        pills={["Direct API", "Apple Keychain", "No Markup"]}
        pillStyle={{
          bg: "rgba(183, 131, 242, 0.14)",
          border: "rgba(216, 180, 254, 0.34)",
          color: "#EAD8FF",
        }}
      />
    </div>

    {/* Ambient halo anchored behind off-center zoomed phone */}
    <div
      style={{
        position: "absolute",
        left: 160,
        top: 900,
        width: 1200,
        height: 1800,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 50% 45%, rgba(183, 131, 242, 0.34) 0%, rgba(110, 139, 255, 0.14) 46%, transparent 72%)",
        filter: "blur(42px)",
      }}
    />

    {/* Giant zoomed Burgundy phone bleeding cleanly past right & bottom edges */}
    <FramedPhone
      image={mainImage}
      x={140}
      y={828}
      frameWidth={1260}
      frame="burgundy"
      glowColor="rgba(110, 139, 255, 0.24)"
    />

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*                  2. PROVIDERS — Warm Paper Light Bento                     */
/* -------------------------------------------------------------------------- */

const PROVIDERS_ROW_1 = [
  {
    name: "Anthropic",
    subtitle: "Claude Sonnet & Opus",
    icon: "apps/BYOKchat/shared/icons/provider-anthropic.svg",
    tileBg: "#D97757",
    tag: "1M CTX",
  },
  {
    name: "OpenAI",
    subtitle: "GPT & Reasoning",
    icon: "apps/BYOKchat/shared/icons/provider-openai.svg",
    tileBg: "#10A37F",
    tag: "DIRECT",
  },
] as const;

const PROVIDERS_ROW_2 = [
  {
    name: "Gemini",
    subtitle: "Google AI",
    icon: "apps/BYOKchat/shared/icons/provider-gemini.svg",
    tileBg: "#3B82F6",
  },
  {
    name: "xAI",
    subtitle: "Grok models",
    icon: "apps/BYOKchat/shared/icons/provider-xai.svg",
    tileBg: "#18181B",
  },
  {
    name: "DeepSeek",
    subtitle: "V4 & R1",
    icon: "apps/BYOKchat/shared/icons/provider-deepseek.svg",
    tileBg: "#4D6BFE",
  },
] as const;

const PROVIDERS_ROW_3 = [
  {
    name: "Mistral",
    subtitle: "Mistral Large",
    icon: "apps/BYOKchat/shared/icons/provider-mistral.svg",
    tileBg: "#F97316",
  },
  {
    name: "OpenRouter",
    subtitle: "500+ models",
    icon: "apps/BYOKchat/shared/icons/provider-openrouter.svg",
    tileBg: "#7C3AED",
  },
  {
    name: "Groq",
    subtitle: "Ultra-fast",
    icon: "apps/BYOKchat/shared/icons/provider-groq.svg",
    tileBg: "#E11D48",
  },
] as const;

const PROVIDERS_ALSO_BUILT_IN = [
  {
    name: "Meta AI",
    icon: "apps/BYOKchat/shared/icons/provider-meta.svg",
    tileBg: "#0866FF",
  },
  {
    name: "Alibaba Qwen",
    icon: "apps/BYOKchat/shared/icons/provider-qwen.svg",
    tileBg: "#6366F1",
  },
  {
    name: "NVIDIA",
    icon: "apps/BYOKchat/shared/icons/provider-nvidia.svg",
    tileBg: "#65A30D",
  },
  {
    name: "Together AI",
    icon: "apps/BYOKchat/shared/icons/provider-together.svg",
    tileBg: "#2563EB",
  },
  {
    name: "Fireworks AI",
    icon: "apps/BYOKchat/shared/icons/provider-fireworks.svg",
    tileBg: "#EA580C",
  },
  {
    name: "Vercel AI",
    icon: "apps/BYOKchat/shared/icons/provider-vercel-ai.svg",
    tileBg: "#18181B",
  },
  {
    name: "Moonshot AI",
    icon: "apps/BYOKchat/shared/icons/provider-moonshot.svg",
    tileBg: "#0F172A",
  },
  {
    name: "MiniMax",
    icon: "apps/BYOKchat/shared/icons/provider-minimax.svg",
    tileBg: "#EC4899",
  },
  {
    name: "Z.ai",
    icon: "apps/BYOKchat/shared/icons/provider-zai.svg",
    tileBg: "#0EA5E9",
  },
] as const;

const ProvidersFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <AbsoluteFill
      style={{
        background:
          "linear-gradient(165deg, #FBF8F3 0%, #F3ECE2 54%, #EAE0D2 100%)",
        fontFamily,
        overflow: "hidden",
      }}
    >
      {/* Subtle luminous washes */}
      <div
        style={{
          position: "absolute",
          right: -180,
          top: -120,
          width: 980,
          height: 980,
          background:
            "radial-gradient(circle, rgba(139, 92, 246, 0.16) 0%, transparent 66%)",
          filter: "blur(24px)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -160,
          bottom: -140,
          width: 960,
          height: 960,
          background:
            "radial-gradient(circle, rgba(217, 119, 87, 0.15) 0%, transparent 66%)",
          filter: "blur(24px)",
        }}
      />

      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 132,
          zIndex: 5,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#18121E"
          subheadInk="#574C61"
          highlightGradient="linear-gradient(96deg, #6D28D9 0%, #4F46E5 55%, #2563EB 100%)"
          headlineSize={126}
          lineHeight={1.01}
          subheadSize={37}
        />
      </div>

      {/* No-device editorial bento grid */}
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 670,
          bottom: 112,
          zIndex: 5,
          display: "flex",
          flexDirection: "column",
          gap: 28,
        }}
      >
        {/* Row 1: Flagship 2-up */}
        <div style={{ display: "flex", gap: 28, height: 396 }}>
          {PROVIDERS_ROW_1.map((item) => (
            <div
              key={item.name}
              style={{
                flex: 1,
                borderRadius: 42,
                padding: 40,
                background: "rgba(255, 255, 255, 0.92)",
                border: "1.5px solid rgba(24, 18, 30, 0.08)",
                boxShadow:
                  "0 22px 48px rgba(38, 26, 18, 0.08), inset 0 1px 0 rgba(255, 255, 255, 0.95)",
                display: "flex",
                flexDirection: "column",
                justifyContent: "space-between",
              }}
            >
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div
                  style={{
                    width: 104,
                    height: 104,
                    borderRadius: 28,
                    background: item.tileBg,
                    boxShadow: `0 16px 32px ${item.tileBg}44`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <Img
                    src={staticFile(item.icon)}
                    style={{
                      width: 56,
                      height: 56,
                      filter: "brightness(0) invert(1)",
                      display: "block",
                    }}
                  />
                </div>
                <div
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 10,
                    padding: "10px 18px",
                    borderRadius: 999,
                    background: "rgba(24, 18, 30, 0.05)",
                    fontFamily: monoFamily,
                    fontSize: 20,
                    fontWeight: 700,
                    letterSpacing: 1.3,
                    color: "#3F3549",
                  }}
                >
                  <span
                    style={{
                      width: 11,
                      height: 11,
                      borderRadius: 999,
                      background: "#16A34A",
                      display: "inline-block",
                    }}
                  />
                  <span>{item.tag}</span>
                </div>
              </div>

              <div>
                <div
                  style={{
                    fontSize: 48,
                    fontWeight: 800,
                    letterSpacing: -1.4,
                    color: "#18121E",
                    lineHeight: 1.1,
                  }}
                >
                  {item.name}
                </div>
                <div
                  style={{
                    marginTop: 10,
                    fontSize: 28,
                    fontWeight: 500,
                    color: "#665A70",
                  }}
                >
                  {item.subtitle}
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Row 2 & Row 3: 3-up provider cards */}
        {[PROVIDERS_ROW_2, PROVIDERS_ROW_3].map((row, rowIdx) => (
          <div key={rowIdx} style={{ display: "flex", gap: 28, height: 344 }}>
            {row.map((item) => (
              <div
                key={item.name}
                style={{
                  flex: 1,
                  borderRadius: 38,
                  padding: 34,
                  background: "rgba(255, 255, 255, 0.88)",
                  border: "1.5px solid rgba(24, 18, 30, 0.08)",
                  boxShadow: "0 18px 40px rgba(38, 26, 18, 0.07)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div
                  style={{
                    width: 84,
                    height: 84,
                    borderRadius: 24,
                    background: item.tileBg,
                    boxShadow: `0 12px 26px ${item.tileBg}3A`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <Img
                    src={staticFile(item.icon)}
                    style={{
                      width: 46,
                      height: 46,
                      filter: "brightness(0) invert(1)",
                      display: "block",
                    }}
                  />
                </div>

                <div>
                  <div
                    style={{
                      fontSize: 38,
                      fontWeight: 800,
                      letterSpacing: -1,
                      color: "#18121E",
                      lineHeight: 1.12,
                    }}
                  >
                    {item.name}
                  </div>
                  <div
                    style={{
                      marginTop: 8,
                      fontSize: 24,
                      fontWeight: 500,
                      color: "#6B5F75",
                    }}
                  >
                    {item.subtitle}
                  </div>
                </div>
              </div>
            ))}
          </div>
        ))}

        {/* Row 4: Asymmetric 7:5 contrast pair (Local Models + 17+ Stat) */}
        <div style={{ display: "flex", gap: 28, height: 430 }}>
          <div
            style={{
              flex: 7,
              borderRadius: 42,
              padding: 42,
              background: "linear-gradient(145deg, #21192B 0%, #130E1A 100%)",
              border: "1.5px solid rgba(255, 255, 255, 0.12)",
              boxShadow: "0 24px 52px rgba(20, 12, 32, 0.24)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              color: "#F8F2FD",
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
              {[
                "apps/BYOKchat/shared/icons/provider-ollama.svg",
                "apps/BYOKchat/shared/icons/provider-lmstudio.svg",
              ].map((icon) => (
                <div
                  key={icon}
                  style={{
                    width: 88,
                    height: 88,
                    borderRadius: 24,
                    background: "rgba(255, 255, 255, 0.10)",
                    border: "1.5px solid rgba(255, 255, 255, 0.16)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <Img
                    src={staticFile(icon)}
                    style={{
                      width: 48,
                      height: 48,
                      filter: "brightness(0) invert(1)",
                      display: "block",
                    }}
                  />
                </div>
              ))}
              <div
                style={{
                  marginLeft: "auto",
                  padding: "9px 18px",
                  borderRadius: 999,
                  background: "rgba(52, 211, 153, 0.16)",
                  border: "1px solid rgba(52, 211, 153, 0.36)",
                  color: "#6EE7B7",
                  fontFamily: monoFamily,
                  fontSize: 19,
                  fontWeight: 700,
                  letterSpacing: 1.4,
                }}
              >
                LOCAL AI
              </div>
            </div>

            <div>
              <div
                style={{
                  fontSize: 46,
                  fontWeight: 800,
                  letterSpacing: -1.3,
                  lineHeight: 1.1,
                }}
              >
                Ollama & LM Studio
              </div>
              <div
                style={{
                  marginTop: 12,
                  fontSize: 27,
                  fontWeight: 500,
                  color: "#C4B4D4",
                  lineHeight: 1.35,
                }}
              >
                Connect local models running on your Mac or home server.
              </div>
            </div>
          </div>

          <div
            style={{
              flex: 5,
              borderRadius: 42,
              padding: 40,
              background:
                "linear-gradient(145deg, #7C3AED 0%, #5B21B6 55%, #3730A3 100%)",
              boxShadow: "0 24px 52px rgba(91, 33, 182, 0.28)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              color: "#FFFFFF",
            }}
          >
            <div
              style={{
                fontSize: 124,
                fontWeight: 800,
                letterSpacing: -5,
                lineHeight: 0.92,
              }}
            >
              19+
            </div>
            <div>
              <div
                style={{
                  fontSize: 34,
                  fontWeight: 800,
                  letterSpacing: -0.8,
                  lineHeight: 1.15,
                }}
              >
                Built-in & Custom
              </div>
              <div
                style={{
                  marginTop: 10,
                  fontSize: 24,
                  fontWeight: 500,
                  color: "rgba(245, 238, 255, 0.84)",
                  lineHeight: 1.32,
                }}
              >
                Plus any OpenAI-compatible endpoint.
              </div>
            </div>
          </div>
        </div>

        {/* Row 5: Also Built In — remaining 9 official built-in providers (3×3 grid) */}
        <div
          style={{
            flex: 1,
            borderRadius: 42,
            padding: "36px 40px 38px",
            boxSizing: "border-box",
            background: "rgba(255, 255, 255, 0.90)",
            border: "1.5px solid rgba(24, 18, 30, 0.08)",
            boxShadow:
              "0 20px 44px rgba(38, 26, 18, 0.07), inset 0 1px 0 rgba(255, 255, 255, 0.95)",
            display: "flex",
            flexDirection: "column",
            justifyContent: "space-between",
          }}
        >
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
            }}
          >
            <span
              style={{
                fontFamily: monoFamily,
                fontSize: 20,
                fontWeight: 700,
                letterSpacing: 1.6,
                color: "#6D28D9",
                textTransform: "uppercase",
              }}
            >
              ALSO BUILT IN
            </span>
            <span
              style={{
                fontFamily: monoFamily,
                fontSize: 18,
                fontWeight: 600,
                letterSpacing: 1.1,
                color: "#6B5F75",
                textTransform: "uppercase",
              }}
            >
              Multiple accounts · Favorites · Custom endpoints
            </span>
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 18,
            }}
          >
            {PROVIDERS_ALSO_BUILT_IN.map((item) => (
              <div
                key={item.name}
                style={{
                  height: 98,
                  borderRadius: 24,
                  padding: "0 20px",
                  boxSizing: "border-box",
                  background: "#F7F3EC",
                  border: "1px solid rgba(24, 18, 30, 0.08)",
                  display: "flex",
                  alignItems: "center",
                  gap: 15,
                }}
              >
                <div
                  style={{
                    width: 54,
                    height: 54,
                    borderRadius: 15,
                    background: item.tileBg,
                    boxShadow: `0 8px 18px ${item.tileBg}33`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <Img
                    src={staticFile(item.icon)}
                    style={{
                      width: 28,
                      height: 28,
                      filter: "brightness(0) invert(1)",
                      display: "block",
                    }}
                  />
                </div>
                <span
                  style={{
                    fontSize: 25,
                    fontWeight: 700,
                    letterSpacing: -0.5,
                    color: "#18121E",
                    whiteSpace: "nowrap",
                  }}
                >
                  {item.name}
                </span>
              </div>
            ))}
          </div>
        </div>
      </div>

      <GrainOverlay dark={false} />
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*     3. RICH RENDER — Aubergine (Matches 01_hero) Top-Cropped Phone         */
/* -------------------------------------------------------------------------- */

const RichRenderFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/03-chat-rich-render.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(155deg, #2B1F3A 0%, #1C1426 48%, #100B17 100%)"
    glowA="#B783F2"
    glowAOpacity={0.38}
    glowB="#6E8BFF"
    glowBOpacity={0.28}
    grid
    gridColor="255,255,255"
    gridOpacity={0.038}
    gridDivisions={24}
  >
    {/* Aubergine/Lavender halo behind top-entering phone */}
    <div
      style={{
        position: "absolute",
        left: 80,
        top: 120,
        width: 1160,
        height: 1840,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 50% 48%, rgba(183, 131, 242, 0.32) 0%, rgba(110, 139, 255, 0.14) 44%, transparent 72%)",
        filter: "blur(42px)",
      }}
    />

    {/* Phone enters cleanly from above top edge (status bar cropped, all 3 rich blocks visible) */}
    <FramedPhone
      image={mainImage}
      x={70}
      y={-280}
      frameWidth={1180}
      frame="burgundy"
      glowColor="rgba(183, 131, 242, 0.24)"
    />

    {/* Bottom-left editorial typography */}
    <div
      style={{
        position: "absolute",
        left: 88,
        right: 88,
        bottom: 114,
        zIndex: 6,
      }}
    >
      <EditorialCopy
        headlineLines={headlineLines}
        highlightLine={highlightLine}
        subheadLines={subheadLines}
        ink="#F8F2FD"
        subheadInk="#CBBADE"
        highlightGradient="linear-gradient(96deg, #F8F1FF 0%, #D9BBFF 36%, #B783F2 68%, #6E8BFF 100%)"
        headlineSize={106}
        lineHeight={1.03}
        subheadSize={35}
        textShadow="0 14px 44px rgba(8, 4, 16, 0.52)"
        pills={["Diagrams", "Tables", "LaTeX", "Code"]}
        pillStyle={{
          bg: "rgba(183, 131, 242, 0.14)",
          border: "rgba(216, 180, 254, 0.34)",
          color: "#EAD8FF",
        }}
      />
    </div>

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*     4. TOOLS — Espresso+Amber Built-In Tools Stack + Right-Bleed Phone     */
/* -------------------------------------------------------------------------- */

const GlobeToolIcon: React.FC = () => (
  <svg width={34} height={34} viewBox="0 0 24 24" fill="none">
    <circle cx="12" cy="12" r="9" stroke="#FDF8F2" strokeWidth="2" />
    <ellipse cx="12" cy="12" rx="4.2" ry="9" stroke="#FDF8F2" strokeWidth="2" />
    <path d="M3.5 9.5h17M3.5 14.5h17" stroke="#FDF8F2" strokeWidth="2" />
  </svg>
);

const FetchToolIcon: React.FC = () => (
  <svg width={34} height={34} viewBox="0 0 24 24" fill="none">
    <path
      d="M6 3.5h8l4 4v13a1.5 1.5 0 0 1-1.5 1.5h-10A1.5 1.5 0 0 1 5 20.5v-15.5A1.5 1.5 0 0 1 6.5 3.5Z"
      stroke="#FDF8F2"
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path
      d="M14 3.5v4h4M8.5 12h7M8.5 16h5"
      stroke="#FDF8F2"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

const CodeToolIcon: React.FC = () => (
  <svg width={34} height={34} viewBox="0 0 24 24" fill="none">
    <path
      d="M8.5 7.5 3.5 12l5 4.5M15.5 7.5l5 4.5-5 4.5M13.5 5.5l-3 13"
      stroke="#FDF8F2"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

const MemoryToolIcon: React.FC = () => (
  <svg width={34} height={34} viewBox="0 0 24 24" fill="none">
    <path
      d="M12 3.5c.6 4.5 2.1 6 6.5 6.5-4.4.5-5.9 2-6.5 6.5-.6-4.5-2.1-6-6.5-6.5 4.4-.5 5.9-2 6.5-6.5Z"
      stroke="#FDF8F2"
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path
      d="M18.5 15.5c.3 1.7.9 2.3 2.5 2.5-1.6.2-2.2.8-2.5 2.5-.3-1.7-.9-2.3-2.5-2.5 1.6-.2 2.2-.8 2.5-2.5Z"
      fill="#FDF8F2"
    />
  </svg>
);

const SearchToolIcon: React.FC = () => (
  <svg width={34} height={34} viewBox="0 0 24 24" fill="none">
    <circle cx="10.8" cy="10.8" r="6.8" stroke="#FDF8F2" strokeWidth="2" />
    <path
      d="M16 16l4.5 4.5"
      stroke="#FDF8F2"
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

const BUILT_IN_TOOLS_STACK = [
  {
    name: "Web Search",
    meta: "Live sources",
    icon: GlobeToolIcon,
    accent: "#F59E0B",
  },
  {
    name: "Web Fetch",
    meta: "Read webpages",
    icon: FetchToolIcon,
    accent: "#FB923C",
  },
  {
    name: "JavaScript",
    meta: "Local sandbox",
    icon: CodeToolIcon,
    accent: "#A78BFA",
  },
  {
    name: "Memory",
    meta: "Saved facts",
    icon: MemoryToolIcon,
    accent: "#FB7185",
  },
  {
    name: "Past Chats",
    meta: "Local search",
    icon: SearchToolIcon,
    accent: "#FBBF24",
  },
] as const;

const ToolsFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/07-chat-tools.png",
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <ThumbnailBackground
      base="linear-gradient(160deg, #1E1713 0%, #14100E 52%, #0B0807 100%)"
      glowA="#F59E0B"
      glowAOpacity={0.28}
      glowB="#B783F2"
      glowBOpacity={0.22}
      grid
      gridColor="255,244,230"
      gridOpacity={0.035}
      gridDivisions={24}
    >
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 124,
          zIndex: 6,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#FDF8F2"
          subheadInk="#D3C4B4"
          highlightGradient="linear-gradient(96deg, #FEF3C7 0%, #FBBF24 46%, #F59E0B 100%)"
          headlineSize={116}
          lineHeight={1.03}
          subheadSize={36}
          textShadow="0 12px 42px rgba(0, 0, 0, 0.55)"
        />
      </div>

      {/* Left floating frosted glass built-in tools + approval guard stack (vertically centered to phone) */}
      <div
        style={{
          position: "absolute",
          left: 72,
          top: 708,
          bottom: 0,
          width: 412,
          zIndex: 6,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 32,
          fontFamily,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
          {BUILT_IN_TOOLS_STACK.map((tool) => {
            const Icon = tool.icon;
            return (
              <div
                key={tool.name}
                style={{
                  borderRadius: 999,
                  padding: "36px 28px",
                  background: "rgba(255, 248, 238, 0.07)",
                  backdropFilter: "blur(20px)",
                  WebkitBackdropFilter: "blur(20px)",
                  border: "1.5px solid rgba(255, 244, 230, 0.16)",
                  display: "flex",
                  alignItems: "center",
                  gap: 20,
                }}
              >
                <div
                  style={{
                    width: 76,
                    height: 76,
                    borderRadius: 999,
                    background: `${tool.accent}22`,
                    border: `1px solid ${tool.accent}48`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <Icon />
                </div>

                <div
                  style={{ display: "flex", flexDirection: "column", minWidth: 0 }}
                >
                  <div
                    style={{
                      fontSize: 31,
                      fontWeight: 800,
                      letterSpacing: -0.6,
                      color: "#FDF8F2",
                      lineHeight: 1.15,
                    }}
                  >
                    {tool.name}
                  </div>
                  <div
                    style={{
                      marginTop: 6,
                      fontSize: 22,
                      fontWeight: 500,
                      color: "#C9B9A8",
                      lineHeight: 1.2,
                    }}
                  >
                    {tool.meta}
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {/* Approval guard frosted glass card */}
        <div
          style={{
            borderRadius: 40,
            padding: "36px 32px",
            background: "rgba(245, 158, 11, 0.10)",
            backdropFilter: "blur(20px)",
            WebkitBackdropFilter: "blur(20px)",
            border: "1.5px solid rgba(251, 191, 36, 0.32)",
            display: "flex",
            flexDirection: "column",
            gap: 16,
          }}
        >
          <div
            style={{
              fontFamily: monoFamily,
              fontSize: 19,
              fontWeight: 700,
              letterSpacing: 1.5,
              color: "#FCD34D",
              textTransform: "uppercase",
            }}
          >
            PER-CHAT CONTROL
          </div>
          <div
            style={{
              fontSize: 26,
              fontWeight: 600,
              color: "#FEF3C7",
              lineHeight: 1.34,
            }}
          >
            Ask before tools run. Toggle any server per conversation.
          </div>
          <div style={{ display: "flex", gap: 10, marginTop: 4 }}>
            {["Ask", "Allow", "Off"].map((mode, idx) => (
              <div
                key={mode}
                style={{
                  padding: "8px 18px",
                  borderRadius: 999,
                  background:
                    idx === 0
                      ? "rgba(251, 191, 36, 0.24)"
                      : "rgba(255, 255, 255, 0.07)",
                  border:
                    idx === 0
                      ? "1px solid rgba(251, 191, 36, 0.50)"
                      : "1px solid rgba(255, 255, 255, 0.14)",
                  fontFamily: monoFamily,
                  fontSize: 18,
                  fontWeight: 700,
                  color: idx === 0 ? "#FEF3C7" : "#D6C5B3",
                }}
              >
                {mode}
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Off-center right phone bleeding off right & bottom edges (all server labels 100% readable) */}
      <FramedPhone
        image={mainImage}
        x={518}
        y={690}
        frameWidth={1120}
        frame="burgundy"
        glowColor="rgba(245, 158, 11, 0.22)"
      />

      <GrainOverlay dark />
    </ThumbnailBackground>
  );
};

/* -------------------------------------------------------------------------- */
/*     5. PROJECTS — Espresso+Amber + Single Phone + Product Launch Popout    */
/* -------------------------------------------------------------------------- */

const ProjectsFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/13-projects-list.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(160deg, #1E1713 0%, #14100E 52%, #0B0807 100%)"
    glowA="#F59E0B"
    glowAOpacity={0.28}
    glowB="#B783F2"
    glowBOpacity={0.2}
    grid
    gridColor="255,244,230"
    gridOpacity={0.035}
    gridDivisions={24}
  >
    <div
      style={{
        position: "absolute",
        left: 88,
        right: 88,
        top: 122,
        zIndex: 6,
      }}
    >
      <EditorialCopy
        headlineLines={headlineLines}
        highlightLine={highlightLine}
        subheadLines={subheadLines}
        ink="#FDF8F2"
        subheadInk="#D3C4B4"
        highlightGradient="linear-gradient(96deg, #FEF3C7 0%, #FBBF24 46%, #F59E0B 100%)"
        headlineSize={114}
        lineHeight={1.02}
        subheadSize={35}
        textShadow="0 12px 42px rgba(0, 0, 0, 0.55)"
        pills={["Instructions", "Files", "Prompts", "Model & MCP"]}
        pillStyle={{
          bg: "rgba(245, 158, 11, 0.14)",
          border: "rgba(251, 191, 36, 0.38)",
          color: "#FDE68A",
        }}
      />
    </div>

    {/* Soft amber-copper halo behind phone and floating popout */}
    <div
      style={{
        position: "absolute",
        left: 60,
        top: 740,
        width: 1220,
        height: 1940,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 48% 50%, rgba(245, 158, 11, 0.24) 0%, rgba(251, 146, 60, 0.14) 46%, transparent 72%)",
        filter: "blur(44px)",
      }}
    />

    {/* Single Burgundy phone aligned to left editorial grid: colorful Projects list */}
    <FramedPhone
      image={mainImage}
      x={68}
      y={656}
      frameWidth={1020}
      frame="burgundy"
      shadowColor="rgba(8, 5, 3, 0.68)"
      glowColor="rgba(245, 158, 11, 0.18)"
      zIndex={3}
    />

    {/* Floating real UI popout (bottom-right): Product Launch header, tabs, and top 2 chats */}
    <div
      style={{
        position: "absolute",
        right: 68,
        top: 1852,
        zIndex: 6,
      }}
    >
      <RawCropCard
        image="apps/BYOKchat/iOS/1.8/08-project-detail.png"
        cropX={0}
        cropY={148}
        cropW={1206}
        cropH={1196}
        displayWidth={860}
        radius={42}
        borderColor="rgba(251, 191, 36, 0.42)"
        shadow="0 36px 84px rgba(0, 0, 0, 0.72), 0 0 60px rgba(245, 158, 11, 0.14)"
      />
    </div>

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*       6. ANALYTICS — Smoked Slate + Warm Bronze + Real Analytics Device    */
/* -------------------------------------------------------------------------- */

const AnalyticsFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/09-analytics.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(162deg, #2D2F3F 0%, #232436 52%, #131A2E 100%)"
    glowA="#A67A5B"
    glowAOpacity={0.28}
    glowB="#6D507A"
    glowBOpacity={0.18}
    grid
    gridColor="255,255,255"
    gridOpacity={0.045}
    gridDivisions={18}
  >
    <div
      style={{
        position: "absolute",
        left: 88,
        right: 88,
        top: 118,
        zIndex: 6,
      }}
    >
      <EditorialCopy
        headlineLines={headlineLines}
        highlightLine={highlightLine}
        subheadLines={subheadLines}
        ink="#F8F5F1"
        subheadInk="#B8B6C4"
        highlightGradient="linear-gradient(96deg, #FDF6EE 0%, #E7C3A1 48%, #C9936B 100%)"
        headlineSize={112}
        lineHeight={1.03}
        subheadSize={36}
        textShadow="0 14px 44px rgba(10, 12, 22, 0.56)"
        pills={["On-Device", "Per-Token Cost", "Model Share"]}
        pillStyle={{
          bg: "rgba(217, 170, 130, 0.12)",
          border: "rgba(229, 189, 152, 0.30)",
          color: "#EED5BC",
        }}
      />
    </div>

    {/* Soft warm-bronze/smoked-plum halo behind the left-aligned device */}
    <div
      style={{
        position: "absolute",
        left: -20,
        top: 780,
        width: 1240,
        height: 1960,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 46% 48%, rgba(166, 122, 91, 0.22) 0%, rgba(109, 80, 122, 0.12) 46%, transparent 72%)",
        filter: "blur(42px)",
      }}
    />

    {/* Full-width real 09-analytics.png aligned flush with left editorial grid (x=88), bottom bezel softly bleeding off edge */}
    <FramedPhone
      image={mainImage}
      x={67}
      y={652}
      frameWidth={1110}
      frame="burgundy"
      glowColor="rgba(201, 147, 107, 0.20)"
    />

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*   7. THEMES — Warm Sand Bento (Matches 02_providers) + Liquid Glass Picker */
/* -------------------------------------------------------------------------- */

const ThemeSparklesIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 34,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <path
      d="M11 3.5c.6 4.4 2 5.9 6.5 6.5-4.5.6-5.9 2.1-6.5 6.5-.6-4.4-2-5.9-6.5-6.5 4.5-.6 5.9-2.1 6.5-6.5Z"
      fill={color}
    />
    <path
      d="M18.2 15c.3 1.7.9 2.3 2.6 2.6-1.7.3-2.3.9-2.6 2.6-.3-1.7-.9-2.3-2.6-2.6 1.7-.3 2.3-.9 2.6-2.6Z"
      fill={color}
      opacity={0.85}
    />
  </svg>
);

const ThemeSunIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 34,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <circle cx="12" cy="12" r="4.2" fill={color} />
    <path
      d="M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M18.5 5.5l-1.7 1.7M7.2 16.8l-1.7 1.7"
      stroke={color}
      strokeWidth="2.1"
      strokeLinecap="round"
    />
  </svg>
);

const ThemeGemIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 30,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <path
      d="M6.5 4.5h11l3.5 5.5-9 10-9-10 3.5-5.5Z"
      stroke={color}
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path d="M3 10h18M9 4.5 7.5 10 12 20l4.5-10L15 4.5" stroke={color} strokeWidth="1.6" strokeLinejoin="round" />
  </svg>
);

const ThemePaperIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 30,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <rect
      x="4.5"
      y="3.5"
      width="15"
      height="17"
      rx="3"
      stroke={color}
      strokeWidth="2"
    />
    <path
      d="M8.5 8.5h7M8.5 12h7M8.5 15.5h4.5"
      stroke={color}
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

const ThemeIrisIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 30,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <circle cx="12" cy="7.5" r="3.2" stroke={color} strokeWidth="2" />
    <circle cx="12" cy="16.5" r="3.2" stroke={color} strokeWidth="2" />
    <circle cx="7.5" cy="12" r="3.2" stroke={color} strokeWidth="2" />
    <circle cx="16.5" cy="12" r="3.2" stroke={color} strokeWidth="2" />
    <circle cx="12" cy="12" r="1.8" fill={color} />
  </svg>
);

const ThemeMoonIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 28,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <path
      d="M19.5 14.5A7.8 7.8 0 0 1 9.5 4.5a7.8 7.8 0 1 0 10 10Z"
      fill={color}
    />
  </svg>
);

const ThemeLeafIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 28,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <path
      d="M19.5 4.5C12 4.5 6 8.5 5 16.5c6.5.5 12-2.5 14.5-12Z"
      stroke={color}
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path
      d="M5 19.5c2.2-3 5.2-5.5 9.5-8"
      stroke={color}
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

const ThemeFlameIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 28,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <path
      d="M12.5 3.5c.8 3.2-1.5 5-2.5 6.8-.9 1.6-.4 3.5 1.2 4.2-.2-1.2.5-2.2 1.8-2.8.8 1.5 2.5 2.8 2.5 5a5.5 5.5 0 0 1-11 0c0-3.8 2.8-6.4 5-9.2 1-1.3 2.1-2.6 3-4Z"
      fill={color}
    />
  </svg>
);

const ThemeContrastIcon: React.FC<{ color: string; size?: number }> = ({
  color,
  size = 28,
}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none">
    <circle cx="12" cy="12" r="8" stroke={color} strokeWidth="2" />
    <path d="M12 4a8 8 0 0 1 0 16V4Z" fill={color} />
  </svg>
);

const THEMES_ROW_1 = [
  {
    name: "Aubergine",
    subtitle: "Deep plum · Lavender accent",
    tag: "SIGNATURE",
    tileBg: "linear-gradient(145deg, #3D2B54 0%, #1F162B 100%)",
    tileBorder: "#B783F2",
    iconColor: "#F5EEFF",
    accentDot: "#B783F2",
    icon: ThemeSparklesIcon,
  },
  {
    name: "Daylight",
    subtitle: "Crisp studio light · High clarity",
    tag: "LIGHT",
    tileBg: "linear-gradient(145deg, #FFFFFF 0%, #E7EEF9 100%)",
    tileBorder: "rgba(79, 107, 255, 0.36)",
    iconColor: "#181E2E",
    accentDot: "#4F6BFF",
    icon: ThemeSunIcon,
  },
] as const;

const THEMES_ROW_3 = [
  {
    name: "Velvet",
    subtitle: "Deep rose plum",
    mode: "DARK",
    tileBg: "linear-gradient(145deg, #4A1E35 0%, #1C0D16 100%)",
    tileBorder: "rgba(251, 113, 133, 0.55)",
    iconColor: "#FFE4E6",
    icon: ThemeGemIcon,
  },
  {
    name: "Paper",
    subtitle: "Warm editorial",
    mode: "LIGHT",
    tileBg: "linear-gradient(145deg, #FBF6EC 0%, #E8DBC5 100%)",
    tileBorder: "rgba(194, 89, 42, 0.34)",
    iconColor: "#B4532A",
    icon: ThemePaperIcon,
  },
  {
    name: "Iris",
    subtitle: "Soft lavender",
    mode: "LIGHT",
    tileBg: "linear-gradient(145deg, #F4EEFD 0%, #DDD1F6 100%)",
    tileBorder: "rgba(124, 58, 237, 0.36)",
    iconColor: "#6D28D9",
    icon: ThemeIrisIcon,
  },
] as const;

const THEMES_ALSO_INCLUDED = [
  {
    name: "Midnight",
    subtitle: "Deep navy",
    bg: "linear-gradient(145deg, #162B4D 0%, #08111F 100%)",
    iconColor: "#7CC0FF",
    icon: ThemeMoonIcon,
  },
  {
    name: "Evergreen",
    subtitle: "Forest dark",
    bg: "linear-gradient(145deg, #193D32 0%, #0B1B16 100%)",
    iconColor: "#6EE7B7",
    icon: ThemeLeafIcon,
  },
  {
    name: "Ember",
    subtitle: "Warm amber",
    bg: "linear-gradient(145deg, #452917 0%, #1C110B 100%)",
    iconColor: "#FBBF24",
    icon: ThemeFlameIcon,
  },
  {
    name: "Obsidian",
    subtitle: "Pure stealth",
    bg: "linear-gradient(145deg, #272430 0%, #100E14 100%)",
    iconColor: "#D8B4FE",
    icon: ThemeContrastIcon,
  },
] as const;

const ThemesFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <AbsoluteFill
      style={{
        background:
          "linear-gradient(162deg, #FAF6EE 0%, #F1E9DC 54%, #E6DAC6 100%)",
        fontFamily,
        overflow: "hidden",
      }}
    >
      {/* Subtle warm editorial washes matching 09_library */}
      <div
        style={{
          position: "absolute",
          left: -140,
          bottom: -140,
          width: 960,
          height: 960,
          background:
            "radial-gradient(circle, rgba(124, 58, 237, 0.14) 0%, transparent 66%)",
          filter: "blur(32px)",
        }}
      />
      <div
        style={{
          position: "absolute",
          right: -120,
          top: -80,
          width: 900,
          height: 900,
          background:
            "radial-gradient(circle, rgba(217, 119, 87, 0.14) 0%, transparent 66%)",
          filter: "blur(32px)",
        }}
      />

      {/* Luminous lavender + coral refraction bloom sitting directly behind Row 2 Liquid Glass */}
      <div
        style={{
          position: "absolute",
          left: 40,
          top: 1080,
          width: 780,
          height: 760,
          zIndex: 2,
          background:
            "radial-gradient(circle, rgba(167, 139, 250, 0.34) 0%, rgba(167, 139, 250, 0) 68%)",
          filter: "blur(46px)",
          pointerEvents: "none",
        }}
      />
      <div
        style={{
          position: "absolute",
          right: 40,
          top: 1120,
          width: 760,
          height: 740,
          zIndex: 2,
          background:
            "radial-gradient(circle, rgba(244, 143, 120, 0.30) 0%, rgba(244, 143, 120, 0) 68%)",
          filter: "blur(46px)",
          pointerEvents: "none",
        }}
      />

      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 132,
          zIndex: 6,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#1E1624"
          subheadInk="#594C61"
          highlightGradient="linear-gradient(96deg, #6D28D9 0%, #9333EA 48%, #E11D48 100%)"
          headlineSize={126}
          lineHeight={1.01}
          subheadSize={37}
        />
      </div>

      {/* No-device editorial bento grid matching 02_providers proportions */}
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 670,
          bottom: 112,
          zIndex: 5,
          display: "flex",
          flexDirection: "column",
          gap: 28,
        }}
      >
        {/* Row 1: Flagship 2-up Crisp White Cards (Aubergine + Daylight) */}
        <div style={{ display: "flex", gap: 28, height: 426 }}>
          {THEMES_ROW_1.map((t) => {
            const Icon = t.icon;
            return (
              <div
                key={t.name}
                style={{
                  flex: 1,
                  borderRadius: 42,
                  padding: 40,
                  background: "rgba(255, 255, 255, 0.92)",
                  border: "1.5px solid rgba(24, 18, 30, 0.08)",
                  boxShadow:
                    "0 22px 48px rgba(38, 26, 18, 0.08), inset 0 1px 0 rgba(255, 255, 255, 0.95)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "flex-start",
                    justifyContent: "space-between",
                  }}
                >
                  {/* Authentic mini in-app theme preview tile */}
                  <div
                    style={{
                      width: 158,
                      height: 106,
                      borderRadius: 26,
                      padding: "16px 18px",
                      boxSizing: "border-box",
                      background: t.tileBg,
                      border: `2px solid ${t.tileBorder}`,
                      boxShadow: "0 14px 28px rgba(24, 18, 30, 0.14)",
                      display: "flex",
                      alignItems: "flex-end",
                      justifyContent: "space-between",
                    }}
                  >
                    <Icon color={t.iconColor} size={34} />
                    <div
                      style={{
                        width: 18,
                        height: 18,
                        borderRadius: 999,
                        background: t.accentDot,
                        alignSelf: "flex-start",
                      }}
                    />
                  </div>

                  <div
                    style={{
                      padding: "10px 18px",
                      borderRadius: 999,
                      background: "rgba(24, 18, 30, 0.05)",
                      fontFamily: monoFamily,
                      fontSize: 19,
                      fontWeight: 700,
                      letterSpacing: 1.4,
                      color: "#3F3549",
                    }}
                  >
                    {t.tag}
                  </div>
                </div>

                <div>
                  <div
                    style={{
                      fontSize: 48,
                      fontWeight: 800,
                      letterSpacing: -1.4,
                      color: "#18121E",
                      lineHeight: 1.1,
                    }}
                  >
                    {t.name}
                  </div>
                  <div
                    style={{
                      marginTop: 10,
                      fontSize: 27,
                      fontWeight: 500,
                      color: "#665A70",
                    }}
                  >
                    {t.subtitle}
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {/* Row 2: CENTER HERO — Light Liquid Glass Card framing Real In-App Theme Picker */}
        <div
          style={{
            height: 650,
            borderRadius: 44,
            padding: "38px 44px 40px",
            boxSizing: "border-box",
            background:
              "linear-gradient(145deg, rgba(255, 255, 255, 0.66) 0%, rgba(255, 255, 255, 0.34) 55%, rgba(255, 248, 255, 0.50) 100%)",
            backdropFilter: "blur(28px) saturate(180%)",
            WebkitBackdropFilter: "blur(28px) saturate(180%)",
            border: "1.5px solid rgba(255, 255, 255, 0.88)",
            boxShadow:
              "0 28px 64px rgba(74, 42, 112, 0.14), inset 0 1.5px 0 rgba(255, 255, 255, 0.96), inset 0 -1px 0 rgba(124, 58, 237, 0.12)",
            display: "flex",
            flexDirection: "column",
            justifyContent: "space-between",
          }}
        >
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
            }}
          >
            <span
              style={{
                fontFamily: monoFamily,
                fontSize: 21,
                fontWeight: 700,
                letterSpacing: 1.8,
                color: "#6D28D9",
                textTransform: "uppercase",
              }}
            >
              LIVE THEME PICKER
            </span>
            <div
              style={{
                padding: "9px 18px",
                borderRadius: 999,
                background: "rgba(255, 255, 255, 0.68)",
                border: "1px solid rgba(109, 40, 217, 0.20)",
                color: "#5B21B6",
                fontFamily: monoFamily,
                fontSize: 19,
                fontWeight: 700,
                letterSpacing: 1.4,
              }}
            >
              INSTANT SWITCH
            </div>
          </div>

          {/* Real in-app theme picker crop with clean carousel fade & Midnigl mask */}
          <div
            style={{
              position: "relative",
              width: 1056,
              borderRadius: 32,
              overflow: "hidden",
              boxShadow: "0 20px 44px rgba(24, 14, 38, 0.24)",
            }}
          >
            <RawCropCard
              image="apps/BYOKchat/iOS/1.8/10-settings-themes.png"
              cropX={54}
              cropY={1236}
              cropW={1098}
              cropH={392}
              displayWidth={1056}
              radius={32}
              borderColor="rgba(255, 255, 255, 0.22)"
              shadow="none"
            />
            {/* Smooth horizontal carousel fade over right-edge tile */}
            <div
              style={{
                position: "absolute",
                top: 0,
                right: 0,
                bottom: 0,
                width: 240,
                background:
                  "linear-gradient(90deg, rgba(46, 36, 56, 0) 0%, rgba(46, 36, 56, 0.72) 52%, #2E2438 92%)",
                pointerEvents: "none",
              }}
            />
            {/* Clean mask covering clipped "Midnigl" label at bottom-right */}
            <div
              style={{
                position: "absolute",
                right: 0,
                bottom: 0,
                width: 225,
                height: 92,
                background:
                  "linear-gradient(90deg, rgba(46, 36, 56, 0) 0%, #2E2438 22%, #2E2438 100%)",
                pointerEvents: "none",
              }}
            />
          </div>

          <div
            style={{
              fontSize: 27,
              fontWeight: 600,
              color: "#433652",
              lineHeight: 1.32,
            }}
          >
            Switch light &amp; dark palettes live from Settings — every screen adapts instantly.
          </div>
        </div>

        {/* Row 3: 3-up Crisp White Theme Cards (Velvet, Paper, Iris) */}
        <div style={{ display: "flex", gap: 28, height: 392 }}>
          {THEMES_ROW_3.map((t) => {
            const Icon = t.icon;
            return (
              <div
                key={t.name}
                style={{
                  flex: 1,
                  borderRadius: 38,
                  padding: 34,
                  background: "rgba(255, 255, 255, 0.90)",
                  border: "1.5px solid rgba(24, 18, 30, 0.08)",
                  boxShadow: "0 18px 40px rgba(38, 26, 18, 0.07)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "flex-start",
                    justifyContent: "space-between",
                  }}
                >
                  <div
                    style={{
                      width: 124,
                      height: 86,
                      borderRadius: 22,
                      padding: "14px 16px",
                      boxSizing: "border-box",
                      background: t.tileBg,
                      border: `1.5px solid ${t.tileBorder}`,
                      boxShadow: "0 10px 22px rgba(24, 18, 30, 0.10)",
                      display: "flex",
                      alignItems: "flex-end",
                    }}
                  >
                    <Icon color={t.iconColor} size={30} />
                  </div>
                  <span
                    style={{
                      fontFamily: monoFamily,
                      fontSize: 17,
                      fontWeight: 700,
                      letterSpacing: 1.3,
                      color: "#7A6D85",
                    }}
                  >
                    {t.mode}
                  </span>
                </div>

                <div>
                  <div
                    style={{
                      fontSize: 38,
                      fontWeight: 800,
                      letterSpacing: -1,
                      color: "#18121E",
                      lineHeight: 1.12,
                    }}
                  >
                    {t.name}
                  </div>
                  <div
                    style={{
                      marginTop: 8,
                      fontSize: 24,
                      fontWeight: 500,
                      color: "#6B5F75",
                    }}
                  >
                    {t.subtitle}
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {/* Row 4: Asymmetric 7:5 Contrast Pair (Also Included + 14+ Stat Card) */}
        <div style={{ display: "flex", gap: 28, flex: 1 }}>
          <div
            style={{
              flex: 7,
              borderRadius: 42,
              padding: "36px 38px",
              boxSizing: "border-box",
              background: "rgba(255, 255, 255, 0.92)",
              border: "1.5px solid rgba(24, 18, 30, 0.08)",
              boxShadow:
                "0 20px 44px rgba(38, 26, 18, 0.07), inset 0 1px 0 rgba(255, 255, 255, 0.95)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
            }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <span
                style={{
                  fontFamily: monoFamily,
                  fontSize: 20,
                  fontWeight: 700,
                  letterSpacing: 1.6,
                  color: "#6D28D9",
                  textTransform: "uppercase",
                }}
              >
                ALSO INCLUDED
              </span>
              <span
                style={{
                  fontFamily: monoFamily,
                  fontSize: 18,
                  fontWeight: 600,
                  letterSpacing: 1.1,
                  color: "#6B5F75",
                  textTransform: "uppercase",
                }}
              >
                LIGHT &amp; DARK
              </span>
            </div>

            <div
              style={{
                display: "grid",
                gridTemplateColumns: "repeat(2, 1fr)",
                gap: 18,
              }}
            >
              {THEMES_ALSO_INCLUDED.map((item) => {
                const Icon = item.icon;
                return (
                  <div
                    key={item.name}
                    style={{
                      height: 132,
                      borderRadius: 26,
                      padding: "0 22px",
                      boxSizing: "border-box",
                      background: "#F7F3EC",
                      border: "1px solid rgba(24, 18, 30, 0.08)",
                      display: "flex",
                      alignItems: "center",
                      gap: 16,
                    }}
                  >
                    <div
                      style={{
                        width: 64,
                        height: 64,
                        borderRadius: 18,
                        background: item.bg,
                        border: "1px solid rgba(255, 255, 255, 0.14)",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <Icon color={item.iconColor} size={28} />
                    </div>
                    <div style={{ minWidth: 0 }}>
                      <div
                        style={{
                          fontSize: 27,
                          fontWeight: 800,
                          letterSpacing: -0.6,
                          color: "#18121E",
                          lineHeight: 1.15,
                        }}
                      >
                        {item.name}
                      </div>
                      <div
                        style={{
                          marginTop: 4,
                          fontSize: 21,
                          fontWeight: 500,
                          color: "#6B5F75",
                        }}
                      >
                        {item.subtitle}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            <div
              style={{
                fontFamily: monoFamily,
                fontSize: 18,
                fontWeight: 600,
                letterSpacing: 1.1,
                color: "#6B5F75",
                textTransform: "uppercase",
                whiteSpace: "nowrap",
              }}
            >
              MATCH SYSTEM OR PICK YOUR FAVORITE
            </div>
          </div>

          <div
            style={{
              flex: 5,
              borderRadius: 42,
              padding: 40,
              background:
                "linear-gradient(145deg, #7C3AED 0%, #6D28D9 52%, #4C1D95 100%)",
              boxShadow: "0 24px 52px rgba(91, 33, 182, 0.28)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              color: "#FFFFFF",
            }}
          >
            <div
              style={{
                fontSize: 124,
                fontWeight: 800,
                letterSpacing: -5,
                lineHeight: 0.92,
              }}
            >
              14+
            </div>
            <div>
              <div
                style={{
                  fontSize: 34,
                  fontWeight: 800,
                  letterSpacing: -0.8,
                  lineHeight: 1.15,
                }}
              >
                Handcrafted Themes
              </div>
              <div
                style={{
                  marginTop: 10,
                  fontSize: 24,
                  fontWeight: 500,
                  color: "rgba(245, 238, 255, 0.84)",
                  lineHeight: 1.32,
                }}
              >
                Light &amp; dark palettes tuned for native iOS.
              </div>
            </div>
          </div>
        </div>
      </div>

      <GrainOverlay dark={false} />
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*     8. PRIVACY — Warm Paper Editorial Cards (Matches 02_providers Style)   */
/* -------------------------------------------------------------------------- */

const LockIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <rect
      x="4.5"
      y="10.5"
      width="15"
      height="10.5"
      rx="3"
      stroke="#FFFFFF"
      strokeWidth="2"
    />
    <path
      d="M8 10.5V7.5a4 4 0 0 1 8 0v3"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinecap="round"
    />
    <circle cx="12" cy="15.5" r="1.5" fill="#FFFFFF" />
  </svg>
);

const DirectIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <path
      d="M13 2.5L4.5 13.5h6.5L10 21.5l9.5-11.5h-6.5l0-7.5Z"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinejoin="round"
    />
  </svg>
);

const ShieldIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <path
      d="M12 2.8L4.5 6v5.4c0 4.9 3.2 9 7.5 10.2 4.3-1.2 7.5-5.3 7.5-10.2V6L12 2.8Z"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path
      d="M9 12.2l2.1 2.1 4.2-4.4"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

const EyeOffIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <path
      d="M3.5 3.5l17 17"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinecap="round"
    />
    <path
      d="M10.6 6.2A9.8 9.8 0 0 1 12 6c5 0 8.6 3.5 9.8 6a12.4 12.4 0 0 1-3.1 3.9M6.7 8.4A12.4 12.4 0 0 0 2.2 12c1.2 2.5 4.8 6 9.8 6 1.5 0 2.9-.3 4.1-.9"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <path
      d="M9.9 9.9a3 3 0 0 0 4.2 4.2"
      stroke="#FFFFFF"
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

const PRIVACY_PILLARS = [
  {
    index: "01",
    eyebrow: "KEYCHAIN STORAGE",
    title: "Apple Keychain",
    body: "API keys are encrypted inside Apple Keychain on your device and never uploaded to third-party servers.",
    tileBg: "#6D28D9",
    eyebrowColor: "#6D28D9",
    dark: false,
    icon: LockIcon,
  },
  {
    index: "02",
    eyebrow: "ZERO MIDDLEMAN",
    title: "Direct to Provider",
    body: "Requests travel straight from your iPhone to Anthropic, OpenAI, Gemini, or your local Ollama host — no proxy, no markup.",
    tileBg: "#D97757",
    eyebrowColor: "#F4A98C",
    dark: true,
    icon: DirectIcon,
  },
  {
    index: "03",
    eyebrow: "ON-DEVICE FIRST",
    title: "Local-First History",
    body: "Chats, projects, files, and usage stats stay locally on your iPhone with full backup export & import.",
    tileBg: "#21192B",
    eyebrowColor: "#5B4B6B",
    dark: false,
    icon: ShieldIcon,
  },
  {
    index: "04",
    eyebrow: "ZERO DATA COLLECTION",
    title: "No Telemetry",
    body: "This app does not collect any data. No tracking, no third-party analytics, and no telemetry — ever.",
    tileBg: "#D97706",
    eyebrowColor: "#B45309",
    dark: false,
    icon: EyeOffIcon,
  },
] as const;

const PrivacyFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <AbsoluteFill
      style={{
        background:
          "linear-gradient(165deg, #FBF8F3 0%, #F3ECE2 54%, #EAE0D2 100%)",
        fontFamily,
        overflow: "hidden",
      }}
    >
      {/* Subtle luminous washes matching 02_providers */}
      <div
        style={{
          position: "absolute",
          right: -180,
          top: -120,
          width: 980,
          height: 980,
          background:
            "radial-gradient(circle, rgba(139, 92, 246, 0.16) 0%, transparent 66%)",
          filter: "blur(24px)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -160,
          bottom: -140,
          width: 960,
          height: 960,
          background:
            "radial-gradient(circle, rgba(217, 119, 87, 0.15) 0%, transparent 66%)",
          filter: "blur(24px)",
        }}
      />

      {/* Vertically balanced manifesto stack */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          padding: "136px 88px 120px",
          boxSizing: "border-box",
          zIndex: 6,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          fontFamily,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#18121E"
          subheadInk="#574C61"
          highlightGradient="linear-gradient(96deg, #6D28D9 0%, #9333EA 50%, #D97757 100%)"
          headlineSize={132}
          lineHeight={0.99}
          subheadSize={37}
          pills={["No Proxy Servers", "No Telemetry", "Full Backup Export"]}
          pillStyle={{
            bg: "rgba(24, 18, 30, 0.06)",
            border: "rgba(24, 18, 30, 0.14)",
            color: "#382B42",
          }}
        />

        {/* 4 Privacy Pillar Cards — Card 02 dominant dark hero (~2.2× height) with embedded direct-flow diagram */}
        <div style={{ display: "flex", flexDirection: "column", gap: 30 }}>
          {PRIVACY_PILLARS.map((pillar) => {
            const Icon = pillar.icon;

            if (pillar.dark) {
              return (
                <div
                  key={pillar.index}
                  style={{
                    minHeight: 740,
                    borderRadius: 44,
                    padding: "56px 52px",
                    boxSizing: "border-box",
                    background:
                      "linear-gradient(145deg, #21192B 0%, #130E1A 100%)",
                    border: "1.5px solid rgba(255, 255, 255, 0.12)",
                    boxShadow: "0 28px 60px rgba(20, 12, 32, 0.28)",
                    display: "flex",
                    flexDirection: "column",
                    justifyContent: "space-between",
                    gap: 44,
                  }}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "flex-start",
                      gap: 36,
                    }}
                  >
                    <div
                      style={{
                        width: 116,
                        height: 116,
                        borderRadius: 30,
                        background: pillar.tileBg,
                        boxShadow: `0 16px 32px ${pillar.tileBg}48`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                        marginTop: 6,
                      }}
                    >
                      <Icon />
                    </div>

                    <div style={{ flex: 1 }}>
                      <div
                        style={{
                          display: "flex",
                          alignItems: "center",
                          gap: 14,
                          fontFamily: monoFamily,
                          fontSize: 22,
                          fontWeight: 700,
                          letterSpacing: 1.8,
                          color: pillar.eyebrowColor,
                          textTransform: "uppercase",
                        }}
                      >
                        <span>{pillar.index}</span>
                        <span style={{ opacity: 0.45 }}>·</span>
                        <span>{pillar.eyebrow}</span>
                      </div>
                      <div
                        style={{
                          marginTop: 14,
                          fontSize: 56,
                          fontWeight: 800,
                          letterSpacing: -1.6,
                          color: "#F8F2FD",
                          lineHeight: 1.08,
                        }}
                      >
                        {pillar.title}
                      </div>
                      <div
                        style={{
                          marginTop: 18,
                          fontSize: 32,
                          fontWeight: 500,
                          color: "#C4B4D4",
                          lineHeight: 1.44,
                        }}
                      >
                        {pillar.body}
                      </div>
                    </div>
                  </div>

                  {/* Embedded direct-flow route diagram inside Card 02 */}
                  <div
                    style={{
                      borderRadius: 30,
                      padding: "44px 36px",
                      background: "rgba(255, 255, 255, 0.05)",
                      border: "1.5px solid rgba(255, 255, 255, 0.12)",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                    }}
                  >
                    <div
                      style={{
                        padding: "18px 30px",
                        borderRadius: 20,
                        background: "rgba(255, 255, 255, 0.08)",
                        border: "1px solid rgba(255, 255, 255, 0.18)",
                        fontSize: 28,
                        fontWeight: 700,
                        color: "#FAF5FF",
                        whiteSpace: "nowrap",
                      }}
                    >
                      Your iPhone
                    </div>

                    <div
                      style={{
                        flex: 1,
                        margin: "0 28px",
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        gap: 14,
                      }}
                    >
                      <div
                        style={{
                          fontFamily: monoFamily,
                          fontSize: 20,
                          fontWeight: 700,
                          letterSpacing: 1.8,
                          color: "#F4A98C",
                          textTransform: "uppercase",
                          whiteSpace: "nowrap",
                        }}
                      >
                        DIRECT HTTPS · YOUR KEY
                      </div>
                      <div
                        style={{
                          width: "100%",
                          height: 4,
                          background:
                            "linear-gradient(90deg, rgba(183, 131, 242, 0.36) 0%, #D8B4FE 48%, #D97757 100%)",
                          borderRadius: 999,
                        }}
                      />
                    </div>

                    <div
                      style={{
                        padding: "18px 30px",
                        borderRadius: 20,
                        background: "rgba(217, 119, 87, 0.22)",
                        border: "1px solid rgba(244, 169, 140, 0.45)",
                        fontSize: 28,
                        fontWeight: 700,
                        color: "#FFF1EB",
                        whiteSpace: "nowrap",
                      }}
                    >
                      AI Provider
                    </div>
                  </div>
                </div>
              );
            }

            return (
              <div
                key={pillar.index}
                style={{
                  borderRadius: 42,
                  padding: "42px 48px",
                  background: "rgba(255, 255, 255, 0.92)",
                  border: "1.5px solid rgba(24, 18, 30, 0.08)",
                  boxShadow:
                    "0 20px 44px rgba(38, 26, 18, 0.07), inset 0 1px 0 rgba(255, 255, 255, 0.95)",
                  display: "flex",
                  alignItems: "flex-start",
                  gap: 34,
                }}
              >
                <div
                  style={{
                    width: 108,
                    height: 108,
                    borderRadius: 28,
                    background: pillar.tileBg,
                    boxShadow: `0 14px 28px ${pillar.tileBg}40`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                    marginTop: 4,
                  }}
                >
                  <Icon />
                </div>

                <div style={{ flex: 1 }}>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 14,
                      fontFamily: monoFamily,
                      fontSize: 21,
                      fontWeight: 700,
                      letterSpacing: 1.8,
                      color: pillar.eyebrowColor,
                      textTransform: "uppercase",
                    }}
                  >
                    <span>{pillar.index}</span>
                    <span style={{ opacity: 0.45 }}>·</span>
                    <span>{pillar.eyebrow}</span>
                  </div>
                  <div
                    style={{
                      marginTop: 10,
                      fontSize: 46,
                      fontWeight: 800,
                      letterSpacing: -1.4,
                      color: "#18121E",
                      lineHeight: 1.1,
                    }}
                  >
                    {pillar.title}
                  </div>
                  <div
                    style={{
                      marginTop: 12,
                      fontSize: 30,
                      fontWeight: 500,
                      color: "#574C61",
                      lineHeight: 1.42,
                    }}
                  >
                    {pillar.body}
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </div>

      <GrainOverlay dark={false} />
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*          9. LIBRARY — Warm Sand Top-Right Crop + Bottom-Left Copy          */
/* -------------------------------------------------------------------------- */

const LibraryFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/15-library.png",
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <AbsoluteFill
      style={{
        background:
          "linear-gradient(162deg, #FAF6EE 0%, #F1E9DC 54%, #E6DAC6 100%)",
        fontFamily,
        overflow: "hidden",
      }}
    >
      {/* Subtle warm violet + teal editorial washes */}
      <div
        style={{
          position: "absolute",
          left: -140,
          bottom: -140,
          width: 960,
          height: 960,
          background:
            "radial-gradient(circle, rgba(124, 58, 237, 0.14) 0%, transparent 66%)",
          filter: "blur(32px)",
        }}
      />
      <div
        style={{
          position: "absolute",
          right: -120,
          top: 400,
          width: 880,
          height: 980,
          background:
            "radial-gradient(circle, rgba(13, 148, 136, 0.14) 0%, transparent 66%)",
          filter: "blur(32px)",
        }}
      />

      {/* Minimal editorial metadata tucked into the open left sand strip */}
      <div
        style={{
          position: "absolute",
          left: 72,
          top: 1380,
          width: 222,
          zIndex: 5,
          borderRadius: 32,
          padding: "28px 24px",
          background: "rgba(255, 255, 255, 0.90)",
          border: "1.5px solid rgba(30, 22, 36, 0.08)",
          boxShadow: "0 20px 44px rgba(42, 30, 18, 0.10)",
          display: "flex",
          flexDirection: "column",
          gap: 10,
        }}
      >
        <div
          style={{
            fontFamily: monoFamily,
            fontSize: 17,
            fontWeight: 700,
            letterSpacing: 1.5,
            color: "#7C3AED",
            textTransform: "uppercase",
          }}
        >
          ON-DEVICE
        </div>
        <div
          style={{
            fontSize: 56,
            fontWeight: 800,
            letterSpacing: -2.2,
            color: "#1E1624",
            lineHeight: 0.95,
          }}
        >
          12
        </div>
        <div
          style={{
            fontSize: 22,
            fontWeight: 600,
            color: "#5C5065",
            lineHeight: 1.25,
          }}
        >
          Saved files · instant search
        </div>
      </div>

      {/* Zoomed Burgundy iPhone descending cleanly from top-right */}
      <FramedPhone
        image={mainImage}
        x={310}
        y={-340}
        frameWidth={1120}
        frame="burgundy"
        shadowColor="rgba(34, 22, 16, 0.30)"
      />

      {/* Bottom-left dark editorial typography */}
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          bottom: 122,
          zIndex: 6,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#1E1624"
          subheadInk="#594C61"
          highlightGradient="linear-gradient(96deg, #6D28D9 0%, #4F46E5 55%, #0D9488 100%)"
          headlineSize={122}
          lineHeight={1.01}
          subheadSize={36}
          pills={["Images", "Markdown", "Code", "PDFs"]}
          pillStyle={{
            bg: "rgba(30, 22, 36, 0.06)",
            border: "rgba(30, 22, 36, 0.14)",
            color: "#382B42",
          }}
        />
      </div>

      <GrainOverlay dark={false} />
    </AbsoluteFill>
  );
};

/* -------------------------------------------------------------------------- */
/*                                    Root                                    */
/* -------------------------------------------------------------------------- */

export const IosFancyScreenshot: React.FC<IosFancyScreenshotProps> = (
  props
) => {
  useAppFonts(BYOKCHAT_FONTS);

  switch (props.scene) {
    case "hero":
      return <HeroFancyScene {...props} />;
    case "providers":
      return <ProvidersFancyScene {...props} />;
    case "rich-render":
      return <RichRenderFancyScene {...props} />;
    case "tools":
      return <ToolsFancyScene {...props} />;
    case "projects":
      return <ProjectsFancyScene {...props} />;
    case "analytics":
      return <AnalyticsFancyScene {...props} />;
    case "themes":
      return <ThemesFancyScene {...props} />;
    case "privacy":
      return <PrivacyFancyScene {...props} />;
    case "library":
      return <LibraryFancyScene {...props} />;
  }
};
