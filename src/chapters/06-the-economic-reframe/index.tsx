import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const EconomicChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c14 = clips[0];
  const c15 = clips[1];
  const b14 = clipRange(c14, chapter.startFrame, 0, chapter.durationInFrames);
  const b15 = clipRange(c15, chapter.startFrame, 0, chapter.durationInFrames);

  const rentCue = cueFrame(c14, "rent", 226, chapter.startFrame);
  const budgetsCue = cueFrame(c14, "budgets", 473, chapter.startFrame);
  const resolutionCue = cueFrame(c14, "resolution", 849, chapter.startFrame);
  const strongerCue = cueFrame(c14, "stronger", 990, chapter.startFrame) - 45;
  const assetCue = cueFrame(c14, "asset", 193, chapter.startFrame);
  const dividendsCue = cueFrame(c14, "dividends", 760, chapter.startFrame);

  const amplifierCue = cueFrame(c15, "amplifier", 260, chapter.startFrame);
  const messyCue = cueFrame(c15, "messy", 365, chapter.startFrame);
  const structuredCue = cueFrame(c15, "structured", 634, chapter.startFrame);

  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end, { keepAtEnd: true });

  const budgetsProgress = progressBetween(frame, budgetsCue, budgetsCue + 40);
  const ledgerX = interpolate(budgetsProgress, [0, 1], [410, 0]);
  const prismGlow = frame >= amplifierCue;
  const pulseScale = prismGlow ? 1 + Math.sin(frame * 0.06) * 0.012 : 1;

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="thud-low" from={rentCue} volume={0.3} />
      <Sfx name="slide" from={budgetsCue} volume={0.26} />
      <Sfx name="pop-in" from={resolutionCue} volume={0.28} />
      <Sfx name="chime-positive" from={strongerCue} volume={0.28} />
      <Sfx name="scale-up" from={amplifierCue} volume={0.28} />
      <Sfx name="error-buzz" from={messyCue} volume={0.28} />
      <Sfx name="chime-positive" from={structuredCue} volume={0.28} />

      {/* ---- P14 Rent ledger ---- */}
      <SceneBeat window={w14}>
        <div style={{ display: "grid", gridTemplateColumns: "1.25fr 1fr", gap: 28, alignItems: "start" }}>
          <div style={{ transform: `translateX(${ledgerX}px)` }}>
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 20 }}>
              <div style={{ position: "relative" }}>
                <Card tone="amber" padding={24} style={{ height: 300 }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentWarm }}>THE MYTH</div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, marginTop: 16, lineHeight: 1.25 }}>10,000 generated lines = free asset</div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 12 }}>Ship it and move on.</div>
                </Card>
                <div style={{ position: "absolute", left: "4%", right: "4%", top: "46%", height: 6, borderRadius: 999, backgroundColor: TOKENS.colors.accentWarm, transform: `rotate(-4deg) scaleX(${progressBetween(frame, assetCue, assetCue + 24)})`, transformOrigin: "left center" }} />
              </div>
              <Card tone="rose" glow padding={24} style={{ height: 300 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentRose }}>THE REALITY</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, marginTop: 16, lineHeight: 1.25 }}>10,000 lines = multi-year maintenance rent</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 12 }}>Bills arrive every single year.</div>
              </Card>
            </div>
            <div style={{ display: "flex", gap: 14, marginTop: 18 }}>
              {["DEBUGGING", "SECURITY PATCHING", "COGNITIVE LOAD"].map((chip, i) => (
                <div key={chip} style={slideUpStyle(frame, fps, rentCue + i * 12, 16)}>
                  <Pill tone="rose" size="md">{chip} · FOREVER</Pill>
                </div>
              ))}
            </div>
            <div style={{ marginTop: 16, ...slideUpStyle(frame, fps, budgetsCue, 16) }}>
              <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>Most tech budgets already go to keeping existing systems running.</span>
            </div>
          </div>

          <div style={slideUpStyle(frame, fps, budgetsCue, 20)}>
            <Card tone="emerald" glow padding={26}>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentEmerald }}>SIG 2026 BENCHMARK · 30,000+ SYSTEMS</div>
              <div style={{ ...slideUpStyle(frame, fps, dividendsCue, 14), marginTop: 10, fontSize: 19, color: TOKENS.colors.textSecondary }}>Maintainability pays real dividends.</div>
              <div style={{ display: "flex", flexDirection: "column", gap: 18, marginTop: 20 }}>
                <div style={slideUpStyle(frame, fps, resolutionCue, 18)}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 56, fontWeight: 900, color: TOKENS.colors.accentEmerald }}>−30%</div>
                  <div style={{ fontSize: 21, fontWeight: 600 }}>Issue-resolution time</div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>with strong architecture</div>
                </div>
                <div style={{ height: 1, backgroundColor: "rgba(255,255,255,0.12)" }} />
                <div style={slideUpStyle(frame, fps, strongerCue, 18)}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 56, fontWeight: 900, color: TOKENS.colors.accentEmerald }}>+72%</div>
                  <div style={{ fontSize: 21, fontWeight: 600 }}>Stronger security compliance</div>
                  <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>with low code debt</div>
                </div>
              </div>
            </Card>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P15 Amplifier ---- */}
      <SceneBeat window={w15}>
        <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
          <SectionTitle title="AI Is a Structural Amplifier" tone="cyan" style={{ marginBottom: 0 }} />
          <div style={{ display: "grid", gridTemplateColumns: "620px 1fr", gap: 36, alignItems: "center" }}>
            <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 26, transform: `translateX(${interpolate(progressBetween(frame, messyCue - 24, messyCue + 26), [0, 1], [300, 0])}px)` }}>
              <div style={{ transform: `scale(${pulseScale})`, width: 260, height: 260, transformOrigin: "center center" }}>
                <div style={{ width: 260, height: 260, transform: "rotate(45deg)", borderRadius: 36, border: `3px solid ${TOKENS.colors.accent}`, backgroundColor: TOKENS.colors.surfaceElevated, boxShadow: prismGlow ? `0 0 54px ${TOKENS.colors.accentGlow}` : "0 16px 36px rgba(0,0,0,0.35)", display: "flex", alignItems: "center", justifyContent: "center" }}>
                  <div style={{ transform: "rotate(-45deg)", textAlign: "center", padding: 10, width: 200 }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, lineHeight: 1.15 }}>Autonomous Coding Agents</div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accent, marginTop: 8 }}>AMPLIFIER</div>
                  </div>
                </div>
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, textAlign: "center", maxWidth: 520 }}>
                It invents no discipline — and destroys none. It amplifies what is already there.
              </div>
              <svg width={560} height={250} viewBox="0 0 560 250" style={{ overflow: "visible" }}>
                <SvgPathDraw d="M 270 20 C 380 60, 460 90, 540 105" progress={progressBetween(frame, messyCue, messyCue + 36)} tone="rose" strokeWidth={5} />
                <SvgPathDraw d="M 270 120 C 380 110, 460 130, 540 140" progress={progressBetween(frame, structuredCue, structuredCue + 36)} tone="emerald" strokeWidth={5} />
                <SvgPathDraw d="M 30 70 C 120 78, 190 96, 268 118" progress={progressBetween(frame, amplifierCue, amplifierCue + 30)} tone="cyan" strokeWidth={5} />
              </svg>
            </div>
            <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
              <div style={slideUpStyle(frame, fps, structuredCue, 22)}>
                <Card tone="emerald" glow padding={28} style={{ height: 250 }}>
                  <Pill tone="emerald" size="sm">WELL-STRUCTURED REPO ↑</Pill>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, marginTop: 16 }}>Automated contracts + tripwires + TDD</div>
                  <div style={{ fontSize: 22, color: TOKENS.colors.accentEmerald, fontWeight: 700, marginTop: 10 }}>→ compounding delivery leverage, month after month</div>
                </Card>
              </div>
              <div style={slideUpStyle(frame, fps, messyCue, 22)}>
                <Card tone="rose" padding={28} style={{ height: 250 }}>
                  <Pill tone="rose" size="sm">MESSY REPO ↓</Pill>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, marginTop: 16 }}>Weak boundaries, tangled duplicates</div>
                  <div style={{ fontSize: 22, color: TOKENS.colors.accentRose, fontWeight: 700, marginTop: 10 }}>→ compounding debt + context rot + 2× risk</div>
                </Card>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
