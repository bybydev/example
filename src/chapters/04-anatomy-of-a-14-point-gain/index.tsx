import React from "react";
import { Clock3, Repeat, TriangleAlert } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, stagger } from "../../ui/motion";
import { NodeBox, SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { AnimatedNumber, MeterBar, Pill, SceneBeat, StatCallout } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const BAR_H = 300;

const ParadoxBar: React.FC<{ label: string; pct: number; tone: "amber" | "rose" | "emerald"; sub: string; progress: number; glow?: boolean }> = ({ label, pct, tone, sub, progress, glow }) => {
  const t = TONE_STYLES[tone];
  const h = pct / 75 * BAR_H * progress;
  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "flex-end", height: "100%" }}>
      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 32, fontWeight: 800, color: t.main, marginBottom: 8 }}>{pct.toFixed(1)}%</span>
      <div style={{ width: 140, height: h, borderRadius: "14px 14px 0 0", backgroundColor: t.bg, border: `2px solid ${t.main}`, boxShadow: glow ? `0 0 36px ${t.glow}` : "none" }} />
      <span style={{ fontSize: 18, fontWeight: 700, color: TOKENS.colors.textPrimary, marginTop: 12, textAlign: "center" }}>{label}</span>
      <span style={{ fontSize: 16, color: TOKENS.colors.textSecondary, textAlign: "center" }}>{sub}</span>
    </div>
  );
};

export const AnatomyChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c7, c8, c9] = clips;
  const b7 = clipRange(c7, chapter.startFrame, 0, chapter.durationInFrames);
  const b8 = clipRange(c8, chapter.startFrame, b7.end, chapter.durationInFrames);
  const b9 = clipRange(c9, chapter.startFrame, b8.end, chapter.durationInFrames);
  const d7 = c7?.durationInFrames ?? 300;
  const d8 = c8?.durationInFrames ?? 300;
  const d9 = c9?.durationInFrames ?? 300;

  const baselineCue = cueFrame(c7, "baseline", Math.round(d7 * 0.24), chapter.startFrame);
  const directoriesCue = cueFrame(c7, "directories", Math.round(d7 * 0.48), chapter.startFrame);
  const checklistCue = cueFrame(c7, "checklist", Math.round(d7 * 0.7), chapter.startFrame);
  const plausibleCue = cueFrame(c7, "plausible", Math.round(d7 * 0.9), chapter.startFrame);

  const detectorCue = cueFrame(c8, "detector", Math.round(d8 * 0.24), chapter.startFrame);
  const worseCue = cueFrame(c8, "worse", Math.round(d8 * 0.5), chapter.startFrame);
  const timeoutsCue = cueFrame(c8, "timeouts", Math.round(d8 * 0.68), chapter.startFrame);
  const guardrailsCue = cueFrame(c8, "guardrails", Math.round(d8 * 0.88), chapter.startFrame);

  const identicalCue = cueFrame(c9, "identical", Math.round(d9 * 0.3), chapter.startFrame);
  const swungCue = cueFrame(c9, "swung", Math.round(d9 * 0.52), chapter.startFrame);
  const killCue = cueFrame(c9, "kill", Math.round(d9 * 0.72), chapter.startFrame);
  const noiseCue = cueFrame(c9, "noise", Math.round(d9 * 0.9), chapter.startFrame);

  const w7 = sceneWindow(frame, b7.start, b7.end);
  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end, { keepAtEnd: true });

  const paradoxP = progressBetween(frame, worseCue, worseCue + 48);
  const loopP = progressBetween(frame, b8.start + 8, detectorCue + 30);
  const swingP = progressBetween(frame, swungCue, swungCue + 48);
  // Audit fix: animate the P7 meter climb instead of jumping 52.8 -> 66.5.
  const meterPct = interpolate(progressBetween(frame, checklistCue, checklistCue + 42), [0, 1], [52.8, 66.5]);

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={baselineCue} volume={0.28} />
      <Sfx name="slide" from={directoriesCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={checklistCue} volume={0.28} />
      <Sfx name="chime-positive" from={plausibleCue} durationInFrames={36} volume={0.26} />
      <Sfx name="toggle-off" from={detectorCue} volume={0.28} />
      <Sfx name="slide" from={worseCue} volume={0.24} />
      <Sfx name="error-buzz" from={timeoutsCue} volume={0.28} />
      <Sfx name="success-ding" from={guardrailsCue} durationInFrames={32} volume={0.28} />
      <Sfx name="magnetic-snap" from={identicalCue} volume={0.28} />
      <Sfx name="scale-up" from={swungCue} durationInFrames={42} volume={0.26} />
      <Sfx name="glitch-short" from={killCue} volume={0.28} />
      <Sfx name="pop-in" from={noiseCue} volume={0.28} />

      {/* P7 — agent loop + 2 middleware */}
      <SceneBeat window={w7}>
        <div style={{ padding: "0 20px" }}>
          <div style={{ textAlign: "center", marginBottom: 26 }}>
            <Pill tone="amber">LANGCHAIN DEEPAGENTS-CLI · TERMINAL-BENCH 2.0 · 89 TASKS</Pill>
          </div>
          <div style={{ display: "flex", alignItems: "stretch", gap: 28 }}>
            {frame >= directoriesCue ? (
              <div style={{ ...slideUpStyle(frame, fps, directoriesCue, 24), width: 500 }}>
                <NodeBox tag="MIDDLEWARE #1 · ENTRY" title="LocalContextMiddleware" subtitle="cwd + Directories + Runtimes" tone="cyan" glow>
                  <div style={{ display: "flex", gap: 10, marginTop: 14, flexWrap: "wrap" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TONE_STYLES.rose.main, textDecoration: "line-through" }}>Path Hallucination</span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TONE_STYLES.rose.main, textDecoration: "line-through" }}>Wasted Turns</span>
                  </div>
                </NodeBox>
              </div>
            ) : <div style={{ width: 500 }} />}

            <div style={{ flex: 1, display: "flex", flexDirection: "column", gap: 20, justifyContent: "center" }}>
              <NodeBox tag="BASELINE AGENT" title="deepagents-cli" subtitle="Default prompts · Standard tools" tone="amber" glow={frame >= baselineCue}>
                {frame >= baselineCue ? (
                  <div style={{ marginTop: 16 }}><Pill tone="amber" size="lg">Baseline: 52.8%</Pill></div>
                ) : null}
              </NodeBox>
              <div style={{ height: 22 }}>
                <MeterBar label="Terminal-Bench 2.0" percent={meterPct} tone="emerald" valueLabel={`${meterPct.toFixed(1)}%`} height={18} />
              </div>
            </div>

            {frame >= checklistCue ? (
              <div style={{ ...slideUpStyle(frame, fps, checklistCue, 24), width: 500 }}>
                <NodeBox tag="MIDDLEWARE #2 · EXIT GATE" title="PreCompletionChecklist" subtitle="Edge-case tests required before finishing" tone="emerald" glow>
                  <div style={{ marginTop: 14, fontSize: 18, color: TOKENS.colors.textSecondary }}>Pause → verify → refine fragile patches. No first-guess exits.</div>
                </NodeBox>
              </div>
            ) : <div style={{ width: 500 }} />}
          </div>

          <svg width={1720} height={90} viewBox="0 0 1720 90" style={{ overflow: "visible", marginTop: 10 }}>
            {frame >= checklistCue ? (
              <>
                <SvgLink x1={1560} y1={16} x2={900} y2={16} progress={progressBetween(frame, checklistCue + 8, checklistCue + 36)} tone="emerald" arrow />
                <SvgPacket x1={1560} y1={16} x2={900} y2={16} progress={progressBetween(frame, checklistCue + 12, checklistCue + 44)} tone="emerald" radius={9} label="REFINE" />
              </>
            ) : null}
          </svg>

          {frame >= plausibleCue ? (
            <div style={{ ...slideUpStyle(frame, fps, plausibleCue, 20), display: "flex", justifyContent: "center" }}>
              <div style={{ backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "14px 30px", fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TONE_STYLES.emerald.main }}>
                0 Fine-Tuning · Pure Harness Middleware
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P8 — loop detection + constraint paradox chart */}
      <SceneBeat window={w8}>
        <div style={{ display: "flex", gap: 60, padding: "20px 40px", alignItems: "center" }}>
          <div style={{ width: interpolate(progressBetween(frame, worseCue, worseCue + 36), [0, 1], [760, 560]) }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accent, marginBottom: 16 }}>
              MIDDLEWARE #3 · LOOP DETECTION
            </div>
            <div style={{ position: "relative", height: 380, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.cyan.border}`, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18 }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 26, fontWeight: 800 }}>solver.py</span>
              <svg width={300} height={150} viewBox="0 0 300 150" style={{ overflow: "visible" }}>
                <SvgPathDraw d="M 60 75 A 90 55 0 1 1 240 75 A 90 55 0 1 1 60 75" progress={loopP} tone="rose" strokeWidth={4} />
              </svg>
              <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>3-edit cycle · same file, again and again</span>
              {frame >= detectorCue ? (
                <div style={{ ...slideUpStyle(frame, fps, detectorCue, 16), position: "absolute", top: -22, right: -18 }}>
                  <div style={{ backgroundColor: TOKENS.colors.accent, color: TOKENS.colors.background, borderRadius: 999, padding: "10px 20px", fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, whiteSpace: "nowrap" }}>
                    Interrupt → Rethink Plan
                  </div>
                </div>
              ) : null}
            </div>
            {frame >= detectorCue ? (
              <div style={{ ...slideUpStyle(frame, fps, stagger(detectorCue, 1, 10), 16), marginTop: 18, display: "flex", alignItems: "center", gap: 10 }}>
                <Repeat size={20} color={TONE_STYLES.emerald.main} />
                <span style={{ fontSize: 20, color: TONE_STYLES.emerald.main, fontWeight: 700 }}>Loop broken → fresh strategy</span>
              </div>
            ) : null}
          </div>

          {frame >= worseCue ? (
            <div style={{ ...slideUpStyle(frame, fps, worseCue, 26), flex: 1 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary, marginBottom: 8 }}>
                CONSTRAINT PARADOX · GPT-5.2-CODEX FIXED
              </div>
              <div style={{ display: "flex", alignItems: "flex-end", gap: 48, height: BAR_H + 120, borderBottom: `2px solid ${TOKENS.colors.borderStrong}`, position: "relative" }}>
                <ParadoxBar label="Baseline" pct={52.8} tone="amber" sub="default" progress={paradoxP} />
                <div style={{ position: "relative", display: "flex", flexDirection: "column", justifyContent: "flex-end", height: "100%" }}>
                  <ParadoxBar label="Max Reasoning xhigh" pct={53.9} tone="rose" sub="unlimited freedom" progress={paradoxP} />
                  {frame >= timeoutsCue ? (
                    <div style={{ ...slideUpStyle(frame, fps, timeoutsCue, 14), position: "absolute", top: 6, left: "50%", transform: "translateX(-50%)" }}>
                      <div style={{ display: "flex", alignItems: "center", gap: 8, backgroundColor: TONE_STYLES.rose.bg, border: `2px solid ${TONE_STYLES.rose.main}`, borderRadius: 999, padding: "8px 16px", whiteSpace: "nowrap" }}>
                        <Clock3 size={18} color={TONE_STYLES.rose.main} />
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TONE_STYLES.rose.main }}>TIMEOUTS</span>
                      </div>
                    </div>
                  ) : null}
                </div>
                <ParadoxBar label="Tight Harness + High" pct={66.5} tone="emerald" sub="disciplined budgets" progress={paradoxP} glow={frame >= guardrailsCue} />
              </div>
              {frame >= guardrailsCue ? (
                <div style={{ ...slideUpStyle(frame, fps, guardrailsCue, 18), marginTop: 20, display: "flex", justifyContent: "center" }}>
                  <Pill tone="emerald" size="lg">Less Freedom → Higher Reliability</Pill>
                </div>
              ) : null}
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P9 — container noise */}
      <SceneBeat window={w9}>
        <div style={{ padding: "10px 40px" }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 24 }}>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>ANTHROPIC INFRA NOISE STUDY · TERMINAL-BENCH 2.0</span>
            {frame >= identicalCue ? (
              <div style={{ display: "flex", gap: 12 }}>
                {["Same Model", "Same Harness", "Same Tasks"].map((t, i) => (
                  <div key={t} style={slideUpStyle(frame, fps, identicalCue + i * 8, 16)}><Pill tone="cyan">{t} ✓</Pill></div>
                ))}
              </div>
            ) : null}
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 36 }}>
            <div style={{ height: 430, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, padding: 30 }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TONE_STYLES.rose.main }}>1× Strict Limit</div>
              <div style={{ marginTop: 18 }}>
                <AnimatedNumber from={5.8} to={0.5} progress={frame >= swungCue ? swingP : 0} decimals={1} suffix="%" tone="rose" size={54} />
              </div>
              <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Infra errors under bare-minimum container ceilings (shown at start value).</div>
              <div style={{ marginTop: 90, height: 34, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.06)", overflow: "hidden", position: "relative" }}>
                <div style={{ width: `${58 * (frame >= swungCue ? 1 : 0.7)}%`, height: "100%", backgroundColor: "rgba(251,113,133,0.5)" }} />
                {frame >= killCue ? (
                  <div style={{ position: "absolute", top: 0, bottom: 0, left: "42%", width: 4, backgroundColor: TONE_STYLES.rose.main }} />
                ) : null}
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TONE_STYLES.rose.main, marginTop: 12 }}>5.8% infra errors · accuracy dragged down ~6 pts</div>
            </div>

            <div style={{ height: 430, borderRadius: 28, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.emerald.border}`, padding: 30, boxShadow: frame >= swungCue ? `0 0 40px ${TONE_STYLES.emerald.glow}` : "none" }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TONE_STYLES.emerald.main }}>3×–Uncapped Headroom</div>
              {frame >= swungCue ? (
                <div style={{ ...slideUpStyle(frame, fps, swungCue, 20), marginTop: 18 }}>
                  <AnimatedNumber from={5.8} to={0.5} progress={swingP} decimals={1} suffix="%" tone="emerald" size={54} />
                  <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Infra errors collapse · <span style={{ color: TONE_STYLES.emerald.main, fontWeight: 800 }}>+6.0 pt accuracy swing</span></div>
                </div>
              ) : (
                <div style={{ marginTop: 60, fontSize: 22, color: TOKENS.colors.textSecondary }}>Generous memory + compute headroom →</div>
              )}
              <div style={{ marginTop: 40 }}>
                <StatCallout label="Accuracy swing" value="+6.0 pts" detail="Only container headroom changed" tone="emerald" glow={frame >= swungCue} />
              </div>
            </div>
          </div>

          {frame >= killCue ? (
            <div style={{ display: "flex", gap: 16, justifyContent: "center", marginTop: 26 }}>
              {["OOM Kill", "Hard Timeout"].map((t, i) => (
                <div key={t} style={{ ...slideUpStyle(frame, fps, killCue + i * 9, 14), transform: "rotate(-3deg)" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 8, backgroundColor: TONE_STYLES.rose.bg, border: `2px solid ${TONE_STYLES.rose.main}`, borderRadius: 999, padding: "10px 20px" }}>
                    <TriangleAlert size={18} color={TONE_STYLES.rose.main} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TONE_STYLES.rose.main }}>{t}</span>
                  </div>
                </div>
              ))}
            </div>
          ) : null}

          {frame >= noiseCue ? (
            <div style={{ ...slideUpStyle(frame, fps, noiseCue, 20), marginTop: 24, display: "flex", justifyContent: "center" }}>
              <div style={{ backgroundColor: TONE_STYLES.cyan.bg, border: `2px solid ${TOKENS.colors.accent}`, borderRadius: 999, padding: "14px 30px", fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accent, whiteSpace: "nowrap" }}>
                Pin Resource Floors + Report Infra Error Rate Separately
              </div>
            </div>
          ) : null}
        </div>
        {/* keep interpolate import used for potential bar animation */}
        <span style={{ display: "none" }}>{interpolate(swingP, [0, 1], [0, 1])}</span>
      </SceneBeat>
    </Stage>
  );
};
