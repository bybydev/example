import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Card, Pill, SceneBeat } from "../../ui/primitives";
import { CodePanel } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const FOLDERS = [
  { name: "orders/", note: "pricing helper · 20 lines" },
  { name: "billing/", note: "pricing helper · variant" },
  { name: "checkout/", note: "pricing helper · variant" },
  { name: "webhooks/", note: "pricing helper · variant" },
];

const STRATA = [
  { label: "AGENT ENDPOINT v3", sub: "fresh wrapper on top", tone: "cyan" as const },
  { label: "SERVICE v2", sub: "parallel state store", tone: "cyan" as const },
  { label: "WRAPPER v1.5", sub: "version-two endpoint", tone: "amber" as const },
  { label: "CORE v1 · 18 MONTHS OLD", sub: "auth handlers, still live", tone: "amber" as const },
];

const RAW_LINES: CodeLine[] = [
  { text: "syncPayment(order)", tone: "neutral" },
  { text: "  throw new PaymentSyncError()", tone: "rose", highlight: true },
  { text: "}", tone: "neutral" },
];
const WRAPPED_LINES: CodeLine[] = [
  { text: "try {", tone: "amber", highlight: true },
  { text: "  syncPayment(order)", tone: "neutral" },
  { text: "} catch (e) {", tone: "amber", highlight: true },
  { text: "  return null;  // swallowed", tone: "rose", highlight: true },
  { text: "}", tone: "amber" },
];

export const FourMutationsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [c4, c5, c6, c7] = clips;
  const b4 = clipRange(c4, chapter.startFrame, 0, chapter.durationInFrames);
  const b5 = clipRange(c5, chapter.startFrame, 0, chapter.durationInFrames);
  const b6 = clipRange(c6, chapter.startFrame, 0, chapter.durationInFrames);
  const b7 = clipRange(c7, chapter.startFrame, 0, chapter.durationInFrames);

  const reinventionCue = cueFrame(c4, "reinvention", 386, chapter.startFrame);
  const nearbyCue = cueFrame(c4, "nearby", 576, chapter.startFrame);
  const copiesCue = cueFrame(c4, "copies", 857, chapter.startFrame);
  const missingCue = cueFrame(c4, "missing", 1034, chapter.startFrame) - 18;
  const fourCue = cueFrame(c4, "four", 262, chapter.startFrame);

  const calcifiedCue = cueFrame(c5, "calcified", 121, chapter.startFrame);
  const wrappersCue = cueFrame(c5, "wrappers", 337, chapter.startFrame);
  const untouchedCue = cueFrame(c5, "untouched", 781, chapter.startFrame);
  const archaeologyCue = cueFrame(c5, "archaeology", 957, chapter.startFrame) - 24;

  const broadCue = cueFrame(c6, "broad", 454, chapter.startFrame);
  const swallowCue = cueFrame(c6, "swallow", 536, chapter.startFrame);
  const vanishCue = cueFrame(c6, "vanish", 855, chapter.startFrame);
  const blindCue = cueFrame(c6, "blind", 933, chapter.startFrame) - 30;

  const exposureCue = cueFrame(c7, "exposure", 82, chapter.startFrame);
  const maintainabilityCue = cueFrame(c7, "maintainability", 616, chapter.startFrame);
  const reworkCue = cueFrame(c7, "rework", 891, chapter.startFrame);
  const structuralCue = cueFrame(c7, "structural", 974, chapter.startFrame) - 28;

  const w4 = sceneWindow(frame, b4.start, b4.end);
  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end);
  const w7 = sceneWindow(frame, b7.start, b7.end, { keepAtEnd: true });

  const secProgress = progressBetween(frame, exposureCue, exposureCue + 40);
  const secLabelO = progressBetween(frame, exposureCue + 12, exposureCue + 32);
  const gauge1O = progressBetween(frame, maintainabilityCue, maintainabilityCue + 18);
  const gauge2O = progressBetween(frame, maintainabilityCue + 14, maintainabilityCue + 32);
  const scanX = interpolate(frame, [archaeologyCue, archaeologyCue + 80], [-60, 1080], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const idleP = pulse(frame, wrappersCue, 300);
  const idleX = (idleP < 0.5 ? idleP * 2 : 2 - idleP * 2) * 1180;

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="rose">
      <Sfx name="pop-in" from={reinventionCue} volume={0.3} />
      <Sfx name="click-subtle" from={nearbyCue} volume={0.28} />
      <Sfx name="bubble-pop" from={copiesCue} volume={0.28} />
      <Sfx name="bubble-pop" from={copiesCue + 14} volume={0.26} />
      <Sfx name="bubble-pop" from={copiesCue + 28} volume={0.26} />
      <Sfx name="error-buzz" from={missingCue} volume={0.3} />
      <Sfx name="thud-low" from={calcifiedCue} volume={0.3} />
      <Sfx name="pop-in" from={wrappersCue} volume={0.28} />
      <Sfx name="ping-radar" from={untouchedCue} volume={0.28} />
      <Sfx name="slide" from={archaeologyCue} volume={0.24} />
      <Sfx name="glitch-short" from={broadCue} volume={0.3} />
      <Sfx name="toggle-on" from={swallowCue} volume={0.28} />
      <Sfx name="power-down" from={vanishCue} durationInFrames={60} volume={0.26} />
      <Sfx name="error-buzz" from={blindCue} volume={0.28} />
      <Sfx name="scale-up" from={exposureCue} volume={0.3} />
      <Sfx name="slide" from={maintainabilityCue} volume={0.26} />
      <Sfx name="pop-in" from={reworkCue} volume={0.28} />
      <Sfx name="thud-low" from={structuralCue} volume={0.3} />

      {/* ---- P4 Duplicative reinvention ---- */}
      <SceneBeat window={w4}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20, alignItems: "stretch" }}>
          <div style={slideUpStyle(frame, fps, b4.start + 6, 18)}>
            <Card tone="emerald" padding={20} style={{ textAlign: "center" }}>
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>Every PR merges green ✓ — builds pass, tests pass</span>
              <span style={{ fontSize: 20, color: TOKENS.colors.textSecondary }}> · yet four structural mutations slip quietly into the codebase</span>
              <div style={{ display: "flex", justifyContent: "center", gap: 12, marginTop: 14 }}>
                {["01", "02", "03", "04"].map((n, i) => (
                  <div key={n} style={{ ...slideUpStyle(frame, fps, fourCue + i * 12, 14), width: 64, height: 40, borderRadius: 10, border: `2px solid ${i === 0 && frame >= reinventionCue ? TOKENS.colors.accentWarm : TOKENS.colors.borderStrong}`, backgroundColor: i === 0 && frame >= reinventionCue ? "rgba(245,158,11,0.16)" : "rgba(255,255,255,0.04)", display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: i === 0 && frame >= reinventionCue ? TOKENS.colors.accentWarm : TOKENS.colors.textMuted }}>{n}</div>
                ))}
              </div>
            </Card>
          </div>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", height: 58 }}>
            <div style={slideUpStyle(frame, fps, reinventionCue, 16)}>
              <Pill tone="amber" size="lg">01 · DUPLICATIVE REINVENTION</Pill>
            </div>
            <div style={{ ...slideUpStyle(frame, fps, reinventionCue + 8, 16), display: "flex", gap: 12 }}>
              <Pill tone="cyan" size="md">AGENT SCAN: LOCAL FOLDER ONLY</Pill>
              <Pill tone="neutral" size="md">SHARED UTILITY · OUTSIDE VIEW</Pill>
            </div>
          </div>
          <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 22 }}>
            {FOLDERS.map((f, i) => {
              const appear = reinventionCue + i * 8;
              const contentAt = i === 0 ? nearbyCue : copiesCue + (i - 1) * 14;
              const stale = frame >= missingCue && i > 0;
              const updated = frame >= missingCue && i === 0;
              return (
                <div key={f.name} style={slideUpStyle(frame, fps, appear, 22)}>
                  <Card tone={stale ? "rose" : updated ? "emerald" : "amber"} glow={stale || updated} padding={22} style={{ height: 300 }}>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{f.name}</div>
                    <div style={{ marginTop: 14, display: "flex", flexDirection: "column", gap: 8, opacity: progressBetween(frame, contentAt, contentAt + 16) }}>
                      {[0, 1, 2, 3].map((l) => (
                        <div key={l} style={{ height: 12, borderRadius: 6, backgroundColor: stale ? "rgba(251,113,133,0.35)" : "rgba(255,255,255,0.14)", width: `${92 - l * 14}%` }} />
                      ))}
                    </div>
                    <div style={{ opacity: progressBetween(frame, contentAt, contentAt + 16) }}>
                      <div style={{ marginTop: 16, fontSize: 18, color: TOKENS.colors.textSecondary }}>{f.note}</div>
                    </div>
                    {updated ? <div style={{ marginTop: 14 }}><Pill tone="emerald" size="sm">BUSINESS RULE UPDATED ✓</Pill></div> : null}
                    {stale ? <div style={{ marginTop: 14 }}><Pill tone="rose" size="sm">STALE COPY → SILENT BUG</Pill></div> : null}
                  </Card>
                </div>
              );
            })}
          </div>
          <div style={{ height: 64, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, missingCue + 10, 16)}>
              <Pill tone="rose" size="lg">4 COPIES OF PRICING LOGIC · 3 SILENT PROD BUGS</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P5 Calcified strata ---- */}
      <SceneBeat window={w5}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 18 }}>
          <div style={{ position: "relative", width: 1180, transform: `translateY(${(1 - progressBetween(frame, wrappersCue - 16, wrappersCue + 34)) * 170}px)` }}>
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              {STRATA.map((s, i) => {
                const isBase = i === 3;
                const appear = isBase ? b5.start + 8 : wrappersCue + (2 - i) * 14;
                const t = TONE_STYLES[s.tone];
                return (
                  <div key={s.label} style={slideUpStyle(frame, fps, appear, 20)}>
                    <div style={{ height: 118, borderRadius: 18, border: `2px solid ${t.border}`, backgroundColor: isBase && frame >= calcifiedCue ? "#2A3147" : TOKENS.colors.surface, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 28px", boxShadow: frame >= untouchedCue ? `0 0 26px ${TOKENS.colors.accentRoseGlow}` : "0 12px 28px rgba(0,0,0,0.28)" }}>
                      <div>
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{s.label}</div>
                        <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>{s.sub}</div>
                      </div>
                      <div style={{ width: 330, display: "flex", justifyContent: "flex-end", gap: 10, flexShrink: 0 }}>
                        {isBase && frame >= calcifiedCue ? <Pill tone="amber" size="sm">⛏ NEVER RETIRED</Pill> : null}
                        {frame >= untouchedCue ? <Pill tone="rose" size="sm">PATCH + AUDIT DUE</Pill> : null}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
            {frame >= wrappersCue && frame < untouchedCue ? (
              <div style={{ position: "absolute", top: -8, bottom: -8, left: idleX, width: 70, background: `linear-gradient(90deg, transparent, ${TOKENS.colors.accentGlow}, transparent)`, pointerEvents: "none" }} />
            ) : null}
            {frame >= archaeologyCue ? (
              <div style={{ position: "absolute", top: -18, bottom: -18, left: scanX, width: 90, background: `linear-gradient(90deg, transparent, ${TOKENS.colors.accentGlow}, transparent)`, borderLeft: `2px solid ${TOKENS.colors.accent}`, pointerEvents: "none" }} />
            ) : null}
          </div>
          <div style={{ height: 60, display: "flex", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, archaeologyCue + 14, 14)}>
              <Pill tone="cyan" size="md">🔦 SOFTWARE ARCHAEOLOGY: WHICH PATH RUNS IN PROD?</Pill>
            </div>
          </div>
          <div style={{ display: "flex", gap: 12, height: 38, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, calcifiedCue, 14)}><Pill tone="amber" size="sm">02 · CALCIFIED LEGACY STRATA</Pill></div>
            <div style={slideUpStyle(frame, fps, untouchedCue, 14)}><Pill tone="rose" size="sm">EVERY LAYER STILL DEMANDS PATCHES</Pill></div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P6 Silent error-masking ---- */}
      <SceneBeat window={w6}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <div style={{ display: "grid", gridTemplateColumns: "1.25fr 1fr", gap: 28 }}>
            <div style={slideUpStyle(frame, fps, b6.start + 8, 20)}>
              <div style={{ height: 272 }}>
              <CodePanel title="payment-sync.ts" badge="+47% ERROR-MASKING · GITCLEAR 2026" tone="rose" lines={frame >= broadCue ? WRAPPED_LINES : RAW_LINES} revealProgress={1} fontSize={23} />
              </div>
              <div style={{ marginTop: 16, display: "flex", alignItems: "center", gap: 14 }}>
                <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>Test suite:</span>
                {frame >= swallowCue ? <Pill tone="emerald" size="md">PASS ✓ (DECEPTIVE)</Pill> : <Pill tone="rose" size="md">FAIL ✗</Pill>}
              </div>
            </div>
            <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
              <Pill tone="rose" size="md" style={{ alignSelf: "flex-start" }}>03 · SILENT ERROR-MASKING</Pill>
              <div style={slideUpStyle(frame, fps, broadCue, 16)}>
                <Card tone="amber" padding={16}><span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentWarm }}>1 · WRAP THE RISKY CALL IN try/catch</span></Card>
              </div>
              <div style={slideUpStyle(frame, fps, swallowCue, 16)}>
                <Card tone="emerald" padding={16}><span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>2 · TESTS TURN GREEN ✓</span></Card>
              </div>
              {["PAYMENT FAILED", "WEBHOOK DROPPED", "WRITE CORRUPTED"].map((ev, i) => {
                const at = vanishCue + i * 26;
                const gone = progressBetween(frame, at + 22, at + 48);
                return (
                  <div key={ev} style={{ ...slideUpStyle(frame, fps, at, 16), opacity: (frame >= at ? 1 : 0) * (1 - gone * 0.75) }}>
                    <Card tone="rose" padding={20}>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentRose }}>{ev}</span>
                      <span style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}> → swallowed by catch</span>
                    </Card>
                  </div>
                );
              })}
            </div>
          </div>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, height: 150 }}>
            <Card tone="neutral" padding={20} style={{ height: 150 }}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>MONITORING · STAGING + PROD</div>
              <div style={{ opacity: progressBetween(frame, blindCue, blindCue + 18) }}>
                <svg width={720} height={44} viewBox="0 0 720 44" style={{ marginTop: 6 }}>
                  <line x1={10} y1={22} x2={710} y2={22} stroke={TOKENS.colors.accentEmerald} strokeWidth={3} />
                </svg>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>0 ALERTS FIRED</div>
              </div>
            </Card>
            <div style={slideUpStyle(frame, fps, blindCue + 12, 18)}>
              <Card tone="rose" glow padding={20} style={{ height: 150, display: "flex", flexDirection: "column", justifyContent: "center" }}>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 700, color: TOKENS.colors.accentRose }}>CUSTOMER TICKET SPIKE</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>Engineers fly blind until customers report missing data.</div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P7 Security & churn ---- */}
      <SceneBeat window={w7}>
        <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
            <Pill tone="rose" size="lg">04 · SECURITY EXPOSURE &amp; CHURN</Pill>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.textSecondary }}>SIG 2026 · 30,000+ SYSTEMS · 400B+ LOC</span>
          </div>
          <div style={{ display: "grid", gridTemplateColumns: "1.15fr 1fr", gap: 28, height: 430 }}>
            <Card tone="rose" padding={28}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>SECURITY RISK VIOLATIONS</div>
              <div style={{ marginTop: 26 }}>
                <div style={{ display: "flex", justifyContent: "space-between", fontSize: 20, fontWeight: 700 }}><span style={{ color: TOKENS.colors.textPrimary }}>Human baseline</span><span style={{ fontFamily: TOKENS.fonts.mono, color: TOKENS.colors.accent, opacity: secLabelO }}>1×</span></div>
                <div style={{ height: 34, borderRadius: 10, backgroundColor: "rgba(255,255,255,0.07)", marginTop: 10, overflow: "hidden" }}>
                  <div style={{ width: `${secProgress * 46}%`, height: "100%", backgroundColor: TOKENS.colors.accent, borderRadius: 10 }} />
                </div>
              </div>
              <div style={{ marginTop: 30 }}>
                <div style={{ display: "flex", justifyContent: "space-between", fontSize: 20, fontWeight: 700 }}><span style={{ color: TOKENS.colors.accentRose }}>AI-generated code</span><span style={{ fontFamily: TOKENS.fonts.mono, color: TOKENS.colors.accentRose, opacity: secLabelO }}>2×</span></div>
                <div style={{ height: 34, borderRadius: 10, backgroundColor: "rgba(255,255,255,0.07)", marginTop: 10, overflow: "hidden" }}>
                  <div style={{ width: `${secProgress * 92}%`, height: "100%", backgroundColor: TOKENS.colors.accentRose, borderRadius: 10 }} />
                </div>
              </div>
              <div style={{ marginTop: 28, fontSize: 19, color: TOKENS.colors.textSecondary }}>Twice the security risk violations of human-written baselines.</div>
            </Card>
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 22 }}>
              <Card tone="amber" padding={22} style={{ height: 430, textAlign: "center", display: "flex", flexDirection: "column", justifyContent: "center", gap: 14 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>MAINTAINABILITY</div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 84, fontWeight: 900, color: TOKENS.colors.accentWarm, opacity: gauge1O }}>86%</div>
                <div style={{ fontSize: 20, lineHeight: 1.35, color: TOKENS.colors.textPrimary, fontWeight: 600, opacity: gauge1O }}>Below the maintainability bar</div>
              </Card>
              <Card tone="rose" padding={22} style={{ height: 430, textAlign: "center", display: "flex", flexDirection: "column", justifyContent: "center", gap: 14 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.textSecondary }}>ARCHITECTURE QUALITY</div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 84, fontWeight: 900, color: TOKENS.colors.accentRose, opacity: gauge2O }}>50%</div>
                <div style={{ fontSize: 20, lineHeight: 1.35, color: TOKENS.colors.textPrimary, fontWeight: 600, opacity: gauge2O }}>Below architecture quality</div>
              </Card>
            </div>
          </div>
          <div style={{ height: 84 }}>
            <div style={slideUpStyle(frame, fps, reworkCue, 18)}>
              <Card tone="amber" padding={20} style={{ display: "flex", alignItems: "center", gap: 22 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 44, fontWeight: 900, color: TOKENS.colors.accentWarm }}>+15%</span>
                <span style={{ fontSize: 22, color: TOKENS.colors.textPrimary }}>Two-week code churn — GitClear 2026 · merged, then rewritten immediately</span>
              </Card>
            </div>
          </div>
          <div style={{ height: 64, display: "flex", justifyContent: "center", alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, structuralCue, 16)}>
              <Pill tone="rose" size="lg">SHORT-TERM DEMO SPEED&nbsp;&nbsp;vs&nbsp;&nbsp;LONG-TERM SYSTEM FRAGILITY</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
