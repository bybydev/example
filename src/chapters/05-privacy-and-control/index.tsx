import React from "react";
import {
  AlertTriangle,
  Building2,
  CheckCircle2,
  Cloud,
  HardDrive,
  HeartPulse,
  Lock,
  Scale,
  ShieldCheck,
  Sliders,
  Sparkles,
  Wrench,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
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
  springAt,
  stagger,
} from "../../ui/motion";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const PrivacyAndControlChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // P10 — Data Perimeter Divide
  const c10 = clips[0];
  const r10 = clipRange(c10, chapter.startFrame, 0, 860);
  const w10 = sceneWindow(frame, r10.start, r10.end);

  const divideCue = cueFrame(c10, "divide", 90, chapter.startFrame);
  const leavesCue = cueFrame(c10, "leaves", 210, chapter.startFrame);
  const hospitalsCue = cueFrame(c10, "hospitals", 510, chapter.startFrame);
  const offlineCue = cueFrame(c10, "offline", 740, chapter.startFrame);
  const perimeterCue = cueFrame(c10, "perimeter", 815, chapter.startFrame);

  // P11 — Customization & Fine-Tuning with LoRA
  const c11 = clips[1];
  const r11 = clipRange(c11, chapter.startFrame, r10.end, 790);
  const w11 = sceneWindow(frame, r11.start, r11.end);

  const customizationCue = cueFrame(c11, "customization", 80, chapter.startFrame);
  const steerCue = cueFrame(c11, "steer", 220, chapter.startFrame);
  const adaptersCue = cueFrame(c11, "adapters", 480, chapter.startFrame);
  const filtersCue = cueFrame(c11, "filters", 560, chapter.startFrame);
  const tenantCue = cueFrame(c11, "tenant", 700, chapter.startFrame);

  // P12 — Vendor Lock-In & Deprecation
  const c12 = clips[2];
  const r12 = clipRange(c12, chapter.startFrame, r11.end, 860);
  const w12 = sceneWindow(frame, r12.start, r12.end, { keepAtEnd: true });

  const hurtsCue = cueFrame(c12, "hurts", 130, chapter.startFrame);
  const retireCue = cueFrame(c12, "retire", 310, chapter.startFrame);
  const scrambleCue = cueFrame(c12, "scramble", 490, chapter.startFrame);
  const snapshotCue = cueFrame(c12, "snapshot", 650, chapter.startFrame);
  const deprecateCue = cueFrame(c12, "deprecate", 790, chapter.startFrame);

  // P10 progress
  const firewallDraw = progressBetween(frame, divideCue, divideCue + 24);
  const cloudLeakPacket = pulse(frame, leavesCue, 68);
  const regulatedFade = fadeIn(frame, hospitalsCue, 14);
  const shieldSnap = springAt(frame, fps, offlineCue, { damping: 14, stiffness: 170 });
  const localLoopPacket = pulse(frame, offlineCue, 46);
  const perimeterGlow = fadeIn(frame, perimeterCue, 12);

  // P11 progress
  const customFade = fadeIn(frame, customizationCue, 12);
  const steerFade = fadeIn(frame, steerCue, 12);
  const loraSnap = springAt(frame, fps, adaptersCue, { damping: 14, stiffness: 170 });
  const filtersSnap = springAt(frame, fps, filtersCue, { damping: 14, stiffness: 170 });
  const tenantFade = fadeIn(frame, tenantCue, 14);

  // P12 progress
  const lockInFade = fadeIn(frame, hurtsCue, 12);
  const retireFade = fadeIn(frame, retireCue, 12);
  const scrambleFade = fadeIn(frame, scrambleCue, 12);
  const snapshotSnap = springAt(frame, fps, snapshotCue, { damping: 14, stiffness: 170 });
  const deprecateFade = fadeIn(frame, deprecateCue, 14);

  return (
    <Stage chapterIndex="05" chapterTitle="Privacy, Customization & Lock-In" tone="emerald">
      {/* P10 SFX */}
      <Sfx name="slide" from={divideCue} durationInFrames={28} volume={0.26} />
      <Sfx name="data-blip" from={leavesCue} volume={0.28} />
      <Sfx name="pop-in" from={hospitalsCue} volume={0.3} />
      <Sfx name="power-up" from={offlineCue} durationInFrames={54} volume={0.22} />
      <Sfx name="success-ding" from={perimeterCue} durationInFrames={36} volume={0.3} />

      {/* P11 SFX */}
      <Sfx name="pop-in" from={customizationCue} volume={0.3} />
      <Sfx name="click-subtle" from={steerCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={adaptersCue} volume={0.32} />
      <Sfx name="toggle-on" from={filtersCue} durationInFrames={36} volume={0.28} />
      <Sfx name="chime-positive" from={tenantCue} durationInFrames={38} volume={0.28} />

      {/* P12 SFX */}
      <Sfx name="thud-low" from={hurtsCue} volume={0.34} />
      <Sfx name="error-buzz" from={retireCue} volume={0.28} />
      <Sfx name="glitch-short" from={scrambleCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={snapshotCue} volume={0.32} />
      <Sfx name="success-ding" from={deprecateCue} durationInFrames={36} volume={0.3} />

      {/* BEAT 1 (P10): Network Firewall Perimeter SVG — No SectionTitle */}
      <SceneBeat window={w10}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 20,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="emerald" size="md">
              <ShieldCheck size={20} />
              YOUR PRIVATE NETWORK / VPC
            </Pill>
            <Pill tone="cyan" size="md">
              <Cloud size={20} />
              EXTERNAL PROVIDER CLOUD
            </Pill>
          </div>

          <svg width="1760" height="680" viewBox="0 0 1760 680" style={{ width: "100%", height: 680 }}>
            {/* Center Vertical Security Firewall */}
            <line
              x1="980"
              y1="20"
              x2="980"
              y2={20 + firewallDraw * 640}
              stroke={TOKENS.colors.accentWarm}
              strokeWidth="4"
              strokeDasharray="14 10"
              opacity={0.75}
            />
            <rect
              x="874"
              y="16"
              width="212"
              height="38"
              rx="19"
              fill={TOKENS.colors.surfaceElevated}
              stroke={TOKENS.colors.accentWarm}
              strokeWidth="2"
            />
            <text
              x="980"
              y="41"
              textAnchor="middle"
              fill={TOKENS.colors.accentWarm}
              fontFamily={TOKENS.fonts.mono}
              fontSize="15"
              fontWeight="800"
            >
              SECURITY PERIMETER
            </text>

            {/* TOP FLOW: Closed API crosses firewall */}
            <g>
              <rect
                x="60"
                y="108"
                width="260"
                height="120"
                rx="22"
                fill={TOKENS.colors.surface}
                stroke={TONE_STYLES.cyan.border}
                strokeWidth="2"
              />
              <text x="190" y="160" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="26" fontWeight="700">
                Your App
              </text>
              <text x="190" y="194" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="15">
                Sensitive Prompt
              </text>

              <SvgLink x1={320} y1={168} x2={1220} y2={168} progress={1} tone="cyan" strokeWidth={4} arrow />
              <SvgPacket x1={320} y1={168} x2={1220} y2={168} progress={cloudLeakPacket} tone="cyan" radius={10} label="PROMPT LEAVES" />

              <rect
                x="1220"
                y="96"
                width="480"
                height="144"
                rx="24"
                fill={TONE_STYLES.cyan.bg}
                stroke={TOKENS.colors.accent}
                strokeWidth="2.5"
              />
              <text x="1460" y="152" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="28" fontWeight="700">
                Closed Cloud API Servers
              </text>
              <text x="1460" y="190" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="16">
                Zero-training enterprise ToS OK for most apps
              </text>
            </g>

            {/* BOTTOM FLOW: Sealed Emerald Offline Shield */}
            <g>
              <rect
                x="34"
                y="340"
                width="892"
                height="286"
                rx="30"
                fill={`rgba(52, 211, 153, ${0.04 + shieldSnap * 0.1})`}
                stroke={TOKENS.colors.accentEmerald}
                strokeWidth={shieldSnap > 0.2 ? 3.5 : 1.5}
                opacity={0.45 + shieldSnap * 0.55}
              />
              <text
                x="72"
                y="390"
                fill={TOKENS.colors.accentEmerald}
                fontFamily={TOKENS.fonts.mono}
                fontSize="19"
                fontWeight="800"
              >
                🛡️ AIR-GAPPED / OFFLINE OPEN-WEIGHT PERIMETER
              </text>

              <rect x="76" y="434" width="240" height="122" rx="20" fill={TOKENS.colors.surfaceElevated} stroke={TONE_STYLES.emerald.border} strokeWidth="2" />
              <text x="196" y="488" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="26" fontWeight="700">Your App</text>
              <text x="196" y="522" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="15">Local / Private VPC</text>

              <SvgLink x1={316} y1={478} x2={526} y2={478} progress={1} tone="emerald" strokeWidth={4} arrow />
              <SvgLink x1={526} y1={514} x2={316} y2={514} progress={1} tone="emerald" strokeWidth={4} arrow />

              {shieldSnap > 0.2 ? (
                <>
                  <SvgPacket x1={316} y1={478} x2={526} y2={478} progress={localLoopPacket} tone="emerald" radius={8} />
                  <SvgPacket x1={526} y1={514} x2={316} y2={514} progress={(localLoopPacket + 0.5) % 1} tone="emerald" radius={8} />
                </>
              ) : null}

              <rect x="526" y="434" width="356" height="122" rx="20" fill={TONE_STYLES.emerald.bg} stroke={TOKENS.colors.accentEmerald} strokeWidth="2.5" />
              <text x="704" y="486" textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="26" fontWeight="800">
                Self-Hosted Open Weights
              </text>
              <text x="704" y="522" textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize="16" fontWeight="700">
                Llama 4 · Qwen 3.8 · Mistral · Gemma 4
              </text>
            </g>

            {/* Right-Bottom Regulated Industries Callout */}
            <g opacity={0.25 + regulatedFade * 0.75}>
              <rect
                x="1050"
                y="372"
                width="650"
                height="226"
                rx="24"
                fill="rgba(28, 40, 66, 0.72)"
                stroke={TONE_STYLES.rose.border}
                strokeWidth="2"
              />
              <text x="1090" y="424" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize="18" fontWeight="800">
                HIGH-COMPLIANCE DEALBREAKERS
              </text>
              <text x="1090" y="476" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize="28" fontWeight="700">
                Healthcare · Banking · Legal · Air-Gapped
              </text>
              <text x="1090" y="526" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.sans} fontSize="22">
                When records legally cannot cross your firewall,
              </text>
              <text x="1090" y="558" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.sans} fontSize="22" fontWeight="700">
                open-weight keeps 100% of tokens inside.
              </text>
            </g>
          </svg>

          {/* Bottom Status Strip */}
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <div style={{ display: "flex", gap: 16, opacity: 0.3 + regulatedFade * 0.7 }}>
              <Pill tone="rose" size="sm">
                <HeartPulse size={17} /> Hospitals
              </Pill>
              <Pill tone="rose" size="sm">
                <Building2 size={17} /> Banks
              </Pill>
              <Pill tone="rose" size="sm">
                <Scale size={17} /> Legal Teams
              </Pill>
            </div>
            <Pill
              tone="emerald"
              size="lg"
              style={{
                opacity: 0.3 + perimeterGlow * 0.7,
                boxShadow:
                  perimeterGlow > 0.3 ? `0 0 28px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              }}
            >
              0 BYTES LEAVE YOUR PERIMETER · WORKS 100% OFFLINE
            </Pill>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 2 (P11): Black Box vs Modular Open-Weight LoRA Plug-Ins — No SectionTitle */}
      <SceneBeat window={w11}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 24,
          }}
        >
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "0.92fr 1.08fr",
              gap: 44,
              flex: 1,
              alignItems: "center",
            }}
          >
            {/* LEFT: Sealed Black Box */}
            <div
              style={{
                padding: "36px 38px",
                borderRadius: 28,
                backgroundColor: "rgba(28, 40, 66, 0.56)",
                border: `2px solid ${TONE_STYLES.cyan.border}`,
                display: "flex",
                flexDirection: "column",
                gap: 28,
                height: "100%",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="cyan" size="md">
                  CLOSED-SOURCE: STEER FROM OUTSIDE
                </Pill>
                <Lock size={26} color={TOKENS.colors.accent} />
              </div>

              {/* External Knobs -> Sealed Black Box */}
              <div style={{ display: "flex", flexDirection: "column", gap: 18, alignItems: "center" }}>
                <div
                  style={{
                    display: "flex",
                    gap: 14,
                    opacity: 0.45 + steerFade * 0.55,
                  }}
                >
                  <Pill tone="neutral" size="sm">
                    System Prompt
                  </Pill>
                  <Pill tone="neutral" size="sm">
                    Tool Schemas
                  </Pill>
                  <Pill tone="neutral" size="sm">
                    Hosted Tuning
                  </Pill>
                </div>

                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 28,
                    color: TOKENS.colors.accent,
                    opacity: steerFade,
                  }}
                >
                  ↓ &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; ↓ &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; ↓
                </div>

                <div
                  style={{
                    width: "100%",
                    height: 220,
                    borderRadius: 24,
                    backgroundColor: "#0B1120",
                    border: `2.5px solid ${TOKENS.colors.borderStrong}`,
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  <Lock size={44} color={TOKENS.colors.textMuted} />
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 34,
                      fontWeight: 800,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    SEALED BLACK BOX
                  </div>
                  <div style={{ display: "flex", gap: 14 }}>
                    <BrandLogo name="openai" size={26} />
                    <BrandLogo name="claude" size={26} />
                    <BrandLogo name="gemini" size={26} />
                  </div>
                </div>
              </div>

              <div
                style={{
                  textAlign: "center",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 19,
                  color: TOKENS.colors.textSecondary,
                  opacity: 0.4 + tenantFade * 0.6,
                }}
              >
                Role: <strong style={{ color: TOKENS.colors.accentWarm }}>Tenant</strong> following provider rules
              </div>
            </div>

            {/* RIGHT: Open-Weight Modular Core */}
            <div
              style={{
                padding: "36px 38px",
                borderRadius: 28,
                backgroundColor: `rgba(28, 40, 66, ${0.58 + customFade * 0.3})`,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                boxShadow:
                  loraSnap > 0.2 ? `0 0 44px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 24,
                height: "100%",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="emerald" size="md">
                  OPEN-WEIGHT: MODIFY THE CORE
                </Pill>
                <div style={{ display: "flex", gap: 10 }}>
                  <BrandChip name="qwen" label="Qwen 3.8" size={18} tone="emerald" />
                  <BrandChip name="meta" label="Llama 4" size={18} tone="emerald" />
                </div>
              </div>

              {/* Base Weights Core */}
              <div
                style={{
                  padding: "26px 30px",
                  borderRadius: 22,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2.5px solid ${TOKENS.colors.accentEmerald}`,
                  textAlign: "center",
                }}
              >
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 16,
                    fontWeight: 700,
                    color: TOKENS.colors.accentEmerald,
                    letterSpacing: "0.08em",
                  }}
                >
                  YOU HOLD THE ACTUAL WEIGHT FILES
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 34,
                    fontWeight: 800,
                    color: TOKENS.colors.textPrimary,
                    marginTop: 6,
                  }}
                >
                  Base Open-Weight Neural Core
                </div>
              </div>

              {/* 3 Snapping Modular Plug-ins */}
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: 16 }}>
                {[
                  {
                    icon: Wrench,
                    title: "+ LoRA Adapter",
                    desc: "Train on your private domain data",
                    snap: loraSnap,
                  },
                  {
                    icon: Sliders,
                    title: "Custom Filters",
                    desc: "Tune safety & tone for your product",
                    snap: filtersSnap,
                  },
                  {
                    icon: Sparkles,
                    title: "Distill Smaller",
                    desc: "Shrink flagship into a tiny specialist",
                    snap: filtersSnap,
                  },
                ].map((mod) => {
                  const Icon = mod.icon;
                  return (
                    <div
                      key={mod.title}
                      style={{
                        padding: "20px 18px",
                        borderRadius: 18,
                        backgroundColor: "rgba(19, 27, 46, 0.85)",
                        border: `2px solid ${
                          mod.snap > 0.2 ? TOKENS.colors.accentEmerald : TOKENS.colors.border
                        }`,
                        transform: `translateY(${interpolate(mod.snap, [0, 1], [18, 0])}px)`,
                        opacity: 0.35 + mod.snap * 0.65,
                        display: "flex",
                        flexDirection: "column",
                        gap: 10,
                      }}
                    >
                      <Icon size={26} color={TOKENS.colors.accentEmerald} />
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 22,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {mod.title}
                      </div>
                      <div style={{ fontSize: 16, lineHeight: 1.35, color: TOKENS.colors.textSecondary }}>
                        {mod.desc}
                      </div>
                    </div>
                  );
                })}
              </div>

              <div
                style={{
                  textAlign: "center",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 19,
                  color: TOKENS.colors.textSecondary,
                  opacity: 0.4 + tenantFade * 0.6,
                }}
              >
                Role: <strong style={{ color: TOKENS.colors.accentEmerald }}>Owner</strong> controlling the weights directly
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3 (P12): Vendor Lock-In & Deprecation Timeline — No SectionTitle */}
      <SceneBeat window={w12}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            height: "100%",
            justifyContent: "space-between",
            gap: 28,
            paddingTop: 12,
            paddingBottom: 12,
          }}
        >
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="rose" size="lg" style={{ opacity: 0.35 + lockInFade * 0.65 }}>
              <AlertTriangle size={22} />
              THE HIDDEN RISK: VENDOR LOCK-IN
            </Pill>
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                color: TOKENS.colors.textSecondary,
              }}
            >
              JAN → MONTH 6 → YEAR 3
            </span>
          </div>

          {/* Top Timeline: Closed API Fracture */}
          <div
            style={{
              padding: "32px 36px",
              borderRadius: 24,
              backgroundColor: "rgba(28, 40, 66, 0.56)",
              border: `2px solid ${
                retireFade > 0.2 ? TONE_STYLES.rose.border : TONE_STYLES.cyan.border
              }`,
              display: "flex",
              flexDirection: "column",
              gap: 24,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <span
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 28,
                  fontWeight: 700,
                  color: TOKENS.colors.accent,
                }}
              >
                Closed Cloud Endpoint Lifecycle
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  color: TOKENS.colors.accentRose,
                  opacity: scrambleFade,
                }}
              >
                ⚠ Prompts break → Scramble to rewrite
              </span>
            </div>

            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr 1fr", gap: 20 }}>
              {[
                { time: "JANUARY", title: "Works Flawlessly", status: "OK", tone: "cyan" as const, show: 1 },
                {
                  time: "MONTH 4",
                  title: "Silent Behavior Update",
                  status: "DRIFT",
                  tone: "amber" as const,
                  show: 0.35 + scrambleFade * 0.65,
                },
                {
                  time: "MONTH 6",
                  title: "Pricing Tier Shift",
                  status: "COST ↑",
                  tone: "amber" as const,
                  show: 0.35 + retireFade * 0.65,
                },
                {
                  time: "MONTH 12",
                  title: "Model Version Retired",
                  status: "✕ DEPRECATED",
                  tone: "rose" as const,
                  show: 0.3 + retireFade * 0.7,
                },
              ].map((step) => {
                const t = TONE_STYLES[step.tone];
                return (
                  <div
                    key={step.time}
                    style={{
                      padding: "20px 22px",
                      borderRadius: 18,
                      backgroundColor: t.bg,
                      border: `2px solid ${t.border}`,
                      opacity: step.show,
                    }}
                  >
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        fontWeight: 800,
                        color: t.main,
                      }}
                    >
                      <span>{step.time}</span>
                      <span>{step.status}</span>
                    </div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 23,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                        marginTop: 10,
                      }}
                    >
                      {step.title}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          {/* Bottom Timeline: Pinned Open-Weight Checkpoint */}
          <div
            style={{
              padding: "32px 36px",
              borderRadius: 24,
              backgroundColor: `rgba(28, 40, 66, ${0.52 + snapshotSnap * 0.36})`,
              border: `2px solid rgba(52, 211, 153, ${0.25 + snapshotSnap * 0.65})`,
              boxShadow:
                deprecateFade > 0.2 ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              display: "flex",
              flexDirection: "column",
              gap: 24,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <HardDrive size={28} color={TOKENS.colors.accentEmerald} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 28,
                    fontWeight: 700,
                    color: TOKENS.colors.accentEmerald,
                  }}
                >
                  Pinned Open-Weight Checkpoint (Your Drive)
                </span>
              </div>
              <Pill tone="emerald" size="sm">
                sha256: pinned-v4 · 100% REPRODUCIBLE
              </Pill>
            </div>

            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: 28 }}>
              {["TODAY", "MONTH 6", "YEAR 3"].map((label, idx) => {
                const checkFade = fadeIn(frame, stagger(deprecateCue - 12, idx, 8), 10);
                return (
                  <div
                    key={label}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      padding: "22px 26px",
                      borderRadius: 18,
                      backgroundColor: TONE_STYLES.emerald.bg,
                      border: `2px solid ${TOKENS.colors.accentEmerald}`,
                      opacity: 0.4 + Math.max(snapshotSnap, checkFade) * 0.6,
                    }}
                  >
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 800,
                          color: TOKENS.colors.accentEmerald,
                        }}
                      >
                        {label}
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 24,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                          marginTop: 4,
                        }}
                      >
                        Identical Output
                      </div>
                    </div>
                    <CheckCircle2 size={34} color={TOKENS.colors.accentEmerald} strokeWidth={2.5} />
                  </div>
                );
              })}
            </div>
          </div>

          <div
            style={{
              textAlign: "center",
              fontFamily: TOKENS.fonts.handwritten,
              fontSize: 38,
              fontWeight: 700,
              color: TOKENS.colors.accentEmerald,
              opacity: 0.25 + deprecateFade * 0.75,
            }}
          >
            Nobody can quietly deprecate weights sitting on your own drive.
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
