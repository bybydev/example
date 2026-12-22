import React from "react";
import {
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp, easeOut, StreamText, typed } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  KineticCopyBlock,
  RawCropCard,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const PROMPT_TEXT = "Design a low-latency edge caching plan & benchmark providers.";
const ANSWER_TEXT =
  "Serve stale-while-revalidate on catalog reads so p95 stays under 40 ms, partition cache keys by tenant, and track hit rates live.";

/**
 * Scene 2 (180-405f, 7.5s):
 * - Part A (0..118): Faithful recreated BYOK Chat iOS 1.8 Aubergine UI:
 *   Liquid Glass header, typed prompt, collapsible reasoning + built-in tool pills, streamed answer + Swift block.
 * - Part B (118..225): Dynamic whip-swap into real 03-chat-rich-render.png + floating Diagram, Table & LaTeX crop cards!
 */
export const LiveChatScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  // Mid-scene whip transition from recreated live chat (Part A) -> real rich-render showcase (Part B)
  const swapP = interpolate(frame, [110, 124], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  // Part A animations
  const typedPrompt = typed(PROMPT_TEXT, frame, 6, 42);
  const sent = frame >= 36;
  const msgSpring = spring({
    frame: frame - 36,
    fps,
    config: { damping: 15, stiffness: 180, mass: 0.7 },
  });
  const reasonSpring = spring({
    frame: frame - 48,
    fps,
    config: { damping: 16, stiffness: 165, mass: 0.7 },
  });
  const answerSpring = spring({
    frame: frame - 62,
    fps,
    config: { damping: 16, stiffness: 160, mass: 0.75 },
  });
  const codeSpring = spring({
    frame: frame - 82,
    fps,
    config: { damping: 16, stiffness: 150, mass: 0.8 },
  });

  // Part B animations (real 03-chat-rich-render + 3 zoomed crops)
  const phoneB = spring({
    frame: frame - 118,
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.8 },
  });
  const crop1 = spring({
    frame: frame - 132,
    fps,
    config: { damping: 14, stiffness: 170, mass: 0.75 },
  });
  const crop2 = spring({
    frame: frame - 148,
    fps,
    config: { damping: 14, stiffness: 170, mass: 0.75 },
  });
  const crop3 = spring({
    frame: frame - 164,
    fps,
    config: { damping: 14, stiffness: 170, mass: 0.75 },
  });

  const floatY = Math.sin((frame / 30) * 2.1) * 6;

  return (
    <BeatTransition duration={225} enter="whip-left" exit="whip-left">
      <SfxCue name="whoosh-soft" at={2} volume={0.28} />
      <SfxCue name="click-subtle" at={36} volume={0.34} />
      <SfxCue name="pop-in" at={48} volume={0.28} />
      <SfxCue name="data-blip" at={62} volume={0.26} />
      <SfxCue name="whoosh-fast" at={112} volume={0.36} />
      <SfxCue name="pop-in" at={132} volume={0.28} />
      <SfxCue name="pop-in" at={148} volume={0.28} />
      <SfxCue name="chime-positive" at={164} volume={0.32} />

      <KineticCopyBlock
        eyebrow={swapP < 0.5 ? "Native iOS 26 Chat" : "Rich Native Rendering"}
        headlineLines={
          swapP < 0.5
            ? ["Stream answers.", "See every thought."]
            : ["Diagrams, tables", "& LaTeX math."]
        }
        highlightLine={1}
        subtitle={
          swapP < 0.5
            ? "Collapsible reasoning, built-in Web Fetch & Saved Memory, syntax-highlighted code."
            : "Interactive Mermaid flowcharts, crisp tables, and equations rendered natively on iPhone."
        }
        chips={
          swapP < 0.5
            ? ["Reasoning", "Web Fetch", "Swift Code"]
            : ["Mermaid", "LaTeX", "Tables", "Footnotes"]
        }
      />

      {/* Part A: Recreated Faithful Aubergine SwiftUI Chat UI */}
      {swapP < 0.98 ? (
        <FitBox box={L.stage} designWidth={620} designHeight={840}>
          <div
            style={{
              width: "100%",
              height: "100%",
              borderRadius: 42,
              background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 42%, ${AUBERGINE.gradientEnd} 100%)`,
              border: `2px solid ${AUBERGINE.border}`,
              boxShadow:
                "0 36px 90px rgba(0,0,0,0.65), inset 0 1px 0 rgba(255,255,255,0.12)",
              padding: 28,
              boxSizing: "border-box",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              fontFamily: IOS18_FONT,
              opacity: 1 - swapP,
              transform: `translateX(${-swapP * 120}px) scale(${1 - swapP * 0.06})`,
            }}
          >
            {/* Authentic iOS 26 Liquid Glass Top Bar */}
            <div>
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  marginBottom: 24,
                }}
              >
                <div
                  style={{
                    width: 44,
                    height: 44,
                    borderRadius: 999,
                    background: "rgba(255,255,255,0.09)",
                    border: "1px solid rgba(255,255,255,0.18)",
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 4,
                  }}
                >
                  {[0, 1, 2].map((r) => (
                    <div
                      key={r}
                      style={{
                        width: 16,
                        height: 2,
                        borderRadius: 2,
                        background: AUBERGINE.ink,
                      }}
                    />
                  ))}
                </div>

                <div
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 10,
                    fontSize: 21,
                    fontWeight: 700,
                    color: AUBERGINE.ink,
                  }}
                >
                  <span
                    style={{
                      width: 28,
                      height: 28,
                      borderRadius: 8,
                      background: "rgba(59, 130, 246, 0.25)",
                      color: "#60A5FA",
                      display: "inline-flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontSize: 15,
                    }}
                  >
                    ▲
                  </span>
                  <span>Product Launch</span>
                </div>

                <div
                  style={{
                    padding: "9px 16px",
                    borderRadius: 999,
                    background: "rgba(183, 131, 242, 0.20)",
                    border: "1px solid rgba(216, 180, 254, 0.34)",
                    fontFamily: IOS18_MONO,
                    fontSize: 13,
                    fontWeight: 700,
                    color: "#EAD8FF",
                  }}
                >
                  Claude 5.5
                </div>
              </div>

              {/* User Bubble */}
              {sent ? (
                <div
                  style={{
                    alignSelf: "flex-end",
                    marginLeft: "auto",
                    maxWidth: "84%",
                    padding: "16px 20px",
                    borderRadius: 24,
                    background: AUBERGINE.elevated,
                    border: `1px solid ${AUBERGINE.border}`,
                    color: AUBERGINE.ink,
                    fontSize: 19,
                    lineHeight: 1.4,
                    fontWeight: 500,
                    opacity: interpolate(msgSpring, [0, 0.5], [0, 1], clamp),
                    transform: `translateY(${(1 - msgSpring) * 24}px)`,
                    marginBottom: 18,
                  }}
                >
                  {PROMPT_TEXT}
                </div>
              ) : null}

              {/* Collapsible Reasoning + v1.8 Built-in Tool Pills */}
              {frame >= 48 ? (
                <div
                  style={{
                    opacity: interpolate(reasonSpring, [0, 0.5], [0, 1], clamp),
                    transform: `translateY(${(1 - reasonSpring) * 18}px)`,
                    marginBottom: 18,
                  }}
                >
                  <div
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 10,
                      color: AUBERGINE.sub,
                      fontSize: 17,
                      fontWeight: 600,
                      marginBottom: 10,
                    }}
                  >
                    <span style={{ color: AUBERGINE.accent }}>✦</span>
                    <span>Thought for 3s · 2 tools ›</span>
                  </div>
                  <div style={{ display: "flex", gap: 10 }}>
                    {[
                      { label: "Web Fetch", color: "#38BDF8" },
                      { label: "Saved Memory", color: "#B783F2" },
                    ].map((tool) => (
                      <div
                        key={tool.label}
                        style={{
                          padding: "6px 13px",
                          borderRadius: 999,
                          background: `${tool.color}1C`,
                          border: `1px solid ${tool.color}55`,
                          color: tool.color,
                          fontFamily: IOS18_MONO,
                          fontSize: 13,
                          fontWeight: 700,
                        }}
                      >
                        ✓ {tool.label}
                      </div>
                    ))}
                  </div>
                </div>
              ) : null}

              {/* Streamed Answer */}
              {frame >= 62 ? (
                <div
                  style={{
                    opacity: interpolate(answerSpring, [0, 0.5], [0, 1], clamp),
                    transform: `translateY(${(1 - answerSpring) * 16}px)`,
                  }}
                >
                  <div
                    style={{
                      fontSize: 24,
                      fontWeight: 800,
                      color: AUBERGINE.ink,
                      marginBottom: 10,
                      letterSpacing: -0.5,
                    }}
                  >
                    Edge Caching Rollout
                  </div>
                  <div
                    style={{
                      fontSize: 18,
                      lineHeight: 1.48,
                      color: "#E8DFF2",
                      marginBottom: 18,
                    }}
                  >
                    <StreamText
                      text={ANSWER_TEXT}
                      start={64}
                      wps={15}
                      cursorColor={AUBERGINE.accent}
                    />
                  </div>
                </div>
              ) : null}

              {/* Syntax-Highlighted Swift Code Card */}
              {frame >= 82 ? (
                <div
                  style={{
                    borderRadius: 20,
                    background: "#1B1325",
                    border: `1px solid ${AUBERGINE.border}`,
                    overflow: "hidden",
                    opacity: interpolate(codeSpring, [0, 0.5], [0, 1], clamp),
                    transform: `translateY(${(1 - codeSpring) * 20}px)`,
                  }}
                >
                  <div
                    style={{
                      padding: "10px 16px",
                      borderBottom: "1px solid rgba(255,255,255,0.08)",
                      display: "flex",
                      justifyContent: "space-between",
                      fontFamily: IOS18_MONO,
                      fontSize: 13,
                      color: AUBERGINE.sub,
                    }}
                  >
                    <span>● SWIFT</span>
                    <span>Copy</span>
                  </div>
                  <div
                    style={{
                      padding: "14px 18px",
                      fontFamily: IOS18_MONO,
                      fontSize: 15,
                      lineHeight: 1.55,
                      color: "#F5EFFA",
                    }}
                  >
                    <div>
                      <span style={{ color: "#F472B6" }}>let</span> policy ={" "}
                      <span style={{ color: "#C4B5FD" }}>GatewayCachePolicy</span>(
                    </div>
                    <div style={{ paddingLeft: 18 }}>
                      maxAge: <span style={{ color: "#38BDF8" }}>.seconds(60)</span>,
                    </div>
                    <div style={{ paddingLeft: 18 }}>
                      staleWhileRevalidate:{" "}
                      <span style={{ color: "#38BDF8" }}>.seconds(300)</span>
                    </div>
                    <div>)</div>
                  </div>
                </div>
              ) : null}
            </div>

            {/* Authentic Liquid Glass Message Composer */}
            <div
              style={{
                padding: "14px 18px",
                borderRadius: 999,
                background: "rgba(255,255,255,0.07)",
                border: `1.5px solid ${AUBERGINE.border}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 14,
              }}
            >
              <span style={{ fontSize: 22, color: AUBERGINE.sub, fontWeight: 600 }}>+</span>
              <div
                style={{
                  flex: 1,
                  fontSize: 17,
                  color: sent ? AUBERGINE.sub : AUBERGINE.ink,
                  whiteSpace: "nowrap",
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                }}
              >
                {sent ? "Message..." : typedPrompt || "Message..."}
              </div>
              <div
                style={{
                  width: 36,
                  height: 36,
                  borderRadius: 999,
                  background: sent ? "rgba(255,255,255,0.10)" : AUBERGINE.accent,
                  color: sent ? AUBERGINE.ink : "#130E1B",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  fontSize: 16,
                  fontWeight: 900,
                }}
              >
                ↑
              </div>
            </div>
          </div>
        </FitBox>
      ) : null}

      {/* Part B: Real 03-chat-rich-render.png Phone + 3 Floating Zoom Callout Cards */}
      {swapP > 0.02 ? (
        <FitBox box={L.stage} designWidth={880} designHeight={880}>
          <div
            style={{
              position: "relative",
              width: "100%",
              height: "100%",
              opacity: swapP,
              transform: `translateX(${(1 - swapP) * 90}px)`,
            }}
          >
            {/* Real Rich Render Phone on Left */}
            <div
              style={{
                position: "absolute",
                left: 16,
                top: 34 + floatY,
                transform: `scale(${0.88 + 0.12 * phoneB}) rotate(-2deg)`,
              }}
            >
              <FramedPhone
                image="iOS/1.8/03-chat-rich-render.png"
                width={392}
                finish="burgundy"
              />
            </div>

            {/* Crop 1: Mermaid Diagram */}
            <div
              style={{
                position: "absolute",
                right: 12,
                top: 48 - floatY * 0.7,
                opacity: interpolate(crop1, [0, 0.5], [0, 1], clamp),
                transform: `translateX(${(1 - crop1) * 70}px) rotate(1.6deg)`,
              }}
            >
              <RawCropCard
                image="iOS/1.8/03-chat-rich-render.png"
                cropX={38}
                cropY={340}
                cropW={1130}
                cropH={540}
                displayWidth={450}
                label="Mermaid Diagram"
                accentColor="#B783F2"
              />
            </div>

            {/* Crop 2: Benchmark Table */}
            <div
              style={{
                position: "absolute",
                right: 0,
                top: 318 + floatY * 0.5,
                opacity: interpolate(crop2, [0, 0.5], [0, 1], clamp),
                transform: `translateX(${(1 - crop2) * 80}px) rotate(-1.2deg)`,
              }}
            >
              <RawCropCard
                image="iOS/1.8/03-chat-rich-render.png"
                cropX={38}
                cropY={1020}
                cropW={1130}
                cropH={760}
                displayWidth={462}
                label="Native Tables"
                accentColor="#6E8BFF"
              />
            </div>

            {/* Crop 3: LaTeX Math Formula */}
            <div
              style={{
                position: "absolute",
                right: 26,
                top: 668 - floatY * 0.4,
                opacity: interpolate(crop3, [0, 0.5], [0, 1], clamp),
                transform: `translateY(${(1 - crop3) * 44}px) rotate(1.2deg)`,
              }}
            >
              <RawCropCard
                image="iOS/1.8/03-chat-rich-render.png"
                cropX={38}
                cropY={1915}
                cropW={1130}
                cropH={265}
                displayWidth={440}
                label="LaTeX Math"
                accentColor="#34D399"
              />
            </div>
          </div>
        </FitBox>
      ) : null}
    </BeatTransition>
  );
};
