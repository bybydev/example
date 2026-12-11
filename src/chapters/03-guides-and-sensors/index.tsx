import React from "react";
import { FolderGit2, Leaf, Sparkles } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle, stagger } from "../../ui/motion";
import { CodePanel, NodeBox, SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const Cell: React.FC<{ title: string; items: string; tone: "cyan" | "emerald" | "amber" }> = ({ title, items, tone }) => {
  const t = TONE_STYLES[tone];
  return (
    <div style={{ height: 220, borderRadius: 24, backgroundColor: TOKENS.colors.surface, border: `2px solid ${t.border}`, padding: "24px 28px", boxShadow: `0 0 30px ${t.glow}` }}>
      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: t.main }}>{title}</div>
      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, color: TOKENS.colors.textPrimary, marginTop: 14, lineHeight: 1.25 }}>{items}</div>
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

  const steeringCue = cueFrame(c4, "steering", Math.round(d4 * 0.24), chapter.startFrame);
  const repairCue = cueFrame(c4, "repair", Math.round(d4 * 0.46), chapter.startFrame);
  const scriptsCue = cueFrame(c4, "scripts", Math.round(d4 * 0.72), chapter.startFrame);
  const judgmentCue = cueFrame(c4, "judgment", Math.round(d4 * 0.9), chapter.startFrame);
  // Audit fix: "judgment" lands at ~97% of the clip (~1s settle). Mount the Inferential
  // row on "inferential" (~80%) instead; "judgment" SFX below stays as the emphasis hit.
  const inferentialCue = cueFrame(c4, "inferential", Math.round(d4 * 0.8), chapter.startFrame);

  const shippedCue = cueFrame(c5, "shipped", Math.round(d5 * 0.3), chapter.startFrame);
  const crowdCue = cueFrame(c5, "crowd", Math.round(d5 * 0.52), chapter.startFrame);
  const mapCue = cueFrame(c5, "map", Math.round(d5 * 0.74), chapter.startFrame);
  const gardeningCue = cueFrame(c5, "gardening", Math.round(d5 * 0.92), chapter.startFrame);

  const auditedCue = cueFrame(c6, "audited", Math.round(d6 * 0.16), chapter.startFrame);
  const layersCue = cueFrame(c6, "layers", Math.round(d6 * 0.42), chapter.startFrame);
  const remediationCue = cueFrame(c6, "remediation", Math.round(d6 * 0.66), chapter.startFrame);
  const injectionCue = cueFrame(c6, "injection", Math.round(d6 * 0.86), chapter.startFrame);

  const w4 = sceneWindow(frame, b4.start, b4.end);
  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end, { keepAtEnd: true });

  const repairP = progressBetween(frame, repairCue, repairCue + 40);
  const packetP = progressBetween(frame, injectionCue, injectionCue + 44);
  const injectLinkP = progressBetween(frame, injectionCue, injectionCue + 30);
  const codeReveal = progressBetween(frame, remediationCue, remediationCue + 50);
  const ribbonScale = frame >= shippedCue ? interpolate(progressBetween(frame, shippedCue, shippedCue + 30), [0, 1], [1, 0.82]) : 1;
  // Audit fix: smooth position glides (was a jump-cut) + header pulse for the long gap.
  const shipGlide = progressBetween(frame, shippedCue, shippedCue + 30);
  const auditGlide = progressBetween(frame, auditedCue, auditedCue + 30);
  // Smooth sine glow (pulse() sawtooth snapped back each cycle).
  const guideGlow = frame >= steeringCue ? 31 + 13 * Math.sin((frame - steeringCue) * 0.11) : 0;
  const sensorGlow = frame >= repairCue ? 31 + 13 * Math.sin((frame - repairCue) * 0.11) : 0;
  const monoScale = frame >= mapCue ? interpolate(progressBetween(frame, mapCue, mapCue + 36), [0, 1], [1, 0.52]) : 1;
  const gardenP = progressBetween(frame, gardeningCue, gardeningCue + 36);

  const linterLines: CodeLine[] = [
    { text: "$ custom-linter --check domain/", tone: "neutral" },
    { text: "ERR  Domain cannot import DB", tone: "rose", highlight: true },
    { text: "FIX  Inject RepositoryPort", tone: "emerald", highlight: true },
    { text: "     from domain/ports.ts", tone: "emerald" },
    { text: "✓  boundary restored", tone: "cyan" },
  ];

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={steeringCue} volume={0.28} />
      <Sfx name="slide" from={repairCue} volume={0.24} />
      <Sfx name="tick-digital" from={scriptsCue} volume={0.3} />
      <Sfx name="pop-in" from={judgmentCue} volume={0.28} />
      <Sfx name="chime-positive" from={shippedCue} durationInFrames={36} volume={0.26} />
      <Sfx name="error-buzz" from={crowdCue} volume={0.28} />
      <Sfx name="scale-down" from={mapCue} durationInFrames={36} volume={0.26} />
      <Sfx name="ping-radar" from={gardeningCue} durationInFrames={40} volume={0.24} />
      <Sfx name="pop-in" from={auditedCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={layersCue} volume={0.28} />
      <Sfx name="glitch-short" from={remediationCue} volume={0.28} />
      <Sfx name="success-ding" from={injectionCue} durationInFrames={32} volume={0.28} />

      {/* P4 — 2x2 matrix */}
      <SceneBeat window={w4}>
        <div style={{ padding: "10px 30px 0", position: "relative" }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 20 }}>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>FOWLER / BÖCKELER 2×2 CONTROL MATRIX</span>
            <span style={{ fontSize: 18, color: TOKENS.colors.textMuted }}>Computational (top) vs Inferential (bottom)</span>
          </div>
          {frame < steeringCue ? (
            <div style={{ position: "absolute", left: "50%", top: 380, transform: "translateX(-50%)", zIndex: 3 }}>
              <Pill tone="cyan" size="lg">FEEDFORWARD GUIDES × FEEDBACK SENSORS</Pill>
            </div>
          ) : null}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28 }}>
            {/* Column headers */}
            <div style={{ height: 92, borderRadius: 20, padding: "18px 26px", backgroundColor: frame >= steeringCue ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)", border: `2px solid ${frame >= steeringCue ? TOKENS.colors.accent : TOKENS.colors.border}`, boxShadow: frame >= steeringCue ? `0 0 ${guideGlow}px ${TOKENS.colors.accentGlow}` : "none" }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: frame >= steeringCue ? TOKENS.colors.accent : TOKENS.colors.textMuted }}>Guides · Before Action</div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>Feedforward steering</div>
            </div>
            <div style={{ height: 92, borderRadius: 20, padding: "18px 26px", backgroundColor: frame >= repairCue ? TONE_STYLES.emerald.bg : "rgba(255,255,255,0.03)", border: `2px solid ${frame >= repairCue ? TONE_STYLES.emerald.main : TOKENS.colors.border}`, position: "relative", boxShadow: frame >= repairCue ? `0 0 ${sensorGlow}px ${TONE_STYLES.emerald.glow}` : "none" }}>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: frame >= repairCue ? TONE_STYLES.emerald.main : TOKENS.colors.textMuted }}>Sensors · After Action</div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>Feedback that repairs</div>
              {frame >= repairCue ? (
                <svg width={240} height={70} viewBox="0 0 240 70" style={{ position: "absolute", right: -30, top: 96, overflow: "visible" }}>
                  <SvgPathDraw d="M 220 10 C 120 70, 60 70, 20 18" progress={repairP} tone="emerald" strokeWidth={3.5} />
                </svg>
              ) : null}
            </div>
            {/* Top row — computational */}
            {frame >= scriptsCue ? (
              <div style={slideUpStyle(frame, fps, scriptsCue, 24)}><Cell title="COMPUTATIONAL · GUIDE" items="OpenRewrite / Repo Templates" tone="cyan" /></div>
            ) : <div style={{ height: 220 }} />}
            {frame >= scriptsCue ? (
              <div style={slideUpStyle(frame, fps, stagger(scriptsCue, 1, 8), 24)}><Cell title="COMPUTATIONAL · SENSOR" items="Linters / Type Checks / ArchUnit" tone="emerald" /></div>
            ) : <div style={{ height: 220 }} />}
            {/* Bottom row — inferential */}
            {frame >= inferentialCue ? (
              <div style={slideUpStyle(frame, fps, inferentialCue, 24)}><Cell title="INFERENTIAL · GUIDE" items="AGENTS.md / Skills" tone="amber" /></div>
            ) : <div style={{ height: 220 }} />}
            {frame >= inferentialCue ? (
              <div style={slideUpStyle(frame, fps, stagger(inferentialCue, 1, 8), 24)}><Cell title="INFERENTIAL · SENSOR" items="LLM Review Agent" tone="amber" /></div>
            ) : <div style={{ height: 220 }} />}
          </div>
        </div>
      </SceneBeat>

      {/* P5 — Map not manual */}
      <SceneBeat window={w5}>
        <div style={{ position: "relative", height: 920, width: "100%" }}>
          <div style={{ position: "absolute", top: interpolate(shipGlide, [0, 1], [300, 6]), left: 30, transform: `translateX(${interpolate(shipGlide, [0, 1], [290, 0])}px) scale(${ribbonScale})`, transformOrigin: "left center" }}>
            <div style={{ backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "14px 28px", boxShadow: `0 0 30px ${TONE_STYLES.emerald.glow}`, whiteSpace: "nowrap" }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TONE_STYLES.emerald.main }}>
                OpenAI Codex · Feb 2026 — 3 → 7 Engineers · ~1M LOC · ~1,500 PRs · ~1/10th Time
              </span>
            </div>
          </div>

          {frame >= shippedCue ? (
            <div style={{ position: "absolute", top: 150, left: 270, width: 560, transform: `scale(${monoScale})`, transformOrigin: "top left" }}>
              <div style={{ height: 540, borderRadius: 24, backgroundColor: TOKENS.colors.surface, border: `3px solid ${TONE_STYLES.rose.main}`, padding: "28px 32px", boxShadow: `0 0 40px ${TONE_STYLES.rose.glow}`, position: "relative", overflow: "hidden" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.rose.main }}>AGENTS.md</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 700, marginTop: 10 }}>1,000-Line Manual</div>
                <div style={{ marginTop: 22, display: "flex", flexDirection: "column", gap: 10 }}>
                  {Array.from({ length: 12 }).map((_, i) => (
                    <div key={i} style={{ height: 12, borderRadius: 6, backgroundColor: "rgba(255,255,255,0.10)", width: `${92 - (i % 4) * 9}%` }} />
                  ))}
                </div>
                {frame >= crowdCue ? (
                  <div style={{ position: "absolute", inset: 0, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18 }}>
                    {["Crowds Out Context", "Rots Silently", "Unverifiable"].map((t, i) => (
                      <div key={t} style={{ ...slideUpStyle(frame, fps, crowdCue + i * 9, 16), transform: `rotate(-7deg)` }}>
                        <div style={{ backgroundColor: TONE_STYLES.rose.bg, border: `2px solid ${TONE_STYLES.rose.main}`, borderRadius: 999, padding: "10px 22px", fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TONE_STYLES.rose.main, whiteSpace: "nowrap" }}>{t}</div>
                      </div>
                    ))}
                  </div>
                ) : null}
              </div>
            </div>
          ) : null}

          {frame >= mapCue ? (
            <div style={{ position: "absolute", top: 150, right: 160, width: 640 }}>
              <div style={slideUpStyle(frame, fps, mapCue, 24)}>
                <NodeBox tag="AGENTS.MD" title="~100-Line Map" subtitle="A thin index that points — it does not recite." tone="cyan" glow>
                  <div style={{ marginTop: 14, fontSize: 18, color: TOKENS.colors.textSecondary }}>Map, not manual.</div>
                </NodeBox>
              </div>
              <svg width={640} height={150} viewBox="0 0 640 150" style={{ overflow: "visible", marginTop: 6 }}>
                <SvgLink x1={90} y1={0} x2={90} y2={118} progress={progressBetween(frame, mapCue + 10, mapCue + 34)} tone="cyan" arrow />
                <SvgLink x1={320} y1={0} x2={320} y2={118} progress={progressBetween(frame, mapCue + 16, mapCue + 40)} tone="cyan" arrow />
                <SvgLink x1={550} y1={0} x2={550} y2={118} progress={progressBetween(frame, mapCue + 22, mapCue + 46)} tone="cyan" arrow />
              </svg>
              <div style={{ display: "flex", gap: 16 }}>
                {["docs/architecture/", "plans/active/", "quality-grades.md"].map((p, i) => (
                  <div key={p} style={{ ...slideUpStyle(frame, fps, mapCue + 18 + i * 8, 18), flex: 1 }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 8, justifyContent: "center", backgroundColor: TONE_STYLES.cyan.bg, border: `1.5px solid ${TONE_STYLES.cyan.border}`, borderRadius: 14, padding: "12px 6px" }}>
                      <FolderGit2 size={18} color={TOKENS.colors.accent} />
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 700, color: TOKENS.colors.textPrimary, whiteSpace: "nowrap" }}>{p}</span>
                    </div>
                  </div>
                ))}
              </div>
              {frame >= gardeningCue ? (
                <div style={{ marginTop: 26, position: "relative", height: 90 }}>
                  <div style={{ transform: `translateX(${interpolate(gardenP, [0, 1], [0, 380])}px)`, display: "inline-flex" }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 10, backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "10px 20px" }}>
                      <Leaf size={19} color={TONE_STYLES.emerald.main} />
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TONE_STYLES.emerald.main }}>Doc-Gardening Agent</span>
                    </div>
                  </div>
                  {gardenP > 0.6 ? (
                    <div style={{ ...slideUpStyle(frame, fps, gardeningCue + 20, 16), position: "absolute", right: 0, top: 48 }}>
                      <Pill tone="emerald" size="md">Sync Drift PR opened</Pill>
                    </div>
                  ) : null}
                </div>
              ) : null}
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* P6 — Positive prompt injection */}
      <SceneBeat window={w6}>
        <div style={{ position: "relative", height: 920, width: "100%" }}>
          <div style={{ position: "absolute", top: interpolate(auditGlide, [0, 1], [330, 10]), left: 30, transform: `translateX(${interpolate(auditGlide, [0, 1], [330, 0])}px) scale(${interpolate(auditGlide, [0, 1], [1, 0.9])})`, transformOrigin: "left center" }}>
            <div style={{ backgroundColor: TONE_STYLES.rose.bg, border: `2px solid ${TONE_STYLES.rose.main}`, borderRadius: 999, padding: "13px 26px", whiteSpace: "nowrap" }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.rose.main }}>Marmelab Audit · 246 Repos — Prose Rules → Rarely Enforced</span>
            </div>
          </div>

          {frame >= auditedCue ? (
            <div style={{ position: "absolute", top: 170, left: 60, width: 620 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary, marginBottom: 16 }}>MODULE LAYER STACK</div>
              {[
                { label: "Routes", tone: "cyan" as const },
                { label: "Services", tone: "cyan" as const },
                { label: "Domain Core", tone: "emerald" as const },
              ].map((l, i) => (
                <div key={l.label} style={{ ...slideUpStyle(frame, fps, auditedCue + i * 12, 20), height: 108, marginBottom: 18, borderRadius: 20, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES[l.tone].border}`, display: "flex", alignItems: "center", justifyContent: "center", position: "relative" }}>
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>{l.label}</span>
                  {i > 0 && frame >= layersCue ? (
                    <div style={{ ...slideUpStyle(frame, fps, layersCue, 12), position: "absolute", top: -26, left: "50%", transform: "translateX(-50%)", zIndex: 2 }}>
                      <div style={{ backgroundColor: TOKENS.colors.accent, color: TOKENS.colors.background, fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, borderRadius: 999, padding: "5px 16px", whiteSpace: "nowrap" }}>CUSTOM LINTER GATE</div>
                    </div>
                  ) : null}
                </div>
              ))}
            </div>
          ) : null}

          {frame >= remediationCue ? (
            <div style={{ ...slideUpStyle(frame, fps, remediationCue, 24), position: "absolute", top: 170, right: 60, width: 760 }}>
              <CodePanel title="terminal — boundary_linter" badge="ACTIONABLE ERRORS" tone="amber" lines={linterLines} revealProgress={codeReveal} fontSize={21} />
            </div>
          ) : null}

          {/* Lower return lane y=420-ish: packet back to agent */}
          {frame >= injectionCue ? (
            <div style={{ position: "absolute", left: 60, right: 60, top: 680, height: 200 }}>
              <svg width={1640} height={90} viewBox="0 0 1640 90" style={{ overflow: "visible" }}>
                <SvgLink x1={1520} y1={45} x2={120} y2={45} progress={injectLinkP} tone="emerald" strokeWidth={3} arrow />
                <SvgPacket x1={1520} y1={45} x2={140} y2={45} progress={packetP} tone="emerald" radius={11} label="FIX" />
              </svg>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginTop: 6 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Sparkles size={24} color={TONE_STYLES.emerald.main} />
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary }}>Coding Agent</span>
                  <Pill tone="emerald">Self-Corrected ✓</Pill>
                </div>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TONE_STYLES.emerald.main }}>Positive Prompt Injection</span>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
