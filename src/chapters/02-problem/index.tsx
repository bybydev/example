import React from "react";
import { BookOpen, Coins, EyeOff, GitFork, Layers } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgPathDraw } from "../../ui/diagrams";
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
import { AnimatedNumber, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const PRELOADED_WORKFLOWS = [
  "PR",
  "PDF",
  "SQL",
  "Deploy",
  "Docs",
  "Lint",
  "TF",
  "API",
  "Sec",
  "Auth",
  "Logs",
  "CI",
  "CSS",
  "QA",
  "Ops",
];

const SHELF_PLAYBOOKS = [
  { id: "pdf-reports", label: "pdf-reports", color: TOKENS.colors.textMuted },
  { id: "sql-tuning", label: "sql-tuning", color: TOKENS.colors.accentEmerald },
  { id: "pr-review", label: "pr-review", color: TOKENS.colors.textMuted },
  { id: "release-notes", label: "release-notes", color: TOKENS.colors.textMuted },
  { id: "terraform-audit", label: "terraform-audit", color: TOKENS.colors.textMuted },
  { id: "ui-tests", label: "ui-tests", color: TOKENS.colors.textMuted },
];

export const ProblemChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p2 = clips[0];
  const p3 = clips[1];
  const p4 = clips[2];

  const b2 = clipRange(p2, chapter.startFrame, 0, 760);
  const b3 = clipRange(p3, chapter.startFrame, b2.end, 760);
  const b4 = clipRange(p4, chapter.startFrame, b3.end, 760);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end);
  const w4 = sceneWindow(frame, b4.start, b4.end, { keepAtEnd: true });

  // Beat 2 cues
  const taxesCue = cueFrame(p2, "taxes", 260, chapter.startFrame);
  const tokenCue = cueFrame(p2, "token", 370, chapter.startFrame);
  const collideCue = cueFrame(p2, "collide", 520, chapter.startFrame);
  const fadesCue = cueFrame(p2, "fades", 680, chapter.startFrame);

  // Beat 3 cues
  const workflowsCue = cueFrame(p3, "workflows", 90, chapter.startFrame);
  const vanishCue = cueFrame(p3, "vanish", 330, chapter.startFrame);
  const retryCue = cueFrame(p3, "retry", 510, chapter.startFrame);
  const crowdingCue = cueFrame(p3, "crowding", 610, chapter.startFrame);

  // Beat 4 cues
  const indexCue = cueFrame(p4, "index", 210, chapter.startFrame);
  const shelfCue = cueFrame(p4, "shelf", 390, chapter.startFrame);
  const disciplineCue = cueFrame(p4, "discipline", 540, chapter.startFrame);

  // Beat 2 animation states
  const c1Active = frame >= tokenCue;
  const c2Active = frame >= collideCue;
  const c3Active = frame >= fadesCue;
  const taxDrain = progressBetween(frame, tokenCue, tokenCue + 55);
  const curveDraw = progressBetween(frame, fadesCue - 6, fadesCue + 36);

  // Beat 3 animation states
  const fillProgress = progressBetween(frame, workflowsCue, vanishCue + 25);
  const visibleSlices = Math.round(fillProgress * PRELOADED_WORKFLOWS.length);
  const retryActive = frame >= retryCue;
  const crowdingActive = frame >= crowdingCue;

  // Beat 4 animation states
  const indexActive = frame >= indexCue;
  const pullSpring = springAt(frame, fps, shelfCue, { damping: 14, stiffness: 130 });
  const beamProgress = progressBetween(frame, shelfCue - 6, shelfCue + 16);
  const badgeOpacity = fadeIn(frame, disciplineCue, 14);

  return (
    <Stage chapterIndex="02" chapterTitle="Why Mega-Prompts Break Down" tone="rose">
      {/* Beat 2 SFX (no opening whoosh — under brand sting exit) */}
      <Sfx name="pop-in" from={taxesCue} volume={0.3} />
      <Sfx name="cash-chime" from={tokenCue} durationInFrames={42} volume={0.26} />
      <Sfx name="glitch-short" from={collideCue} volume={0.32} />
      <Sfx name="scale-down" from={fadesCue} durationInFrames={45} volume={0.28} />

      {/* Beat 3 SFX */}
      <Sfx name="tick-digital" from={workflowsCue} volume={0.28} />
      <Sfx name="thud-low" from={vanishCue} volume={0.36} />
      <Sfx name="click-subtle" from={retryCue} volume={0.28} />
      <Sfx name="pop-in" from={crowdingCue} volume={0.32} />

      {/* Beat 4 SFX */}
      <Sfx name="pop-in" from={indexCue} volume={0.3} />
      <Sfx name="slide" from={shelfCue} durationInFrames={32} volume={0.28} />
      <Sfx name="chime-positive" from={disciplineCue} durationInFrames={45} volume={0.32} />

      {/* BEAT 2: Three Silent Taxes (Open-Canvas 3-Column Thesis) */}
      <SceneBeat window={w2}>
        <div style={{ display: "flex", flexDirection: "column", gap: 46 }}>
          <div style={slideUpStyle(frame, fps, b2.start + 2, 16)}>
            <SectionTitle
              align="center"
              title="Three Silent Taxes of Mega-Prompts"
              tone="rose"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 44,
              alignItems: "stretch",
            }}
          >
            {/* Tax 1: Token Tax */}
            <div style={slideUpStyle(frame, fps, b2.start + 8, 18)}>
              <div
                style={{
                  borderTop: `4px solid ${
                    c1Active ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong
                  }`,
                  paddingTop: 28,
                  display: "flex",
                  flexDirection: "column",
                  gap: 20,
                  opacity: frame >= taxesCue ? (c1Active ? 1 : 0.65) : 0.45,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <Coins size={42} color={TOKENS.colors.accentWarm} />
                  <Pill tone="amber" size="sm">
                    01 · EVERY TURN
                  </Pill>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 36,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  Token Tax
                </div>
                <div style={{ fontSize: 22, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                  Re-read and billed on every turn, even for a 3-word question.
                </div>
                <div style={{ marginTop: 12 }}>
                  <div
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      color: TOKENS.colors.accentWarm,
                      marginBottom: 10,
                    }}
                  >
                    <span>REPEATED COST</span>
                    <AnimatedNumber
                      from={1}
                      to={18}
                      progress={taxDrain}
                      suffix="× / session"
                      tone="amber"
                      size={24}
                    />
                  </div>
                  <div
                    style={{
                      height: 16,
                      borderRadius: 999,
                      backgroundColor: "rgba(255,255,255,0.08)",
                      overflow: "hidden",
                    }}
                  >
                    <div
                      style={{
                        width: `${18 + taxDrain * 76}%`,
                        height: "100%",
                        backgroundColor: TOKENS.colors.accentWarm,
                        borderRadius: 999,
                        boxShadow: `0 0 18px ${TOKENS.colors.accentWarmGlow}`,
                      }}
                    />
                  </div>
                </div>
              </div>
            </div>

            {/* Tax 2: Rule Interference */}
            <div style={slideUpStyle(frame, fps, b2.start + 14, 18)}>
              <div
                style={{
                  borderTop: `4px solid ${
                    c2Active ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
                  }`,
                  paddingTop: 28,
                  display: "flex",
                  flexDirection: "column",
                  gap: 20,
                  opacity: frame >= taxesCue ? (c2Active ? 1 : 0.65) : 0.45,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <GitFork size={42} color={TOKENS.colors.accentRose} />
                  <Pill tone="rose" size="sm">
                    02 · SIGNAL NOISE
                  </Pill>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 36,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  Rule Interference
                </div>
                <div style={{ fontSize: 22, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                  Unrelated constraints collide and pull model behavior off course.
                </div>
                {/* Clashing mini pills */}
                <div style={{ display: "flex", flexDirection: "column", gap: 10, marginTop: 8 }}>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      padding: "10px 14px",
                      borderRadius: 12,
                      backgroundColor: c2Active ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.04)",
                      border: `1px solid ${c2Active ? TONE_STYLES.rose.border : TOKENS.colors.border}`,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    <span>PDF rules: &quot;verbose tables&quot;</span>
                    <span style={{ color: TOKENS.colors.accentRose, fontWeight: 800 }}>⚡</span>
                  </div>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      padding: "10px 14px",
                      borderRadius: 12,
                      backgroundColor: c2Active ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.04)",
                      border: `1px solid ${c2Active ? TONE_STYLES.rose.border : TOKENS.colors.border}`,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    <span>PR rules: &quot;3 bullets max&quot;</span>
                    <span style={{ color: TOKENS.colors.accentRose, fontWeight: 800 }}>COLLIDE</span>
                  </div>
                </div>
              </div>
            </div>

            {/* Tax 3: Attention Dilution */}
            <div style={slideUpStyle(frame, fps, b2.start + 20, 18)}>
              <div
                style={{
                  borderTop: `4px solid ${
                    c3Active ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
                  }`,
                  paddingTop: 28,
                  display: "flex",
                  flexDirection: "column",
                  gap: 20,
                  opacity: frame >= taxesCue ? (c3Active ? 1 : 0.65) : 0.45,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <EyeOff size={42} color={TOKENS.colors.accentRose} />
                  <Pill tone="rose" size="sm">
                    03 · RECALL DROP
                  </Pill>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 36,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  Attention Dilution
                </div>
                <div style={{ fontSize: 22, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                  Critical rules buried in the middle fade out of model focus.
                </div>
                {/* U-shaped Lost-in-the-middle curve */}
                <svg width="100%" height={126} viewBox="0 0 420 126">
                  <line
                    x1={20}
                    y1={104}
                    x2={400}
                    y2={104}
                    stroke="rgba(255,255,255,0.16)"
                    strokeWidth={1.5}
                  />
                  <SvgPathDraw
                    d="M 24 22 C 110 26, 130 96, 210 96 C 290 96, 310 28, 396 24"
                    progress={c3Active ? curveDraw : 0.25}
                    tone="rose"
                    strokeWidth={4.5}
                  />
                  {c3Active ? (
                    <>
                      <circle cx={210} cy={96} r={7} fill={TOKENS.colors.accentRose} />
                      <text
                        x={210}
                        y={62}
                        textAnchor="middle"
                        fill={TOKENS.colors.accentRose}
                        fontFamily={TOKENS.fonts.mono}
                        fontSize={16}
                        fontWeight={700}
                      >
                        LOST IN THE MIDDLE
                      </text>
                    </>
                  ) : null}
                  <text
                    x={28}
                    y={122}
                    fill={TOKENS.colors.textMuted}
                    fontFamily={TOKENS.fonts.mono}
                    fontSize={13}
                  >
                    START
                  </text>
                  <text
                    x={392}
                    y={122}
                    textAnchor="end"
                    fill={TOKENS.colors.textMuted}
                    fontFamily={TOKENS.fonts.mono}
                    fontSize={13}
                  >
                    END
                  </text>
                </svg>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3: Inside a Bloated Context Window (Full-Canvas Busy Diagram — No SectionTitle) */}
      <SceneBeat window={w3}>
        <div style={{ display: "flex", flexDirection: "column", gap: 38 }}>
          {/* Context window header */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <Layers size={30} color={TOKENS.colors.accentWarm} />
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 24,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                  letterSpacing: "0.04em",
                }}
              >
                200K CONTEXT WINDOW · TURN 0 (BEFORE USER PROMPTS)
              </span>
            </div>
            <AnimatedNumber
              from={0}
              to={36000}
              progress={fillProgress}
              suffix=" tokens preloaded"
              tone={frame >= vanishCue ? "rose" : "amber"}
              size={30}
            />
          </div>

          {/* Segmented Context Bar */}
          <div
            style={{
              width: "100%",
              height: 184,
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `2px solid ${
                frame >= vanishCue ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
              }`,
              padding: 14,
              display: "flex",
              gap: 8,
              boxShadow:
                frame >= vanishCue ? `0 0 42px ${TOKENS.colors.accentRoseGlow}` : "none",
            }}
          >
            {/* 15 Preloaded Workflow Slices (~64% visual footprint showing squeeze) */}
            <div
              style={{
                width: `${interpolate(fillProgress, [0, 1], [8, 66])}%`,
                height: "100%",
                display: "grid",
                gridTemplateColumns: "repeat(5, 1fr)",
                gridTemplateRows: "repeat(3, 1fr)",
                gap: 6,
              }}
            >
              {PRELOADED_WORKFLOWS.map((name, idx) => {
                const shown = idx < visibleSlices;
                const isRose = idx % 3 === 0;
                const t = isRose ? TONE_STYLES.rose : TONE_STYLES.amber;
                return (
                  <div
                    key={name}
                    style={{
                      borderRadius: 10,
                      backgroundColor: shown ? t.bg : "rgba(255,255,255,0.03)",
                      border: `1.5px solid ${shown ? t.border : "rgba(255,255,255,0.06)"}`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 18,
                      fontWeight: 800,
                      color: shown ? t.main : TOKENS.colors.textMuted,
                      opacity: shown ? 1 : 0.25,
                    }}
                  >
                    {name}
                  </div>
                );
              })}
            </div>

            {/* Squeezed Actual Code & Tool Output Slice */}
            <div
              style={{
                flex: 1,
                height: "100%",
                borderRadius: 14,
                backgroundColor: crowdingActive
                  ? TONE_STYLES.cyan.bg
                  : "rgba(56, 189, 248, 0.06)",
                border: `2px dashed ${
                  crowdingActive ? TOKENS.colors.accent : TONE_STYLES.cyan.border
                }`,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 8,
                padding: 12,
              }}
            >
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                  color: TOKENS.colors.accent,
                }}
              >
                ACTUAL SOURCE CODE
              </span>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                + Tool Calls &amp; Conversation
              </span>
            </div>
          </div>

          {/* Repeat Turn Tax Ghost Bars (revealed on "retry") */}
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
              }}
            >
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 19,
                  fontWeight: 700,
                  color: retryActive ? TOKENS.colors.accentRose : TOKENS.colors.textMuted,
                }}
              >
                STALE INSTRUCTIONS RE-SENT ON EVERY TOOL CALL &amp; RETRY
              </span>
              {crowdingActive ? (
                <span
                  style={{
                    fontFamily: TOKENS.fonts.handwritten,
                    fontSize: 36,
                    fontWeight: 700,
                    color: TOKENS.colors.accent,
                  }}
                >
                  ↑ crowding out what the agent actually needs!
                </span>
              ) : null}
            </div>

            <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
              {["Turn 1 · Initial Prompt", "Turn 2 · Tool Call #1", "Turn 3 · Retry & Fix"].map(
                (turnLabel, i) => {
                  const turnSpring = springAt(frame, fps, stagger(retryCue, i, 8));
                  return (
                    <div
                      key={turnLabel}
                      style={{
                        display: "grid",
                        gridTemplateColumns: "290px 1fr 160px",
                        alignItems: "center",
                        gap: 18,
                        opacity: retryActive ? 0.35 + turnSpring * 0.65 : 0.2,
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 18,
                          color: TOKENS.colors.textSecondary,
                        }}
                      >
                        {turnLabel}
                      </span>
                      <div
                        style={{
                          height: 28,
                          borderRadius: 999,
                          backgroundColor: "rgba(255,255,255,0.06)",
                          overflow: "hidden",
                          display: "flex",
                        }}
                      >
                        <div
                          style={{
                            width: "62%",
                            height: "100%",
                            backgroundColor: TOKENS.colors.accentRose,
                            opacity: 0.78,
                          }}
                        />
                        <div
                          style={{
                            width: `${10 + i * 8}%`,
                            height: "100%",
                            backgroundColor: TOKENS.colors.accent,
                          }}
                        />
                      </div>
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 18,
                          fontWeight: 800,
                          color: TOKENS.colors.accentRose,
                          textAlign: "right",
                        }}
                      >
                        +36K wasted
                      </span>
                    </div>
                  );
                }
              )}
            </div>
          </div>

          {/* Telemetry Footer */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 28,
              paddingTop: 18,
              borderTop: `1px solid ${TOKENS.colors.border}`,
            }}
          >
            <div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textMuted }}>
                PRE-PROMPT OVERHEAD
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                20K – 40K tok
              </div>
            </div>
            <div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textMuted }}>
                RELEVANT PLAYBOOKS
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                1 of 15 active
              </div>
            </div>
            <div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textMuted }}>
                LATENCY IMPACT
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                TTFT ↑ every retry
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 4: Reference Shelf Mental Model (Spacious Thesis Beat, keepAtEnd) */}
      <SceneBeat window={w4}>
        <div style={{ display: "flex", flexDirection: "column", gap: 40 }}>
          <div style={slideUpStyle(frame, fps, b4.start + 2, 16)}>
            <SectionTitle
              align="center"
              title="Index in Memory, Playbooks on the Shelf"
              tone="cyan"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "520px 180px 1fr",
              alignItems: "center",
              gap: 12,
              minHeight: 520,
            }}
          >
            {/* Left: Tiny Mental Index */}
            <div style={slideUpStyle(frame, fps, b4.start + 6, 18)}>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${
                    indexActive ? TOKENS.colors.accent : TOKENS.colors.borderStrong
                  }`,
                  borderRadius: 24,
                  padding: "28px 30px",
                  boxShadow: indexActive ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    marginBottom: 18,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <BookOpen size={28} color={TOKENS.colors.accent} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 28,
                        fontWeight: 700,
                      }}
                    >
                      Lightweight Catalog
                    </span>
                  </div>
                  <Pill tone="cyan" size="sm">
                    IN MEMORY
                  </Pill>
                </div>

                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    lineHeight: 1.9,
                    color: TOKENS.colors.textSecondary,
                  }}
                >
                  <div>• pdf-reports → branded invoices</div>
                  <div
                    style={{
                      color: frame >= shelfCue ? TOKENS.colors.accentEmerald : TOKENS.colors.accent,
                      fontWeight: 800,
                      backgroundColor: frame >= shelfCue ? TONE_STYLES.emerald.bg : "transparent",
                      borderRadius: 8,
                      padding: "2px 8px",
                      marginLeft: -8,
                    }}
                  >
                    • sql-tuning → slow query diagnosis
                  </div>
                  <div>• pr-review → diff checklist</div>
                  <div>• release-notes → customer changelog</div>
                  <div>• terraform-audit → infra guardrails</div>
                  <div>• ui-tests → visual snapshots</div>
                </div>
              </div>
            </div>

            {/* Center Curved Connection */}
            <svg width={180} height={240} viewBox="0 0 180 240" style={{ overflow: "visible" }}>
              <SvgPathDraw
                d="M 8 115 C 66 115, 110 88, 172 88"
                progress={beamProgress}
                tone="emerald"
                strokeWidth={4}
              />
              {frame >= shelfCue ? (
                <text
                  x={90}
                  y={64}
                  textAnchor="middle"
                  fill={TOKENS.colors.accentEmerald}
                  fontFamily={TOKENS.fonts.mono}
                  fontSize={16}
                  fontWeight={800}
                >
                  PULL 1 BINDER
                </text>
              ) : null}
            </svg>

            {/* Right: Shelf of 6 Playbook Spines */}
            <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "repeat(6, 1fr)",
                  gap: 14,
                  alignItems: "end",
                  height: 360,
                  paddingBottom: 14,
                  borderBottom: `4px solid ${TOKENS.colors.borderStrong}`,
                }}
              >
                {SHELF_PLAYBOOKS.map((book) => {
                  const isTarget = book.id === "sql-tuning";
                  const liftY = isTarget ? interpolate(pullSpring, [0, 1], [0, -56]) : 0;
                  const scale = isTarget ? interpolate(pullSpring, [0, 1], [1, 1.06]) : 1;
                  return (
                    <div
                      key={book.id}
                      style={{
                        height: isTarget ? 290 : 258,
                        borderRadius: 16,
                        backgroundColor:
                          isTarget && frame >= shelfCue
                            ? TONE_STYLES.emerald.bg
                            : TOKENS.colors.surface,
                        border: `2px solid ${
                          isTarget && frame >= shelfCue
                            ? TOKENS.colors.accentEmerald
                            : TOKENS.colors.border
                        }`,
                        boxShadow:
                          isTarget && frame >= shelfCue
                            ? `0 0 38px ${TOKENS.colors.accentEmeraldGlow}`
                            : "none",
                        opacity: isTarget ? 1 : frame >= shelfCue ? 0.36 : 0.78,
                        transform: `translateY(${liftY}px) scale(${scale})`,
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "space-between",
                        padding: "18px 8px",
                      }}
                    >
                      <span
                        style={{
                          width: 14,
                          height: 14,
                          borderRadius: "50%",
                          backgroundColor:
                            isTarget && frame >= shelfCue
                              ? TOKENS.colors.accentEmerald
                              : TOKENS.colors.textMuted,
                        }}
                      />
                      <span
                        style={{
                          writingMode: "vertical-rl",
                          transform: "rotate(180deg)",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 19,
                          fontWeight: 700,
                          color:
                            isTarget && frame >= shelfCue
                              ? TOKENS.colors.accentEmerald
                              : TOKENS.colors.textSecondary,
                        }}
                      >
                        {book.label}
                      </span>
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 12,
                          color: TOKENS.colors.textMuted,
                        }}
                      >
                        SKILL
                      </span>
                    </div>
                  );
                })}
              </div>

              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  opacity: badgeOpacity,
                }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 17,
                    color: TOKENS.colors.textSecondary,
                  }}
                >
                  5 unrelated runbooks stay completely untouched
                </span>
                <Pill tone="emerald" size="md">
                  Small Catalog + On-Demand Pull
                </Pill>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
