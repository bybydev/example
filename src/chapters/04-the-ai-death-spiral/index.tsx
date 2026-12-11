import React from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Card, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const DeathSpiralChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const c8 = clips[0];
  const c9 = clips[1];
  const b8 = clipRange(c8, chapter.startFrame, 0, chapter.durationInFrames);
  const b9 = clipRange(c9, chapter.startFrame, 0, chapter.durationInFrames);

  const rewriteCue = cueFrame(c8, "rewrite", 176, chapter.startFrame);
  const bluntlyCue = cueFrame(c8, "bluntly", 420, chapter.startFrame);
  const structuredCue = cueFrame(c8, "structured", 516, chapter.startFrame);
  const boundariesCue = cueFrame(c8, "boundaries", 700, chapter.startFrame);
  const contextCue = cueFrame(c8, "context", 820, chapter.startFrame, 0);
  const noisierCue = cueFrame(c8, "noisier", 959, chapter.startFrame);
  const limitsCue = cueFrame(c8, "limits", 1078, chapter.startFrame) - 42;

  const spiralCue = cueFrame(c9, "spiral", 149, chapter.startFrame);
  const imitateCue = cueFrame(c9, "imitate", 424, chapter.startFrame);
  const draggingCue = cueFrame(c9, "dragging", 682, chapter.startFrame);
  const sabotagesCue = cueFrame(c9, "sabotages", 906, chapter.startFrame) - 18;
  const templateCue = cueFrame(c9, "template", 376, chapter.startFrame);

  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end, { keepAtEnd: true });

  const strike = progressBetween(frame, rewriteCue, rewriteCue + 20);
  const bubbleLift = progressBetween(frame, rewriteCue, rewriteCue + 55);
  const curveProgress = progressBetween(frame, noisierCue - 55, limitsCue + 26);
  const packetP = frame >= draggingCue ? pulse(frame, draggingCue, 55) : 0;

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="rose">
      <Sfx name="toggle-off" from={rewriteCue} volume={0.28} />
      <Sfx name="slide" from={structuredCue} volume={0.26} />
      <Sfx name="marker-draw" from={Math.max(structuredCue + 40, noisierCue - 55)} volume={0.26} />
      <Sfx name="ping-radar" from={limitsCue} volume={0.28} />
      <Sfx name="scale-up" from={spiralCue} volume={0.28} />
      <Sfx name="pop-in" from={imitateCue} volume={0.28} />
      <Sfx name="error-buzz" from={draggingCue} volume={0.28} />
      <Sfx name="thud-low" from={sabotagesCue} volume={0.3} />

      {/* ---- P8 Rewrite myth ---- */}
      <SceneBeat window={w8}>
        <div style={{ display: "flex", flexDirection: "column", gap: 16, alignItems: "stretch" }}>
          <SectionTitle title='The "AI Will Rewrite It" Myth' tone="amber" style={{ marginBottom: 4 }} />
          <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
            <div style={{ transform: `translateY(${-bubbleLift * 26}px) scale(${1 - bubbleLift * 0.08})`, opacity: 1 - bubbleLift * 0.25, position: "relative" }}>
              <Card tone="amber" padding={20} style={{ textAlign: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                  “Why care about clean code if AI can rewrite it?”
                </span>
              </Card>
              <div style={{ position: "absolute", left: "6%", right: "6%", top: "52%", height: 5, borderRadius: 999, backgroundColor: TOKENS.colors.accentRose, transform: `scaleX(${strike})`, transformOrigin: "left center" }} />
            </div>
            <div style={{ height: 40 }}>
              <div style={slideUpStyle(frame, fps, bluntlyCue, 14)}>
                <Pill tone="emerald" size="md">SIG 2026: AI WORKS BEST IN WELL-STRUCTURED CODE</Pill>
              </div>
            </div>
          </div>

          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 26 }}>
            <div style={slideUpStyle(frame, fps, structuredCue, 22)}>
              <Card tone="emerald" glow padding={24} style={{ height: 252 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>CLEAN MODULAR REPO</div>
                <div style={{ display: "grid", gridTemplateColumns: "repeat(3,1fr)", gap: 12, marginTop: 16 }}>
                  {["domain", "ports", "adapters", "shared", "core", "api"].map((m) => (
                    <div key={m} style={{ height: 44, borderRadius: 10, border: `1.5px solid ${TONE_STYLES.emerald.border}`, backgroundColor: TONE_STYLES.emerald.bg, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>{m}</div>
                  ))}
                </div>
                <div style={{ marginTop: 14, opacity: frame >= boundariesCue ? 1 : 0, fontSize: 18, color: TOKENS.colors.textSecondary }}>Clear boundaries · consistent naming · clean context</div>
                <div style={{ marginTop: 10 }}><Pill tone="emerald" size="sm">HIGH AGENT ACCURACY</Pill></div>
              </Card>
            </div>
            <div style={slideUpStyle(frame, fps, structuredCue + 12, 22)}>
              <Card tone="rose" glow padding={24} style={{ height: 252 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentRose }}>TANGLED DUPLICATED REPO</div>
                <div style={{ display: "flex", flexDirection: "column", gap: 9, marginTop: 16 }}>
                  {["copy of pricing…", "copy of pricing…", "copy of pricing…", "dead v1 + v2 + wrapper"].map((m) => (
                    <div key={m} style={{ height: 36, borderRadius: 8, border: `1.5px dashed ${TONE_STYLES.rose.border}`, backgroundColor: TONE_STYLES.rose.bg, display: "flex", alignItems: "center", padding: "0 14px", fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.accentRose }}>{m}</div>
                  ))}
                </div>
                <div style={{ marginTop: 10, opacity: frame >= contextCue ? 1 : 0, fontSize: 18, color: TOKENS.colors.textSecondary }}>Bloated, noisy context floods the window</div>
                <div style={{ marginTop: 8 }}><Pill tone="rose" size="sm">DEGRADED AGENT ACCURACY</Pill></div>
              </Card>
            </div>
          </div>

          <div style={{ position: "relative", height: 218 }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, letterSpacing: "0.08em", color: TOKENS.colors.accentRose }}>CHROMA CONTEXT ROT · 18 FRONTIER MODELS</div>
            <svg width={1680} height={150} viewBox="0 0 1680 150" style={{ overflow: "visible", marginTop: 4 }}>
              <line x1={60} y1={10} x2={60} y2={130} stroke="rgba(255,255,255,0.18)" strokeWidth={2} />
              <line x1={60} y1={130} x2={1620} y2={130} stroke="rgba(255,255,255,0.18)" strokeWidth={2} />
              <SvgPathDraw d="M 70 26 C 500 34, 900 62, 1240 96 S 1560 122, 1610 126" progress={curveProgress} tone="rose" strokeWidth={6} />
              <line x1={1240} y1={20} x2={1240} y2={130} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} strokeDasharray="7 6" opacity={frame >= limitsCue ? 1 : 0} />
            </svg>
            <div style={{ position: "absolute", right: 60, top: 30 }}>
              <div style={slideUpStyle(frame, fps, limitsCue + 6, 14)}>
                <Pill tone="rose" size="md">ACCURACY FAILS LONG BEFORE CONTEXT LIMITS</Pill>
              </div>
            </div>
            <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary }}>Reasoning accuracy vs. input length &amp; noise</div>
          </div>
        </div>
      </SceneBeat>

      {/* ---- P9 Degradation loop ---- */}
      <SceneBeat window={w9}>
        <div style={{ position: "relative", width: 1680, height: 800, margin: "0 auto" }}>
          <svg width={1680} height={800} viewBox="0 0 1680 800" style={{ position: "absolute", inset: 0, overflow: "visible" }}>
            <SvgPathDraw d="M 90 60 L 1590 60 L 1590 740 L 90 740 Z" progress={progressBetween(frame, spiralCue, spiralCue + 55)} tone="rose" strokeWidth={3} opacity={0.45} />
            <SvgPathDraw d="M 620 150 L 1060 150" progress={progressBetween(frame, imitateCue, imitateCue + 30)} tone="cyan" strokeWidth={6} />
            <SvgPathDraw d="M 1330 245 L 1330 555" progress={progressBetween(frame, imitateCue + 24, imitateCue + 54)} tone="rose" strokeWidth={6} />
            <SvgPathDraw d="M 1060 590 L 620 590" progress={progressBetween(frame, draggingCue, draggingCue + 30)} tone="rose" strokeWidth={6} />
            <SvgPathDraw d="M 350 555 L 350 245" progress={progressBetween(frame, draggingCue + 24, draggingCue + 54)} tone="rose" strokeWidth={6} />
            {frame >= imitateCue + 54 ? <SvgPacket x1={620} y1={150} x2={1060} y2={150} progress={pulse(frame, imitateCue + 54, 70)} tone="cyan" radius={9} /> : null}
            {frame >= imitateCue + 68 ? <SvgPacket x1={1330} y1={245} x2={1330} y2={555} progress={pulse(frame, imitateCue + 68, 70)} tone="rose" radius={9} /> : null}
            {frame >= draggingCue ? <SvgPacket x1={350} y1={555} x2={350} y2={245} progress={packetP} tone="rose" radius={10} /> : null}
            {frame >= draggingCue ? <SvgPacket x1={1060} y1={590} x2={620} y2={590} progress={pulse(frame, draggingCue + 14, 55)} tone="rose" radius={10} /> : null}
          </svg>

          <div style={{ position: "absolute", left: 40, top: 60, width: 580 }}>
            <div style={slideUpStyle(frame, fps, b9.start + 8, 20)}>
              <Card tone="amber" padding={24} style={{ height: 185 }}>
                <Pill tone="amber" size="sm">STEP 1 · TODAY</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>Sloppy shortcut merged</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>Duplicated, poorly bounded code ships.</div>
              </Card>
            </div>
          </div>
          <div style={{ position: "absolute", right: 40, top: 60, width: 580 }}>
            <div style={slideUpStyle(frame, fps, imitateCue, 20)}>
              <Card tone="cyan" padding={24} style={{ height: 185 }}>
                <Pill tone="cyan" size="sm">STEP 2 · TOMORROW</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>Agent reads repo as template</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>It imitates the patterns closest to the edit.</div>
              </Card>
            </div>
          </div>
          <div style={{ position: "absolute", right: 40, bottom: 60, width: 580 }}>
            <div style={slideUpStyle(frame, fps, imitateCue + 24, 20)}>
              <Card tone="rose" padding={24} style={{ height: 185 }}>
                <Pill tone="rose" size="sm">STEP 3 · COPIED ×5</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>Bad pattern, five new services</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>Confused retrieval, bloated context.</div>
              </Card>
            </div>
          </div>
          <div style={{ position: "absolute", left: 40, bottom: 60, width: 580 }}>
            <div style={slideUpStyle(frame, fps, draggingCue, 20)}>
              <Card tone="rose" glow padding={24} style={{ height: 185 }}>
                <Pill tone="rose" size="sm">STEP 4 · EVERY RUN PAYS</Pill>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, marginTop: 12 }}>Higher token burn, worse edits</div>
                <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>The loop closes — and accelerates.</div>
              </Card>
            </div>
          </div>

          <div style={{ position: "absolute", left: "50%", top: "50%", transform: "translate(-50%, -50%)" }}>
            <div style={{ opacity: slideUpStyle(frame, fps, templateCue, 16).opacity * (frame < sabotagesCue ? 1 : 0), transform: slideUpStyle(frame, fps, templateCue, 16).transform }}>
              <Pill tone="cyan" size="md">REPO FILES = THE AGENT'S REFERENCE TEMPLATE</Pill>
            </div>
          </div>
          <div style={{ position: "absolute", left: "50%", top: "50%", transform: "translate(-50%, -50%)" }}>
            <div style={slideUpStyle(frame, fps, sabotagesCue, 20)}>
              <Card tone="rose" glow padding={22} style={{ textAlign: "center", width: 520 }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.1em", color: TOKENS.colors.accentRose }}>THE HIDDEN TAX</div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, marginTop: 8 }}>Debt sabotages machine speed</div>
              </Card>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
