import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bug, Cpu, ShieldAlert, TrendingDown, TrendingUp } from "lucide-react";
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
import { AnimatedNumber, Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

// P15 Prism geometry inside 1680x670 container
const PRISM_W = 1680;
const PRISM_H = 670;
const PRISM_CX = 490;
const PRISM_CY = 335;
const CARD_X = 930;
const CARD_W = 720;
const CARD_H = 264;
const TOP_CARD_Y = 36;
const BOT_CARD_Y = 370;
const TOP_CARD_MID_Y = TOP_CARD_Y + CARD_H / 2; // 168
const BOT_CARD_MID_Y = BOT_CARD_Y + CARD_H / 2; // 502

const UPPER_BEAM = `M 636 ${PRISM_CY} C 756 ${PRISM_CY - 12}, 788 ${TOP_CARD_MID_Y}, ${CARD_X - 10} ${TOP_CARD_MID_Y}`;
const LOWER_BEAM = `M 636 ${PRISM_CY} C 756 ${PRISM_CY + 12}, 788 ${BOT_CARD_MID_Y}, ${CARD_X - 10} ${BOT_CARD_MID_Y}`;

export const EconomicChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c14 = clips[0];
  const c15 = clips[1];
  const b14 = clipRange(c14, chapter.startFrame, 0, chapter.durationInFrames);
  const b15 = clipRange(c15, chapter.startFrame, 0, chapter.durationInFrames);

  // P14 cues
  const assetCue = cueFrame(c14, "asset", 193, chapter.startFrame);
  const rentCue = cueFrame(c14, "rent", 226, chapter.startFrame);
  const debuggingCue = cueFrame(c14, "debugging", 283, chapter.startFrame);
  const patchingCue = cueFrame(c14, "patching", 307, chapter.startFrame);
  const cognitiveCue = cueFrame(c14, "cognitive", 331, chapter.startFrame);
  const mckinseyCue = cueFrame(c14, "McKinsey", 393, chapter.startFrame);
  const budgetsCue = cueFrame(c14, "budgets", 473, chapter.startFrame);
  const dividendsCue = cueFrame(c14, "dividends", 760, chapter.startFrame);
  const resolutionCue = cueFrame(c14, "resolution", 849, chapter.startFrame);
  const lowerDebtCue = cueFrame(c14, "lower", 944, chapter.startFrame);

  // P15 cues
  const amplifierCue = cueFrame(c15, "amplifier", 1342, chapter.startFrame);
  const messyCue = cueFrame(c15, "messy", 1447, chapter.startFrame);
  const structuredCue = cueFrame(c15, "structured", 1716, chapter.startFrame);

  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end, { keepAtEnd: true });

  // P14 smooth centered ledger -> left split when SIG ROI enters
  const p14Split = springAt(frame, fps, budgetsCue, { damping: 20, stiffness: 115, mass: 1 });
  const ledgerX = interpolate(p14Split, [0, 1], [392, 0]);
  const resProgress = progressBetween(frame, resolutionCue, resolutionCue + 36);
  const compProgress = progressBetween(frame, lowerDebtCue, lowerDebtCue + 38);

  // P15 smooth centered prism -> reframes left when lower rose beam fires
  const p15Split = springAt(frame, fps, messyCue - 12, { damping: 20, stiffness: 115, mass: 1 });
  const prismShiftX = interpolate(p15Split, [0, 1], [350, 0]);
  const inputBeamP = progressBetween(frame, amplifierCue, amplifierCue + 28);
  const lowerBeamP = interpolate(frame, [messyCue, messyCue + 34], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const upperBeamP = interpolate(frame, [structuredCue, structuredCue + 34], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const prismGlow = frame >= amplifierCue;
  const pulseScale = prismGlow ? 1 + Math.sin(frame * 0.08) * 0.015 : 1;

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="cyan">
      {/* P14 SFX */}
      <Sfx name="toggle-off" from={assetCue} volume={0.26} />
      <Sfx name="thud-low" from={rentCue} volume={0.3} />
      <Sfx name="slide" from={budgetsCue} volume={0.26} />
      <Sfx name="pop-in" from={resolutionCue} volume={0.28} />
      <Sfx name="chime-positive" from={lowerDebtCue} volume={0.28} />
      {/* P15 SFX */}
      <Sfx name="scale-up" from={amplifierCue} volume={0.28} />
      <Sfx name="error-buzz" from={messyCue} volume={0.28} />
      <Sfx name="chime-positive" from={structuredCue} volume={0.28} />

      {/* ================= P14: Code Is Rent, Not a Free Asset ================= */}
      <SceneBeat window={w14}>
        <div style={{ display: "grid", gridTemplateColumns: "1.24fr 1fr", gap: 30, alignItems: "center", paddingTop: 20 }}>
          {/* Left Ledger: Starts centered horizontally, glides left when SIG ROI enters */}
          <div style={{ transform: `translateX(${ledgerX}px)`, display: "flex", flexDirection: "column", gap: 20 }}>
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 22 }}>
              {/* Myth Card with animated diagonal strike */}
              <div style={{ position: "relative" }}>
                <Card
                  tone={frame >= assetCue ? "neutral" : "amber"}
                  padding={26}
                  style={{ height: 292, display: "flex", flexDirection: "column", justifyContent: "space-between", opacity: frame >= assetCue ? 0.6 : 1 }}
                >
                  <div>
                    <Pill tone="amber" size="sm">THE MYTH</Pill>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, marginTop: 18, lineHeight: 1.22 }}>
                      10,000 generated lines = free asset
                    </div>
                  </div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                    &ldquo;Ship it fast and move on.&rdquo;
                  </div>
                </Card>
                <div
                  style={{
                    position: "absolute",
                    left: "5%",
                    right: "5%",
                    top: "48%",
                    height: 6,
                    borderRadius: 999,
                    backgroundColor: TOKENS.colors.accentRose,
                    boxShadow: `0 0 14px ${TOKENS.colors.accentRoseGlow}`,
                    transform: `rotate(-5deg) scaleX(${progressBetween(frame, assetCue, assetCue + 22)})`,
                    transformOrigin: "left center",
                  }}
                />
              </div>

              {/* Reality Card */}
              <Card tone="rose" glow={frame >= rentCue} padding={26} style={{ height: 292, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <Pill tone="rose" size="sm">THE REALITY</Pill>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, marginTop: 18, lineHeight: 1.22 }}>
                    10,000 lines = multi-year maintenance rent
                  </div>
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.accentRose, fontWeight: 600 }}>
                  Recurring bills arrive every single year.
                </div>
              </Card>
            </div>

            {/* 3 Recurring Rent Chips synced to exact spoken words (clean fit, zero overflow) */}
            <div>
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 14,
                  fontWeight: 800,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.textMuted,
                  marginBottom: 10,
                  opacity: fadeIn(frame, rentCue, 14),
                }}
              >
                RECURRING ANNUAL OWNERSHIP RENT
              </div>
              <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 14 }}>
                {[
                  { label: "DEBUGGING", at: debuggingCue, Icon: Bug },
                  { label: "SECURITY PATCHING", at: patchingCue, Icon: ShieldAlert },
                  { label: "COGNITIVE LOAD", at: cognitiveCue, Icon: Cpu },
                ].map((chip) => (
                  <div key={chip.label} style={slideUpStyle(frame, fps, chip.at, 16)}>
                    <div
                      style={{
                        height: 60,
                        borderRadius: 16,
                        backgroundColor: TONE_STYLES.rose.bg,
                        border: `1.5px solid ${TONE_STYLES.rose.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 10,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 800,
                        color: TOKENS.colors.accentRose,
                      }}
                    >
                      <chip.Icon size={18} />
                      <span>{chip.label}</span>
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* McKinsey 2026 Budget Reality Strip */}
            <div style={slideUpStyle(frame, fps, mckinseyCue, 16)}>
              <Card tone="amber" padding={20} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 16 }}>
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentWarm, letterSpacing: "0.08em" }}>
                    MCKINSEY 2026 REPORT
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textPrimary, marginTop: 4, fontWeight: 600 }}>
                    Most tech budgets already go to keeping existing systems running — not fresh capabilities.
                  </div>
                </div>
              </Card>
            </div>
          </div>

          {/* Right Panel: SIG 2026 Maintainability ROI Dividends */}
          <div style={slideUpStyle(frame, fps, budgetsCue + 6, 22)}>
            <Card tone="emerald" glow padding={28} style={{ height: 530, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
              <div>
                <Pill tone="emerald" size="sm">SIG 2026 BENCHMARK · 30,000+ SYSTEMS</Pill>
                <div style={{ ...slideUpStyle(frame, fps, dividendsCue, 12), fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, marginTop: 12 }}>
                  Maintainability pays measurable dividends
                </div>
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
                {/* Metric 1: -30% Issue Resolution Time */}
                <div style={slideUpStyle(frame, fps, resolutionCue, 18)}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                    <AnimatedNumber from={0} to={30} progress={resProgress} prefix="−" suffix="%" tone="emerald" size={62} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>STRONG ARCHITECTURE</span>
                  </div>
                  <div style={{ fontSize: 21, fontWeight: 700, marginTop: 4 }}>Faster issue-resolution time</div>
                  <div style={{ height: 12, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.08)", overflow: "hidden", marginTop: 10 }}>
                    <div style={{ width: `${resProgress * 66}%`, height: "100%", borderRadius: 999, backgroundColor: TOKENS.colors.accentEmerald }} />
                  </div>
                </div>

                <div style={{ height: 1, backgroundColor: "rgba(255,255,255,0.12)" }} />

                {/* Metric 2: +72% Security Compliance */}
                <div style={slideUpStyle(frame, fps, lowerDebtCue, 18)}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                    <AnimatedNumber from={0} to={72} progress={compProgress} prefix="+" suffix="%" tone="emerald" size={62} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>LOW CODE DEBT</span>
                  </div>
                  <div style={{ fontSize: 21, fontWeight: 700, marginTop: 4 }}>Stronger security compliance</div>
                  <div style={{ height: 12, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.08)", overflow: "hidden", marginTop: 10 }}>
                    <div style={{ width: `${compProgress * 88}%`, height: "100%", borderRadius: 999, backgroundColor: TOKENS.colors.accentEmerald }} />
                  </div>
                </div>
              </div>
            </Card>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P15: AI Is a Structural Amplifier (Pixel-Locked Optical Prism) ================= */}
      <SceneBeat window={w15}>
        <div style={{ display: "flex", flexDirection: "column", gap: 18, alignItems: "center" }}>
          <SectionTitle title="AI Is a Structural Amplifier" tone="cyan" align="center" style={{ marginBottom: 0 }} />

          <div style={{ position: "relative", width: PRISM_W, height: PRISM_H }}>
            {/* Input Beam + Central Prism Group (starts centered +350px, glides left on "messy") */}
            <svg
              width={PRISM_W}
              height={PRISM_H}
              viewBox={`0 0 ${PRISM_W} ${PRISM_H}`}
              style={{ position: "absolute", inset: 0, overflow: "visible", pointerEvents: "none" }}
            >
              <defs>
                <radialGradient id="ch6-prism-halo" cx="50%" cy="50%" r="50%">
                  <stop offset="0%" stopColor={TOKENS.colors.accent} stopOpacity={0.34} />
                  <stop offset="100%" stopColor={TOKENS.colors.accent} stopOpacity={0} />
                </radialGradient>
                <linearGradient id="ch6-prism-fill" x1="0%" y1="0%" x2="100%" y2="100%">
                  <stop offset="0%" stopColor="#1E3A5F" />
                  <stop offset="100%" stopColor="#17243E" />
                </linearGradient>
              </defs>

              {/* Moving Left-to-Prism Input + Prism Diamond */}
              <g transform={`translate(${prismShiftX} 0)`}>
                {/* Input Habit Beam -> Prism Left Vertex (x=344, y=335) */}
                <SvgLink x1={30} y1={PRISM_CY} x2={338} y2={PRISM_CY} progress={inputBeamP} tone="cyan" strokeWidth={5.5} arrow />
                {inputBeamP > 0.8 ? (
                  <SvgPacket x1={40} y1={PRISM_CY} x2={330} y2={PRISM_CY} progress={pulse(frame, amplifierCue + 18, 56)} tone="cyan" radius={8.5} label="repo habits" />
                ) : null}

                {/* Ambient halo behind prism */}
                {prismGlow ? (
                  <circle cx={PRISM_CX} cy={PRISM_CY} r={215} fill="url(#ch6-prism-halo)" />
                ) : null}

                {/* Optical Diamond Prism */}
                <g transform={`translate(${PRISM_CX} ${PRISM_CY}) scale(${pulseScale}) translate(${-PRISM_CX} ${-PRISM_CY})`}>
                  <polygon
                    points={`${PRISM_CX},${PRISM_CY - 156} ${PRISM_CX + 148},${PRISM_CY} ${PRISM_CX},${PRISM_CY + 156} ${PRISM_CX - 148},${PRISM_CY}`}
                    fill="url(#ch6-prism-fill)"
                    stroke={TOKENS.colors.accent}
                    strokeWidth={3.5}
                  />
                  {/* Subtle inner facet reflection lines */}
                  <polygon
                    points={`${PRISM_CX},${PRISM_CY - 126} ${PRISM_CX + 118},${PRISM_CY} ${PRISM_CX},${PRISM_CY + 126} ${PRISM_CX - 118},${PRISM_CY}`}
                    fill="none"
                    stroke="rgba(56, 189, 248, 0.22)"
                    strokeWidth={1.5}
                  />
                </g>
              </g>

              {/* Upper Emerald Refracted Beam -> Top-Right Card (y=168) */}
              {upperBeamP > 0.01 ? (
                <g>
                  <SvgPathDraw d={UPPER_BEAM} progress={upperBeamP} tone="emerald" strokeWidth={14} opacity={0.16} />
                  <SvgPathDraw d={UPPER_BEAM} progress={upperBeamP} tone="emerald" strokeWidth={5.5} />
                  {upperBeamP > 0.92 ? (
                    <polygon
                      points={`${CARD_X - 4},${TOP_CARD_MID_Y} ${CARD_X - 18},${TOP_CARD_MID_Y - 7} ${CARD_X - 18},${TOP_CARD_MID_Y + 7}`}
                      fill={TOKENS.colors.accentEmerald}
                    />
                  ) : null}
                </g>
              ) : null}

              {/* Lower Rose Refracted Beam -> Bottom-Right Card (y=502) */}
              {lowerBeamP > 0.01 ? (
                <g>
                  <SvgPathDraw d={LOWER_BEAM} progress={lowerBeamP} tone="rose" strokeWidth={14} opacity={0.16} />
                  <SvgPathDraw d={LOWER_BEAM} progress={lowerBeamP} tone="rose" strokeWidth={5.5} />
                  {lowerBeamP > 0.92 ? (
                    <polygon
                      points={`${CARD_X - 4},${BOT_CARD_MID_Y} ${CARD_X - 18},${BOT_CARD_MID_Y - 7} ${CARD_X - 18},${BOT_CARD_MID_Y + 7}`}
                      fill={TOKENS.colors.accentRose}
                    />
                  ) : null}
                </g>
              ) : null}
            </svg>

            {/* Centered Text inside the Optical Prism (tracks prismShiftX identically) */}
            <div
              style={{
                position: "absolute",
                left: PRISM_CX - 125 + prismShiftX,
                top: PRISM_CY - 62,
                width: 250,
                height: 124,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                textAlign: "center",
                pointerEvents: "none",
              }}
            >
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 700, lineHeight: 1.15, color: TOKENS.colors.textPrimary }}>
                Autonomous Coding Agents
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.14em", color: TOKENS.colors.accent, marginTop: 8 }}>
                AMPLIFIER
              </div>
            </div>

            {/* Caption cleanly under the prism */}
            <div
              style={{
                position: "absolute",
                left: PRISM_CX - 230 + prismShiftX,
                top: PRISM_CY + 178,
                width: 460,
                textAlign: "center",
                fontSize: 19,
                lineHeight: 1.4,
                color: TOKENS.colors.textSecondary,
              }}
            >
              AI neither invents discipline nor destroys it — it amplifies the habits already in your repo.
            </div>

            {/* Top-Right Outcome Card: Well-Structured Repo -> Compounding Delivery Leverage */}
            <div style={{ position: "absolute", left: CARD_X, top: TOP_CARD_Y, width: CARD_W }}>
              <div style={slideUpStyle(frame, fps, structuredCue, 22)}>
                <Card tone="emerald" glow padding={28} style={{ height: CARD_H, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <Pill tone="emerald" size="md">
                      <TrendingUp size={18} />
                      <span>WELL-STRUCTURED REPO</span>
                    </Pill>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                      COMPOUNDING LEVERAGE
                    </span>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, lineHeight: 1.2 }}>
                    Automated contracts + structural tripwires + TDD refactoring
                  </div>
                  <div style={{ fontSize: 21, color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                    → Real delivery leverage compounding month after month
                  </div>
                </Card>
              </div>
            </div>

            {/* Bottom-Right Outcome Card: Messy Repo -> Compounding Debt & 2x Risk */}
            <div style={{ position: "absolute", left: CARD_X, top: BOT_CARD_Y, width: CARD_W }}>
              <div style={slideUpStyle(frame, fps, messyCue, 22)}>
                <Card tone="rose" glow={frame < structuredCue} padding={28} style={{ height: CARD_H, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <Pill tone="rose" size="md">
                      <TrendingDown size={18} />
                      <span>MESSY CODEBASE</span>
                    </Pill>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                      COMPOUNDING DEBT
                    </span>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, lineHeight: 1.2 }}>
                    Weak boundaries, tangled clones &amp; frozen legacy layers
                  </div>
                  <div style={{ fontSize: 21, color: TOKENS.colors.accentRose, fontWeight: 700 }}>
                    → Tech debt + context rot + 2× security risk at machine speed
                  </div>
                </Card>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
