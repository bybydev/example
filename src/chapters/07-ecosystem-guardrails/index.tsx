import React from "react";
import {
  Activity,
  ArrowLeftRight,
  CheckCircle2,
  CreditCard,
  Database,
  FileCode2,
  Lock,
  PowerOff,
  ShieldAlert,
  ShieldCheck,
  Wrench,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { BrandChip } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { GaugeRing, Pill, SceneBeat, StatCallout } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const EcosystemGuardrailsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p20 = clips[0];
  const p21 = clips[1];
  const p22 = clips[2];
  const p23 = clips[3];

  const b20 = clipRange(p20, chapter.startFrame, 0, 750);
  const b21 = clipRange(p21, chapter.startFrame, b20.end, 750);
  const b22 = clipRange(p22, chapter.startFrame, b21.end, 750);
  const b23 = clipRange(p23, chapter.startFrame, b22.end, 750);

  // Beat 20 cues
  const reliabilityCue = cueFrame(p20, "reliability", 320, chapter.startFrame);
  const executionCue = cueFrame(p20, "execution", 540, chapter.startFrame);
  const harnessCue = cueFrame(p20, "harness", 670, chapter.startFrame);
  const swapCue = cueFrame(p20, "swap", 740, chapter.startFrame);

  // Beat 21 cues
  const spinningCue = cueFrame(p21, "spinning", 120, chapter.startFrame);
  const brakesCue = cueFrame(p21, "brakes", 250, chapter.startFrame);
  const thresholdCue = cueFrame(p21, "threshold", 580, chapter.startFrame);
  const partialCue = cueFrame(p21, "partial", 700, chapter.startFrame);

  // Beat 22 cues
  const traceCue = cueFrame(p22, "structured", 200, chapter.startFrame);
  const consumedCue = cueFrame(p22, "consumed", 420, chapter.startFrame);
  const clusterCue = cueFrame(p22, "cluster", 650, chapter.startFrame);
  const permanentlyCue = cueFrame(p22, "permanently", 760, chapter.startFrame);

  // Beat 23 cues
  const greenCue = cueFrame(p23, "green", 260, chapter.startFrame);
  const migrationsCue = cueFrame(p23, "migrations", 340, chapter.startFrame);
  const gambleCue = cueFrame(p23, "gamble", 540, chapter.startFrame);
  const sleeplessCue = cueFrame(p23, "sleepless", 750, chapter.startFrame);

  const w20 = sceneWindow(frame, b20.start, b20.end);
  const w21 = sceneWindow(frame, b21.start, b21.end);
  const w22 = sceneWindow(frame, b22.start, b22.end);
  const w23 = sceneWindow(frame, b23.start, b23.end, { keepAtEnd: true });

  const budgetGaugeProgress = progressBetween(frame, spinningCue, thresholdCue);
  const tripped = frame >= thresholdCue;
  const firstPassPct = Math.round(
    interpolate(frame, [clusterCue, permanentlyCue + 24], [54, 78], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    })
  );

  return (
    <Stage
      chapterIndex="07"
      chapterTitle={chapter.title}
      tone={frame >= b23.start ? "emerald" : frame >= b21.start ? "amber" : "cyan"}
    >
      {/* Beat 20 SFX */}
      <Sfx name="pop-in" from={reliabilityCue} volume={0.3} />
      <Sfx name="data-blip" from={executionCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={harnessCue} volume={0.32} />
      <Sfx name="swish" from={swapCue} volume={0.3} />

      {/* Beat 21 SFX */}
      <Sfx name="clock-tick" from={spinningCue} durationInFrames={35} volume={0.2} />
      <Sfx name="thud-low" from={brakesCue} volume={0.32} />
      <Sfx name="toggle-off" from={thresholdCue} volume={0.34} />
      <Sfx name="success-ding" from={partialCue} durationInFrames={34} volume={0.3} />

      {/* Beat 22 SFX */}
      <Sfx name="slide" from={traceCue} durationInFrames={26} volume={0.26} />
      <Sfx name="tick-digital" from={consumedCue} volume={0.32} />
      <Sfx name="ping-radar" from={clusterCue} durationInFrames={30} volume={0.22} />
      <Sfx name="scale-up" from={permanentlyCue} volume={0.3} />

      {/* Beat 23 SFX */}
      <Sfx name="pop-in" from={greenCue} volume={0.3} />
      <Sfx name="thud-low" from={migrationsCue} volume={0.34} />
      <Sfx name="click-subtle" from={gambleCue} volume={0.28} />
      <Sfx name="chime-positive" from={sleeplessCue} durationInFrames={38} volume={0.3} />

      {/* BEAT 20: Modular Ecosystem Constellation (No SectionTitle) */}
      <SceneBeat window={w20}>
        <div style={{ display: "flex", flexDirection: "column", gap: 40, height: 830, justifyContent: "space-between" }}>
          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 36, flex: 1, alignItems: "stretch" }}>
            {/* Pillar 1: Real-World Patterns */}
            <div
              style={{
                padding: "34px 30px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= reliabilityCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                boxShadow: frame >= reliabilityCue ? `0 0 34px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <Pill tone="cyan" size="md" style={{ alignSelf: "flex-start" }}>
                01 · PROVEN PATTERNS
              </Pill>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Dark Factory Playbook
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                {[
                  { title: "StrongDM Dark Factory", sub: "Hidden holdouts + digital twin universe" },
                  { title: "Spec-Driven Loops", sub: "Markdown specs as durable source of truth" },
                  { title: "Fresh-Context Gates", sub: "Separate builder vs. skeptical reviewer" },
                ].map((item) => (
                  <div
                    key={item.title}
                    style={{
                      padding: "16px 18px",
                      borderRadius: 16,
                      backgroundColor: TOKENS.colors.surfaceMuted,
                      border: `1px solid ${TOKENS.colors.border}`,
                    }}
                  >
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accent }}>
                      {item.title}
                    </div>
                    <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                      {item.sub}
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* Pillar 2: Headless Workers */}
            <div
              style={{
                padding: "34px 30px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= executionCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                boxShadow: frame >= executionCue ? `0 0 34px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= executionCue ? 1 : 0.45,
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <Pill tone="emerald" size="md" style={{ alignSelf: "flex-start" }}>
                02 · SWAPPABLE WORKERS
              </Pill>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Headless Coding Agents
              </div>
              <div style={{ display: "flex", flexWrap: "wrap", gap: 14, marginTop: 6 }}>
                <BrandChip name="claude-code" size={26} tone="cyan" />
                <BrandChip name="openai" label="Codex CLI" size={26} tone="emerald" />
                <BrandChip name="cursor" size={26} tone="neutral" />
                <BrandChip name="antigravity" size={26} tone="cyan" />
                <Pill tone="emerald" size="md">
                  OpenHands
                </Pill>
                <Pill tone="neutral" size="md">
                  SWE-agent
                </Pill>
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: "auto", lineHeight: 1.45 }}>
                Swap any model or CLI worker when faster, cheaper releases drop — your specs and harness stay intact.
              </div>
            </div>

            {/* Pillar 3: Surrounding Harness */}
            <div
              style={{
                padding: "34px 30px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= harnessCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                boxShadow: frame >= harnessCue ? `0 0 34px ${TOKENS.colors.accentWarmGlow}` : "none",
                opacity: frame >= harnessCue ? 1 : 0.45,
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <Pill tone="amber" size="md" style={{ alignSelf: "flex-start" }}>
                03 · HARNESS INFRASTRUCTURE
              </Pill>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Boring, Reliable Tools
              </div>
              <div style={{ display: "flex", flexWrap: "wrap", gap: 14, marginTop: 6 }}>
                <BrandChip name="docker" size={26} tone="cyan" />
                <BrandChip name="github" label="GitHub Actions" size={26} tone="amber" />
                <BrandChip name="postgres" size={26} tone="cyan" />
                <BrandChip name="vercel" label="Preview Deploys" size={26} tone="neutral" />
                <Pill tone="emerald" size="md">
                  git worktree
                </Pill>
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: "auto", lineHeight: 1.45 }}>
                Built on primitives you already know — runs on a single laptop or a $10 VPS.
              </div>
            </div>
          </div>

          {/* Bottom Swappable Asset Banner */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 16,
              padding: "18px 32px",
              borderRadius: 18,
              backgroundColor: TONE_STYLES.cyan.bg,
              border: `2px solid ${frame >= swapCue ? TOKENS.colors.accent : TONE_STYLES.cyan.border}`,
              opacity: 0.35 + fadeIn(frame, swapCue, 14) * 0.65,
            }}
          >
            <ArrowLeftRight size={26} color={TOKENS.colors.accent} />
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
              Models are commodities. Your verification pipeline is the real compounding asset.
            </span>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 21: Token Budgets & Mechanical Circuit Breakers (No SectionTitle) */}
      <SceneBeat window={w21}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.05fr 0.95fr",
            gap: 54,
            alignItems: "center",
            height: 830,
          }}
        >
          {/* Left: Dual Telemetry Gauges */}
          <div style={slideUpStyle(frame, fps, b21.start + 4, 18)}>
            <div
              style={{
                padding: "40px 36px",
                borderRadius: 28,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${
                  tripped
                    ? TOKENS.colors.accentRose
                    : frame >= brakesCue
                      ? TOKENS.colors.accentWarm
                      : TOKENS.colors.border
                }`,
                boxShadow: tripped ? `0 0 42px ${TOKENS.colors.accentRoseGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 36,
                alignItems: "center",
              }}
            >
              <Pill tone={tripped ? "rose" : "amber"} size="lg">
                HARD MECHANICAL CIRCUIT BREAKERS
              </Pill>

              <div style={{ display: "flex", justifyContent: "space-around", width: "100%", gap: 24 }}>
                <GaugeRing
                  percent={100}
                  progress={budgetGaugeProgress}
                  tone={tripped ? "rose" : "amber"}
                  size={240}
                  strokeWidth={18}
                  valueLabel={tripped ? "$2.00" : `$${(budgetGaugeProgress * 2).toFixed(2)}`}
                  label="PER-TICKET DOLLAR CAP"
                />
                <GaugeRing
                  percent={100}
                  progress={budgetGaugeProgress}
                  tone={tripped ? "rose" : "cyan"}
                  size={240}
                  strokeWidth={18}
                  valueLabel={tripped ? "15m / 3×" : `${Math.round(budgetGaugeProgress * 15)}m`}
                  label="TIME & RETRY LIMIT"
                />
              </div>

              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, textAlign: "center" }}>
                Prevents one stubborn bug from burning your weekly budget before sunrise
              </div>
            </div>
          </div>

          {/* Right: Breaker Trip + Clean Draft Preservation */}
          <div style={slideUpStyle(frame, fps, b21.start + 10, 18)}>
            <div style={{ display: "flex", flexDirection: "column", gap: 28 }}>
              {/* Circuit Breaker Switch Card */}
              <div
                style={{
                  padding: "32px 32px",
                  borderRadius: 24,
                  backgroundColor: tripped ? TONE_STYLES.rose.bg : TOKENS.colors.surfaceMuted,
                  border: `2.5px solid ${tripped ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
                  <PowerOff size={42} color={tripped ? TOKENS.colors.accentRose : TOKENS.colors.textMuted} />
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, color: tripped ? TOKENS.colors.accentRose : TOKENS.colors.textMuted }}>
                      BREAKER STATE
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                      {tripped ? "TRIPPED · CONTAINER KILLED" : "ARMED & MONITORING"}
                    </div>
                  </div>
                </div>
                <Pill tone={tripped ? "rose" : "emerald"} size="md">
                  {tripped ? "OPEN" : "CLOSED"}
                </Pill>
              </div>

              {/* Clean Recovery Actions */}
              {[
                { label: "1. Kill Worker Container Cleanly", status: "STOPPED" },
                { label: "2. Save Partial Diff as Draft PR", status: "SAVED" },
                { label: "3. Log Exact Gate Failure Reason", status: "LOGGED" },
              ].map((step, idx) => {
                const done = frame >= partialCue + idx * 5;
                return (
                  <div
                    key={step.label}
                    style={{
                      padding: "20px 26px",
                      borderRadius: 18,
                      backgroundColor: done ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
                      border: `2px solid ${done ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                      opacity: done ? 1 : 0.4,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                    }}
                  >
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700 }}>
                      {step.label}
                    </span>
                    <Pill tone={done ? "emerald" : "neutral"} size="sm">
                      {done ? `${step.status} ✓` : "PENDING"}
                    </Pill>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 22: Observability & Structured Trace Waterfall (No SectionTitle) */}
      <SceneBeat window={w22}>
        <div style={{ display: "flex", flexDirection: "column", gap: 36, height: 830, justifyContent: "space-between" }}>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <Pill tone="cyan" size="lg">
              <Activity size={20} />
              STRUCTURED RUN TRACE · run-2026-042
            </Pill>
            <Pill tone="amber" size="md">
              30-SECOND ROOT-CAUSE DEBUGGING
            </Pill>
          </div>

          {/* Trace Span Waterfall */}
          <div
            style={{
              padding: "30px 34px",
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `1.5px solid ${TOKENS.colors.border}`,
              display: "flex",
              flexDirection: "column",
              gap: 18,
            }}
          >
            {[
              { step: "1. Spec Parse", model: "local", cost: "$0.00", leftPct: 0, widthPct: 10, tone: "cyan" as const },
              { step: "2. Plan Diff", model: "Frontier", cost: "$0.08", leftPct: 10, widthPct: 16, tone: "cyan" as const },
              { step: "3. Implement", model: "Fast Worker", cost: "$0.19", leftPct: 26, widthPct: 28, tone: "cyan" as const },
              { step: "4. CI Gate Fail", model: "Missing cache TTL", cost: "$0.00", leftPct: 54, widthPct: 14, tone: "rose" as const, isCluster: true },
              { step: "5. Targeted Fix", model: "Fast Worker", cost: "$0.14", leftPct: 68, widthPct: 18, tone: "amber" as const },
              { step: "6. Holdout + Review", model: "Verified ✓", cost: "$0.05", leftPct: 86, widthPct: 14, tone: "emerald" as const },
            ].map((span, idx) => {
              const st = TONE_STYLES[span.tone];
              const sp = springAt(frame, fps, stagger(traceCue, idx, 6));
              const highlightCluster = span.isCluster && frame >= clusterCue;
              return (
                <div
                  key={span.step}
                  style={{
                    display: "grid",
                    gridTemplateColumns: "250px 1fr 120px",
                    alignItems: "center",
                    gap: 20,
                    opacity: frame >= traceCue - 12 ? sp : 0.3,
                  }}
                >
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: highlightCluster ? TOKENS.colors.accentRose : TOKENS.colors.textPrimary }}>
                    {span.step}
                  </span>
                  <div style={{ position: "relative", height: 42, borderRadius: 10, backgroundColor: "rgba(255,255,255,0.04)" }}>
                    <div
                      style={{
                        position: "absolute",
                        left: `${span.leftPct}%`,
                        width: `${span.widthPct}%`,
                        top: 4,
                        bottom: 4,
                        borderRadius: 8,
                        backgroundColor: st.bg,
                        border: `2px solid ${st.main}`,
                        boxShadow: highlightCluster ? `0 0 26px ${st.glow}` : "none",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        fontWeight: 700,
                        color: st.main,
                        whiteSpace: "nowrap",
                        overflow: "hidden",
                        padding: "0 8px",
                      }}
                    >
                      {span.model}
                    </div>
                  </div>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      textAlign: "right",
                      color: frame >= consumedCue ? st.main : TOKENS.colors.textMuted,
                    }}
                  >
                    {span.cost}
                  </span>
                </div>
              );
            })}
          </div>

          {/* Weekly Compounding Stats Strip */}
          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 28 }}>
            <StatCallout
              label="AVG COST PER MERGED PR"
              value="$0.46"
              detail="Routed workers + $0 CI gates"
              tone="cyan"
            />
            <StatCallout
              label="FIRST-PASS MERGE RATE"
              value={`${firstPassPct}%`}
              detail="Up from 54% after weekly trace review"
              tone="emerald"
              glow={frame >= permanentlyCue}
            />
            <StatCallout
              label="AGENTS.MD COMPOUNDING"
              value="+4 Rules"
              detail="Every failure cluster fixed once forever"
              tone="amber"
              glow={frame >= clusterCue}
            />
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 23: Human Escalation Zones — Green / Amber / Red Matrix (keepAtEnd: true) */}
      <SceneBeat window={w23}>
        <div style={{ display: "flex", flexDirection: "column", gap: 34, height: 830, justifyContent: "space-between" }}>
          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 34, flex: 1 }}>
            {/* Green Lane (80%) */}
            <div
              style={{
                padding: "32px 30px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= greenCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                boxShadow: frame >= greenCue ? `0 0 34px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="emerald" size="md">
                  GREEN LANE
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                  ~80%
                </span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Autonomous Factory
              </div>
              {[
                { icon: Wrench, text: "Routine bug fixes" },
                { icon: FileCode2, text: "Unit & holdout tests" },
                { icon: CheckCircle2, text: "Interface polish & docs" },
                { icon: ShieldCheck, text: "Isolated internal refactors" },
              ].map((item) => (
                <div key={item.text} style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 22, color: TOKENS.colors.textPrimary }}>
                  <item.icon size={24} color={TOKENS.colors.accentEmerald} />
                  {item.text}
                </div>
              ))}
            </div>

            {/* Amber Lane */}
            <div
              style={{
                padding: "32px 30px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= gambleCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                opacity: frame >= gambleCue ? 1 : 0.45,
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="amber" size="md">
                  AMBER LANE
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                  SPOT CHECK
                </span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Draft + Closer Review
              </div>
              {[
                "New external API routes",
                "Performance & caching tweaks",
                "Adding third-party packages",
                "Cross-module refactors",
              ].map((text) => (
                <div key={text} style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 22, color: TOKENS.colors.textSecondary }}>
                  <ShieldAlert size={24} color={TOKENS.colors.accentWarm} />
                  {text}
                </div>
              ))}
            </div>

            {/* Red Zone (20%) */}
            <div
              style={{
                padding: "32px 30px",
                borderRadius: 26,
                backgroundColor: frame >= migrationsCue ? "rgba(251, 113, 133, 0.1)" : TOKENS.colors.surface,
                border: `2.5px solid ${frame >= migrationsCue ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
                boxShadow: frame >= migrationsCue ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 22,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="rose" size="md">
                  <Lock size={16} />
                  RED ZONE
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                  ~20%
                </span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
                Mandatory Human Gate
              </div>
              {[
                { icon: Database, text: "DB schema migrations" },
                { icon: Lock, text: "Auth & permission rules" },
                { icon: CreditCard, text: "Billing & payout logic" },
                { icon: ShieldAlert, text: "Destructive deletes / prod" },
              ].map((item) => (
                <div key={item.text} style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 22, color: TOKENS.colors.textPrimary }}>
                  <item.icon size={24} color={TOKENS.colors.accentRose} />
                  {item.text}
                </div>
              ))}
            </div>
          </div>

          {/* Bottom 80/20 Proportion Balance Bar */}
          <div style={{ opacity: 0.35 + fadeIn(frame, sleeplessCue, 14) * 0.65 }}>
            <div style={{ display: "flex", height: 56, borderRadius: 16, overflow: "hidden", border: `2px solid ${TOKENS.colors.borderStrong}` }}>
              <div style={{ width: "80%", backgroundColor: TONE_STYLES.emerald.bg, borderRight: `3px solid ${TOKENS.colors.accentRose}`, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                80% PREDICTABLE WORK — AUTOMATED WITH STRICT GATES
              </div>
              <div style={{ width: "20%", backgroundColor: TONE_STYLES.rose.bg, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                20% HUMAN FOCUS
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
