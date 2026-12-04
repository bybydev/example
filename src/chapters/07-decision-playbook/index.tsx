import React from "react";
import {
  ArrowRight,
  Check,
  Cloud,
  GitBranch,
  Minus,
  Rocket,
  ShieldCheck,
  Sparkles,
  TrendingDown,
} from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const DecisionPlaybookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // P15 — 4-Question Beginner Flowchart (Q1–Q3)
  const c15 = clips[0];
  const r15 = clipRange(c15, chapter.startFrame, 0, 840);
  const w15 = sceneWindow(frame, r15.start, r15.end);

  const checklistCue = cueFrame(c15, "checklist", 190, chapter.startFrame);
  const prototypingCue = cueFrame(c15, "prototyping", 270, chapter.startFrame);
  const strictCue = cueFrame(c15, "strict", 480, chapter.startFrame);
  const highestCue = cueFrame(c15, "highest", 680, chapter.startFrame);

  // P16 — Q4 + The Hybrid Router Secret
  const c16 = clips[1];
  const r16 = clipRange(c16, chapter.startFrame, r15.end, 840);
  const w16 = sceneWindow(frame, r16.start, r16.end);

  const budgetCue = cueFrame(c16, "budget", 160, chapter.startFrame);
  const secretCue = cueFrame(c16, "secret", 315, chapter.startFrame);
  const routerCue = cueFrame(c16, "router", 495, chapter.startFrame);
  const taggingCue = cueFrame(c16, "tagging", 590, chapter.startFrame);
  const escalateCue = cueFrame(c16, "escalate", 760, chapter.startFrame);

  // P17 — One-Glance Mental Model Summary
  const c17 = clips[2];
  const r17 = clipRange(c17, chapter.startFrame, r16.end, 860);
  const w17 = sceneWindow(frame, r17.start, r17.end, { keepAtEnd: true });

  const mentalCue = cueFrame(c17, "mental", 120, chapter.startFrame);
  const convenienceCue = cueFrame(c17, "convenience", 250, chapter.startFrame);
  const ownershipCue = cueFrame(c17, "ownership", 430, chapter.startFrame);
  const universallyCue = cueFrame(c17, "universally", 640, chapter.startFrame);
  const toolkitCue = cueFrame(c17, "toolkit", 745, chapter.startFrame);

  // P15 animations
  const q1Active = fadeIn(frame, prototypingCue, 12);
  const q2Active = fadeIn(frame, strictCue, 12);
  const q3Active = fadeIn(frame, highestCue, 12);

  // P16 animations
  const q4Active = fadeIn(frame, budgetCue, 12);
  const routerGlow = fadeIn(frame, secretCue, 14);
  const pipesDraw = progressBetween(frame, routerCue, routerCue + 26);
  const fastStream = pulse(frame, taggingCue, 34);
  const fastStream2 = pulse(frame, taggingCue + 17, 34);
  const escalateActive = fadeIn(frame, escalateCue, 12);
  const escalatePacket = pulse(frame, escalateCue, 68);

  // P17 animations
  const mentalFade = fadeIn(frame, mentalCue, 12);
  const closedHighlight = fadeIn(frame, convenienceCue, 14);
  const openHighlight = fadeIn(frame, ownershipCue, 14);
  const balanceFade = fadeIn(frame, universallyCue, 14);
  const toolkitGlow = fadeIn(frame, toolkitCue, 14);

  const checklistRows = [
    {
      num: "Q1",
      icon: Rocket,
      question: "Still prototyping & validating whether users want it?",
      answer: "Start with a Closed API",
      detail: "Move fast · $0 upfront",
      tone: "cyan" as const,
      active: q1Active,
    },
    {
      num: "Q2",
      icon: ShieldCheck,
      question: "Strict private data that can never leave your network?",
      answer: "Self-Host Open-Weight",
      detail: "100% offline inside your firewall",
      tone: "emerald" as const,
      active: q2Active,
    },
    {
      num: "Q3",
      icon: Sparkles,
      question: "Need peak frontier reasoning on tough multi-step tasks?",
      answer: "Use a Closed Flagship",
      detail: "GPT-6.2 · Claude 5.5 · Gemini 4",
      tone: "cyan" as const,
      active: q3Active,
    },
    {
      num: "Q4",
      icon: TrendingDown,
      question: "Millions of predictable calls eating your API budget?",
      answer: "Self-Host Open-Weight",
      detail: "Coming up next →",
      tone: "amber" as const,
      active: 0.15,
    },
  ];

  return (
    <Stage chapterIndex="07" chapterTitle="How to Choose & The Hybrid Router" tone="emerald">
      {/* P15 SFX */}
      <Sfx name="slide" from={checklistCue} durationInFrames={26} volume={0.25} />
      <Sfx name="pop-in" from={prototypingCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={strictCue} volume={0.32} />
      <Sfx name="chime-positive" from={highestCue} durationInFrames={36} volume={0.28} />

      {/* P16 SFX */}
      <Sfx name="cash-chime" from={budgetCue} durationInFrames={36} volume={0.28} />
      <Sfx name="swish" from={secretCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={routerCue} volume={0.32} />
      <Sfx name="data-blip" from={taggingCue} volume={0.3} />
      <Sfx name="chime-positive" from={escalateCue} durationInFrames={38} volume={0.3} />

      {/* P17 SFX */}
      <Sfx name="pop-in" from={mentalCue} volume={0.28} />
      <Sfx name="click-subtle" from={convenienceCue} volume={0.28} />
      <Sfx name="click-subtle" from={ownershipCue} volume={0.28} />
      <Sfx name="swish" from={universallyCue} volume={0.26} />
      <Sfx name="chime-positive" from={toolkitCue} durationInFrames={42} volume={0.3} />

      {/* BEAT 1 (P15): 4-Question Decision Flowchart — No SectionTitle */}
      <SceneBeat window={w15}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 22,
            paddingTop: 12,
            paddingBottom: 12,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="emerald" size="lg">
              THE 4-QUESTION BEGINNER CHECKLIST
            </Pill>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textSecondary }}>
              ANSWER YES → FOLLOW THE ARROW
            </span>
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: 22, flex: 1, justifyContent: "center" }}>
            {checklistRows.map((row) => {
              const Icon = row.icon;
              const t = TONE_STYLES[row.tone];
              const isLit = row.active > 0.3;
              return (
                <div
                  key={row.num}
                  style={{
                    display: "grid",
                    gridTemplateColumns: "1.25fr 140px 0.85fr",
                    alignItems: "center",
                    gap: 18,
                    opacity: 0.38 + row.active * 0.62,
                  }}
                >
                  {/* Question Stem */}
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 20,
                      padding: "24px 28px",
                      borderRadius: 22,
                      backgroundColor: isLit ? TOKENS.colors.surface : "rgba(28, 40, 66, 0.45)",
                      border: `2px solid ${isLit ? t.border : TOKENS.colors.border}`,
                    }}
                  >
                    <div
                      style={{
                        width: 56,
                        height: 56,
                        borderRadius: 16,
                        backgroundColor: t.bg,
                        border: `1.5px solid ${t.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 22,
                        fontWeight: 800,
                        color: t.main,
                        flexShrink: 0,
                      }}
                    >
                      {row.num}
                    </div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 27,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                        lineHeight: 1.25,
                      }}
                    >
                      {row.question}
                    </div>
                  </div>

                  {/* YES Arrow */}
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 6,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      color: isLit ? t.main : TOKENS.colors.textMuted,
                    }}
                  >
                    <span>YES</span>
                    <ArrowRight size={28} strokeWidth={2.8} />
                  </div>

                  {/* Recommendation Pill */}
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 16,
                      padding: "22px 26px",
                      borderRadius: 22,
                      backgroundColor: isLit ? t.bg : "rgba(255,255,255,0.03)",
                      border: `2px solid ${isLit ? t.main : TOKENS.colors.border}`,
                      boxShadow: isLit ? `0 0 32px ${t.glow}` : "none",
                    }}
                  >
                    <Icon size={30} color={t.main} strokeWidth={2.4} />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 25,
                          fontWeight: 800,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {row.answer}
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          color: t.main,
                          marginTop: 4,
                        }}
                      >
                        {row.detail}
                      </div>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P16): Q4 Ribbon + The Hybrid Smart Router SVG — No SectionTitle */}
      <SceneBeat window={w16}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 20,
          }}
        >
          {/* Top Q4 Completion Ribbon */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              padding: "18px 28px",
              borderRadius: 20,
              backgroundColor: TONE_STYLES.emerald.bg,
              border: `2px solid ${
                q4Active > 0.2 ? TOKENS.colors.accentEmerald : TOKENS.colors.border
              }`,
              opacity: 0.45 + q4Active * 0.55,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
              <Pill tone="emerald" size="sm">
                Q4
              </Pill>
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 700 }}>
                Millions of predictable calls eating your API budget?
              </span>
            </div>
            <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
              <ArrowRight size={24} color={TOKENS.colors.accentEmerald} />
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 20,
                  fontWeight: 800,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                SELF-HOST OPEN-WEIGHT ✓
              </span>
            </div>
          </div>

          {/* Centerpiece: Hybrid Smart Router Diagram */}
          <div style={{ flex: 1, display: "flex", flexDirection: "column", justifyContent: "center" }}>
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 12 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <GitBranch size={30} color={TOKENS.colors.accentWarm} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 38,
                    fontWeight: 800,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  The Pro Secret: Hybrid Smart Router
                </span>
              </div>
              <Pill tone="amber" size="md" style={{ opacity: 0.35 + routerGlow * 0.65 }}>
                NOT ALL OR NOTHING
              </Pill>
            </div>

            <svg width="1760" height="530" viewBox="0 0 1760 530" style={{ width: "100%", height: 530 }}>
              {/* App -> Router */}
              <SvgLink x1={270} y1={265} x2={520} y2={265} progress={1} tone="amber" strokeWidth={5} arrow />

              {/* Router -> 90% Open-Weight Branch (Top) */}
              <SvgLink x1={770} y1={230} x2={1140} y2={135} progress={pipesDraw} tone="emerald" strokeWidth={7} arrow />
              {pipesDraw > 0.7 ? (
                <>
                  <SvgPacket x1={770} y1={230} x2={1140} y2={135} progress={fastStream} tone="emerald" radius={10} />
                  <SvgPacket x1={770} y1={230} x2={1140} y2={135} progress={fastStream2} tone="emerald" radius={9} />
                </>
              ) : null}

              {/* Router -> 10% Closed Flagship Branch (Bottom) */}
              <SvgLink
                x1={770}
                y1={300}
                x2={1140}
                y2={395}
                progress={pipesDraw}
                tone="cyan"
                strokeWidth={4}
                arrow
              />
              {escalateActive > 0.2 ? (
                <SvgPacket
                  x1={770}
                  y1={300}
                  x2={1140}
                  y2={395}
                  progress={escalatePacket}
                  tone="cyan"
                  radius={10}
                  label="HARD 10%"
                />
              ) : null}

              {/* App Node */}
              <rect x="20" y="200" width="250" height="130" rx="22" fill={TOKENS.colors.surface} stroke={TOKENS.colors.borderStrong} strokeWidth="2" />
              <text x="145" y="256" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="28" fontWeight="700">Your App</text>
              <text x="145" y="294" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="16">100% of Prompts</text>

              {/* Smart Router Node */}
              <rect
                x="520"
                y="185"
                width="250"
                height="160"
                rx="28"
                fill={routerGlow > 0.2 ? TONE_STYLES.amber.bg : TOKENS.colors.surface}
                stroke={routerGlow > 0.2 ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong}
                strokeWidth="3"
              />
              <text x="645" y="252" textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.display} fontSize="30" fontWeight="800">
                Smart Router
              </text>
              <text x="645" y="292" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="16">
                Difficulty &amp; PII Check
              </text>

              {/* Branch Labels */}
              <text x="955" y="138" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="22" fontWeight="800" opacity={pipesDraw}>
                90% TRAFFIC
              </text>
              <text x="955" y="422" textAnchor="middle" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize="22" fontWeight="800" opacity={pipesDraw}>
                10% ESCALATED
              </text>

              {/* Top Target: Open-Weight Pool */}
              <rect x="1140" y="34" width="590" height="202" rx="26" fill={TONE_STYLES.emerald.bg} stroke={TOKENS.colors.accentEmerald} strokeWidth="2.5" />
              <text x="1180" y="92" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="17" fontWeight="800">
                FAST &amp; CHEAP OPEN-WEIGHT POOL
              </text>
              <text x="1180" y="140" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="32" fontWeight="800">
                Gemma 4 · Qwen 3.8 · DeepSeek
              </text>
              <text x="1180" y="190" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.sans} fontSize="22">
                Tagging · Summarizing · Local Privacy Filtering
              </text>

              {/* Bottom Target: Closed Frontier API */}
              <rect
                x="1140"
                y="294"
                width="590"
                height="202"
                rx="26"
                fill={TONE_STYLES.cyan.bg}
                stroke={TOKENS.colors.accent}
                strokeWidth="2.5"
                opacity={0.45 + escalateActive * 0.55}
              />
              <text x="1180" y="352" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize="17" fontWeight="800">
                FRONTIER CLOSED CLOUD API
              </text>
              <text x="1180" y="400" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="32" fontWeight="800">
                GPT-6.2 · Claude 5.5 · Gemini 4
              </text>
              <text x="1180" y="450" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.sans} fontSize="22">
                Deep Reasoning · Complex Multi-Step Agents
              </text>
            </svg>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3 (P17): One-Glance Mental Model — Single-Line Title Only */}
      <SceneBeat window={w17}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            paddingTop: 6,
            paddingBottom: 10,
          }}
        >
          <SectionTitle
            title="Two Tools in the Same Builder Toolkit"
            align="center"
            tone="emerald"
            style={{ marginBottom: 14 }}
          />

          <div
            style={{
              flex: 1,
              display: "grid",
              gridTemplateColumns: "1fr 1fr",
              gap: 40,
              alignItems: "stretch",
              padding: "10px 0 22px",
            }}
          >
            {/* Left: Closed-Source Summary */}
            <div style={slideUpStyle(frame, fps, r17.start + 6, 16)}>
              <div
                style={{
                  height: "100%",
                  padding: "32px 36px",
                  borderRadius: 28,
                  backgroundColor: `rgba(28, 40, 66, ${0.55 + closedHighlight * 0.32})`,
                  border: `2px solid rgba(56, 189, 248, ${0.28 + closedHighlight * 0.55})`,
                  boxShadow:
                    closedHighlight > 0.2 ? `0 0 36px ${TOKENS.colors.accentGlow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <Cloud size={30} color={TOKENS.colors.accent} />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800 }}>
                      Closed-Source
                    </span>
                  </div>
                  <div style={{ display: "flex", gap: 12 }}>
                    <BrandLogo name="openai" size={30} />
                    <BrandLogo name="claude" size={30} />
                    <BrandLogo name="gemini" size={30} />
                  </div>
                </div>

                <div style={{ display: "flex", flexDirection: "column", gap: 18, marginTop: 22 }}>
                  {[
                    { good: true, text: "Peak frontier reasoning & coding quality" },
                    { good: true, text: "2-minute API setup with bundled tools" },
                    { good: false, text: "Ongoing per-token bills as volume climbs" },
                    { good: false, text: "External dependency & model deprecations" },
                  ].map((item) => (
                    <div
                      key={item.text}
                      style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 23 }}
                    >
                      {item.good ? (
                        <Check size={26} color={TOKENS.colors.accent} strokeWidth={3} />
                      ) : (
                        <Minus size={26} color={TOKENS.colors.accentRose} strokeWidth={3} />
                      )}
                      <span
                        style={{
                          color: item.good ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary,
                          fontWeight: item.good ? 600 : 500,
                        }}
                      >
                        {item.text}
                      </span>
                    </div>
                  ))}
                </div>

                <div style={{ marginTop: 24 }}>
                  <Pill tone="cyan" size="md">
                    OPTIMIZE FOR: SPEED TO SHIP &amp; PEAK IQ
                  </Pill>
                </div>
              </div>
            </div>

            {/* Right: Open-Weight Summary */}
            <div style={slideUpStyle(frame, fps, r17.start + 12, 16)}>
              <div
                style={{
                  height: "100%",
                  padding: "32px 36px",
                  borderRadius: 28,
                  backgroundColor: `rgba(28, 40, 66, ${0.55 + openHighlight * 0.32})`,
                  border: `2px solid rgba(52, 211, 153, ${0.28 + openHighlight * 0.55})`,
                  boxShadow:
                    openHighlight > 0.2 ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <ShieldCheck size={30} color={TOKENS.colors.accentEmerald} />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 800 }}>
                      Open-Weight
                    </span>
                  </div>
                  <div style={{ display: "flex", gap: 10 }}>
                    <BrandLogo name="deepseek" size={28} />
                    <BrandLogo name="qwen" size={28} />
                    <BrandLogo name="meta" size={28} />
                    <BrandLogo name="deepmind" size={28} />
                    <BrandLogo name="mistral" size={28} />
                  </div>
                </div>

                <div style={{ display: "flex", flexDirection: "column", gap: 18, marginTop: 22 }}>
                  {[
                    { good: true, text: "Full ownership, offline privacy & LoRA tuning" },
                    { good: true, text: "Massive cost savings at steady high volume" },
                    { good: false, text: "You manage GPUs, quantization & serving" },
                    { good: false, text: "Extra setup compared to a 5-line API call" },
                  ].map((item) => (
                    <div
                      key={item.text}
                      style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 23 }}
                    >
                      {item.good ? (
                        <Check size={26} color={TOKENS.colors.accentEmerald} strokeWidth={3} />
                      ) : (
                        <Minus size={26} color={TOKENS.colors.accentWarm} strokeWidth={3} />
                      )}
                      <span
                        style={{
                          color: item.good ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary,
                          fontWeight: item.good ? 600 : 500,
                        }}
                      >
                        {item.text}
                      </span>
                    </div>
                  ))}
                </div>

                <div style={{ marginTop: 24 }}>
                  <Pill tone="emerald" size="md">
                    OPTIMIZE FOR: OWNERSHIP, PRIVACY &amp; SCALE
                  </Pill>
                </div>
              </div>
            </div>
          </div>

          {/* Bottom Unified Bridge Pill */}
          <div
            style={{
              display: "flex",
              justifyContent: "center",
              opacity: 0.3 + Math.max(mentalFade * 0.4, balanceFade * 0.7, toolkitGlow) * 0.7,
            }}
          >
            <div
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 18,
                padding: "16px 38px",
                borderRadius: 999,
                background:
                  "linear-gradient(90deg, rgba(56, 189, 248, 0.16) 0%, rgba(52, 211, 153, 0.18) 100%)",
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                boxShadow:
                  toolkitGlow > 0.2 ? `0 0 38px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              }}
            >
              <BrandChip name="ollama" label="Local" size={20} tone="emerald" />
              <span
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 28,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                }}
              >
                Build Faster Today · Scale Smarter Tomorrow
              </span>
              <BrandChip name="openai" label="Cloud" size={20} tone="cyan" />
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
