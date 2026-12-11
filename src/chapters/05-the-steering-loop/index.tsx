import React from "react";
import {
  ArrowDown,
  CheckCircle2,
  Database,
  GitBranch,
  MonitorSmartphone,
  Scissors,
  ScrollText,
  TerminalSquare,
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
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

// Explicit shared loop geometry constants (1760x972 canvas) — guarantees 100% flush SVG connectors
const CARD_W = 620;
const CARD_H = 216;
const LEFT_X = 140;
const RIGHT_X = 1760 - 140 - CARD_W; // 1000
const TOP_Y = 200;
const BOT_Y = 564;
const LEFT_CX = LEFT_X + CARD_W / 2; // 450
const RIGHT_CX = RIGHT_X + CARD_W / 2; // 1310
const TOP_CY = TOP_Y + CARD_H / 2; // 308
const BOT_CY = BOT_Y + CARD_H / 2; // 672

const LoopNode: React.FC<{
  step: string;
  title: string;
  detail: string;
  tone: "cyan" | "amber" | "emerald";
  children?: React.ReactNode;
}> = ({ step, title, detail, tone, children }) => {
  const t = TONE_STYLES[tone];
  return (
    <div
      style={{
        width: CARD_W,
        height: CARD_H,
        borderRadius: 24,
        backgroundColor: TOKENS.colors.surface,
        border: `2px solid ${t.border}`,
        padding: "22px 26px",
        boxShadow: `0 0 30px ${t.glow}, 0 14px 30px rgba(0,0,0,0.34)`,
        display: "flex",
        flexDirection: "column",
        justifyContent: "space-between",
      }}
    >
      <div>
        <div
          style={{
            fontFamily: TOKENS.fonts.mono,
            fontSize: 15,
            fontWeight: 800,
            letterSpacing: "0.09em",
            color: t.main,
          }}
        >
          {step}
        </div>
        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 30,
            fontWeight: 700,
            lineHeight: 1.18,
            color: TOKENS.colors.textPrimary,
            marginTop: 6,
          }}
        >
          {title}
        </div>
        <div
          style={{
            fontSize: 17,
            color: TOKENS.colors.textSecondary,
            marginTop: 6,
            lineHeight: 1.35,
          }}
        >
          {detail}
        </div>
      </div>
      {children}
    </div>
  );
};

export const SteeringLoopChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c10, c11, c12] = clips;
  const b10 = clipRange(c10, chapter.startFrame, 0, chapter.durationInFrames);
  const b11 = clipRange(c11, chapter.startFrame, b10.end, chapter.durationInFrames);
  const b12 = clipRange(c12, chapter.startFrame, b11.end, chapter.durationInFrames);
  const d10 = c10?.durationInFrames ?? 300;
  const d11 = c11?.durationInFrames ?? 300;
  const d12 = c12?.durationInFrames ?? 300;

  // P10 cues
  const strugglesCue = cueFrame(c10, "struggles", Math.round(d10 * 0.3), chapter.startFrame);
  const resistCue = cueFrame(c10, "resist", Math.round(d10 * 0.34), chapter.startFrame);
  const guessworkCue = cueFrame(c10, "guesswork", Math.round(d10 * 0.41), chapter.startFrame);
  const misreadCue = cueFrame(c10, "misread", Math.round(d10 * 0.51), chapter.startFrame);
  const lackedCue = cueFrame(c10, "lacked", Math.round(d10 * 0.54), chapter.startFrame);
  const skippedCue = cueFrame(c10, "skipped", Math.round(d10 * 0.57), chapter.startFrame);
  const clusterCue = cueFrame(c10, "cluster", Math.round(d10 * 0.62), chapter.startFrame);
  const durableCue = cueFrame(c10, "durable", Math.round(d10 * 0.74), chapter.startFrame);
  const scriptCue = cueFrame(c10, "script", Math.round(d10 * 0.88), chapter.startFrame);
  const systemsCue = cueFrame(c10, "systems", Math.round(d10 * 0.95), chapter.startFrame);

  // P11 cues
  const upgradesCue = cueFrame(c11, "upgrades", Math.round(d11 * 0.12), chapter.startFrame);
  const executableCue = cueFrame(c11, "executable", Math.round(d11 * 0.27), chapter.startFrame);
  const formatCue = cueFrame(c11, "format", Math.round(d11 * 0.36), chapter.startFrame);
  const validateCue = cueFrame(c11, "validate", Math.round(d11 * 0.38), chapter.startFrame);
  const forbiddenCue = cueFrame(c11, "forbidden", Math.round(d11 * 0.43), chapter.startFrame);
  const secondCue = cueFrame(c11, "second", Math.round(d11 * 0.56), chapter.startFrame);
  const logsCue = cueFrame(c11, "logs", Math.round(d11 * 0.78), chapter.startFrame);
  const dbCue = cueFrame(c11, "databases", Math.round(d11 * 0.8), chapter.startFrame);
  const screensCue = cueFrame(c11, "screens", Math.round(d11 * 0.85), chapter.startFrame);
  const truthCue = cueFrame(c11, "truth", Math.round(d11 * 0.91), chapter.startFrame);

  // P12 cues
  const unplayableCue = cueFrame(c12, "unplayable", Math.round(d12 * 0.45), chapter.startFrame);
  const spentCue = cueFrame(c12, "spent", Math.round(d12 * 0.59), chapter.startFrame);
  const assumptionCue = cueFrame(c12, "assumption", Math.round(d12 * 0.76), chapter.startFrame);
  const deadCue = cueFrame(c12, "dead", Math.round(d12 * 0.91), chapter.startFrame);
  const deleteCue = cueFrame(c12, "delete", Math.round(d12 * 0.97), chapter.startFrame);

  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end, { keepAtEnd: true });

  // P10 smooth loop animations
  const n1Spring = springAt(frame, fps, strugglesCue, { damping: 20, stiffness: 105 });
  const n1Left = interpolate(n1Spring, [0, 1], [(1760 - CARD_W) / 2, LEFT_X]);
  const n1Top = interpolate(n1Spring, [0, 1], [360, TOP_Y]);
  const slashGuessP = progressBetween(frame, guessworkCue, guessworkCue + 18);
  const edge1P = progressBetween(frame, strugglesCue + 8, strugglesCue + 30);
  const edge2P = progressBetween(frame, clusterCue, clusterCue + 24);
  const edge3P = progressBetween(frame, durableCue, durableCue + 24);
  const edge4P = progressBetween(frame, scriptCue, scriptCue + 28);
  const orbitP = frame >= scriptCue ? ((frame - scriptCue) % 44) / 44 : 0;

  // P11 smooth centered -> 2-column glide (CARD_W 780 × 2 + 48 gap = 1608 centered on 1760)
  const upgrade2Spring = springAt(frame, fps, secondCue, { damping: 20, stiffness: 105 });
  const upgrade1Shift = interpolate(upgrade2Spring, [0, 1], [414, 0]);
  const proseCrossP = progressBetween(frame, executableCue, executableCue + 20);

  // P12 smooth compact glide (no jump-cut!) + cost bar ratio + prune sweep
  const assumeSpring = springAt(frame, fps, assumptionCue, { damping: 20, stiffness: 105 });
  const cardsY = interpolate(assumeSpring, [0, 1], [0, -28]);
  const cardsScale = interpolate(assumeSpring, [0, 1], [1, 0.91]);
  const costBarP = progressBetween(frame, spentCue, spentCue + 36);
  const pruneP = progressBetween(frame, deadCue, deleteCue + 12);

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="emerald">
      {/* P10 SFX */}
      <Sfx name="slide" from={strugglesCue} volume={0.24} />
      <Sfx name="toggle-off" from={guessworkCue} volume={0.28} />
      <Sfx name="data-blip" from={clusterCue} volume={0.26} />
      <Sfx name="pop-in" from={durableCue} volume={0.28} />
      <Sfx name="chime-positive" from={scriptCue} durationInFrames={36} volume={0.26} />

      {/* P11 SFX */}
      <Sfx name="pop-in" from={upgradesCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={executableCue} volume={0.28} />
      <Sfx name="tick-digital" from={formatCue} volume={0.22} />
      <Sfx name="tick-digital" from={forbiddenCue} volume={0.22} />
      <Sfx name="slide" from={secondCue} volume={0.24} />
      <Sfx name="tick-digital" from={logsCue} volume={0.24} />
      <Sfx name="tick-digital" from={screensCue} volume={0.24} />
      <Sfx name="success-ding" from={truthCue} durationInFrames={30} volume={0.25} />

      {/* P12 SFX */}
      <Sfx name="pop-in" from={unplayableCue} volume={0.28} />
      <Sfx name="cash-chime" from={spentCue} durationInFrames={42} volume={0.26} />
      <Sfx name="slide" from={assumptionCue} volume={0.24} />
      <Sfx name="swish" from={deadCue} volume={0.28} />

      {/* P10 — 4-Node Circular Steering Loop with 100% Flush SVG Connectors */}
      <SceneBeat window={w10}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          <div style={{ position: "absolute", top: 12, left: 0, right: 0, textAlign: "center" }}>
            <Pill tone="cyan" size="md">
              STEERING LOOP · TRACE-DRIVEN, NOT INTUITION-DRIVEN
            </Pill>
          </div>

          {/* Decoy "Guess Prompt Tweak" parked cleanly in top-center lane (y=88), crossed out on "guesswork" */}
          {frame >= resistCue ? (
            <div
              style={{
                position: "absolute",
                top: 86,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
                zIndex: 4,
              }}
            >
              <div style={slideUpStyle(frame, fps, resistCue, 14)}>
                <div
                  style={{
                    position: "relative",
                    backgroundColor: "rgba(251, 113, 133, 0.1)",
                    border: `2px solid ${TONE_STYLES.rose.main}`,
                    borderRadius: 999,
                    padding: "10px 28px",
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 10,
                  }}
                >
                  <X size={20} color={TONE_STYLES.rose.main} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 19,
                      fontWeight: 800,
                      color: TONE_STYLES.rose.main,
                    }}
                  >
                    Guesswork Prompt Tweak
                  </span>
                  {frame >= guessworkCue ? (
                    <div
                      style={{
                        position: "absolute",
                        left: 16,
                        top: "50%",
                        height: 3.5,
                        width: `calc(${slashGuessP * 100}% - 32px)`,
                        backgroundColor: TONE_STYLES.rose.main,
                        boxShadow: `0 0 12px ${TONE_STYLES.rose.main}`,
                      }}
                    />
                  ) : null}
                </div>
              </div>
            </div>
          ) : null}

          {/* Flush SVG Connectors — exact border-to-border coordinates, zero overlap! */}
          <svg
            width={1760}
            height={972}
            viewBox="0 0 1760 972"
            style={{ position: "absolute", inset: 0, pointerEvents: "none", overflow: "visible" }}
          >
            {/* Edge 1: N1 bottom (450, 416) -> N2 top (450, 564) */}
            {frame >= strugglesCue ? (
              <SvgLink
                x1={LEFT_CX}
                y1={TOP_Y + CARD_H}
                x2={LEFT_CX}
                y2={BOT_Y - 2}
                progress={edge1P}
                tone="amber"
                strokeWidth={3.5}
                arrow
              />
            ) : null}

            {/* Edge 2: N2 right (760, 672) -> N3 left (1000, 672) */}
            {frame >= clusterCue ? (
              <SvgLink
                x1={LEFT_X + CARD_W}
                y1={BOT_CY}
                x2={RIGHT_X - 2}
                y2={BOT_CY}
                progress={edge2P}
                tone="amber"
                strokeWidth={3.5}
                arrow
              />
            ) : null}

            {/* Edge 3: N3 top (1310, 564) -> N4 bottom (1310, 416) */}
            {frame >= durableCue ? (
              <SvgLink
                x1={RIGHT_CX}
                y1={BOT_Y}
                x2={RIGHT_CX}
                y2={TOP_Y + CARD_H + 2}
                progress={edge3P}
                tone="emerald"
                strokeWidth={3.5}
                arrow
              />
            ) : null}

            {/* Edge 4: N4 left (1000, 308) -> N1 right (760, 308) */}
            {frame >= scriptCue ? (
              <>
                <SvgLink
                  x1={RIGHT_X}
                  y1={TOP_CY}
                  x2={LEFT_X + CARD_W + 2}
                  y2={TOP_CY}
                  progress={edge4P}
                  tone="emerald"
                  strokeWidth={3.5}
                  arrow
                />
                <SvgPacket
                  x1={RIGHT_X}
                  y1={TOP_CY}
                  x2={LEFT_X + CARD_W + 6}
                  y2={TOP_CY}
                  progress={orbitP}
                  tone="emerald"
                  radius={10}
                  label="LOOP"
                />
              </>
            ) : null}
          </svg>

          {/* N1: Top-Left (starts dead-centered, glides to LEFT_X, TOP_Y on "struggles") */}
          <div style={{ position: "absolute", top: n1Top, left: n1Left }}>
            <LoopNode
              step="STEP 1"
              title="1. Run Real Ticket"
              detail="Start from real execution evidence on production tasks."
              tone="cyan"
            >
              <div style={{ display: "flex", gap: 10 }}>
                <Pill tone="cyan" size="sm">
                  Real Repo
                </Pill>
                <Pill tone="cyan" size="sm">
                  Full Telemetry
                </Pill>
              </div>
            </LoopNode>
          </div>

          {/* N2: Bottom-Left */}
          {frame >= strugglesCue ? (
            <div style={{ position: "absolute", top: BOT_Y, left: LEFT_X }}>
              <div style={slideUpStyle(frame, fps, strugglesCue, 22)}>
                <LoopNode
                  step="STEP 2"
                  title="2. Inspect Full Step Trace"
                  detail="Pinpoint exact tool, context, or verification breakdown."
                  tone="amber"
                >
                  <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                    {[
                      { label: "Misread Tool", cue: misreadCue },
                      { label: "Missing Fact", cue: lackedCue },
                      { label: "Skipped Check", cue: skippedCue },
                    ].map((tag) =>
                      frame >= tag.cue ? (
                        <div key={tag.label} style={slideUpStyle(frame, fps, tag.cue, 10)}>
                          <Pill tone="amber" size="sm">
                            {tag.label}
                          </Pill>
                        </div>
                      ) : null
                    )}
                  </div>
                </LoopNode>
              </div>
            </div>
          ) : null}

          {/* N3: Bottom-Right */}
          {frame >= clusterCue ? (
            <div style={{ position: "absolute", top: BOT_Y, left: RIGHT_X }}>
              <div style={slideUpStyle(frame, fps, clusterCue, 22)}>
                <LoopNode
                  step="STEP 3"
                  title="3. Cluster Recurring Flaws"
                  detail="Group repeated failure modes across multiple agent runs."
                  tone="amber"
                >
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 700,
                      color: TONE_STYLES.amber.main,
                    }}
                  >
                    Patterns over anecdotes · Root causes only
                  </div>
                </LoopNode>
              </div>
            </div>
          ) : null}

          {/* N4: Top-Right */}
          {frame >= durableCue ? (
            <div style={{ position: "absolute", top: TOP_Y, left: RIGHT_X }}>
              <div style={slideUpStyle(frame, fps, durableCue, 22)}>
                <LoopNode
                  step="STEP 4"
                  title="4. Add Cheapest Durable Control"
                  detail="Ship the smallest mechanical fix that prevents recurrence."
                  tone="emerald"
                >
                  <div style={{ display: "flex", gap: 8 }}>
                    <Pill tone="emerald" size="sm">
                      Tool Doc
                    </Pill>
                    <Pill tone="emerald" size="sm">
                      Startup Hook
                    </Pill>
                    <Pill tone="emerald" size="sm">
                      Script
                    </Pill>
                  </div>
                </LoopNode>
              </div>
            </div>
          ) : null}

          {/* Closing bottom tagline — mounts on "script" (3.8s settle time), glows on "systems" */}
          {frame >= scriptCue ? (
            <div
              style={{
                position: "absolute",
                top: 822,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, scriptCue, 16),
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "12px 32px",
                  boxShadow:
                    frame >= systemsCue
                      ? `0 0 36px ${TONE_STYLES.emerald.glow}`
                      : `0 0 18px ${TONE_STYLES.emerald.glow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 21,
                  fontWeight: 800,
                  color: TONE_STYLES.emerald.main,
                }}
              >
                Execution Traces → Real Systems Engineering
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P11 — Symmetric 2-Column Upgrades: Scripts > Prose + Live App in Git Worktree */}
      <SceneBeat window={w11}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          <div style={{ position: "absolute", top: 14, left: 0, right: 0, textAlign: "center" }}>
            <Pill tone="cyan" size="md">
              MARMELAB · 246-REPO PRODUCTION LESSONS
            </Pill>
          </div>

          {/* Symmetric fixed-width 1608px container (780 + 48 + 780) centered on 1760 (left=76) */}
          <div
            style={{
              position: "absolute",
              top: 112,
              left: 76,
              width: 1608,
              display: "flex",
              gap: 48,
            }}
          >
            {/* Upgrade 1 — starts centered (+414px), glides cleanly to left slot on "Second" */}
            <div style={{ width: 780, transform: `translateX(${upgrade1Shift}px)` }}>
              <div
                style={{
                  height: 676,
                  borderRadius: 28,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  boxShadow: `0 0 34px ${TOKENS.colors.accentGlow}`,
                  padding: "30px 34px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 800,
                      letterSpacing: "0.09em",
                      color: TOKENS.colors.accent,
                    }}
                  >
                    UPGRADE 1 · DETERMINISM
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 38,
                      fontWeight: 700,
                      marginTop: 6,
                    }}
                  >
                    Scripts Beat Prose Rules
                  </div>
                </div>

                {/* Fragile prose rule — crossed out cleanly when script enters */}
                {frame >= upgradesCue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, upgradesCue, 18),
                      position: "relative",
                      backgroundColor: "rgba(245, 158, 11, 0.1)",
                      border: `1.5px dashed ${TONE_STYLES.amber.main}`,
                      borderRadius: 16,
                      padding: "16px 20px",
                      opacity: frame >= executableCue ? 0.55 : 1,
                    }}
                  >
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 19,
                        color: TONE_STYLES.amber.main,
                        fontWeight: 700,
                      }}
                    >
                      “Please always check migrations before commit…”
                    </div>
                    <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                      Natural-language rules drift silently.
                    </div>
                    {frame >= executableCue ? (
                      <div
                        style={{
                          position: "absolute",
                          left: 14,
                          top: "46%",
                          height: 3.5,
                          width: `calc(${proseCrossP * 100}% - 28px)`,
                          backgroundColor: TONE_STYLES.rose.main,
                        }}
                      />
                    ) : null}
                  </div>
                ) : null}

                {/* Replacement arrow + Executable Script badge (in normal flex flow — ZERO overlap!) */}
                {frame >= executableCue ? (
                  <div
                    style={{
                      ...slideUpStyle(frame, fps, executableCue, 16),
                      display: "flex",
                      flexDirection: "column",
                      gap: 10,
                    }}
                  >
                    <div style={{ display: "flex", justifyContent: "center" }}>
                      <ArrowDown size={24} color={TONE_STYLES.emerald.main} />
                    </div>
                    <div
                      style={{
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        backgroundColor: TONE_STYLES.emerald.bg,
                        border: `2px solid ${TONE_STYLES.emerald.main}`,
                        borderRadius: 16,
                        padding: "14px 20px",
                        boxShadow: `0 0 28px ${TONE_STYLES.emerald.glow}`,
                      }}
                    >
                      <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                        <TerminalSquare size={22} color={TONE_STYLES.emerald.main} />
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 20,
                            fontWeight: 800,
                            color: TONE_STYLES.emerald.main,
                          }}
                        >
                          ./scripts/validate-migrations.sh
                        </span>
                      </div>
                      <Pill tone="emerald" size="sm">
                        0 DRIFT
                      </Pill>
                    </div>
                  </div>
                ) : null}

                {/* 3 Deterministic Script Examples synced to "format", "validate", "forbidden" */}
                {frame >= formatCue ? (
                  <div style={{ display: "flex", flexDirection: "column", gap: 10, marginTop: 4 }}>
                    {[
                      { cue: formatCue, cmd: "format-code.sh", desc: "Auto-format every diff" },
                      { cue: validateCue, cmd: "validate-migrations.sh", desc: "Check schema safety" },
                      { cue: forbiddenCue, cmd: "check-imports.sh", desc: "Block forbidden layer edges" },
                    ].map((row) =>
                      frame >= row.cue ? (
                        <div
                          key={row.cmd}
                          style={{
                            ...slideUpStyle(frame, fps, row.cue, 14),
                            display: "flex",
                            alignItems: "center",
                            justifyContent: "space-between",
                            backgroundColor: "rgba(52, 211, 153, 0.08)",
                            border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                            borderRadius: 12,
                            padding: "10px 16px",
                          }}
                        >
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.mono,
                              fontSize: 17,
                              fontWeight: 700,
                              color: TONE_STYLES.emerald.main,
                            }}
                          >
                            ✓ {row.cmd}
                          </span>
                          <span style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                            {row.desc}
                          </span>
                        </div>
                      ) : null
                    )}
                  </div>
                ) : null}
              </div>
            </div>

            {/* Upgrade 2 — Live App in Isolated Git Worktree */}
            {frame >= secondCue ? (
              <div style={{ width: 780 }}>
                <div
                  style={{
                    ...slideUpStyle(frame, fps, secondCue, 24),
                    height: 676,
                    borderRadius: 28,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${TONE_STYLES.emerald.border}`,
                    boxShadow: `0 0 38px ${TONE_STYLES.emerald.glow}`,
                    padding: "30px 34px",
                    display: "flex",
                    flexDirection: "column",
                    justifyContent: "space-between",
                  }}
                >
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 15,
                        fontWeight: 800,
                        letterSpacing: "0.09em",
                        color: TONE_STYLES.emerald.main,
                      }}
                    >
                      UPGRADE 2 · LIVE RUNTIME
                    </div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 38,
                        fontWeight: 700,
                        marginTop: 6,
                      }}
                    >
                      Boot the App in a Git Worktree
                    </div>

                    {/* Worktree command bar */}
                    <div
                      style={{
                        marginTop: 20,
                        borderRadius: 16,
                        backgroundColor: TOKENS.colors.surfaceMuted,
                        border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                        padding: "16px 20px",
                        display: "flex",
                        alignItems: "center",
                        gap: 12,
                      }}
                    >
                      <GitBranch size={22} color={TONE_STYLES.emerald.main} />
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 18,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        git worktree add ../agent-sandbox &amp;&amp; npm run dev
                      </span>
                    </div>

                    {/* 3 Live Ground-Truth Sensors synced individually */}
                    <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 14 }}>
                      {[
                        {
                          cue: logsCue,
                          icon: <ScrollText size={22} color={TONE_STYLES.emerald.main} />,
                          label: "Inspect Real Server Logs",
                          sub: "Catch runtime exceptions & stack traces directly",
                        },
                        {
                          cue: dbCue,
                          icon: <Database size={22} color={TONE_STYLES.emerald.main} />,
                          label: "Query Live Databases",
                          sub: "Verify migrations & persisted state end-to-end",
                        },
                        {
                          cue: screensCue,
                          icon: <MonitorSmartphone size={22} color={TONE_STYLES.emerald.main} />,
                          label: "Click Through Rendered UI Screens",
                          sub: "Confirm layout & interaction work visually",
                        },
                      ].map((sensor) =>
                        frame >= sensor.cue ? (
                          <div
                            key={sensor.label}
                            style={{
                              ...slideUpStyle(frame, fps, sensor.cue, 16),
                              display: "flex",
                              alignItems: "center",
                              gap: 16,
                              backgroundColor: TONE_STYLES.emerald.bg,
                              border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                              borderRadius: 16,
                              padding: "14px 20px",
                            }}
                          >
                            {sensor.icon}
                            <div>
                              <div
                                style={{
                                  fontFamily: TOKENS.fonts.display,
                                  fontSize: 22,
                                  fontWeight: 700,
                                  color: TOKENS.colors.textPrimary,
                                }}
                              >
                                {sensor.label}
                              </div>
                              <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                                {sensor.sub}
                              </div>
                            </div>
                          </div>
                        ) : null
                      )}
                    </div>
                  </div>

                  {frame >= truthCue ? (
                    <div style={{ ...slideUpStyle(frame, fps, truthCue, 14), display: "flex", justifyContent: "flex-end" }}>
                      <Pill tone="emerald" size="md">
                        <CheckCircle2 size={18} />
                        Ground Truth &gt; Hopeful Guesses
                      </Pill>
                    </div>
                  ) : null}
                </div>
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>

      {/* P12 — $9 vs $200 (>20× Cost Trap) + Smooth Lifecycle & Scissors Prune */}
      <SceneBeat window={w12}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          <div
            style={{
              position: "absolute",
              top: 12,
              left: 0,
              right: 0,
              display: "flex",
              justifyContent: "center",
            }}
          >
            <div
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 14,
                padding: "6px 20px 6px 8px",
                borderRadius: 999,
                backgroundColor: "rgba(28, 40, 66, 0.85)",
                border: `1.5px solid ${TONE_STYLES.amber.border}`,
              }}
            >
              <BrandChip name="anthropic" label="Anthropic · March 2026" size={20} tone="amber" />
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  fontWeight: 800,
                  letterSpacing: "0.07em",
                  color: TOKENS.colors.textSecondary,
                }}
              >
                SAME PRODUCT PROMPT · TWO HARNESSES
              </span>
            </div>
          </div>

          {/* Top 2-Card Comparison — smoothly glides & compacts on "assumption" (no jump-cut!) */}
          <div
            style={{
              position: "absolute",
              top: 96,
              left: 60,
              right: 60,
              transform: `translateY(${cardsY}px) scale(${cardsScale})`,
              transformOrigin: "top center",
            }}
          >
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 36 }}>
              {/* Solo Agent Card */}
              <div
                style={{
                  height: 410,
                  borderRadius: 28,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.amber.border}`,
                  padding: "30px 34px",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div>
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
                        fontSize: 17,
                        fontWeight: 800,
                        letterSpacing: "0.08em",
                        color: TONE_STYLES.amber.main,
                      }}
                    >
                      SOLO AGENT
                    </span>
                    <Pill tone="amber" size="sm">
                      MINIMAL HARNESS
                    </Pill>
                  </div>

                  {frame >= unplayableCue ? (
                    <div style={slideUpStyle(frame, fps, unplayableCue, 20)}>
                      <div style={{ display: "flex", gap: 28, marginTop: 22, alignItems: "baseline" }}>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 64,
                            fontWeight: 800,
                            color: TONE_STYLES.amber.main,
                          }}
                        >
                          $9
                        </span>
                        <span style={{ fontSize: 26, color: TOKENS.colors.textSecondary }}>
                          20 minutes
                        </span>
                      </div>
                      <div
                        style={{
                          marginTop: 18,
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 30,
                          fontWeight: 700,
                          color: TONE_STYLES.rose.main,
                        }}
                      >
                        ✕ Unplayable App
                      </div>
                      <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                        Fast &amp; inexpensive — but broken on delivery.
                      </div>
                    </div>
                  ) : (
                    <div
                      style={{
                        marginTop: 38,
                        fontSize: 22,
                        color: TOKENS.colors.textSecondary,
                        lineHeight: 1.5,
                      }}
                    >
                      Single autonomous agent running the product prompt directly…
                    </div>
                  )}
                </div>

                {/* Visual relative cost bar (4.5% of $200) */}
                {frame >= spentCue ? (
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        color: TOKENS.colors.textMuted,
                        marginBottom: 6,
                      }}
                    >
                      RELATIVE COMPUTE SPEND (1× BASELINE)
                    </div>
                    <div
                      style={{
                        height: 18,
                        borderRadius: 999,
                        backgroundColor: "rgba(255,255,255,0.06)",
                        overflow: "hidden",
                      }}
                    >
                      <div
                        style={{
                          width: `${4.5 * costBarP}%`,
                          minWidth: 18,
                          height: "100%",
                          borderRadius: 999,
                          backgroundColor: TONE_STYLES.amber.main,
                        }}
                      />
                    </div>
                  </div>
                ) : null}
              </div>

              {/* 3-Agent Full Harness Card */}
              <div
                style={{
                  height: 410,
                  borderRadius: 28,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${frame >= spentCue ? TONE_STYLES.rose.border : TONE_STYLES.cyan.border}`,
                  boxShadow: frame >= spentCue ? `0 0 38px ${TONE_STYLES.rose.glow}` : "none",
                  padding: "30px 34px",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div>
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
                        fontSize: 17,
                        fontWeight: 800,
                        letterSpacing: "0.08em",
                        color: TOKENS.colors.accent,
                      }}
                    >
                      3-AGENT FULL HARNESS
                    </span>
                    <Pill tone="cyan" size="sm">
                      PLANNER · GENERATOR · EVALUATOR
                    </Pill>
                  </div>

                  {frame >= spentCue ? (
                    <div style={slideUpStyle(frame, fps, spentCue, 20)}>
                      <div style={{ display: "flex", gap: 22, marginTop: 22, alignItems: "baseline" }}>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 64,
                            fontWeight: 800,
                            color: TOKENS.colors.accent,
                          }}
                        >
                          $200
                        </span>
                        <span style={{ fontSize: 26, color: TOKENS.colors.textSecondary }}>
                          6 hours
                        </span>
                        <Pill tone="rose" size="md">
                          &gt;20× COST
                        </Pill>
                      </div>
                      <div
                        style={{
                          marginTop: 18,
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 30,
                          fontWeight: 700,
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        ✓ 16 Working Features
                      </div>
                      <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                        Dramatically higher quality — at 22× the spend &amp; 18× the runtime.
                      </div>
                    </div>
                  ) : (
                    <div
                      style={{
                        marginTop: 38,
                        fontSize: 22,
                        color: TOKENS.colors.textSecondary,
                        lineHeight: 1.5,
                      }}
                    >
                      Dedicated Planner + Generator + Evaluator harness loop…
                    </div>
                  )}
                </div>

                {/* Visual relative cost bar (100% — 20× wider than Solo!) */}
                {frame >= spentCue ? (
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        color: TONE_STYLES.rose.main,
                        fontWeight: 700,
                        marginBottom: 6,
                      }}
                    >
                      RELATIVE COMPUTE SPEND (&gt;20× COST TRAP)
                    </div>
                    <div
                      style={{
                        height: 18,
                        borderRadius: 999,
                        backgroundColor: "rgba(255,255,255,0.06)",
                        overflow: "hidden",
                      }}
                    >
                      <div
                        style={{
                          width: `${100 * costBarP}%`,
                          height: "100%",
                          borderRadius: 999,
                          background: `linear-gradient(90deg, ${TOKENS.colors.accent}, ${TONE_STYLES.rose.main})`,
                        }}
                      />
                    </div>
                  </div>
                ) : null}
              </div>
            </div>
          </div>

          {/* Bottom Band: Harness Assumption Lifecycle + Scissors Prune Sweep */}
          {frame >= assumptionCue ? (
            <div style={{ position: "absolute", top: 534, left: 60, right: 60 }}>
              <div style={slideUpStyle(frame, fps, assumptionCue, 22)}>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 17,
                    fontWeight: 800,
                    letterSpacing: "0.08em",
                    color: TOKENS.colors.textSecondary,
                    textAlign: "center",
                    marginBottom: 16,
                  }}
                >
                  HARNESS ASSUMPTION LIFECYCLE · EVERY COMPONENT ENCODES A MODEL LIMITATION
                </div>
                <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                  {[
                    { label: "1. Model Gap", sub: "Today's weakness", tone: "amber" as const },
                    { label: "2. Add Scaffolding", sub: "Compensating hook", tone: "cyan" as const },
                    { label: "3. Next Model Arrives", sub: "Handles it natively", tone: "cyan" as const },
                    { label: "4. Dead Weight", sub: "Slows & bloats runs", tone: "rose" as const },
                  ].map((stage, i) => {
                    const isDead = i === 3;
                    const t = TONE_STYLES[stage.tone];
                    return (
                      <React.Fragment key={stage.label}>
                        <div
                          style={{
                            flex: 1,
                            height: 112,
                            borderRadius: 20,
                            backgroundColor:
                              isDead && frame >= deadCue
                                ? "rgba(251, 113, 133, 0.14)"
                                : TOKENS.colors.surface,
                            border: `2px solid ${isDead ? TONE_STYLES.rose.main : t.border}`,
                            display: "flex",
                            flexDirection: "column",
                            alignItems: "center",
                            justifyContent: "center",
                            textAlign: "center",
                            padding: "0 16px",
                            position: "relative",
                            overflow: "hidden",
                            opacity: isDead && pruneP > 0.6 ? 0.65 : 1,
                          }}
                        >
                          <span
                            style={{
                              fontFamily: TOKENS.fonts.display,
                              fontSize: 24,
                              fontWeight: 700,
                              color: isDead ? TONE_STYLES.rose.main : TOKENS.colors.textPrimary,
                            }}
                          >
                            {stage.label}
                          </span>
                          <span style={{ fontSize: 15, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                            {stage.sub}
                          </span>

                          {/* Animated cyan scissors slice across Dead Weight */}
                          {isDead && frame >= deadCue ? (
                            <div
                              style={{
                                position: "absolute",
                                left: 12,
                                top: "48%",
                                height: 4,
                                width: `calc(${pruneP * 100}% - 24px)`,
                                backgroundColor: TOKENS.colors.accent,
                                boxShadow: `0 0 18px ${TOKENS.colors.accent}`,
                              }}
                            />
                          ) : null}
                        </div>
                        {i < 3 ? (
                          <span style={{ fontSize: 28, fontWeight: 700, color: TOKENS.colors.textMuted }}>
                            →
                          </span>
                        ) : null}
                      </React.Fragment>
                    );
                  })}
                </div>
              </div>
            </div>
          ) : null}

          {/* Closing Prune Callout — enters cleanly on "dead" (3.4s settle time) */}
          {frame >= deadCue ? (
            <div
              style={{
                position: "absolute",
                top: 742,
                left: 0,
                right: 0,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, deadCue, 18),
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 14,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "15px 34px",
                  boxShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`,
                }}
              >
                <Scissors size={22} color={TONE_STYLES.emerald.main} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 21,
                    fontWeight: 800,
                    color: TONE_STYLES.emerald.main,
                  }}
                >
                  Regularly Benchmark &amp; Delete Outdated Scaffolding
                </span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
