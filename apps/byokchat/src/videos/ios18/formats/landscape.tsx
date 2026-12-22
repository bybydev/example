import React from "react";
import {
  AbsoluteFill,
  Img,
  Sequence,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp, easeOut } from "@promo-kit/core";
import {
  AnalyticsHeroDeck,
  BeatTransition,
  BuiltInToolsSheet,
  ExtraProvidersBar,
  FilmTitle,
  FramedPhone,
  LiveChatCard,
  LockGlyph,
  McpApprovalRow,
  PrivacyPillarList,
  RawCropCard,
  SfxCue,
  SparkGlyph,
  SpotlightProviderBadge,
  ThemeSwatchPills,
  VaultCore,
} from "../components";
import {
  HOOK_FLASH_SCREENS,
  HOOK_TENSION_LINES,
  MCP_SERVERS,
  MONTAGE_BEATS,
  PROVIDER_RHYTHM_LINES,
  SPOTLIGHT_PROVIDERS,
  WORKSPACE_SLIDES,
} from "../data";
import {
  AUBERGINE,
  IOS18_FONT,
  IOS18_MONO,
  SCENE_TIMING,
  morphThemeAt,
} from "../theme";

/* -------------------------------------------------------------------------- */
/*  01. Hook — Pure Kinetic Tension -> Single Luminous Hero Phone (1920x1080) */
/* -------------------------------------------------------------------------- */
const LandscapeHook: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const introFadeOut = interpolate(frame, [60, 69], [1, 0], clamp);
  const inFlash = frame >= 68 && frame < 96;
  const flashIdx = Math.min(
    HOOK_FLASH_SCREENS.length - 1,
    Math.max(0, Math.floor((frame - 68) / 7))
  );
  const flashLocal = (frame - 68) % 7;
  const flashScale = interpolate(flashLocal, [0, 6], [1.08, 1.0], clamp);

  const heroP = spring({
    frame: frame - 96,
    fps,
    config: { damping: 14, stiffness: 150, mass: 0.85 },
  });
  const heroFloat = Math.sin(((frame - 96) / 30) * 1.8) * 8;
  const heroOpacity = interpolate(frame, [94, 100], [0, 1], clamp);

  return (
    <BeatTransition duration={180} enter="none" exit="whip-left">
      <SfxCue name="bass-drop" at={4} volume={0.34} />
      <SfxCue name="pop-in" at={20} volume={0.28} />
      <SfxCue name="chime-positive" at={34} volume={0.32} />
      <SfxCue name="camera-shutter" at={68} volume={0.26} />
      <SfxCue name="tick-digital" at={75} volume={0.24} />
      <SfxCue name="tick-digital" at={82} volume={0.24} />
      <SfxCue name="tick-digital" at={89} volume={0.24} />
      <SfxCue name="whoosh-fast" at={94} volume={0.38} />
      <SfxCue name="magnetic-snap" at={100} volume={0.32} />

      {/* Phase 1: Pure Typographic Tension — zero clutter */}
      {frame < 72 ? (
        <AbsoluteFill
          style={{
            alignItems: "center",
            justifyContent: "center",
            opacity: introFadeOut,
            transform: `scale(${0.94 + 0.06 * introFadeOut})`,
            fontFamily: IOS18_FONT,
          }}
        >
          <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 16 }}>
            {HOOK_TENSION_LINES.map((item) => {
              const p = spring({
                frame: frame - item.start,
                fps,
                config: { damping: 15, stiffness: 195, mass: 0.72 },
              });
              const op = interpolate(frame - item.start, [0, 6], [0, 1], clamp);
              return (
                <div
                  key={item.text}
                  style={{
                    fontSize: item.accent ? 104 : 112,
                    lineHeight: 1.02,
                    fontWeight: 800,
                    letterSpacing: -4.0,
                    opacity: op,
                    transform: `translateY(${(1 - p) * 38}px) scale(${0.9 + 0.1 * p})`,
                    ...(item.accent
                      ? {
                          marginTop: 12,
                          backgroundImage:
                            "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 36%, #B783F2 68%, #6E8BFF 100%)",
                          WebkitBackgroundClip: "text",
                          backgroundClip: "text",
                          WebkitTextFillColor: "transparent",
                          color: "transparent",
                        }
                      : { color: AUBERGINE.ink }),
                  }}
                >
                  {item.text}
                </div>
              );
            })}
          </div>
        </AbsoluteFill>
      ) : null}

      {/* Phase 2: 4-Beat Real Screen Strobe */}
      {inFlash ? (
        <AbsoluteFill style={{ alignItems: "center", justifyContent: "center" }}>
          <div
            style={{
              transform: `scale(${flashScale}) rotate(${flashIdx % 2 === 0 ? -2.2 : 2.2}deg)`,
            }}
          >
            <FramedPhone
              image={HOOK_FLASH_SCREENS[flashIdx]}
              width={444}
              finish={flashIdx % 2 === 0 ? "burgundy" : "black"}
            />
          </div>
          <AbsoluteFill
            style={{
              background: "#B783F2",
              opacity: interpolate(flashLocal, [0, 4], [0.22, 0], clamp),
              pointerEvents: "none",
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Phase 3: Clean Hero Reveal */}
      {frame >= 94 ? (
        <AbsoluteFill
          style={{
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "center",
            gap: 124,
            padding: "0 140px",
            boxSizing: "border-box",
            opacity: heroOpacity,
            fontFamily: IOS18_FONT,
          }}
        >
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "flex-start",
              maxWidth: 740,
              transform: `translateY(${(1 - heroP) * 40}px)`,
            }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: 18,
                marginBottom: 28,
              }}
            >
              <Img
                src={staticFile("shared/icon.png")}
                style={{
                  width: 64,
                  height: 64,
                  borderRadius: 16,
                  display: "block",
                  boxShadow: "0 14px 36px rgba(0,0,0,0.5)",
                }}
              />
              <span
                style={{
                  fontFamily: IOS18_MONO,
                  fontSize: 22,
                  fontWeight: 700,
                  letterSpacing: 2.2,
                  color: "#D8B4FE",
                  textTransform: "uppercase",
                }}
              >
                iOS 1.8
              </span>
            </div>

            <h1
              style={{
                margin: 0,
                fontSize: 102,
                lineHeight: 0.99,
                fontWeight: 800,
                letterSpacing: -4.0,
                color: AUBERGINE.ink,
              }}
            >
              <span style={{ display: "block" }}>Meet</span>
              <span
                style={{
                  display: "block",
                  backgroundImage:
                    "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 38%, #B783F2 70%, #6E8BFF 100%)",
                  WebkitBackgroundClip: "text",
                  backgroundClip: "text",
                  WebkitTextFillColor: "transparent",
                  color: "transparent",
                }}
              >
                BYOK Chat.
              </span>
            </h1>

            <p
              style={{
                margin: "24px 0 0 0",
                fontSize: 32,
                lineHeight: 1.35,
                fontWeight: 500,
                color: AUBERGINE.sub,
              }}
            >
              One native iPhone app. Your own API keys.
            </p>
          </div>

          <div
            style={{
              transform: `translateY(${(1 - heroP) * 90 + heroFloat}px) scale(${0.86 + 0.14 * heroP}) rotate(${interpolate(heroP, [0, 1], [6, -2.5], clamp)}deg)`,
            }}
          >
            <FramedPhone
              image="iOS/1.8/01-chat-hero.png"
              width={436}
              finish="burgundy"
              glowColor="rgba(183, 131, 242, 0.45)"
            />
          </div>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  02. Think Out Loud — Pure Live UI -> Real Screenshot + Raw Pixel Crops    */
/* -------------------------------------------------------------------------- */
const LandscapeLiveChat: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const swapP = interpolate(frame, [116, 130], [0, 1], { ...clamp, easing: easeOut });
  const phoneB = spring({ frame: frame - 124, fps, config: { damping: 15, stiffness: 150, mass: 0.8 } });
  const crop1 = spring({ frame: frame - 138, fps, config: { damping: 14, stiffness: 170, mass: 0.75 } });
  const crop2 = spring({ frame: frame - 154, fps, config: { damping: 14, stiffness: 170, mass: 0.75 } });
  const crop3 = spring({ frame: frame - 170, fps, config: { damping: 14, stiffness: 170, mass: 0.75 } });
  const floatY = Math.sin((frame / 30) * 2.1) * 6;

  return (
    <BeatTransition duration={225} enter="whip-left" exit="whip-left">
      <SfxCue name="whoosh-soft" at={2} volume={0.28} />
      <SfxCue name="click-subtle" at={34} volume={0.34} />
      <SfxCue name="pop-in" at={42} volume={0.28} />
      <SfxCue name="data-blip" at={50} volume={0.26} />
      <SfxCue name="whoosh-fast" at={116} volume={0.36} />
      <SfxCue name="pop-in" at={138} volume={0.28} />
      <SfxCue name="pop-in" at={154} volume={0.28} />
      <SfxCue name="chime-positive" at={170} volume={0.32} />

      {/* Part A: Quiet whisper left + Oversized Live Recreated Chat owning the frame */}
      {swapP < 0.98 ? (
        <AbsoluteFill
          style={{
            opacity: 1 - swapP,
            transform: `translateX(${-swapP * 110}px)`,
          }}
        >
          <FilmTitle
            align="left"
            size={84}
            lines={["Ask anything.", "Watch it think."]}
            subline="Reasoning, built-in tools, and code — streamed natively."
            subSize={26}
            style={{
              position: "absolute",
              left: 112,
              top: 340,
              width: 640,
            }}
          />

          <div
            style={{
              position: "absolute",
              right: 112,
              top: 86,
              width: 960,
              height: 908,
            }}
          >
            <LiveChatCard density="large" style={{ width: "100%", height: "100%" }} />
          </div>
        </AbsoluteFill>
      ) : null}

      {/* Part B: Real 03-chat-rich-render.png + 3 Raw Zoomed Crops */}
      {swapP > 0.02 ? (
        <AbsoluteFill
          style={{
            opacity: swapP,
            transform: `translateX(${(1 - swapP) * 90}px)`,
          }}
        >
          <FilmTitle
            align="left"
            size={78}
            lines={["Not just text.", "Diagrams, tables", "& LaTeX math."]}
            highlightLine={2}
            delay={116}
            style={{
              position: "absolute",
              left: 96,
              top: 350,
              width: 650,
            }}
          />

          <div
            style={{
              position: "absolute",
              left: 808,
              top: 102 + floatY,
              transform: `scale(${0.88 + 0.12 * phoneB}) rotate(-2deg)`,
            }}
          >
            <FramedPhone image="iOS/1.8/03-chat-rich-render.png" width={428} finish="burgundy" />
          </div>

          <div
            style={{
              position: "absolute",
              right: 76,
              top: 96 - floatY * 0.7,
              opacity: interpolate(crop1, [0, 0.5], [0, 1], clamp),
              transform: `translateX(${(1 - crop1) * 70}px) rotate(1.6deg)`,
              zIndex: 5,
            }}
          >
            <RawCropCard
              image="iOS/1.8/03-chat-rich-render.png"
              cropX={38}
              cropY={340}
              cropW={1130}
              cropH={540}
              displayWidth={540}
              label="Mermaid"
              accentColor="#B783F2"
            />
          </div>

          <div
            style={{
              position: "absolute",
              right: 64,
              top: 404 + floatY * 0.5,
              opacity: interpolate(crop2, [0, 0.5], [0, 1], clamp),
              transform: `translateX(${(1 - crop2) * 80}px) rotate(-1.2deg)`,
              zIndex: 6,
            }}
          >
            <RawCropCard
              image="iOS/1.8/03-chat-rich-render.png"
              cropX={38}
              cropY={1020}
              cropW={1130}
              cropH={760}
              displayWidth={552}
              label="Native Tables"
              accentColor="#6E8BFF"
            />
          </div>

          <div
            style={{
              position: "absolute",
              right: 90,
              bottom: 72 - floatY * 0.4,
              opacity: interpolate(crop3, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - crop3) * 44}px) rotate(1.2deg)`,
              zIndex: 7,
            }}
          >
            <RawCropCard
              image="iOS/1.8/03-chat-rich-render.png"
              cropX={38}
              cropY={1915}
              cropW={1130}
              cropH={265}
              displayWidth={518}
              label="LaTeX Math"
              accentColor="#34D399"
            />
          </div>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  03. Switch Minds — Real 04-providers + Kinetic Lines + 2 Spotlight Badges */
/* -------------------------------------------------------------------------- */
const LandscapeProviders: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const phoneP = spring({ frame: frame - 6, fps, config: { damping: 15, stiffness: 150, mass: 0.85 } });
  const floatY = Math.sin((frame / 30) * 1.9) * 7;

  return (
    <BeatTransition duration={210} enter="whip-left" exit="whip-up">
      <SfxCue name="whoosh-fast" at={2} volume={0.32} />
      <SfxCue name="pop-in" at={12} volume={0.24} />
      <SfxCue name="magnetic-snap" at={34} volume={0.26} />
      <SfxCue name="pop-in" at={42} volume={0.24} />
      <SfxCue name="magnetic-snap" at={64} volume={0.26} />
      <SfxCue name="chime-positive" at={92} volume={0.28} />

      {/* Left: Dynamic Kinetic Rotating Highlight Copy + 2 Spotlight Callouts */}
      <div
        style={{
          position: "absolute",
          left: 112,
          top: 148,
          width: 900,
          fontFamily: IOS18_FONT,
          display: "flex",
          flexDirection: "column",
          gap: 44,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
          {PROVIDER_RHYTHM_LINES.map((item, idx) => {
            const p = spring({
              frame: frame - item.start,
              fps,
              config: { damping: 15, stiffness: 185, mass: 0.72 },
            });
            const nextStart = PROVIDER_RHYTHM_LINES[idx + 1]?.start ?? 999;
            const isSpotlight = frame >= item.start && frame < nextStart + 10;
            return (
              <div
                key={item.text}
                style={{
                  fontSize: 82,
                  lineHeight: 1.06,
                  fontWeight: 800,
                  letterSpacing: -3.2,
                  opacity: interpolate(p, [0, 0.4], [0, 1], clamp),
                  transform: `translateY(${(1 - p) * 28}px)`,
                  color: isSpotlight ? item.color : AUBERGINE.ink,
                }}
              >
                {item.text}
              </div>
            );
          })}
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 18, maxWidth: 660 }}>
          {SPOTLIGHT_PROVIDERS.map((prov) => (
            <SpotlightProviderBadge key={prov.name} provider={prov} density="large" />
          ))}
          <ExtraProvidersBar label="18+ Providers · + Custom API" iconSize={42} />
        </div>
      </div>

      {/* Right: Single Clean Real Providers Phone — zero duplicate 6-row list */}
      <div
        style={{
          position: "absolute",
          right: 176,
          top: 96 + floatY,
          opacity: interpolate(phoneP, [0, 0.5], [0, 1], clamp),
          transform: `translateY(${(1 - phoneP) * 70}px) rotate(${interpolate(phoneP, [0, 1], [8, 2], clamp)}deg)`,
        }}
      >
        <FramedPhone
          image="iOS/1.8/04-providers.png"
          width={444}
          finish="black"
          glowColor="rgba(110, 139, 255, 0.44)"
        />
      </div>
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  04. Tools & MCP — Pure Oversized Toggles -> Real 07-chat-tools + Approvals*/
/* -------------------------------------------------------------------------- */
const LandscapeTools: React.FC = () => {
  const frame = useCurrentFrame();
  const swapP = interpolate(frame, [106, 120], [0, 1], { ...clamp, easing: easeOut });
  const floatY = Math.sin((frame / 30) * 2.0) * 6;

  return (
    <BeatTransition duration={225} enter="whip-up" exit="whip-left">
      <SfxCue name="swish" at={2} volume={0.3} />
      <SfxCue name="toggle-on" at={22} volume={0.3} />
      <SfxCue name="toggle-on" at={38} volume={0.3} />
      <SfxCue name="toggle-on" at={54} volume={0.3} />
      <SfxCue name="toggle-on" at={70} volume={0.32} />
      <SfxCue name="whoosh-fast" at={108} volume={0.34} />
      <SfxCue name="pop-in" at={138} volume={0.24} />
      <SfxCue name="pop-in" at={150} volume={0.24} />
      <SfxCue name="pop-in" at={162} volume={0.24} />
      <SfxCue name="pop-in" at={174} volume={0.24} />
      <SfxCue name="pop-in" at={186} volume={0.24} />
      <SfxCue name="chime-positive" at={194} volume={0.28} />

      {/* Part A: Pure Tactile v1.8 Toggles (No phone clutter) */}
      {swapP < 0.98 ? (
        <AbsoluteFill
          style={{
            opacity: 1 - swapP,
            transform: `scale(${1 - swapP * 0.06}) translateX(${-swapP * 100}px)`,
          }}
        >
          <FilmTitle
            align="left"
            kicker="NEW IN 1.8"
            size={80}
            lines={["AI that fetches", "& remembers."]}
            subline="Web Fetch runs locally — zero search fee."
            subSize={25}
            accent="#B783F2"
            secondaryAccent="#38BDF8"
            style={{
              position: "absolute",
              left: 112,
              top: 330,
              width: 640,
            }}
          />

          <div
            style={{
              position: "absolute",
              right: 112,
              top: 116,
              bottom: 116,
              width: 960,
              display: "flex",
              alignItems: "center",
            }}
          >
            <BuiltInToolsSheet density="large" style={{ width: "100%" }} />
          </div>
        </AbsoluteFill>
      ) : null}

      {/* Part B: Real 07-chat-tools.png + Live Per-Tool MCP Switches */}
      {swapP > 0.02 ? (
        <AbsoluteFill
          style={{
            opacity: swapP,
            transform: `translateX(${(1 - swapP) * 100}px)`,
            fontFamily: IOS18_FONT,
          }}
        >
          <FilmTitle
            align="left"
            kicker="REMOTE MCP"
            size={80}
            lines={["Your tools.", "Your rules."]}
            subline="Approve every call with Always, Ask, or Off."
            subSize={25}
            accent="#38BDF8"
            secondaryAccent="#B783F2"
            delay={114}
            style={{
              position: "absolute",
              left: 96,
              top: 336,
              width: 640,
            }}
          />

          <div
            style={{
              position: "absolute",
              left: 804,
              top: 102 + floatY,
              transform: "rotate(-2deg)",
            }}
          >
            <FramedPhone image="iOS/1.8/07-chat-tools.png" width={428} finish="burgundy" />
          </div>

          <div
            style={{
              position: "absolute",
              left: 1280,
              right: 84,
              top: 196,
              display: "flex",
              flexDirection: "column",
              gap: 18,
            }}
          >
            {MCP_SERVERS.map((srv, idx) => (
              <McpApprovalRow key={srv.name} server={srv} index={idx} />
            ))}
          </div>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  05. Workspaces — 100% Pure Real Screenshots Sweeping Full-Stage Glide     */
/* -------------------------------------------------------------------------- */
const LandscapeWorkspaces: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const stepDuration = 54;
  const s1 = spring({ frame: frame - stepDuration, fps, config: { damping: 16, stiffness: 145, mass: 0.85 } });
  const s2 = spring({ frame: frame - stepDuration * 2, fps, config: { damping: 16, stiffness: 145, mass: 0.85 } });
  const s3 = spring({ frame: frame - stepDuration * 3, fps, config: { damping: 16, stiffness: 145, mass: 0.85 } });
  const focusPos = s1 + s2 + s3;
  const activeIdx = Math.min(3, Math.round(focusPos));
  const current = WORKSPACE_SLIDES[activeIdx];
  const floatY = Math.sin((frame / 30) * 2.0) * 6;

  return (
    <BeatTransition duration={225} enter="whip-left" exit="whip-up">
      <SfxCue name="whoosh-soft" at={2} volume={0.28} />
      <SfxCue name="slide" at={stepDuration} volume={0.28} />
      <SfxCue name="slide" at={stepDuration * 2} volume={0.28} />
      <SfxCue name="slide" at={stepDuration * 3} volume={0.28} />

      {/* Quiet, breathable top-left whisper — zero clutter */}
      <FilmTitle
        align="left"
        size={60}
        lines={["Built for real work."]}
        highlightLine={0}
        accent={current.accent}
        secondaryAccent="#B783F2"
        style={{
          position: "absolute",
          left: 88,
          top: 52,
          zIndex: 20,
        }}
      />

      {/* Full-canvas sweeping 4-phone real screenshot carousel */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          overflow: "hidden",
          fontFamily: IOS18_FONT,
        }}
      >
        {WORKSPACE_SLIDES.map((slide, idx) => {
          const dist = idx - focusPos;
          const absDist = Math.abs(dist);
          const x = 746 + dist * 468;
          const y = 132 + absDist * 56 + (idx === activeIdx ? floatY : -floatY * 0.4);
          const scale = interpolate(absDist, [0, 1, 2], [1, 0.82, 0.66], clamp);
          const opacity = interpolate(absDist, [0, 1.25, 2.3], [1, 0.6, 0.14], clamp);

          return (
            <div
              key={slide.image}
              style={{
                position: "absolute",
                left: x,
                top: y,
                transform: `scale(${scale}) rotate(${dist * 4.5}deg)`,
                transformOrigin: "center top",
                opacity,
                zIndex: Math.round(10 - absDist * 3),
              }}
            >
              <FramedPhone
                image={slide.image}
                width={428}
                finish={slide.finish}
                glowColor={absDist < 0.45 ? `${slide.accent}66` : "rgba(0,0,0,0.2)"}
              />
            </div>
          );
        })}

        {/* Minimal 2-word active label anchored bottom-left */}
        <div
          style={{
            position: "absolute",
            left: 88,
            bottom: 64,
            zIndex: 20,
            display: "flex",
            flexDirection: "column",
            gap: 14,
          }}
        >
          <div style={{ display: "flex", gap: 10 }}>
            {WORKSPACE_SLIDES.map((s, idx) => (
              <div
                key={s.label}
                style={{
                  width: idx === activeIdx ? 42 : 10,
                  height: 10,
                  borderRadius: 999,
                  background: idx === activeIdx ? s.accent : "rgba(255,255,255,0.24)",
                }}
              />
            ))}
          </div>
          <div
            style={{
              fontSize: 44,
              fontWeight: 800,
              letterSpacing: -1.4,
              color: current.accent,
            }}
          >
            {current.label}
          </div>
        </div>
      </div>
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  06. Analytics — Pure Data Poetry (No Redundant Phone!)                    */
/* -------------------------------------------------------------------------- */
const LandscapeAnalytics: React.FC = () => {
  return (
    <BeatTransition duration={210} enter="whip-up" exit="whip-left">
      <SfxCue name="riser-short" at={4} volume={0.22} />
      <SfxCue name="pop-in" at={14} volume={0.26} />
      <SfxCue name="scale-up" at={44} volume={0.28} />
      <SfxCue name="chime-positive" at={84} volume={0.3} />

      <FilmTitle
        align="left"
        size={82}
        lines={["Pay for tokens.", "Not subscriptions."]}
        subline="Every cent, cache hit, and millisecond — tracked locally."
        subSize={26}
        accent="#34D399"
        secondaryAccent="#B783F2"
        style={{
          position: "absolute",
          left: 104,
          top: 332,
          width: 680,
        }}
      />

      <AnalyticsHeroDeck
        density="large"
        style={{
          position: "absolute",
          right: 100,
          top: 86,
          width: 980,
          height: 908,
        }}
      />
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  07. Themes & Privacy — Full-Canvas Mood Morph -> Pure Keychain Vault      */
/* -------------------------------------------------------------------------- */
const LandscapeThemesPrivacy: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const swapP = interpolate(frame, [118, 132], [0, 1], { ...clamp, easing: easeOut });
  const {
    palette: activeTheme,
    themeIndex: themeIdx,
    isLightCanvas: isLight,
  } = morphThemeAt(frame);
  const titleSpring = spring({
    frame: frame - (6 + themeIdx * 19),
    fps,
    config: { damping: 14, stiffness: 190, mass: 0.7 },
  });
  const floatY = Math.sin((frame / 30) * 1.9) * 6;
  const beamP = interpolate((frame - 134) % 45, [0, 44], [0, 1], clamp);
  const vaultSpring = spring({ frame: frame - 138, fps, config: { damping: 14, stiffness: 170, mass: 0.75 } });

  return (
    <BeatTransition duration={240} enter="whip-left" exit="zoom-out">
      <SfxCue name="bubble-pop" at={25} volume={0.24} />
      <SfxCue name="bubble-pop" at={44} volume={0.24} />
      <SfxCue name="bubble-pop" at={63} volume={0.24} />
      <SfxCue name="bubble-pop" at={82} volume={0.24} />
      <SfxCue name="bubble-pop" at={101} volume={0.24} />
      <SfxCue name="whoosh-fast" at={120} volume={0.34} />
      <SfxCue name="power-up" at={134} volume={0.3} />
      <SfxCue name="success-ding" at={168} volume={0.3} />

      {/* Part A: Full-Canvas Atmosphere Morph around real 10-settings-themes.png */}
      {swapP < 0.98 ? (
        <AbsoluteFill
          style={{
            opacity: 1 - swapP,
            background: `radial-gradient(circle at 72% 45%, ${activeTheme.accent}38 0%, transparent 52%), linear-gradient(155deg, ${activeTheme.gradientStart} 0%, ${activeTheme.bg} 56%, ${activeTheme.gradientEnd} 100%)`,
            fontFamily: IOS18_FONT,
          }}
        >
          <div
            style={{
              position: "absolute",
              left: 120,
              top: 260,
              width: 840,
              display: "flex",
              flexDirection: "column",
              gap: 32,
            }}
          >
            <div
              style={{
                fontFamily: IOS18_MONO,
                fontSize: 20,
                fontWeight: 800,
                letterSpacing: 3.0,
                textTransform: "uppercase",
                color: activeTheme.accent,
              }}
            >
              YOUR MOOD
            </div>
            <div
              style={{
                fontSize: 132,
                fontWeight: 800,
                lineHeight: 0.95,
                letterSpacing: -5.0,
                color: activeTheme.ink,
                opacity: interpolate(titleSpring, [0, 0.45], [0, 1], clamp),
                transform: `translateY(${(1 - titleSpring) * 22}px) scale(${0.9 + 0.1 * titleSpring})`,
              }}
            >
              {activeTheme.title}.
            </div>
            <div
              style={{
                fontSize: 28,
                fontWeight: 500,
                color: activeTheme.sub,
              }}
            >
              Handcrafted light &amp; dark themes — live native switching.
            </div>
            <ThemeSwatchPills activeIndex={themeIdx} isLightCanvas={isLight} density="large" />
          </div>

          <div
            style={{
              position: "absolute",
              right: 170,
              top: 96 + floatY,
              transform: "rotate(2deg)",
            }}
          >
            <FramedPhone
              image="iOS/1.8/10-settings-themes.png"
              width={444}
              finish="black"
              glowColor={`${activeTheme.accent}66`}
            />
          </div>
        </AbsoluteFill>
      ) : null}

      {/* Part B: Pure Architectural Keychain Vault (No phone needed) */}
      {swapP > 0.02 ? (
        <AbsoluteFill
          style={{
            opacity: swapP,
            fontFamily: IOS18_FONT,
          }}
        >
          <FilmTitle
            align="left"
            kicker="YOUR VAULT"
            size={84}
            lines={["Keys in Keychain.", "Zero proxy."]}
            subline="Direct TLS from your iPhone to your AI provider."
            subSize={26}
            accent="#34D399"
            secondaryAccent="#6E8BFF"
            delay={124}
            style={{
              position: "absolute",
              left: 104,
              top: 342,
              width: 660,
            }}
          />

          <div
            style={{
              position: "absolute",
              right: 100,
              top: 112,
              width: 980,
              height: 856,
              borderRadius: 42,
              background: "linear-gradient(160deg, #1E1728 0%, #14101D 60%, #0D1524 100%)",
              border: "2px solid rgba(52, 211, 153, 0.36)",
              boxShadow: "0 36px 96px rgba(0,0,0,0.66), 0 0 60px rgba(52,211,153,0.14)",
              padding: 46,
              boxSizing: "border-box",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              transform: `scale(${0.92 + 0.08 * vaultSpring})`,
            }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 22,
                padding: "34px 32px",
                borderRadius: 28,
                background: "rgba(255,255,255,0.04)",
                border: "1px solid rgba(255,255,255,0.12)",
              }}
            >
              <div style={{ textAlign: "center", width: 190 }}>
                <div
                  style={{
                    width: 84,
                    height: 84,
                    margin: "0 auto 12px",
                    borderRadius: 24,
                    background: "rgba(183,131,242,0.22)",
                    border: "1.5px solid rgba(183,131,242,0.55)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    color: "#EAD8FF",
                    fontWeight: 800,
                  }}
                >
                  <LockGlyph size={40} color="#EAD8FF" />
                </div>
                <div style={{ fontSize: 21, fontWeight: 800, color: AUBERGINE.ink }}>
                  Your iPhone
                </div>
                <div style={{ fontSize: 14, color: AUBERGINE.sub, marginTop: 3 }}>
                  Apple Keychain
                </div>
              </div>

              <div style={{ flex: 1, textAlign: "center" }}>
                <div
                  style={{
                    fontFamily: IOS18_MONO,
                    fontSize: 14,
                    fontWeight: 800,
                    letterSpacing: 1.4,
                    color: "#34D399",
                    marginBottom: 14,
                  }}
                >
                  DIRECT TLS · ZERO PROXY
                </div>
                <div
                  style={{
                    height: 5,
                    borderRadius: 999,
                    background: "rgba(52,211,153,0.24)",
                    position: "relative",
                    overflow: "hidden",
                  }}
                >
                  <div
                    style={{
                      position: "absolute",
                      top: 0,
                      bottom: 0,
                      left: `${beamP * 75}%`,
                      width: "28%",
                      borderRadius: 999,
                      background: "linear-gradient(90deg, transparent, #34D399, #6E8BFF)",
                    }}
                  />
                </div>
                <div style={{ marginTop: 12, fontSize: 14, color: AUBERGINE.sub }}>
                  No BYOK account required
                </div>
              </div>

              <div style={{ textAlign: "center", width: 190 }}>
                <div
                  style={{
                    width: 84,
                    height: 84,
                    margin: "0 auto 12px",
                    borderRadius: 24,
                    background: "rgba(52,211,153,0.18)",
                    border: "1.5px solid rgba(52,211,153,0.55)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    color: "#6EE7B7",
                    fontWeight: 800,
                  }}
                >
                  <SparkGlyph size={36} color="#6EE7B7" />
                </div>
                <div style={{ fontSize: 21, fontWeight: 800, color: AUBERGINE.ink }}>
                  Your Provider
                </div>
                <div style={{ fontSize: 14, color: AUBERGINE.sub, marginTop: 3 }}>
                  Cloud or Local AI
                </div>
              </div>
            </div>

            <VaultCore size={140} />

            <PrivacyPillarList />
          </div>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};

/* -------------------------------------------------------------------------- */
/*  08. Finale & CTA — 6-Beat Real Screen Adrenaline Cut -> Iconic End Card   */
/* -------------------------------------------------------------------------- */
const LandscapeFinale: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const inMontage = frame < 72;
  const beatIdx = Math.min(MONTAGE_BEATS.length - 1, Math.floor(frame / 12));
  const beatLocal = frame % 12;
  const beat = MONTAGE_BEATS[beatIdx];
  const beatPunch = interpolate(beatLocal, [0, 11], [1.09, 0.99], clamp);

  const ctaIconP = spring({ frame: frame - 74, fps, config: { damping: 13, stiffness: 165, mass: 0.78 } });
  const ctaTitleP = interpolate(frame, [84, 102], [0, 1], { ...clamp, easing: easeOut });
  const ctaBtnP = spring({ frame: frame - 104, fps, config: { damping: 14, stiffness: 180, mass: 0.75 } });
  const ctaPulse = 1 + Math.sin(((frame - 120) / 30) * 2.6) * 0.018;

  return (
    <BeatTransition duration={285} enter="punch" exit="none">
      {MONTAGE_BEATS.map((_, i) => (
        <SfxCue key={i} name="camera-shutter" at={i * 12} volume={0.22} />
      ))}
      <SfxCue name="bass-drop" at={72} volume={0.38} />
      <SfxCue name="chime-positive" at={86} volume={0.32} />
      <SfxCue name="success-ding" at={106} volume={0.28} />

      {inMontage ? (
        <AbsoluteFill
          style={{
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "center",
            gap: 112,
            fontFamily: IOS18_FONT,
          }}
        >
          <div
            style={{
              fontSize: 138,
              fontWeight: 800,
              letterSpacing: -4.8,
              lineHeight: 0.95,
              color: beat.accent,
              transform: `scale(${beatPunch})`,
              textShadow: `0 12px 48px ${beat.accent}66`,
              minWidth: 660,
              textAlign: "right",
            }}
          >
            {beat.word}
          </div>
          <div
            style={{
              transform: `scale(${beatPunch}) rotate(${beatIdx % 2 === 0 ? -2.4 : 2.4}deg)`,
            }}
          >
            <FramedPhone
              image={beat.image}
              width={436}
              finish={beat.finish}
              glowColor={`${beat.accent}66`}
            />
          </div>
          <AbsoluteFill
            style={{
              background: beat.accent,
              opacity: interpolate(beatLocal, [0, 5], [0.18, 0], clamp),
              pointerEvents: "none",
            }}
          />
        </AbsoluteFill>
      ) : null}

      {frame >= 72 ? (
        <AbsoluteFill
          style={{
            alignItems: "center",
            justifyContent: "center",
            textAlign: "center",
            fontFamily: IOS18_FONT,
          }}
        >
          <AbsoluteFill
            style={{
              background: "#FFFFFF",
              opacity: interpolate(frame, [72, 82], [0.35, 0], clamp),
              pointerEvents: "none",
            }}
          />

          <div
            style={{
              position: "relative",
              marginBottom: 34,
              transform: `scale(${0.45 + 0.55 * ctaIconP})`,
              opacity: interpolate(ctaIconP, [0, 0.4], [0, 1], clamp),
            }}
          >
            <div
              style={{
                position: "absolute",
                inset: -54,
                borderRadius: "50%",
                background:
                  "radial-gradient(circle, rgba(183,131,242,0.55) 0%, rgba(110,139,255,0.28) 46%, transparent 74%)",
                filter: "blur(22px)",
              }}
            />
            <Img
              src={staticFile("shared/icon.png")}
              style={{
                position: "relative",
                width: 216,
                height: 216,
                borderRadius: 52,
                display: "block",
                boxShadow:
                  "0 28px 72px rgba(0,0,0,0.65), 0 0 0 2px rgba(255,255,255,0.2)",
              }}
            />
          </div>

          <div
            style={{
              opacity: ctaTitleP,
              transform: `translateY(${(1 - ctaTitleP) * 28}px)`,
            }}
          >
            <div
              style={{
                fontSize: 102,
                fontWeight: 800,
                letterSpacing: -3.6,
                lineHeight: 1.0,
                color: AUBERGINE.ink,
              }}
            >
              BYOK Chat
            </div>
            <div
              style={{
                marginTop: 14,
                fontSize: 44,
                fontWeight: 800,
                letterSpacing: -1.2,
                backgroundImage:
                  "linear-gradient(96deg, #FFFFFF 0%, #D9BBFF 42%, #B783F2 72%, #6E8BFF 100%)",
                WebkitBackgroundClip: "text",
                backgroundClip: "text",
                WebkitTextFillColor: "transparent",
                color: "transparent",
              }}
            >
              Your AI. Your Keys.
            </div>
            <div
              style={{
                marginTop: 14,
                fontFamily: IOS18_MONO,
                fontSize: 22,
                fontWeight: 600,
                color: AUBERGINE.sub,
                letterSpacing: 1.1,
              }}
            >
              iPhone &amp; Mac · Free to start
            </div>
          </div>

          <div
            style={{
              marginTop: 42,
              padding: "22px 48px",
              borderRadius: 999,
              background: "linear-gradient(135deg, #FFFFFF 0%, #EAD8FF 100%)",
              color: "#130E1B",
              fontSize: 28,
              fontWeight: 800,
              letterSpacing: -0.5,
              boxShadow:
                "0 22px 60px rgba(183, 131, 242, 0.45), 0 0 0 1.5px rgba(255,255,255,0.6)",
              opacity: interpolate(ctaBtnP, [0, 0.5], [0, 1], clamp),
              transform: `translateY(${(1 - ctaBtnP) * 26}px) scale(${frame > 120 ? ctaPulse : 0.9 + 0.1 * ctaBtnP})`,
            }}
          >
            Available on the App Store
          </div>

          <div
            style={{
              marginTop: 22,
              fontFamily: IOS18_MONO,
              fontSize: 24,
              fontWeight: 700,
              letterSpacing: 1.4,
              color: "#D8B4FE",
              opacity: interpolate(frame, [114, 130], [0, 1], clamp),
            }}
          >
            byok.pro
          </div>
        </AbsoluteFill>
      ) : null}
    </BeatTransition>
  );
};

export const LandscapeIos18Composition: React.FC = () => (
  <>
    <Sequence from={SCENE_TIMING.hook.start} durationInFrames={SCENE_TIMING.hook.duration} name="01-Hook">
      <LandscapeHook />
    </Sequence>
    <Sequence from={SCENE_TIMING.liveChat.start} durationInFrames={SCENE_TIMING.liveChat.duration} name="02-LiveChat-RichRender">
      <LandscapeLiveChat />
    </Sequence>
    <Sequence from={SCENE_TIMING.providers.start} durationInFrames={SCENE_TIMING.providers.duration} name="03-Providers">
      <LandscapeProviders />
    </Sequence>
    <Sequence from={SCENE_TIMING.tools.start} durationInFrames={SCENE_TIMING.tools.duration} name="04-Tools-MCP">
      <LandscapeTools />
    </Sequence>
    <Sequence from={SCENE_TIMING.workspaces.start} durationInFrames={SCENE_TIMING.workspaces.duration} name="05-Workspaces">
      <LandscapeWorkspaces />
    </Sequence>
    <Sequence from={SCENE_TIMING.analytics.start} durationInFrames={SCENE_TIMING.analytics.duration} name="06-Analytics">
      <LandscapeAnalytics />
    </Sequence>
    <Sequence from={SCENE_TIMING.themesPrivacy.start} durationInFrames={SCENE_TIMING.themesPrivacy.duration} name="07-Themes-Privacy">
      <LandscapeThemesPrivacy />
    </Sequence>
    <Sequence from={SCENE_TIMING.finale.start} durationInFrames={SCENE_TIMING.finale.duration} name="08-Finale-CTA">
      <LandscapeFinale />
    </Sequence>
  </>
);
