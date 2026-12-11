import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { AnimatedNumber, Card, Pill, SceneBeat } from "../../ui/primitives";
import { SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const TAX_CURVE = "M 56 176 C 360 174, 670 164, 930 132 C 1150 104, 1300 62, 1408 26";
const TAX_AREA = `${TAX_CURVE} L 1408 188 L 56 188 Z`;

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);

  const promiseCue = cueFrame(clip, "promise", 81, chapter.startFrame);
  const speedCue = cueFrame(clip, "speed", 223, chapter.startFrame);
  const auditCue = cueFrame(clip, "audit", 271, chapter.startFrame);
  const duplicationCue = cueFrame(clip, "duplication", 509, chapter.startFrame);
  const refactoringCue = cueFrame(clip, "refactoring", 583, chapter.startFrame);
  const linesCue = cueFrame(clip, "lines", 699, chapter.startFrame);
  const quietlyCue = cueFrame(clip, "quietly", 756, chapter.startFrame);
  const debtCue = cueFrame(clip, "debt", 896, chapter.startFrame);
  const slowerCue = cueFrame(clip, "slower", 971, chapter.startFrame);
  const costlierCue = cueFrame(clip, "costlier", 987, chapter.startFrame);
  const harderCue = cueFrame(clip, "harder", 1015, chapter.startFrame);
  const compoundingCue = cueFrame(clip, "compounding", 1036, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { fadeInFrames: 0, keepAtEnd: true });

  // Progressive vertical reframing: start vertically centered on the 50x promise, glide up as ledger & debt bill arrive
  const ledgerLift = springAt(frame, fps, duplicationCue, { damping: 20, stiffness: 115, mass: 1 });
  const debtLift = springAt(frame, fps, debtCue, { damping: 20, stiffness: 115, mass: 1 });
  const stackOffsetY =
    interpolate(ledgerLift, [0, 1], [235, 112]) - interpolate(debtLift, [0, 1], [0, 112]);

  // Speedometer needle sweeps smoothly from 1x -> 50x during opening promise
  const gaugeProgress = interpolate(frame, [beat.start, speedCue], [0.12, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const needleAngle = interpolate(gaugeProgress, [0, 1], [-125, 125]);
  const speedValue = interpolate(gaugeProgress, [0, 1], [1, 50]);

  const dupProgress = progressBetween(frame, duplicationCue, duplicationCue + 40);
  const refProgress = progressBetween(frame, refactoringCue, refactoringCue + 40);
  const refBarPct = interpolate(refProgress, [0, 1], [88, 26], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const curveProgress = interpolate(frame, [debtCue + 6, compoundingCue + 32], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.inOut(Easing.quad),
  });
  const areaRevealX = interpolate(curveProgress, [0, 1], [56, 1416]);

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={promiseCue} volume={0.3} />
      <Sfx name="data-blip" from={auditCue} volume={0.24} />
      <Sfx name="glitch-short" from={duplicationCue} volume={0.3} />
      <Sfx name="scale-down" from={refactoringCue} volume={0.3} />
      <Sfx name="thud-low" from={debtCue} volume={0.32} />

      <SceneBeat window={window}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 20,
            transform: `translateY(${stackOffsetY}px)`,
          }}
        >
          {/* Tier 1: Hero 50x Speedometer Banner + Rapid Commit Track */}
          <div style={{ width: 1480, display: "flex", flexDirection: "column", alignItems: "center", gap: 14 }}>
            <Card
              tone={frame >= duplicationCue ? "neutral" : "cyan"}
              glow={frame < duplicationCue}
              padding={22}
              style={{
                width: 1480,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 32,
                paddingLeft: 34,
                paddingRight: 36,
              }}
            >
              {/* Bespoke SVG Radial Speedometer */}
              <div style={{ display: "flex", alignItems: "center", gap: 26 }}>
                <svg width={132} height={106} viewBox="0 0 132 106" style={{ flexShrink: 0, overflow: "visible" }}>
                  <defs>
                    <linearGradient id="hook-speed-grad" x1="0%" y1="0%" x2="100%" y2="0%">
                      <stop offset="0%" stopColor={TOKENS.colors.accent} />
                      <stop offset="70%" stopColor={TOKENS.colors.accentEmerald} />
                      <stop offset="100%" stopColor={TOKENS.colors.accentWarm} />
                    </linearGradient>
                  </defs>
                  {/* Track arc */}
                  <path
                    d="M 18 88 A 50 50 0 1 1 114 88"
                    fill="none"
                    stroke="rgba(255,255,255,0.1)"
                    strokeWidth={11}
                    strokeLinecap="round"
                  />
                  {/* Active speed arc */}
                  <path
                    d="M 18 88 A 50 50 0 1 1 114 88"
                    fill="none"
                    stroke="url(#hook-speed-grad)"
                    strokeWidth={11}
                    strokeLinecap="round"
                    pathLength={1}
                    strokeDasharray={1}
                    strokeDashoffset={1 - gaugeProgress}
                  />
                  {/* Tick marks */}
                  {[-120, -60, 0, 60, 120].map((deg) => (
                    <line
                      key={deg}
                      x1={66}
                      y1={14}
                      x2={66}
                      y2={21}
                      stroke="rgba(255,255,255,0.35)"
                      strokeWidth={2}
                      transform={`rotate(${deg} 66 64)`}
                    />
                  ))}
                  {/* Sweeping needle */}
                  <g transform={`rotate(${needleAngle} 66 64)`}>
                    <line
                      x1={66}
                      y1={64}
                      x2={66}
                      y2={24}
                      stroke={TOKENS.colors.textPrimary}
                      strokeWidth={3.5}
                      strokeLinecap="round"
                    />
                  </g>
                  <circle cx={66} cy={64} r={6.5} fill={TOKENS.colors.accent} stroke={TOKENS.colors.background} strokeWidth={2} />
                  <text
                    x={66}
                    y={98}
                    textAnchor="middle"
                    fill={TOKENS.colors.accent}
                    fontFamily={TOKENS.fonts.mono}
                    fontSize={22}
                    fontWeight={900}
                  >
                    {Math.round(speedValue)}×
                  </text>
                </svg>

                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      fontWeight: 800,
                      letterSpacing: "0.14em",
                      color: TOKENS.colors.accent,
                    }}
                  >
                    AUTONOMOUS CODING · 50× SPEED PROMISE
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 48,
                      fontWeight: 700,
                      lineHeight: 1.08,
                      marginTop: 6,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Ship software at{" "}
                    <span style={{ color: TOKENS.colors.accent }}>fifty times</span> human speed?
                  </div>
                </div>
              </div>

              {/* Right status cluster */}
              <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 10, flexShrink: 0 }}>
                <div style={slideUpStyle(frame, fps, promiseCue, 12)}>
                  <Pill tone="emerald" size="sm">FLEETS OF AGENTS · LIVE</Pill>
                </div>
                <div style={slideUpStyle(frame, fps, auditCue, 12)}>
                  <Pill tone="cyan" size="sm">AUDITED · 623M CODE CHANGES</Pill>
                </div>
              </div>
            </Card>

            {/* Rapid emerald feature-commit ticks (fixed height, zero jump) */}
            <div style={{ height: 28, width: 1480, display: "flex", alignItems: "center", justifyContent: "space-between", gap: 8, padding: "0 12px" }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 700, letterSpacing: "0.08em", color: TOKENS.colors.textMuted, flexShrink: 0 }}>
                COMMIT STREAM
              </span>
              <div style={{ display: "flex", alignItems: "center", gap: 8, flex: 1, justifyContent: "center" }}>
                {Array.from({ length: 30 }).map((_, i) => {
                  const on = frame >= promiseCue + i * 2;
                  const shiftedToDebt = frame >= debtCue && i > 18;
                  const dotColor = shiftedToDebt
                    ? TOKENS.colors.accentRose
                    : on
                      ? TOKENS.colors.accentEmerald
                      : "rgba(255,255,255,0.08)";
                  return (
                    <div
                      key={i}
                      style={{
                        width: 28,
                        height: 11,
                        borderRadius: 999,
                        backgroundColor: dotColor,
                        boxShadow: on
                          ? `0 0 10px ${shiftedToDebt ? TOKENS.colors.accentRoseGlow : TOKENS.colors.accentEmeraldGlow}`
                          : "none",
                        opacity: on ? 0.65 + 0.35 * Math.sin(frame * 0.2 + i * 0.55) : 0.45,
                      }}
                    />
                  );
                })}
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 13,
                  fontWeight: 800,
                  letterSpacing: "0.06em",
                  color: frame >= debtCue ? TOKENS.colors.accentRose : TOKENS.colors.accentEmerald,
                  flexShrink: 0,
                }}
              >
                {frame >= debtCue ? "DEBT ACCUMULATING" : frame >= promiseCue ? "SHIPPING FAST" : "STANDBY"}
              </span>
            </div>
          </div>

          {/* Tier 2: Split Ledger (+81% Duplication vs -70% Refactoring) */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, width: 1480 }}>
            <div style={slideUpStyle(frame, fps, duplicationCue, 28)}>
              <Card tone="rose" glow={frame >= duplicationCue} padding={26} style={{ height: 248, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.09em", color: TOKENS.colors.accentRose }}>
                        DUPLICATED BLOCKS
                      </div>
                      <div style={{ fontSize: 17, color: TOKENS.colors.textMuted, marginTop: 3 }}>
                        GitClear 2026 · 623M changes audited
                      </div>
                    </div>
                    <AnimatedNumber from={0} to={81} progress={dupProgress} prefix="+" suffix="%" tone="rose" size={68} />
                  </div>

                  {/* Bar with baseline tick */}
                  <div style={{ position: "relative", height: 26, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", border: `1px solid ${TOKENS.colors.border}`, overflow: "hidden", marginTop: 18 }}>
                    <div
                      style={{
                        width: `${dupProgress * 92}%`,
                        height: "100%",
                        background: `linear-gradient(90deg, rgba(251,113,133,0.65), ${TOKENS.colors.accentRose})`,
                        boxShadow: `0 0 18px ${TOKENS.colors.accentRoseGlow}`,
                        borderRadius: 999,
                      }}
                    />
                  </div>
                </div>

                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                    Copy-paste code blocks surged industry-wide
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 700,
                      color: TOKENS.colors.accentRose,
                      opacity: fadeIn(frame, linesCue, 14),
                    }}
                  >
                    + FRESH LINES EFFORTLESS
                  </span>
                </div>
              </Card>
            </div>

            <div style={slideUpStyle(frame, fps, refactoringCue, 28)}>
              <Card tone="amber" glow={frame >= refactoringCue} padding={26} style={{ height: 248, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.09em", color: TOKENS.colors.accentWarm }}>
                        DELIBERATE REFACTORING
                      </div>
                      <div style={{ fontSize: 17, color: TOKENS.colors.textMuted, marginTop: 3 }}>
                        Moved &amp; consolidated code share
                      </div>
                    </div>
                    <AnimatedNumber from={0} to={70} progress={refProgress} prefix="−" suffix="%" tone="amber" size={68} />
                  </div>

                  <div style={{ position: "relative", height: 26, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", border: `1px solid ${TOKENS.colors.border}`, overflow: "hidden", marginTop: 18 }}>
                    {/* Ghost baseline marker showing prior 88% width */}
                    <div
                      style={{
                        position: "absolute",
                        left: "88%",
                        top: 0,
                        bottom: 0,
                        width: 2,
                        backgroundColor: "rgba(245,158,11,0.45)",
                      }}
                    />
                    <div
                      style={{
                        width: `${refBarPct}%`,
                        height: "100%",
                        background: `linear-gradient(90deg, rgba(245,158,11,0.65), ${TOKENS.colors.accentWarm})`,
                        boxShadow: `0 0 18px ${TOKENS.colors.accentWarmGlow}`,
                        borderRadius: 999,
                      }}
                    />
                  </div>
                </div>

                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                    Cleanup collapsed as generation sped up
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 700,
                      color: TOKENS.colors.accentWarm,
                      opacity: fadeIn(frame, quietlyCue, 14),
                    }}
                  >
                    → WRITE-ONLY REPOS
                  </span>
                </div>
              </Card>
            </div>
          </div>

          {/* Tier 3: Compounding Hidden-Tax Curve */}
          <div style={{ width: 1480, ...slideUpStyle(frame, fps, debtCue, 24) }}>
            <div
              style={{
                height: 224,
                position: "relative",
                backgroundColor: TOKENS.colors.surface,
                border: `1.5px solid ${TONE_STYLES.rose.border}`,
                borderRadius: 24,
                boxShadow: `0 0 42px ${TOKENS.colors.accentRoseGlow}, 0 18px 40px rgba(0,0,0,0.35)`,
                overflow: "hidden",
              }}
            >
              <svg width={1480} height={224} viewBox="0 0 1480 224" style={{ position: "absolute", inset: 0 }}>
                <defs>
                  <linearGradient id="hook-tax-fill" x1="0%" y1="0%" x2="0%" y2="100%">
                    <stop offset="0%" stopColor={TOKENS.colors.accentRose} stopOpacity={0.34} />
                    <stop offset="100%" stopColor={TOKENS.colors.accentRose} stopOpacity={0.02} />
                  </linearGradient>
                  <clipPath id="hook-tax-clip">
                    <rect x={0} y={0} width={areaRevealX} height={224} />
                  </clipPath>
                </defs>
                {/* Horizontal grid lines */}
                {[52, 98, 144, 188].map((y) => (
                  <line key={y} x1={56} y1={y} x2={1424} y2={y} stroke="rgba(255,255,255,0.06)" strokeWidth={1.5} />
                ))}
                {/* Filled area under compounding curve */}
                <path d={TAX_AREA} fill="url(#hook-tax-fill)" clipPath="url(#hook-tax-clip)" />
                {/* Soft outer glow + crisp primary stroke */}
                <SvgPathDraw d={TAX_CURVE} progress={curveProgress} tone="rose" strokeWidth={16} opacity={0.16} />
                <SvgPathDraw d={TAX_CURVE} progress={curveProgress} tone="rose" strokeWidth={5.5} />
                {/* Endpoint callout dot */}
                {curveProgress > 0.94 ? (
                  <g>
                    <circle cx={1408} cy={26} r={16} fill={TOKENS.colors.accentRoseGlow} />
                    <circle cx={1408} cy={26} r={7} fill={TOKENS.colors.accentRose} stroke={TOKENS.colors.textPrimary} strokeWidth={2.5} />
                  </g>
                ) : null}
              </svg>

              <div style={{ position: "absolute", left: 32, top: 22, display: "flex", flexDirection: "column", gap: 10 }}>
                <Pill tone="rose" size="md">WRITE-ONLY CODEBASE · HIDDEN TAX ACCUMULATING</Pill>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, paddingLeft: 4 }}>
                  Unbudgeted technical debt generated at machine pace
                </div>
              </div>

              <div style={{ position: "absolute", left: 32, bottom: 20, display: "flex", alignItems: "center", gap: 12 }}>
                <div style={slideUpStyle(frame, fps, slowerCue, 12)}>
                  <Pill tone="rose" size="sm">SLOWER</Pill>
                </div>
                <div style={slideUpStyle(frame, fps, costlierCue, 12)}>
                  <Pill tone="amber" size="sm">COSTLIER</Pill>
                </div>
                <div style={slideUpStyle(frame, fps, harderCue, 12)}>
                  <Pill tone="rose" size="sm">HARDER TO SHIP</Pill>
                </div>
              </div>

              <div
                style={{
                  position: "absolute",
                  right: 32,
                  bottom: 22,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 15,
                  fontWeight: 800,
                  letterSpacing: "0.08em",
                  color: TOKENS.colors.accentRose,
                  opacity: fadeIn(frame, compoundingCue, 14),
                }}
              >
                COMPOUNDING BILL →
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
