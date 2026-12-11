import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, CheckCircle2 } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS } from "../../theme/tokens";
import { NodeBox, SvgPathDraw } from "../../ui/diagrams";
import { clipRange, cueFrame, progressBetween, sceneWindow } from "../../ui/motion";
import { MeterBar, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

export const RealCeilingChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);

  // P16
  const comprehensionCue = cueFrame(clipA, "comprehension", 218, chapter.startFrame);
  const driftingCue = cueFrame(clipA, "drifting", 418, chapter.startFrame);
  const midnightCue = cueFrame(clipA, "midnight", 556, chapter.startFrame);
  const maintainabilityCue = cueFrame(clipA, "maintainability", 845, chapter.startFrame);
  // P17
  const bluntCue = cueFrame(clipB, "blunt", 164, chapter.startFrame);
  const upgradesCue = cueFrame(clipB, "upgrades", 364, chapter.startFrame);
  const ambiguousCue = cueFrame(clipB, "ambiguous", 791, chapter.startFrame);
  const thoughtfulCue = cueFrame(clipB, "thoughtful", 949, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const windowB = sceneWindow(frame, beatB.start, beatB.end, { keepAtEnd: true });

  const testsPercent = interpolate(progressBetween(frame, beatA.start + 14, beatA.start + 210), [0, 1], [0, 100]);
  const modelPercent = interpolate(progressBetween(frame, driftingCue, driftingCue + 130), [0, 1], [86, 27]);
  const metersX = glideX(frame, maintainabilityCue, maintainabilityCue + 44, -120);
  const metersScale = interpolate(progressBetween(frame, maintainabilityCue, maintainabilityCue + 44), [0, 1], [1, 0.85]);
  const questionY = interpolate(progressBetween(frame, bluntCue, bluntCue + 44), [0, 1], [0, -215]);
  const questionScale = interpolate(progressBetween(frame, bluntCue, bluntCue + 44), [0, 1], [1, 0.7]);

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="amber">
      <Sfx name="pop-in" from={comprehensionCue} volume={0.3} />
      <Sfx name="scale-down" from={driftingCue} volume={0.26} />
      <Sfx name="error-buzz" from={midnightCue} volume={0.28} />
      <Sfx name="slide" from={maintainabilityCue} volume={0.24} />
      <Sfx name="slide" from={bluntCue} volume={0.24} />
      <Sfx name="chime-positive" from={upgradesCue} volume={0.28} />
      <Sfx name="pop-in" from={ambiguousCue} volume={0.3} />
      <Sfx name="marker-draw" from={thoughtfulCue} volume={0.26} />

      {/* ---------- P16: comprehension debt (spacious thesis) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="THE HIDDEN COST OF LIGHTS-OFF ENGINEERING"
              title="The Hidden Cost: Comprehension Debt"
              tone="amber"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              position: "absolute",
              left: 190,
              top: 190,
              width: 980,
              transform: `translateX(${metersX}px) scale(${metersScale})`,
              transformOrigin: "left top",
              display: "flex",
              flexDirection: "column",
              gap: 30,
            }}
          >
            {frame >= comprehensionCue ? (
              <Reveal frame={frame} fps={fps} start={comprehensionCue} distance={14}>
                <Tag tone="rose" size={23}>
                  COMPREHENSION DEBT — ADDY OSMANI
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 52 }} />
            )}
            <MeterBar label="Tests passing" percent={testsPercent} tone="emerald" height={32} />
            <div style={{ position: "relative" }}>
              <MeterBar label="Team mental model" percent={modelPercent} tone="amber" height={32} />
              {frame >= midnightCue ? (
                <Reveal frame={frame} fps={fps} start={midnightCue} distance={12} style={{ position: "absolute", right: 0, top: -64 }}>
                  <Tag tone="rose" size={20}>
                    ⚠ 02:14 AM · prod incident — nobody knows why
                  </Tag>
                </Reveal>
              ) : null}
            </div>
            {frame >= driftingCue ? (
              <Reveal frame={frame} fps={fps} start={driftingCue} distance={12}>
                <Tag tone="rose" size={20}>
                  <Bot size={20} /> lines shipped ↑ · human understanding ↓
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 48 }} />
            )}
          </div>

          {frame >= maintainabilityCue ? (
            <div style={{ position: "absolute", left: 1030, top: 190, width: 600, display: "flex", flexDirection: "column", gap: 22 }}>
              <Reveal frame={frame} fps={fps} start={maintainabilityCue} distance={20}>
                <NodeBox
                  tag="DEX HORTHY · HUMANLAYER"
                  title="“Returned to reading code”"
                  subtitle="green suites missed deeper maintainability flaws"
                  tone="amber"
                  style={{ height: 170 }}
                />
              </Reveal>
              <Reveal frame={frame} fps={fps} start={maintainabilityCue + 30} distance={20}>
                <NodeBox
                  tag="SONAR 2026 SURVEY"
                  title="96% don’t fully trust it"
                  subtitle="developers who doubt AI code is functionally correct"
                  tone="rose"
                  style={{ height: 170 }}
                />
              </Reveal>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P17: the testability rule / decision matrix (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          {/* hero question glides to top anchor on "blunt" */}
          <div
            style={{
              position: "absolute",
              left: 190,
              top: 300,
              width: 1300,
              textAlign: "center",
              transform: `translateY(${questionY}px) scale(${questionScale})`,
              transformOrigin: "center top",
              fontFamily: TOKENS.fonts.display,
              fontSize: 62,
              fontWeight: 800,
              lineHeight: 1.25,
              color: TOKENS.colors.accent,
            }}
          >
            “Can an automated check prove this change is right?”
          </div>

          {frame >= bluntCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={bluntCue}
              distance={22}
              style={{ position: "absolute", left: 310, top: 250, width: 1060, height: 560 }}
            >
              <div style={{ position: "relative", width: "100%", height: "100%" }}>
                {/* 2x2 grid */}
                <div
                  style={{
                    display: "grid",
                    gridTemplateColumns: "1fr 1fr",
                    gridTemplateRows: "1fr 1fr",
                    width: "100%",
                    height: "100%",
                    borderRadius: 20,
                    overflow: "hidden",
                    border: `2.5px solid ${TOKENS.colors.borderStrong}`,
                  }}
                >
                  {/* top-left: low certainty / high ambiguity */}
                  <div style={{ backgroundColor: "rgba(255,255,255,0.02)", borderRight: `1.5px solid ${TOKENS.colors.border}`, borderBottom: `1.5px solid ${TOKENS.colors.border}`, padding: "24px 26px" }}>
                    {frame >= ambiguousCue ? (
                      <Reveal frame={frame} fps={fps} start={ambiguousCue} distance={16}>
                        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                          <Tag tone="amber" size={20}>
                            L2–L3 · HUMAN-REVIEWED
                          </Tag>
                          {["Core product logic", "Auth & security flows", "Architecture bets"].map((item) => (
                            <span key={item} style={{ fontSize: 22, color: TOKENS.colors.textPrimary }}>
                              · {item}
                            </span>
                          ))}
                        </div>
                      </Reveal>
                    ) : null}
                  </div>
                  {/* top-right: high certainty / high ambiguity */}
                  <div style={{ backgroundColor: "rgba(255,255,255,0.02)", borderBottom: `1.5px solid ${TOKENS.colors.border}`, padding: "24px 26px" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textMuted }}>
                      specs exist, proof is fuzzy — pilot carefully
                    </span>
                  </div>
                  {/* bottom-left: low certainty / low ambiguity */}
                  <div style={{ backgroundColor: "rgba(255,255,255,0.02)", borderRight: `1.5px solid ${TOKENS.colors.border}`, padding: "24px 26px" }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textMuted }}>
                      low stakes — clarify the spec first
                    </span>
                  </div>
                  {/* bottom-right: high certainty / low ambiguity */}
                  <div style={{ backgroundColor: "rgba(255,255,255,0.02)", padding: "24px 26px" }}>
                    {frame >= upgradesCue ? (
                      <Reveal frame={frame} fps={fps} start={upgradesCue} distance={16}>
                        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                          <Tag tone="emerald" size={20}>
                            <CheckCircle2 size={20} /> L3–L4 ZONE
                          </Tag>
                          {["Dependency upgrades", "Schema migrations", "Flaky-test repairs"].map((item) => (
                            <span key={item} style={{ fontSize: 22, color: TOKENS.colors.textPrimary }}>
                              · {item}
                            </span>
                          ))}
                        </div>
                      </Reveal>
                    ) : null}
                  </div>
                </div>

                {/* diagonal decision boundary on "thoughtful" */}
                {frame >= thoughtfulCue ? (
                  <>
                    <svg width={1060} height={560} viewBox="0 0 1060 560" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
                      <SvgPathDraw
                        d="M 30 530 L 1030 30"
                        progress={progressBetween(frame, thoughtfulCue, thoughtfulCue + 60)}
                        tone="cyan"
                        strokeWidth={5}
                      />
                    </svg>
                    <Reveal frame={frame} fps={fps} start={thoughtfulCue + 26} style={{ position: "absolute", left: 330, top: 240 }}>
                      <Tag tone="cyan" size={21}>
                        match autonomy to verifiability
                      </Tag>
                    </Reveal>
                  </>
                ) : null}

                {/* axis labels */}
                <div
                  style={{
                    position: "absolute",
                    left: 0,
                    bottom: -42,
                    width: "100%",
                    textAlign: "center",
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 19,
                    color: TOKENS.colors.textMuted,
                  }}
                >
                  VERIFICATION CERTAINTY: LOW → HIGH
                </div>
                <div
                  style={{
                    position: "absolute",
                    left: -340,
                    top: 250,
                    width: 300,
                    textAlign: "center",
                    transform: "rotate(-90deg)",
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 19,
                    color: TOKENS.colors.textMuted,
                  }}
                >
                  AMBIGUITY: LOW → HIGH ↑
                </div>
              </div>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
