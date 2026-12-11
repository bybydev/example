import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const Ring: React.FC<{ size: number; color: string; glow: string; label: string; sub: string; topLabel?: boolean }> = ({ size, color, glow, label, sub, topLabel }) => (
  <div
    style={{
      position: "absolute",
      left: "50%",
      top: "50%",
      width: size,
      height: size,
      transform: "translate(-50%, -50%)",
      borderRadius: "50%",
      border: `3px solid ${color}`,
      boxShadow: `0 0 36px ${glow}`,
      backgroundColor: "rgba(28,40,66,0.35)",
    }}
  >
    <div style={{ position: "absolute", top: topLabel ? 14 : undefined, bottom: topLabel ? undefined : 12, left: 0, right: 0, textAlign: "center" }}>
      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, color }}>{label}</div>
      <div style={{ fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 2 }}>{sub}</div>
    </div>
  </div>
);

export const FromPromptsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const c2 = clips[0];
  const c3 = clips[1];
  const b2 = clipRange(c2, chapter.startFrame, 0, chapter.durationInFrames);
  const b3 = clipRange(c3, chapter.startFrame, b2.end, chapter.durationInFrames);
  const d2 = c2?.durationInFrames ?? 300;
  const d3 = c3?.durationInFrames ?? 300;

  const requestCue = cueFrame(c2, "request", Math.round(d2 * 0.22), chapter.startFrame);
  const windowCue = cueFrame(c2, "window", Math.round(d2 * 0.42), chapter.startFrame);
  const loopsCue = cueFrame(c2, "loops", Math.round(d2 * 0.68), chapter.startFrame);
  const horseCue = cueFrame(c2, "horsepower", Math.round(d2 * 0.88), chapter.startFrame);

  const innerCue = cueFrame(c3, "inner", Math.round(d3 * 0.22), chapter.startFrame);
  const repoCue = cueFrame(c3, "repository", Math.round(d3 * 0.44), chapter.startFrame);
  const lintersCue = cueFrame(c3, "linters", Math.round(d3 * 0.62), chapter.startFrame);
  const steerCue = cueFrame(c3, "steer", Math.round(d3 * 0.82), chapter.startFrame);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end, { keepAtEnd: true });
  const horseP = progressBetween(frame, horseCue, horseCue + 36);
  const ringScale = interpolate(horseP, [0, 1], [1, 0.78]);
  const ringY = interpolate(horseP, [0, 1], [0, -70]);

  const chips = ["Repo Map", "Custom Linters", "Pre-Commit Hooks", "Test Sandboxes", "Evaluators"];

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={requestCue} volume={0.28} />
      <Sfx name="scale-up" from={windowCue} durationInFrames={40} volume={0.26} />
      <Sfx name="power-up" from={loopsCue} durationInFrames={45} volume={0.22} />
      <Sfx name="magnetic-snap" from={horseCue} volume={0.28} />
      <Sfx name="pop-in" from={innerCue} volume={0.28} />
      <Sfx name="scale-up" from={repoCue} durationInFrames={40} volume={0.26} />
      <Sfx name="data-blip" from={lintersCue} volume={0.26} />
      <Sfx name="data-blip" from={lintersCue + 8} volume={0.22} />
      <Sfx name="chime-positive" from={steerCue} durationInFrames={36} volume={0.26} />

      {/* Paragraph 2 — spacious thesis, 3-ring nesting */}
      <SceneBeat window={w2}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "flex-start", height: "100%", paddingTop: 10 }}>
          <SectionTitle title="From Prompting to Harness Engineering" tone="cyan" align="center" style={{ marginBottom: 8 }} />
          <div style={{ position: "relative", width: 760, height: 640, transform: `translateY(${ringY}px) scale(${ringScale})`, transformOrigin: "center center" }}>
            {frame >= requestCue ? (
              <Ring size={300} color={TONE_STYLES.amber.main} glow={TONE_STYLES.amber.glow} label="1 · Prompt Engineering" sub="Wording Instructions" />
            ) : null}
            {frame >= windowCue ? (
              <Ring size={500} color={TONE_STYLES.cyan.main} glow={TONE_STYLES.cyan.glow} label="2 · Context Engineering" sub="Curating Active Window" />
            ) : null}
            {frame >= loopsCue ? (
              <Ring size={720} color={TONE_STYLES.emerald.main} glow={TONE_STYLES.emerald.glow} label="3 · Harness Engineering" sub="Tools · Sandboxes · Hooks · Loops" />
            ) : null}
            {frame < requestCue ? (
              <div style={{ position: "absolute", left: "50%", top: "50%", transform: `translate(-50%,-50%) scale(${1 + 0.03 * Math.sin(frame * 0.09)})`, textAlign: "center" }}>
                <Pill tone="amber">THREE LAYERS</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, marginTop: 16 }}>Prompt → Context → Harness</div>
              </div>
            ) : null}
          </div>
          {frame >= horseCue ? (
            <div style={slideUpStyle(frame, fps, horseCue, 22)}>
              <div style={{ backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "16px 34px", boxShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`, fontFamily: TOKENS.fonts.mono, fontSize: 26, fontWeight: 800, color: TONE_STYLES.emerald.main, whiteSpace: "nowrap" }}>
                Agent = Model + Harness · Horsepower + Steering
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* Paragraph 3 — concentric inner/outer, full-canvas */}
      <SceneBeat window={w3}>
        <div style={{ position: "relative", height: 900, width: "100%" }}>
          <div style={{ position: "absolute", top: 6, left: 40, fontFamily: TOKENS.fonts.mono, fontSize: 17, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>
            BIRGITTA BÖCKELER · MARTINFOWLER.COM · APR 2026
          </div>
          {/* Outer harness rounded-rect ring */}
          {frame >= repoCue ? (
            <div style={{ ...slideUpStyle(frame, fps, repoCue, 30), position: "absolute", left: 110, right: 110, top: 90, height: 720, borderRadius: 48, border: `3px solid ${TOKENS.colors.accent}`, boxShadow: `0 0 48px ${TOKENS.colors.accentGlow}`, backgroundColor: "rgba(56,189,248,0.05)" }}>
              <div style={{ position: "absolute", top: 18, left: 0, right: 0, textAlign: "center", fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.accent }}>
                Outer Harness — Your Repo · Your Leverage
              </div>
            </div>
          ) : null}
          {/* Dashed structural scaffold before the Inner Harness mounts (no label = no spoiler) */}
          {frame < innerCue ? (
            <div style={{ position: "absolute", left: 330, right: 330, top: 220, height: 380, borderRadius: 36, border: "2.5px dashed rgba(255,255,255,0.30)", opacity: 0.55 + 0.3 * Math.sin(frame * 0.08) }} />
          ) : null}
          {/* Inner harness */}
          {frame >= innerCue ? (
            <div style={{ ...slideUpStyle(frame, fps, innerCue, 26), position: "absolute", left: 330, right: 330, top: 220, height: 380, borderRadius: 36, border: `2.5px solid ${TONE_STYLES.cyan.border}`, backgroundColor: "rgba(28,40,66,0.75)" }}>
              <div style={{ position: "absolute", top: 16, left: 0, right: 0, textAlign: "center", fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                Inner Harness <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>(Vendor-Owned)</span>
              </div>
              <div style={{ position: "absolute", bottom: 44, left: 0, right: 0, textAlign: "center", fontSize: 19, color: TOKENS.colors.textSecondary }}>
                Core Loop · Tool Routing · Compaction
              </div>
            </div>
          ) : null}
          {/* Model core */}
          <div style={{ position: "absolute", left: "50%", top: 400, transform: "translateX(-50%)", width: 420, height: 150, borderRadius: 28, backgroundColor: TOKENS.colors.surfaceElevated, border: `3px solid ${TOKENS.colors.accent}`, boxShadow: `0 0 40px ${TOKENS.colors.accentGlow}`, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 6 }}>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, letterSpacing: "0.1em", color: TOKENS.colors.accent, fontWeight: 800 }}>MODEL CORE</span>
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>The Agent Engine</span>
          </div>
          {/* 5 chips docked on outer ring bottom */}
          {frame >= lintersCue ? (
            <div style={{ position: "absolute", left: 150, right: 150, bottom: 36, display: "flex", gap: 16, justifyContent: "center" }}>
              {chips.map((c, i) => (
                <div key={c} style={slideUpStyle(frame, fps, lintersCue + i * 8, 18)}>
                  <Pill tone="cyan" size="md">{c}</Pill>
                </div>
              ))}
            </div>
          ) : null}
          {/* OpenAI maxim */}
          {frame >= steerCue ? (
            <div style={{ ...slideUpStyle(frame, fps, steerCue, 20), position: "absolute", top: 110, right: 140 }}>
              <div style={{ backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 20, padding: "16px 24px", boxShadow: `0 0 34px ${TONE_STYLES.emerald.glow}`, textAlign: "center" }}>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary }}>“Humans steer. Agents execute.”</div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TONE_STYLES.emerald.main, marginTop: 6, letterSpacing: "0.08em" }}>OPENAI · 2026</div>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
