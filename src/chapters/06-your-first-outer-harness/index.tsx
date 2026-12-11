import React from "react";
import { Gauge, Play, ShieldCheck, Stethoscope, Wrench, X } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, stagger } from "../../ui/motion";
import { CheckRow, NodeBox } from "../../ui/diagrams";
import { Pill, SceneBeat, SectionTitle, StackedBar } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const FirstOuterHarnessChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [c13, c14, c15] = clips;
  const b13 = clipRange(c13, chapter.startFrame, 0, chapter.durationInFrames);
  const b14 = clipRange(c14, chapter.startFrame, b13.end, chapter.durationInFrames);
  const b15 = clipRange(c15, chapter.startFrame, b14.end, chapter.durationInFrames);
  const d13 = c13?.durationInFrames ?? 300;
  const d14 = c14?.durationInFrames ?? 300;
  const d15 = c15?.durationInFrames ?? 300;

  const sprawlingCue = cueFrame(c13, "sprawling", Math.round(d13 * 0.16), chapter.startFrame);
  const trimCue = cueFrame(c13, "trim", Math.round(d13 * 0.38), chapter.startFrame);
  const hooksCue = cueFrame(c13, "hooks", Math.round(d13 * 0.62), chapter.startFrame);
  const eliminateCue = cueFrame(c13, "eliminate", Math.round(d13 * 0.88), chapter.startFrame);

  const launchCue = cueFrame(c14, "launch", Math.round(d14 * 0.3), chapter.startFrame);
  const sandboxCue = cueFrame(c14, "sandbox", Math.round(d14 * 0.48), chapter.startFrame);
  const ticketsCue = cueFrame(c14, "tickets", Math.round(d14 * 0.68), chapter.startFrame);
  const pruneCue = cueFrame(c14, "prune", Math.round(d14 * 0.9), chapter.startFrame);

  const removingCue = cueFrame(c15, "removing", Math.round(d15 * 0.26), chapter.startFrame);
  const policingCue = cueFrame(c15, "policing", Math.round(d15 * 0.46), chapter.startFrame);
  const invariantsCue = cueFrame(c15, "invariants", Math.round(d15 * 0.68), chapter.startFrame);
  const confidenceCue = cueFrame(c15, "confidence", Math.round(d15 * 0.9), chapter.startFrame);

  const w13 = sceneWindow(frame, b13.start, b13.end);
  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end, { keepAtEnd: true });

  // Audit fix: fixed-width row containers. The first card starts translated to the
  // centered position *inside* the fixed row and slides into its slot as card 2 mounts —
  // no re-centering jump and no off-canvas shift (previous -300px shift overflowed left).
  const step1X = interpolate(progressBetween(frame, hooksCue, hooksCue + 36), [0, 1], [378, 0]);
  const step3X = interpolate(progressBetween(frame, ticketsCue, ticketsCue + 36), [0, 1], [398, 0]);
  const policeP = progressBetween(frame, policingCue, policingCue + 40);

  const pillars = ["Product Intent", "Architectural Invariants", "Verification Design", "High-Stakes Tradeoffs"];

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="slide" from={sprawlingCue} volume={0.24} />
      <Sfx name="scale-down" from={trimCue} durationInFrames={36} volume={0.26} />
      <Sfx name="pop-in" from={hooksCue} volume={0.28} />
      <Sfx name="success-ding" from={eliminateCue} durationInFrames={32} volume={0.28} />
      <Sfx name="pop-in" from={launchCue} volume={0.26} />
      <Sfx name="magnetic-snap" from={sandboxCue} volume={0.28} />
      <Sfx name="slide" from={ticketsCue} volume={0.24} />
      <Sfx name="toggle-off" from={pruneCue} volume={0.28} />
      <Sfx name="toggle-off" from={removingCue} volume={0.28} />
      <Sfx name="slide" from={policingCue} volume={0.24} />
      <Sfx name="pop-in" from={invariantsCue} volume={0.26} />
      <Sfx name="chime-positive" from={confidenceCue} durationInFrames={36} volume={0.26} />

      {/* P13 — Steps 1 & 2, spacious thesis */}
      <SceneBeat window={w13}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "flex-start", paddingTop: 16 }}>
          <SectionTitle title="Your First Outer Harness: Steps 1 & 2" tone="cyan" align="center" style={{ marginBottom: 14 }} />
          {frame < sprawlingCue ? (
            <div style={{ marginTop: 120 }}><Pill tone="cyan" size="lg">No Heavy Framework Required</Pill></div>
          ) : null}
          {frame >= sprawlingCue ? (
            <div style={{ display: "flex", gap: 36, marginTop: 30, width: 1476 }}>
              <div style={{ transform: `translateX(${step1X}px)` }}>
              <div style={{ ...slideUpStyle(frame, fps, sprawlingCue, 24), width: 720 }}>
                <NodeBox tag="STEP 1" title="Trim to ~100-Line Map" subtitle="AGENTS.md → docs/ + plans/" tone="cyan" glow>
                  <div style={{ marginTop: 16, transform: frame >= trimCue ? `scaleY(${interpolate(progressBetween(frame, trimCue, trimCue + 36), [0, 1], [1, 0.45])}) scaleX(0.9)` : "none", transformOrigin: "top left", display: "flex", flexDirection: "column", gap: 8 }}>
                    {[92, 84, 96, 78, 88].map((w, i) => (
                      <div key={i} style={{ height: 14, borderRadius: 7, backgroundColor: "rgba(56,189,248,0.35)", width: `${w}%` }} />
                    ))}
                  </div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 14 }}>Versioned architecture docs · conventions · active plans</div>
                </NodeBox>
              </div>
              </div>
              {frame >= hooksCue ? (
                <div style={{ ...slideUpStyle(frame, fps, hooksCue, 24), width: 720 }}>
                  <NodeBox tag="STEP 2" title="Top 5 Review Comments → Pre-Commit Hooks" subtitle="Fast deterministic checks, wired locally" tone="emerald" glow>
                    <div style={{ marginTop: 16, display: "flex", gap: 10, alignItems: "center" }}>
                      <Wrench size={20} color={TONE_STYLES.emerald.main} />
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TONE_STYLES.emerald.main, fontWeight: 700 }}>Fix hint embedded in every failure</span>
                    </div>
                  </NodeBox>
                </div>
              ) : null}
            </div>
          ) : null}
          {frame >= eliminateCue ? (
            <div style={{ ...slideUpStyle(frame, fps, eliminateCue, 18), marginTop: 34 }}>
              <Pill tone="emerald" size="lg">Afternoon Setup · Permanent Mistake Elimination</Pill>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P14 — Steps 3 & 4 */}
      <SceneBeat window={w14}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", paddingTop: 30 }}>
          <div style={{ display: "flex", gap: 36, width: 1556 }}>
            <div style={{ transform: `translateX(${step3X}px)` }}>
            <div style={{ width: 760 }}>
              <NodeBox tag="STEP 3" title="Isolated Live App Sandbox" subtitle="Reproducible runtime before any PR" tone="cyan" glow>
                {frame < launchCue ? (
                  <div style={{ marginTop: 18, height: 170, borderRadius: 16, border: `2px dashed ${TONE_STYLES.cyan.border}`, display: "flex", alignItems: "center", justifyContent: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>ISOLATED SANDBOX</span>
                  </div>
                ) : null}
                {frame >= launchCue ? (
                  <div style={{ marginTop: 18, display: "flex", flexDirection: "column", gap: 12 }}>
                    {[
                      { icon: <Play size={19} color={TONE_STYLES.emerald.main} />, label: "Boot App" },
                      { icon: <Stethoscope size={19} color={TONE_STYLES.emerald.main} />, label: "Run Targeted Tests" },
                      { icon: <Gauge size={19} color={TONE_STYLES.emerald.main} />, label: "Read Clean Logs" },
                    ].map((a, i) => (
                      <div key={a.label} style={{ ...slideUpStyle(frame, fps, stagger(launchCue, i, 10), 16), display: "flex", alignItems: "center", gap: 12, backgroundColor: TONE_STYLES.emerald.bg, borderRadius: 14, padding: "12px 18px" }}>
                        {a.icon}
                        <span style={{ fontSize: 21, fontWeight: 700 }}>{a.label}</span>
                      </div>
                    ))}
                  </div>
                ) : null}
                {frame >= sandboxCue ? (
                  <div style={{ ...slideUpStyle(frame, fps, sandboxCue, 16), marginTop: 18, display: "flex", justifyContent: "flex-end" }}>
                    <Pill tone="emerald">✓ Verified Before PR</Pill>
                  </div>
                ) : null}
              </NodeBox>
            </div>
            </div>
            {frame >= ticketsCue ? (
              <div style={{ ...slideUpStyle(frame, fps, ticketsCue, 24), width: 760 }}>
                <NodeBox tag="STEP 4" title="Real-Ticket Harness Eval Suite" subtitle="10–20 past tickets: pass rate % vs token cost" tone="emerald" glow>
                  <div style={{ marginTop: 18, display: "flex", flexDirection: "column", gap: 12 }}>
                    <CheckRow label="New hook improves pass rate?" detail="Measured on real past tickets — not vibes" status="EVAL" tone="emerald" active />
                    <CheckRow label="Extra tokens worth it?" detail="Track cost alongside pass rate" status="COST" tone="cyan" active />
                  </div>
                </NodeBox>
              </div>
            ) : null}
          </div>
          {frame >= pruneCue ? (
            <div style={{ ...slideUpStyle(frame, fps, pruneCue, 18), marginTop: 28, width: 900 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, borderRadius: 18, padding: "16px 22px" }}>
                <ShieldCheck size={22} color={TONE_STYLES.amber.main} />
                <span style={{ fontSize: 20 }}>Usage telemetry:</span>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: TONE_STYLES.rose.main, textDecoration: "line-through" }}>0-hit rules</span>
                <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>→ prune dead instructions</span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P15 — directing human judgment, spacious thesis */}
      <SceneBeat window={w15}>
        <div style={{ padding: "10px 40px" }}>
          <SectionTitle title="Directing Human Judgment Where It Matters" tone="emerald" align="center" style={{ marginBottom: 22 }} />
          <div style={{ position: "relative" }}>
            <StackedBar
              height={130}
              headerLeft="100% HUMAN BANDWIDTH"
              headerRight={frame >= policingCue ? "mechanical work offloaded ↓" : "today: mostly policing"}
              segments={
                frame >= policingCue
                  ? [
                      { label: "Deterministic Scripts & Loops", widthPct: 45, tone: "cyan" },
                      { label: "Human Judgment", widthPct: 55, tone: "emerald" },
                    ]
                  : [
                      { label: "Mechanical Policing", widthPct: 45, tone: "amber" },
                      { label: "Human Judgment", widthPct: 55, tone: "emerald" },
                    ]
              }
            />
            {frame >= removingCue && frame < policingCue ? (
              <div style={{ ...slideUpStyle(frame, fps, removingCue, 14), position: "absolute", right: 20, top: 178 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 8, backgroundColor: TOKENS.colors.surface, border: `1.5px solid ${TOKENS.colors.border}`, borderRadius: 999, padding: "8px 18px" }}>
                  <X size={17} color={TONE_STYLES.rose.main} />
                  <span style={{ fontSize: 18, color: TOKENS.colors.textMuted, textDecoration: "line-through" }}>Replace Humans</span>
                  <span style={{ fontSize: 16, color: TOKENS.colors.textSecondary }}>(the myth)</span>
                </div>
              </div>
            ) : null}
            <div style={{ height: 8, opacity: policeP }} />
          </div>

          {frame >= invariantsCue ? (
            <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 24, marginTop: 36 }}>
              {pillars.map((p, i) => (
                <div key={p} style={{ ...slideUpStyle(frame, fps, stagger(invariantsCue, i, 10), 20), height: 210, borderRadius: 24, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.emerald.border}`, padding: "24px 22px", boxShadow: `0 0 28px ${TONE_STYLES.emerald.glow}` }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, letterSpacing: "0.08em", color: TONE_STYLES.emerald.main }}>HUMAN-OWNED {i + 1}</div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 29, fontWeight: 700, lineHeight: 1.25, marginTop: 12 }}>{p}</div>
                </div>
              ))}
            </div>
          ) : (
            <div style={{ height: 246 }} />
          )}

          {frame >= confidenceCue ? (
            <div style={{ ...slideUpStyle(frame, fps, confidenceCue, 18), display: "flex", justifyContent: "center", marginTop: 30 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "14px 30px", boxShadow: `0 0 32px ${TONE_STYLES.emerald.glow}` }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TONE_STYLES.emerald.main }}>↑ Steer Much Larger Systems</span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
