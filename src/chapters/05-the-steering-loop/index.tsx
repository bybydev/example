import React from "react";
import { Database, MonitorSmartphone, ScrollText, Scissors, TerminalSquare, X } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, stagger } from "../../ui/motion";
import { SvgPacket } from "../../ui/diagrams";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const LoopNode: React.FC<{ step: string; title: string; detail: string; tone: "cyan" | "amber" | "emerald"; height?: number }> = ({ step, title, detail, tone, height = 190 }) => {
  const t = TONE_STYLES[tone];
  return (
    <div style={{ height, borderRadius: 24, backgroundColor: TOKENS.colors.surface, border: `2px solid ${t.border}`, padding: "22px 26px", boxShadow: `0 0 30px ${t.glow}` }}>
      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: t.main }}>{step}</div>
      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 700, lineHeight: 1.2, marginTop: 8 }}>{title}</div>
      <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 8, lineHeight: 1.4 }}>{detail}</div>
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

  const strugglesCue = cueFrame(c10, "struggles", Math.round(d10 * 0.28), chapter.startFrame);
  const clusterCue = cueFrame(c10, "cluster", Math.round(d10 * 0.52), chapter.startFrame);
  const durableCue = cueFrame(c10, "durable", Math.round(d10 * 0.74), chapter.startFrame);
  const systemsCue = cueFrame(c10, "systems", Math.round(d10 * 0.92), chapter.startFrame);

  const upgradesCue = cueFrame(c11, "upgrades", Math.round(d11 * 0.22), chapter.startFrame);
  const executableCue = cueFrame(c11, "executable", Math.round(d11 * 0.46), chapter.startFrame);
  const worktreeCue = cueFrame(c11, "worktree", Math.round(d11 * 0.68), chapter.startFrame);
  const screensCue = cueFrame(c11, "screens", Math.round(d11 * 0.88), chapter.startFrame);

  const unplayableCue = cueFrame(c12, "unplayable", Math.round(d12 * 0.38), chapter.startFrame);
  const spentCue = cueFrame(c12, "spent", Math.round(d12 * 0.58), chapter.startFrame);
  const assumptionCue = cueFrame(c12, "assumption", Math.round(d12 * 0.76), chapter.startFrame);
  const deleteCue = cueFrame(c12, "delete", Math.round(d12 * 0.93), chapter.startFrame);

  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end, { keepAtEnd: true });

  const orbitP = progressBetween(frame, systemsCue, systemsCue + 36);
  // Audit fix: Node 1 starts centered in the loop canvas, glides to its corner on "struggles".
  const suggP = progressBetween(frame, strugglesCue, strugglesCue + 36);
  // Audit fix: scripted-example chips break the long executable->worktree static hold.
  const formatCue = cueFrame(c11, "format", Math.round(d11 * 0.36), chapter.startFrame);
  const validateCue = cueFrame(c11, "validate", Math.round(d11 * 0.38), chapter.startFrame);
  const forbiddenCue = cueFrame(c11, "forbidden", Math.round(d11 * 0.44), chapter.startFrame);
  const worktreeShift = frame >= worktreeCue ? interpolate(progressBetween(frame, worktreeCue, worktreeCue + 36), [0, 1], [0, -260]) : 0;
  const pruneP = progressBetween(frame, deleteCue, deleteCue + 36);

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="toggle-off" from={strugglesCue} volume={0.28} />
      <Sfx name="data-blip" from={clusterCue} volume={0.26} />
      <Sfx name="data-blip" from={clusterCue + 10} volume={0.22} />
      <Sfx name="pop-in" from={durableCue} volume={0.28} />
      <Sfx name="chime-positive" from={systemsCue} durationInFrames={36} volume={0.26} />
      <Sfx name="pop-in" from={upgradesCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={executableCue} volume={0.28} />
      <Sfx name="slide" from={worktreeCue} volume={0.24} />
      <Sfx name="tick-digital" from={screensCue} volume={0.3} />
      <Sfx name="tick-digital" from={formatCue} volume={0.22} />
      <Sfx name="tick-digital" from={forbiddenCue} volume={0.22} />
      <Sfx name="pop-in" from={unplayableCue} volume={0.28} />
      <Sfx name="cash-chime" from={spentCue} durationInFrames={42} volume={0.26} />
      <Sfx name="slide" from={assumptionCue} volume={0.24} />
      <Sfx name="swish" from={deleteCue} volume={0.28} />

      {/* P10 — circular steering loop */}
      <SceneBeat window={w10}>
        <div style={{ position: "relative", height: 900, width: "100%" }}>
          <div style={{ position: "absolute", top: 8, left: 0, right: 0, textAlign: "center" }}>
            <Pill tone="cyan">STEERING LOOP · TRACE-DRIVEN, NOT INTUITION-DRIVEN</Pill>
          </div>

          {/* Guess shortcut decoy, crossed out on struggles */}
          <div style={{ position: "absolute", top: 120, left: "50%", transform: `translateX(180px) scale(${frame < strugglesCue ? 1 + 0.04 * Math.sin(frame * 0.1) : 1})`, opacity: 1 }}>
            <div style={{ position: "relative", backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, borderRadius: 18, padding: "14px 22px", display: "flex", alignItems: "center", gap: 10 }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TONE_STYLES.rose.main }}>Guess Prompt Tweak</span>
              {frame >= strugglesCue ? (
                <div style={{ position: "absolute", inset: -6 }}>
                  <svg width="110%" height="120%" viewBox="0 0 280 60" style={{ overflow: "visible" }} preserveAspectRatio="none">
                    <line x1={0} y1={55} x2={280} y2={5} stroke={TONE_STYLES.rose.main} strokeWidth={4} strokeLinecap="round" />
                  </svg>
                </div>
              ) : null}
            </div>
          </div>

          {/* Rectangle loop nodes: N1 top-left, N2 bottom-left, N3 bottom-right, N4 top-right */}
          <div style={{ position: "absolute", top: interpolate(suggP, [0, 1], [355, 210]), left: interpolate(suggP, [0, 1], [560, 180]), width: 640 }}>
            <LoopNode step="STEP 1" title="1. Run Real Ticket" detail="A real failure on a real ticket — start from evidence." tone="cyan" />
          </div>
          <div style={{ position: "absolute", top: 210, right: 180, width: 640 }}>
            {frame >= durableCue ? (
              <div style={slideUpStyle(frame, fps, durableCue, 22)}><LoopNode step="STEP 4" title="4. Add Cheapest Durable Control" detail="Tool doc · Startup hook · Deterministic script" tone="emerald" /></div>
            ) : <div style={{ height: 190 }} />}
          </div>
          <div style={{ position: "absolute", bottom: 110, left: 180, width: 640 }}>
            {frame >= strugglesCue ? (
              <div style={slideUpStyle(frame, fps, strugglesCue, 22)}><LoopNode step="STEP 2" title="2. Inspect Full Step Trace" detail="Where did it misread a tool, lack a fact, skip a check?" tone="amber" /></div>
            ) : <div style={{ height: 190 }} />}
          </div>
          <div style={{ position: "absolute", bottom: 110, right: 180, width: 640 }}>
            {frame >= clusterCue ? (
              <div style={slideUpStyle(frame, fps, clusterCue, 22)}><LoopNode step="STEP 3" title="3. Cluster Recurring Flaws" detail="Misread Tool · Missing Fact · Skipped Check" tone="amber" /></div>
            ) : <div style={{ height: 190 }} />}
          </div>

          {/* Lanes (explicit coordinates, non-colliding) */}
          <svg width={1760} height={900} viewBox="0 0 1760 900" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
            <line x1={500} y1={400} x2={500} y2={600} stroke={frame >= strugglesCue ? TONE_STYLES.amber.main : "rgba(255,255,255,0.08)"} strokeWidth={3} />
            <line x1={820} y1={695} x2={1140} y2={695} stroke={frame >= clusterCue ? TONE_STYLES.amber.main : "rgba(255,255,255,0.08)"} strokeWidth={3} />
            <line x1={1460} y1={600} x2={1460} y2={400} stroke={frame >= durableCue ? TONE_STYLES.emerald.main : "rgba(255,255,255,0.08)"} strokeWidth={3} />
            <line x1={1140} y1={305} x2={820} y2={305} stroke={frame >= systemsCue ? TONE_STYLES.emerald.main : "rgba(255,255,255,0.08)"} strokeWidth={3} />
            {frame >= systemsCue ? <SvgPacket x1={1140} y1={305} x2={820} y2={305} progress={orbitP} tone="emerald" radius={10} label="LOOP" /> : null}
          </svg>

          {frame >= systemsCue ? (
            <div style={{ ...slideUpStyle(frame, fps, systemsCue, 16), position: "absolute", bottom: 18, left: 0, right: 0, textAlign: "center" }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.emerald.main }}>Traces → Real Systems Engineering</span>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P11 — scripts > prose + live worktree */}
      <SceneBeat window={w11}>
        <div style={{ position: "relative", height: 900, width: "100%" }}>
          <div style={{ position: "absolute", top: 10, left: 0, right: 0, textAlign: "center" }}>
            <Pill tone="cyan">MARMELAB · 246-REPO LESSONS</Pill>
          </div>
          <div style={{ position: "absolute", top: 170, left: "50%", transform: `translateX(calc(-50% + ${worktreeShift}px))`, width: 760 }}>
            <div style={{ height: 520, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.cyan.border}`, padding: 32, position: "relative", overflow: "hidden" }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>UPGRADE 1</div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 40, fontWeight: 700, marginTop: 10 }}>Scripts Beat Prose Rules</div>
              {frame >= upgradesCue ? (
                <div style={{ ...slideUpStyle(frame, fps, upgradesCue, 18), marginTop: 30, backgroundColor: "rgba(245,158,11,0.10)", border: `1.5px dashed ${TONE_STYLES.amber.main}`, borderRadius: 16, padding: "18px 22px" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TONE_STYLES.amber.main }}>“Please always check migrations…”</span>
                  <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Prose drifts. Nothing enforces it.</div>
                </div>
              ) : null}
              {frame >= formatCue ? (
                <div style={{ position: "absolute", left: 28, right: 28, bottom: 26, display: "flex", flexDirection: "column", gap: 8 }}>
                  {[
                    { cue: formatCue, label: "format code → script runs it ✓" },
                    { cue: validateCue, label: "validate migrations → script checks it ✓" },
                    { cue: forbiddenCue, label: "forbidden imports → script blocks it ✓" },
                  ].map((r) => (
                    <div key={r.label} style={{ ...slideUpStyle(frame, fps, r.cue, 14), backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}`, borderRadius: 12, padding: "9px 16px" }}>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TONE_STYLES.emerald.main }}>{r.label}</span>
                    </div>
                  ))}
                </div>
              ) : null}
              {frame >= executableCue ? (
                <div style={{ ...slideUpStyle(frame, fps, executableCue, 16), position: "absolute", right: 28, bottom: 196 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 10, backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 16, padding: "14px 20px", boxShadow: `0 0 28px ${TONE_STYLES.emerald.glow}` }}>
                    <TerminalSquare size={22} color={TONE_STYLES.emerald.main} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.emerald.main }}>validate-migrations.sh</span>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TONE_STYLES.emerald.main, marginTop: 8, textAlign: "right" }}>Deterministic · Zero Drift</div>
                </div>
              ) : null}
            </div>
          </div>

          {frame >= worktreeCue ? (
            <div style={{ ...slideUpStyle(frame, fps, worktreeCue, 24), position: "absolute", top: 170, right: 90, width: 640 }}>
              <div style={{ height: 520, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.emerald.border}`, padding: 32, boxShadow: `0 0 36px ${TONE_STYLES.emerald.glow}` }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TONE_STYLES.emerald.main }}>UPGRADE 2</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 40, fontWeight: 700, marginTop: 10 }}>Live App in Git Worktree</div>
                <div style={{ marginTop: 24, borderRadius: 16, border: `1.5px dashed ${TONE_STYLES.emerald.border}`, padding: "18px 22px", fontSize: 19, color: TOKENS.colors.textSecondary }}>
                  Isolated worktree boots the real app. Agent sees ground truth, not a guess.
                </div>
                {frame >= screensCue ? (
                  <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 12 }}>
                    {[
                      { icon: <ScrollText size={19} color={TONE_STYLES.emerald.main} />, label: "Server Logs" },
                      { icon: <Database size={19} color={TONE_STYLES.emerald.main} />, label: "DB Queries" },
                      { icon: <MonitorSmartphone size={19} color={TONE_STYLES.emerald.main} />, label: "Rendered UI Screens" },
                    ].map((s, i) => (
                      <div key={s.label} style={{ ...slideUpStyle(frame, fps, stagger(screensCue, i, 9), 16), display: "flex", alignItems: "center", gap: 12, backgroundColor: TONE_STYLES.emerald.bg, borderRadius: 14, padding: "12px 18px" }}>
                        {s.icon}
                        <span style={{ fontSize: 20, fontWeight: 700 }}>{s.label}</span>
                      </div>
                    ))}
                  </div>
                ) : null}
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P12 — $9 vs $200 + lifecycle */}
      <SceneBeat window={w12}>
        <div style={{ padding: "10px 40px" }}>
          <div style={{ textAlign: "center", marginBottom: 22 }}>
            <Pill tone="amber">ANTHROPIC · MARCH 2026 — SAME PROMPT · TWO HARNESSES</Pill>
          </div>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 36, transform: frame >= assumptionCue ? "translateY(-36px) scale(0.94)" : "none", transformOrigin: "top center" }}>
            <div style={{ height: 380, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, padding: 32 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TONE_STYLES.amber.main }}>SOLO AGENT</div>
              {frame < unplayableCue ? (
                <div style={{ marginTop: 22, fontSize: 21, color: TOKENS.colors.textSecondary, lineHeight: 1.5 }}>One agent. One prompt.<br />No review loop.</div>
              ) : null}
              {frame >= unplayableCue ? (
                <div style={slideUpStyle(frame, fps, unplayableCue, 20)}>
                  <div style={{ display: "flex", gap: 28, marginTop: 20, alignItems: "baseline" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 58, fontWeight: 800, color: TONE_STYLES.amber.main }}>$9</span>
                    <span style={{ fontSize: 24, color: TOKENS.colors.textSecondary }}>20 min</span>
                  </div>
                  <div style={{ marginTop: 18, fontSize: 26, fontWeight: 700, color: TONE_STYLES.rose.main }}>Unplayable app</div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Cheap, fast — and broken.</div>
                </div>
              ) : null}
            </div>
            <div style={{ height: 380, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.cyan.border}`, padding: 32 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accent }}>3-AGENT FULL HARNESS</div>
              {frame < spentCue ? (
                <div style={{ marginTop: 22, fontSize: 21, color: TOKENS.colors.textSecondary, lineHeight: 1.5 }}>Planner + Generator +<br />Evaluator. Three agents.</div>
              ) : null}
              {frame >= spentCue ? (
                <div style={slideUpStyle(frame, fps, spentCue, 20)}>
                  <div style={{ display: "flex", gap: 28, marginTop: 20, alignItems: "baseline" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 58, fontWeight: 800, color: TOKENS.colors.accent }}>$200</span>
                    <span style={{ fontSize: 24, color: TOKENS.colors.textSecondary }}>6 hrs</span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TONE_STYLES.rose.main, backgroundColor: TONE_STYLES.rose.bg, borderRadius: 999, padding: "6px 14px" }}>&gt;20× cost</span>
                  </div>
                  <div style={{ marginTop: 18, fontSize: 26, fontWeight: 700, color: TONE_STYLES.emerald.main }}>16 working features</div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Planner · Generator · Evaluator</div>
                </div>
              ) : null}
            </div>
          </div>

          {frame >= assumptionCue ? (
            <div style={{ ...slideUpStyle(frame, fps, assumptionCue, 22), marginTop: 8 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary, textAlign: "center", marginBottom: 14 }}>
                HARNESS ASSUMPTION LIFECYCLE
              </div>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                {["Model Gap", "Add Scaffolding", "Next Model Arrives", "Dead Weight"].map((s, i) => (
                  <React.Fragment key={s}>
                    <div style={{ flex: 1, height: 84, borderRadius: 18, backgroundColor: i === 3 && frame >= deleteCue ? "rgba(251,113,133,0.15)" : TOKENS.colors.surface, border: `2px solid ${i === 3 ? TONE_STYLES.rose.main : TONE_STYLES.cyan.border}`, display: "flex", alignItems: "center", justifyContent: "center", textAlign: "center", padding: "0 14px", position: "relative", overflow: "hidden" }}>
                      <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 23, fontWeight: 700, textDecoration: i === 3 && pruneP > 0.5 ? "line-through" : "none" }}>{s}</span>
                      {i === 3 && frame >= deleteCue ? (
                        <div style={{ position: "absolute", left: 0, top: "48%", height: 4, width: `${pruneP * 100}%`, backgroundColor: TOKENS.colors.accent }} />
                      ) : null}
                    </div>
                    {i < 3 ? <span style={{ fontSize: 26, color: TOKENS.colors.textMuted }}>→</span> : null}
                  </React.Fragment>
                ))}
              </div>
            </div>
          ) : null}

          {frame >= deleteCue ? (
            <div style={{ ...slideUpStyle(frame, fps, deleteCue, 18), marginTop: 20, display: "flex", justifyContent: "center" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "13px 28px" }}>
                <Scissors size={20} color={TONE_STYLES.emerald.main} />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.emerald.main }}>Benchmark &amp; Delete Stale Scaffolding</span>
                <X size={18} color={TOKENS.colors.textSecondary} />
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
