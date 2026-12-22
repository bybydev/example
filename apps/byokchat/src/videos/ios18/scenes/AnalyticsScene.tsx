import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { clamp, countUp, easeOut } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  KineticCopyBlock,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO } from "../theme";

const DAILY_BARS = [0.5, 0.44, 0.16, 0.25, 0.48, 0.72, 0.48, 0.36, 0.72, 1.0];

const MODEL_SHARES = [
  { name: "Claude Opus 5.5", share: 25.2, color: "#B783F2", cost: "$4.18" },
  { name: "Claude Sonnet 5.5", share: 22.8, color: "#34D399", cost: "$3.78" },
  { name: "Gemini 4 Pro", share: 19.4, color: "#6E8BFF", cost: "$3.21" },
  { name: "GPT-6.3 Astra", share: 18.0, color: "#F59E0B", cost: "$2.98" },
  { name: "DeepSeek V4", share: 14.6, color: "#FB7185", cost: "$2.41" },
] as const;

/**
 * Scene 6 (1065-1275f, 7.0s):
 * Faithful recreated Aubergine Analytics Dashboard (KPI counters, 30D range, wave spend bars,
 * Model Share breakdown) paired with real 09-analytics.png Burgundy iPhone.
 */
export const AnalyticsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const spend = countUp(frame, 14, 48, 16.56);
  const tokens = countUp(frame, 18, 48, 1.22);
  const requests = Math.round(countUp(frame, 22, 42, 47));
  const reliability = Math.round(countUp(frame, 26, 40, 100));

  const phoneP = spring({
    frame: frame - 12,
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.85 },
  });
  const shareBarP = interpolate(frame, [66, 98], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const floatY = Math.sin((frame / 30) * 1.9) * 6;

  return (
    <BeatTransition duration={210} enter="whip-up" exit="whip-left">
      <SfxCue name="riser-short" at={4} volume={0.22} />
      <SfxCue name="pop-in" at={14} volume={0.26} />
      <SfxCue name="scale-up" at={44} volume={0.28} />
      <SfxCue name="chime-positive" at={84} volume={0.3} />

      <KineticCopyBlock
        eyebrow="On-Device Analytics"
        headlineLines={["Know your spend,", "down to the token."]}
        highlightLine={1}
        subtitle="Track cost, tokens, prompt cache hits, TTFT speed, and model share — computed locally."
        chips={["Live Cost", "Prompt Cache", "TTFT Speed", "Model Share"]}
        accent="#34D399"
        secondaryAccent="#B783F2"
      />

      <FitBox box={L.stage} designWidth={900} designHeight={860}>
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            fontFamily: IOS18_FONT,
          }}
        >
          {/* Recreated Faithful Aubergine Analytics Dashboard Card */}
          <div
            style={{
              position: "absolute",
              left: 6,
              top: 36,
              width: 484,
              borderRadius: 34,
              background: `linear-gradient(170deg, ${AUBERGINE.gradientStart} 0%, ${AUBERGINE.bg} 55%, ${AUBERGINE.gradientEnd} 100%)`,
              border: `2px solid ${AUBERGINE.border}`,
              boxShadow: "0 30px 76px rgba(0,0,0,0.58)",
              padding: 24,
              boxSizing: "border-box",
              display: "flex",
              flexDirection: "column",
              gap: 16,
            }}
          >
            {/* Segmented Range Control */}
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                padding: 5,
                borderRadius: 999,
                background: "rgba(0,0,0,0.32)",
                border: `1px solid ${AUBERGINE.border}`,
              }}
            >
              {["Today", "7D", "30D", "Month", "All"].map((tab) => {
                const active = tab === "30D";
                return (
                  <div
                    key={tab}
                    style={{
                      flex: 1,
                      textAlign: "center",
                      padding: "7px 0",
                      borderRadius: 999,
                      fontSize: 14,
                      fontWeight: 700,
                      background: active ? AUBERGINE.elevated : "transparent",
                      color: active ? AUBERGINE.ink : AUBERGINE.sub,
                      boxShadow: active
                        ? "0 4px 12px rgba(0,0,0,0.3)"
                        : undefined,
                    }}
                  >
                    {tab}
                  </div>
                );
              })}
            </div>

            {/* 2x2 KPI Grid */}
            <div
              style={{
                display: "grid",
                gridTemplateColumns: "1fr 1fr",
                gap: 12,
              }}
            >
              {[
                {
                  label: "SPEND",
                  value: `$${spend.toFixed(2)}`,
                  sub: "55.2% of $30 mo budget",
                  color: "#B783F2",
                },
                {
                  label: "TOKENS",
                  value: `${tokens.toFixed(2)}M`,
                  sub: "1.06M in · 153K out",
                  color: "#6E8BFF",
                },
                {
                  label: "REQUESTS",
                  value: String(requests),
                  sub: "15 chats · 9 tools",
                  color: "#38BDF8",
                },
                {
                  label: "RELIABILITY",
                  value: `${reliability}%`,
                  sub: "760 ms TTFT · 89 tok/s",
                  color: "#34D399",
                },
              ].map((kpi) => (
                <div
                  key={kpi.label}
                  style={{
                    padding: "14px 16px",
                    borderRadius: 20,
                    background: "rgba(33, 26, 41, 0.86)",
                    border: `1px solid ${AUBERGINE.border}`,
                  }}
                >
                  <div
                    style={{
                      fontFamily: IOS18_MONO,
                      fontSize: 12,
                      fontWeight: 700,
                      letterSpacing: 1,
                      color: kpi.color,
                    }}
                  >
                    {kpi.label}
                  </div>
                  <div
                    style={{
                      marginTop: 4,
                      fontSize: 30,
                      fontWeight: 900,
                      color: AUBERGINE.ink,
                      letterSpacing: -1,
                    }}
                  >
                    {kpi.value}
                  </div>
                  <div
                    style={{
                      marginTop: 3,
                      fontSize: 12,
                      color: AUBERGINE.sub,
                    }}
                  >
                    {kpi.sub}
                  </div>
                </div>
              ))}
            </div>

            {/* Daily Spend Bar Chart */}
            <div
              style={{
                padding: "16px 18px",
                borderRadius: 22,
                background: "rgba(33, 26, 41, 0.86)",
                border: `1px solid ${AUBERGINE.border}`,
              }}
            >
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  marginBottom: 14,
                }}
              >
                <span
                  style={{
                    fontSize: 16,
                    fontWeight: 700,
                    color: AUBERGINE.ink,
                  }}
                >
                  Activity · By day
                </span>
                <span
                  style={{
                    fontFamily: IOS18_MONO,
                    fontSize: 12,
                    color: AUBERGINE.sub,
                  }}
                >
                  Peak $3.36
                </span>
              </div>
              <div
                style={{
                  height: 124,
                  display: "flex",
                  alignItems: "flex-end",
                  justifyContent: "space-between",
                  gap: 10,
                  paddingTop: 10,
                }}
              >
                {DAILY_BARS.map((val, i) => {
                  const barP = spring({
                    frame: frame - (32 + i * 3),
                    fps,
                    config: { damping: 14, stiffness: 170, mass: 0.7 },
                  });
                  return (
                    <div
                      key={i}
                      style={{
                        flex: 1,
                        height: `${Math.max(8, val * 100 * barP)}%`,
                        borderRadius: "8px 8px 3px 3px",
                        background:
                          i === DAILY_BARS.length - 1
                            ? "linear-gradient(180deg, #D8B4FE, #B783F2)"
                            : "linear-gradient(180deg, #B783F2, #7C3AED)",
                        boxShadow:
                          i === DAILY_BARS.length - 1
                            ? "0 0 18px rgba(183,131,242,0.55)"
                            : undefined,
                      }}
                    />
                  );
                })}
              </div>
            </div>

            {/* Model Share Segmented Bar */}
            <div
              style={{
                padding: "14px 18px",
                borderRadius: 22,
                background: "rgba(33, 26, 41, 0.86)",
                border: `1px solid ${AUBERGINE.border}`,
              }}
            >
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  marginBottom: 10,
                  fontSize: 15,
                  fontWeight: 700,
                  color: AUBERGINE.ink,
                }}
              >
                <span>Model Share</span>
                <span style={{ color: AUBERGINE.accent }}>Prompt Cache On</span>
              </div>
              <div
                style={{
                  height: 12,
                  borderRadius: 999,
                  overflow: "hidden",
                  display: "flex",
                  gap: 3,
                  background: "rgba(255,255,255,0.06)",
                }}
              >
                {MODEL_SHARES.map((m) => (
                  <div
                    key={m.name}
                    style={{
                      width: `${m.share * shareBarP}%`,
                      height: "100%",
                      background: m.color,
                      borderRadius: 999,
                    }}
                  />
                ))}
              </div>
            </div>
          </div>

          {/* Real 09-analytics.png Burgundy Phone on Right */}
          <div
            style={{
              position: "absolute",
              right: 8,
              top: 34 + floatY,
              opacity: interpolate(phoneP, [0, 0.5], [0, 1], clamp),
              transform: `translateX(${(1 - phoneP) * 90}px) rotate(2.2deg)`,
            }}
          >
            <FramedPhone
              image="iOS/1.8/09-analytics.png"
              width={384}
              finish="burgundy"
              glowColor="rgba(52, 211, 153, 0.34)"
            />
          </div>
        </div>
      </FitBox>
    </BeatTransition>
  );
};
