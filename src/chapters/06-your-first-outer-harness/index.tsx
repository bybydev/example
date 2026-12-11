import React from "react";
import {
  Compass,
  Cpu,
  Gauge,
  GitPullRequest,
  Layers,
  Play,
  Scale,
  Scissors,
  ShieldCheck,
  Stethoscope,
  Target,
  Wrench,
  X,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { NodeBox } from "../../ui/diagrams";
import { Pill, SceneBeat, SectionTitle, StepperBar } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const FOUR_STEPS = [
  { label: "1 · Thin Map" },
  { label: "2 · Pre-Commit Hooks" },
  { label: "3 · Live Sandbox" },
  { label: "4 · Ticket Evals" },
];

export const FirstOuterHarnessChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c13, c14, c15] = clips;
  const b13 = clipRange(c13, chapter.startFrame, 0, chapter.durationInFrames);
  const b14 = clipRange(c14, chapter.startFrame, b13.end, chapter.durationInFrames);
  const b15 = clipRange(c15, chapter.startFrame, b14.end, chapter.durationInFrames);
  const d13 = c13?.durationInFrames ?? 300;
  const d14 = c14?.durationInFrames ?? 300;
  const d15 = c15?.durationInFrames ?? 300;

  // P13 cues
  const firstCue = cueFrame(c13, "first", Math.round(d13 * 0.24), chapter.startFrame);
  const trimCue = cueFrame(c13, "trim", Math.round(d13 * 0.26), chapter.startFrame);
  const archCue = cueFrame(c13, "architecture", Math.round(d13 * 0.39), chapter.startFrame);
  const convCue = cueFrame(c13, "conventions", Math.round(d13 * 0.43), chapter.startFrame);
  const plansCue = cueFrame(c13, "plans", Math.round(d13 * 0.47), chapter.startFrame);
  const secondCue = cueFrame(c13, "second", Math.round(d13 * 0.5), chapter.startFrame);
  const hooksCue = cueFrame(c13, "hooks", Math.round(d13 * 0.67), chapter.startFrame);
  const remCue = cueFrame(c13, "remediation", Math.round(d13 * 0.71), chapter.startFrame);
  const afternoonCue = cueFrame(c13, "afternoon", Math.round(d13 * 0.83), chapter.startFrame);

  // P14 cues
  const launchCue = cueFrame(c14, "launch", Math.round(d14 * 0.23), chapter.startFrame);
  const testsCue = cueFrame(c14, "tests", Math.round(d14 * 0.28), chapter.startFrame);
  const logsCue = cueFrame(c14, "logs", Math.round(d14 * 0.34), chapter.startFrame);
  const sandboxCue = cueFrame(c14, "sandbox", Math.round(d14 * 0.39), chapter.startFrame);
  const fourthCue = cueFrame(c14, "fourth", Math.round(d14 * 0.46), chapter.startFrame);
  const ticketsCue = cueFrame(c14, "tickets", Math.round(d14 * 0.64), chapter.startFrame);
  const improvesCue = cueFrame(c14, "improves", Math.round(d14 * 0.73), chapter.startFrame);
  const trackCue = cueFrame(c14, "track", Math.round(d14 * 0.82), chapter.startFrame);
  const pruneCue = cueFrame(c14, "prune", Math.round(d14 * 0.91), chapter.startFrame);

  // P15 cues
  const removingCue = cueFrame(c15, "removing", Math.round(d15 * 0.29), chapter.startFrame);
  const policingCue = cueFrame(c15, "policing", Math.round(d15 * 0.46), chapter.startFrame);
  const intentCue = cueFrame(c15, "intent", Math.round(d15 * 0.61), chapter.startFrame);
  const invariantsCue = cueFrame(c15, "invariants", Math.round(d15 * 0.65), chapter.startFrame);
  const verifyCue = cueFrame(c15, "verification", Math.round(d15 * 0.7), chapter.startFrame);
  const tradeoffsCue = cueFrame(c15, "tradeoffs", Math.round(d15 * 0.77), chapter.startFrame);
  const freeingCue = cueFrame(c15, "freeing", Math.round(d15 * 0.9), chapter.startFrame);
  const confidenceCue = cueFrame(c15, "confidence", Math.round(d15 * 0.96), chapter.startFrame);

  const w13 = sceneWindow(frame, b13.start, b13.end);
  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end, { keepAtEnd: true });

  // P13 motion
  const step2Spring = springAt(frame, fps, secondCue, { damping: 20, stiffness: 105 });
  const step1X = interpolate(step2Spring, [0, 1], [398, 0]);
  const trimP = progressBetween(frame, trimCue, trimCue + 40);
  const lineCount = Math.round(interpolate(trimP, [0, 1], [1000, 100]));

  // P14 motion
  const step4Spring = springAt(frame, fps, fourthCue, { damping: 20, stiffness: 105 });
  const step3X = interpolate(step4Spring, [0, 1], [398, 0]);
  const evalLiftP = progressBetween(frame, improvesCue, improvesCue + 36);
  const pruneSlashP = progressBetween(frame, pruneCue, pruneCue + 20);

  // P15 smooth animated bandwidth transfer (amber Mechanical Policing drains 45% -> 0% into cyan offload track!)
  const removeSlashP = progressBetween(frame, removingCue, removingCue + 18);
  const mythFade = 1 - progressBetween(frame, policingCue, policingCue + 16);
  const policeDrainP = progressBetween(frame, policingCue, policingCue + 44);
  const policingPct = interpolate(policeDrainP, [0, 1], [45, 0]);
  const humanPct = interpolate(policeDrainP, [0, 1], [55, 100]);

  const humanPillars = [
    {
      title: "Product Intent",
      detail: "What problem is actually worth solving",
      icon: <Target size={26} color={TONE_STYLES.emerald.main} />,
      cue: intentCue,
    },
    {
      title: "Architectural Invariants",
      detail: "Non-negotiable system boundaries",
      icon: <Layers size={26} color={TONE_STYLES.emerald.main} />,
      cue: invariantsCue,
    },
    {
      title: "Verification Design",
      detail: "Tests, sandboxes & objective evals",
      icon: <ShieldCheck size={26} color={TONE_STYLES.emerald.main} />,
      cue: verifyCue,
    },
    {
      title: "High-Stakes Tradeoffs",
      detail: "Risk, cost, latency & product taste",
      icon: <Scale size={26} color={TONE_STYLES.emerald.main} />,
      cue: tradeoffsCue,
    },
  ];

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="cyan">
      {/* P13 SFX */}
      <Sfx name="slide" from={firstCue} volume={0.24} />
      <Sfx name="scale-down" from={trimCue} durationInFrames={36} volume={0.26} />
      <Sfx name="pop-in" from={secondCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={hooksCue} volume={0.24} />
      <Sfx name="success-ding" from={afternoonCue} durationInFrames={32} volume={0.28} />

      {/* P14 SFX */}
      <Sfx name="pop-in" from={launchCue} volume={0.24} />
      <Sfx name="pop-in" from={testsCue} volume={0.22} />
      <Sfx name="magnetic-snap" from={sandboxCue} volume={0.28} />
      <Sfx name="slide" from={fourthCue} volume={0.24} />
      <Sfx name="tick-digital" from={ticketsCue} volume={0.24} />
      <Sfx name="toggle-off" from={pruneCue} volume={0.28} />

      {/* P15 SFX */}
      <Sfx name="toggle-off" from={removingCue} volume={0.28} />
      <Sfx name="slide" from={policingCue} volume={0.24} />
      <Sfx name="pop-in" from={intentCue} volume={0.24} />
      <Sfx name="pop-in" from={invariantsCue} volume={0.24} />
      <Sfx name="pop-in" from={verifyCue} volume={0.24} />
      <Sfx name="pop-in" from={tradeoffsCue} volume={0.24} />
      <Sfx name="chime-positive" from={freeingCue} durationInFrames={36} volume={0.26} />

      {/* P13 — Steps 1 & 2 (Matched Card Heights + Unified 4-Step Stepper) */}
      <SceneBeat window={w13}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "flex-start",
            height: 972,
            paddingTop: 22,
          }}
        >
          <SectionTitle
            title="Your First Outer Harness: Start Today"
            tone="cyan"
            align="center"
            style={{ marginBottom: 20 }}
          />

          <div style={{ width: 1556 }}>
            <StepperBar
              steps={FOUR_STEPS}
              activeStep={frame >= secondCue ? 2 : frame >= firstCue ? 1 : 0}
              style={{ marginBottom: 28 }}
            />
          </div>

          {/* Opening sub-beat before "First" (0..245 = 8.2s) */}
          {frame < firstCue ? (
            <div
              style={{
                marginTop: 72,
                borderRadius: 28,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${TONE_STYLES.cyan.border}`,
                boxShadow: `0 0 40px ${TOKENS.colors.accentGlow}`,
                padding: "44px 64px",
                textAlign: "center",
                maxWidth: 1020,
              }}
            >
              <Pill tone="cyan" size="lg">
                NO SPRAWLING MULTI-AGENT FRAMEWORK REQUIRED
              </Pill>
              <div
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 40,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                  marginTop: 22,
                }}
              >
                Two focused repository upgrades deliver immediate reliability gains.
              </div>
            </div>
          ) : null}

          {/* Fixed-width 1556px row (760 + 36 + 760) — matched 424px card heights */}
          {frame >= firstCue ? (
            <div style={{ display: "flex", gap: 36, width: 1556, marginTop: 8 }}>
              <div style={{ width: 760, transform: `translateX(${step1X}px)` }}>
                <div style={slideUpStyle(frame, fps, firstCue, 24)}>
                  <NodeBox
                    tag="STEP 1 · FEEDFORWARD MAP"
                    title="Trim to a ~100-Line Map"
                    subtitle="Condense sprawling prose into a crisp index pointing to versioned docs."
                    tone="cyan"
                    glow
                    style={{
                      height: 432,
                      display: "flex",
                      flexDirection: "column",
                      justifyContent: "space-between",
                    }}
                  >
                    {/* Animated document condenser bar: 1,000 lines (rose) -> ~100 lines (cyan) */}
                    <div
                      style={{
                        marginTop: 18,
                        borderRadius: 16,
                        backgroundColor: TOKENS.colors.surfaceMuted,
                        border: `1.5px solid ${TOKENS.colors.border}`,
                        padding: "16px 20px",
                      }}
                    >
                      <div
                        style={{
                          display: "flex",
                          justifyContent: "space-between",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          fontWeight: 800,
                          marginBottom: 10,
                        }}
                      >
                        <span style={{ color: TOKENS.colors.textSecondary }}>AGENTS.md SIZE</span>
                        <span
                          style={{
                            color: trimP > 0.6 ? TOKENS.colors.accent : TONE_STYLES.rose.main,
                          }}
                        >
                          ~{lineCount} lines
                        </span>
                      </div>
                      <div
                        style={{
                          height: 22,
                          borderRadius: 999,
                          backgroundColor: "rgba(255,255,255,0.06)",
                          overflow: "hidden",
                        }}
                      >
                        <div
                          style={{
                            width: `${interpolate(trimP, [0, 1], [100, 16])}%`,
                            height: "100%",
                            borderRadius: 999,
                            backgroundColor:
                              trimP > 0.6 ? TOKENS.colors.accent : TONE_STYLES.rose.main,
                            boxShadow:
                              trimP > 0.6
                                ? `0 0 18px ${TOKENS.colors.accentGlow}`
                                : `0 0 18px ${TONE_STYLES.rose.glow}`,
                          }}
                        />
                      </div>
                    </div>

                    {/* 3 indexed pointer targets synced to "architecture", "conventions", "plans" */}
                    <div style={{ display: "flex", gap: 12, flexWrap: "wrap", marginTop: 14 }}>
                      {[
                        { label: "docs/architecture/", cue: archCue },
                        { label: "docs/conventions/", cue: convCue },
                        { label: "plans/active/", cue: plansCue },
                      ].map((ptr) =>
                        frame >= ptr.cue ? (
                          <div key={ptr.label} style={slideUpStyle(frame, fps, ptr.cue, 12)}>
                            <Pill tone="cyan" size="sm">
                              → {ptr.label}
                            </Pill>
                          </div>
                        ) : null
                      )}
                    </div>
                  </NodeBox>
                </div>
              </div>

              {frame >= secondCue ? (
                <div style={{ width: 760 }}>
                  <div style={slideUpStyle(frame, fps, secondCue, 24)}>
                    <NodeBox
                      tag="STEP 2 · DETERMINISTIC SENSORS"
                      title="Top 5 Review Comments → Pre-Commit Hooks"
                      subtitle="Turn recurring PR nitpicks into fast local checks that never drift."
                      tone="emerald"
                      glow
                      style={{
                        height: 432,
                        display: "flex",
                        flexDirection: "column",
                        justifyContent: "space-between",
                      }}
                    >
                      <div style={{ display: "flex", flexDirection: "column", gap: 10, marginTop: 14 }}>
                        {[
                          "1. Layer import boundary check",
                          "2. Schema migration validator",
                          "3. Env var & config contract lint",
                        ].map((chk) => (
                          <div
                            key={chk}
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 16,
                              color: TOKENS.colors.textPrimary,
                              backgroundColor: "rgba(52,211,153,0.08)",
                              border: `1px solid ${TONE_STYLES.emerald.border}`,
                              borderRadius: 10,
                              padding: "8px 14px",
                            }}
                          >
                            ✓ {chk}
                          </div>
                        ))}
                      </div>

                      <div
                        style={{
                          marginTop: 12,
                          display: "flex",
                          alignItems: "center",
                          gap: 10,
                          padding: "12px 16px",
                          borderRadius: 14,
                          backgroundColor: TONE_STYLES.emerald.bg,
                          border: `2px solid ${frame >= remCue ? TONE_STYLES.emerald.main : TONE_STYLES.emerald.border}`,
                          boxShadow:
                            frame >= remCue ? `0 0 26px ${TONE_STYLES.emerald.glow}` : "none",
                        }}
                      >
                        <Wrench size={20} color={TONE_STYLES.emerald.main} />
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 17,
                            color: TONE_STYLES.emerald.main,
                            fontWeight: 800,
                          }}
                        >
                          Actionable fix hint embedded in every failure message
                        </span>
                      </div>
                    </NodeBox>
                  </div>
                </div>
              ) : null}
            </div>
          ) : null}

          {frame >= afternoonCue ? (
            <div style={{ ...slideUpStyle(frame, fps, afternoonCue, 18), marginTop: 36 }}>
              <Pill tone="emerald" size="lg">
                Afternoon Setup · Permanent Mistake Elimination
              </Pill>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P14 — Steps 3 & 4 (Matched Heights + Real-Ticket Scoreboard + Telemetry Prune) */}
      <SceneBeat window={w14}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "flex-start",
            height: 972,
            paddingTop: 22,
          }}
        >
          <div style={{ width: 1556 }}>
            <StepperBar
              steps={FOUR_STEPS}
              activeStep={frame >= fourthCue ? 4 : 3}
              style={{ marginBottom: 34 }}
            />
          </div>

          <div style={{ display: "flex", gap: 36, width: 1556 }}>
            {/* Step 3 Card */}
            <div style={{ width: 760, transform: `translateX(${step3X}px)` }}>
              <NodeBox
                tag="STEP 3 · REPRODUCIBLE RUNTIME"
                title="Isolated Live App Sandbox"
                subtitle="Let every agent verify real behavior before opening a pull request."
                tone="cyan"
                glow
                style={{
                  height: 468,
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                {frame < launchCue ? (
                  <div
                    style={{
                      marginTop: 18,
                      height: 220,
                      borderRadius: 18,
                      border: `2px dashed ${TONE_STYLES.cyan.border}`,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 10,
                    }}
                  >
                    <Cpu size={32} color={TOKENS.colors.accent} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        letterSpacing: "0.09em",
                        color: TOKENS.colors.textSecondary,
                      }}
                    >
                      ISOLATED AGENT SANDBOX
                    </span>
                  </div>
                ) : (
                  <div style={{ marginTop: 16, display: "flex", flexDirection: "column", gap: 12 }}>
                    {[
                      {
                        cue: launchCue,
                        icon: <Play size={20} color={TONE_STYLES.emerald.main} />,
                        label: "Boot the Live Application",
                        cmd: "npm run dev -- --port=0",
                      },
                      {
                        cue: testsCue,
                        icon: <Stethoscope size={20} color={TONE_STYLES.emerald.main} />,
                        label: "Execute Targeted Tests",
                        cmd: "vitest run src/orders/",
                      },
                      {
                        cue: logsCue,
                        icon: <Gauge size={20} color={TONE_STYLES.emerald.main} />,
                        label: "Read Clean Runtime Logs",
                        cmd: "tail -n 80 .sandbox/app.log",
                      },
                    ].map((action) =>
                      frame >= action.cue ? (
                        <div
                          key={action.label}
                          style={{
                            ...slideUpStyle(frame, fps, action.cue, 16),
                            display: "flex",
                            alignItems: "center",
                            justifyContent: "space-between",
                            backgroundColor: TONE_STYLES.emerald.bg,
                            border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                            borderRadius: 14,
                            padding: "12px 18px",
                          }}
                        >
                          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                            {action.icon}
                            <span style={{ fontSize: 20, fontWeight: 700 }}>{action.label}</span>
                          </div>
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 14,
                              color: TOKENS.colors.textSecondary,
                            }}
                          >
                            {action.cmd}
                          </span>
                        </div>
                      ) : null
                    )}
                  </div>
                )}

                <div style={{ height: 46, display: "flex", justifyContent: "flex-end", alignItems: "center" }}>
                  {frame >= sandboxCue ? (
                    <div style={slideUpStyle(frame, fps, sandboxCue, 14)}>
                      <Pill tone="emerald" size="md">
                        <GitPullRequest size={17} />
                        Verified Before PR
                      </Pill>
                    </div>
                  ) : null}
                </div>
              </NodeBox>
            </div>

            {/* Step 4 Card — Real-Ticket Eval Suite with Visual Scoreboard */}
            {frame >= fourthCue ? (
              <div style={{ width: 760 }}>
                <div style={slideUpStyle(frame, fps, fourthCue, 24)}>
                  <NodeBox
                    tag="STEP 4 · PRODUCTION EVALS"
                    title="Real-Ticket Harness Eval Suite"
                    subtitle="Evaluate every hook & skill like production software — not vibes."
                    tone="emerald"
                    glow
                    style={{
                      height: 468,
                      display: "flex",
                      flexDirection: "column",
                      justifyContent: "space-between",
                    }}
                  >
                    {frame >= ticketsCue ? (
                      <div
                        style={{
                          ...slideUpStyle(frame, fps, ticketsCue, 18),
                          marginTop: 18,
                          borderRadius: 18,
                          backgroundColor: TOKENS.colors.surfaceMuted,
                          border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                          padding: "20px 24px",
                          display: "flex",
                          flexDirection: "column",
                          gap: 18,
                        }}
                      >
                        <div
                          style={{
                            display: "flex",
                            justifyContent: "space-between",
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 15,
                            fontWeight: 800,
                            color: TOKENS.colors.textSecondary,
                          }}
                        >
                          <span>BENCHMARK SUITE · 16 PAST TICKETS</span>
                          <span style={{ color: TONE_STYLES.emerald.main }}>NEW HOOK DIFF</span>
                        </div>

                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
                          <div
                            style={{
                              borderRadius: 14,
                              backgroundColor: TONE_STYLES.emerald.bg,
                              border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                              padding: "16px 18px",
                            }}
                          >
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 14,
                                color: TOKENS.colors.textSecondary,
                              }}
                            >
                              PASS RATE
                            </div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 38,
                                fontWeight: 800,
                                color: TONE_STYLES.emerald.main,
                                marginTop: 4,
                              }}
                            >
                              {Math.round(interpolate(evalLiftP, [0, 1], [68, 84]))}%
                            </div>
                            <div style={{ fontSize: 15, color: TONE_STYLES.emerald.main }}>
                              +16 pts verified
                            </div>
                          </div>

                          <div
                            style={{
                              borderRadius: 14,
                              backgroundColor: TONE_STYLES.cyan.bg,
                              border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                              padding: "16px 18px",
                            }}
                          >
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 14,
                                color: TOKENS.colors.textSecondary,
                              }}
                            >
                              TOKEN DELTA
                            </div>
                            <div
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 38,
                                fontWeight: 800,
                                color: TOKENS.colors.accent,
                                marginTop: 4,
                              }}
                            >
                              +{Math.round(interpolate(evalLiftP, [0, 1], [0, 9]))}%
                            </div>
                            <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary }}>
                              Worth the spend ✓
                            </div>
                          </div>
                        </div>
                      </div>
                    ) : (
                      <div
                        style={{
                          marginTop: 28,
                          fontSize: 21,
                          color: TOKENS.colors.textSecondary,
                          lineHeight: 1.5,
                        }}
                      >
                        Measure pass rates and token spend on real past repository tickets…
                      </div>
                    )}

                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 15,
                        color: TOKENS.colors.textSecondary,
                      }}
                    >
                      Keep controls that raise pass rates · Cut controls that only burn tokens
                    </div>
                  </NodeBox>
                </div>
              </div>
            ) : null}
          </div>

          {/* Usage Telemetry & Pruning Strip — mounts on "track" (82%), slashes 0-hit rules on "prune" (91%) */}
          {frame >= trackCue ? (
            <div style={{ ...slideUpStyle(frame, fps, trackCue, 18), marginTop: 34, width: 1320 }}>
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${frame >= pruneCue ? TONE_STYLES.emerald.border : TONE_STYLES.amber.border}`,
                  borderRadius: 20,
                  padding: "18px 28px",
                  boxShadow: "0 14px 32px rgba(0,0,0,0.32)",
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Scissors size={22} color={TONE_STYLES.amber.main} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    RULE TELEMETRY
                  </span>
                </div>

                <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                  <Pill tone="emerald" size="sm">
                    import-guard: 42 hits
                  </Pill>
                  <Pill tone="cyan" size="sm">
                    schema-check: 19 hits
                  </Pill>
                  <div style={{ position: "relative", display: "inline-flex" }}>
                    <Pill tone="rose" size="sm">
                      legacy-style-rule: 0 hits
                    </Pill>
                    {frame >= pruneCue ? (
                      <div
                        style={{
                          position: "absolute",
                          left: 6,
                          top: "50%",
                          height: 3.5,
                          width: `calc(${pruneSlashP * 100}% - 12px)`,
                          backgroundColor: TONE_STYLES.rose.main,
                        }}
                      />
                    ) : null}
                  </div>
                </div>

                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 800,
                    color: frame >= pruneCue ? TONE_STYLES.emerald.main : TONE_STYLES.amber.main,
                  }}
                >
                  {frame >= pruneCue ? "→ Pruned Before Rot ✓" : "Track Active Fires"}
                </span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P15 — True Animated Bandwidth Transfer + 4 Synced Human-Owned Pillars */}
      <SceneBeat window={w15}>
        <div style={{ position: "relative", width: 1760, height: 972, padding: "18px 40px 0" }}>
          <SectionTitle
            title="Directing Human Judgment Where It Matters"
            tone="emerald"
            align="center"
            style={{ marginBottom: 24 }}
          />

          {/* Top Animated Bandwidth Bar: Mechanical Policing smoothly drains 45% -> 0% as Human Judgment expands 55% -> 100% */}
          <div style={{ width: "100%" }}>
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 18,
                fontWeight: 800,
                marginBottom: 10,
              }}
            >
              <span style={{ color: TOKENS.colors.textSecondary }}>100% HUMAN ENGINEERING BANDWIDTH</span>
              <span
                style={{
                  color: frame >= policingCue ? TONE_STYLES.emerald.main : TONE_STYLES.amber.main,
                }}
              >
                {frame >= policingCue
                  ? `HIGH-LEVERAGE FOCUS: ${Math.round(humanPct)}%`
                  : "WITHOUT HARNESS: 45% LOST TO MECHANICAL POLICING"}
              </span>
            </div>

            <div
              style={{
                height: 112,
                borderRadius: 22,
                backgroundColor: TOKENS.colors.surfaceMuted,
                border: `2px solid ${frame >= policingCue ? TONE_STYLES.emerald.border : TOKENS.colors.borderStrong}`,
                padding: 10,
                display: "flex",
                gap: policingPct > 2 ? 10 : 0,
                overflow: "hidden",
              }}
            >
              {policingPct > 1 ? (
                <div
                  style={{
                    width: `${policingPct}%`,
                    height: "100%",
                    borderRadius: 14,
                    backgroundColor: TONE_STYLES.amber.bg,
                    border: `2px solid ${TONE_STYLES.amber.main}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    overflow: "hidden",
                  }}
                >
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 20,
                      fontWeight: 800,
                      color: TONE_STYLES.amber.main,
                      whiteSpace: "nowrap",
                    }}
                  >
                    Mechanical Policing ({Math.round(policingPct)}%)
                  </span>
                </div>
              ) : null}

              <div
                style={{
                  width: `${humanPct}%`,
                  height: "100%",
                  borderRadius: 14,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  boxShadow: frame >= policingCue ? `0 0 28px ${TONE_STYLES.emerald.glow}` : "none",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  overflow: "hidden",
                }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 22,
                    fontWeight: 800,
                    color: TONE_STYLES.emerald.main,
                    whiteSpace: "nowrap",
                  }}
                >
                  Human Engineering Judgment ({Math.round(humanPct)}%)
                </span>
              </div>
            </div>
          </div>

          {/* Myth Pill ("Replace Humans") — fades smoothly once policing offload starts */}
          {frame >= removingCue && mythFade > 0.01 ? (
            <div
              style={{
                position: "absolute",
                top: 294,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
                opacity: mythFade,
                pointerEvents: "none",
              }}
            >
              <div style={slideUpStyle(frame, fps, removingCue, 16)}>
                <div
                  style={{
                    position: "relative",
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 12,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${TONE_STYLES.rose.border}`,
                    borderRadius: 999,
                    padding: "12px 28px",
                  }}
                >
                  <X size={20} color={TONE_STYLES.rose.main} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 24,
                      fontWeight: 700,
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    Myth: “Remove Humans Completely”
                  </span>
                  <div
                    style={{
                      position: "absolute",
                      left: 18,
                      top: "50%",
                      height: 3.5,
                      width: `calc(${removeSlashP * 100}% - 36px)`,
                      backgroundColor: TONE_STYLES.rose.main,
                    }}
                  />
                </div>
              </div>
            </div>
          ) : null}

          {/* Offloaded Cyan Automation Track — slides in smoothly as amber drains */}
          {frame >= policingCue ? (
            <div
              style={{
                ...slideUpStyle(frame, fps, policingCue + 6, 16),
                marginTop: 20,
                borderRadius: 16,
                backgroundColor: TONE_STYLES.cyan.bg,
                border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                padding: "14px 26px",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <Compass size={22} color={TOKENS.colors.accent} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 800,
                    color: TOKENS.colors.accent,
                  }}
                >
                  OFFLOADED TO HARNESS ↓
                </span>
              </div>
              <span style={{ fontSize: 19, fontWeight: 600, color: TOKENS.colors.textPrimary }}>
                Deterministic Scripts · Custom Linters · Self-Correcting Verification Loops
              </span>
            </div>
          ) : null}

          {/* 4 Human-Owned Pillars synced 1-to-1 to "intent", "invariants", "verification", "tradeoffs" */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(4, 1fr)",
              gap: 24,
              marginTop: 28,
            }}
          >
            {humanPillars.map((pillar, i) => (
              <div key={pillar.title} style={{ height: 238 }}>
                {frame >= pillar.cue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, pillar.cue, 20),
                      height: 238,
                      borderRadius: 24,
                      backgroundColor: TOKENS.colors.surface,
                      border: `2px solid ${TONE_STYLES.emerald.border}`,
                      padding: "24px 24px",
                      boxShadow: `0 0 28px ${TONE_STYLES.emerald.glow}`,
                      display: "flex",
                      flexDirection: "column",
                      justifyContent: "space-between",
                    }}
                  >
                    <div
                      style={{
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 14,
                          fontWeight: 800,
                          letterSpacing: "0.09em",
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        HUMAN-OWNED 0{i + 1}
                      </span>
                      {pillar.icon}
                    </div>
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 28,
                          fontWeight: 700,
                          lineHeight: 1.2,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {pillar.title}
                      </div>
                      <div
                        style={{
                          fontSize: 17,
                          color: TOKENS.colors.textSecondary,
                          marginTop: 8,
                          lineHeight: 1.35,
                        }}
                      >
                        {pillar.detail}
                      </div>
                    </div>
                  </div>
                ) : null}
              </div>
            ))}
          </div>

          {/* Closing Banner — enters on "freeing" (3.6s settle), pulses glow on "confidence" */}
          {frame >= freeingCue ? (
            <div style={{ display: "flex", justifyContent: "center", marginTop: 28 }}>
              <div
                style={{
                  ...slideUpStyle(frame, fps, freeingCue, 18),
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 12,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "14px 34px",
                  boxShadow:
                    frame >= confidenceCue
                      ? `0 0 42px ${TONE_STYLES.emerald.glow}`
                      : `0 0 24px ${TONE_STYLES.emerald.glow}`,
                }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 22,
                    fontWeight: 800,
                    color: TONE_STYLES.emerald.main,
                  }}
                >
                  ↑ Steer Much Larger Systems With Confidence
                </span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
