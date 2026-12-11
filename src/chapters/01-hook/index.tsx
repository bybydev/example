import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle } from "../../ui/motion";
import { AnimatedNumber, Card, Pill, SceneBeat } from "../../ui/primitives";
import { SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clip = clips[0];
  const beat = clipRange(clip, chapter.startFrame, 0, chapter.durationInFrames);
  const promiseCue = cueFrame(clip, "promise", 81, chapter.startFrame);
  const duplicationCue = cueFrame(clip, "duplication", 509, chapter.startFrame);
  const refactoringCue = cueFrame(clip, "refactoring", 583, chapter.startFrame);
  const compoundingCue = cueFrame(clip, "compounding", 1036, chapter.startFrame) - 24;
  const auditCue = cueFrame(clip, "audit", 271, chapter.startFrame);
  const linesCue = cueFrame(clip, "lines", 699, chapter.startFrame);
  const quietlyCue = cueFrame(clip, "quietly", 756, chapter.startFrame);

  const window = sceneWindow(frame, beat.start, beat.end, { fadeInFrames: 0, keepAtEnd: true });
  const heroScale = interpolate(frame, [beat.start, beat.start + 18], [0.985, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const dupProgress = progressBetween(frame, duplicationCue, duplicationCue + 38);
  const refProgress = progressBetween(frame, refactoringCue, refactoringCue + 38);
  const curveProgress = progressBetween(frame, compoundingCue, compoundingCue + 48);
  const refBarPct = interpolate(refProgress, [0, 1], [88, 26], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  return (
    <Stage chapterIndex="01" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={promiseCue} volume={0.3} />
      <Sfx name="glitch-short" from={duplicationCue} volume={0.3} />
      <Sfx name="scale-down" from={refactoringCue} volume={0.3} />
      <Sfx name="thud-low" from={compoundingCue} volume={0.32} />
      <SceneBeat window={window}>
        <div style={{ transform: `scale(${heroScale})`, display: "flex", flexDirection: "column", alignItems: "center", gap: 22 }}>
          <Card tone="cyan" glow padding={26} style={{ textAlign: "center", minWidth: 980 }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, letterSpacing: "0.14em", color: TOKENS.colors.accent }}>
              AUTONOMOUS CODING · 50× SPEED PROMISE
            </div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 52, fontWeight: 700, lineHeight: 1.08, marginTop: 10, color: TOKENS.colors.textPrimary }}>
              Ship software at <span style={{ color: TOKENS.colors.accent }}>fifty times</span> human speed?
            </div>
          </Card>

          {/* Rapid emerald feature-commit ticks (fixed-height track, no layout jump) */}
          <div style={{ height: 46, width: 1400, display: "flex", alignItems: "center", justifyContent: "center", gap: 10 }}>
            {Array.from({ length: 26 }).map((_, i) => {
              const on = frame >= promiseCue + i * 3;
              return (
                <div key={i} style={{ width: 30, height: 14, borderRadius: 999, backgroundColor: on ? TOKENS.colors.accentEmerald : "rgba(255,255,255,0.08)", boxShadow: on ? `0 0 12px ${TOKENS.colors.accentEmeraldGlow}` : "none", opacity: on ? Math.max(0.45, 0.72 + 0.28 * Math.sin(frame * 0.22 + i * 0.7)) : 0.5 }} />
              );
            })}
          </div>
          <div style={{ height: 30, display: "flex", alignItems: "center", justifyContent: "center", gap: 14 }}>
            <div style={slideUpStyle(frame, fps, promiseCue, 14)}><Pill tone="emerald" size="sm">FEATURE COMMITS · FLEETS OF AGENTS LIVE</Pill></div>
            <div style={slideUpStyle(frame, fps, auditCue, 14)}><Pill tone="cyan" size="sm">AUDITED: 623M REAL CODE CHANGES</Pill></div>
          </div>

          {/* Split ledger */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 28, width: 1460 }}>
            <div style={slideUpStyle(frame, fps, duplicationCue, 26)}>
              <Card tone="rose" glow={frame >= duplicationCue} padding={28}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentRose }}>DUPLICATED BLOCKS</span>
                  <AnimatedNumber from={0} to={81} progress={dupProgress} prefix="+" suffix="%" tone="rose" size={64} />
                </div>
                <div style={{ height: 24, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", overflow: "hidden", marginTop: 16 }}>
                  <div style={{ width: `${dupProgress * 92}%`, height: "100%", backgroundColor: TOKENS.colors.accentRose, borderRadius: 999 }} />
                </div>
                <div style={{ marginTop: 12, fontSize: 19, color: TOKENS.colors.textSecondary }}>GitClear 2026 · 623M changes audited</div>
                <div style={{ marginTop: 6, fontSize: 18, color: TOKENS.colors.accentRose, opacity: progressBetween(frame, linesCue, linesCue + 16) }}>fresh lines added effortlessly</div>
              </Card>
            </div>
            <div style={slideUpStyle(frame, fps, refactoringCue, 26)}>
              <Card tone="amber" padding={28}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentWarm }}>REFACTORING</span>
                  <AnimatedNumber from={0} to={70} progress={refProgress} prefix="−" suffix="%" tone="amber" size={64} />
                </div>
                <div style={{ height: 24, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", overflow: "hidden", marginTop: 16 }}>
                  <div style={{ width: `${refBarPct}%`, height: "100%", backgroundColor: TOKENS.colors.accentWarm, borderRadius: 999 }} />
                </div>
                <div style={{ marginTop: 12, fontSize: 19, color: TOKENS.colors.textSecondary }}>Deliberate refactoring collapses industry-wide</div>
                <div style={{ marginTop: 6, fontSize: 18, color: TOKENS.colors.accentWarm, opacity: progressBetween(frame, quietlyCue, quietlyCue + 16) }}>healthy repos quietly become write-only</div>
              </Card>
            </div>
          </div>

          {/* Compounding hidden-tax curve */}
          <div style={{ width: 1460, ...slideUpStyle(frame, fps, compoundingCue, 20) }}><div style={{ height: 196, position: "relative" }}>
            <div style={{ position: "absolute", inset: 0, backgroundColor: TOKENS.colors.surface, border: `1.5px solid ${TONE_STYLES.rose.border}`, borderRadius: 22, boxShadow: frame >= compoundingCue ? `0 0 36px ${TOKENS.colors.accentRoseGlow}` : "0 14px 32px rgba(0,0,0,0.3)" }} />
            <svg width={1460} height={196} viewBox="0 0 1460 196" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
              <SvgPathDraw d="M 40 172 C 420 168, 760 150, 1040 104 S 1380 44, 1420 26" progress={curveProgress} tone="rose" strokeWidth={6} />
              <SvgPathDraw d="M 40 172 C 420 168, 760 150, 1040 104 S 1380 44, 1420 26" progress={curveProgress} tone="rose" strokeWidth={16} opacity={0.14} />
            </svg>
            <div style={{ position: "absolute", left: 34, top: 24, ...slideUpStyle(frame, fps, compoundingCue + 8, 16) }}>
              <Pill tone="rose" size="md">WRITE-ONLY CODEBASE · HIDDEN TAX ACCUMULATING</Pill>
            </div>
            <div style={{ position: "absolute", right: 34, bottom: 20, fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
              every future feature: slower · costlier · harder
            </div>
          </div></div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
