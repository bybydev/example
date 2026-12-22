import React from "react";
import {
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp, easeOut } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  IosToggle,
  KineticCopyBlock,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const BUILT_IN_V18_TOOLS = [
  {
    name: "Web Search",
    desc: "Live web results across supported models",
    flipAt: 22,
    tag: "WEB",
    color: "#38BDF8",
  },
  {
    name: "Web Fetch",
    desc: "Read public webpages locally — no search fee",
    flipAt: 38,
    tag: "LOCAL",
    color: "#34D399",
  },
  {
    name: "Saved Memories",
    desc: "Remember preferences across all providers",
    flipAt: 54,
    tag: "MEMORY",
    color: "#B783F2",
  },
  {
    name: "Reference Past Chats",
    desc: "Search earlier conversations locally via FTS5",
    flipAt: 70,
    tag: "SEARCH",
    color: "#F59E0B",
  },
] as const;

const MCP_SERVERS = [
  { name: "GitHub", icon: "shared/icons/mcp-github.svg", permAt: 138, perm: "Always" },
  { name: "Linear", icon: "shared/icons/mcp-linear.svg", permAt: 150, perm: "Ask" },
  { name: "Exa Search", icon: "shared/icons/mcp-exa.svg", permAt: 162, perm: "Always" },
  { name: "Context7 Docs", icon: "shared/icons/mcp-context7.svg", permAt: 174, perm: "Always" },
  { name: "Supabase", icon: "shared/icons/mcp-supabase.svg", permAt: 186, perm: "Ask" },
] as const;

/**
 * Scene 4 (615-840f, 7.5s):
 * - Part A (0..112): Faithful recreated iOS 1.8 AI & Web Access card with animated toggles flipping ON.
 * - Part B (112..225): Slides into real 07-chat-tools.png Burgundy iPhone + animated Remote MCP permission cards!
 */
export const ToolsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const swapP = interpolate(frame, [106, 120], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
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
      <SfxCue name="chime-positive" at={178} volume={0.3} />

      <KineticCopyBlock
        eyebrow={swapP < 0.5 ? "New in iOS 1.8" : "Remote MCP Servers"}
        headlineLines={
          swapP < 0.5
            ? ["Built-in Web,", "Memory & Recall."]
            : ["Give every chat", "its own tools."]
        }
        highlightLine={1}
        subtitle={
          swapP < 0.5
            ? "Web Fetch, Web Search, Saved Memories, and Past Chat Search — unified in Settings."
            : "Connect GitHub, Linear, Exa, Context7 & Supabase with per-tool Always / Ask / Off control."
        }
        chips={
          swapP < 0.5
            ? ["Web Fetch", "Saved Memory", "Past Chats"]
            : ["Streamable HTTP", "Always / Ask / Off"]
        }
        accent="#B783F2"
        secondaryAccent="#38BDF8"
      />

      {/* Part A: Recreated iOS 26 v1.8 Built-In Tools Toggle Sheet */}
      {swapP < 0.98 ? (
        <FitBox box={L.stage} designWidth={680} designHeight={760}>
          <div
            style={{
              width: "100%",
              height: "100%",
              borderRadius: 40,
              background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 55%, ${AUBERGINE.gradientEnd} 100%)`,
              border: `2px solid ${AUBERGINE.border}`,
              boxShadow: "0 36px 92px rgba(0,0,0,0.62)",
              padding: 34,
              boxSizing: "border-box",
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              gap: 18,
              fontFamily: IOS18_FONT,
              opacity: 1 - swapP,
              transform: `scale(${1 - swapP * 0.08}) translateX(${-swapP * 100}px)`,
            }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                marginBottom: 6,
              }}
            >
              <div style={{ fontSize: 30, fontWeight: 800, color: AUBERGINE.ink }}>
                AI &amp; Web Access
              </div>
              <div
                style={{
                  padding: "6px 14px",
                  borderRadius: 999,
                  background: "rgba(183,131,242,0.22)",
                  border: "1px solid rgba(216,180,254,0.36)",
                  fontFamily: IOS18_MONO,
                  fontSize: 13,
                  fontWeight: 800,
                  color: "#EAD8FF",
                }}
              >
                v1.8 UNIFIED
              </div>
            </div>

            {BUILT_IN_V18_TOOLS.map((item, idx) => {
              const enterP = spring({
                frame: frame - (6 + idx * 7),
                fps,
                config: { damping: 16, stiffness: 180, mass: 0.7 },
              });
              const toggleP = spring({
                frame: frame - item.flipAt,
                fps,
                config: { damping: 14, stiffness: 220, mass: 0.65 },
              });
              const isOn = frame >= item.flipAt;
              return (
                <div
                  key={item.name}
                  style={{
                    padding: "20px 22px",
                    borderRadius: 24,
                    background: isOn
                      ? "rgba(58, 45, 71, 0.96)"
                      : "rgba(46, 36, 56, 0.78)",
                    border: `1.5px solid ${isOn ? `${item.color}88` : AUBERGINE.border}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    gap: 18,
                    opacity: interpolate(enterP, [0, 0.5], [0, 1], clamp),
                    transform: `translateY(${(1 - enterP) * 26}px)`,
                  }}
                >
                  <div style={{ flex: 1 }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                      <span
                        style={{
                          fontSize: 22,
                          fontWeight: 800,
                          color: AUBERGINE.ink,
                        }}
                      >
                        {item.name}
                      </span>
                      <span
                        style={{
                          padding: "3px 9px",
                          borderRadius: 999,
                          background: `${item.color}22`,
                          color: item.color,
                          fontFamily: IOS18_MONO,
                          fontSize: 11,
                          fontWeight: 800,
                        }}
                      >
                        {item.tag}
                      </span>
                    </div>
                    <div
                      style={{
                        marginTop: 5,
                        fontSize: 16,
                        color: AUBERGINE.sub,
                      }}
                    >
                      {item.desc}
                    </div>
                  </div>
                  <IosToggle
                    on={isOn}
                    progress={clampProgress(toggleP)}
                    accent={item.color}
                  />
                </div>
              );
            })}
          </div>
        </FitBox>
      ) : null}

      {/* Part B: Real 07-chat-tools.png Burgundy Phone + Animated MCP Permission Pills */}
      {swapP > 0.02 ? (
        <FitBox box={L.stage} designWidth={880} designHeight={860}>
          <div
            style={{
              position: "relative",
              width: "100%",
              height: "100%",
              opacity: swapP,
              transform: `translateX(${(1 - swapP) * 100}px)`,
              fontFamily: IOS18_FONT,
            }}
          >
            <div
              style={{
                position: "absolute",
                left: 16,
                top: 32 + floatY,
                transform: "rotate(-2deg)",
              }}
            >
              <FramedPhone
                image="iOS/1.8/07-chat-tools.png"
                width={392}
                finish="burgundy"
              />
            </div>

            <div
              style={{
                position: "absolute",
                right: 12,
                top: 84,
                width: 446,
                display: "flex",
                flexDirection: "column",
                gap: 16,
              }}
            >
              <div
                style={{
                  fontFamily: IOS18_MONO,
                  fontSize: 15,
                  fontWeight: 700,
                  letterSpacing: 1.8,
                  color: "#D8B4FE",
                  textTransform: "uppercase",
                  marginBottom: 4,
                }}
              >
                Per-Tool Approvals
              </div>

              {MCP_SERVERS.map((srv, idx) => {
                const p = spring({
                  frame: frame - (124 + idx * 8),
                  fps,
                  config: { damping: 14, stiffness: 190, mass: 0.7 },
                });
                const active = frame >= srv.permAt;
                return (
                  <div
                    key={srv.name}
                    style={{
                      padding: "16px 20px",
                      borderRadius: 22,
                      background: "rgba(46, 36, 56, 0.94)",
                      border: `1.5px solid ${active ? "rgba(183,131,242,0.65)" : AUBERGINE.border}`,
                      boxShadow: "0 18px 40px rgba(0,0,0,0.48)",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      gap: 14,
                      opacity: interpolate(p, [0, 0.5], [0, 1], clamp),
                      transform: `translateX(${(1 - p) * 70}px)`,
                    }}
                  >
                    <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                      <div
                        style={{
                          width: 44,
                          height: 44,
                          borderRadius: 13,
                          background: "rgba(183, 131, 242, 0.16)",
                          border: "1px solid rgba(216,180,254,0.28)",
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "center",
                        }}
                      >
                        <Img
                          src={staticFile(srv.icon)}
                          style={{
                            width: 24,
                            height: 24,
                            filter: "brightness(0) invert(1)",
                          }}
                        />
                      </div>
                      <span
                        style={{
                          fontSize: 20,
                          fontWeight: 800,
                          color: AUBERGINE.ink,
                        }}
                      >
                        {srv.name}
                      </span>
                    </div>

                    <div
                      style={{
                        display: "flex",
                        gap: 6,
                        padding: 4,
                        borderRadius: 999,
                        background: "rgba(0,0,0,0.32)",
                      }}
                    >
                      {(["Always", "Ask", "Off"] as const).map((mode) => {
                        const selected = active ? mode === srv.perm : mode === "Ask";
                        return (
                          <div
                            key={mode}
                            style={{
                              padding: "5px 11px",
                              borderRadius: 999,
                              fontFamily: IOS18_MONO,
                              fontSize: 12,
                              fontWeight: 800,
                              background: selected
                                ? mode === "Always"
                                  ? "#B783F2"
                                  : "#38BDF8"
                                : "transparent",
                              color: selected ? "#130E1B" : AUBERGINE.sub,
                            }}
                          >
                            {mode}
                          </div>
                        );
                      })}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </FitBox>
      ) : null}
    </BeatTransition>
  );
};

function clampProgress(value: number): number {
  return Math.max(0, Math.min(1, value));
}
