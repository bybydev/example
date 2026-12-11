import React from "react";
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  FolderGit2,
  Leaf,
  RefreshCw,
  ShieldCheck,
  Sparkles,
  Terminal,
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
  stagger,
} from "../../ui/motion";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const MatrixCell: React.FC<{
  tag: string;
  title: string;
  detail: string;
  tone: "cyan" | "emerald" | "amber";
  highlight?: boolean;
}> = ({ tag, title, detail, tone, highlight = false }) => {
  const t = TONE_STYLES[tone];
  return (
    <div
      style={{
        height: 232,
        borderRadius: 24,
        backgroundColor: TOKENS.colors.surface,
        border: `2px solid ${highlight ? t.main : t.border}`,
        padding: "24px 28px",
        boxShadow: highlight
          ? `0 0 38px ${t.glow}, 0 18px 38px rgba(0,0,0,0.36)`
          : `0 0 24px ${t.glow}, 0 14px 30px rgba(0,0,0,0.3)`,
        display: "flex",
        flexDirection: "column",
        justifyContent: "center",
        gap: 10,
      }}
    >
      <div
        style={{
          fontFamily: TOKENS.fonts.mono,
          fontSize: 15,
          fontWeight: 800,
          letterSpacing: "0.09em",
          color: t.main,
        }}
      >
        {tag}
      </div>
      <div
        style={{
          fontFamily: TOKENS.fonts.display,
          fontSize: 31,
          fontWeight: 700,
          color: TOKENS.colors.textPrimary,
          lineHeight: 1.2,
        }}
      >
        {title}
      </div>
      <div
        style={{
          fontSize: 19,
          color: TOKENS.colors.textSecondary,
          lineHeight: 1.35,
        }}
      >
        {detail}
      </div>
    </div>
  );
};

export const GuidesAndSensorsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c4, c5, c6] = clips;
  const b4 = clipRange(c4, chapter.startFrame, 0, chapter.durationInFrames);
  const b5 = clipRange(c5, chapter.startFrame, b4.end, chapter.durationInFrames);
  const b6 = clipRange(c6, chapter.startFrame, b5.end, chapter.durationInFrames);
  const d4 = c4?.durationInFrames ?? 300;
  const d5 = c5?.durationInFrames ?? 300;
  const d6 = c6?.durationInFrames ?? 300;

  // P4 cues — covers the full 11s diagnostic explanation between "repair" and "scripts"
  const steeringCue = cueFrame(c4, "steering", Math.round(d4 * 0.26), chapter.startFrame);
  const repairCue = cueFrame(c4, "repair", Math.round(d4 * 0.41), chapter.startFrame);
  const repeatingCue = cueFrame(c4, "repeating", Math.round(d4 * 0.49), chapter.startFrame);
  const provesCue = cueFrame(c4, "proves", Math.round(d4 * 0.6), chapter.startFrame);
  const secondCue = cueFrame(c4, "second", Math.round(d4 * 0.68), chapter.startFrame);
  const scriptsCue = cueFrame(c4, "scripts", Math.round(d4 * 0.75), chapter.startFrame);
  const inferentialCue = cueFrame(c4, "inferential", Math.round(d4 * 0.8), chapter.startFrame);
  const pairCue = cueFrame(c4, "pair", Math.round(d4 * 0.9), chapter.startFrame);

  // P5 cues — sequential OpenAI stats -> monolith on "giant" -> 3 synced failure stamps -> 100-line map -> doc gardening
  const engCue = cueFrame(c5, "engineers", Math.round(d5 * 0.18), chapter.startFrame);
  const millionCue = cueFrame(c5, "million", Math.round(d5 * 0.22), chapter.startFrame);
  const prsCue = cueFrame(c5, "hundred", Math.round(d5 * 0.28), chapter.startFrame, 0);
  const tenthCue = cueFrame(c5, "tenth", Math.round(d5 * 0.35), chapter.startFrame);
  const giantCue = cueFrame(c5, "giant", Math.round(d5 * 0.48), chapter.startFrame);
  const crowdCue = cueFrame(c5, "crowd", Math.round(d5 * 0.58), chapter.startFrame);
  const staleCue = cueFrame(c5, "stale", Math.round(d5 * 0.62), chapter.startFrame);
  const verifiedCue = cueFrame(c5, "verified", Math.round(d5 * 0.66), chapter.startFrame);
  const mapCue = cueFrame(c5, "map", Math.round(d5 * 0.82), chapter.startFrame);
  const bgCue = cueFrame(c5, "background", Math.round(d5 * 0.91), chapter.startFrame);
  const gardeningCue = cueFrame(c5, "gardening", Math.round(d5 * 0.94), chapter.startFrame);

  // P6 cues — centered Marmelab audit -> glide & mount layers on "layers" -> linter gates -> terminal -> connected feedback pipe
  const auditedCue = cueFrame(c6, "audited", Math.round(d6 * 0.16), chapter.startFrame);
  const rarelyCue = cueFrame(c6, "rarely", Math.round(d6 * 0.32), chapter.startFrame);
  const mechanicalCue = cueFrame(c6, "mechanical", Math.round(d6 * 0.43), chapter.startFrame);
  const layersCue = cueFrame(c6, "layers", Math.round(d6 * 0.51), chapter.startFrame);
  const lintersCue = cueFrame(c6, "linters", Math.round(d6 * 0.6), chapter.startFrame);
  const actionableCue = cueFrame(c6, "actionable", Math.round(d6 * 0.68), chapter.startFrame);
  const remediationCue = cueFrame(c6, "remediation", Math.round(d6 * 0.74), chapter.startFrame);
  const injectionCue = cueFrame(c6, "injection", Math.round(d6 * 0.86), chapter.startFrame);

  const w4 = sceneWindow(frame, b4.start, b4.end);
  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end, { keepAtEnd: true });

  // P4 motion
  const guideGlow = frame >= steeringCue ? 24 + 12 * Math.sin((frame - steeringCue) * 0.1) : 0;
  const sensorGlow = frame >= repairCue ? 24 + 12 * Math.sin((frame - repairCue) * 0.1) : 0;
  const diagFadeOut = 1 - progressBetween(frame, secondCue, secondCue + 16);

  // P5 motion
  const giantSpring = springAt(frame, fps, giantCue, { damping: 20, stiffness: 105 });
  const mapSpring = springAt(frame, fps, mapCue, { damping: 18, stiffness: 110 });
  const monoLeft = interpolate(mapSpring, [0, 1], [590, 56]);
  const monoScale = interpolate(mapSpring, [0, 1], [1, 0.76]);
  const gardenSweepP = progressBetween(frame, bgCue, bgCue + 44);
  const prSpring = springAt(frame, fps, gardeningCue, { damping: 16, stiffness: 145 });

  // P6 motion
  const layersSpring = springAt(frame, fps, layersCue, { damping: 20, stiffness: 105 });
  const codeReveal = progressBetween(frame, actionableCue, remediationCue + 32);
  const pipeDownP = progressBetween(frame, injectionCue, injectionCue + 18);
  const pipeLeftP = progressBetween(frame, injectionCue + 14, injectionCue + 38);
  const packetP = progressBetween(frame, injectionCue + 18, injectionCue + 64);
  const agentFixed = frame >= injectionCue + 52;

  const linterLines: CodeLine[] = [
    { text: "$ custom-linter --check src/domain/", tone: "neutral" },
    { text: "ERR  src/domain/order.ts:14", tone: "rose" },
    { text: "     Domain layer cannot import infra/db", tone: "rose", highlight: true },
    { text: "FIX  Inject RepositoryPort interface", tone: "emerald", highlight: true },
    { text: "     from src/domain/ports.ts", tone: "emerald" },
    { text: agentFixed ? "✓  PASS · boundary invariant restored" : "…  feeding remediation back to agent", tone: agentFixed ? "emerald" : "cyan" },
  ];

  const openAiStats = [
    { label: "TEAM SIZE", value: "3 → 7", detail: "Engineers", cue: engCue, tone: "cyan" as const },
    { label: "CODEX OUTPUT", value: "~1M", detail: "Lines of Code", cue: millionCue, tone: "emerald" as const },
    { label: "VELOCITY", value: "~1,500", detail: "Merged PRs", cue: prsCue, tone: "emerald" as const },
    { label: "CYCLE TIME", value: "~1/10th", detail: "Usual Build Time", cue: tenthCue, tone: "amber" as const },
  ];

  const folderTargets = [
    { path: "docs/architecture/", role: "System invariants & specs" },
    { path: "plans/active/", role: "Versioned execution plans" },
    { path: "quality-grades.md", role: "Health & debt tracker" },
  ];

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="cyan">
      {/* P4 SFX */}
      <Sfx name="pop-in" from={steeringCue} volume={0.28} />
      <Sfx name="slide" from={repairCue} volume={0.24} />
      <Sfx name="click-subtle" from={repeatingCue} volume={0.24} />
      <Sfx name="click-subtle" from={provesCue} volume={0.24} />
      <Sfx name="tick-digital" from={scriptsCue} volume={0.3} />
      <Sfx name="pop-in" from={inferentialCue} volume={0.28} />
      <Sfx name="chime-positive" from={pairCue} durationInFrames={32} volume={0.25} />

      {/* P5 SFX */}
      <Sfx name="pop-in" from={engCue} volume={0.24} />
      <Sfx name="tick-digital" from={millionCue} volume={0.24} />
      <Sfx name="chime-positive" from={tenthCue} durationInFrames={32} volume={0.26} />
      <Sfx name="thud-low" from={giantCue} volume={0.26} />
      <Sfx name="error-buzz" from={crowdCue} volume={0.26} />
      <Sfx name="scale-down" from={mapCue} durationInFrames={36} volume={0.26} />
      <Sfx name="ping-radar" from={bgCue} durationInFrames={38} volume={0.24} />

      {/* P6 SFX */}
      <Sfx name="pop-in" from={auditedCue} volume={0.28} />
      <Sfx name="click-subtle" from={rarelyCue} volume={0.24} />
      <Sfx name="slide" from={layersCue} volume={0.26} />
      <Sfx name="magnetic-snap" from={lintersCue} volume={0.28} />
      <Sfx name="glitch-short" from={actionableCue} volume={0.26} />
      <Sfx name="success-ding" from={injectionCue} durationInFrames={34} volume={0.28} />

      {/* P4 — True 2×2 Control Matrix with Y-axis labels & failure-mode interlude */}
      <SceneBeat window={w4}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          {/* Centered header strip */}
          <div
            style={{
              position: "absolute",
              top: 16,
              left: 0,
              right: 0,
              display: "flex",
              justifyContent: "center",
            }}
          >
            <Pill tone="cyan" size="md">
              FOWLER / BÖCKELER · 2×2 HARNESS CONTROL MATRIX
            </Pill>
          </div>

          {/* 3-col matrix: 220px Y-axis + 2 equal columns */}
          <div
            style={{
              position: "absolute",
              top: 90,
              left: 28,
              right: 28,
              display: "grid",
              gridTemplateColumns: "220px 1fr 1fr",
              gap: 24,
            }}
          >
            {/* Corner axis key */}
            <div
              style={{
                height: 112,
                borderRadius: 20,
                backgroundColor: "rgba(255,255,255,0.03)",
                border: `1.5px dashed ${TOKENS.colors.border}`,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 6,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 14,
                fontWeight: 700,
                color: TOKENS.colors.textMuted,
              }}
            >
              <span>TIMING →</span>
              <span>TYPE ↓</span>
            </div>

            {/* Col 1 Header: Feedforward Guides */}
            <div
              style={{
                height: 112,
                borderRadius: 22,
                padding: "18px 26px",
                backgroundColor:
                  frame >= steeringCue ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                border: `2px solid ${frame >= steeringCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                boxShadow:
                  frame >= steeringCue ? `0 0 ${guideGlow}px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 31,
                    fontWeight: 700,
                    color: frame >= steeringCue ? TOKENS.colors.accent : TOKENS.colors.textMuted,
                  }}
                >
                  Guides · Before Action
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                  Feedforward upfront steering
                </div>
              </div>
              <ArrowRight
                size={30}
                color={frame >= steeringCue ? TOKENS.colors.accent : TOKENS.colors.textMuted}
              />
            </div>

            {/* Col 2 Header: Feedback Sensors (inline self-correction icon — zero cell overlap!) */}
            <div
              style={{
                height: 112,
                borderRadius: 22,
                padding: "18px 26px",
                backgroundColor:
                  frame >= repairCue ? TONE_STYLES.emerald.bg : "rgba(255,255,255,0.03)",
                border: `2px solid ${frame >= repairCue ? TONE_STYLES.emerald.main : TOKENS.colors.border}`,
                boxShadow:
                  frame >= repairCue
                    ? `0 0 ${sensorGlow}px ${TONE_STYLES.emerald.glow}`
                    : "none",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 31,
                    fontWeight: 700,
                    color:
                      frame >= repairCue ? TONE_STYLES.emerald.main : TOKENS.colors.textMuted,
                  }}
                >
                  Sensors · After Action
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                  Feedback that inspects &amp; repairs
                </div>
              </div>
              <div
                style={{
                  transform: `rotate(${frame >= repairCue ? (frame - repairCue) * 1.4 : 0}deg)`,
                  display: "flex",
                }}
              >
                <RefreshCw
                  size={30}
                  color={frame >= repairCue ? TONE_STYLES.emerald.main : TOKENS.colors.textMuted}
                />
              </div>
            </div>

            {/* Row 1 Y-axis: Computational */}
            <div
              style={{
                height: 232,
                borderRadius: 22,
                backgroundColor:
                  frame >= scriptsCue ? "rgba(56, 189, 248, 0.08)" : "rgba(255,255,255,0.02)",
                border: `1.5px solid ${frame >= scriptsCue ? TONE_STYLES.cyan.border : TOKENS.colors.border}`,
                padding: "20px 18px",
                display: "flex",
                flexDirection: "column",
                justifyContent: "center",
                gap: 8,
              }}
            >
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  fontWeight: 800,
                  letterSpacing: "0.07em",
                  color: frame >= scriptsCue ? TOKENS.colors.accent : TOKENS.colors.textMuted,
                }}
              >
                COMPUTATIONAL
              </div>
              <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                Deterministic scripts · fast &amp; cheap
              </div>
            </div>

            {/* Cell 1,1 */}
            <div style={{ height: 232 }}>
              {frame >= scriptsCue ? (
                <div style={slideUpStyle(frame, fps, scriptsCue, 22)}>
                  <MatrixCell
                    tag="COMPUTATIONAL · GUIDE"
                    title="OpenRewrite & Repo Templates"
                    detail="Deterministic codemods and golden starter scaffolds"
                    tone="cyan"
                    highlight={frame >= pairCue}
                  />
                </div>
              ) : (
                <div
                  style={{
                    height: 232,
                    borderRadius: 24,
                    border: "1.5px dashed rgba(255,255,255,0.09)",
                  }}
                />
              )}
            </div>

            {/* Cell 1,2 */}
            <div style={{ height: 232 }}>
              {frame >= scriptsCue ? (
                <div style={slideUpStyle(frame, fps, stagger(scriptsCue, 1, 8), 22)}>
                  <MatrixCell
                    tag="COMPUTATIONAL · SENSOR"
                    title="Linters, Type Checks & ArchUnit"
                    detail="Zero-ambiguity pass/fail checks run after every edit"
                    tone="emerald"
                    highlight={frame >= pairCue}
                  />
                </div>
              ) : (
                <div
                  style={{
                    height: 232,
                    borderRadius: 24,
                    border: "1.5px dashed rgba(255,255,255,0.09)",
                  }}
                />
              )}
            </div>

            {/* Row 2 Y-axis: Inferential */}
            <div
              style={{
                height: 232,
                borderRadius: 22,
                backgroundColor:
                  frame >= inferentialCue ? "rgba(245, 158, 11, 0.08)" : "rgba(255,255,255,0.02)",
                border: `1.5px solid ${frame >= inferentialCue ? TONE_STYLES.amber.border : TOKENS.colors.border}`,
                padding: "20px 18px",
                display: "flex",
                flexDirection: "column",
                justifyContent: "center",
                gap: 8,
              }}
            >
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  fontWeight: 800,
                  letterSpacing: "0.07em",
                  color:
                    frame >= inferentialCue ? TONE_STYLES.amber.main : TOKENS.colors.textMuted,
                }}
              >
                INFERENTIAL
              </div>
              <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                LLM-powered · nuanced judgment
              </div>
            </div>

            {/* Cell 2,1 */}
            <div style={{ height: 232 }}>
              {frame >= inferentialCue ? (
                <div style={slideUpStyle(frame, fps, inferentialCue, 22)}>
                  <MatrixCell
                    tag="INFERENTIAL · GUIDE"
                    title="AGENTS.md & Focused Skills"
                    detail="Concise natural-language maps and task playbooks"
                    tone="amber"
                    highlight={frame >= pairCue}
                  />
                </div>
              ) : (
                <div
                  style={{
                    height: 232,
                    borderRadius: 24,
                    border: "1.5px dashed rgba(255,255,255,0.09)",
                  }}
                />
              )}
            </div>

            {/* Cell 2,2 */}
            <div style={{ height: 232 }}>
              {frame >= inferentialCue ? (
                <div style={slideUpStyle(frame, fps, stagger(inferentialCue, 1, 8), 22)}>
                  <MatrixCell
                    tag="INFERENTIAL · SENSOR"
                    title="LLM Review & Critic Agents"
                    detail="Semantic audits for intent, edge cases, and UX polish"
                    tone="amber"
                    highlight={frame >= pairCue}
                  />
                </div>
              ) : (
                <div
                  style={{
                    height: 232,
                    borderRadius: 24,
                    border: "1.5px dashed rgba(255,255,255,0.09)",
                  }}
                />
              )}
            </div>
          </div>

          {/* Diagnostic interlude cards during 473..652 (eliminates 11s static hold cleanly!) */}
          {frame >= repeatingCue && diagFadeOut > 0.01 ? (
            <div
              style={{
                position: "absolute",
                top: 340,
                left: 272,
                right: 28,
                display: "grid",
                gridTemplateColumns: "1fr 1fr",
                gap: 24,
                opacity: diagFadeOut,
                pointerEvents: "none",
              }}
            >
              <div>
                {frame >= provesCue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, provesCue, 18),
                      borderRadius: 20,
                      backgroundColor: "rgba(251, 113, 133, 0.12)",
                      border: `2px solid ${TONE_STYLES.rose.main}`,
                      padding: "24px 28px",
                      display: "flex",
                      alignItems: "center",
                      gap: 16,
                    }}
                  >
                    <AlertTriangle size={28} color={TONE_STYLES.rose.main} />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 800,
                          color: TONE_STYLES.rose.main,
                        }}
                      >
                        GUIDES ALONE FAIL
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 25,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                          marginTop: 4,
                        }}
                      >
                        Never proves rules actually worked
                      </div>
                    </div>
                  </div>
                ) : null}
              </div>

              <div>
                <div
                  style={{
                    ...slideUpStyle(frame, fps, repeatingCue, 18),
                    borderRadius: 20,
                    backgroundColor: "rgba(251, 113, 133, 0.12)",
                    border: `2px solid ${TONE_STYLES.rose.main}`,
                    padding: "24px 28px",
                    display: "flex",
                    alignItems: "center",
                    gap: 16,
                  }}
                >
                  <AlertTriangle size={28} color={TONE_STYLES.rose.main} />
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 15,
                        fontWeight: 800,
                        color: TONE_STYLES.rose.main,
                      }}
                    >
                      FEEDBACK ALONE FAILS
                    </div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 25,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                        marginTop: 4,
                      }}
                    >
                      Agents repeat identical mistakes
                    </div>
                  </div>
                </div>
              </div>
            </div>
          ) : null}

          {/* Closing synergy bar */}
          {frame >= pairCue ? (
            <div
              style={{
                position: "absolute",
                bottom: 52,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, pairCue, 18),
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "14px 32px",
                  boxShadow: `0 0 32px ${TONE_STYLES.emerald.glow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 21,
                  fontWeight: 800,
                  color: TONE_STYLES.emerald.main,
                }}
              >
                Cheap Deterministic Checks + Focused Model Judgment
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P5 — OpenAI Codex Scale Showcase -> 1,000-Line Manual -> ~100-Line Indexed Map */}
      <SceneBeat window={w5}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          {/* Phase 1 (962..giantCue): Centered OpenAI Codex Milestone Grid */}
          {giantSpring < 0.99 ? (
            <div
              style={{
                position: "absolute",
                top: interpolate(giantSpring, [0, 1], [190, 20]),
                left: 120,
                right: 120,
                opacity: 1 - giantSpring,
                transform: `scale(${interpolate(giantSpring, [0, 1], [1, 0.88])})`,
                transformOrigin: "top center",
                pointerEvents: "none",
              }}
            >
              <div
                style={{
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 16,
                  marginBottom: 42,
                }}
              >
                <BrandChip name="openai" label="OpenAI Codex Outer-Harness Scale Study" size={24} tone="emerald" />
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 48,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  February 2026 · Production Scale Proof
                </div>
              </div>

              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "repeat(4, 1fr)",
                  gap: 24,
                }}
              >
                {openAiStats.map((st) => {
                  const t = TONE_STYLES[st.tone];
                  return (
                    <div key={st.label} style={{ height: 220 }}>
                      {frame >= st.cue ? (
                        <div
                          style={{
                            ...slideUpStyle(frame, fps, st.cue, 22),
                            height: 220,
                            borderRadius: 24,
                            backgroundColor: TOKENS.colors.surface,
                            border: `2px solid ${t.border}`,
                            boxShadow: `0 0 32px ${t.glow}`,
                            padding: "26px 24px",
                            display: "flex",
                            flexDirection: "column",
                            justifyContent: "center",
                            alignItems: "center",
                            textAlign: "center",
                            gap: 8,
                          }}
                        >
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 15,
                              fontWeight: 800,
                              letterSpacing: "0.08em",
                              color: TOKENS.colors.textSecondary,
                            }}
                          >
                            {st.label}
                          </span>
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 54,
                              fontWeight: 800,
                              color: t.main,
                            }}
                          >
                            {st.value}
                          </span>
                          <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                            {st.detail}
                          </span>
                        </div>
                      ) : (
                        <div
                          style={{
                            height: 220,
                            borderRadius: 24,
                            border: "1.5px dashed rgba(255,255,255,0.1)",
                          }}
                        />
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          ) : null}

          {/* Compact OpenAI top stat ribbon once monolith phase starts */}
          {giantSpring > 0.01 ? (
            <div
              style={{
                position: "absolute",
                top: 14,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
                opacity: giantSpring,
              }}
            >
              <div
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 16,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `1.5px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "8px 24px 8px 10px",
                }}
              >
                <BrandChip name="openai" label="OpenAI Codex · Feb 2026" size={18} tone="emerald" />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 800,
                    color: TONE_STYLES.emerald.main,
                  }}
                >
                  3 → 7 Engineers · ~1M LOC · ~1,500 PRs · ~1/10th Time
                </span>
              </div>
            </div>
          ) : null}

          {/* Bloated 1,000-Line Manual — mounts centered on "giant", shrinks & glides left on "map" */}
          {frame >= giantCue ? (
            <div
              style={{
                position: "absolute",
                top: 146,
                left: monoLeft,
                width: 580,
                transform: `scale(${monoScale})`,
                transformOrigin: "top left",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, giantCue, 24),
                  height: 600,
                  borderRadius: 28,
                  backgroundColor: TOKENS.colors.surface,
                  border: `3px solid ${TONE_STYLES.rose.main}`,
                  padding: "28px 34px",
                  boxShadow: `0 0 42px ${TONE_STYLES.rose.glow}, 0 20px 44px rgba(0,0,0,0.4)`,
                  position: "relative",
                  overflow: "hidden",
                }}
              >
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
                      fontSize: 20,
                      fontWeight: 800,
                      color: TONE_STYLES.rose.main,
                    }}
                  >
                    AGENTS.md
                  </span>
                  <Pill tone="rose" size="sm">
                    MONOLITH
                  </Pill>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 38,
                    fontWeight: 700,
                    marginTop: 10,
                  }}
                >
                  1,000-Line Manual
                </div>

                {/* Simulated dense prose wall */}
                <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 11 }}>
                  {Array.from({ length: 14 }).map((_, i) => (
                    <div
                      key={i}
                      style={{
                        height: 12,
                        borderRadius: 6,
                        backgroundColor: "rgba(255, 255, 255, 0.11)",
                        width: `${94 - ((i * 7) % 28)}%`,
                      }}
                    />
                  ))}
                </div>

                {/* 3 Failure Stamps synced to "crowd", "stale", "verified" — nested wrappers avoid transform overwrite */}
                <div
                  style={{
                    position: "absolute",
                    inset: 0,
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 22,
                    paddingTop: 72,
                  }}
                >
                  {[
                    { label: "Crowds Out Context", cue: crowdCue, rot: -5 },
                    { label: "Rots Silently", cue: staleCue, rot: 4 },
                    { label: "Unverifiable Mechanically", cue: verifiedCue, rot: -3 },
                  ].map((stamp) =>
                    frame >= stamp.cue ? (
                      <div key={stamp.label} style={{ transform: `rotate(${stamp.rot}deg)` }}>
                        <div style={slideUpStyle(frame, fps, stamp.cue, 16)}>
                          <div
                            style={{
                              backgroundColor: "rgba(19, 27, 46, 0.94)",
                              border: `2.5px solid ${TONE_STYLES.rose.main}`,
                              borderRadius: 999,
                              padding: "11px 26px",
                              boxShadow: `0 0 28px ${TONE_STYLES.rose.glow}`,
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 21,
                              fontWeight: 800,
                              color: TONE_STYLES.rose.main,
                              whiteSpace: "nowrap",
                            }}
                          >
                            ✕ {stamp.label}
                          </div>
                        </div>
                      </div>
                    ) : null
                  )}
                </div>
              </div>
            </div>
          ) : null}

          {/* Transformation Arrow bridging shrunken Manual -> ~100-Line Map */}
          {frame >= mapCue ? (
            <svg
              width={180}
              height={120}
              viewBox="0 0 180 120"
              style={{ position: "absolute", left: 530, top: 310, overflow: "visible" }}
            >
              <SvgLink
                x1={0}
                y1={60}
                x2={140}
                y2={60}
                progress={progressBetween(frame, mapCue + 6, mapCue + 28)}
                tone="cyan"
                strokeWidth={4}
                arrow
              />
              <text
                x={68}
                y={42}
                textAnchor="middle"
                fill={TOKENS.colors.accent}
                fontFamily={TOKENS.fonts.mono}
                fontSize={16}
                fontWeight={800}
              >
                10× THINNER
              </text>
            </svg>
          ) : null}

          {/* Right Side: ~100-Line Indexed Map + 3 Legible Folder Targets + Doc-Gardening Sweep */}
          {frame >= mapCue ? (
            <div style={{ position: "absolute", top: 146, left: 710, width: 994 }}>
              <div style={slideUpStyle(frame, fps, mapCue, 24)}>
                <NodeBox
                  tag="AGENTS.MD · MAP, NOT MANUAL"
                  title="~100-Line Top-Level Index"
                  subtitle="Points the agent to versioned truth instead of bloating every prompt."
                  tone="cyan"
                  glow
                />
              </div>

              {/* Clean orthogonal SVG tree branches connecting Map -> 3 folder cards */}
              <svg
                width={994}
                height={108}
                viewBox="0 0 994 108"
                style={{ display: "block", overflow: "visible" }}
              >
                {/* Trunk down */}
                <SvgLink
                  x1={497}
                  y1={0}
                  x2={497}
                  y2={42}
                  progress={progressBetween(frame, mapCue + 8, mapCue + 20)}
                  tone="cyan"
                  strokeWidth={3}
                />
                {/* Horizontal rail */}
                <SvgLink
                  x1={497}
                  y1={42}
                  x2={156}
                  y2={42}
                  progress={progressBetween(frame, mapCue + 16, mapCue + 30)}
                  tone="cyan"
                  strokeWidth={3}
                />
                <SvgLink
                  x1={497}
                  y1={42}
                  x2={838}
                  y2={42}
                  progress={progressBetween(frame, mapCue + 16, mapCue + 30)}
                  tone="cyan"
                  strokeWidth={3}
                />
                {/* 3 Vertical drops with arrows flush onto the 3 cards */}
                <SvgLink
                  x1={156}
                  y1={42}
                  x2={156}
                  y2={104}
                  progress={progressBetween(frame, mapCue + 22, mapCue + 36)}
                  tone="cyan"
                  strokeWidth={3}
                  arrow
                />
                <SvgLink
                  x1={497}
                  y1={42}
                  x2={497}
                  y2={104}
                  progress={progressBetween(frame, mapCue + 24, mapCue + 38)}
                  tone="cyan"
                  strokeWidth={3}
                  arrow
                />
                <SvgLink
                  x1={838}
                  y1={42}
                  x2={838}
                  y2={104}
                  progress={progressBetween(frame, mapCue + 26, mapCue + 40)}
                  tone="cyan"
                  strokeWidth={3}
                  arrow
                />
              </svg>

              {/* 3 Large, Readable Folder Cards */}
              <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 22 }}>
                {folderTargets.map((f, i) => {
                  const scanned = frame >= bgCue && gardenSweepP >= i * 0.3 + 0.15;
                  return (
                    <div key={f.path} style={slideUpStyle(frame, fps, mapCue + 18 + i * 8, 18)}>
                      <div
                        style={{
                          height: 136,
                          borderRadius: 20,
                          backgroundColor: scanned ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
                          border: `2px solid ${scanned ? TONE_STYLES.emerald.main : TONE_STYLES.cyan.border}`,
                          boxShadow: scanned ? `0 0 28px ${TONE_STYLES.emerald.glow}` : "none",
                          padding: "20px 22px",
                          display: "flex",
                          flexDirection: "column",
                          justifyContent: "center",
                          gap: 10,
                        }}
                      >
                        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                          <FolderGit2
                            size={22}
                            color={scanned ? TONE_STYLES.emerald.main : TOKENS.colors.accent}
                          />
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 19,
                              fontWeight: 800,
                              color: TOKENS.colors.textPrimary,
                            }}
                          >
                            {f.path}
                          </span>
                        </div>
                        <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                          {f.role}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>

              {/* Doc-Gardening Agent Sweep Bar */}
              {frame >= bgCue ? (
                <div
                  style={{
                    marginTop: 32,
                    borderRadius: 22,
                    backgroundColor: "rgba(52, 211, 153, 0.08)",
                    border: `2px solid ${TONE_STYLES.emerald.border}`,
                    padding: "18px 26px",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    position: "relative",
                    overflow: "hidden",
                  }}
                >
                  {/* Animated scanning sheen */}
                  <div
                    style={{
                      position: "absolute",
                      top: 0,
                      bottom: 0,
                      left: `${interpolate(gardenSweepP, [0, 1], [-20, 100])}%`,
                      width: 140,
                      background:
                        "linear-gradient(90deg, transparent, rgba(52, 211, 153, 0.28), transparent)",
                      pointerEvents: "none",
                    }}
                  />
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <Leaf size={24} color={TONE_STYLES.emerald.main} />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 24,
                          fontWeight: 700,
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        Doc-Gardening Agent
                      </div>
                      <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                        Continuously scans docs/ &amp; flags spec drift
                      </div>
                    </div>
                  </div>

                  {prSpring > 0.01 ? (
                    <div
                      style={{
                        opacity: prSpring,
                        transform: `scale(${interpolate(prSpring, [0, 1], [0.85, 1])})`,
                      }}
                    >
                      <Pill tone="emerald" size="md">
                        ✓ Sync Drift PR Opened
                      </Pill>
                    </div>
                  ) : null}
                </div>
              ) : null}
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P6 — Marmelab Audit -> Mechanical Linter Gates -> Connected Positive Prompt Injection Loop */}
      <SceneBeat window={w6}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          {/* Phase 1 (before "layers"): Centered Marmelab Audit Card */}
          {layersSpring < 0.99 ? (
            <div
              style={{
                position: "absolute",
                top: interpolate(layersSpring, [0, 1], [200, 14]),
                left: 240,
                right: 240,
                opacity: 1 - layersSpring,
                transform: `scale(${interpolate(layersSpring, [0, 1], [1, 0.88])})`,
                transformOrigin: "top center",
                pointerEvents: "none",
              }}
            >
              <div
                style={{
                  borderRadius: 30,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${frame >= rarelyCue ? TONE_STYLES.rose.main : TONE_STYLES.cyan.border}`,
                  boxShadow:
                    frame >= rarelyCue
                      ? `0 0 44px ${TONE_STYLES.rose.glow}`
                      : `0 0 34px ${TOKENS.colors.accentGlow}`,
                  padding: "40px 48px",
                  textAlign: "center",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 20,
                }}
              >
                <Pill tone={frame >= rarelyCue ? "rose" : "cyan"} size="md">
                  MARMELAB EMPIRICAL AUDIT
                </Pill>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 52,
                    fontWeight: 700,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  {frame >= auditedCue
                    ? "246 Open-Source Harness Repositories"
                    : "Why Documentation Alone Breaks Down"}
                </div>
                {frame >= rarelyCue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, rarelyCue, 18),
                      backgroundColor: TONE_STYLES.rose.bg,
                      border: `2px solid ${TONE_STYLES.rose.main}`,
                      borderRadius: 18,
                      padding: "16px 32px",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 24,
                      fontWeight: 800,
                      color: TONE_STYLES.rose.main,
                    }}
                  >
                    Prose Rules in Markdown → Rarely Enforced in Practice
                  </div>
                ) : null}
                {frame >= mechanicalCue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, mechanicalCue, 18),
                      display: "flex",
                      alignItems: "center",
                      gap: 14,
                      marginTop: 6,
                    }}
                  >
                    <BrandChip name="openai" label="OpenAI" size={20} tone="cyan" />
                    <span style={{ color: TOKENS.colors.textMuted, fontSize: 22 }}>+</span>
                    <Pill tone="cyan" size="md">
                      Thoughtworks
                    </Pill>
                    <ArrowRight size={22} color={TOKENS.colors.accent} />
                    <Pill tone="emerald" size="md">
                      Mechanical Enforcement
                    </Pill>
                  </div>
                ) : null}
              </div>
            </div>
          ) : null}

          {/* Compact Marmelab finding banner once layers enter */}
          {layersSpring > 0.01 ? (
            <div
              style={{
                position: "absolute",
                top: 12,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
                opacity: layersSpring,
              }}
            >
              <div
                style={{
                  backgroundColor: TONE_STYLES.rose.bg,
                  border: `1.5px solid ${TONE_STYLES.rose.border}`,
                  borderRadius: 999,
                  padding: "8px 24px",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  fontWeight: 800,
                  color: TONE_STYLES.rose.main,
                }}
              >
                Marmelab Audit (246 Repos): Prose Rules Drift → Enforce Mechanically
              </div>
            </div>
          ) : null}

          {/* Left Column: Strict Module Layer Stack + Locked Custom Linter Gates */}
          {frame >= layersCue ? (
            <div style={{ position: "absolute", top: 108, left: 60, width: 600 }}>
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  fontWeight: 800,
                  letterSpacing: "0.09em",
                  color: TOKENS.colors.textSecondary,
                  marginBottom: 14,
                }}
              >
                STRICT MODULE LAYER STACK
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 38 }}>
                {[
                  { label: "Routes & Controllers", sub: "HTTP / CLI entry boundary", tone: "cyan" as const },
                  { label: "Application Services", sub: "Use-case orchestration", tone: "cyan" as const },
                  { label: "Domain Core", sub: "Pure business invariants · no DB imports", tone: "emerald" as const },
                ].map((layer, i) => (
                  <div key={layer.label} style={{ position: "relative" }}>
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, layersCue + i * 10, 20),
                        height: 108,
                        borderRadius: 20,
                        backgroundColor: TOKENS.colors.surface,
                        border: `2px solid ${TONE_STYLES[layer.tone].border}`,
                        boxShadow: `0 12px 26px rgba(0,0,0,0.3)`,
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 4,
                      }}
                    >
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 28,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        {layer.label}
                      </span>
                      <span style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                        {layer.sub}
                      </span>
                    </div>

                    {/* Glowing Custom Linter Gate between layers — nested wrapper avoids transform overwrite */}
                    {i > 0 && frame >= lintersCue ? (
                      <div
                        style={{
                          position: "absolute",
                          top: -33,
                          left: "50%",
                          transform: "translateX(-50%)",
                          zIndex: 4,
                        }}
                      >
                        <div style={slideUpStyle(frame, fps, lintersCue + (i - 1) * 8, 10)}>
                          <div
                            style={{
                              display: "inline-flex",
                              alignItems: "center",
                              gap: 8,
                              backgroundColor: TOKENS.colors.accent,
                              color: TOKENS.colors.background,
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 14,
                              fontWeight: 800,
                              letterSpacing: "0.06em",
                              borderRadius: 999,
                              padding: "5px 18px",
                              boxShadow: `0 0 24px ${TOKENS.colors.accentGlow}`,
                              whiteSpace: "nowrap",
                            }}
                          >
                            <ShieldCheck size={16} />
                            CUSTOM LINTER GATE
                          </div>
                        </div>
                      </div>
                    ) : null}
                  </div>
                ))}
              </div>
            </div>
          ) : null}

          {/* Right Column: Actionable Error Terminal */}
          {frame >= actionableCue ? (
            <div style={{ position: "absolute", top: 142, left: 750, width: 950 }}>
              <div style={slideUpStyle(frame, fps, actionableCue, 24)}>
                <CodePanel
                  title="terminal — boundary-linter"
                  badge={agentFixed ? "FIXED ✓" : "ACTIONABLE REMEDIATION"}
                  tone={agentFixed ? "emerald" : "amber"}
                  lines={linterLines}
                  revealProgress={codeReveal}
                  fontSize={22}
                />
              </div>
            </div>
          ) : null}

          {/* Horizontal violation arrow connecting Domain Core (660, 490) -> Terminal (750, 490) */}
          {frame >= actionableCue ? (
            <svg
              width={1760}
              height={972}
              viewBox="0 0 1760 972"
              style={{ position: "absolute", inset: 0, pointerEvents: "none", overflow: "visible" }}
            >
              <SvgLink
                x1={660}
                y1={484}
                x2={748}
                y2={484}
                progress={progressBetween(frame, actionableCue + 4, actionableCue + 20)}
                tone={agentFixed ? "emerald" : "rose"}
                strokeWidth={3.5}
                arrow
              />

              {/* Connected 2-segment Positive Prompt Injection return pipe from Terminal -> Coding Agent */}
              {frame >= injectionCue ? (
                <>
                  {/* Vertical drop straight from bottom-center of CodePanel (x=1225, y=496 -> y=738) */}
                  <SvgLink
                    x1={1225}
                    y1={496}
                    x2={1225}
                    y2={738}
                    progress={pipeDownP}
                    tone="emerald"
                    strokeWidth={3.5}
                  />
                  {/* Horizontal return lane (x=1225 -> x=664, y=738) flush into Coding Agent right border */}
                  <SvgLink
                    x1={1225}
                    y1={738}
                    x2={664}
                    y2={738}
                    progress={pipeLeftP}
                    tone="emerald"
                    strokeWidth={3.5}
                    arrow
                  />
                  <SvgPacket
                    x1={1225}
                    y1={738}
                    x2={672}
                    y2={738}
                    progress={packetP}
                    tone="emerald"
                    radius={11}
                    label="FIX HINT"
                  />
                </>
              ) : null}
            </svg>
          ) : null}

          {/* Bottom-Left Coding Agent Node receiving Positive Prompt Injection */}
          {frame >= injectionCue ? (
            <div style={{ position: "absolute", top: 664, left: 60, width: 600 }}>
              <div
                style={{
                  ...slideUpStyle(frame, fps, injectionCue, 20),
                  height: 148,
                  borderRadius: 24,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2.5px solid ${agentFixed ? TONE_STYLES.emerald.main : TONE_STYLES.cyan.border}`,
                  boxShadow: agentFixed
                    ? `0 0 38px ${TONE_STYLES.emerald.glow}`
                    : `0 0 24px ${TOKENS.colors.accentGlow}`,
                  padding: "0 28px",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                  {agentFixed ? (
                    <CheckCircle2 size={34} color={TONE_STYLES.emerald.main} />
                  ) : (
                    <Terminal size={32} color={TOKENS.colors.accent} />
                  )}
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 30,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      Coding Agent
                    </div>
                    <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 2 }}>
                      {agentFixed
                        ? "Applies RepositoryPort automatically"
                        : "Reading linter remediation output…"}
                    </div>
                  </div>
                </div>

                <Pill tone={agentFixed ? "emerald" : "amber"} size="md">
                  {agentFixed ? "Self-Corrected ✓" : "Repairing"}
                </Pill>
              </div>
            </div>
          ) : null}

          {/* Label under the return pipe */}
          {frame >= injectionCue ? (
            <div
              style={{
                position: "absolute",
                top: 764,
                left: 750,
                width: 950,
                display: "flex",
                alignItems: "center",
                gap: 12,
              }}
            >
              <div style={{ ...slideUpStyle(frame, fps, injectionCue + 14, 14), display: "flex", alignItems: "center", gap: 12 }}>
                <Sparkles size={22} color={TONE_STYLES.emerald.main} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 21,
                    fontWeight: 800,
                    color: TONE_STYLES.emerald.main,
                  }}
                >
                  Positive Prompt Injection · Zero Human Intervention
                </span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
