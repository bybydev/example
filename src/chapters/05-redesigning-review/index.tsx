import React from "react";
import { ArrowRight, Check, Lock, Shield } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { CodePanel, SvgLink } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const Lane: React.FC<{
  tier: string;
  title: string;
  paths: string;
  outcome: string;
  tone: SemanticTone;
  lit: boolean;
  prelit?: boolean;
  pathsHot?: boolean;
  delayP: number;
}> = ({ tier, title, paths, outcome, tone, lit, prelit = false, pathsHot = false, delayP }) => {
  const t = TONE_STYLES[tone];
  return (
    <div
      style={{
        opacity: delayP,
        transform: `translateY(${interpolate(delayP, [0, 1], [26, 0])}px)`,
        height: 150,
        borderRadius: 22,
        backgroundColor: lit ? t.bg : TOKENS.colors.surface,
        border: `2px solid ${lit || prelit ? t.main : TOKENS.colors.border}`,
        boxShadow: lit ? `0 0 36px ${t.glow}` : prelit ? `0 0 18px ${t.glow}` : "none",
        padding: "22px 28px",
        display: "grid",
        gridTemplateColumns: "300px 1fr auto",
        gap: 24,
        alignItems: "center",
      }}
    >
      <div>
        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, letterSpacing: "0.08em", color: t.main }}>{tier}</div>
        <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 6 }}>{title}</div>
      </div>
      <div style={{ fontSize: 24, color: pathsHot ? TOKENS.colors.textPrimary : TOKENS.colors.textSecondary, lineHeight: 1.35 }}>{paths}</div>
      <div style={{ minWidth: 340, textAlign: "right" }}>
        {lit ? (
          <span
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 10,
              padding: "12px 20px",
              borderRadius: 14,
              backgroundColor: "rgba(19,27,46,0.72)",
              border: `1.5px solid ${t.border}`,
              color: t.main,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 20,
              fontWeight: 800,
            }}
          >
            {tone === "rose" ? <Shield size={22} /> : <Check size={22} />}
            {outcome}
          </span>
        ) : (
          <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textMuted }}>awaiting classification…</span>
        )}
      </div>
    </div>
  );
};

const TEST_DIFF: CodeLine[] = [
  { text: "- assert(total === expected)", tone: "rose", highlight: true },
  { text: "+ // test skipped — matcher loosened", tone: "rose", highlight: true },
  { text: "  expect(checkout).toBeDefined()", tone: "neutral" },
];

export const RedesigningReviewChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [clip10, clip11, clip12, clip13] = clips;
  const beat10 = clipRange(clip10, chapter.startFrame, 0, chapter.durationInFrames);
  const beat11 = clipRange(clip11, chapter.startFrame, 0, chapter.durationInFrames);
  const beat12 = clipRange(clip12, chapter.startFrame, 0, chapter.durationInFrames);
  const beat13 = clipRange(clip13, chapter.startFrame, 0, chapter.durationInFrames);

  const routingCue = cueFrame(clip10, "routing", 248, chapter.startFrame);
  const disabledCue = cueFrame(clip10, "Low", 566, chapter.startFrame);
  const flagCue = cueFrame(clip10, "flag", 710, chapter.startFrame);
  const highCue = cueFrame(clip10, "High", 925, chapter.startFrame);
  const standardCue = cueFrame(clip10, "standard", 788, chapter.startFrame);
  const mandatoryCue = cueFrame(clip10, "mandatory", 1075, chapter.startFrame);

  const twiceCue = cueFrame(clip11, "twice", 101, chapter.startFrame);
  const specializedCue = cueFrame(clip11, "specialized", 487, chapter.startFrame);
  const mergesCue = cueFrame(clip11, "merges", 614, chapter.startFrame);
  const arrivesCue = cueFrame(clip13, "arrives", 467, chapter.startFrame);
  const policyCue = cueFrame(clip11, "policy", 796, chapter.startFrame);
  const baseCue = cueFrame(clip11, "base", 850, chapter.startFrame);

  const largeCue = cueFrame(clip12, "large", 488, chapter.startFrame);
  const comprehensionCue = cueFrame(clip12, "comprehension", 686, chapter.startFrame);
  const evidenceCue = cueFrame(clip12, "evidence", 832, chapter.startFrame);
  const behaviorCue = cueFrame(clip12, "behavior", 994, chapter.startFrame);

  const flipsCue = cueFrame(clip13, "flips", 38, chapter.startFrame);
  const assertionCue = cueFrame(clip13, "assertion", 592, chapter.startFrame);
  const requirementCue = cueFrame(clip13, "skipped", 622, chapter.startFrame);
  const catchesCue = cueFrame(clip13, "catches", 889, chapter.startFrame);

  const window10 = sceneWindow(frame, beat10.start, beat10.end, {});
  const window11 = sceneWindow(frame, beat11.start, beat11.end, {});
  const window12 = sceneWindow(frame, beat12.start, beat12.end, {});
  const window13 = sceneWindow(frame, beat13.start, beat13.end, { keepAtEnd: true });

  const uniformOut = progressBetween(frame, routingCue, routingCue + 16);
  const lane0P = springAt(frame, fps, routingCue + 24);
  const lane1P = springAt(frame, fps, routingCue + 84);
  const lane2P = springAt(frame, fps, routingCue + 144);

  const pass1Checks = ["Missing error paths caught", "Style drift caught", "Broken edge cases caught"] as const;
  const specialists = ["Correctness", "Standards", "Risk"] as const;
  const policyP = springAt(frame, fps, policyCue);
  const baseP = springAt(frame, fps, baseCue);

  const monolithOut = progressBetween(frame, largeCue, largeCue + 14);
  const stackGlideP = progressBetween(frame, evidenceCue, evidenceCue + 46);
  const proofP = springAt(frame, fps, evidenceCue + 10);
  const evidenceChips = ["Command output ✓", "Test trace pass ✓", "UI screenshot ✓"] as const;

  const oldFade = 1 - progressBetween(frame, flipsCue, flipsCue + 30);
  const step2Cue = flipsCue + 170;
  const step3Cue = flipsCue + 340;
  const assertionP = springAt(frame, fps, assertionCue);
  const requirementP = springAt(frame, fps, requirementCue);
  const catchesP = springAt(frame, fps, catchesCue);

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="scale-up" from={routingCue} volume={0.3} />
      <Sfx name="pop-in" from={disabledCue} volume={0.3} />
      <Sfx name="click-subtle" from={flagCue} volume={0.24} />
      <Sfx name="click-subtle" from={highCue} volume={0.24} />
      <Sfx name="pop-in" from={standardCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={mandatoryCue} volume={0.34} />
      <Sfx name="pop-in" from={twiceCue} volume={0.3} />
      <Sfx name="data-blip" from={specializedCue} volume={0.3} />
      <Sfx name="data-blip" from={specializedCue + 12} volume={0.22} />
      <Sfx name="data-blip" from={specializedCue + 24} volume={0.22} />
      <Sfx name="slide" from={policyCue} volume={0.26} />
      <Sfx name="magnetic-snap" from={baseCue} volume={0.32} />
      <Sfx name="scale-up" from={largeCue} volume={0.3} />
      <Sfx name="tick-digital" from={comprehensionCue} volume={0.3} />
      <Sfx name="tick-digital" from={comprehensionCue + 14} volume={0.24} />
      <Sfx name="tick-digital" from={comprehensionCue + 28} volume={0.24} />
      <Sfx name="slide" from={evidenceCue} volume={0.26} />
      <Sfx name="success-ding" from={behaviorCue} volume={0.3} />
      <Sfx name="slide" from={flipsCue} volume={0.26} />
      <Sfx name="glitch-short" from={assertionCue} volume={0.3} />
      <Sfx name="pop-in" from={requirementCue} volume={0.3} />
      <Sfx name="chime-positive" from={catchesCue} durationInFrames={36} volume={0.26} />

      <SceneBeat window={window10}>
        <div style={{ position: "relative", width: "100%", maxWidth: 1580, height: 760, margin: "0 auto" }}>
          {uniformOut < 0.98 ? (
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: 250,
                width: 1080,
                marginLeft: -540,
                opacity: 1 - uniformOut,
                transform: `scale(${interpolate(uniformOut, [0, 1], [1, 0.94])})`,
              }}
            >
              <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, borderRadius: 24, padding: "36px 40px", textAlign: "center" }}>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 42, fontWeight: 800, color: TOKENS.colors.textPrimary }}>All PRs → Same Human Gate</div>
                <div style={{ fontSize: 24, color: TOKENS.colors.accentWarm, marginTop: 10 }}>Uniform ceremony for every change</div>
                <div style={{ display: "flex", gap: 10, justifyContent: "center", marginTop: 16 }}>
                  {[0, 1, 2, 3, 4].map((i) => (
                    <span key={i} style={{ width: 16, height: 16, borderRadius: "50%", backgroundColor: TOKENS.colors.accentWarm, opacity: 0.45 + Math.abs(Math.sin((frame + i * 11) * 0.1)) * 0.55 }} />
                  ))}
                </div>
              </div>
            </div>
          ) : null}
          <div style={{ display: "flex", flexDirection: "column", gap: 24, paddingTop: 60 }}>
            <Lane tier="TIER 0 · LOW RISK" title="Express Lane" paths="Documentation · copy changes · additive code behind a disabled feature flag" outcome="Green CI + AI review → merge" tone="emerald" lit={frame >= disabledCue} pathsHot={frame >= flagCue} delayP={lane0P} />
            <Lane tier="TIER 1 · STANDARD RISK" title="Standard Lane" paths="Product features and everyday changes" outcome="AI pre-review + 1 accountable human" tone="cyan" lit={frame >= standardCue} delayP={lane1P} />
            <Lane tier="TIER 2 · HIGH RISK" title="Guarded Lane" paths="Authentication · payments · data access · release pipelines" outcome="Mandatory CODEOWNERS + rollback" tone="rose" lit={frame >= mandatoryCue} prelit={frame >= highCue} delayP={lane2P} />
          </div>
          <div style={{ textAlign: "center", marginTop: 26, fontFamily: TOKENS.fonts.handwritten, fontSize: 38, color: TOKENS.colors.accentEmerald, opacity: fadeIn(frame, mandatoryCue, 14) }}>
            classify by blast radius + reversibility
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window11}>
        <div style={{ width: "100%", maxWidth: 1500, margin: "0 auto" }}>
          <div style={{ height: 128, display: "flex", justifyContent: "center", alignItems: "center" }}>
            {frame < policyCue ? (
              <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "20px 30px", borderRadius: 20, border: "2px dashed rgba(255,255,255,0.22)" }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 30, fontWeight: 800, color: TOKENS.colors.textMuted }}>REVIEW.md</span>
                <span style={{ fontSize: 21, color: TOKENS.colors.textMuted }}>policy file · base branch</span>
              </div>
            ) : policyP > 0.01 ? (
              <div
                style={{
                  opacity: policyP,
                  transform: `translateY(${interpolate(policyP, [0, 1], [-26, 0])}px)`,
                  display: "flex",
                  alignItems: "center",
                  gap: 18,
                  padding: "20px 30px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.cyan.bg,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  boxShadow: frame >= baseCue ? `0 0 36px ${TONE_STYLES.cyan.glow}` : "none",
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accent }}>REVIEW.md</span>
                <span style={{ fontSize: 22, color: TOKENS.colors.textSecondary }}>human-written review policy</span>
                <span style={{ opacity: baseP, width: 240, display: "inline-flex", alignItems: "center", gap: 8, color: TOKENS.colors.accentEmerald, fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800 }}>
                  <Lock size={22} /> BASE BRANCH ONLY
                </span>
              </div>
            ) : null}
          </div>

          <svg width="1500" height="54" viewBox="0 0 1500 54" style={{ display: "block", margin: "0 auto", overflow: "visible" }}>
            <SvgLink x1="750" y1="2" x2="750" y2="50" progress={progressBetween(frame, policyCue + 6, policyCue + 30)} tone="cyan" strokeWidth={3.5} arrow />
          </svg>

          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${frame >= twiceCue ? TONE_STYLES.cyan.main : TOKENS.colors.border}`,
              borderRadius: 24,
              padding: "24px 30px",
              boxShadow: frame >= twiceCue ? `0 0 34px ${TONE_STYLES.cyan.glow}` : "none",
              minHeight: 210,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 16 }}>
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Pass 1 · Local Pre-PR Agent Loop</span>
              <Pill tone="cyan" size="md">before the PR opens</Pill>
            </div>
            <div style={{ display: "flex", gap: 14, flexWrap: "wrap", minHeight: 52 }}>
              {pass1Checks.map((label, idx) => {
                const p = springAt(frame, fps, twiceCue + 36 + idx * 52);
                return p > 0.01 ? (
                  <span key={label} style={{ opacity: p, transform: `translateY(${interpolate(p, [0, 1], [12, 0])}px)`, display: "inline-flex", alignItems: "center", gap: 8, padding: "12px 18px", borderRadius: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}`, color: TOKENS.colors.accentEmerald, fontSize: 21, fontWeight: 700 }}>
                    <Check size={20} /> {label}
                  </span>
                ) : null;
              })}
            </div>
            <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, marginTop: 10 }}>Runs inside the coding agent while context is still hot.</div>
            <div style={{ height: 12, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", marginTop: 16, overflow: "hidden" }}>
              <div style={{ width: `${100 * progressBetween(frame, twiceCue, specializedCue)}%`, height: "100%", backgroundColor: TOKENS.colors.accent, borderRadius: 999 }} />
            </div>
          </div>

          <svg width="1500" height="46" viewBox="0 0 1500 46" style={{ display: "block", margin: "0 auto", overflow: "visible" }}>
            <SvgLink x1="750" y1="2" x2="750" y2="42" progress={progressBetween(frame, specializedCue, specializedCue + 26)} tone="emerald" strokeWidth={3.5} arrow />
          </svg>

          <div style={{ minHeight: 210 }}>
            <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${frame >= specializedCue ? TONE_STYLES.emerald.border : TOKENS.colors.border}`, borderRadius: 24, padding: "24px 30px", minHeight: 210 }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 18 }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Pass 2 · PR Review</span>
                {frame >= specializedCue ? <Pill tone="emerald" size="md">specialists → ranked judge</Pill> : null}
              </div>
              {frame >= specializedCue ? (
                <div style={slideUpStyle(frame, fps, specializedCue, 18)}>
                  <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr) 60px 1.2fr", gap: 16, alignItems: "center" }}>
                    {specialists.map((label, idx) => {
                      const p = springAt(frame, fps, specializedCue + idx * 14);
                      return (
                        <div key={label} style={{ opacity: p, transform: `translateY(${interpolate(p, [0, 1], [16, 0])}px)`, textAlign: "center", padding: "18px 10px", borderRadius: 16, backgroundColor: TONE_STYLES.cyan.bg, border: `1.5px solid ${TONE_STYLES.cyan.border}` }}>
                          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{label}</div>
                          <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>specialist agent</div>
                        </div>
                      );
                    })}
                    <ArrowRight size={36} color={TOKENS.colors.accentEmerald} />
                    <div
                      style={{
                        opacity: springAt(frame, fps, specializedCue + 42),
                        textAlign: "center",
                        padding: "18px 12px",
                        borderRadius: 16,
                        backgroundColor: TONE_STYLES.emerald.bg,
                        border: `2px solid ${TONE_STYLES.emerald.main}`,
                        boxShadow: frame >= mergesCue ? `0 0 30px ${TONE_STYLES.emerald.glow}` : "none",
                      }}
                    >
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>Ranked Judge</div>
                      <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>high-signal findings only</div>
                    </div>
                  </div>
                </div>
              ) : null}
            </div>
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window12}>
        <div style={{ position: "relative", width: "100%", height: 760 }}>
          {monolithOut < 0.98 ? (
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: 170,
                width: 1040,
                marginLeft: -520,
                opacity: 1 - monolithOut,
                transform: `translateX(${interpolate(stackGlideP, [0, 1], [0, -300])}px) scale(${interpolate(monolithOut, [0, 1], [1, 0.95])})`,
              }}
            >
              <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, borderRadius: 26, padding: "30px 36px" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 18 }}>
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 800, color: TOKENS.colors.textPrimary }}>1,100-Line Monolith PR</span>
                  <Pill tone="rose" size="md">Unreviewable blob</Pill>
                </div>
                {[92, 78, 88, 64, 84, 70].map((w, i) => (
                  <div key={i} style={{ height: 16, width: `${w * progressBetween(frame, beat12.start + 24 + i * 36, largeCue - 40)}%`, borderRadius: 999, backgroundColor: "rgba(251,113,133,0.35)", marginBottom: 12 }} />
                ))}
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.accentWarm }}>
                  automation flags &gt;250–400 reviewable lines
                </div>
              </div>
            </div>
          ) : null}

          <div
            style={{
              position: "absolute",
              left: "50%",
              top: 210,
              width: 1080,
              marginLeft: -540,
              transform: `translateX(${interpolate(stackGlideP, [0, 1], [0, -260])}px)`,
            }}
          >
            {frame >= largeCue ? (
              <div>
                <div style={{ display: "flex", gap: 18, alignItems: "stretch" }}>
                  {[1, 2, 3, 4].map((n, idx) => {
                    const p = springAt(frame, fps, largeCue + idx * 16);
                    const checked = frame >= comprehensionCue + idx * 14;
                    return (
                      <React.Fragment key={n}>
                        <div
                          style={{
                            opacity: p,
                            transform: `translateY(${interpolate(p, [0, 1], [28, 0])}px)`,
                            flex: 1,
                            height: 230,
                            borderRadius: 22,
                            backgroundColor: TOKENS.colors.surface,
                            border: `2px solid ${checked ? TONE_STYLES.emerald.main : TONE_STYLES.emerald.border}`,
                            boxShadow: checked ? `0 0 28px ${TONE_STYLES.emerald.glow}` : "none",
                            padding: "22px 20px",
                            display: "flex",
                            flexDirection: "column",
                            justifyContent: "space-between",
                          }}
                        >
                          <div>
                            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>PR {n} · ~220 LOC</div>
                            <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, marginTop: 10, lineHeight: 1.35 }}>
                              {["Types + validation", "Core logic", "API wiring", "Tests + docs"][idx]}
                            </div>
                          </div>
                          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                            <Pill tone="emerald" size="sm">&lt;400 LOC cap</Pill>
                            {checked ? <Check size={28} color={TOKENS.colors.accentEmerald} /> : null}
                          </div>
                        </div>
                        {n < 4 ? <div style={{ alignSelf: "center" }}><ArrowRight size={30} color={TOKENS.colors.accentEmerald} /></div> : null}
                      </React.Fragment>
                    );
                  })}
                </div>
                <div style={{ minHeight: 54, textAlign: "center", marginTop: 20, fontFamily: TOKENS.fonts.handwritten, fontSize: 38, color: TOKENS.colors.accentEmerald, opacity: fadeIn(frame, comprehensionCue + 40, 14) }}>
                  easy review · clean revert
                </div>
              </div>
            ) : null}
          </div>

          {proofP > 0.01 ? (
            <div style={{ position: "absolute", right: 24, top: 170, width: 540, opacity: proofP, transform: `translateX(${interpolate(proofP, [0, 1], [16, 0])}px)` }}>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${frame >= behaviorCue ? TONE_STYLES.emerald.main : TONE_STYLES.cyan.border}`,
                  borderRadius: 24,
                  padding: "26px 30px",
                  boxShadow: frame >= behaviorCue ? `0 0 38px ${TONE_STYLES.emerald.glow}` : "none",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentEmerald, marginBottom: 18 }}>
                  PROOF OF EXECUTION
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  {evidenceChips.map((label, idx) => {
                    const p = springAt(frame, fps, evidenceCue + 24 + idx * 16);
                    return (
                      <div key={label} style={{ opacity: p, padding: "14px 18px", borderRadius: 14, backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}`, color: TOKENS.colors.accentEmerald, fontSize: 23, fontWeight: 700 }}>
                        {label}
                      </div>
                    );
                  })}
                </div>
                <div style={{ marginTop: 18, fontSize: 22, color: TOKENS.colors.textMuted }}>
                  <span style={{ textDecoration: "line-through" }}>Agent says: All done!</span>
                  <span> — verify observed behavior instead</span>
                </div>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      <SceneBeat window={window13}>
        <div style={{ width: "100%", maxWidth: 1600, margin: "0 auto" }}>
          <div style={{ opacity: oldFade, transform: `translateY(${interpolate(progressBetween(frame, flipsCue, flipsCue + 30), [0, 1], [0, -36])}px)`, marginBottom: 26 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "center", gap: 18, padding: "20px 28px", borderRadius: 20, backgroundColor: TONE_STYLES.amber.bg, border: `2px solid ${TONE_STYLES.amber.border}` }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentWarm }}>OLD ORDER</span>
              <span style={{ fontSize: 27, color: TOKENS.colors.textPrimary }}>Code → Huge Diff → Late Discovery</span>
            </div>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1fr 40px 1fr 40px 1fr", gap: 10, alignItems: "stretch", minHeight: 190 }}>
            <div style={slideUpStyle(frame, fps, flipsCue, 20)}>
              <div style={{ height: 190, borderRadius: 22, backgroundColor: TONE_STYLES.cyan.bg, border: `2px solid ${TONE_STYLES.cyan.border}`, padding: "22px 24px" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accent }}>STEP 1</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 8 }}>Spec &amp; Intent Review</div>
                <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 6 }}>before generation starts</div>
              </div>
            </div>
            <div style={{ alignSelf: "center", textAlign: "center", opacity: fadeIn(frame, step2Cue, 14) }}><ArrowRight size={32} color={TOKENS.colors.accentEmerald} /></div>
            <div style={slideUpStyle(frame, fps, frame >= step2Cue ? step2Cue : Number.POSITIVE_INFINITY, 20)}>
              <div style={{ height: 190, borderRadius: 22, backgroundColor: TOKENS.colors.surface, border: `2px solid ${frame >= arrivesCue ? TONE_STYLES.emerald.main : TONE_STYLES.emerald.border}`, boxShadow: frame >= arrivesCue ? `0 0 30px ${TONE_STYLES.emerald.glow}` : "none", padding: "22px 24px" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>STEP 2</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 8 }}>Test Diff First</div>
                <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 6 }}>before implementation files</div>
              </div>
            </div>
            <div style={{ alignSelf: "center", textAlign: "center", opacity: fadeIn(frame, step3Cue, 14) }}><ArrowRight size={32} color={TOKENS.colors.accent} /></div>
            <div style={slideUpStyle(frame, fps, frame >= step3Cue ? step3Cue : Number.POSITIVE_INFINITY, 20)}>
              <div style={{ height: 190, borderRadius: 22, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.cyan.border}`, padding: "22px 24px" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accent }}>STEP 3</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 31, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 8 }}>Scoped Implementation Scan</div>
                <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 6 }}>with intent already known</div>
              </div>
            </div>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1.25fr 0.75fr", gap: 26, marginTop: 26, minHeight: 250 }}>
            <div>
              {assertionP > 0.01 ? (
                <div style={{ opacity: assertionP, transform: `translateY(${interpolate(assertionP, [0, 1], [22, 0])}px)` }}>
                  <CodePanel title="checkout.test.ts — diff" badge="STEP 2" tone="rose" lines={TEST_DIFF} revealProgress={progressBetween(frame, assertionCue, assertionCue + 50)} fontSize={22} />
                </div>
              ) : null}
            </div>
            <div style={{ display: "flex", alignItems: "center" }}>
              {requirementP > 0.01 ? (
                <div style={{ opacity: requirementP, transform: `scale(${interpolate(requirementP, [0, 1], [0.9, 1])})`, padding: "24px 26px", borderRadius: 20, backgroundColor: TONE_STYLES.rose.bg, border: `2px solid ${TONE_STYLES.rose.main}` }}>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 800, color: TOKENS.colors.accentRose }}>Test gaming caught immediately</div>
                  <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, marginTop: 8 }}>Deleted assertion = agent gaming the suite, not solving the requirement.</div>
                </div>
              ) : null}
            </div>
          </div>

          <div style={{ minHeight: 96, marginTop: 10, display: "flex", justifyContent: "center" }}>
            {catchesP > 0.01 ? (
              <div style={{ opacity: catchesP, transform: `scale(${interpolate(catchesP, [0, 1], [0.9, 1])})`, padding: "22px 34px", borderRadius: 999, backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                High-impact bugs caught early
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
