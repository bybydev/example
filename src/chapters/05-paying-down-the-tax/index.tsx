import React from "react";
import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import {
  AlertTriangle,
  CheckCircle2,
  Cpu,
  GitBranch,
  Layers,
  Lock,
  RefreshCw,
  ShieldCheck,
  XCircle,
} from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import {
  clipRange,
  cueFrame,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const LAYERS = [
  { label: "ENTRY POINTS · ROUTES", sub: "HTTP handlers, CLI & UI edges", tone: "neutral" as const, y: 24, h: 138 },
  { label: "ADAPTERS · INFRASTRUCTURE", sub: "SQLAlchemy, external APIs & queues", tone: "cyan" as const, y: 222, h: 138 },
  { label: "CORE DOMAIN", sub: "Pure business logic — protected boundary", tone: "emerald" as const, y: 500, h: 154 },
];

export const PayingDownChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [c10, c11, c12, c13] = clips;
  const b10 = clipRange(c10, chapter.startFrame, 0, chapter.durationInFrames);
  const b11 = clipRange(c11, chapter.startFrame, 0, chapter.durationInFrames);
  const b12 = clipRange(c12, chapter.startFrame, 0, chapter.durationInFrames);
  const b13 = clipRange(c13, chapter.startFrame, 0, chapter.durationInFrames);

  // P10 cues
  const agentsCue = cueFrame(c10, "agents", 186, chapter.startFrame, 0);
  const contractsCue = cueFrame(c10, "contracts", 362, chapter.startFrame);
  const separatingCue = cueFrame(c10, "separating", 633, chapter.startFrame);
  const failCue = cueFrame(c10, "fail", 907, chapter.startFrame);
  const importsCue = cueFrame(c10, "imports", 968, chapter.startFrame);
  const makeCue = cueFrame(c10, "Make", 1009, chapter.startFrame);

  // P11 cues
  const tripwiresCue = cueFrame(c11, "tripwires", 1212, chapter.startFrame);
  const gateCues = [
    cueFrame(c11, "duplication", 1480, chapter.startFrame),
    cueFrame(c11, "reuse", 1528, chapter.startFrame),
    cueFrame(c11, "complexity", 1569, chapter.startFrame),
    cueFrame(c11, "swallowing", 1617, chapter.startFrame),
  ];
  const envCue = cueFrame(c11, "environment", 1749, chapter.startFrame);
  const mcpCue = cueFrame(c11, "MCP", 1781, chapter.startFrame);
  const progressCue = cueFrame(c11, "Progress", 1901, chapter.startFrame);
  const violationsCue = cueFrame(c11, "violations", 2042, chapter.startFrame);
  const zeroCue = cueFrame(c11, "zero", 2089, chapter.startFrame);

  // P12 cues
  const budgetCue = cueFrame(c12, "budget", 2293, chapter.startFrame);
  const rotCue = cueFrame(c12, "rot", 2522, chapter.startFrame);
  const reserveCue = cueFrame(c12, "reserve", 2590, chapter.startFrame);
  const consolidateCue = cueFrame(c12, "consolidate", 2655, chapter.startFrame);
  const retireCue = cueFrame(c12, "retire", 2704, chapter.startFrame);
  const rotateCue = cueFrame(c12, "rotate", 2770, chapter.startFrame);
  const movedCue = cueFrame(c12, "moved", 2897, chapter.startFrame);
  const ratioCue = cueFrame(c12, "ratio", 2929, chapter.startFrame);

  // P13 cues
  const thoughtworksCue = cueFrame(c13, "ThoughtWorks", 3354, chapter.startFrame, 0);
  const uncertainCue = cueFrame(c13, "uncertain", 3562, chapter.startFrame);
  const destinationCue = cueFrame(c13, "destination", 3613, chapter.startFrame);
  const behavioralCue = cueFrame(c13, "behavioral", 3744, chapter.startFrame);
  const couplingCue = cueFrame(c13, "coupling", 3859, chapter.startFrame);
  const modernizeCue = cueFrame(c13, "modernize", 3919, chapter.startFrame);
  const wipedCue = cueFrame(c13, "wiped", 4074, chapter.startFrame);

  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end);
  const w13 = sceneWindow(frame, b13.start, b13.end, { keepAtEnd: true });

  // P10 motion
  const gateProgress = progressBetween(frame, contractsCue, contractsCue + 24);
  const badAttemptProgress = progressBetween(frame, failCue, importsCue);
  const rerouteProgress = progressBetween(frame, makeCue, makeCue + 32);

  // P11 motion
  const ciLift = springAt(frame, fps, envCue, { damping: 20, stiffness: 115, mass: 1 });
  const ciOffsetY = interpolate(ciLift, [0, 1], [190, 0]);
  const allGatesOn = frame >= gateCues[3] + 10;
  const violProgress = interpolate(frame, [violationsCue, zeroCue + 10], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const currentViolations = Math.round(interpolate(violProgress, [0, 1], [5, 0]));

  // P12 motion: start centered on capacity column, glide left when Leadership Dashboard enters
  const budgetProgress = interpolate(frame, [budgetCue, budgetCue + 36], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });
  const p12Split = springAt(frame, fps, movedCue, { damping: 20, stiffness: 115, mass: 1 });
  const p12LeftShiftX = interpolate(p12Split, [0, 1], [358, 0]);

  // P13 motion
  const p13TopLift = springAt(frame, fps, destinationCue - 12, { damping: 20, stiffness: 115, mass: 1 });
  const p13TopOffsetY = interpolate(p13TopLift, [0, 1], [190, 0]);
  const traceIdx =
    frame >= behavioralCue && frame < couplingCue
      ? Math.floor((frame - behavioralCue) / 28) % 4
      : -1;
  const collapseProgress = progressBetween(frame, couplingCue, couplingCue + 32);

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="emerald">
      {/* P10 SFX */}
      <Sfx name="magnetic-snap" from={contractsCue} volume={0.3} />
      <Sfx name="pop-in" from={separatingCue} volume={0.26} />
      <Sfx name="error-buzz" from={importsCue} volume={0.3} />
      <Sfx name="success-ding" from={makeCue} volume={0.3} />
      {/* P11 SFX */}
      <Sfx name="pop-in" from={tripwiresCue} volume={0.28} />
      <Sfx name="slide" from={envCue} volume={0.26} />
      <Sfx name="chime-positive" from={violationsCue} volume={0.28} />
      {/* P12 SFX */}
      <Sfx name="scale-up" from={budgetCue} volume={0.3} />
      <Sfx name="pop-in" from={consolidateCue} volume={0.24} />
      <Sfx name="pop-in" from={retireCue} volume={0.24} />
      <Sfx name="pop-in" from={rotateCue} volume={0.24} />
      <Sfx name="data-blip" from={ratioCue} volume={0.28} />
      {/* P13 SFX */}
      <Sfx name="magnetic-snap" from={destinationCue} volume={0.3} />
      <Sfx name="slide" from={couplingCue} volume={0.26} />
      <Sfx name="success-ding" from={wipedCue} volume={0.3} />

      {/* ================= P10: Countermeasure 1 — Automated Architecture Contracts ================= */}
      <SceneBeat window={w10}>
        <div style={{ display: "flex", flexDirection: "column", gap: 16, alignItems: "center", paddingTop: 22 }}>
          <div style={{ position: "relative", width: 1680, height: 684 }}>
            {/* Unified Locked-Coordinate SVG Connectors */}
            <svg
              width={1680}
              height={684}
              viewBox="0 0 1680 684"
              style={{ position: "absolute", inset: 0, overflow: "visible", pointerEvents: "none" }}
            >
              {/* Vertical flow between Entry Points -> Adapters */}
              <SvgLink x1={430} y1={164} x2={430} y2={220} progress={1} tone="neutral" strokeWidth={3} arrow opacity={0.45} />
              {/* Vertical flow between Adapters -> Core Domain (guarded by contract gate) */}
              <SvgLink x1={430} y1={362} x2={430} y2={498} progress={1} tone={frame >= contractsCue ? "cyan" : "neutral"} strokeWidth={3} dashed opacity={0.45} />

              {/* Cyan Contract Gate Laser Barrier across y=430 */}
              {gateProgress > 0.01 ? (
                <g>
                  <line
                    x1={30}
                    y1={430}
                    x2={30 + 820 * gateProgress}
                    y2={430}
                    stroke={TOKENS.colors.accent}
                    strokeWidth={14}
                    opacity={0.18}
                    strokeLinecap="round"
                  />
                  <line
                    x1={30}
                    y1={430}
                    x2={30 + 820 * gateProgress}
                    y2={430}
                    stroke={TOKENS.colors.accent}
                    strokeWidth={4}
                    strokeDasharray="12 8"
                    strokeLinecap="round"
                  />
                </g>
              ) : null}

              {/* Forbidden Shortcut Arrow: Agent / Domain tries to import SQLAlchemy directly, slamming into the Contract Gate */}
              {badAttemptProgress > 0.01 ? (
                <g opacity={frame >= makeCue ? 0.25 : 1}>
                  <SvgPathDraw
                    d="M 836 540 C 920 540, 920 432, 856 430"
                    progress={badAttemptProgress}
                    tone="rose"
                    strokeWidth={5}
                  />
                  <SvgLink
                    x1={1030}
                    y1={310}
                    x2={866}
                    y2={424}
                    progress={badAttemptProgress}
                    tone="rose"
                    strokeWidth={4}
                    dashed
                    arrow
                  />
                  {/* Collision impact spark right on the cyan Contract Gate edge */}
                  {frame >= importsCue && frame < makeCue ? (
                    <g>
                      <circle cx={854} cy={430} r={22} fill={TOKENS.colors.accentRoseGlow} />
                      <circle cx={854} cy={430} r={10} fill={TOKENS.colors.accentRose} stroke={TOKENS.colors.textPrimary} strokeWidth={2.5} />
                    </g>
                  ) : null}
                </g>
              ) : null}

              {/* Clean Reroute Path via Protocol / Port Interface */}
              {rerouteProgress > 0.01 ? (
                <g>
                  {/* Domain -> Port */}
                  <SvgLink x1={836} y1={577} x2={1024} y2={577} progress={rerouteProgress} tone="emerald" strokeWidth={5} arrow />
                  {/* Port -> Adapters (clean dependency inversion) */}
                  <SvgPathDraw
                    d="M 1030 536 C 950 536, 950 292, 840 292"
                    progress={rerouteProgress}
                    tone="emerald"
                    strokeWidth={5}
                  />
                  <polygon points="834,292 848,285 848,299" fill={TOKENS.colors.accentEmerald} opacity={rerouteProgress > 0.9 ? 1 : 0} />
                  {rerouteProgress > 0.85 ? (
                    <SvgPacket x1={840} y1={577} x2={1020} y2={577} progress={pulse(frame, makeCue + 24, 54)} tone="emerald" radius={8} />
                  ) : null}
                </g>
              ) : null}
            </svg>

            {/* Left Column: 3 Explicit-Height Layered Architecture Tiers */}
            {LAYERS.map((l, i) => {
              const t = TONE_STYLES[l.tone];
              const lit = frame >= separatingCue + i * 10;
              return (
                <div
                  key={l.label}
                  style={{
                    position: "absolute",
                    left: 30,
                    top: l.y,
                    width: 800,
                    height: l.h,
                  }}
                >
                  <div style={slideUpStyle(frame, fps, b10.start + 6 + i * 10, 18)}>
                    <div
                      style={{
                        height: l.h,
                        borderRadius: 22,
                        border: `2px solid ${lit ? t.main : TOKENS.colors.borderStrong}`,
                        backgroundColor: lit ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted,
                        boxShadow: lit ? `0 0 30px ${t.glow}` : "0 12px 26px rgba(0,0,0,0.28)",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        padding: "0 30px",
                      }}
                    >
                      <div>
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 23, fontWeight: 800, color: lit ? t.main : TOKENS.colors.textPrimary }}>
                          {l.label}
                        </div>
                        <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                          {l.sub}
                        </div>
                      </div>
                      <Pill tone={lit ? l.tone : "neutral"} size="sm">
                        {i === 0 ? "LAYER 1" : i === 1 ? "LAYER 2" : "PROTECTED"}
                      </Pill>
                    </div>
                  </div>
                </div>
              );
            })}

            {/* Contract Gate Pill centered right on the laser barrier (y=430) */}
            <div style={{ position: "absolute", left: 165, top: 404 }}>
              <div style={slideUpStyle(frame, fps, contractsCue, 14)}>
                <Pill tone="cyan" size="md" style={{ backgroundColor: "#132944", boxShadow: `0 0 24px ${TOKENS.colors.accentGlow}` }}>
                  <ShieldCheck size={20} />
                  <span>IMPORT-LINTER / ARCHUNIT CONTRACT GATE</span>
                </Pill>
              </div>
            </div>

            {/* Right Column: Coding Agent -> Forbidden Import -> Port Interface */}
            <div style={{ position: "absolute", left: 1030, top: 34, width: 610 }}>
              <div style={slideUpStyle(frame, fps, agentsCue, 16)}>
                <Card tone="cyan" padding={22} style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                    <Cpu size={32} color={TOKENS.colors.accent} />
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accent }}>
                        CODING AGENT
                      </div>
                      <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 3 }}>
                        Seeks the fastest path to green tests
                      </div>
                    </div>
                  </div>
                  <Pill tone={frame >= makeCue ? "emerald" : frame >= importsCue ? "rose" : "cyan"} size="sm">
                    {frame >= makeCue ? "COMPLIANT ✓" : frame >= importsCue ? "BLOCKED ✗" : "WRITING"}
                  </Pill>
                </Card>
              </div>
            </div>

            <div style={{ position: "absolute", left: 1030, top: 224, width: 610 }}>
              <div style={slideUpStyle(frame, fps, failCue, 16)}>
                <Card
                  tone="rose"
                  glow={frame >= importsCue && frame < makeCue}
                  padding={20}
                  style={{ opacity: frame >= makeCue ? 0.48 : 1 }}
                >
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentRose, letterSpacing: "0.08em" }}>
                      SHORTCUT ATTEMPT
                    </span>
                    {frame >= importsCue ? (
                      <Pill tone="rose" size="sm">
                        <XCircle size={15} />
                        <span>BUILD FAILED · FORBIDDEN IMPORT</span>
                      </Pill>
                    ) : null}
                  </div>
                  <div style={{ marginTop: 12, padding: "10px 14px", borderRadius: 10, backgroundColor: TOKENS.colors.surfaceMuted, fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.accentRose }}>
                    domain/order.py → import sqlalchemy
                  </div>
                </Card>
              </div>
            </div>

            <div style={{ position: "absolute", left: 1030, top: 492, width: 610 }}>
              <div style={slideUpStyle(frame, fps, makeCue - 6, 18)}>
                <Card tone="emerald" glow padding={22} style={{ height: 162, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                      PROTOCOL / PORT INTERFACE
                    </span>
                    <Pill tone="emerald" size="sm">BUILD PASS ✓</Pill>
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textPrimary, marginTop: 10, fontWeight: 600 }}>
                    Right architectural shape = cheapest path for the agent
                  </div>
                </Card>
              </div>
            </div>
          </div>

          <Pill tone="cyan" size="md">COUNTERMEASURE 1 · MACHINE-ENFORCED BOUNDARIES UP FRONT</Pill>
        </div>
      </SceneBeat>

      {/* ================= P11: Countermeasure 2 — Structural CI & IDE Tripwires ================= */}
      <SceneBeat window={w11}>
        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          {/* CI Pipeline Bar: starts vertically centered, glides up when IDE MCP loop enters */}
          <div style={{ transform: `translateY(${ciOffsetY}px)` }}>
            <Card tone={allGatesOn ? "cyan" : "emerald"} glow={!allGatesOn} padding={24}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 16 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    CI MERGE PIPELINE
                  </span>
                  <Pill tone="emerald" size="md">
                    <CheckCircle2 size={18} />
                    <span>UNIT TESTS · PASS</span>
                  </Pill>
                </div>
                {allGatesOn ? (
                  <Pill tone="cyan" size="md">4 STRUCTURAL TRIPWIRES ARMED ✓</Pill>
                ) : (
                  <Pill tone="amber" size="md">
                    <AlertTriangle size={18} />
                    <span>STRUCTURE UNCHECKED</span>
                  </Pill>
                )}
              </div>

              <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 16 }}>
                {[
                  { label: "CLONE DENSITY", sub: "Flag rising duplication" },
                  { label: "CROSS-FILE REUSE", sub: "Protect shared utility links" },
                  { label: "COMPLEXITY CAP", sub: "Block runaway cyclomatic score" },
                  { label: "NO SWALLOWED ERRORS", sub: "Ban empty broad catch blocks" },
                ].map((gate, i) => {
                  const activeNow = frame >= gateCues[i] && frame < gateCues[i] + 55;
                  return (
                    <div key={gate.label} style={slideUpStyle(frame, fps, gateCues[i], 16)}>
                      <div
                        style={{
                          padding: "14px 18px",
                          borderRadius: 16,
                          backgroundColor: TONE_STYLES.cyan.bg,
                          border: `2px solid ${activeNow ? TOKENS.colors.accent : TONE_STYLES.cyan.border}`,
                          boxShadow: activeNow ? `0 0 26px ${TOKENS.colors.accentGlow}` : "none",
                          transform: `scale(${activeNow ? 1.03 : 1})`,
                        }}
                      >
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accent }}>
                          {gate.label}
                        </div>
                        <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                          {gate.sub}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </Card>
          </div>

          {/* Bottom Split: IDE + Quality MCP Loop (Left) & SIG + Progress POC Counter (Right) */}
          <div style={{ display: "grid", gridTemplateColumns: "1.25fr 1fr", gap: 28, height: 468 }}>
            <div style={slideUpStyle(frame, fps, envCue, 22)}>
              <Card tone="cyan" glow={frame >= mcpCue} padding={26} style={{ height: 468, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>
                    IDE + QUALITY MCP FEEDBACK LOOP
                  </span>
                  <Pill tone="cyan" size="sm">REAL-TIME GUARDRAILS</Pill>
                </div>

                {/* Locked-Geometry Horizontal Dual-Lane Loop (width 880 x height 260) */}
                <div style={{ position: "relative", width: 880, height: 260, margin: "0 auto" }}>
                  <svg width={880} height={260} viewBox="0 0 880 260" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
                    {/* Forward lane: Agent -> MCP Server (y=94) */}
                    <SvgLink x1={288} y1={94} x2={592} y2={94} progress={progressBetween(frame, mcpCue, mcpCue + 24)} tone="cyan" strokeWidth={4.5} arrow />
                    {/* Return lane: MCP Server -> Agent (y=166) */}
                    <SvgLink x1={592} y1={166} x2={288} y2={166} progress={progressBetween(frame, mcpCue + 12, mcpCue + 36)} tone="emerald" strokeWidth={4.5} arrow />
                    {frame >= mcpCue + 20 ? (
                      <SvgPacket x1={296} y1={94} x2={584} y2={94} progress={pulse(frame, mcpCue + 20, 62)} tone="cyan" radius={8.5} label="code diff" />
                    ) : null}
                    {frame >= mcpCue + 36 ? (
                      <SvgPacket x1={584} y1={166} x2={296} y2={166} progress={pulse(frame, mcpCue + 36, 62)} tone="emerald" radius={8.5} label="instant fix" />
                    ) : null}
                  </svg>

                  {/* Left Box: Coding Agent in IDE */}
                  <div
                    style={{
                      position: "absolute",
                      left: 0,
                      top: 46,
                      width: 282,
                      height: 168,
                      borderRadius: 20,
                      border: `2px solid ${TONE_STYLES.cyan.border}`,
                      backgroundColor: TOKENS.colors.surfaceElevated,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 10,
                      padding: 16,
                      textAlign: "center",
                    }}
                  >
                    <BrandLogo name="vscode" size={34} badge tone="cyan" />
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700 }}>Coding Agent</div>
                    <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary }}>Writes inside the IDE</div>
                  </div>

                  {/* Right Box: Quality MCP Server */}
                  <div
                    style={{
                      position: "absolute",
                      right: 0,
                      top: 46,
                      width: 282,
                      height: 168,
                      borderRadius: 20,
                      border: `2px solid ${TONE_STYLES.emerald.border}`,
                      backgroundColor: TOKENS.colors.surfaceElevated,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 10,
                      padding: 16,
                      textAlign: "center",
                    }}
                  >
                    <BrandLogo name="mcp" size={34} badge tone="emerald" />
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700 }}>Quality MCP</div>
                    <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary }}>Live structure checks</div>
                  </div>
                </div>

                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>
                  Guardrails shift left into the editor — catching structural debt before a PR even opens.
                </div>
              </Card>
            </div>

            {/* Right: SIG + Progress POC 5 -> 0 Visual Counter */}
            <div style={slideUpStyle(frame, fps, progressCue, 22)}>
              <Card tone="emerald" glow={frame >= zeroCue} padding={26} style={{ height: 468, display: "flex", flexDirection: "column", justifyContent: "space-between", alignItems: "center", textAlign: "center" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                  SIG + PROGRESS SOFTWARE POC
                </div>

                <div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 146, fontWeight: 900, color: currentViolations === 0 ? TOKENS.colors.accentEmerald : TOKENS.colors.accentWarm, lineHeight: 1 }}>
                    {currentViolations}
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                    AVG MAINTAINABILITY VIOLATIONS
                  </div>
                </div>

                {/* 5 Visual Violation Indicator Dots extinguishing to 0 */}
                <div style={{ display: "flex", gap: 14, alignItems: "center" }}>
                  {[1, 2, 3, 4, 5].map((idx) => {
                    const active = idx <= currentViolations;
                    return (
                      <div
                        key={idx}
                        style={{
                          width: 34,
                          height: 14,
                          borderRadius: 999,
                          backgroundColor: active ? TOKENS.colors.accentWarm : "rgba(52, 211, 153, 0.2)",
                          border: `1.5px solid ${active ? TOKENS.colors.accentWarm : TONE_STYLES.emerald.border}`,
                        }}
                      />
                    );
                  })}
                </div>

                <div style={{ display: "flex", gap: 12 }}>
                  <Pill tone="emerald" size="md">5 → 0 IN SECONDS</Pill>
                  <Pill tone="neutral" size="md">VS HOURS OF REWORK</Pill>
                </div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P12: Countermeasure 3 — Dedicated Refactoring Budget ================= */}
      <SceneBeat window={w12}>
        <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
          <SectionTitle title="Budget Cleanup Like Infrastructure" tone="emerald" style={{ marginBottom: 0 }} />

          <div style={{ display: "grid", gridTemplateColumns: "1.48fr 1fr", gap: 28, alignItems: "stretch" }}>
            {/* Left column: starts centered horizontally, glides left when Leadership Dashboard enters */}
            <div style={{ display: "flex", flexDirection: "column", gap: 22, transform: `translateX(${p12LeftShiftX}px)` }}>
              <div style={slideUpStyle(frame, fps, b12.start + 6, 18)}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 10 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>
                    SPRINT CAPACITY PER CYCLE
                  </span>
                  <div style={{ height: 36, display: "flex", alignItems: "center" }}>
                    {frame >= reserveCue ? (
                      <div style={slideUpStyle(frame, fps, reserveCue, 10)}>
                        <Pill tone="emerald" size="sm">FIXED CAPACITY EVERY CYCLE</Pill>
                      </div>
                    ) : (
                      <div style={slideUpStyle(frame, fps, rotCue, 10)}>
                        <Pill tone="amber" size="sm">FEATURES WIN · SHARED MODULES ROT</Pill>
                      </div>
                    )}
                  </div>
                </div>

                <div style={{ height: 102, borderRadius: 20, overflow: "hidden", display: "flex", border: `2px solid ${TOKENS.colors.borderStrong}`, backgroundColor: TOKENS.colors.surfaceMuted }}>
                  <div
                    style={{
                      width: `${100 - budgetProgress * 20}%`,
                      background: `linear-gradient(90deg, #D97706, ${TOKENS.colors.accentWarm})`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                    }}
                  >
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 900, color: "#131B2E", whiteSpace: "nowrap" }}>
                      {Math.round(100 - budgetProgress * 20)}% NEW FEATURES
                    </span>
                  </div>
                  {budgetProgress > 0.04 ? (
                    <div
                      style={{
                        width: `${budgetProgress * 20}%`,
                        background: `linear-gradient(90deg, #10B981, ${TOKENS.colors.accentEmerald})`,
                        boxShadow: `inset 0 0 24px rgba(255,255,255,0.22)`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        overflow: "hidden",
                      }}
                    >
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 900, color: "#0B1524", whiteSpace: "nowrap" }}>
                        20% PROTECTED
                      </span>
                    </div>
                  ) : null}
                </div>
                <div style={{ marginTop: 10, fontSize: 18, color: TOKENS.colors.textSecondary }}>
                  Explicit refactoring &amp; legacy rotation budget — never &ldquo;leftover sprint time&rdquo;.
                </div>
              </div>

              {/* 3 Cleanup Targets synced to their exact spoken verbs */}
              <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 18 }}>
                {[
                  { title: "Consolidate duplicate helpers", tag: "DEDUPE", at: consolidateCue, Icon: GitBranch },
                  { title: "Retire dead v1 endpoints", tag: "DECOMMISSION", at: retireCue, Icon: Layers },
                  { title: "Rotate >12m legacy modules", tag: "ROTATION", at: rotateCue, Icon: RefreshCw },
                ].map((item) => (
                  <div key={item.title} style={slideUpStyle(frame, fps, item.at, 18)}>
                    <Card tone="emerald" padding={20} style={{ height: 210, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                        <item.Icon size={24} color={TOKENS.colors.accentEmerald} />
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 12, fontWeight: 800, color: TOKENS.colors.accentEmerald, letterSpacing: "0.08em" }}>
                          {item.tag}
                        </span>
                      </div>
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 23, fontWeight: 700, lineHeight: 1.25 }}>
                        {item.title}
                      </div>
                    </Card>
                  </div>
                ))}
              </div>
            </div>

            {/* Right column: Leadership Moved vs. Copied Ratio Dashboard */}
            <div style={slideUpStyle(frame, fps, movedCue, 22)}>
              <Card tone="cyan" glow padding={26} style={{ height: 470, display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>
                    LEADERSHIP HEALTH METRIC
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, marginTop: 8 }}>
                    Moved vs. Copied Ratio
                  </div>
                </div>

                {/* Labeled SVG Bar + Healthy Target Threshold Chart */}
                <svg width="100%" height={235} viewBox="0 0 560 235" style={{ overflow: "visible" }}>
                  {/* Target 1.0x dashed threshold line */}
                  <line x1={30} y1={56} x2={530} y2={56} stroke={TOKENS.colors.accentEmerald} strokeWidth={2} strokeDasharray="7 6" opacity={0.7} />
                  <text x={530} y={46} textAnchor="end" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize={14} fontWeight={800}>
                    HEALTHY TARGET (1.0×)
                  </text>
                  <line x1={30} y1={196} x2={530} y2={196} stroke="rgba(255,255,255,0.18)" strokeWidth={2} />

                  {[
                    { q: "Q1", val: "0.24×", h: 42, tone: "rose" as const },
                    { q: "Q2", val: "0.48×", h: 78, tone: "amber" as const },
                    { q: "Q3", val: "0.78×", h: 116, tone: "cyan" as const },
                    { q: "Q4", val: "1.15×", h: 156, tone: "emerald" as const },
                  ].map((bar, i) => {
                    const bp = progressBetween(frame, ratioCue + i * 10, ratioCue + i * 10 + 30);
                    const bh = bar.h * bp;
                    const x = 66 + i * 118;
                    const y = 196 - bh;
                    const color = TONE_STYLES[bar.tone].main;
                    return (
                      <g key={bar.q}>
                        <rect x={x} y={y} width={74} height={bh} rx={10} fill={color} opacity={0.9} />
                        {bp > 0.7 ? (
                          <text x={x + 37} y={y - 10} textAnchor="middle" fill={color} fontFamily={TOKENS.fonts.mono} fontSize={17} fontWeight={800}>
                            {bar.val}
                          </text>
                        ) : null}
                        <text x={x + 37} y={224} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={17} fontWeight={700}>
                          {bar.q}
                        </text>
                      </g>
                    );
                  })}
                </svg>

                <Pill tone="emerald" size="md" style={{ alignSelf: "flex-start" }}>
                  VISIBILITY TURNS DECAY INTO A MANAGED METRIC
                </Pill>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ================= P13: Countermeasure 4 — Generative Ref-AI-ctoring + TDD ================= */}
      <SceneBeat window={w13}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20, alignItems: "stretch" }}>
          {/* Top Comparison Row: starts centered vertically, glides up when TDD Shield opens */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 24, transform: `translateY(${p13TopOffsetY}px)` }}>
            <Card tone="amber" padding={20} style={{ opacity: frame >= destinationCue ? 0.55 : 1 }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                  AI + GREENFIELD FEATURES
                </span>
                <div style={slideUpStyle(frame, fps, uncertainCue, 10)}>
                  <Pill tone="amber" size="sm">HIGH UNCERTAINTY</Pill>
                </div>
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                Architecture still shifting — agents guess structure on the fly
              </div>
            </Card>

            <div style={slideUpStyle(frame, fps, thoughtworksCue, 18)}>
              <Card tone="emerald" glow={frame >= destinationCue} padding={20}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                    AI + TDD REF-AI-CTORING
                  </span>
                  <Pill tone="emerald" size="sm">THOUGHTWORKS · JUNE 2026</Pill>
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                  Clear destination: simplify internals under a locked behavior contract
                </div>
              </Card>
            </div>
          </div>

          {/* Centerpiece: Glowing Emerald TDD Behavioral Test Shield */}
          <div style={slideUpStyle(frame, fps, destinationCue - 10, 22)}>
            <div
              style={{
                height: 416,
                borderRadius: 26,
                border: `3px solid ${TOKENS.colors.accentEmerald}`,
                backgroundColor: TOKENS.colors.surface,
                boxShadow: `0 0 42px ${TOKENS.colors.accentEmeraldGlow}, 0 18px 40px rgba(0,0,0,0.35)`,
                padding: 26,
                display: "flex",
                flexDirection: "column",
                justifyContent: "space-between",
              }}
            >
              {/* Shield Header */}
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <ShieldCheck size={28} color={TOKENS.colors.accentEmerald} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentEmerald }}>
                    TDD BEHAVIORAL TEST SHIELD
                  </span>
                </div>
                <Pill tone="cyan" size="md">
                  <Lock size={17} />
                  <span>EXTERNAL API BEHAVIOR LOCKED ✓</span>
                </Pill>
              </div>

              {/* Unified Horizontal Transformation + Synced Checklist (Zero vertical dead holes) */}
              <div style={{ display: "grid", gridTemplateColumns: "1.45fr 1fr", gap: 30, alignItems: "center" }}>
                {/* Left: 4 Duplicate Blocks -> Arrow -> 1 Clean Shared Module */}
                <div style={{ display: "grid", gridTemplateColumns: "1fr 120px 1fr", alignItems: "center", gap: 10 }}>
                  <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 12, opacity: 1 - collapseProgress * 0.55 }}>
                    {["dup block A", "dup block B", "dup block C", "dup block D"].map((b, i) => (
                      <div
                        key={b}
                        style={{
                          height: 76,
                          transform: `scale(${i === traceIdx ? 1.06 : 1})`,
                          borderRadius: 14,
                          border: `1.5px dashed ${i === traceIdx ? TOKENS.colors.accent : TONE_STYLES.rose.border}`,
                          backgroundColor: i === traceIdx ? TONE_STYLES.cyan.bg : TONE_STYLES.rose.bg,
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "center",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          fontWeight: 700,
                          color: i === traceIdx ? TOKENS.colors.accent : TOKENS.colors.accentRose,
                        }}
                      >
                        {b}
                      </div>
                    ))}
                  </div>

                  {/* Center Converging Flow Arrow */}
                  <svg width={120} height={100} viewBox="0 0 120 100" style={{ overflow: "visible" }}>
                    <SvgLink x1={8} y1={50} x2={112} y2={50} progress={collapseProgress} tone="emerald" strokeWidth={5} arrow />
                    <text x={60} y={32} textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize={13} fontWeight={800} opacity={collapseProgress}>
                      REFACTOR
                    </text>
                  </svg>

                  {/* Right: 1 Clean Shared Module */}
                  <div style={slideUpStyle(frame, fps, couplingCue + 10, 18)}>
                    <div
                      style={{
                        height: 164,
                        borderRadius: 18,
                        border: `2px solid ${TOKENS.colors.accentEmerald}`,
                        backgroundColor: TONE_STYLES.emerald.bg,
                        boxShadow: `0 0 28px ${TOKENS.colors.accentEmeraldGlow}`,
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 10,
                        padding: 18,
                        textAlign: "center",
                      }}
                    >
                      <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} />
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                        1 CLEAN SHARED MODULE
                      </span>
                      <span style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>
                        Internals simplified · API unchanged
                      </span>
                    </div>
                  </div>
                </div>

                {/* Right: 3 Steps synced cleanly to spoken narration */}
                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  {[
                    { text: "Behavioral tests stay green", sub: "External contract verified every edit", at: behavioralCue },
                    { text: "Hidden coupling & clones removed", sub: "Agents consolidate safely inside shield", at: couplingCue },
                    { text: "Dependencies modernized", sub: "Human engineers own architecture", at: modernizeCue },
                  ].map((row) => (
                    <div key={row.text} style={slideUpStyle(frame, fps, row.at, 14)}>
                      <div
                        style={{
                          padding: "12px 18px",
                          borderRadius: 14,
                          backgroundColor: "rgba(52, 211, 153, 0.08)",
                          border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                          display: "flex",
                          alignItems: "center",
                          gap: 14,
                        }}
                      >
                        <CheckCircle2 size={22} color={TOKENS.colors.accentEmerald} style={{ flexShrink: 0 }} />
                        <div>
                          <div style={{ fontSize: 19, fontWeight: 700, color: TOKENS.colors.textPrimary }}>{row.text}</div>
                          <div style={{ fontSize: 15, color: TOKENS.colors.textSecondary }}>{row.sub}</div>
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div style={{ fontSize: 17, color: TOKENS.colors.textMuted }}>
                Autonomous coding flips from a debt generator into a disciplined debt killer.
              </div>
            </div>
          </div>

          {/* Bottom ThoughtWorks Impact Banner */}
          <div style={{ height: 96 }}>
            <div style={slideUpStyle(frame, fps, wipedCue, 18)}>
              <Card tone="emerald" glow padding={22} style={{ textAlign: "center", display: "flex", alignItems: "center", justifyContent: "center", gap: 18 }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                  1.5 years of persisting risk wiped out in &lt; 1 month
                </span>
                <Pill tone="cyan" size="md">HUMAN STRATEGY &amp; OWNERSHIP</Pill>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
