import React from "react";
import { ArrowDown, Cpu, Layers, Shield, Wrench } from "lucide-react";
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
import { BrandChip } from "../../ui/logos";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const FromPromptsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const c2 = clips[0];
  const c3 = clips[1];
  const b2 = clipRange(c2, chapter.startFrame, 0, chapter.durationInFrames);
  const b3 = clipRange(c3, chapter.startFrame, b2.end, chapter.durationInFrames);
  const d2 = c2?.durationInFrames ?? 300;
  const d3 = c3?.durationInFrames ?? 300;

  // Paragraph 2 cues — anchored to the start of each concept so there are zero long static holds
  const promptCue = cueFrame(c2, "prompt", Math.round(d2 * 0.17), chapter.startFrame);
  const contextCue = cueFrame(c2, "context", Math.round(d2 * 0.26), chapter.startFrame);
  const harnessCue = cueFrame(c2, "steps", Math.round(d2 * 0.44), chapter.startFrame);
  const instrCue = cueFrame(c2, "instructions", Math.round(d2 * 0.58), chapter.startFrame);
  const ifaceCue = cueFrame(c2, "interfaces", Math.round(d2 * 0.62), chapter.startFrame);
  const sandboxCue = cueFrame(c2, "sandboxes", Math.round(d2 * 0.65), chapter.startFrame);
  const hooksCue = cueFrame(c2, "hooks", Math.round(d2 * 0.69), chapter.startFrame);
  const loopsCue = cueFrame(c2, "loops", Math.round(d2 * 0.72), chapter.startFrame);
  const formulaCue = cueFrame(c2, "formula", Math.round(d2 * 0.78), chapter.startFrame);
  const horseCue = cueFrame(c2, "horsepower", Math.round(d2 * 0.9), chapter.startFrame);

  // Paragraph 3 cues — synced 1-to-1 with each ring & outer repo module
  const innerCue = cueFrame(c3, "inner", Math.round(d3 * 0.21), chapter.startFrame);
  const outerCue = cueFrame(c3, "leverage", Math.round(d3 * 0.36), chapter.startFrame);
  const mapsCue = cueFrame(c3, "maps", Math.round(d3 * 0.52), chapter.startFrame);
  const lintersCue = cueFrame(c3, "linters", Math.round(d3 * 0.55), chapter.startFrame);
  const preCommitCue = cueFrame(c3, "hooks", Math.round(d3 * 0.58), chapter.startFrame);
  const envCue = cueFrame(c3, "environments", Math.round(d3 * 0.61), chapter.startFrame);
  const evalCue = cueFrame(c3, "evaluators", Math.round(d3 * 0.65), chapter.startFrame);
  const steerCue = cueFrame(c3, "steer", Math.round(d3 * 0.78), chapter.startFrame);
  const shiftsCue = cueFrame(c3, "shifts", Math.round(d3 * 0.86), chapter.startFrame);
  const constraintCue = cueFrame(c3, "constraint", Math.round(d3 * 0.93), chapter.startFrame);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end, { keepAtEnd: true });

  // P2 ring expansion springs (largest rendered in back, smallest in front — zero washout)
  const r1Spring = springAt(frame, fps, promptCue, { damping: 18, stiffness: 125 });
  const r2Spring = springAt(frame, fps, contextCue, { damping: 18, stiffness: 120 });
  const r3Spring = springAt(frame, fps, harnessCue, { damping: 18, stiffness: 110 });
  const formulaSpring = springAt(frame, fps, formulaCue, { damping: 20, stiffness: 105 });

  // Concentric SVG center glides smoothly from dead-center (880) -> left (470) when formula mounts
  const ringsLeft = interpolate(formulaSpring, [0, 1], [520, 90]);
  const ringsScale = interpolate(formulaSpring, [0, 1], [1, 0.9]);

  // P3 smooth reframe when OpenAI quote spotlight enters on the right
  const steerSpring = springAt(frame, fps, steerCue, { damping: 20, stiffness: 105 });
  const chassisLeft = interpolate(steerSpring, [0, 1], [320, 24]);
  const chassisScale = interpolate(steerSpring, [0, 1], [1, 0.95]);
  const innerSpring = springAt(frame, fps, innerCue, { damping: 18, stiffness: 125 });
  const outerSpring = springAt(frame, fps, outerCue, { damping: 18, stiffness: 115 });

  // 5 outer components docked radially around Ring 3 in P2
  const outerComponents = [
    { label: "System Instructions", cue: instrCue, angleDeg: -145 },
    { label: "Tool Interfaces", cue: ifaceCue, angleDeg: -35 },
    { label: "Execution Sandboxes", cue: sandboxCue, angleDeg: 18 },
    { label: "Verification Hooks", cue: hooksCue, angleDeg: 162 },
    { label: "Recovery Loops", cue: loopsCue, angleDeg: 90 },
  ];

  // 5 repo-owned modules docked cleanly inside the Outer Harness tray in P3
  const repoModules = [
    { label: "Repo Map", cue: mapsCue },
    { label: "Custom Linters", cue: lintersCue },
    { label: "Pre-Commit Hooks", cue: preCommitCue },
    { label: "Test Sandboxes", cue: envCue },
    { label: "Evaluators", cue: evalCue },
  ];

  const corePulse = 0.5 + 0.5 * Math.sin(frame * 0.08);
  const slashP = progressBetween(frame, constraintCue, constraintCue + 24);

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="cyan">
      {/* P2 SFX */}
      <Sfx name="pop-in" from={promptCue} volume={0.28} />
      <Sfx name="scale-up" from={contextCue} durationInFrames={36} volume={0.26} />
      <Sfx name="power-up" from={harnessCue} durationInFrames={42} volume={0.2} />
      <Sfx name="tick-digital" from={instrCue} volume={0.2} />
      <Sfx name="tick-digital" from={sandboxCue} volume={0.2} />
      <Sfx name="tick-digital" from={loopsCue} volume={0.22} />
      <Sfx name="magnetic-snap" from={formulaCue} volume={0.28} />
      <Sfx name="chime-positive" from={horseCue} durationInFrames={32} volume={0.24} />

      {/* P3 SFX */}
      <Sfx name="pop-in" from={innerCue} volume={0.28} />
      <Sfx name="scale-up" from={outerCue} durationInFrames={40} volume={0.26} />
      <Sfx name="data-blip" from={mapsCue} volume={0.22} />
      <Sfx name="data-blip" from={preCommitCue} volume={0.22} />
      <Sfx name="data-blip" from={evalCue} volume={0.24} />
      <Sfx name="chime-positive" from={steerCue} durationInFrames={36} volume={0.26} />
      <Sfx name="magnetic-snap" from={constraintCue} volume={0.26} />

      {/* Paragraph 2 — 3-Layer Concentric Evolution + Agent = Model + Harness */}
      <SceneBeat window={w2}>
        <div style={{ position: "relative", width: 1760, height: 972 }}>
          <div style={{ position: "absolute", top: 22, left: 0, right: 0 }}>
            <SectionTitle
              title="From Prompting to Harness Engineering"
              tone="cyan"
              align="center"
              style={{ marginBottom: 0 }}
            />
          </div>

          {/* Concentric 3-Layer SVG Diagram — glides left when formula card enters */}
          <div
            style={{
              position: "absolute",
              left: ringsLeft,
              top: 132,
              width: 720,
              height: 740,
              transform: `scale(${ringsScale})`,
              transformOrigin: "center center",
            }}
          >
            <svg
              width={720}
              height={720}
              viewBox="0 0 720 720"
              style={{ position: "absolute", top: 0, left: 0, overflow: "visible" }}
            >
              {/* Faint blueprint guide rings visible from frame 0 (structural scaffold, no spoiler labels) */}
              <circle
                cx={360}
                cy={360}
                r={320}
                fill="none"
                stroke="rgba(255, 255, 255, 0.08)"
                strokeWidth={1.5}
                strokeDasharray="6 8"
              />
              <circle
                cx={360}
                cy={360}
                r={224}
                fill="none"
                stroke="rgba(255, 255, 255, 0.08)"
                strokeWidth={1.5}
                strokeDasharray="6 8"
              />
              <circle
                cx={360}
                cy={360}
                r={134}
                fill="none"
                stroke="rgba(255, 255, 255, 0.1)"
                strokeWidth={1.5}
                strokeDasharray="5 7"
              />

              {/* Layer 3 — Outer Harness Ring (rendered FIRST so it sits cleanly behind inner rings) */}
              {r3Spring > 0.01 ? (
                <g
                  opacity={r3Spring}
                  transform={`translate(360 360) scale(${interpolate(r3Spring, [0, 1], [0.84, 1])}) translate(-360 -360)`}
                >
                  <circle
                    cx={360}
                    cy={360}
                    r={320}
                    fill="rgba(52, 211, 153, 0.07)"
                    stroke={TONE_STYLES.emerald.main}
                    strokeWidth={3.5}
                  />
                  <text
                    x={360}
                    y={82}
                    textAnchor="middle"
                    fill={TONE_STYLES.emerald.main}
                    fontFamily={TOKENS.fonts.display}
                    fontSize={24}
                    fontWeight={700}
                  >
                    3 · Harness Engineering
                  </text>
                  <text
                    x={360}
                    y={107}
                    textAnchor="middle"
                    fill={TOKENS.colors.textSecondary}
                    fontFamily={TOKENS.fonts.sans}
                    fontSize={16}
                  >
                    Entire engineered system around the model
                  </text>
                </g>
              ) : null}

              {/* Layer 2 — Context Engineering */}
              {r2Spring > 0.01 ? (
                <g
                  opacity={r2Spring}
                  transform={`translate(360 360) scale(${interpolate(r2Spring, [0, 1], [0.82, 1])}) translate(-360 -360)`}
                >
                  <circle
                    cx={360}
                    cy={360}
                    r={224}
                    fill="rgba(56, 189, 248, 0.09)"
                    stroke={TONE_STYLES.cyan.main}
                    strokeWidth={3}
                  />
                  <text
                    x={360}
                    y={178}
                    textAnchor="middle"
                    fill={TONE_STYLES.cyan.main}
                    fontFamily={TOKENS.fonts.display}
                    fontSize={23}
                    fontWeight={700}
                  >
                    2 · Context Engineering
                  </text>
                  <text
                    x={360}
                    y={202}
                    textAnchor="middle"
                    fill={TOKENS.colors.textSecondary}
                    fontFamily={TOKENS.fonts.sans}
                    fontSize={15}
                  >
                    Files · Memories · Tool outputs
                  </text>
                </g>
              ) : null}

              {/* Layer 1 — Prompt Engineering */}
              {r1Spring > 0.01 ? (
                <g
                  opacity={r1Spring}
                  transform={`translate(360 360) scale(${interpolate(r1Spring, [0, 1], [0.78, 1])}) translate(-360 -360)`}
                >
                  <circle
                    cx={360}
                    cy={360}
                    r={134}
                    fill="rgba(245, 158, 11, 0.12)"
                    stroke={TONE_STYLES.amber.main}
                    strokeWidth={3}
                  />
                  <text
                    x={360}
                    y={270}
                    textAnchor="middle"
                    fill={TONE_STYLES.amber.main}
                    fontFamily={TOKENS.fonts.display}
                    fontSize={21}
                    fontWeight={700}
                  >
                    1 · Prompt
                  </text>
                  <text
                    x={360}
                    y={292}
                    textAnchor="middle"
                    fill={TOKENS.colors.textSecondary}
                    fontFamily={TOKENS.fonts.sans}
                    fontSize={14}
                  >
                    Wording one request
                  </text>
                </g>
              ) : null}

              {/* Central Model Core — alive from frame 0 */}
              <circle
                cx={360}
                cy={360}
                r={58 + corePulse * 4}
                fill={TOKENS.colors.accentGlow}
                opacity={0.45}
              />
              <circle
                cx={360}
                cy={360}
                r={54}
                fill={TOKENS.colors.surfaceElevated}
                stroke={TOKENS.colors.accent}
                strokeWidth={2.5}
              />
              <text
                x={360}
                y={356}
                textAnchor="middle"
                fill={TOKENS.colors.accent}
                fontFamily={TOKENS.fonts.mono}
                fontSize={14}
                fontWeight={800}
                letterSpacing="0.08em"
              >
                MODEL
              </text>
              <text
                x={360}
                y={376}
                textAnchor="middle"
                fill={TOKENS.colors.textSecondary}
                fontFamily={TOKENS.fonts.mono}
                fontSize={13}
              >
                CORE
              </text>

              {/* Radial perimeter tick dots for each of the 5 harness subsystems */}
              {outerComponents.map((comp) => {
                const sp = springAt(frame, fps, comp.cue, { damping: 16, stiffness: 150 });
                if (sp <= 0.01) return null;
                const rad = (comp.angleDeg * Math.PI) / 180;
                const x1 = 360 + Math.cos(rad) * 320;
                const y1 = 360 + Math.sin(rad) * 320;
                return (
                  <g key={comp.label} opacity={sp}>
                    <circle cx={x1} cy={y1} r={10} fill={TONE_STYLES.emerald.glow} />
                    <circle
                      cx={x1}
                      cy={y1}
                      r={5.5}
                      fill={TONE_STYLES.emerald.main}
                      stroke={TOKENS.colors.textPrimary}
                      strokeWidth={1.5}
                    />
                  </g>
                );
              })}
            </svg>

            {/* Opening sub-beat pill before Prompt ring mounts */}
            {frame < promptCue ? (
              <div
                style={{
                  position: "absolute",
                  bottom: 24,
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
                    gap: 10,
                    backgroundColor: "rgba(28, 40, 66, 0.85)",
                    border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                    borderRadius: 999,
                    padding: "10px 24px",
                  }}
                >
                  <Layers size={19} color={TOKENS.colors.accent} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 19,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Three Evolving Layers Around the Model
                  </span>
                </div>
              </div>
            ) : null}

            {/* 5 compact subsystem pills docked cleanly along the bottom arc once enumerated */}
            {frame >= instrCue ? (
              <div
                style={{
                  position: "absolute",
                  bottom: -24,
                  left: -70,
                  right: -70,
                  display: "flex",
                  flexWrap: "wrap",
                  justifyContent: "center",
                  gap: 10,
                }}
              >
                {outerComponents.map((comp) =>
                  frame >= comp.cue ? (
                    <div key={comp.label} style={slideUpStyle(frame, fps, comp.cue, 14)}>
                      <Pill tone="emerald" size="sm">
                        {comp.label}
                      </Pill>
                    </div>
                  ) : null
                )}
              </div>
            ) : null}
          </div>

          {/* Right Panel: LangChain Formula Spotlight (enters on "formula", metaphor on "horsepower") */}
          {frame >= formulaCue ? (
            <div
              style={{
                position: "absolute",
                left: 880,
                top: 230,
                width: 810,
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, formulaCue, 26),
                  backgroundColor: "rgba(28, 40, 66, 0.82)",
                  border: `2px solid ${TONE_STYLES.emerald.border}`,
                  borderRadius: 28,
                  padding: "32px 38px",
                  boxShadow: `0 0 44px ${TONE_STYLES.emerald.glow}, 0 22px 46px rgba(0,0,0,0.4)`,
                }}
              >
                <div style={{ marginBottom: 20 }}>
                  <BrandChip name="langchain" label="LangChain Core Formula" size={20} tone="emerald" />
                </div>

                {/* Big high-contrast equation */}
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 22,
                    padding: "24px 20px",
                    borderRadius: 20,
                    backgroundColor: TOKENS.colors.surfaceMuted,
                    border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 52,
                    fontWeight: 700,
                    letterSpacing: "-0.02em",
                  }}
                >
                  <span style={{ color: TOKENS.colors.textPrimary }}>Agent</span>
                  <span style={{ color: TOKENS.colors.textMuted }}>=</span>
                  <span style={{ color: TONE_STYLES.amber.main }}>Model</span>
                  <span style={{ color: TOKENS.colors.textMuted }}>+</span>
                  <span style={{ color: TONE_STYLES.emerald.main }}>Harness</span>
                </div>

                {/* Horsepower vs Steering metaphor cards */}
                {frame >= horseCue ? (
                  <div
                    style={{
                      display: "grid",
                      gridTemplateColumns: "1fr 1fr",
                      gap: 20,
                      marginTop: 24,
                    }}
                  >
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, horseCue, 18),
                        borderRadius: 18,
                        backgroundColor: TONE_STYLES.amber.bg,
                        border: `1.5px solid ${TONE_STYLES.amber.border}`,
                        padding: "18px 22px",
                      }}
                    >
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 800,
                          letterSpacing: "0.08em",
                          color: TONE_STYLES.amber.main,
                        }}
                      >
                        RAW INTELLIGENCE
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 30,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                          marginTop: 6,
                        }}
                      >
                        Horsepower
                      </div>
                    </div>
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, horseCue + 8, 18),
                        borderRadius: 18,
                        backgroundColor: TONE_STYLES.emerald.bg,
                        border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                        padding: "18px 22px",
                      }}
                    >
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 15,
                          fontWeight: 800,
                          letterSpacing: "0.08em",
                          color: TONE_STYLES.emerald.main,
                        }}
                      >
                        THE HARNESS
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 30,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                          marginTop: 6,
                        }}
                      >
                        Dependable Work
                      </div>
                    </div>
                  </div>
                ) : null}
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* Paragraph 3 — Concentric Inner vs Outer Harness + OpenAI Operating Model */}
      <SceneBeat window={w3}>
        <div style={{ position: "relative", height: 972, width: 1760 }}>
          {/* Source attribution tag — clear of top-left transient chapter badge */}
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
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 16,
                fontWeight: 700,
                letterSpacing: "0.08em",
                color: TOKENS.colors.textSecondary,
                backgroundColor: "rgba(28, 40, 66, 0.72)",
                border: `1px solid ${TOKENS.colors.border}`,
                borderRadius: 999,
                padding: "6px 18px",
              }}
            >
              BIRGITTA BÖCKELER · THOUGHTWORKS · MARTINFOWLER.COM · APR 2026
            </span>
          </div>

          {/* Concentric Engine-and-Chassis Blueprint (starts centered, smoothly glides left on "steer") */}
          <div
            style={{
              position: "absolute",
              left: chassisLeft,
              top: 78,
              width: 1120,
              height: 812,
              transform: `scale(${chassisScale})`,
              transformOrigin: "top left",
            }}
          >
            {/* Outer Harness Frame (Your Repo · Your Leverage) */}
            {outerSpring > 0.01 ? (
              <div
                style={{
                  position: "absolute",
                  inset: 0,
                  borderRadius: 42,
                  border: `3px solid ${TOKENS.colors.accent}`,
                  boxShadow: `0 0 48px ${TOKENS.colors.accentGlow}, inset 0 0 42px rgba(56, 189, 248, 0.07)`,
                  backgroundColor: "rgba(56, 189, 248, 0.045)",
                  opacity: outerSpring,
                  transform: `scale(${interpolate(outerSpring, [0, 1], [0.94, 1])})`,
                }}
              >
                <div
                  style={{
                    position: "absolute",
                    top: 24,
                    left: 0,
                    right: 0,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  <Shield size={26} color={TOKENS.colors.accent} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 30,
                      fontWeight: 700,
                      color: TOKENS.colors.accent,
                    }}
                  >
                    Outer Harness
                  </span>
                  <Pill tone="cyan" size="sm">
                    YOUR REPO · YOUR LEVERAGE
                  </Pill>
                </div>
              </div>
            ) : null}

            {/* Subtle dashed blueprint guide before Inner Harness mounts */}
            {frame < innerCue ? (
              <div
                style={{
                  position: "absolute",
                  left: 160,
                  top: 116,
                  width: 800,
                  height: 416,
                  borderRadius: 32,
                  border: "2px dashed rgba(255, 255, 255, 0.24)",
                  opacity: 0.45 + 0.25 * corePulse,
                }}
              />
            ) : null}

            {/* Inner Harness Frame (Vendor-Owned) — exact height, zero collision with Model Core */}
            {innerSpring > 0.01 ? (
              <div
                style={{
                  position: "absolute",
                  left: 160,
                  top: 116,
                  width: 800,
                  height: 416,
                  borderRadius: 32,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  backgroundColor: "rgba(28, 40, 66, 0.78)",
                  boxShadow: "0 16px 36px rgba(0, 0, 0, 0.35)",
                  opacity: innerSpring,
                  transform: `scale(${interpolate(innerSpring, [0, 1], [0.93, 1])})`,
                }}
              >
                <div
                  style={{
                    position: "absolute",
                    top: 22,
                    left: 0,
                    right: 0,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: 12,
                  }}
                >
                  <Wrench size={20} color={TOKENS.colors.textSecondary} />
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 25,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    Inner Harness
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      color: TOKENS.colors.textSecondary,
                      backgroundColor: "rgba(255, 255, 255, 0.07)",
                      padding: "4px 12px",
                      borderRadius: 999,
                    }}
                  >
                    VENDOR-OWNED
                  </span>
                </div>

                {/* Inner capabilities cleanly parked in bottom band (y = 350..394, well below Model Core) */}
                <div
                  style={{
                    position: "absolute",
                    bottom: 24,
                    left: 0,
                    right: 0,
                    display: "flex",
                    justifyContent: "center",
                    gap: 14,
                  }}
                >
                  {["Core Loop", "Tool Routing", "History Compaction"].map((cap) => (
                    <span
                      key={cap}
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 600,
                        color: TOKENS.colors.textSecondary,
                        backgroundColor: "rgba(15, 23, 42, 0.65)",
                        border: `1px solid ${TOKENS.colors.border}`,
                        borderRadius: 999,
                        padding: "6px 16px",
                      }}
                    >
                      {cap}
                    </span>
                  ))}
                </div>
              </div>
            ) : null}

            {/* Central Model Core — always centered cleanly inside Inner Harness (y = 204..376) */}
            <div
              style={{
                position: "absolute",
                left: 330,
                top: 204,
                width: 460,
                height: 172,
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surfaceElevated,
                border: `3px solid ${TOKENS.colors.accent}`,
                boxShadow: `0 0 ${34 + corePulse * 14}px ${TOKENS.colors.accentGlow}, 0 14px 32px rgba(0,0,0,0.4)`,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                gap: 6,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <Cpu size={19} color={TOKENS.colors.accent} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 15,
                    letterSpacing: "0.12em",
                    color: TOKENS.colors.accent,
                    fontWeight: 800,
                  }}
                >
                  MODEL CORE
                </span>
              </div>
              <span
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 32,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                }}
              >
                The Agent Engine
              </span>
            </div>

            {/* Outer Harness bottom tray — 5 repo-owned controls docked cleanly INSIDE outer frame */}
            {frame >= mapsCue ? (
              <div
                style={{
                  position: "absolute",
                  left: 34,
                  right: 34,
                  bottom: 34,
                  height: 206,
                  borderRadius: 24,
                  backgroundColor: "rgba(15, 23, 42, 0.68)",
                  border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                  padding: "22px 26px",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "center",
                  alignItems: "center",
                  gap: 18,
                }}
              >
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 15,
                    fontWeight: 800,
                    letterSpacing: "0.1em",
                    color: TOKENS.colors.accent,
                  }}
                >
                  CONTROL MODULES INSIDE YOUR REPOSITORY
                </div>
                <div
                  style={{
                    display: "flex",
                    flexWrap: "wrap",
                    justifyContent: "center",
                    gap: 14,
                  }}
                >
                  {repoModules.map((mod) =>
                    frame >= mod.cue ? (
                      <div key={mod.label} style={slideUpStyle(frame, fps, mod.cue, 16)}>
                        <Pill tone="cyan" size="md">
                          {mod.label}
                        </Pill>
                      </div>
                    ) : null
                  )}
                </div>
              </div>
            ) : null}
          </div>

          {/* Right Panel: OpenAI Maxim + Engineer Output Shift (ZERO overlap with chassis!) */}
          {frame >= steerCue ? (
            <div
              style={{
                position: "absolute",
                left: 1126,
                top: 144,
                width: 610,
                display: "flex",
                flexDirection: "column",
                gap: 28,
              }}
            >
              <div
                style={{
                  ...slideUpStyle(frame, fps, steerCue, 24),
                  backgroundColor: "rgba(28, 40, 66, 0.88)",
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 28,
                  padding: "30px 32px",
                  boxShadow: `0 0 42px ${TONE_STYLES.emerald.glow}, 0 20px 44px rgba(0,0,0,0.4)`,
                }}
              >
                <BrandChip name="openai" label="OpenAI Operating Model" size={20} tone="emerald" />
                <div
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 44,
                    fontWeight: 700,
                    lineHeight: 1.16,
                    color: TOKENS.colors.textPrimary,
                    marginTop: 20,
                  }}
                >
                  “Humans steer.
                  <br />
                  <span style={{ color: TONE_STYLES.emerald.main }}>Agents execute.”</span>
                </div>
              </div>

              {frame >= shiftsCue ? (
                <div
                  style={{
                    ...slideUpStyle(frame, fps, shiftsCue, 22),
                    backgroundColor: TOKENS.colors.surface,
                    border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                    borderRadius: 24,
                    padding: "24px 28px",
                    display: "flex",
                    flexDirection: "column",
                    gap: 16,
                  }}
                >
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 15,
                      fontWeight: 800,
                      letterSpacing: "0.09em",
                      color: TOKENS.colors.textSecondary,
                    }}
                  >
                    PRIMARY ENGINEERING OUTPUT
                  </div>

                  {/* Old role crossed out */}
                  <div
                    style={{
                      position: "relative",
                      padding: "14px 20px",
                      borderRadius: 14,
                      backgroundColor: "rgba(251, 113, 133, 0.08)",
                      border: `1.5px solid ${TONE_STYLES.rose.border}`,
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 24,
                      fontWeight: 600,
                      color: TOKENS.colors.textSecondary,
                      overflow: "hidden",
                    }}
                  >
                    Typing application code
                    <div
                      style={{
                        position: "absolute",
                        left: 14,
                        top: "50%",
                        height: 3,
                        width: `calc(${slashP * 100}% - 28px)`,
                        backgroundColor: TONE_STYLES.rose.main,
                      }}
                    />
                  </div>

                  <div style={{ display: "flex", justifyContent: "center" }}>
                    <ArrowDown size={24} color={TONE_STYLES.emerald.main} />
                  </div>

                  {/* New role spotlighted on "constraint" */}
                  <div
                    style={{
                      padding: "16px 20px",
                      borderRadius: 14,
                      backgroundColor: TONE_STYLES.emerald.bg,
                      border: `2px solid ${TONE_STYLES.emerald.main}`,
                      boxShadow:
                        frame >= constraintCue ? `0 0 28px ${TONE_STYLES.emerald.glow}` : "none",
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 700,
                      color: TONE_STYLES.emerald.main,
                    }}
                  >
                    Engineering the constraint system
                  </div>
                </div>
              ) : null}
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
