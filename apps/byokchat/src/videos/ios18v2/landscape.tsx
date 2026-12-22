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
  BodyText,
  CheckGlyph,
  DirectLinkDiagram,
  Headline,
  IosSwitch,
  Kicker,
  Phone,
  RawCropCard,
  Scene,
  SfxCue,
} from "./components";
import {
  V2_MCP_SERVERS,
  V2_PROVIDER_HIGHLIGHT,
  V2_PROVIDERS,
  V2_PRIVACY_POINTS,
  V2_THEMES,
  V2_TOOLS,
  type V2McpPermission,
} from "./data";
import { V2, V2_FONT, V2_MONO, V2_TIMING } from "./theme";

/* -------------------------------------------------------------------------- */
/*  Shared helpers                                                            */
/* -------------------------------------------------------------------------- */

const enter = (frame: number, start: number, duration = 16) =>
  interpolate(frame - start, [0, duration], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

const PANEL_SURFACE: React.CSSProperties = {
  width: "100%",
  boxSizing: "border-box",
  borderRadius: 34,
  background:
    "linear-gradient(165deg, rgba(48, 37, 62, 0.82) 0%, rgba(24, 17, 34, 0.92) 100%)",
  border: "1px solid rgba(255,255,255,0.11)",
  boxShadow:
    "0 40px 90px rgba(0,0,0,0.48), inset 0 1px 0 rgba(255,255,255,0.08)",
};

const Halo: React.FC<{
  style?: React.CSSProperties;
  opacity?: number;
}> = ({ style, opacity = 1 }) => (
  <div
    style={{
      position: "absolute",
      borderRadius: "50%",
      background:
        "radial-gradient(circle, #B783F230 0%, #6E8BFF16 36%, transparent 68%)",
      opacity,
      ...style,
    }}
  />
);

const IconTile: React.FC<{
  icon: string;
  bg: string;
  size?: number;
  radius?: number;
  style?: React.CSSProperties;
}> = ({ icon, bg, size = 46, radius = 14, style }) => (
  <div
    style={{
      width: size,
      height: size,
      borderRadius: radius,
      background: bg,
      border: "1px solid rgba(255,255,255,0.14)",
      display: "flex",
      alignItems: "center",
      justifyContent: "center",
      flexShrink: 0,
      boxShadow: "inset 0 1px 0 rgba(255,255,255,0.16)",
      ...style,
    }}
  >
    <Img
      src={staticFile(icon)}
      style={{
        width: Math.round(size * 0.52),
        height: Math.round(size * 0.52),
        display: "block",
        filter: "brightness(0) invert(1)",
      }}
    />
  </div>
);

const Tag: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <span
    style={{
      padding: "9px 15px",
      borderRadius: 999,
      background: "rgba(255,255,255,0.045)",
      border: "1px solid rgba(255,255,255,0.10)",
      fontFamily: V2_MONO,
      fontSize: 13,
      fontWeight: 700,
      letterSpacing: 0.8,
      textTransform: "uppercase",
      color: V2.sub,
      whiteSpace: "nowrap",
    }}
  >
    {children}
  </span>
);

/* -------------------------------------------------------------------------- */
/*  Recreated product panels                                                  */
/* -------------------------------------------------------------------------- */

const BuiltInToolsPanel: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const panelP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 122, mass: 0.9 },
  });

  return (
    <div
      style={{
        ...PANEL_SURFACE,
        padding: "28px 34px 18px",
        fontFamily: V2_FONT,
        opacity: interpolate(panelP, [0, 0.45], [0, 1], clamp),
        transform: `translateY(${(1 - panelP) * 42}px) scale(${0.97 + 0.03 * panelP})`,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          paddingBottom: 16,
          borderBottom: "1px solid rgba(255,255,255,0.08)",
          fontFamily: V2_MONO,
          fontSize: 13,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          color: V2.faint,
        }}
      >
        <span>Built-in tools</span>
        <span
          style={{
            padding: "5px 10px",
            borderRadius: 999,
            background: "rgba(183,131,242,0.14)",
            border: "1px solid rgba(183,131,242,0.32)",
            color: "#D9BBFF",
            letterSpacing: 1.4,
          }}
        >
          v1.8
        </span>
      </div>

      {V2_TOOLS.map((item, idx) => {
        const rowP = spring({
          frame: frame - (16 + idx * 7),
          fps,
          config: { damping: 16, stiffness: 150, mass: 0.78 },
        });
        const toggleP = spring({
          frame: frame - item.toggleAt,
          fps,
          config: { damping: 14, stiffness: 200, mass: 0.72 },
        });
        const isLast = idx === V2_TOOLS.length - 1;
        return (
          <div
            key={item.name}
            style={{
              position: "relative",
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 22,
              padding: "24px 2px",
              borderBottom: isLast
                ? undefined
                : "1px solid rgba(255,255,255,0.07)",
              opacity: interpolate(rowP, [0, 0.5], [0, 1], clamp),
              transform: `translateX(${(1 - rowP) * 22}px)`,
            }}
          >
            <span
              style={{
                position: "absolute",
                left: -20,
                top: "50%",
                width: 3,
                height: 40,
                marginTop: -20,
                borderRadius: 999,
                background: item.color,
                opacity: toggleP,
                transform: `scaleY(${0.4 + 0.6 * toggleP})`,
              }}
            />
            <div style={{ flex: 1, minWidth: 0 }}>
              <div
                style={{
                  fontSize: 27,
                  fontWeight: 800,
                  letterSpacing: -0.6,
                  color: V2.ink,
                }}
              >
                {item.name}
              </div>
              <div
                style={{
                  marginTop: 5,
                  fontSize: 16.5,
                  lineHeight: 1.4,
                  color: V2.sub,
                }}
              >
                {item.desc}
              </div>
            </div>
            <IosSwitch progress={toggleP} accent={item.color} />
          </div>
        );
      })}
    </div>
  );
};

const PERMISSIONS: readonly V2McpPermission[] = ["Always", "Ask", "Off"];

const McpPanel: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const panelP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 122, mass: 0.9 },
  });

  return (
    <div
      style={{
        ...PANEL_SURFACE,
        padding: "22px 26px 18px",
        fontFamily: V2_FONT,
        opacity: interpolate(panelP, [0, 0.45], [0, 1], clamp),
        transform: `translateY(${(1 - panelP) * 42}px) scale(${0.97 + 0.03 * panelP})`,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "flex-start",
          justifyContent: "space-between",
          gap: 16,
        }}
      >
        <div>
          <div
            style={{
              fontSize: 28,
              fontWeight: 800,
              letterSpacing: -0.7,
              color: V2.ink,
            }}
          >
            Tools
          </div>
          <div style={{ marginTop: 4, fontSize: 15, color: V2.sub }}>
            12 active tools · Project: Product Launch
          </div>
        </div>
        <span
          style={{
            padding: "6px 12px",
            borderRadius: 999,
            background: "rgba(183,131,242,0.14)",
            border: "1px solid rgba(183,131,242,0.32)",
            color: "#D9BBFF",
            fontFamily: V2_MONO,
            fontSize: 12,
            fontWeight: 700,
            letterSpacing: 1.4,
          }}
        >
          PER-CHAT
        </span>
      </div>

      <div
        style={{
          marginTop: 14,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          fontFamily: V2_MONO,
          fontSize: 12,
          fontWeight: 700,
          letterSpacing: 2.2,
          color: V2.faint,
          textTransform: "uppercase",
        }}
      >
        <span>MCP servers</span>
        <span style={{ color: V2.violet }}>+ Add</span>
      </div>

      <div style={{ marginTop: 4 }}>
        {V2_MCP_SERVERS.map((srv, idx) => {
          const rowP = enter(frame, 16 + idx * 7, 16);
          const toggleP = srv.active
            ? spring({
                frame: frame - (38 + idx * 12),
                fps,
                config: { damping: 14, stiffness: 200, mass: 0.72 },
              })
            : 0;
          const active = srv.active ? toggleP : 0;
          const isLast = idx === V2_MCP_SERVERS.length - 1;
          return (
            <div
              key={srv.name}
              style={{
                display: "flex",
                alignItems: "center",
                gap: 12,
                padding: "11px 0",
                borderBottom: isLast
                  ? undefined
                  : "1px solid rgba(255,255,255,0.06)",
                opacity: rowP,
                transform: `translateY(${(1 - rowP) * 10}px)`,
              }}
            >
              <IconTile
                icon={srv.icon}
                bg="#2B2138"
                size={42}
                radius={13}
                style={{ opacity: srv.active ? 0.55 + 0.45 * active : 0.55 }}
              />
              <div style={{ flex: 1, minWidth: 0 }}>
                <div
                  style={{
                    fontSize: 20,
                    fontWeight: 700,
                    letterSpacing: -0.3,
                    color: srv.active && active > 0.5 ? V2.ink : V2.sub,
                  }}
                >
                  {srv.name}
                </div>
                <div
                  style={{
                    marginTop: 2,
                    fontSize: 13.5,
                    color: srv.active && active > 0.5 ? V2.sub : V2.faint,
                  }}
                >
                  {srv.meta}
                </div>
              </div>
              <div style={{ display: "flex", gap: 5 }}>
                {PERMISSIONS.map((perm) => {
                  const selected = srv.active
                    ? perm === srv.permission
                    : perm === "Off";
                  const permAccent =
                    perm === "Always"
                      ? V2.violet
                      : perm === "Ask"
                        ? V2.blue
                        : V2.faint;
                  return (
                    <span
                      key={perm}
                      style={{
                        padding: "4px 8px",
                        borderRadius: 999,
                        fontFamily: V2_MONO,
                        fontSize: 11.5,
                        fontWeight: 700,
                        letterSpacing: 0.2,
                        color: selected
                          ? perm === "Off"
                            ? V2.sub
                            : permAccent
                          : V2.faint,
                        background: selected
                          ? perm === "Off"
                            ? "rgba(255,255,255,0.08)"
                            : `${permAccent}22`
                          : "transparent",
                        border: `1px solid ${
                          selected
                            ? perm === "Off"
                              ? "rgba(255,255,255,0.16)"
                              : `${permAccent}66`
                            : "rgba(255,255,255,0.07)"
                        }`,
                        opacity: srv.active ? 0.45 + 0.55 * active : 0.65,
                      }}
                    >
                      {perm}
                    </span>
                  );
                })}
              </div>
              <IosSwitch
                progress={active}
                accent={
                  srv.active
                    ? srv.permission === "Always"
                      ? V2.violet
                      : V2.blue
                    : V2.faint
                }
              />
            </div>
          );
        })}
      </div>

      <div
        style={{
          marginTop: 14,
          display: "flex",
          alignItems: "flex-start",
          gap: 10,
          fontSize: 14,
          lineHeight: 1.45,
          color: V2.faint,
        }}
      >
        <span style={{ marginTop: 3, display: "inline-flex" }}>
          <CheckGlyph size={14} color={V2.mint} />
        </span>
        <span>
          Only tools enabled here are sent to the model for this chat. New tools
          default to Ask.
        </span>
      </div>
    </div>
  );
};

const ThemeSwatches: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const panelP = spring({
    frame: frame - 26,
    fps,
    config: { damping: 16, stiffness: 130, mass: 0.85 },
  });
  const focusP = spring({
    frame: frame - 82,
    fps,
    config: { damping: 14, stiffness: 190, mass: 0.72 },
  });

  return (
    <div
      style={{
        ...PANEL_SURFACE,
        padding: "22px 22px 20px",
        fontFamily: V2_FONT,
        opacity: interpolate(panelP, [0, 0.45], [0, 1], clamp),
        transform: `translateY(${(1 - panelP) * 30}px) scale(${0.97 + 0.03 * panelP})`,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          paddingBottom: 12,
          borderBottom: "1px solid rgba(255,255,255,0.08)",
          fontFamily: V2_MONO,
          fontSize: 12,
          fontWeight: 700,
          letterSpacing: 2,
          textTransform: "uppercase",
          color: V2.faint,
        }}
      >
        <span>Handcrafted themes</span>
        <span>Light &amp; dark</span>
      </div>
      <div
        style={{
          marginTop: 16,
          display: "grid",
          gridTemplateColumns: "1fr 1fr",
          gap: 11,
        }}
      >
        {V2_THEMES.map((theme, idx) => {
          const p = enter(frame, 34 + idx * 4, 14);
          const selected =
            idx === 0
              ? Math.max(0, 1 - focusP)
              : idx === 1
                ? Math.max(0, Math.min(1, focusP))
                : 0;
          return (
            <div
              key={theme.name}
              style={{
                display: "flex",
                alignItems: "center",
                gap: 11,
                padding: "9px 10px",
                borderRadius: 15,
                background: `rgba(183,131,242,${(0.035 + 0.075 * selected).toFixed(3)})`,
                border: `1px solid rgba(183,131,242,${(0.08 + 0.42 * selected).toFixed(3)})`,
                boxShadow:
                  selected > 0.05
                    ? `0 8px 26px rgba(183,131,242,${(0.16 * selected).toFixed(3)})`
                    : undefined,
                opacity: p,
                transform: `translateY(${(1 - p) * 10}px) scale(${1 + 0.025 * selected})`,
              }}
            >
              <div
                style={{
                  width: 40,
                  height: 40,
                  borderRadius: 11,
                  background: theme.bg,
                  border: "1px solid rgba(255,255,255,0.18)",
                  position: "relative",
                  overflow: "hidden",
                  flexShrink: 0,
                }}
              >
                <span
                  style={{
                    position: "absolute",
                    left: 6,
                    top: 6,
                    right: 14,
                    height: 5,
                    borderRadius: 999,
                    background: theme.surface,
                  }}
                />
                <span
                  style={{
                    position: "absolute",
                    left: 6,
                    top: 15,
                    width: 16,
                    height: 4,
                    borderRadius: 999,
                    background: theme.surface,
                    opacity: 0.7,
                  }}
                />
                <span
                  style={{
                    position: "absolute",
                    left: 6,
                    bottom: 6,
                    width: 11,
                    height: 11,
                    borderRadius: 999,
                    background: theme.accent,
                  }}
                />
              </div>
              <span
                style={{
                  fontSize: 16,
                  fontWeight: 700,
                  letterSpacing: -0.2,
                  color: V2.ink,
                }}
              >
                {theme.name}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};

/* -------------------------------------------------------------------------- */
/*  01. Hook — Quiet typographic promise                                      */
/* -------------------------------------------------------------------------- */

const HookScene: React.FC = () => {
  const frame = useCurrentFrame();
  const pulse = interpolate(
    frame,
    [0, 26, 70, V2_TIMING.hook.duration],
    [0.5, 1, 0.82, 0.68],
    clamp,
  );

  return (
    <Scene
      duration={V2_TIMING.hook.duration}
      fadeIn={0}
      fadeOut={10}
      push={0.016}
      driftX={16}
    >
      <SfxCue name="thud-low" at={2} volume={0.36} />
      <SfxCue name="pop-in" at={12} volume={0.26} />
      <SfxCue name="swish" at={30} volume={0.24} />

      <div
        style={{
          position: "absolute",
          left: "50%",
          top: "50%",
          width: 1180,
          height: 560,
          transform: `translate(-50%, -52%) scale(${0.94 + 0.06 * pulse})`,
          background:
            "radial-gradient(ellipse, rgba(183,131,242,0.26) 0%, rgba(110,139,255,0.10) 42%, transparent 70%)",
          filter: "blur(18px)",
          opacity: pulse,
        }}
      />

      <AbsoluteFill
        style={{
          alignItems: "center",
          justifyContent: "center",
          flexDirection: "column",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} align="center" color={V2.violet}>
          BYOK Chat · iOS 1.8
        </Kicker>

        <div style={{ marginTop: 30 }}>
          <Headline
            align="center"
            size={148}
            lines={["Your AI.", "Your keys."]}
            highlightLine={1}
            start={12}
            stagger={8}
            lineHeight={1.0}
            letterSpacing={-5.2}
          />
        </div>

        <BodyText
          start={30}
          align="center"
          size={28}
          color={V2.sub}
          width={780}
          style={{ marginTop: 30 }}
        >
          The native AI workspace for iPhone.
        </BodyText>
      </AbsoluteFill>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  02. Meet BYOK Chat — hero phone + calm promise                            */
/* -------------------------------------------------------------------------- */

const ChatScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 118, mass: 0.9 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.5) * 6;
  const drift = Math.min(1, frame / V2_TIMING.chat.duration);
  const chips = ["Voice input", "Images & files", "Projects"];

  return (
    <Scene
      duration={V2_TIMING.chat.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={-18}
    >
      <SfxCue name="whoosh-soft" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.24} />
      <SfxCue name="click-subtle" at={26} volume={0.2} />
      <SfxCue name="pop-in" at={56} volume={0.18} />
      <SfxCue name="pop-in" at={62} volume={0.18} />
      <SfxCue name="pop-in" at={68} volume={0.22} />

      <Halo
        style={{ right: 20, top: 10, width: 1040, height: 1040 }}
        opacity={phoneP}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 830,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          A native AI workspace
        </Kicker>
        <Headline
          lines={["BYOK Chat."]}
          size={128}
          highlightLine={0}
          start={12}
          letterSpacing={-4.6}
          lineHeight={1.0}
          style={{ marginTop: 26 }}
        />
        <Headline
          lines={["Every provider. One chat."]}
          size={56}
          start={26}
          stagger={5}
          letterSpacing={-2.1}
          style={{ marginTop: 24 }}
        />
        <BodyText start={42} width={690} size={26} style={{ marginTop: 22 }}>
          18+ providers, local models &amp; custom endpoints — natively on
          iPhone.
        </BodyText>

        <div
          style={{
            marginTop: 26,
            display: "flex",
            flexWrap: "wrap",
            gap: 10,
          }}
        >
          {chips.map((chip, idx) => {
            const p = enter(frame, 56 + idx * 6, 14);
            return (
              <span
                key={chip}
                style={{
                  opacity: p,
                  transform: `translateY(${(1 - p) * 10}px)`,
                }}
              >
                <Tag>{chip}</Tag>
              </span>
            );
          })}
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          right: 170,
          top: 48,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${intro * 64}px, ${intro * 46 + floatY}px) rotate(${-2 + intro * 5.5}deg) scale(${0.94 + 0.06 * phoneP + drift * 0.014})`,
          transformOrigin: "50% 58%",
        }}
      >
        <Phone
          image="iOS/1.8/01-chat-hero.png"
          width={500}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.34)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  03. Native rendering — real rich-render phone + macro crops               */
/* -------------------------------------------------------------------------- */

const RenderScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 130, mass: 0.85 },
  });
  const crop1 = spring({
    frame: frame - 42,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const crop2 = spring({
    frame: frame - 70,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const crop3 = spring({
    frame: frame - 98,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const floatA = Math.sin((frame / 30) * 1.6) * 6;
  const floatB = Math.sin((frame / 30) * 1.4 + 1.2) * 4;

  return (
    <Scene
      duration={V2_TIMING.render.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={16}
    >
      <SfxCue name="swish" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.24} />
      <SfxCue name="slide" at={42} volume={0.26} />
      <SfxCue name="slide" at={70} volume={0.24} />
      <SfxCue name="pop-in" at={98} volume={0.26} />

      <div
        style={{
          position: "absolute",
          left: 120,
          top: 0,
          bottom: 0,
          width: 640,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={8} color={V2.violet}>
          Native rendering
        </Kicker>
        <Headline
          lines={["Every answer,", "beautifully", "rendered."]}
          size={72}
          highlightLine={2}
          start={14}
          stagger={6}
          letterSpacing={-2.6}
          lineHeight={1.04}
          style={{ marginTop: 24 }}
        />
        <BodyText
          start={36}
          width={570}
          size={23}
          lineHeight={1.55}
          style={{ marginTop: 22 }}
        >
          Streaming markdown, syntax-highlighted code, Mermaid diagrams, tables,
          LaTeX, and footnotes — all native.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          left: 790,
          top: 124 + floatA,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - phoneP) * 54}px) rotate(${-2 + (1 - phoneP) * 4}deg) scale(${0.94 + 0.06 * phoneP})`,
        }}
      >
        <Phone
          image="iOS/1.8/03-chat-rich-render.png"
          width={392}
          finish="burgundy"
          glowColor="rgba(110, 139, 255, 0.32)"
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 118,
          top: 138,
          zIndex: 5,
          opacity: interpolate(crop1, [0, 0.45], [0, 1], clamp),
          transform: `translate(${(1 - crop1) * 84}px, ${floatB}px) rotate(${1.4 - (1 - crop1) * 2.4}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={340}
          cropW={1130}
          cropH={540}
          displayWidth={520}
          label="Mermaid"
          accentColor={V2.violet}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 160,
          top: 446,
          zIndex: 6,
          opacity: interpolate(crop2, [0, 0.45], [0, 1], clamp),
          transform: `translate(${(1 - crop2) * 92}px, ${-floatB * 0.7}px) rotate(${-1.1 + (1 - crop2) * 2}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={1020}
          cropW={1130}
          cropH={760}
          displayWidth={540}
          label="Native Tables"
          accentColor={V2.blue}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 112,
          bottom: 56,
          zIndex: 7,
          opacity: interpolate(crop3, [0, 0.45], [0, 1], clamp),
          transform: `translateY(${(1 - crop3) * 44 + floatB * 0.5}px) rotate(${1 - (1 - crop3) * 1.6}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={1915}
          cropW={1130}
          cropH={265}
          displayWidth={480}
          label="LaTeX Math"
          accentColor={V2.sub}
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  04. Built-in tools (new in 1.8)                                           */
/* -------------------------------------------------------------------------- */

const ToolsScene: React.FC = () => {
  return (
    <Scene
      duration={V2_TIMING.tools.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.011}
      driftX={-14}
    >
      <SfxCue name="whoosh-fast" at={0} volume={0.32} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="toggle-on" at={40} volume={0.28} />
      <SfxCue name="toggle-on" at={58} volume={0.28} />
      <SfxCue name="toggle-on" at={76} volume={0.28} />
      <SfxCue name="toggle-on" at={94} volume={0.32} />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 690,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          New in 1.8
        </Kicker>
        <Headline
          lines={["AI that fetches", "& remembers."]}
          size={82}
          highlightLine={1}
          start={10}
          stagger={7}
          letterSpacing={-3.1}
          style={{ marginTop: 24 }}
        />
        <BodyText start={28} width={610} size={25} style={{ marginTop: 24 }}>
          Web search, web fetch, saved memory, and past-chat recall — built into
          your chats.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          right: 110,
          top: 0,
          bottom: 0,
          width: 800,
          display: "flex",
          alignItems: "center",
        }}
      >
        <BuiltInToolsPanel />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  05. MCP & per-tool approvals                                              */
/* -------------------------------------------------------------------------- */

const McpScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.35) * 5;

  return (
    <Scene
      duration={V2_TIMING.mcp.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={14}
    >
      <SfxCue name="swish" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="toggle-on" at={38} volume={0.26} />
      <SfxCue name="toggle-on" at={50} volume={0.26} />
      <SfxCue name="toggle-on" at={62} volume={0.26} />
      <SfxCue name="toggle-on" at={74} volume={0.3} />

      <Halo
        style={{ left: 520, top: 110, width: 860, height: 860 }}
        opacity={phoneP * 0.8}
      />

      <div
        style={{
          position: "absolute",
          left: 96,
          top: 0,
          bottom: 0,
          width: 500,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          MCP &amp; tool control
        </Kicker>
        <Headline
          lines={["Your tools.", "Your rules."]}
          size={76}
          highlightLine={1}
          start={10}
          stagger={7}
          letterSpacing={-3.0}
          style={{ marginTop: 22 }}
        />
        <BodyText start={28} width={500} size={23} style={{ marginTop: 20 }}>
          Connect remote MCP servers over Streamable HTTP or SSE — GitHub,
          Linear, Notion, Context7, Exa, and more. Control every tool and
          approval.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          left: 656,
          top: 140,
          zIndex: 4,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${intro * 54}px, ${intro * 34 + floatY}px) rotate(${-2 + intro * 4}deg) scale(${0.94 + 0.06 * phoneP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/07-chat-tools.png"
          width={390}
          finish="black"
          glowColor="rgba(183, 131, 242, 0.28)"
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 56,
          top: 0,
          bottom: 0,
          width: 760,
          display: "flex",
          alignItems: "center",
          zIndex: 5,
        }}
      >
        <McpPanel />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  06. Providers — cloud, local, and custom                                  */
/* -------------------------------------------------------------------------- */

const ProvidersScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 122, mass: 0.88 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.4) * 5;
  const calloutP = enter(frame, 62, 16);

  return (
    <Scene
      duration={V2_TIMING.providers.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={-16}
    >
      <SfxCue name="whoosh-fast" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="pop-in" at={32} volume={0.16} />
      <SfxCue name="pop-in" at={40} volume={0.16} />
      <SfxCue name="pop-in" at={48} volume={0.18} />
      <SfxCue name="pop-in" at={56} volume={0.18} />
      <SfxCue name="pop-in" at={62} volume={0.26} />

      <Halo
        style={{ left: 130, top: 10, width: 1020, height: 1020 }}
        opacity={phoneP}
      />

      <div
        style={{
          position: "absolute",
          right: 110,
          top: 0,
          bottom: 0,
          width: 760,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          18+ built-in providers
        </Kicker>
        <Headline
          lines={["All your AI.", "One app."]}
          size={96}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-3.7}
          style={{ marginTop: 24 }}
        />
        <BodyText start={26} width={620} size={25} style={{ marginTop: 22 }}>
          Cloud providers, local Ollama &amp; LM Studio, and custom
          OpenAI-compatible endpoints — switch models in a tap.
        </BodyText>

        <div
          style={{
            marginTop: 28,
            display: "grid",
            gridTemplateColumns: "repeat(5, 68px)",
            gap: 14,
          }}
        >
          {V2_PROVIDERS.map((provider, idx) => {
            const appSpring = spring({
              frame: frame - (32 + idx * 3),
              fps,
              config: { damping: 15, stiffness: 180, mass: 0.7 },
            });
            return (
              <div
                key={provider.name}
                style={{
                  opacity: interpolate(appSpring, [0, 0.4], [0, 1], clamp),
                  transform: `translateY(${(1 - appSpring) * 12 + Math.sin(((frame - 32) / 30) * 1.8 + idx * 0.8) * 2}px) scale(${0.72 + 0.28 * appSpring})`,
                }}
              >
                <IconTile
                  icon={provider.icon}
                  bg={provider.bg}
                  size={68}
                  radius={20}
                />
              </div>
            );
          })}
        </div>

        <div
          style={{
            marginTop: 24,
            display: "flex",
            alignItems: "center",
            gap: 12,
            width: "fit-content",
            padding: "10px 14px",
            borderRadius: 16,
            background: "rgba(183,131,242,0.10)",
            border: "1px solid rgba(183,131,242,0.28)",
            opacity: calloutP,
            transform: `translateY(${(1 - calloutP) * 12}px)`,
          }}
        >
          <IconTile
            icon={V2_PROVIDER_HIGHLIGHT.icon}
            bg={V2_PROVIDER_HIGHLIGHT.bg}
            size={34}
            radius={10}
          />
          <span
            style={{
              fontSize: 18,
              fontWeight: 700,
              letterSpacing: -0.2,
              color: V2.ink,
            }}
          >
            {V2_PROVIDER_HIGHLIGHT.name}
          </span>
          <span
            style={{
              padding: "5px 9px",
              borderRadius: 999,
              background: "rgba(183,131,242,0.18)",
              border: "1px solid rgba(183,131,242,0.42)",
              fontFamily: V2_MONO,
              fontSize: 11,
              fontWeight: 700,
              letterSpacing: 1.1,
              color: "#D9BBFF",
            }}
          >
            {V2_PROVIDER_HIGHLIGHT.badge}
          </span>
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          left: 260,
          top: 30,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${-intro * 70}px, ${intro * 40 + floatY}px) rotate(${2 - intro * 4.5}deg) scale(${0.93 + 0.07 * phoneP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/04-providers.png"
          width={500}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.32)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  07. Projects — two-phone workspace story                                  */
/* -------------------------------------------------------------------------- */

const ProjectsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneA = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const phoneB = spring({
    frame: frame - 32,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const floatA = Math.sin((frame / 30) * 1.35) * 5;
  const floatB = Math.sin((frame / 30) * 1.35 + 1.4) * 5;
  const details = [
    "Shared system instructions",
    "Context files & prompt presets",
    "Model defaults & tool presets",
  ];

  return (
    <Scene
      duration={V2_TIMING.projects.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={16}
    >
      <SfxCue name="swish" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="pop-in" at={32} volume={0.22} />
      <SfxCue name="click-subtle" at={50} volume={0.2} />
      <SfxCue name="click-subtle" at={58} volume={0.2} />
      <SfxCue name="click-subtle" at={66} volume={0.22} />

      <Halo
        style={{ right: 90, top: 70, width: 940, height: 940 }}
        opacity={Math.max(phoneA * 0.8, phoneB * 0.8)}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 680,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          Projects
        </Kicker>
        <Headline
          lines={["Start every chat", "with full context."]}
          size={70}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-2.6}
          style={{ marginTop: 24 }}
        />
        <BodyText
          start={26}
          width={590}
          size={24}
          lineHeight={1.5}
          style={{ marginTop: 22 }}
        >
          Organize related work into focused projects — every chat starts with
          the right context.
        </BodyText>

        <div
          style={{
            marginTop: 24,
            display: "flex",
            flexDirection: "column",
            gap: 14,
          }}
        >
          {details.map((detail, idx) => {
            const p = enter(frame, 50 + idx * 8, 16);
            return (
              <div
                key={detail}
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  opacity: p,
                  transform: `translateX(${(1 - p) * 16}px)`,
                }}
              >
                <span
                  style={{
                    width: 30,
                    height: 30,
                    borderRadius: "50%",
                    background: "rgba(183,131,242,0.14)",
                    border: "1px solid rgba(183,131,242,0.25)",
                    display: "inline-flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <CheckGlyph size={15} color={V2.violet} />
                </span>
                <span style={{ fontSize: 22, fontWeight: 600, color: V2.sub }}>
                  {detail}
                </span>
              </div>
            );
          })}
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          right: 290,
          top: 120,
          zIndex: 4,
          opacity: interpolate(phoneA, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - phoneA) * 60 + floatA}px) rotate(${-2.4 + (1 - phoneA) * 4}deg) scale(${0.94 + 0.06 * phoneA})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/13-projects-list.png"
          width={410}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.26)"
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 86,
          top: 195,
          zIndex: 5,
          opacity: interpolate(phoneB, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - phoneB) * 60 + floatB}px) rotate(${2.2 - (1 - phoneB) * 4}deg) scale(${0.93 + 0.07 * phoneB})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/08-project-detail.png"
          width={360}
          finish="black"
          glowColor="rgba(110, 139, 255, 0.26)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  08. Media & file library                                                  */
/* -------------------------------------------------------------------------- */

const LibraryScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.4) * 5;
  const chips = ["Images", "Documents", "Screenshots"];
  const shutterFlash = interpolate(
    frame - 78,
    [0, 2, 12],
    [0, 0.26, 0],
    clamp,
  );

  return (
    <Scene
      duration={V2_TIMING.library.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={-14}
    >
      <SfxCue name="whoosh-fast" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="pop-in" at={44} volume={0.18} />
      <SfxCue name="pop-in" at={50} volume={0.18} />
      <SfxCue name="pop-in" at={56} volume={0.22} />
      <SfxCue name="camera-shutter" at={78} volume={0.2} />

      <Halo
        style={{ right: 60, top: 40, width: 920, height: 920 }}
        opacity={phoneP}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 690,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          Media &amp; file library
        </Kicker>
        <Headline
          lines={["Every file,", "within reach."]}
          size={88}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-3.4}
          style={{ marginTop: 24 }}
        />
        <BodyText start={26} width={600} size={25} style={{ marginTop: 22 }}>
          Search, preview, and reuse attachments across every conversation —
          with direct camera capture on iPhone.
        </BodyText>

        <div
          style={{
            marginTop: 26,
            display: "flex",
            flexWrap: "wrap",
            gap: 10,
          }}
        >
          {chips.map((chip, idx) => {
            const p = enter(frame, 44 + idx * 6, 14);
            return (
              <span
                key={chip}
                style={{
                  opacity: p,
                  transform: `translateY(${(1 - p) * 10}px)`,
                }}
              >
                <Tag>{chip}</Tag>
              </span>
            );
          })}
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          right: 180,
          top: 80,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${intro * 64}px, ${intro * 40 + floatY}px) rotate(${1.8 - intro * 4.5}deg) scale(${0.94 + 0.06 * phoneP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/15-library.png"
          width={450}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.30)"
        />
      </div>

      {shutterFlash > 0 ? (
        <AbsoluteFill
          style={{
            background:
              "radial-gradient(circle at 69% 50%, rgba(255,255,255,0.95) 0%, rgba(244,238,255,0.38) 42%, transparent 74%)",
            opacity: shutterFlash,
            mixBlendMode: "screen",
          }}
        />
      ) : null}
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  09. Search, sidebar & timeline                                            */
/* -------------------------------------------------------------------------- */

const SearchScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const sideP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const timelineP = spring({
    frame: frame - 24,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const floatA = Math.sin((frame / 30) * 1.3) * 4;
  const floatB = Math.sin((frame / 30) * 1.3 + 1.5) * 4;

  return (
    <Scene
      duration={V2_TIMING.search.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={14}
    >
      <SfxCue name="swish" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="slide" at={24} volume={0.26} />
      <SfxCue name="click-subtle" at={64} volume={0.18} />

      <Halo
        style={{ left: 90, top: 60, width: 920, height: 920 }}
        opacity={Math.max(sideP * 0.8, timelineP * 0.8)}
      />

      <div
        style={{
          position: "absolute",
          right: 120,
          top: 0,
          bottom: 0,
          width: 720,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          Search &amp; timeline
        </Kicker>
        <Headline
          lines={["Find anything.", "See every source."]}
          size={76}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-2.8}
          style={{ marginTop: 24 }}
        />
        <BodyText
          start={26}
          width={630}
          size={24}
          lineHeight={1.55}
          style={{ marginTop: 22 }}
        >
          Full-text search across chats, messages, and attachments — with pinned
          chats and a clear timeline of tool calls, sources, and reasoning.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          left: 70,
          top: 165,
          zIndex: 4,
          opacity: interpolate(sideP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - sideP) * 60 + floatA}px) rotate(${-2.2 + (1 - sideP) * 3.5}deg) scale(${0.94 + 0.06 * sideP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/14-sidebar.png"
          width={350}
          finish="black"
          glowColor="rgba(110, 139, 255, 0.24)"
        />
      </div>

      <div
        style={{
          position: "absolute",
          left: 265,
          top: 95,
          zIndex: 5,
          opacity: interpolate(timelineP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - timelineP) * 60 + floatB}px) rotate(${2 + (1 - timelineP) * 4}deg) scale(${0.93 + 0.07 * timelineP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/02-chat-timeline-search.png"
          width={410}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.26)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  10. Analytics & message info                                              */
/* -------------------------------------------------------------------------- */

const AnalyticsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const analyticsP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 122, mass: 0.88 },
  });
  const messageP = spring({
    frame: frame - 76,
    fps,
    config: { damping: 16, stiffness: 122, mass: 0.88 },
  });
  const floatA = Math.sin((frame / 30) * 1.35) * 5;
  const floatB = Math.sin((frame / 30) * 1.35 + 1.3) * 5;

  return (
    <Scene
      duration={V2_TIMING.analytics.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={-16}
    >
      <SfxCue name="whoosh-fast" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={8} volume={0.22} />
      <SfxCue name="data-blip" at={32} volume={0.2} />
      <SfxCue name="data-blip" at={76} volume={0.26} />

      <Halo
        style={{ right: 70, top: 40, width: 980, height: 980 }}
        opacity={Math.max(analyticsP * 0.75, messageP * 0.85)}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 710,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          On-device analytics
        </Kicker>
        <Headline
          lines={["Know your spend,", "down to the token."]}
          size={72}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-2.8}
          style={{ marginTop: 24 }}
        />
        <BodyText start={26} width={620} size={25} style={{ marginTop: 22 }}>
          Track cost, tokens, cache hits, latency, and model share — plus
          per-message breakdowns, computed locally on your iPhone.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          right: 265,
          top: 95,
          zIndex: 4,
          opacity: interpolate(analyticsP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - analyticsP) * 60 + floatA}px) rotate(${-2 + (1 - analyticsP) * 3.5}deg) scale(${0.94 + 0.06 * analyticsP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/09-analytics.png"
          width={410}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.26)"
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 70,
          top: 195,
          zIndex: 5,
          opacity: interpolate(messageP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - messageP) * 60 + floatB}px) rotate(${2.2 - (1 - messageP) * 4}deg) scale(${0.93 + 0.07 * messageP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/12-message-info.png"
          width={350}
          finish="black"
          glowColor="rgba(110, 139, 255, 0.26)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  11. Themes & settings                                                     */
/* -------------------------------------------------------------------------- */

const ThemesScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 10,
    fps,
    config: { damping: 16, stiffness: 125, mass: 0.88 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.35) * 5;

  return (
    <Scene
      duration={V2_TIMING.themes.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.012}
      driftX={12}
    >
      <SfxCue name="swish" at={0} volume={0.3} />
      <SfxCue name="pop-in" at={10} volume={0.22} />
      <SfxCue name="swish" at={26} volume={0.22} />
      <SfxCue name="click-subtle" at={42} volume={0.18} />
      <SfxCue name="click-subtle" at={54} volume={0.18} />
      <SfxCue name="chime-positive" at={82} volume={0.2} />

      <Halo
        style={{ left: 40, top: 70, width: 920, height: 920 }}
        opacity={phoneP * 0.9}
      />

      <div
        style={{
          position: "absolute",
          right: 120,
          top: 0,
          bottom: 0,
          width: 660,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          Themes &amp; settings
        </Kicker>
        <Headline
          lines={["A theme for", "every mood."]}
          size={90}
          highlightLine={1}
          start={12}
          stagger={6}
          letterSpacing={-3.4}
          style={{ marginTop: 24 }}
        />
        <BodyText start={26} width={580} size={25} style={{ marginTop: 22 }}>
          Handcrafted light and dark themes, plus a unified AI section for
          prompts, memory, and web access.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          left: 530,
          top: 0,
          bottom: 0,
          width: 440,
          display: "flex",
          alignItems: "center",
        }}
      >
        <ThemeSwatches />
      </div>

      <div
        style={{
          position: "absolute",
          left: 88,
          top: 150,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${-intro * 56}px, ${intro * 34 + floatY}px) rotate(${-1.6 + intro * 4}deg) scale(${0.94 + 0.06 * phoneP})`,
          transformOrigin: "50% 55%",
        }}
      >
        <Phone
          image="iOS/1.8/10-settings-themes.png"
          width={380}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.28)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  12. Privacy — warm ivory canvas, direct-connection diagram                */
/* -------------------------------------------------------------------------- */

const PRIVACY_GRADIENT =
  "linear-gradient(96deg, #0F7F63 0%, #2B8A72 44%, #6D4AD8 100%)";

const PrivacyScene: React.FC = () => {
  const frame = useCurrentFrame();

  return (
    <Scene
      duration={V2_TIMING.privacy.duration}
      fadeIn={10}
      fadeOut={10}
      push={0.014}
      driftX={-12}
      backdrop={false}
    >
      <SfxCue name="whoosh-soft" at={0} volume={0.28} />
      <SfxCue name="chime-positive" at={26} volume={0.3} />
      <SfxCue name="click-subtle" at={36} volume={0.2} />
      <SfxCue name="click-subtle" at={48} volume={0.2} />
      <SfxCue name="click-subtle" at={60} volume={0.2} />

      {/* Warm paper canvas for contrast against the dark film */}
      <AbsoluteFill
        style={{
          background:
            "radial-gradient(circle at 72% 38%, #FFFDF8 0%, #F4EEE4 52%, #EBE2D4 100%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -180,
          top: -220,
          width: 780,
          height: 780,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(15,127,99,0.12) 0%, transparent 64%)",
        }}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 760,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.ivoryAccent}>
          Private by design
        </Kicker>
        <Headline
          lines={["Your keys.", "Your chats.", "Your iPhone."]}
          size={86}
          lineHeight={1.02}
          color={V2.ivoryInk}
          highlightLine={2}
          gradient={PRIVACY_GRADIENT}
          start={10}
          stagger={6}
          letterSpacing={-3.2}
          style={{ marginTop: 24 }}
        />

        <div
          style={{
            marginTop: 30,
            display: "flex",
            flexDirection: "column",
            gap: 14,
          }}
        >
          {V2_PRIVACY_POINTS.map((point, idx) => {
            const p = interpolate(frame - (30 + idx * 7), [0, 16], [0, 1], {
              ...clamp,
              easing: easeOut,
            });
            return (
              <div
                key={point}
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  opacity: p,
                  transform: `translateX(${(1 - p) * 18}px)`,
                }}
              >
                <span
                  style={{
                    width: 28,
                    height: 28,
                    borderRadius: "50%",
                    background: "rgba(15,127,99,0.12)",
                    display: "inline-flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <CheckGlyph size={15} color={V2.ivoryAccent} />
                </span>
                <span
                  style={{
                    fontSize: 23,
                    fontWeight: 600,
                    color: V2.ivorySub,
                  }}
                >
                  {point}
                </span>
              </div>
            );
          })}
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          right: 88,
          top: 0,
          bottom: 0,
          display: "flex",
          alignItems: "center",
        }}
      >
        <DirectLinkDiagram start={4} />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  13. End card                                                              */
/* -------------------------------------------------------------------------- */

const FinaleScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconP = spring({
    frame: frame - 2,
    fps,
    config: { damping: 14, stiffness: 150, mass: 0.85 },
  });
  const ctaP = spring({
    frame: frame - 28,
    fps,
    config: { damping: 15, stiffness: 170, mass: 0.8 },
  });
  const metaP = interpolate(frame - 22, [0, 16], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const urlP = interpolate(frame - 38, [0, 16], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const pulse = 1 + Math.sin(((frame - 48) / 30) * 2.4) * 0.012;

  return (
    <Scene
      duration={V2_TIMING.finale.duration}
      fadeIn={10}
      fadeOut={0}
      push={0.014}
      driftX={10}
      backdrop={false}
    >
      <SfxCue name="whoosh-fast" at={0} volume={0.28} />
      <SfxCue name="pop-in" at={2} volume={0.26} />
      <SfxCue name="pop-in" at={22} volume={0.2} />
      <SfxCue name="success-ding" at={30} volume={0.3} />
      <SfxCue name="click-subtle" at={38} volume={0.2} />

      <AbsoluteFill
        style={{
          background:
            "radial-gradient(ellipse at 50% 42%, #1D1329 0%, #0E0A15 62%, #09060F 100%)",
        }}
      />

      <AbsoluteFill
        style={{
          alignItems: "center",
          justifyContent: "center",
          flexDirection: "column",
          fontFamily: V2_FONT,
          textAlign: "center",
        }}
      >
        <div
          style={{
            position: "relative",
            marginBottom: 26,
            width: 166,
            height: 166,
            opacity: interpolate(iconP, [0, 0.4], [0, 1], clamp),
            transform: `scale(${0.55 + 0.45 * iconP})`,
          }}
        >
          <div
            style={{
              position: "absolute",
              inset: -64,
              borderRadius: "50%",
              background:
                "radial-gradient(circle, rgba(183,131,242,0.42) 0%, rgba(110,139,255,0.2) 44%, transparent 72%)",
              filter: "blur(20px)",
            }}
          />
          <Img
            src={staticFile("shared/icon.png")}
            style={{
              position: "relative",
              width: 166,
              height: 166,
              borderRadius: 40,
              display: "block",
              boxShadow:
                "0 26px 64px rgba(0,0,0,0.6), 0 0 0 1.5px rgba(255,255,255,0.16)",
            }}
          />
        </div>

        <Headline
          align="center"
          lines={["BYOK Chat"]}
          size={112}
          start={10}
          letterSpacing={-4.0}
          lineHeight={1.0}
        />

        <Headline
          align="center"
          lines={["Your AI. Your keys."]}
          size={48}
          highlightLine={0}
          start={16}
          letterSpacing={-1.4}
          style={{ marginTop: 8 }}
        />

        <div
          style={{
            marginTop: 14,
            fontFamily: V2_MONO,
            fontSize: 20,
            fontWeight: 600,
            letterSpacing: 1.2,
            color: V2.sub,
            opacity: metaP,
            transform: `translateY(${(1 - metaP) * 10}px)`,
          }}
        >
          Free to start on iPhone &amp; Mac
        </div>

        <div
          style={{
            marginTop: 30,
            padding: "20px 44px",
            borderRadius: 999,
            background: "linear-gradient(135deg, #FFFFFF 0%, #F0E4FF 100%)",
            color: "#130E1B",
            fontSize: 28,
            fontWeight: 800,
            letterSpacing: -0.5,
            boxShadow:
              "0 22px 58px rgba(183, 131, 242, 0.34), 0 0 0 1px rgba(255,255,255,0.55)",
            opacity: interpolate(ctaP, [0, 0.5], [0, 1], clamp),
            transform: `translateY(${(1 - ctaP) * 22}px) scale(${frame > 48 ? pulse : 0.92 + 0.08 * ctaP})`,
          }}
        >
          Available on the App Store
        </div>

        <div
          style={{
            marginTop: 20,
            fontFamily: V2_MONO,
            fontSize: 23,
            fontWeight: 700,
            letterSpacing: 1.4,
            color: "#D8B4FE",
            opacity: urlP,
            transform: `translateY(${(1 - urlP) * 8}px)`,
          }}
        >
          byok.pro
        </div>
      </AbsoluteFill>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  Composition                                                               */
/* -------------------------------------------------------------------------- */

export const V2LandscapeComposition: React.FC = () => {
  return (
    <>
      <Sequence
        from={V2_TIMING.hook.start}
        durationInFrames={V2_TIMING.hook.duration}
        name="01 Hook"
      >
        <HookScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.chat.start}
        durationInFrames={V2_TIMING.chat.duration}
        name="02 Chat"
      >
        <ChatScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.render.start}
        durationInFrames={V2_TIMING.render.duration}
        name="03 Rich Render"
      >
        <RenderScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.tools.start}
        durationInFrames={V2_TIMING.tools.duration}
        name="04 Built-in Tools"
      >
        <ToolsScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.mcp.start}
        durationInFrames={V2_TIMING.mcp.duration}
        name="05 MCP & Approvals"
      >
        <McpScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.providers.start}
        durationInFrames={V2_TIMING.providers.duration}
        name="06 Providers"
      >
        <ProvidersScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.projects.start}
        durationInFrames={V2_TIMING.projects.duration}
        name="07 Projects"
      >
        <ProjectsScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.library.start}
        durationInFrames={V2_TIMING.library.duration}
        name="08 Library"
      >
        <LibraryScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.search.start}
        durationInFrames={V2_TIMING.search.duration}
        name="09 Search & Timeline"
      >
        <SearchScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.analytics.start}
        durationInFrames={V2_TIMING.analytics.duration}
        name="10 Analytics"
      >
        <AnalyticsScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.themes.start}
        durationInFrames={V2_TIMING.themes.duration}
        name="11 Themes & Settings"
      >
        <ThemesScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.privacy.start}
        durationInFrames={V2_TIMING.privacy.duration}
        name="12 Privacy & Backup"
      >
        <PrivacyScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.finale.start}
        durationInFrames={V2_TIMING.finale.duration}
        name="13 Finale"
      >
        <FinaleScene />
      </Sequence>
    </>
  );
};
