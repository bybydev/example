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
/*          3. RICH RENDER — Midnight Top-Cropped Phone, Bottom Copy          */
/* -------------------------------------------------------------------------- */

const RichRenderFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/03-chat-rich-render.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(170deg, #0D1528 0%, #090E1C 55%, #060912 100%)"
    glowA="#38BDF8"
    glowAOpacity={0.28}
    glowB="#818CF8"
    glowBOpacity={0.32}
    grid
    gridColor="255,255,255"
    gridOpacity={0.04}
    gridDivisions={24}
  >
    {/* Cyan/Indigo halo behind top-entering phone */}
    <div
      style={{
        position: "absolute",
        left: 80,
        top: 120,
        width: 1160,
        height: 1840,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 50% 48%, rgba(56, 189, 248, 0.24) 0%, rgba(129, 140, 248, 0.14) 44%, transparent 72%)",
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
      glowColor="rgba(56, 189, 248, 0.22)"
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
        ink="#F4F8FF"
        subheadInk="#AEBED8"
        highlightGradient="linear-gradient(96deg, #E0F2FE 0%, #38BDF8 48%, #818CF8 100%)"
        headlineSize={106}
        lineHeight={1.03}
        subheadSize={35}
        textShadow="0 12px 40px rgba(4, 8, 20, 0.6)"
        pills={["Diagrams", "Tables", "LaTeX", "Code"]}
        pillStyle={{
          bg: "rgba(56, 189, 248, 0.12)",
          border: "rgba(56, 189, 248, 0.34)",
          color: "#BAE6FD",
        }}
      />
    </div>

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*          4. TOOLS — Espresso+Amber Left MCP Stack + Right-Bleed Phone      */
/* -------------------------------------------------------------------------- */

const MCP_STACK = [
  {
    name: "GitHub",
    meta: "3 of 4 tools",
    icon: "apps/BYOKchat/shared/icons/mcp-github.svg",
    accent: "#F59E0B",
  },
  {
    name: "Linear",
    meta: "4 of 4 tools",
    icon: "apps/BYOKchat/shared/icons/mcp-linear.svg",
    accent: "#A78BFA",
  },
  {
    name: "Context7",
    meta: "2 of 2 tools",
    icon: "apps/BYOKchat/shared/icons/mcp-context7.svg",
    accent: "#38BDF8",
  },
  {
    name: "Exa Search",
    meta: "3 of 3 tools",
    icon: "apps/BYOKchat/shared/icons/mcp-exa.svg",
    accent: "#34D399",
  },
  {
    name: "Supabase",
    meta: "Database",
    icon: "apps/BYOKchat/shared/icons/mcp-supabase.svg",
    accent: "#10B981",
  },
  {
    name: "Stripe",
    meta: "Payments",
    icon: "apps/BYOKchat/shared/icons/mcp-stripe.svg",
    accent: "#818CF8",
  },
  {
    name: "Cloudflare",
    meta: "Docs & Edge",
    icon: "apps/BYOKchat/shared/icons/mcp-cloudflare.svg",
    accent: "#FB923C",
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

      {/* Left floating MCP server stack */}
      <div
        style={{
          position: "absolute",
          left: 72,
          top: 716,
          bottom: 132,
          width: 376,
          zIndex: 6,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          fontFamily,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          {MCP_STACK.map((server) => (
            <div
              key={server.name}
              style={{
                borderRadius: 30,
                padding: "26px 24px",
                background:
                  "linear-gradient(145deg, rgba(46, 37, 32, 0.92) 0%, rgba(27, 21, 18, 0.94) 100%)",
                border: "1.5px solid rgba(255, 240, 220, 0.13)",
                boxShadow:
                  "0 20px 44px rgba(0, 0, 0, 0.44), inset 0 1px 0 rgba(255, 255, 255, 0.16)",
                display: "flex",
                alignItems: "center",
                gap: 18,
              }}
            >
              <div
                style={{
                  width: 68,
                  height: 68,
                  borderRadius: 20,
                  background: `${server.accent}24`,
                  border: `1.5px solid ${server.accent}52`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  flexShrink: 0,
                }}
              >
                <Img
                  src={staticFile(server.icon)}
                  style={{
                    width: 36,
                    height: 36,
                    filter: "brightness(0) invert(1)",
                    display: "block",
                  }}
                />
              </div>

              <div style={{ display: "flex", flexDirection: "column", minWidth: 0 }}>
                <div
                  style={{
                    fontSize: 30,
                    fontWeight: 800,
                    letterSpacing: -0.6,
                    color: "#FDF8F2",
                    lineHeight: 1.15,
                  }}
                >
                  {server.name}
                </div>
                <div
                  style={{
                    marginTop: 5,
                    display: "flex",
                    alignItems: "center",
                    gap: 8,
                    fontSize: 21,
                    fontWeight: 500,
                    color: "#C4B5A5",
                  }}
                >
                  <span
                    style={{
                      width: 9,
                      height: 9,
                      borderRadius: 999,
                      background: "#4ADE80",
                      boxShadow: "0 0 10px rgba(74, 222, 128, 0.8)",
                      display: "inline-block",
                      flexShrink: 0,
                    }}
                  />
                  <span>{server.meta}</span>
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Approval guard card */}
        <div
          style={{
            borderRadius: 32,
            padding: "30px 28px",
            background: "rgba(245, 158, 11, 0.13)",
            border: "1.5px solid rgba(251, 191, 36, 0.38)",
            boxShadow: "0 20px 44px rgba(0, 0, 0, 0.36)",
            display: "flex",
            flexDirection: "column",
            gap: 14,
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
              lineHeight: 1.32,
            }}
          >
            Ask before tools run. Toggle any server per conversation.
          </div>
          <div style={{ display: "flex", gap: 10, marginTop: 4 }}>
            {["Ask", "Allow", "Off"].map((mode, idx) => (
              <div
                key={mode}
                style={{
                  padding: "8px 16px",
                  borderRadius: 999,
                  background:
                    idx === 0
                      ? "rgba(251, 191, 36, 0.28)"
                      : "rgba(255, 255, 255, 0.08)",
                  border:
                    idx === 0
                      ? "1px solid rgba(251, 191, 36, 0.55)"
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
        x={486}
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
/*     5. PROJECTS — Deep Aubergine + Dual Layered Burgundy Phones            */
/* -------------------------------------------------------------------------- */

const ProjectsFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/13-projects-list.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(158deg, #241B30 0%, #161020 52%, #0D0914 100%)"
    glowA="#34D399"
    glowAOpacity={0.22}
    glowB="#B783F2"
    glowBOpacity={0.3}
    grid
    gridColor="255,255,255"
    gridOpacity={0.038}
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
        ink="#F8F2FD"
        subheadInk="#CBBADE"
        highlightGradient="linear-gradient(96deg, #F3E8FF 0%, #B783F2 42%, #34D399 100%)"
        headlineSize={114}
        lineHeight={1.02}
        subheadSize={35}
        textShadow="0 12px 42px rgba(8, 4, 16, 0.52)"
        pills={["Instructions", "Files", "Prompts", "Model & MCP"]}
        pillStyle={{
          bg: "rgba(52, 211, 153, 0.12)",
          border: "rgba(52, 211, 153, 0.34)",
          color: "#A7F3D0",
        }}
      />
    </div>

    {/* Soft aubergine-emerald halo behind the layered devices */}
    <div
      style={{
        position: "absolute",
        left: 60,
        top: 760,
        width: 1220,
        height: 1920,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 52% 48%, rgba(183, 131, 242, 0.28) 0%, rgba(52, 211, 153, 0.14) 46%, transparent 72%)",
        filter: "blur(44px)",
      }}
    />

    {/* Back phone (recessed left, gently fanned): colorful Projects list */}
    <div
      style={{
        position: "absolute",
        inset: 0,
        zIndex: 2,
        filter: "brightness(0.84)",
        pointerEvents: "none",
      }}
    >
      <FramedPhone
        image={mainImage}
        x={46}
        y={668}
        frameWidth={880}
        rotate={-4.5}
        frame="burgundy"
        shadowColor="rgba(0, 0, 0, 0.54)"
        zIndex={2}
      />
    </div>

    {/* Front phone (upright right, 100% screen width visible): Product Launch detail */}
    <FramedPhone
      image="apps/BYOKchat/iOS/1.8/08-project-detail.png"
      x={392}
      y={1040}
      frameWidth={980}
      frame="burgundy"
      shadowColor="rgba(4, 2, 10, 0.72)"
      glowColor="rgba(52, 211, 153, 0.20)"
      zIndex={4}
    />

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*          6. ANALYTICS — Obsidian Slate + Real Analytics Device             */
/* -------------------------------------------------------------------------- */

const AnalyticsFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
  mainImage = "apps/BYOKchat/iOS/1.8/09-analytics.png",
}) => (
  <ThumbnailBackground
    base="linear-gradient(165deg, #0D1424 0%, #090D16 54%, #06080E 100%)"
    glowA="#38BDF8"
    glowAOpacity={0.3}
    glowB="#A78BFA"
    glowBOpacity={0.28}
    grid
    gridColor="255,255,255"
    gridOpacity={0.04}
    gridDivisions={24}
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
        ink="#F3F7FF"
        subheadInk="#A6B7D1"
        highlightGradient="linear-gradient(96deg, #E0F2FE 0%, #38BDF8 45%, #A78BFA 100%)"
        headlineSize={112}
        lineHeight={1.03}
        subheadSize={36}
        textShadow="0 12px 42px rgba(0, 0, 0, 0.55)"
        pills={["On-Device", "Per-Token Cost", "Model Share"]}
        pillStyle={{
          bg: "rgba(56, 189, 248, 0.12)",
          border: "rgba(56, 189, 248, 0.34)",
          color: "#BAE6FD",
        }}
      />
    </div>

    {/* Soft cyan/violet halo behind the left-aligned device */}
    <div
      style={{
        position: "absolute",
        left: -20,
        top: 780,
        width: 1240,
        height: 1960,
        zIndex: 1,
        background:
          "radial-gradient(ellipse at 46% 48%, rgba(56, 189, 248, 0.24) 0%, rgba(167, 139, 250, 0.16) 44%, transparent 72%)",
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
      glowColor="rgba(56, 189, 248, 0.22)"
    />

    <GrainOverlay dark />
  </ThumbnailBackground>
);

/* -------------------------------------------------------------------------- */
/*           7. THEMES — Plum & Rose Studio Swatch Gallery (No Device)        */
/* -------------------------------------------------------------------------- */

const THEME_SWATCHES = [
  {
    name: "Aubergine",
    mode: "DARK",
    bg: "#211A29",
    surface: "#342842",
    accent: "#B783F2",
    ink: "#F5EFFA",
    muted: "#BCA9CE",
    border: "rgba(183, 131, 242, 0.34)",
  },
  {
    name: "Daylight",
    mode: "LIGHT",
    bg: "#F5F7FC",
    surface: "#FFFFFF",
    accent: "#4F6BFF",
    ink: "#151926",
    muted: "#646E85",
    border: "rgba(21, 25, 38, 0.12)",
  },
  {
    name: "Midnight",
    mode: "DARK",
    bg: "#08111F",
    surface: "#14233B",
    accent: "#5EA8FF",
    ink: "#F0F6FF",
    muted: "#91A9CC",
    border: "rgba(94, 168, 255, 0.30)",
  },
  {
    name: "Velvet",
    mode: "DARK",
    bg: "#1B0E16",
    surface: "#331B29",
    accent: "#FB7185",
    ink: "#FFF1F5",
    muted: "#D4A3B3",
    border: "rgba(251, 113, 133, 0.32)",
  },
  {
    name: "Paper",
    mode: "LIGHT",
    bg: "#F4EEE3",
    surface: "#FFFDF9",
    accent: "#C2592A",
    ink: "#261E18",
    muted: "#78695E",
    border: "rgba(38, 30, 24, 0.12)",
  },
  {
    name: "Iris",
    mode: "LIGHT",
    bg: "#EFEAF8",
    surface: "#FFFFFF",
    accent: "#7C3AED",
    ink: "#1E1633",
    muted: "#695C85",
    border: "rgba(124, 58, 237, 0.22)",
  },
  {
    name: "Evergreen",
    mode: "DARK",
    bg: "#0C1B17",
    surface: "#17322A",
    accent: "#34D399",
    ink: "#ECFEF7",
    muted: "#95BFB0",
    border: "rgba(52, 211, 153, 0.30)",
  },
  {
    name: "Ember",
    mode: "DARK",
    bg: "#1C120C",
    surface: "#332116",
    accent: "#F59E0B",
    ink: "#FFF7ED",
    muted: "#CBB097",
    border: "rgba(245, 158, 11, 0.32)",
  },
] as const;

const ThemesFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;
  const leftCol = THEME_SWATCHES.filter((_, idx) => idx % 2 === 0);
  const rightCol = THEME_SWATCHES.filter((_, idx) => idx % 2 === 1);

  const renderCard = (t: (typeof THEME_SWATCHES)[number]) => (
    <div
      key={t.name}
      style={{
        height: 336,
        borderRadius: 36,
        padding: 34,
        background: t.bg,
        border: `1.5px solid ${t.border}`,
        boxShadow: "0 24px 50px rgba(0, 0, 0, 0.36)",
        display: "flex",
        flexDirection: "column",
        justifyContent: "space-between",
        fontFamily,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
        }}
      >
        <div>
          <div
            style={{
              fontSize: 38,
              fontWeight: 800,
              letterSpacing: -1,
              color: t.ink,
              lineHeight: 1.1,
            }}
          >
            {t.name}
          </div>
          <div
            style={{
              marginTop: 6,
              fontFamily: monoFamily,
              fontSize: 18,
              fontWeight: 700,
              letterSpacing: 1.4,
              color: t.muted,
            }}
          >
            {t.mode} · {t.accent}
          </div>
        </div>
        <div
          style={{
            width: 52,
            height: 52,
            borderRadius: 999,
            background: t.accent,
            boxShadow: `0 0 24px ${t.accent}66`,
          }}
        />
      </div>

      {/* Mini authentic UI preview strip */}
      <div
        style={{
          borderRadius: 22,
          padding: "18px 20px",
          background: t.surface,
          border: `1px solid ${t.border}`,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          gap: 14,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", gap: 10, flex: 1 }}>
          <div
            style={{
              height: 12,
              width: "82%",
              borderRadius: 999,
              background: t.ink,
              opacity: 0.78,
            }}
          />
          <div
            style={{
              height: 10,
              width: "56%",
              borderRadius: 999,
              background: t.muted,
              opacity: 0.55,
            }}
          />
        </div>
        <div
          style={{
            padding: "10px 18px",
            borderRadius: 999,
            background: t.accent,
            color: t.mode === "LIGHT" ? "#FFFFFF" : "#120B18",
            fontFamily: monoFamily,
            fontSize: 17,
            fontWeight: 800,
            letterSpacing: 1,
          }}
        >
          CHAT
        </div>
      </div>
    </div>
  );

  return (
    <ThumbnailBackground
      base="linear-gradient(160deg, #271221 0%, #170B16 54%, #0E070F 100%)"
      glowA="#FB7185"
      glowAOpacity={0.3}
      glowB="#C084FC"
      glowBOpacity={0.28}
      grid
      gridColor="255,240,248"
      gridOpacity={0.036}
      gridDivisions={24}
    >
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 120,
          zIndex: 6,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#FFF3F8"
          subheadInk="#D8B8CB"
          highlightGradient="linear-gradient(96deg, #FFE4E6 0%, #FB7185 50%, #C084FC 100%)"
          headlineSize={122}
          lineHeight={1.01}
          subheadSize={36}
          textShadow="0 12px 42px rgba(0, 0, 0, 0.5)"
        />
      </div>

      {/* Asymmetric staggered 2×4 swatch grid */}
      <div
        style={{
          position: "absolute",
          left: 88,
          right: 88,
          top: 598,
          zIndex: 5,
          display: "flex",
          gap: 28,
        }}
      >
        <div style={{ flex: 1, display: "flex", flexDirection: "column", gap: 28 }}>
          {leftCol.map(renderCard)}
        </div>
        <div
          style={{
            flex: 1,
            display: "flex",
            flexDirection: "column",
            gap: 28,
            marginTop: 38,
          }}
        >
          {rightCol.map(renderCard)}
        </div>
      </div>

      {/* Real in-app theme picker carousel anchored cleanly at bottom */}
      <div
        style={{
          position: "absolute",
          left: 88,
          top: 2190,
          zIndex: 6,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 24,
        }}
      >
        <RawCropCard
          image="apps/BYOKchat/iOS/1.8/10-settings-themes.png"
          cropX={48}
          cropY={1240}
          cropW={1110}
          cropH={387}
          displayWidth={1144}
          radius={40}
          borderColor="rgba(251, 113, 133, 0.28)"
          shadow="0 28px 64px rgba(0, 0, 0, 0.52)"
        />
        <div
          style={{
            fontFamily: monoFamily,
            fontSize: 22,
            fontWeight: 700,
            letterSpacing: 2,
            color: "#E7BFD3",
            textTransform: "uppercase",
          }}
        >
          14+ HANDCRAFTED LIGHT & DARK THEMES · INSTANT LIVE SWITCHING
        </div>
      </div>

      <GrainOverlay dark />
    </ThumbnailBackground>
  );
};

/* -------------------------------------------------------------------------- */
/*          8. PRIVACY — Deep Swiss Cobalt Manifesto (No Device)              */
/* -------------------------------------------------------------------------- */

const LockIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <rect
      x="4.5"
      y="10.5"
      width="15"
      height="10.5"
      rx="3"
      stroke="#93C5FD"
      strokeWidth="2"
    />
    <path
      d="M8 10.5V7.5a4 4 0 0 1 8 0v3"
      stroke="#93C5FD"
      strokeWidth="2"
      strokeLinecap="round"
    />
    <circle cx="12" cy="15.5" r="1.5" fill="#E0F2FE" />
  </svg>
);

const DirectIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <path
      d="M13 2.5L4.5 13.5h6.5L10 21.5l9.5-11.5h-6.5l0-7.5Z"
      stroke="#7DD3FC"
      strokeWidth="2"
      strokeLinejoin="round"
    />
  </svg>
);

const ShieldIcon: React.FC = () => (
  <svg width={52} height={52} viewBox="0 0 24 24" fill="none">
    <path
      d="M12 2.8L4.5 6v5.4c0 4.9 3.2 9 7.5 10.2 4.3-1.2 7.5-5.3 7.5-10.2V6L12 2.8Z"
      stroke="#C4B5FD"
      strokeWidth="2"
      strokeLinejoin="round"
    />
    <path
      d="M9 12.2l2.1 2.1 4.2-4.4"
      stroke="#E9D5FF"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

const EyeOffIcon: React.FC = () => (
  <svg width={54} height={54} viewBox="0 0 24 24" fill="none">
    <path
      d="M3.5 3.5l17 17"
      stroke="#6EE7B7"
      strokeWidth="2"
      strokeLinecap="round"
    />
    <path
      d="M10.6 6.2A9.8 9.8 0 0 1 12 6c5 0 8.6 3.5 9.8 6a12.4 12.4 0 0 1-3.1 3.9M6.7 8.4A12.4 12.4 0 0 0 2.2 12c1.2 2.5 4.8 6 9.8 6 1.5 0 2.9-.3 4.1-.9"
      stroke="#6EE7B7"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <path
      d="M9.9 9.9a3 3 0 0 0 4.2 4.2"
      stroke="#D1FAE5"
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

const PrivacyFancyScene: React.FC<IosFancyScreenshotProps> = ({
  headlineLines,
  highlightLine,
  subheadLines,
}) => {
  const { fontFamily, monoFamily } = BYOKCHAT_THEME;

  return (
    <ThumbnailBackground
      base="linear-gradient(162deg, #0D1B38 0%, #081226 52%, #050B18 100%)"
      glowA="#3B82F6"
      glowAOpacity={0.34}
      glowB="#10B981"
      glowBOpacity={0.22}
      grid
      gridColor="191,219,254"
      gridOpacity={0.04}
      gridDivisions={24}
    >
      {/* Concentric architectural radar arcs top-right */}
      <svg
        width={960}
        height={960}
        viewBox="0 0 960 960"
        style={{
          position: "absolute",
          right: -220,
          top: -180,
          zIndex: 1,
          pointerEvents: "none",
        }}
      >
        {[180, 290, 400, 510].map((r) => (
          <circle
            key={r}
            cx="520"
            cy="440"
            r={r}
            fill="none"
            stroke="rgba(147, 197, 253, 0.11)"
            strokeWidth="2"
          />
        ))}
      </svg>

      {/* Editorial header + asymmetric 1 + 2 + 1 privacy bento */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          padding: "148px 88px 140px",
          boxSizing: "border-box",
          zIndex: 6,
          display: "flex",
          flexDirection: "column",
          fontFamily,
        }}
      >
        <EditorialCopy
          headlineLines={headlineLines}
          highlightLine={highlightLine}
          subheadLines={subheadLines}
          ink="#F4F8FF"
          subheadInk="#AFC4E3"
          highlightGradient="linear-gradient(96deg, #E0F2FE 0%, #60A5FA 52%, #818CF8 100%)"
          headlineSize={140}
          lineHeight={0.99}
          subheadSize={37}
          textShadow="0 14px 48px rgba(4, 10, 26, 0.58)"
        />

        {/* Bento grid (fills remaining space cleanly with zero empty voids) */}
        <div
          style={{
            marginTop: 84,
            flex: 1,
            display: "flex",
            flexDirection: "column",
            justifyContent: "space-between",
          }}
        >
          {/* Row 1: Full-width Apple Keychain card */}
          <div
            style={{
              height: 468,
              borderRadius: 42,
              padding: "52px 52px",
              boxSizing: "border-box",
              background:
                "linear-gradient(148deg, rgba(22, 39, 74, 0.90) 0%, rgba(11, 21, 43, 0.95) 100%)",
              border: "1.5px solid rgba(96, 165, 250, 0.30)",
              boxShadow:
                "0 26px 56px rgba(2, 6, 18, 0.50), inset 0 1px 0 rgba(255, 255, 255, 0.16)",
              display: "flex",
              alignItems: "center",
              gap: 40,
            }}
          >
            <div
              style={{
                width: 118,
                height: 118,
                borderRadius: 32,
                background: "rgba(96, 165, 250, 0.18)",
                border: "1.5px solid rgba(96, 165, 250, 0.48)",
                boxShadow: "0 0 38px rgba(96, 165, 250, 0.24)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                flexShrink: 0,
              }}
            >
              <LockIcon />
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
                  color: "#60A5FA",
                  textTransform: "uppercase",
                }}
              >
                <span>01</span>
                <span style={{ opacity: 0.45 }}>·</span>
                <span>KEYCHAIN STORAGE</span>
              </div>
              <div
                style={{
                  marginTop: 14,
                  fontSize: 52,
                  fontWeight: 800,
                  letterSpacing: -1.4,
                  color: "#F6FAFF",
                  lineHeight: 1.08,
                }}
              >
                Apple Keychain
              </div>
              <div
                style={{
                  marginTop: 16,
                  fontSize: 32,
                  fontWeight: 500,
                  color: "#B4C7E3",
                  lineHeight: 1.42,
                }}
              >
                API keys stay encrypted inside Apple Keychain on your device and
                are never uploaded anywhere.
              </div>
            </div>
          </div>

          {/* Row 2: 2-up Asymmetric Pair (Direct to Provider + Local-First History) */}
          <div style={{ display: "flex", gap: 32, height: 696 }}>
            <div
              style={{
                flex: 1,
                borderRadius: 42,
                padding: "46px 44px",
                boxSizing: "border-box",
                background:
                  "linear-gradient(155deg, rgba(19, 39, 72, 0.90) 0%, rgba(10, 21, 42, 0.95) 100%)",
                border: "1.5px solid rgba(56, 189, 248, 0.30)",
                boxShadow:
                  "0 26px 56px rgba(2, 6, 18, 0.48), inset 0 1px 0 rgba(255, 255, 255, 0.15)",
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
                    width: 106,
                    height: 106,
                    borderRadius: 30,
                    background: "rgba(56, 189, 248, 0.16)",
                    border: "1.5px solid rgba(56, 189, 248, 0.46)",
                    boxShadow: "0 0 32px rgba(56, 189, 248, 0.22)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <DirectIcon />
                </div>
                <span
                  style={{
                    fontFamily: monoFamily,
                    fontSize: 22,
                    fontWeight: 700,
                    letterSpacing: 1.6,
                    color: "#38BDF8",
                  }}
                >
                  02
                </span>
              </div>

              <div>
                <div
                  style={{
                    fontFamily: monoFamily,
                    fontSize: 20,
                    fontWeight: 700,
                    letterSpacing: 1.7,
                    color: "#38BDF8",
                    textTransform: "uppercase",
                  }}
                >
                  ZERO MIDDLEMAN
                </div>
                <div
                  style={{
                    marginTop: 12,
                    fontSize: 46,
                    fontWeight: 800,
                    letterSpacing: -1.3,
                    color: "#F6FAFF",
                    lineHeight: 1.1,
                  }}
                >
                  Direct to Provider
                </div>
                <div
                  style={{
                    marginTop: 16,
                    fontSize: 30,
                    fontWeight: 500,
                    color: "#B4C7E3",
                    lineHeight: 1.44,
                  }}
                >
                  Requests travel straight from your iPhone to your AI provider
                  or local host — no proxy, no markup.
                </div>
              </div>
            </div>

            <div
              style={{
                flex: 1,
                borderRadius: 42,
                padding: "46px 44px",
                boxSizing: "border-box",
                background:
                  "linear-gradient(155deg, rgba(28, 34, 72, 0.90) 0%, rgba(13, 18, 40, 0.95) 100%)",
                border: "1.5px solid rgba(167, 139, 250, 0.30)",
                boxShadow:
                  "0 26px 56px rgba(2, 6, 18, 0.48), inset 0 1px 0 rgba(255, 255, 255, 0.15)",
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
                    width: 106,
                    height: 106,
                    borderRadius: 30,
                    background: "rgba(167, 139, 250, 0.16)",
                    border: "1.5px solid rgba(167, 139, 250, 0.46)",
                    boxShadow: "0 0 32px rgba(167, 139, 250, 0.22)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <ShieldIcon />
                </div>
                <span
                  style={{
                    fontFamily: monoFamily,
                    fontSize: 22,
                    fontWeight: 700,
                    letterSpacing: 1.6,
                    color: "#A78BFA",
                  }}
                >
                  03
                </span>
              </div>

              <div>
                <div
                  style={{
                    fontFamily: monoFamily,
                    fontSize: 20,
                    fontWeight: 700,
                    letterSpacing: 1.7,
                    color: "#A78BFA",
                    textTransform: "uppercase",
                  }}
                >
                  ON-DEVICE FIRST
                </div>
                <div
                  style={{
                    marginTop: 12,
                    fontSize: 46,
                    fontWeight: 800,
                    letterSpacing: -1.3,
                    color: "#F6FAFF",
                    lineHeight: 1.1,
                  }}
                >
                  Local-First History
                </div>
                <div
                  style={{
                    marginTop: 16,
                    fontSize: 30,
                    fontWeight: 500,
                    color: "#B4C7E3",
                    lineHeight: 1.44,
                  }}
                >
                  Chats, projects, files, and usage stats stay locally on your
                  iPhone with full backup export.
                </div>
              </div>
            </div>
          </div>

          {/* Row 3: Full-width No Telemetry spotlight card */}
          <div
            style={{
              height: 540,
              borderRadius: 42,
              padding: "52px 52px",
              boxSizing: "border-box",
              background:
                "linear-gradient(148deg, rgba(16, 56, 58, 0.88) 0%, rgba(9, 28, 38, 0.96) 100%)",
              border: "1.5px solid rgba(52, 211, 153, 0.44)",
              boxShadow:
                "0 28px 60px rgba(2, 10, 18, 0.52), 0 0 56px rgba(16, 185, 129, 0.14), inset 0 1px 0 rgba(209, 250, 229, 0.22)",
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
                  display: "flex",
                  alignItems: "center",
                  gap: 24,
                }}
              >
                <div
                  style={{
                    width: 110,
                    height: 110,
                    borderRadius: 30,
                    background: "rgba(52, 211, 153, 0.18)",
                    border: "1.5px solid rgba(52, 211, 153, 0.52)",
                    boxShadow: "0 0 38px rgba(52, 211, 153, 0.26)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <EyeOffIcon />
                </div>
                <div>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 14,
                      fontFamily: monoFamily,
                      fontSize: 22,
                      fontWeight: 700,
                      letterSpacing: 1.8,
                      color: "#34D399",
                      textTransform: "uppercase",
                    }}
                  >
                    <span>04</span>
                    <span style={{ opacity: 0.45 }}>·</span>
                    <span>ZERO DATA COLLECTION</span>
                  </div>
                  <div
                    style={{
                      marginTop: 10,
                      fontSize: 56,
                      fontWeight: 800,
                      letterSpacing: -1.6,
                      color: "#ECFDF5",
                      lineHeight: 1.06,
                    }}
                  >
                    No Telemetry
                  </div>
                </div>
              </div>

              <div
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 12,
                  padding: "13px 24px",
                  borderRadius: 999,
                  background: "rgba(52, 211, 153, 0.16)",
                  border: "1.5px solid rgba(110, 231, 183, 0.42)",
                  fontFamily: monoFamily,
                  fontSize: 20,
                  fontWeight: 700,
                  letterSpacing: 1.4,
                  color: "#A7F3D0",
                  textTransform: "uppercase",
                }}
              >
                <span
                  style={{
                    width: 11,
                    height: 11,
                    borderRadius: 999,
                    background: "#34D399",
                    boxShadow: "0 0 12px rgba(52, 211, 153, 0.9)",
                    display: "inline-block",
                  }}
                />
                <span>0 DATA COLLECTED</span>
              </div>
            </div>

            <div
              style={{
                fontSize: 34,
                fontWeight: 500,
                color: "#CBECE0",
                lineHeight: 1.42,
              }}
            >
              This app does not collect any data. No tracking, no third-party
              analytics, and no telemetry — ever.
            </div>
          </div>

          {/* Row 4: Bottom direct-flow trust strip */}
          <div
            style={{
              height: 244,
              borderRadius: 38,
              padding: "38px 46px",
              boxSizing: "border-box",
              background: "rgba(59, 130, 246, 0.11)",
              border: "1.5px solid rgba(147, 197, 253, 0.30)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              gap: 24,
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
                  padding: "16px 28px",
                  borderRadius: 20,
                  background: "rgba(255, 255, 255, 0.09)",
                  border: "1px solid rgba(255, 255, 255, 0.18)",
                  fontSize: 27,
                  fontWeight: 700,
                  color: "#F4F8FF",
                }}
              >
                Your iPhone
              </div>

              <div
                style={{
                  flex: 1,
                  margin: "0 26px",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 10,
                }}
              >
                <div
                  style={{
                    fontFamily: monoFamily,
                    fontSize: 20,
                    fontWeight: 700,
                    letterSpacing: 1.8,
                    color: "#93C5FD",
                    textTransform: "uppercase",
                  }}
                >
                  DIRECT HTTPS · YOUR KEY
                </div>
                <div
                  style={{
                    width: "100%",
                    height: 3,
                    background:
                      "linear-gradient(90deg, rgba(96, 165, 250, 0.25) 0%, #60A5FA 50%, #34D399 100%)",
                    borderRadius: 999,
                  }}
                />
              </div>

              <div
                style={{
                  padding: "16px 28px",
                  borderRadius: 20,
                  background: "rgba(147, 197, 253, 0.18)",
                  border: "1px solid rgba(147, 197, 253, 0.44)",
                  fontSize: 27,
                  fontWeight: 700,
                  color: "#E0F2FE",
                }}
              >
                AI Provider
              </div>
            </div>

            <div
              style={{
                textAlign: "center",
                fontFamily: monoFamily,
                fontSize: 20,
                fontWeight: 600,
                letterSpacing: 1.4,
                color: "#9FB8DC",
                textTransform: "uppercase",
              }}
            >
              No proxy servers · No tracking · Full backup export &amp; import
            </div>
          </div>
        </div>
      </div>

      <GrainOverlay dark />
    </ThumbnailBackground>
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
