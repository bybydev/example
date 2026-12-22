import React from "react";
import { AbsoluteFill, Img, staticFile } from "remotion";
import { ThumbnailBackground, useAppFonts } from "@promo-kit/core";
import { BYOKCHAT_FONTS } from "../theme";
import { FramedPhone } from "../videos/ios18/components";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../videos/ios18/theme";

const AUBERGINE_STILL_BASE =
  "linear-gradient(150deg, #2E223D 0%, #1D1528 50%, #110C19 100%)";

const HERO_PROVIDERS = [
  { icon: "shared/icons/provider-anthropic.svg", bg: "#D97757" },
  { icon: "shared/icons/provider-openai.svg", bg: "#10A37F" },
  { icon: "shared/icons/provider-gemini.svg", bg: "#3B82F6" },
  { icon: "shared/icons/provider-deepseek.svg", bg: "#4D6BFE" },
  { icon: "shared/icons/provider-vercel-ai.svg", bg: "#18181B" },
  { icon: "shared/icons/provider-ollama.svg", bg: "#7C3AED" },
] as const;

const ProviderStrip: React.FC<{ size?: number; extraLabel?: string }> = ({
  size = 44,
  extraLabel = "+12",
}) => (
  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
    {HERO_PROVIDERS.map((p, i) => (
      <div
        key={i}
        style={{
          width: size,
          height: size,
          borderRadius: Math.round(size * 0.28),
          background: p.bg,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          boxShadow: `0 8px 18px ${p.bg}55`,
          border: "1px solid rgba(255,255,255,0.16)",
        }}
      >
        <Img
          src={staticFile(p.icon)}
          style={{
            width: Math.round(size * 0.54),
            height: Math.round(size * 0.54),
            filter: "brightness(0) invert(1)",
            display: "block",
          }}
        />
      </div>
    ))}
    <div
      style={{
        height: size,
        padding: "0 14px",
        borderRadius: Math.round(size * 0.28),
        background: "rgba(255,255,255,0.08)",
        border: "1px solid rgba(255,255,255,0.16)",
        display: "flex",
        alignItems: "center",
        fontFamily: IOS18_MONO,
        fontSize: Math.round(size * 0.36),
        fontWeight: 800,
        color: "#EAD8FF",
      }}
    >
      {extraLabel}
    </div>
  </div>
);

/**
 * social-wide (1600x900) — X / Reddit / Product Hunt hero
 * Mac app window + real Burgundy iPhone 18 Pro overlapping cleanly on Aubergine canvas.
 */
export const ByokSocialWideStill: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <ThumbnailBackground
      base={AUBERGINE_STILL_BASE}
      glowA="#B783F2"
      glowAOpacity={0.34}
      glowB="#6E8BFF"
      glowBOpacity={0.26}
      grid
      gridColor="255,255,255"
      gridOpacity={0.032}
      gridDivisions={20}
      style={{ fontFamily: IOS18_FONT, color: AUBERGINE.ink }}
    >
      {/* Left Editorial Column */}
      <div
        style={{
          position: "absolute",
          left: 76,
          top: 86,
          bottom: 74,
          width: 560,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          zIndex: 5,
        }}
      >
        <div>
          <div style={{ display: "flex", alignItems: "center", gap: 16, marginBottom: 34 }}>
            <Img
              src={staticFile("shared/icon.png")}
              style={{
                width: 68,
                height: 68,
                borderRadius: 17,
                display: "block",
                boxShadow: "0 14px 36px rgba(0,0,0,0.5)",
              }}
            />
            <div>
              <div style={{ fontSize: 34, fontWeight: 800, letterSpacing: -1 }}>
                BYOK Chat
              </div>
              <div
                style={{
                  marginTop: 4,
                  fontFamily: IOS18_MONO,
                  fontSize: 14,
                  fontWeight: 700,
                  letterSpacing: 1.8,
                  textTransform: "uppercase",
                  color: "#D8B4FE",
                }}
              >
                iPhone &amp; Mac
              </div>
            </div>
          </div>

          <h1
            style={{
              margin: 0,
              fontSize: 78,
              lineHeight: 1.0,
              fontWeight: 900,
              letterSpacing: -3.2,
              color: AUBERGINE.ink,
            }}
          >
            <span style={{ display: "block" }}>Your AI.</span>
            <span
              style={{
                display: "block",
                paddingBottom: "0.06em",
                marginBottom: "-0.06em",
                backgroundImage:
                  "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 40%, #B783F2 72%, #6E8BFF 100%)",
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                WebkitTextFillColor: "transparent",
                color: "transparent",
              }}
            >
              Your Keys.
            </span>
          </h1>

          <p
            style={{
              margin: "22px 0 0 0",
              fontSize: 24,
              lineHeight: 1.42,
              fontWeight: 500,
              color: AUBERGINE.sub,
              maxWidth: 520,
            }}
          >
            Native Apple workspace for 18+ cloud providers, local Ollama &amp; Remote MCP — keys stored in Apple Keychain.
          </p>
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          <ProviderStrip size={46} extraLabel="+12" />
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 14,
              fontFamily: IOS18_MONO,
              fontSize: 18,
              fontWeight: 700,
              color: "#D8B4FE",
              letterSpacing: 0.8,
            }}
          >
            <span>byok.pro</span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span style={{ color: AUBERGINE.sub, fontWeight: 600 }}>Free to start</span>
          </div>
        </div>
      </div>

      {/* Right Multi-Device Composition: Mac Window + Burgundy iPhone 18 Pro */}
      <div
        style={{
          position: "absolute",
          left: 668,
          top: 94,
          width: 812,
          borderRadius: 20,
          overflow: "hidden",
          border: "1.5px solid rgba(255,255,255,0.22)",
          boxShadow:
            "0 44px 110px rgba(0,0,0,0.68), 0 0 60px rgba(183,131,242,0.18)",
          background: "#16111F",
          zIndex: 2,
        }}
      >
        <Img
          src={staticFile("macOS/1.0/01-chat-main.png")}
          style={{ width: "100%", height: "auto", display: "block" }}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 54,
          bottom: 48,
          zIndex: 4,
        }}
      >
        <FramedPhone
          image="iOS/1.8/01-chat-hero.png"
          width={318}
          finish="burgundy"
          rotate={0}
          glowColor="rgba(183, 131, 242, 0.45)"
        />
      </div>
    </ThumbnailBackground>
  );
};

/**
 * social-square (1080x1080) — X / Instagram / LinkedIn feed
 * iOS 1.8 spotlight with Burgundy iPhone 18 Pro + 4 crisp capability cards.
 */
export const ByokSocialSquareStill: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  const pillars = [
    {
      title: "Apple Keychain",
      desc: "Keys on-device · Direct TLS",
      color: "#34D399",
    },
    {
      title: "Local Web Fetch",
      desc: "Read pages · No search fee",
      color: "#38BDF8",
    },
    {
      title: "Remote MCP Tools",
      desc: "Per-tool Always / Ask / Off",
      color: "#B783F2",
    },
    {
      title: "Ollama & LM Studio",
      desc: "Local models over Wi-Fi",
      color: "#6E8BFF",
    },
  ] as const;

  return (
    <ThumbnailBackground
      base={AUBERGINE_STILL_BASE}
      glowA="#B783F2"
      glowAOpacity={0.34}
      glowB="#6E8BFF"
      glowBOpacity={0.26}
      grid
      gridColor="255,255,255"
      gridOpacity={0.032}
      gridDivisions={16}
      style={{ fontFamily: IOS18_FONT, color: AUBERGINE.ink }}
    >
      {/* Top Lockup & Headline */}
      <div
        style={{
          position: "absolute",
          left: 60,
          right: 60,
          top: 54,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
          zIndex: 5,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 18 }}>
          <Img
            src={staticFile("shared/icon.png")}
            style={{ width: 50, height: 50, borderRadius: 13, display: "block" }}
          />
          <span style={{ fontSize: 28, fontWeight: 800, letterSpacing: -0.8 }}>
            BYOK Chat
          </span>
          <span
            style={{
              padding: "4px 12px",
              borderRadius: 999,
              background: "rgba(183,131,242,0.22)",
              border: "1px solid rgba(216,180,254,0.4)",
              fontFamily: IOS18_MONO,
              fontSize: 13,
              fontWeight: 800,
              color: "#EAD8FF",
            }}
          >
            iOS 1.8
          </span>
        </div>

        <h1
          style={{
            margin: 0,
            fontSize: 60,
            lineHeight: 1.04,
            fontWeight: 900,
            letterSpacing: -2.4,
            whiteSpace: "nowrap",
          }}
        >
          <span>One app. </span>
          <span
            style={{
              backgroundImage:
                "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 42%, #B783F2 72%, #6E8BFF 100%)",
              WebkitBackgroundClip: "text",
              backgroundClip: "text",
              WebkitTextFillColor: "transparent",
              color: "transparent",
            }}
          >
            18+ AI providers.
          </span>
        </h1>
      </div>

      {/* Left Burgundy iPhone 18 Pro */}
      <div
        style={{
          position: "absolute",
          left: 68,
          top: 256,
          zIndex: 3,
        }}
      >
        <FramedPhone
          image="iOS/1.8/01-chat-hero.png"
          width={392}
          finish="burgundy"
          rotate={0}
          glowColor="rgba(183, 131, 242, 0.44)"
        />
      </div>

      {/* Right Feature Stack + Provider Strip */}
      <div
        style={{
          position: "absolute",
          left: 498,
          right: 60,
          top: 282,
          bottom: 54,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          zIndex: 5,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
          {pillars.map((item) => (
            <div
              key={item.title}
              style={{
                padding: "20px 22px",
                borderRadius: 22,
                background: "rgba(33, 25, 44, 0.92)",
                border: `1.5px solid ${AUBERGINE.border}`,
                boxShadow: "0 18px 42px rgba(0,0,0,0.48)",
                display: "flex",
                alignItems: "center",
                gap: 16,
              }}
            >
              <span
                style={{
                  width: 12,
                  height: 12,
                  borderRadius: 999,
                  background: item.color,
                  boxShadow: `0 0 14px ${item.color}`,
                  flexShrink: 0,
                }}
              />
              <div>
                <div style={{ fontSize: 22, fontWeight: 800, color: AUBERGINE.ink }}>
                  {item.title}
                </div>
                <div style={{ fontSize: 16, color: AUBERGINE.sub, marginTop: 3 }}>
                  {item.desc}
                </div>
              </div>
            </div>
          ))}
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
          <ProviderStrip size={42} extraLabel="+12" />
          <div
            style={{
              fontFamily: IOS18_MONO,
              fontSize: 17,
              fontWeight: 700,
              color: "#D8B4FE",
            }}
          >
            byok.pro · iPhone &amp; Mac
          </div>
        </div>
      </div>
    </ThumbnailBackground>
  );
};

/**
 * social-portrait (1080x1350) — Instagram / X vertical / Threads
 * Focused on-device spend & token analytics highlight ("Pay for tokens. Not subscriptions.").
 */
export const ByokSocialPortraitStill: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <ThumbnailBackground
      base={AUBERGINE_STILL_BASE}
      glowA="#34D399"
      glowAOpacity={0.26}
      glowB="#B783F2"
      glowBOpacity={0.32}
      grid
      gridColor="255,255,255"
      gridOpacity={0.03}
      gridDivisions={16}
      style={{ fontFamily: IOS18_FONT, color: AUBERGINE.ink }}
    >
      {/* Top Copy */}
      <div
        style={{
          position: "absolute",
          left: 60,
          right: 60,
          top: 58,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
          zIndex: 5,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 20 }}>
          <Img
            src={staticFile("shared/icon.png")}
            style={{ width: 48, height: 48, borderRadius: 12, display: "block" }}
          />
          <span style={{ fontSize: 26, fontWeight: 800 }}>BYOK Chat</span>
          <span
            style={{
              fontFamily: IOS18_MONO,
              fontSize: 14,
              fontWeight: 700,
              letterSpacing: 1.6,
              color: "#6EE7B7",
              textTransform: "uppercase",
            }}
          >
            · On-Device Analytics
          </span>
        </div>

        <h1
          style={{
            margin: 0,
            fontSize: 74,
            lineHeight: 1.02,
            fontWeight: 900,
            letterSpacing: -3.0,
          }}
        >
          <span style={{ display: "block" }}>Pay for tokens.</span>
          <span
            style={{
              display: "block",
              paddingBottom: "0.06em",
              marginBottom: "-0.06em",
              backgroundImage:
                "linear-gradient(96deg, #FFFFFF 0%, #6EE7B7 44%, #34D399 72%, #B783F2 100%)",
              WebkitBackgroundClip: "text",
              backgroundClip: "text",
              WebkitTextFillColor: "transparent",
              color: "transparent",
            }}
          >
            Not subscriptions.
          </span>
        </h1>

        <p
          style={{
            margin: "16px 0 0 0",
            fontSize: 24,
            color: AUBERGINE.sub,
            fontWeight: 500,
          }}
        >
          Track spend, tokens, TTFT &amp; prompt cache hits locally.
        </p>
      </div>

      {/* Centered Burgundy iPhone 18 Pro showing 09-analytics.png */}
      <div
        style={{
          position: "absolute",
          left: 298,
          top: 364,
          zIndex: 2,
        }}
      >
        <FramedPhone
          image="iOS/1.8/09-analytics.png"
          width={484}
          finish="burgundy"
          rotate={0}
          glowColor="rgba(52, 211, 153, 0.36)"
        />
      </div>

      {/* Elevated Bottom Telemetry Summary Bar */}
      <div
        style={{
          position: "absolute",
          left: 52,
          right: 52,
          bottom: 50,
          zIndex: 6,
          padding: "26px 32px",
          borderRadius: 30,
          background: "rgba(23, 17, 32, 0.94)",
          border: `1.5px solid ${AUBERGINE.border}`,
          boxShadow: "0 -14px 48px rgba(0,0,0,0.65), 0 24px 64px rgba(0,0,0,0.6)",
          display: "flex",
          flexDirection: "column",
          gap: 18,
        }}
      >
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr 1fr",
            gap: 16,
            textAlign: "center",
          }}
        >
          {[
            { label: "30-DAY SPEND", val: "$16.56", color: "#B783F2" },
            { label: "TOKENS", val: "1.22M", color: "#6E8BFF" },
            { label: "MEDIAN TTFT", val: "760 ms", color: "#34D399" },
          ].map((m) => (
            <div
              key={m.label}
              style={{
                padding: "14px 12px",
                borderRadius: 20,
                background: "rgba(46, 36, 56, 0.72)",
                border: `1px solid ${AUBERGINE.border}`,
              }}
            >
              <div
                style={{
                  fontFamily: IOS18_MONO,
                  fontSize: 13,
                  fontWeight: 800,
                  letterSpacing: 1,
                  color: m.color,
                }}
              >
                {m.label}
              </div>
              <div
                style={{
                  marginTop: 4,
                  fontSize: 38,
                  fontWeight: 900,
                  letterSpacing: -1.4,
                  color: AUBERGINE.ink,
                }}
              >
                {m.val}
              </div>
            </div>
          ))}
        </div>

        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            fontFamily: IOS18_MONO,
            fontSize: 15,
            color: AUBERGINE.sub,
          }}
        >
          <span style={{ color: "#6EE7B7", fontWeight: 700 }}>
            ● Prompt Cache Active · Direct API Rates
          </span>
          <span style={{ color: "#D8B4FE", fontWeight: 800 }}>byok.pro</span>
        </div>
      </div>
    </ThumbnailBackground>
  );
};

/**
 * og-image (1200x630) — Open Graph / link preview for byok.pro, X, HN, Discord
 * Clean, legible icon + BYOK Chat + iPhone & Mac + crisp Mac/iPhone preview.
 */
export const ByokOgImageStill: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <ThumbnailBackground
      base={AUBERGINE_STILL_BASE}
      glowA="#B783F2"
      glowAOpacity={0.34}
      glowB="#6E8BFF"
      glowBOpacity={0.26}
      grid
      gridColor="255,255,255"
      gridOpacity={0.03}
      gridDivisions={18}
      style={{ fontFamily: IOS18_FONT, color: AUBERGINE.ink }}
    >
      {/* Left Identity & Hook */}
      <div
        style={{
          position: "absolute",
          left: 58,
          top: 58,
          bottom: 52,
          width: 560,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          zIndex: 5,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
          <Img
            src={staticFile("shared/icon.png")}
            style={{
              width: 78,
              height: 78,
              borderRadius: 19,
              display: "block",
              boxShadow: "0 14px 36px rgba(0,0,0,0.48)",
            }}
          />
          <div>
            <div style={{ fontSize: 40, fontWeight: 900, letterSpacing: -1.4 }}>
              BYOK Chat
            </div>
            <div
              style={{
                marginTop: 6,
                display: "inline-block",
                padding: "4px 14px",
                borderRadius: 999,
                background: "rgba(183,131,242,0.22)",
                border: "1px solid rgba(216,180,254,0.44)",
                fontFamily: IOS18_MONO,
                fontSize: 14,
                fontWeight: 800,
                letterSpacing: 1.4,
                textTransform: "uppercase",
                color: "#EAD8FF",
              }}
            >
              iPhone &amp; Mac
            </div>
          </div>
        </div>

        <div>
          <h1
            style={{
              margin: 0,
              fontSize: 60,
              lineHeight: 1.03,
              fontWeight: 900,
              letterSpacing: -2.6,
            }}
          >
            <span style={{ display: "block" }}>Your AI.</span>
            <span
              style={{
                display: "block",
                paddingBottom: "0.06em",
                marginBottom: "-0.06em",
                backgroundImage:
                  "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 42%, #B783F2 72%, #6E8BFF 100%)",
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                WebkitTextFillColor: "transparent",
                color: "transparent",
              }}
            >
              Your Keys.
            </span>
          </h1>
          <p
            style={{
              margin: "16px 0 0 0",
              fontSize: 22,
              lineHeight: 1.4,
              color: AUBERGINE.sub,
              maxWidth: 520,
            }}
          >
            18+ AI providers, local Ollama &amp; Remote MCP. Direct API keys in Apple Keychain.
          </p>
        </div>

        <div
          style={{
            display: "flex",
            alignItems: "center",
            gap: 14,
            fontFamily: IOS18_MONO,
            fontSize: 17,
            fontWeight: 700,
            color: "#D8B4FE",
          }}
        >
          <span>byok.pro</span>
          <span style={{ opacity: 0.4 }}>·</span>
          <span style={{ color: AUBERGINE.sub, fontWeight: 600 }}>Free to start</span>
        </div>
      </div>

      {/* Right Mac + iPhone Duo */}
      <div
        style={{
          position: "absolute",
          left: 636,
          top: 90,
          width: 486,
          borderRadius: 16,
          overflow: "hidden",
          border: "1.5px solid rgba(255,255,255,0.22)",
          boxShadow: "0 32px 84px rgba(0,0,0,0.64)",
          background: "#16111F",
          zIndex: 2,
        }}
      >
        <Img
          src={staticFile("macOS/1.0/01-chat-main.png")}
          style={{ width: "100%", height: "auto", display: "block" }}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 38,
          bottom: 34,
          zIndex: 4,
        }}
      >
        <FramedPhone
          image="iOS/1.8/01-chat-hero.png"
          width={216}
          finish="burgundy"
          rotate={0}
          glowColor="rgba(183, 131, 242, 0.44)"
        />
      </div>
    </ThumbnailBackground>
  );
};

/**
 * yt-thumbnail (1280x720) — High-contrast clickable YouTube cover (< 2 MB PNG)
 * Smooth gradient (no noisy grid) so PNG stays compact well under 2 MB in CI.
 */
export const ByokYtThumbnailStill: React.FC = () => {
  useAppFonts(BYOKCHAT_FONTS);

  return (
    <AbsoluteFill
      style={{
        background:
          "radial-gradient(circle at 76% 48%, rgba(183,131,242,0.42) 0%, rgba(110,139,255,0.18) 38%, transparent 66%), linear-gradient(145deg, #2D1F3E 0%, #191124 54%, #0E0916 100%)",
        fontFamily: IOS18_FONT,
        color: "#FFFFFF",
        overflow: "hidden",
      }}
    >
      {/* Left High-Contrast Typography & Provider Strip */}
      <div
        style={{
          position: "absolute",
          left: 64,
          top: 64,
          bottom: 64,
          width: 720,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          zIndex: 5,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
          <Img
            src={staticFile("shared/icon.png")}
            style={{
              width: 72,
              height: 72,
              borderRadius: 18,
              display: "block",
              boxShadow: "0 14px 36px rgba(0,0,0,0.5)",
            }}
          />
          <span style={{ fontSize: 38, fontWeight: 900, letterSpacing: -1.2 }}>
            BYOK Chat
          </span>
          <span
            style={{
              padding: "8px 18px",
              borderRadius: 999,
              background: "linear-gradient(135deg, #D8B4FE, #B783F2)",
              color: "#130E1B",
              fontFamily: IOS18_MONO,
              fontSize: 20,
              fontWeight: 900,
              letterSpacing: 1.0,
            }}
          >
            iOS 1.8
          </span>
        </div>

        <h1
          style={{
            margin: 0,
            fontSize: 102,
            lineHeight: 0.98,
            fontWeight: 900,
            letterSpacing: -4.0,
            textShadow: "0 12px 34px rgba(0,0,0,0.5)",
          }}
        >
          <span style={{ display: "block", color: "#FFFFFF" }}>ONE AI APP.</span>
          <span
            style={{
              display: "block",
              paddingBottom: "0.06em",
              marginBottom: "-0.06em",
              backgroundImage:
                "linear-gradient(94deg, #FFFFFF 0%, #D9BBFF 36%, #B783F2 68%, #6E8BFF 100%)",
              WebkitBackgroundClip: "text",
              backgroundClip: "text",
              WebkitTextFillColor: "transparent",
              color: "transparent",
            }}
          >
            YOUR KEYS.
          </span>
        </h1>

        <ProviderStrip size={54} extraLabel="+12" />
      </div>

      {/* Right Angled Hero Burgundy iPhone 18 Pro */}
      <div
        style={{
          position: "absolute",
          right: 52,
          top: 38,
          zIndex: 4,
        }}
      >
        <FramedPhone
          image="iOS/1.8/01-chat-hero.png"
          width={388}
          finish="burgundy"
          rotate={0}
          glowColor="rgba(183, 131, 242, 0.56)"
        />
      </div>
    </AbsoluteFill>
  );
};
