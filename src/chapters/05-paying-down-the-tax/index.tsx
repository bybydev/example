import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow, slideUpStyle, stagger } from "../../ui/motion";
import { Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgPacket } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const PayingDownChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [c10, c11, c12, c13] = clips;
  const b10 = clipRange(c10, chapter.startFrame, 0, chapter.durationInFrames);
  const b11 = clipRange(c11, chapter.startFrame, 0, chapter.durationInFrames);
  const b12 = clipRange(c12, chapter.startFrame, 0, chapter.durationInFrames);
  const b13 = clipRange(c13, chapter.startFrame, 0, chapter.durationInFrames);

  const contractsCue = cueFrame(c10, "contracts", 362, chapter.startFrame);
  const separatingCue = cueFrame(c10, "separating", 633, chapter.startFrame);
  const importsCue = cueFrame(c10, "imports", 968, chapter.startFrame);
  const shapeCue = cueFrame(c10, "shape", 1030, chapter.startFrame);
  const agentsCue = cueFrame(c10, "agents", 186, chapter.startFrame, 0);

  const tripwiresCue = cueFrame(c11, "tripwires", 74, chapter.startFrame);
  const serversCue = cueFrame(c11, "servers", 656, chapter.startFrame);
  const violationsCue = cueFrame(c11, "violations", 904, chapter.startFrame);
  const envCue = cueFrame(c11, "environment", 611, chapter.startFrame);
  const gateCues = [
    cueFrame(c11, "duplication", 342, chapter.startFrame),
    cueFrame(c11, "reuse", 390, chapter.startFrame),
    cueFrame(c11, "complexity", 431, chapter.startFrame),
    cueFrame(c11, "swallowing", 479, chapter.startFrame),
  ];

  const budgetCue = cueFrame(c12, "budget", 121, chapter.startFrame);
  const rotateCue = cueFrame(c12, "rotate", 598, chapter.startFrame);
  const ratioCue = cueFrame(c12, "ratio", 757, chapter.startFrame);
  const rotCue = cueFrame(c12, "rot", 350, chapter.startFrame);
  const reserveCue = cueFrame(c12, "reserve", 418, chapter.startFrame);

  const destinationCue = cueFrame(c13, "destination", 422, chapter.startFrame);
  const couplingCue = cueFrame(c13, "coupling", 668, chapter.startFrame);
  const wipedCue = cueFrame(c13, "wiped", 883, chapter.startFrame);
  const uncertainCue = cueFrame(c13, "uncertain", 371, chapter.startFrame);
  const behaviorCue = cueFrame(c13, "behavior", 503, chapter.startFrame);
  const traceIdx = frame >= destinationCue + 50 && frame < couplingCue ? Math.floor((frame - destinationCue - 50) / 70) % 4 : -1;

  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end);
  const w13 = sceneWindow(frame, b13.start, b13.end, { keepAtEnd: true });

  const budgetProgress = progressBetween(frame, budgetCue, budgetCue + 36);
  const violProgress = progressBetween(frame, violationsCue, violationsCue + 45);
  const agentX = frame < shapeCue
    ? interpolate(frame, [importsCue, importsCue + 16, importsCue + 30], [0, 210, 60], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })
    : interpolate(frame, [shapeCue, shapeCue + 34], [60, -30], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const agentY = frame < importsCue
    ? Math.sin(Math.max(0, frame - agentsCue) * 0.08) * 4
    : frame < shapeCue
      ? interpolate(frame, [importsCue, importsCue + 16, importsCue + 30], [0, 90, 40], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })
      : interpolate(frame, [shapeCue, shapeCue + 34], [40, 250], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  const layers = [
    { label: "ENTRY POINTS · ROUTES", sub: "HTTP handlers, UI edges", tone: "neutral" as const },
    { label: "ADAPTERS", sub: "database & external services", tone: "cyan" as const },
    { label: "CORE DOMAIN", sub: "business logic — protected", tone: "emerald" as const },
  ];

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="magnetic-snap" from={contractsCue} volume={0.3} />
      <Sfx name="pop-in" from={separatingCue} volume={0.26} />
      <Sfx name="error-buzz" from={importsCue} volume={0.3} />
      <Sfx name="success-ding" from={shapeCue} volume={0.3} />
      <Sfx name="pop-in" from={tripwiresCue} volume={0.28} />
      <Sfx name="slide" from={serversCue} volume={0.26} />
      <Sfx name="chime-positive" from={violationsCue} volume={0.28} />
      <Sfx name="scale-up" from={budgetCue} volume={0.3} />
      <Sfx name="pop-in" from={rotateCue} volume={0.26} />
      <Sfx name="data-blip" from={ratioCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={destinationCue} volume={0.3} />
      <Sfx name="slide" from={couplingCue} volume={0.26} />
      <Sfx name="success-ding" from={wipedCue} volume={0.3} />

      {/* ---- P10 Boundaries ---- */}
      <SceneBeat window={w10}>
        <div style={{ display: "grid", gridTemplateColumns: "1.15fr 1fr", gap: 32, alignItems: "stretch" }}>
          <div style={{ display: "flex", flexDirection: "column", gap: 0 }}>
            {layers.map((l, i) => {
              const t = TONE_STYLES[l.tone];
              const lit = frame >= separatingCue + i * 10;
              return (
                <React.Fragment key={l.label}>
                  {i > 0 ? (
                    <div style={{ height: 80, display: "flex", alignItems: "center", justifyContent: "center", position: "relative" }}>
                      <div style={{ position: "absolute", left: "50%", top: 0, height: 80, width: 4, transform: "translateX(-50%)", backgroundColor: "rgba(255,255,255,0.25)" }} />
                      {i === 2 ? (
                        <div style={slideUpStyle(frame, fps, contractsCue, 14)}>
                          <Pill tone="cyan" size="md">IMPORT-LINTER / ARCHUNIT CONTRACT GATE</Pill>
                        </div>
                      ) : null}
                    </div>
                  ) : null}
                  <div style={slideUpStyle(frame, fps, b10.start + 8 + i * 10, 18)}>
                    <div style={{ height: 150, borderRadius: 20, border: `2px solid ${lit ? t.main : TOKENS.colors.borderStrong}`, backgroundColor: lit ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted, boxShadow: lit ? `0 0 28px ${t.glow}` : "none", display: "flex", flexDirection: "column", justifyContent: "center", padding: "0 30px" }}>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 25, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{l.label}</div>
                      <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 5 }}>{l.sub}</div>
                    </div>
                  </div>
                </React.Fragment>
              );
            })}
          </div>

          <div style={{ position: "relative", height: 610 }}>
            <div style={{ position: "absolute", left: 60, top: 40, transform: `translate(${agentX}px, ${agentY}px)` }}>
              <div style={{ ...slideUpStyle(frame, fps, agentsCue, 16) }}>
                <Card tone="cyan" padding={18} style={{ width: 360 }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accent }}>CODING AGENT</div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 6 }}>wants a shortcut…</div>
                </Card>
              </div>
            </div>
            <div style={{ position: "absolute", left: 380, top: 250 }}>
              <div style={slideUpStyle(frame, fps, importsCue, 14)}>
                <Card tone="rose" padding={16} style={{ width: 340 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentRose }}>domain/order.py → import sqlalchemy</span>
                </Card>
              </div>
            </div>
            {frame >= importsCue + 14 && frame < shapeCue ? (
              <div style={{ position: "absolute", left: 300, top: 360 }}>
                <Pill tone="rose" size="md">✗ BUILD FAILED · FORBIDDEN IMPORT</Pill>
              </div>
            ) : null}
            <div style={{ position: "absolute", left: 40, bottom: 30 }}>
              <div style={slideUpStyle(frame, fps, shapeCue - 12, 18)}>
                <Card tone="emerald" glow padding={18} style={{ width: 520 }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>PROTOCOL / PORT INTERFACE</div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>Right shape = cheapest path for the agent.</div>
                </Card>
              </div>
            </div>
          </div>
        </div>
        <div style={{ marginTop: 18, display: "flex", justifyContent: "center" }}>
          <Pill tone="cyan" size="md">COUNTERMEASURE 1 · MACHINE-ENFORCED BOUNDARIES UP FRONT</Pill>
        </div>
      </SceneBeat>

      {/* ---- P11 Tripwires ---- */}
      <SceneBeat window={w11}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <div style={{ transform: `translateY(${interpolate(progressBetween(frame, serversCue - 30, serversCue + 30), [0, 1], [140, 0])}px)` }}>
          <Card tone="emerald" padding={24}>
            <div style={{ display: "flex", alignItems: "center", gap: 18, flexWrap: "wrap" }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.textSecondary }}>CI PIPELINE:</span>
              <Pill tone="emerald" size="md">UNIT TESTS · PASS ✓</Pill>
              <Pill tone="amber" size="md">STRUCTURE UNCHECKED ⚠</Pill>
              {["CLONE DENSITY", "CROSS-FILE REUSE", "COMPLEXITY CAP", "NO SWALLOWED ERRORS"].map((g, i) => {
                const gateActive = frame >= gateCues[i] && frame < gateCues[i] + 75;
                return (
                  <div key={g} style={{ transform: `scale(${gateActive ? 1.08 : 1})`, borderRadius: 999, boxShadow: gateActive ? `0 0 22px ${TOKENS.colors.accentGlow}` : "none" }}>
                    <div style={slideUpStyle(frame, fps, stagger(tripwiresCue, i, 12), 16)}>
                      <Pill tone="cyan" size="md">{g}</Pill>
                    </div>
                  </div>
                );
              })}
            </div>
          </Card>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1.2fr 1fr", gap: 28, height: 460 }}>
            <div style={slideUpStyle(frame, fps, envCue, 20)}>
              <Card tone="cyan" padding={26} style={{ height: 460 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>IDE + QUALITY MCP LOOP</div>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginTop: 40 }}>
                  <div style={{ width: 340, height: 150, borderRadius: 18, border: `2px solid ${TONE_STYLES.cyan.border}`, backgroundColor: TOKENS.colors.surfaceElevated, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 8 }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>Coding Agent</div>
                    <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary }}>writes code in the editor</div>
                  </div>
                  <div style={{ width: 340, height: 150, borderRadius: 18, border: `2px solid ${TONE_STYLES.emerald.border}`, backgroundColor: TOKENS.colors.surfaceElevated, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 8 }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>Quality MCP Server</div>
                    <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary }}>real-time structure checks</div>
                  </div>
                </div>
                <svg width={900} height={120} viewBox="0 0 900 120" style={{ overflow: "visible", marginTop: 26 }}>
                  <line x1={250} y1={30} x2={650} y2={30} stroke={TOKENS.colors.accent} strokeWidth={4} />
                  <line x1={650} y1={90} x2={250} y2={90} stroke={TOKENS.colors.accentEmerald} strokeWidth={4} />
                  {frame >= serversCue + 20 ? <SvgPacket x1={250} y1={30} x2={650} y2={30} progress={pulse(frame, serversCue + 20, 70)} tone="cyan" radius={9} label="code" /> : null}
                  {frame >= serversCue + 20 ? <SvgPacket x1={650} y1={90} x2={250} y2={90} progress={pulse(frame, serversCue + 40, 70)} tone="emerald" radius={9} label="fix it" /> : null}
                </svg>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>Guardrails move left — into the editor, not after merge.</div>
              </Card>
            </div>
            <div style={slideUpStyle(frame, fps, violationsCue - 20, 20)}>
              <Card tone="emerald" glow padding={26} style={{ height: 460, display: "flex", flexDirection: "column", justifyContent: "center", alignItems: "center", textAlign: "center" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>SIG + PROGRESS POC · AVG VIOLATIONS</div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 150, fontWeight: 900, color: TOKENS.colors.accentEmerald, lineHeight: 1.05 }}>
                  {Math.round(interpolate(violProgress, [0, 1], [5, 0]))}
                </div>
                <div style={{ display: "flex", gap: 12 }}>
                  <Pill tone="emerald" size="md">5 → 0 IN SECONDS</Pill>
                  <Pill tone="neutral" size="md">NOT HOURS OF REWORK</Pill>
                </div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P12 Budget ---- */}
      <SceneBeat window={w12}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <SectionTitle title="Budget Cleanup Like Infrastructure" tone="emerald" style={{ marginBottom: 0 }} />
          <div style={{ display: "grid", gridTemplateColumns: "1.5fr 1fr", gap: 28 }}>
            <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
              <div style={slideUpStyle(frame, fps, b12.start + 8, 18)}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary, marginBottom: 10 }}>SPRINT CAPACITY PER CYCLE</div>
                <div style={{ height: 96, borderRadius: 18, overflow: "hidden", display: "flex", border: `2px solid ${TOKENS.colors.borderStrong}` }}>
                  <div style={{ width: `${100 - budgetProgress * 20}%`, backgroundColor: TOKENS.colors.accentWarm, display: "flex", alignItems: "center", justifyContent: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 900, color: "#131B2E", whiteSpace: "nowrap" }}>{Math.round(100 - budgetProgress * 20)}% NEW FEATURES</span>
                  </div>
                  {budgetProgress > 0.03 ? (
                    <div style={{ width: `${budgetProgress * 20}%`, backgroundColor: TOKENS.colors.accentEmerald, display: "flex", alignItems: "center", justifyContent: "center", overflow: "hidden" }}>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 900, color: "#131B2E", whiteSpace: "nowrap" }}>20% PROTECTED</span>
                    </div>
                  ) : null}
                  </div>
                <div style={{ marginTop: 10, fontSize: 19, color: TOKENS.colors.textSecondary }}>Protected refactoring &amp; legacy budget — not leftover time.</div>
              </div>
              <div style={{ height: 52, display: "flex", alignItems: "center" }}>
                {frame >= reserveCue ? (
                  <div style={slideUpStyle(frame, fps, reserveCue, 14)}><Pill tone="emerald" size="md">FIXED CAPACITY EVERY CYCLE</Pill></div>
                ) : (
                  <div style={slideUpStyle(frame, fps, rotCue, 14)}><Pill tone="amber" size="md">FEATURE TICKETS WIN · SHARED MODULES ROT</Pill></div>
                )}
              </div>
              <div style={{ display: "grid", gridTemplateColumns: "repeat(3,1fr)", gap: 16 }}>
                {["Consolidate duplicate helpers", "Retire dead v1 paths", "Touch >12m legacy modules"].map((t, i) => (
                  <div key={t} style={slideUpStyle(frame, fps, stagger(rotateCue, i, 14), 18)}>
                    <Card tone="emerald" padding={18} style={{ height: 150 }}>
                      <div style={{ fontSize: 21, fontWeight: 700, lineHeight: 1.3 }}>{t}</div>
                    </Card>
                  </div>
                ))}
              </div>
            </div>
            <div style={slideUpStyle(frame, fps, ratioCue, 20)}>
              <Card tone="cyan" glow padding={26} style={{ height: 430 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>LEADERSHIP DASHBOARD</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>Moved vs. copied ratio</div>
                <div style={{ display: "flex", alignItems: "flex-end", gap: 18, height: 170, marginTop: 24 }}>
                  {[36, 52, 71, 92].map((h, i) => (
                    <div key={i} style={{ flex: 1, height: `${h * progressBetween(frame, ratioCue + i * 10, ratioCue + i * 10 + 34)}%`, borderRadius: "10px 10px 0 0", backgroundColor: i === 3 ? TOKENS.colors.accentEmerald : TOKENS.colors.accent }} />
                  ))}
                </div>
                <div style={{ marginTop: 18 }}><Pill tone="emerald" size="md">TRENDING HEALTHY · VISIBILITY PREVENTS STALLS</Pill></div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P13 Ref-AI-ctoring ---- */}
      <SceneBeat window={w13}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20, alignItems: "stretch" }}>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 22, transform: `translateY(${(1 - progressBetween(frame, destinationCue - 20, destinationCue + 30)) * 130}px)` }}>
            <Card tone="amber" padding={20} style={{ opacity: frame >= destinationCue ? 0.65 : 1 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800 }}>AI + GREENFIELD</div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>High uncertainty — architecture still unknown</div>
              <div style={{ ...slideUpStyle(frame, fps, uncertainCue, 14), marginTop: 12 }}><Pill tone="amber" size="sm">STATUS: UNCERTAIN ?</Pill></div>
            </Card>
            <Card tone="emerald" glow={frame >= destinationCue} padding={20}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>AI + TDD REFACTORING</div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>Locked behavior contract · ThoughtWorks, June 2026</div>
            </Card>
          </div>

          <div style={{ position: "relative", height: 430 }}>
            <div style={{ ...slideUpStyle(frame, fps, destinationCue - 16, 22), position: "absolute", inset: 0, borderRadius: 26, border: `3px solid ${frame >= destinationCue ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong}`, backgroundColor: TOKENS.colors.surface, boxShadow: frame >= destinationCue ? `0 0 40px ${TOKENS.colors.accentEmeraldGlow}` : "none", padding: 24 }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentEmerald }}>🛡 TDD BEHAVIORAL TEST SHIELD</span>
                {frame >= destinationCue ? <Pill tone="emerald" size="sm">EXTERNAL BEHAVIOR LOCKED ✓</Pill> : null}
              </div>
              <div style={{ ...slideUpStyle(frame, fps, behaviorCue, 14), marginTop: 14 }}>
                <Pill tone="cyan" size="md">🔒 EXTERNAL API BEHAVIOR — MUST NOT CHANGE</Pill>
              </div>
              <div style={{ display: "grid", gridTemplateColumns: "1.2fr 1fr", gap: 26, marginTop: 18, alignItems: "center" }}>
                <div>
                  <div style={{ opacity: progressBetween(frame, destinationCue, destinationCue + 16) * (frame >= couplingCue ? Math.max(0, 1 - progressBetween(frame, couplingCue, couplingCue + 34)) : 1), transform: `translateY(${progressBetween(frame, couplingCue, couplingCue + 34) * 18}px)` }}>
                    <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 12 }}>
                      {["dup block A", "dup block B", "dup block C", "dup block D"].map((b, i) => (
                        <div key={b} style={{ height: 68, transform: `scale(${i === traceIdx ? 1.06 : 1})`, borderRadius: 12, border: `1.5px dashed ${TONE_STYLES.rose.border}`, backgroundColor: TONE_STYLES.rose.bg, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.accentRose }}>{b}</div>
                      ))}
                    </div>
                  </div>
                  <div style={{ height: 104, marginTop: 12 }}>
                  {frame >= couplingCue + 22 ? (
                    <div style={slideUpStyle(frame, fps, couplingCue + 22, 18)}>
                      <div style={{ height: 104, borderRadius: 14, border: `2px solid ${TOKENS.colors.accentEmerald}`, backgroundColor: TONE_STYLES.emerald.bg, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 6 }}>
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>1 CLEAN SHARED MODULE</span>
                        <span style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>internals simplified · API unchanged</span>
                      </div>
                    </div>
                  ) : null}
                </div>
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                  {["behavioral tests green ✓", "hidden coupling traced", "dependencies modernized"].map((t, i) => (
                    <div key={t} style={{ ...slideUpStyle(frame, fps, destinationCue + 16 + i * 12, 14), fontSize: 20, color: TOKENS.colors.textPrimary }}>✓&nbsp; {t}</div>
                  ))}
                </div>
              </div>
            </div>
          </div>

          <div style={{ height: 104 }}>
            <div style={slideUpStyle(frame, fps, wipedCue, 20)}>
              <Card tone="emerald" glow padding={22} style={{ textAlign: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>1.5 years of persisting risk wiped out in &lt; 1 month</span>
                <span style={{ fontSize: 20, color: TOKENS.colors.textSecondary }}> · human strategy &amp; ownership</span>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
