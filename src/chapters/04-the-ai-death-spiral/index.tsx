import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { AlertTriangle, CheckCircle2, RefreshCw } from "lucide-react";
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
import { Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

// Locked geometry constants for P9 4-Node Feedback Loop inside 1680x780 canvas
const LOOP_W = 1680;
const LOOP_H = 780;
const BOX_W = 550;
const BOX_H = 192;
const PAD_X = 50;
const PAD_Y = 48;

const X_LEFT_CENTER = PAD_X + BOX_W / 2; // 325
const X_RIGHT_CENTER = LOOP_W - PAD_X - BOX_W / 2; // 1355
const Y_TOP_CENTER = PAD_Y + BOX_H / 2; // 144
const Y_BOT_CENTER = LOOP_H - PAD_Y - BOX_H / 2; // 636

// Chroma Context Rot decay curve inside 1640x160 SVG (x: 84..1560, y: 18..126)
const ROT_CURVE = "M 88 26 C 460 30, 810 54, 1080 92 C 1270 114, 1420 120, 1554 123";
const ROT_AREA = `${ROT_CURVE} L 1554 128 L 88 128 Z`;

export const DeathSpiralChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c8 = clips[0];
  const c9 = clips[1];
  const b8 = clipRange(c8, chapter.startFrame, 0, chapter.durationInFrames);
  const b9 = clipRange(c9, chapter.startFrame, 0, chapter.durationInFrames);

  // P8 cues
  const rewriteCue = cueFrame(c8, "rewrite", 176, chapter.startFrame);
  const bluntlyCue = cueFrame(c8, "bluntly", 367, chapter.startFrame);
  const structuredCue = cueFrame(c8, "structured", 516, chapter.startFrame);
  const boundariesCue = cueFrame(c8, "boundaries", 700, chapter.startFrame);
  const contextCue = cueFrame(c8, "context", 770, chapter.startFrame, 0);
  const chromaCue = cueFrame(c8, "Chroma's", 812, chapter.startFrame);
  const noisierCue = cueFrame(c8, "noisier", 959, chapter.startFrame);
  const degradeCue = cueFrame(c8, "degrade", 996, chapter.startFrame);

  // P9 cues
  const spiralCue = cueFrame(c9, "spiral", 1261, chapter.startFrame);
  const templateCue = cueFrame(c9, "template", 1488, chapter.startFrame);
  const imitateCue = cueFrame(c9, "imitate", 1536, chapter.startFrame);
  const fiveCue = cueFrame(c9, "five", 1676, chapter.startFrame);
  const draggingCue = cueFrame(c9, "dragging", 1794, chapter.startFrame);
  const sabotagesCue = cueFrame(c9, "sabotages", 2018, chapter.startFrame) - 14;

  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end, { keepAtEnd: true });

  // P8 progressive vertical centering -> reframing as comparison and Chroma chart appear
  const p8CompLift = springAt(frame, fps, structuredCue, { damping: 20, stiffness: 115, mass: 1 });
  const p8ChromaLift = springAt(frame, fps, chromaCue, { damping: 20, stiffness: 115, mass: 1 });
  const p8OffsetY =
    interpolate(p8CompLift, [0, 1], [230, 108]) - interpolate(p8ChromaLift, [0, 1], [0, 108]);

  const strike = progressBetween(frame, rewriteCue, rewriteCue + 22);
  const curveProgress = interpolate(frame, [chromaCue + 20, degradeCue + 24], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.inOut(Easing.quad),
  });
  const rotClipW = interpolate(curveProgress, [0, 1], [88, 1564]);

  // P9 Step 1 starts centered in the loop canvas, then glides to top-left on "spiral"
  const p9Expand = springAt(frame, fps, spiralCue, { damping: 20, stiffness: 110, mass: 1 });
  const step1ShiftX = interpolate(p9Expand, [0, 1], [(LOOP_W - BOX_W) / 2 - PAD_X, 0]);
  const step1ShiftY = interpolate(p9Expand, [0, 1], [(LOOP_H - BOX_H) / 2 - PAD_Y, 0]);

  const link12 = progressBetween(frame, templateCue - 12, templateCue + 18);
  const link23 = progressBetween(frame, fiveCue - 12, fiveCue + 18);
  const link34 = progressBetween(frame, draggingCue, draggingCue + 26);
  const link41 = progressBetween(frame, draggingCue + 20, draggingCue + 46);

  const hubTemplateO =
    springAt(frame, fps, templateCue) * (1 - fadeIn(frame, sabotagesCue, 12));
  const hubSabotageSpring = springAt(frame, fps, sabotagesCue);

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="rose">
      <Sfx name="toggle-off" from={rewriteCue} volume={0.28} />
      <Sfx name="slide" from={structuredCue} volume={0.26} />
      <Sfx name="marker-draw" from={chromaCue + 18} volume={0.26} />
      <Sfx name="ping-radar" from={degradeCue} volume={0.28} />
      <Sfx name="scale-up" from={spiralCue} volume={0.28} />
      <Sfx name="pop-in" from={templateCue} volume={0.26} />
      <Sfx name="pop-in" from={fiveCue} volume={0.26} />
      <Sfx name="error-buzz" from={draggingCue} volume={0.28} />
      <Sfx name="thud-low" from={sabotagesCue} volume={0.3} />

      {/* ================= P8: Rewrite Myth + Chroma Context Rot ================= */}
      <SceneBeat window={w8}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            gap: 18,
            alignItems: "stretch",
            paddingTop: 26,
            transform: `translateY(${p8OffsetY}px)`,
          }}
        >
          <SectionTitle
            title='The "AI Will Rewrite It" Myth'
            tone="amber"
            align="center"
            style={{ marginBottom: 0 }}
          />

          {/* Myth Quote Bubble + SIG Blunt Verdict */}
          <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
            <div style={{ position: "relative" }}>
              <Card
                tone={frame >= rewriteCue ? "neutral" : "amber"}
                glow={frame < rewriteCue}
                padding={18}
                style={{ textAlign: "center", paddingLeft: 36, paddingRight: 36 }}
              >
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 32,
                    fontWeight: 700,
                    color: frame >= rewriteCue ? TOKENS.colors.textMuted : TOKENS.colors.textPrimary,
                  }}
                >
                  “Why care about clean code if AI can rewrite it for free?”
                </span>
              </Card>
              <div
                style={{
                  position: "absolute",
                  left: "5%",
                  right: "5%",
                  top: "50%",
                  height: 5,
                  borderRadius: 999,
                  backgroundColor: TOKENS.colors.accentRose,
                  boxShadow: `0 0 14px ${TOKENS.colors.accentRoseGlow}`,
                  transform: `scaleX(${strike})`,
                  transformOrigin: "left center",
                }}
              />
            </div>

            <div style={{ height: 42, display: "flex", alignItems: "center" }}>
              <div style={slideUpStyle(frame, fps, bluntlyCue, 14)}>
                <Pill tone="emerald" size="md">
                  SIG 2026: AI WORKS BEST INSIDE WELL-STRUCTURED CODEBASES
                </Pill>
              </div>
            </div>
          </div>

          {/* Clean Modular vs Tangled Duplicated Comparison */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 26 }}>
            <div style={slideUpStyle(frame, fps, structuredCue, 22)}>
              <Card tone="emerald" glow padding={22} style={{ height: 256, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                      CLEAN MODULAR REPO
                    </span>
                    <Pill tone="emerald" size="sm">
                      <CheckCircle2 size={15} />
                      <span>HIGH AGENT ACCURACY</span>
                    </Pill>
                  </div>
                  <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 10, marginTop: 14 }}>
                    {["domain/", "ports/", "adapters/", "shared/", "core/", "api/"].map((m) => (
                      <div
                        key={m}
                        style={{
                          height: 44,
                          borderRadius: 10,
                          border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                          backgroundColor: TONE_STYLES.emerald.bg,
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "center",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          fontWeight: 700,
                          color: TOKENS.colors.accentEmerald,
                        }}
                      >
                        {m}
                      </div>
                    ))}
                  </div>
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, opacity: fadeIn(frame, boundariesCue, 14) }}>
                  Clear module boundaries · consistent naming · clean context
                </div>
              </Card>
            </div>

            <div style={slideUpStyle(frame, fps, structuredCue + 12, 22)}>
              <Card tone="rose" glow padding={22} style={{ height: 256, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                      TANGLED DUPLICATED REPO
                    </span>
                    <Pill tone="rose" size="sm">
                      <AlertTriangle size={15} />
                      <span>DEGRADED ACCURACY</span>
                    </Pill>
                  </div>
                  <div style={{ display: "flex", flexDirection: "column", gap: 8, marginTop: 14 }}>
                    {[
                      { id: "c1", text: "orders/pricing.ts   — duplicate copy #1" },
                      { id: "c2", text: "billing/tax.ts      — duplicate copy #2" },
                      { id: "c3", text: "webhooks/totals.ts  — duplicate copy #3" },
                      { id: "c4", text: "legacy/auth-v1.ts   + parallel v2 wrapper" },
                    ].map((row) => (
                      <div
                        key={row.id}
                        style={{
                          height: 31,
                          borderRadius: 8,
                          border: `1.5px dashed ${TONE_STYLES.rose.border}`,
                          backgroundColor: TONE_STYLES.rose.bg,
                          display: "flex",
                          alignItems: "center",
                          padding: "0 14px",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 700,
                          color: TOKENS.colors.accentRose,
                        }}
                      >
                        {row.text}
                      </div>
                    ))}
                  </div>
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, opacity: fadeIn(frame, contextCue, 14) }}>
                  Bloated, noisy context degrades agent reasoning
                </div>
              </Card>
            </div>
          </div>

          {/* Chroma Context Rot Chart (enters fresh on Chroma's cue — zero frame-0 spoiler) */}
          <div style={slideUpStyle(frame, fps, chromaCue, 22)}>
            <Card tone="rose" padding={20} style={{ height: 230, position: "relative" }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentRose }}>
                  CHROMA CONTEXT ROT RESEARCH · 18 FRONTIER MODELS
                </span>
                <div style={slideUpStyle(frame, fps, degradeCue, 12)}>
                  <Pill tone="rose" size="sm">ACCURACY FAILS LONG BEFORE TOKEN LIMITS</Pill>
                </div>
              </div>

              <svg width="100%" height={154} viewBox="0 0 1640 154" style={{ marginTop: 6, overflow: "visible" }}>
                <defs>
                  <linearGradient id="ch4-rot-fill" x1="0%" y1="0%" x2="0%" y2="100%">
                    <stop offset="0%" stopColor={TOKENS.colors.accentRose} stopOpacity={0.28} />
                    <stop offset="100%" stopColor={TOKENS.colors.accentRose} stopOpacity={0.02} />
                  </linearGradient>
                  <clipPath id="ch4-rot-clip">
                    <rect x={0} y={0} width={rotClipW} height={154} />
                  </clipPath>
                </defs>

                {/* Axes */}
                <line x1={84} y1={18} x2={84} y2={128} stroke="rgba(255,255,255,0.22)" strokeWidth={2} />
                <line x1={84} y1={128} x2={1560} y2={128} stroke="rgba(255,255,255,0.22)" strokeWidth={2} />
                <text x={72} y={28} textAnchor="end" fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>100%</text>
                <text x={72} y={78} textAnchor="end" fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>50%</text>
                <text x={72} y={130} textAnchor="end" fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>0%</text>

                <text x={88} y={148} fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>CLEAN SHORT INPUT</text>
                <text x={820} y={148} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>
                  LONGER, NOISIER REPO CONTEXT →
                </text>
                <text x={1556} y={148} textAnchor="end" fill={TOKENS.colors.textMuted} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={700}>100% TOKEN LIMIT</text>

                {/* Area fill + decay stroke */}
                <path d={ROT_AREA} fill="url(#ch4-rot-fill)" clipPath="url(#ch4-rot-clip)" />
                <SvgPathDraw d={ROT_CURVE} progress={curveProgress} tone="rose" strokeWidth={5.5} />

                {/* Early failure threshold marker */}
                {frame >= noisierCue ? (
                  <g opacity={fadeIn(frame, noisierCue, 14)}>
                    <line x1={1080} y1={18} x2={1080} y2={128} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} strokeDasharray="7 5" />
                    <circle cx={1080} cy={92} r={14} fill={TOKENS.colors.accentRoseGlow} />
                    <circle cx={1080} cy={92} r={6} fill={TOKENS.colors.accentRose} stroke={TOKENS.colors.textPrimary} strokeWidth={2} />
                    <text x={1096} y={40} fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={15} fontWeight={800}>
                      REASONING DEGRADES HERE (~65% WINDOW)
                    </text>
                  </g>
                ) : null}
              </svg>
            </Card>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P9: 4-Node Compounding AI Degradation Loop ================= */}
      <SceneBeat window={w9}>
        <div style={{ position: "relative", width: LOOP_W, height: LOOP_H, margin: "0 auto" }}>
          {/* Locked-geometry SVG Connectors & Packets */}
          <svg
            width={LOOP_W}
            height={LOOP_H}
            viewBox={`0 0 ${LOOP_W} ${LOOP_H}`}
            style={{ position: "absolute", inset: 0, overflow: "visible", pointerEvents: "none" }}
          >
            {/* 1 -> 2 (Top horizontal) */}
            <SvgLink x1={PAD_X + BOX_W + 6} y1={Y_TOP_CENTER} x2={LOOP_W - PAD_X - BOX_W - 6} y2={Y_TOP_CENTER} progress={link12} tone="cyan" strokeWidth={5} arrow />
            {/* 2 -> 3 (Right vertical) */}
            <SvgLink x1={X_RIGHT_CENTER} y1={PAD_Y + BOX_H + 6} x2={X_RIGHT_CENTER} y2={LOOP_H - PAD_Y - BOX_H - 6} progress={link23} tone="rose" strokeWidth={5} arrow />
            {/* 3 -> 4 (Bottom horizontal) */}
            <SvgLink x1={LOOP_W - PAD_X - BOX_W - 6} y1={Y_BOT_CENTER} x2={PAD_X + BOX_W + 6} y2={Y_BOT_CENTER} progress={link34} tone="rose" strokeWidth={5} arrow />
            {/* 4 -> 1 (Left vertical, closing the spiral) */}
            <SvgLink x1={X_LEFT_CENTER} y1={LOOP_H - PAD_Y - BOX_H - 6} x2={X_LEFT_CENTER} y2={PAD_Y + BOX_H + 6} progress={link41} tone="rose" strokeWidth={5} arrow />

            {/* Live animated packets circulating clockwise */}
            {frame >= imitateCue ? (
              <SvgPacket
                x1={PAD_X + BOX_W + 14}
                y1={Y_TOP_CENTER}
                x2={LOOP_W - PAD_X - BOX_W - 14}
                y2={Y_TOP_CENTER}
                progress={pulse(frame, imitateCue, 64)}
                tone="cyan"
                radius={9}
                label="reads template"
              />
            ) : null}
            {frame >= fiveCue + 16 ? (
              <SvgPacket
                x1={X_RIGHT_CENTER}
                y1={PAD_Y + BOX_H + 14}
                x2={X_RIGHT_CENTER}
                y2={LOOP_H - PAD_Y - BOX_H - 14}
                progress={pulse(frame, fiveCue + 16, 64)}
                tone="rose"
                radius={9}
                label="copies ×5"
              />
            ) : null}
            {frame >= draggingCue + 24 ? (
              <SvgPacket
                x1={LOOP_W - PAD_X - BOX_W - 14}
                y1={Y_BOT_CENTER}
                x2={PAD_X + BOX_W + 14}
                y2={Y_BOT_CENTER}
                progress={pulse(frame, draggingCue + 24, 52)}
                tone="rose"
                radius={10}
                label="token bloat"
              />
            ) : null}
            {frame >= draggingCue + 38 ? (
              <SvgPacket
                x1={X_LEFT_CENTER}
                y1={LOOP_H - PAD_Y - BOX_H - 14}
                x2={X_LEFT_CENTER}
                y2={PAD_Y + BOX_H + 14}
                progress={pulse(frame, draggingCue + 38, 52)}
                tone="rose"
                radius={10}
                label="worse edits"
              />
            ) : null}
          </svg>

          {/* Step 1: Starts centered, smoothly reframes to Top-Left on "spiral" */}
          <div
            style={{
              position: "absolute",
              left: PAD_X,
              top: PAD_Y,
              width: BOX_W,
              transform: `translate(${step1ShiftX}px, ${step1ShiftY}px)`,
            }}
          >
            <div style={slideUpStyle(frame, fps, b9.start + 6, 18)}>
              <Card tone="amber" glow={frame < templateCue} padding={24} style={{ height: BOX_H, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                <Pill tone="amber" size="sm" style={{ alignSelf: "flex-start" }}>STEP 1 · TODAY</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>
                  Sloppy shortcut merged
                </div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                  Duplicated, poorly bounded code ships cleanly.
                </div>
              </Card>
            </div>
          </div>

          {/* Step 2: Top-Right */}
          <div style={{ position: "absolute", right: PAD_X, top: PAD_Y, width: BOX_W }}>
            <div style={slideUpStyle(frame, fps, templateCue - 8, 20)}>
              <Card tone="cyan" padding={24} style={{ height: BOX_H, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                <Pill tone="cyan" size="sm" style={{ alignSelf: "flex-start" }}>STEP 2 · TOMORROW</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>
                  Agent reads repo as template
                </div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                  Agents imitate whichever patterns sit closest to the edit.
                </div>
              </Card>
            </div>
          </div>

          {/* Step 3: Bottom-Right */}
          <div style={{ position: "absolute", right: PAD_X, bottom: PAD_Y, width: BOX_W }}>
            <div style={slideUpStyle(frame, fps, fiveCue - 8, 20)}>
              <Card tone="rose" padding={24} style={{ height: BOX_H, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                <Pill tone="rose" size="sm" style={{ alignSelf: "flex-start" }}>STEP 3 · COPIED ×5</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>
                  Bad pattern clones across 5 services
                </div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                  Retrieval gets confused; context bloats rapidly.
                </div>
              </Card>
            </div>
          </div>

          {/* Step 4: Bottom-Left */}
          <div style={{ position: "absolute", left: PAD_X, bottom: PAD_Y, width: BOX_W }}>
            <div style={slideUpStyle(frame, fps, draggingCue, 20)}>
              <Card tone="rose" glow padding={24} style={{ height: BOX_H, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                <Pill tone="rose" size="sm" style={{ alignSelf: "flex-start" }}>STEP 4 · EVERY RUN PAYS</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>
                  Higher token burn, worse edits
                </div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                  The degradation spiral closes — and accelerates.
                </div>
              </Card>
            </div>
          </div>

          {/* Center Hub: Phase 1 (Template Pill) -> Phase 2 (Sabotage Centerpiece) */}
          {hubTemplateO > 0.01 ? (
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: "50%",
                transform: "translate(-50%, -50%)",
                opacity: hubTemplateO,
              }}
            >
              <Pill tone="cyan" size="lg">
                <RefreshCw size={22} />
                <span>REPO FILES = THE AGENT&apos;S REFERENCE TEMPLATE</span>
              </Pill>
            </div>
          ) : null}

          {hubSabotageSpring > 0.01 ? (
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: "50%",
                transform: `translate(-50%, -50%) scale(${interpolate(hubSabotageSpring, [0, 1], [0.88, 1])})`,
                opacity: hubSabotageSpring,
              }}
            >
              <Card tone="rose" glow padding={26} style={{ textAlign: "center", width: 580 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.12em", color: TOKENS.colors.accentRose }}>
                  SELF-REINFORCING DEGRADATION SPIRAL
                </div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700, marginTop: 8, color: TOKENS.colors.textPrimary }}>
                  Debt sabotages machine speed
                </div>
              </Card>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
