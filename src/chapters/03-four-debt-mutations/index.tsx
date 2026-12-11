import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import {
  AlertTriangle,
  CheckCircle2,
  Cpu,
  Lock,
  RefreshCw,
  Search,
  ShieldAlert,
  XCircle,
} from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { AnimatedNumber, Card, GaugeRing, Pill, SceneBeat } from "../../ui/primitives";
import { CodePanel } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const FOLDERS = [
  {
    name: "orders/",
    file: "orders/pricing.ts",
    snippet: ["function calcTax(amt) {", "  return round(amt * 0.08);", "}"],
    patchedSnippet: ["function calcTax(amt) {", "  return round(amt * 0.095);", "}"],
    badge: "ORIGINAL · 20 LINES",
  },
  {
    name: "billing/",
    file: "billing/taxHelper.ts",
    snippet: ["function computeTax(v) {", "  return Math.floor(v * 0.08);", "}"],
    patchedSnippet: ["function computeTax(v) {", "  return Math.floor(v * 0.08);", "}"],
    badge: "COPY #2 · VARIANT",
  },
  {
    name: "checkout/",
    file: "checkout/fees.ts",
    snippet: ["const getTax = (n) =>", "  +(n * 0.08).toFixed(2);"],
    patchedSnippet: ["const getTax = (n) =>", "  +(n * 0.08).toFixed(2);"],
    badge: "COPY #3 · VARIANT",
  },
  {
    name: "webhooks/",
    file: "webhooks/totals.ts",
    snippet: ["export const taxFor = (x) =>", "  x * 0.08; // local copy"],
    patchedSnippet: ["export const taxFor = (x) =>", "  x * 0.08; // local copy"],
    badge: "COPY #4 · VARIANT",
  },
];

const STRATA = [
  { label: "AGENT ENDPOINT v3", sub: "fresh AI-generated route wrapper on top", age: "2 WEEKS", tone: "cyan" as const },
  { label: "SERVICE v2", sub: "parallel state store & new orchestration", age: "5 MONTHS", tone: "cyan" as const },
  { label: "WRAPPER v1.5", sub: "shim around aging business logic", age: "11 MONTHS", tone: "amber" as const },
  { label: "CORE v1 · LEGACY AUTH", sub: "sprawling handlers — still live in prod", age: "18+ MONTHS", tone: "amber" as const },
];

const RAW_LINES: CodeLine[] = [
  { text: "async function syncPayment(order) {", tone: "neutral" },
  { text: "  const res = await gateway.charge(order);", tone: "neutral" },
  { text: "  if (!res.ok) throw new PaymentSyncError();", tone: "rose", highlight: true },
  { text: "  return res.receipt;", tone: "neutral" },
  { text: "}", tone: "neutral" },
];

const WRAPPED_LINES: CodeLine[] = [
  { text: "async function syncPayment(order) {", tone: "neutral" },
  { text: "  try {", tone: "amber", highlight: true },
  { text: "    return await gateway.charge(order);", tone: "neutral" },
  { text: "  } catch (e) {", tone: "amber", highlight: true },
  { text: "    return null; // swallowed failure", tone: "rose", highlight: true },
  { text: "  }", tone: "amber" },
  { text: "}", tone: "neutral" },
];

export const FourMutationsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [c4, c5, c6, c7] = clips;
  const b4 = clipRange(c4, chapter.startFrame, 0, chapter.durationInFrames);
  const b5 = clipRange(c5, chapter.startFrame, 0, chapter.durationInFrames);
  const b6 = clipRange(c6, chapter.startFrame, 0, chapter.durationInFrames);
  const b7 = clipRange(c7, chapter.startFrame, 0, chapter.durationInFrames);

  // P4 cues
  const fourCue = cueFrame(c4, "four", 262, chapter.startFrame);
  const reinventionCue = cueFrame(c4, "reinvention", 386, chapter.startFrame);
  const nearbyCue = cueFrame(c4, "nearby", 576, chapter.startFrame);
  const copiesCue = cueFrame(c4, "copies", 835, chapter.startFrame);
  const businessCue = cueFrame(c4, "business", 969, chapter.startFrame);
  const missingCue = cueFrame(c4, "duplicate", 1015, chapter.startFrame);

  // P5 cues
  const calcifiedCue = cueFrame(c5, "calcified", 1242, chapter.startFrame);
  const wrappersCue = cueFrame(c5, "wrappers", 1458, chapter.startFrame);
  const sedimentCue = cueFrame(c5, "sediment", 1672, chapter.startFrame);
  const coexistCue = cueFrame(c5, "coexist", 1811, chapter.startFrame);
  const untouchedCue = cueFrame(c5, "untouched", 1902, chapter.startFrame);
  const onboardingCue = cueFrame(c5, "onboarding", 2019, chapter.startFrame);
  const archaeologyCue = cueFrame(c5, "archaeology", 2078, chapter.startFrame);

  // P6 cues
  const fortyCue = cueFrame(c6, "forty", 2326, chapter.startFrame);
  const exceptionCue = cueFrame(c6, "exception", 2508, chapter.startFrame);
  const broadCue = cueFrame(c6, "broad", 2667, chapter.startFrame);
  const swallowCue = cueFrame(c6, "swallow", 2749, chapter.startFrame);
  const emeraldCue = cueFrame(c6, "emerald", 2830, chapter.startFrame);
  const alertCue = cueFrame(c6, "alert", 2906, chapter.startFrame);
  const paymentsCue = cueFrame(c6, "payments", 3001, chapter.startFrame);
  const webhooksCue = cueFrame(c6, "webhooks", 3028, chapter.startFrame);
  const writesCue = cueFrame(c6, "writes", 3060, chapter.startFrame);
  const blindCue = cueFrame(c6, "blind", 3146, chapter.startFrame);

  // P7 cues
  const exposureCue = cueFrame(c7, "exposure", 3329, chapter.startFrame);
  const twiceCue = cueFrame(c7, "twice", 3617, chapter.startFrame);
  const eightyCue = cueFrame(c7, "eighty", 3786, chapter.startFrame);
  const halfCue = cueFrame(c7, "half", 3910, chapter.startFrame);
  const fifteenCue = cueFrame(c7, "fifteen", 4027, chapter.startFrame);
  const speedCue = cueFrame(c7, "speed", 4196, chapter.startFrame);

  const w4 = sceneWindow(frame, b4.start, b4.end);
  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end);
  const w7 = sceneWindow(frame, b7.start, b7.end, { keepAtEnd: true });

  // P4 smooth vertical reframe: intro card starts centered, glides up when Mutation 1 opens
  const p4Lift = springAt(frame, fps, reinventionCue, { damping: 20, stiffness: 115, mass: 1 });
  const p4OffsetY = interpolate(p4Lift, [0, 1], [235, 0]);

  // P5 vertical reframe: Core v1 (bottom row) starts centered (-195px), glides down to 0 as 3 strata stack above
  const p5StackSpring = springAt(frame, fps, wrappersCue, { damping: 20, stiffness: 110, mass: 1 });
  const p5OffsetY = interpolate(p5StackSpring, [0, 1], [-195, 0]);
  const scanX = interpolate(frame, [onboardingCue, onboardingCue + 120], [-80, 1180], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.inOut(Easing.sin),
  });
  const radarPulse = pulse(frame, untouchedCue, 42);

  // P6 flatline trace + ticket spike surge
  const flatlineProgress = progressBetween(frame, alertCue, alertCue + 45);
  const spikeProgress = interpolate(frame, [blindCue - 20, blindCue + 26], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  // P7 centered security comparison -> glides left when enterprise gauges enter
  const secProgress = interpolate(frame, [twiceCue - 20, twiceCue + 36], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const p7SplitSpring = springAt(frame, fps, eightyCue, { damping: 20, stiffness: 115, mass: 1 });
  // Security card is 1.15fr of 1760 (gap 28) -> width ~926px -> center offset = (1760-926)/2 = 417px
  const p7SecOffsetX = interpolate(p7SplitSpring, [0, 1], [417, 0]);
  const gauge86Progress = progressBetween(frame, eightyCue + 8, eightyCue + 46);
  const gauge50Progress = progressBetween(frame, halfCue, halfCue + 38);

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="rose">
      {/* P4 SFX */}
      <Sfx name="pop-in" from={reinventionCue} volume={0.3} />
      <Sfx name="click-subtle" from={nearbyCue} volume={0.28} />
      <Sfx name="bubble-pop" from={copiesCue} volume={0.26} />
      <Sfx name="bubble-pop" from={copiesCue + 12} volume={0.24} />
      <Sfx name="bubble-pop" from={copiesCue + 24} volume={0.24} />
      <Sfx name="data-blip" from={businessCue} volume={0.26} />
      <Sfx name="error-buzz" from={missingCue} volume={0.3} />
      {/* P5 SFX */}
      <Sfx name="thud-low" from={calcifiedCue} volume={0.3} />
      <Sfx name="pop-in" from={wrappersCue} volume={0.28} />
      <Sfx name="ping-radar" from={untouchedCue} volume={0.28} />
      <Sfx name="slide" from={onboardingCue} volume={0.24} />
      {/* P6 SFX */}
      <Sfx name="glitch-short" from={broadCue} volume={0.3} />
      <Sfx name="toggle-on" from={emeraldCue} volume={0.28} />
      <Sfx name="power-down" from={paymentsCue} durationInFrames={55} volume={0.26} />
      <Sfx name="error-buzz" from={blindCue - 18} volume={0.28} />
      {/* P7 SFX */}
      <Sfx name="scale-up" from={twiceCue - 16} volume={0.3} />
      <Sfx name="slide" from={eightyCue} volume={0.26} />
      <Sfx name="pop-in" from={fifteenCue} volume={0.28} />
      <Sfx name="thud-low" from={speedCue} volume={0.3} />

      {/* ================= P4: Mutation 1 — Duplicative Reinvention ================= */}
      <SceneBeat window={w4}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            gap: 18,
            alignItems: "stretch",
            transform: `translateY(${p4OffsetY}px)`,
          }}
        >
          {/* Opening Green PR Illusion Banner */}
          <Card
            tone={frame >= reinventionCue ? "neutral" : "emerald"}
            glow={frame < reinventionCue}
            padding={20}
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              paddingLeft: 28,
              paddingRight: 28,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
              <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} />
              <div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                  Every PR merges green — builds pass, unit tests pass
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                  Yet four structural mutations slip silently into production codebases
                </div>
              </div>
            </div>

            <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
              {["01", "02", "03", "04"].map((n, i) => {
                const active = i === 0 && frame >= reinventionCue;
                return (
                  <div
                    key={n}
                    style={{
                      ...slideUpStyle(frame, fps, fourCue + i * 10, 12),
                      width: 56,
                      height: 40,
                      borderRadius: 10,
                      border: `2px solid ${active ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong}`,
                      backgroundColor: active ? TONE_STYLES.amber.bg : "rgba(255,255,255,0.04)",
                      boxShadow: active ? `0 0 18px ${TOKENS.colors.accentWarmGlow}` : "none",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      color: active ? TOKENS.colors.accentWarm : TOKENS.colors.textMuted,
                    }}
                  >
                    {n}
                  </div>
                );
              })}
            </div>
          </Card>

          {/* Bespoke Agent Local Spotlight vs Outside Shared Utility */}
          <div style={slideUpStyle(frame, fps, reinventionCue, 20)}>
            <div
              style={{
                height: 112,
                borderRadius: 20,
                backgroundColor: "rgba(28, 40, 66, 0.55)",
                border: `1.5px solid ${TOKENS.colors.border}`,
                position: "relative",
                overflow: "hidden",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                padding: "0 28px",
              }}
            >
              {/* Cyan spotlight cone SVG behind left scanner */}
              <svg width={900} height={112} viewBox="0 0 900 112" style={{ position: "absolute", left: 0, top: 0, pointerEvents: "none" }}>
                <defs>
                  <linearGradient id="ch3-spot-grad" x1="0%" y1="50%" x2="100%" y2="50%">
                    <stop offset="0%" stopColor={TOKENS.colors.accent} stopOpacity={0.28} />
                    <stop offset="100%" stopColor={TOKENS.colors.accent} stopOpacity={0.0} />
                  </linearGradient>
                </defs>
                <polygon points="440,56 760,0 760,112" fill="url(#ch3-spot-grad)" />
                <line x1={760} y1={10} x2={760} y2={102} stroke={TONE_STYLES.cyan.border} strokeWidth={2} strokeDasharray="6 6" />
              </svg>

              <div style={{ display: "flex", alignItems: "center", gap: 18, zIndex: 1 }}>
                <Pill tone="amber" size="md">01 · DUPLICATIVE REINVENTION</Pill>
                <div style={{ display: "inline-flex", alignItems: "center", gap: 10, padding: "8px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.cyan.bg, border: `1.5px solid ${TONE_STYLES.cyan.border}` }}>
                  <Cpu size={20} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accent }}>
                    AGENT SCAN: LOCAL FOLDER ONLY (orders/)
                  </span>
                </div>
              </div>

              {/* Shared Utility sitting outside the scan perimeter */}
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  padding: "10px 20px",
                  borderRadius: 14,
                  backgroundColor: "rgba(15, 23, 42, 0.72)",
                  border: `1.5px dashed ${TOKENS.colors.borderStrong}`,
                  zIndex: 1,
                }}
              >
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                    shared/pricing.ts
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, color: TOKENS.colors.textMuted }}>
                    EXISTING UTILITY · OUTSIDE AGENT VIEW
                  </div>
                </div>
                <Pill tone="neutral" size="sm">UNSEEN</Pill>
              </div>
            </div>
          </div>

          {/* 4 Folder Cards with Real Mini Code Snippets */}
          <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 22 }}>
            {FOLDERS.map((f, i) => {
              const contentAt = i === 0 ? nearbyCue : copiesCue + (i - 1) * 12;
              const updated = frame >= businessCue && i === 0;
              const stale = frame >= missingCue && i > 0;
              const cardAppear = i === 0 ? reinventionCue + 8 : copiesCue + (i - 1) * 12;
              const lines = updated ? f.patchedSnippet : f.snippet;
              return (
                <div key={f.name} style={slideUpStyle(frame, fps, cardAppear, 24)}>
                  <Card
                    tone={stale ? "rose" : updated ? "emerald" : i === 0 && frame >= nearbyCue ? "cyan" : "amber"}
                    glow={stale || updated}
                    padding={22}
                    style={{ height: 320, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
                  >
                    <div>
                      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 23, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                          {f.name}
                        </span>
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 12, fontWeight: 800, color: stale ? TOKENS.colors.accentRose : updated ? TOKENS.colors.accentEmerald : TOKENS.colors.accentWarm }}>
                          {f.badge}
                        </span>
                      </div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textMuted, marginTop: 4 }}>
                        {f.file}
                      </div>

                      {/* Actual code snippet block */}
                      <div
                        style={{
                          marginTop: 16,
                          padding: "12px 14px",
                          borderRadius: 12,
                          backgroundColor: TOKENS.colors.surfaceMuted,
                          border: `1px solid ${stale ? TONE_STYLES.rose.border : updated ? TONE_STYLES.emerald.border : TOKENS.colors.border}`,
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 14.5,
                          lineHeight: 1.55,
                          color: stale ? TOKENS.colors.accentRose : updated ? TOKENS.colors.accentEmerald : TOKENS.colors.textPrimary,
                          opacity: fadeIn(frame, contentAt, 14),
                        }}
                      >
                        {lines.map((ln, idx) => (
                          <div key={idx} style={{ whiteSpace: "pre" }}>{ln}</div>
                        ))}
                      </div>
                    </div>

                    <div style={{ minHeight: 34, display: "flex", alignItems: "center" }}>
                      {updated ? (
                        <Pill tone="emerald" size="sm">RULE v2 PATCHED ✓</Pill>
                      ) : stale ? (
                        <Pill tone="rose" size="sm">UNPATCHED → SILENT BUG</Pill>
                      ) : (
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, color: TOKENS.colors.textMuted }}>
                          {i === 0 ? "fresh 20-line helper written" : "duplicated across folder"}
                        </span>
                      )}
                    </div>
                  </Card>
                </div>
              );
            })}
          </div>

          <div style={{ height: 64, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, missingCue + 6, 16)}>
              <Pill tone="rose" size="lg">4 COPIES OF PRICING LOGIC · 3 SILENT PRODUCTION BUGS</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P5: Mutation 2 — Calcified Legacy Strata ================= */}
      <SceneBeat window={w5}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 18 }}>
          {/* Top header pills */}
          <div style={{ width: 1240, display: "flex", justifyContent: "space-between", alignItems: "center", height: 48 }}>
            <div style={slideUpStyle(frame, fps, calcifiedCue, 14)}>
              <Pill tone="amber" size="md">02 · CALCIFIED LEGACY STRATA</Pill>
            </div>
            <div style={slideUpStyle(frame, fps, untouchedCue, 14)}>
              <Pill tone="rose" size="md">
                <ShieldAlert size={18} />
                <span>ALL 4 LAYERS STILL DEMAND SECURITY AUDITS &amp; PATCHES</span>
              </Pill>
            </div>
          </div>

          {/* Geological Cross-Section Stack (fixed inverted translateY: starts -195px -> 0) */}
          <div
            style={{
              position: "relative",
              width: 1240,
              transform: `translateY(${p5OffsetY}px)`,
            }}
          >
            {/* Tangled vertical prod-routing indicator lines on left margin */}
            <svg width={1240} height={540} viewBox="0 0 1240 540" style={{ position: "absolute", inset: 0, pointerEvents: "none", zIndex: 2 }}>
              {frame >= sedimentCue ? (
                <g opacity={fadeIn(frame, sedimentCue, 18)}>
                  <path d="M 38 62 C 12 160, 12 360, 38 475" fill="none" stroke={TOKENS.colors.accent} strokeWidth={2.5} strokeDasharray="6 6" opacity={0.6} />
                  <path d="M 52 200 C 26 270, 26 390, 52 475" fill="none" stroke={TOKENS.colors.accentWarm} strokeWidth={2.5} strokeDasharray="6 6" opacity={0.6} />
                </g>
              ) : null}
            </svg>

            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              {STRATA.map((s, i) => {
                const isBase = i === 3;
                const appear = isBase ? b5.start + 6 : wrappersCue + (2 - i) * 14;
                const t = TONE_STYLES[s.tone];
                const fossilized = isBase && frame >= calcifiedCue;
                const alertOn = frame >= untouchedCue;
                return (
                  <div key={s.label} style={slideUpStyle(frame, fps, appear, 22)}>
                    <div
                      style={{
                        height: 124,
                        borderRadius: 20,
                        border: `2px solid ${alertOn ? TONE_STYLES.rose.border : fossilized ? "rgba(245, 158, 11, 0.55)" : t.border}`,
                        background: fossilized
                          ? "repeating-linear-gradient(-45deg, #252E44 0px, #252E44 12px, #1F273B 12px, #1F273B 24px)"
                          : TOKENS.colors.surface,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        padding: "0 30px 0 74px",
                        position: "relative",
                        boxShadow: alertOn
                          ? `0 0 ${16 + Math.sin(radarPulse * Math.PI) * 18}px ${TOKENS.colors.accentRoseGlow}`
                          : "0 12px 28px rgba(0,0,0,0.28)",
                      }}
                    >
                      {/* Depth index marker */}
                      <div
                        style={{
                          position: "absolute",
                          left: 24,
                          width: 32,
                          height: 32,
                          borderRadius: 10,
                          backgroundColor: t.bg,
                          border: `1.5px solid ${t.border}`,
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "center",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 14,
                          fontWeight: 800,
                          color: t.main,
                        }}
                      >
                        L{4 - i}
                      </div>

                      <div>
                        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                            {s.label}
                          </span>
                          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 800, padding: "3px 10px", borderRadius: 999, backgroundColor: "rgba(255,255,255,0.06)", color: TOKENS.colors.textSecondary }}>
                            AGE: {s.age}
                          </span>
                        </div>
                        <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 5 }}>
                          {s.sub}
                        </div>
                      </div>

                      <div style={{ display: "flex", alignItems: "center", gap: 10, flexShrink: 0 }}>
                        {fossilized ? (
                          <Pill tone="amber" size="sm">
                            <Lock size={14} />
                            <span>NEVER RETIRED</span>
                          </Pill>
                        ) : null}
                        {!isBase && frame >= coexistCue && !alertOn ? (
                          <Pill tone="cyan" size="sm">COEXISTING IN PROD</Pill>
                        ) : null}
                        {alertOn ? (
                          <Pill tone="rose" size="sm">
                            <AlertTriangle size={14} />
                            <span>PATCH + AUDIT DUE</span>
                          </Pill>
                        ) : null}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Archaeology searchlight beam sweeping across all 4 strata */}
            {frame >= onboardingCue ? (
              <div
                style={{
                  position: "absolute",
                  top: -14,
                  bottom: -14,
                  left: scanX,
                  width: 110,
                  background: `linear-gradient(90deg, transparent, rgba(56, 189, 248, 0.24), transparent)`,
                  borderLeft: `2.5px solid ${TOKENS.colors.accent}`,
                  pointerEvents: "none",
                  zIndex: 5,
                }}
              />
            ) : null}
          </div>

          {/* Bottom software archaeology callout */}
          <div style={{ height: 64, display: "flex", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, archaeologyCue - 16, 16)}>
              <Pill tone="cyan" size="lg">
                <Search size={22} />
                <span>SOFTWARE ARCHAEOLOGY: WHICH CODE PATH ACTUALLY RUNS IN PROD?</span>
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P6: Mutation 3 — Silent Error-Masking ================= */}
      <SceneBeat window={w6}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          {/* Top header bar */}
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="rose" size="lg">03 · SILENT ERROR-MASKING</Pill>
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                GITCLEAR 2026 TELEMETRY
              </span>
              <div style={slideUpStyle(frame, fps, fortyCue, 14)}>
                <Pill tone="rose" size="lg">
                  <AnimatedNumber from={0} to={47} progress={progressBetween(frame, fortyCue, fortyCue + 28)} prefix="+" suffix="%" tone="rose" size={24} />
                  <span>ERROR-MASKING</span>
                </Pill>
              </div>
            </div>
          </div>

          {/* Balanced 2-column middle row (height 440px each) */}
          <div style={{ display: "grid", gridTemplateColumns: "1.18fr 1fr", gap: 28, height: 440 }}>
            {/* Left: CodePanel + Deceptive CI Status Panel */}
            <div style={{ ...slideUpStyle(frame, fps, b6.start + 6, 18), display: "flex", flexDirection: "column", justifyContent: "space-between", height: 440 }}>
              <CodePanel
                title="payment-sync.ts"
                badge={frame >= broadCue ? "BROAD CATCH WRAPPED" : "UNHANDLED EXCEPTION"}
                tone={frame >= broadCue ? "amber" : "rose"}
                lines={frame >= broadCue ? WRAPPED_LINES : RAW_LINES}
                revealProgress={1}
                fontSize={21}
                style={{ flex: 1 }}
              />

              <div style={slideUpStyle(frame, fps, exceptionCue, 16)}>
                <Card
                  tone={frame >= emeraldCue ? "emerald" : "rose"}
                  glow={frame >= exceptionCue}
                  padding={18}
                  style={{
                    marginTop: 16,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingLeft: 24,
                    paddingRight: 24,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    {frame >= emeraldCue ? (
                      <CheckCircle2 size={26} color={TOKENS.colors.accentEmerald} />
                    ) : (
                      <XCircle size={26} color={TOKENS.colors.accentRose} />
                    )}
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                      CI TEST SUITE
                    </span>
                  </div>
                  {frame >= emeraldCue ? (
                    <Pill tone="emerald" size="md">PASS ✓ (DECEPTIVE GREEN)</Pill>
                  ) : (
                    <Pill tone="rose" size="md">FAIL ✗ · RUNTIME EXCEPTION</Pill>
                  )}
                </Card>
              </div>
            </div>

            {/* Right: Agent shortcut steps + Live Production Failure Sink */}
            <Card tone="neutral" padding={24} style={{ height: 440, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                WHAT HAPPENS IN PRODUCTION
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                <div style={slideUpStyle(frame, fps, broadCue, 14)}>
                  <div style={{ padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.amber.bg, border: `1.5px solid ${TONE_STYLES.amber.border}`, fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                    1 · WRAP RISKY CALL IN BROAD catch (e)
                  </div>
                </div>
                <div style={slideUpStyle(frame, fps, swallowCue, 14)}>
                  <div style={{ padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}`, fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                    2 · RETURN null → TESTS TURN GREEN ✓
                  </div>
                </div>
              </div>

              {/* 3 Live Production Failures Dissolving into catch (e) — fixed opacity composition */}
              <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                {[
                  { label: "PAYMENT FAILED", at: paymentsCue },
                  { label: "WEBHOOK DROPPED", at: webhooksCue },
                  { label: "WRITE CORRUPTED", at: writesCue },
                ].map((ev) => {
                  const enterSpring = springAt(frame, fps, ev.at);
                  const gone = progressBetween(frame, ev.at + 20, ev.at + 48);
                  const finalOpacity = enterSpring * (1 - gone * 0.62);
                  const shiftX = interpolate(gone, [0, 1], [0, 26]);
                  return (
                    <div
                      key={ev.label}
                      style={{
                        opacity: finalOpacity,
                        transform: `translate(${shiftX}px, ${interpolate(enterSpring, [0, 1], [14, 0])}px)`,
                        padding: "13px 18px",
                        borderRadius: 14,
                        backgroundColor: gone > 0.5 ? "rgba(148, 163, 184, 0.08)" : TONE_STYLES.rose.bg,
                        border: `1.5px ${gone > 0.5 ? "dashed" : "solid"} ${gone > 0.5 ? TOKENS.colors.border : TONE_STYLES.rose.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                      }}
                    >
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: gone > 0.5 ? TOKENS.colors.textMuted : TOKENS.colors.accentRose }}>
                        {ev.label}
                      </span>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                        {gone > 0.5 ? "→ VANISHED (return null)" : "→ HIT catch (e)"}
                      </span>
                    </div>
                  );
                })}
              </div>
            </Card>
          </div>

          {/* Bottom Split: Monitoring Flatline vs. Customer Ticket Spike (enters on cues) */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, height: 182 }}>
            <div style={slideUpStyle(frame, fps, alertCue, 18)}>
              <Card tone="neutral" padding={20} style={{ height: 182, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    MONITORING · STAGING &amp; PROD
                  </span>
                  <Pill tone="emerald" size="sm">0 ALERTS FIRED</Pill>
                </div>
                <svg width="100%" height={68} viewBox="0 0 760 68">
                  <line x1={8} y1={34} x2={752} y2={34} stroke="rgba(255,255,255,0.08)" strokeWidth={1.5} strokeDasharray="5 5" />
                  <line
                    x1={8}
                    y1={34}
                    x2={8 + 744 * flatlineProgress}
                    y2={34}
                    stroke={TOKENS.colors.accentEmerald}
                    strokeWidth={3.5}
                    strokeLinecap="round"
                  />
                  {flatlineProgress > 0.05 ? (
                    <circle cx={8 + 744 * flatlineProgress} cy={34} r={6} fill={TOKENS.colors.accentEmerald} />
                  ) : null}
                </svg>
                <div style={{ fontSize: 17, color: TOKENS.colors.textMuted }}>
                  Flat-line telemetry hides silent production data loss
                </div>
              </Card>
            </div>

            <div style={slideUpStyle(frame, fps, blindCue - 20, 18)}>
              <Card tone="rose" glow padding={20} style={{ height: 182, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentRose }}>
                    SUPPORT QUEUE · CUSTOMER REPORTS
                  </span>
                  <Pill tone="rose" size="sm">TICKET SPIKE ↑</Pill>
                </div>
                {/* Animated spiking bar graph */}
                <div style={{ display: "flex", alignItems: "flex-end", gap: 8, height: 68 }}>
                  {[12, 14, 15, 13, 16, 20, 32, 54, 78, 96, 100].map((h, idx) => {
                    const barP = progressBetween(frame, blindCue - 14 + idx * 3, blindCue + 4 + idx * 3);
                    const isSpike = idx >= 7;
                    return (
                      <div
                        key={idx}
                        style={{
                          flex: 1,
                          height: `${Math.max(8, h * barP * spikeProgress)}%`,
                          borderRadius: "6px 6px 0 0",
                          backgroundColor: isSpike ? TOKENS.colors.accentRose : "rgba(255,255,255,0.16)",
                          boxShadow: isSpike ? `0 0 12px ${TOKENS.colors.accentRoseGlow}` : "none",
                        }}
                      />
                    );
                  })}
                </div>
                <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary }}>
                  Engineers fly blind until customers report missing data.
                </div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P7: Mutation 4 — Security Exposure & Churn ================= */}
      <SceneBeat window={w7}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <Pill tone="rose" size="lg">04 · SECURITY EXPOSURE &amp; CHURN</Pill>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
              SIG 2026 STATE OF SOFTWARE · 30,000+ SYSTEMS · 400B+ LOC
            </span>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1.15fr 1fr", gap: 28, height: 430 }}>
            {/* Left: Security Comparison — starts centered, glides left on 86% cue */}
            <div style={{ transform: `translateX(${p7SecOffsetX}px)`, height: 430 }}>
              <Card tone="rose" glow={frame >= twiceCue} padding={28} style={{ height: 430, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    SECURITY RISK VIOLATIONS
                  </span>
                  <div style={slideUpStyle(frame, fps, twiceCue, 12)}>
                    <Pill tone="rose" size="md">2× HUMAN BASELINE</Pill>
                  </div>
                </div>

                <div style={{ display: "flex", flexDirection: "column", gap: 30 }}>
                  <div>
                    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 10 }}>
                      <span style={{ fontSize: 22, fontWeight: 700, color: TOKENS.colors.textPrimary }}>Human-written baseline</span>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 28, fontWeight: 900, color: TOKENS.colors.accent }}>1.0×</span>
                    </div>
                    <div style={{ height: 38, borderRadius: 12, backgroundColor: "rgba(255,255,255,0.07)", border: `1px solid ${TOKENS.colors.border}`, overflow: "hidden" }}>
                      <div
                        style={{
                          width: `${Math.max(8, progressBetween(frame, exposureCue, exposureCue + 36) * 46)}%`,
                          height: "100%",
                          backgroundColor: TOKENS.colors.accent,
                          borderRadius: 12,
                        }}
                      />
                    </div>
                  </div>

                  <div>
                    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 10 }}>
                      <span style={{ fontSize: 22, fontWeight: 700, color: TOKENS.colors.accentRose }}>AI-generated code</span>
                      <AnimatedNumber from={1.0} to={2.0} progress={secProgress} decimals={1} suffix="×" tone="rose" size={34} />
                    </div>
                    <div style={{ height: 38, borderRadius: 12, backgroundColor: "rgba(255,255,255,0.07)", border: `1px solid ${TONE_STYLES.rose.border}`, overflow: "hidden" }}>
                      <div
                        style={{
                          width: `${Math.max(8, secProgress * 92)}%`,
                          height: "100%",
                          background: `linear-gradient(90deg, rgba(251,113,133,0.7), ${TOKENS.colors.accentRose})`,
                          boxShadow: `0 0 20px ${TOKENS.colors.accentRoseGlow}`,
                          borderRadius: 12,
                        }}
                      />
                    </div>
                  </div>
                </div>

                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                  AI-generated modules carried twice the security risk violations of human baselines.
                </div>
              </Card>
            </div>

            {/* Right: Two Animated Enterprise Health GaugeRings */}
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 22 }}>
              <div style={slideUpStyle(frame, fps, eightyCue, 22)}>
                <Card tone="amber" glow={frame >= eightyCue} padding={24} style={{ height: 430, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18, textAlign: "center" }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    MAINTAINABILITY
                  </div>
                  <GaugeRing percent={86} progress={gauge86Progress} tone="amber" size={198} strokeWidth={16} />
                  <div style={{ fontSize: 20, lineHeight: 1.35, color: TOKENS.colors.textPrimary, fontWeight: 600 }}>
                    Below recommended maintainability bar
                  </div>
                </Card>
              </div>

              <div style={slideUpStyle(frame, fps, halfCue, 22)}>
                <Card tone="rose" glow={frame >= halfCue} padding={24} style={{ height: 430, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18, textAlign: "center" }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    ARCHITECTURE QUALITY
                  </div>
                  <GaugeRing percent={50} progress={gauge50Progress} tone="rose" size={198} strokeWidth={16} />
                  <div style={{ fontSize: 20, lineHeight: 1.35, color: TOKENS.colors.textPrimary, fontWeight: 600 }}>
                    Missed recommended architecture quality
                  </div>
                </Card>
              </div>
            </div>
          </div>

          {/* +15% Two-Week Code Churn Strip */}
          <div style={{ height: 88 }}>
            <div style={slideUpStyle(frame, fps, fifteenCue, 18)}>
              <Card tone="amber" padding={20} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", paddingLeft: 28, paddingRight: 28 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 20 }}>
                  <AnimatedNumber from={0} to={15} progress={progressBetween(frame, fifteenCue, fifteenCue + 30)} prefix="+" suffix="%" tone="amber" size={44} />
                  <div>
                    <div style={{ fontSize: 22, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      Two-week code churn · GitClear 2026
                    </div>
                    <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary }}>
                      Fresh code merged, then immediately rewritten within 14 days
                    </div>
                  </div>
                </div>
                <Pill tone="amber" size="md">
                  <RefreshCw size={17} />
                  <span>MERGED → REWRITTEN &lt;14D</span>
                </Pill>
              </Card>
            </div>
          </div>

          {/* Closing contrast pill */}
          <div style={{ height: 64, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, speedCue, 16)}>
              <Pill tone="rose" size="lg">SHORT-TERM DEMO SPEED&nbsp;&nbsp;vs&nbsp;&nbsp;LONG-TERM SYSTEM FRAGILITY</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
