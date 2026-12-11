import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, CheckCircle2, Lock, User } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { clipRange, cueFrame, fadeIn, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { MeterBar, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

const CONTEXT_LINES: CodeLine[] = [
  { text: "AGENTS.md        architecture rules", tone: "emerald" },
  { text: "rules/           style + lint policy", tone: "cyan" },
  { text: "skills/          recurring review fixes", tone: "cyan" },
  { text: "review-notes.md  tribal knowledge → rules", tone: "amber", highlight: true },
];

export const Level2LoopsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const clipC = clips[2];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);
  const beatC = clipRange(clipC, chapter.startFrame, beatB.end, chapter.durationInFrames);

  // P7
  const payoffCue = cueFrame(clipA, "payoff", 148, chapter.startFrame);
  const replacesCue = cueFrame(clipA, "replaces", 216, chapter.startFrame);
  const lintWordCue = cueFrame(clipA, "linters", 701, chapter.startFrame);
  const typeWordCue = cueFrame(clipA, "type", 716, chapter.startFrame);
  const securityWordCue = cueFrame(clipA, "security", 737, chapter.startFrame);
  const targetedWordCue = cueFrame(clipA, "targeted", 771, chapter.startFrame);
  const feedsCue = cueFrame(clipA, "feeds", 869, chapter.startFrame);
  // P8
  const ephemeralCue = cueFrame(clipB, "ephemeral", 233, chapter.startFrame);
  const collideCue = cueFrame(clipB, "collide", 470, chapter.startFrame);
  const curatedCue = cueFrame(clipB, "curated", 792, chapter.startFrame);
  const tribalCue = cueFrame(clipB, "tribal", 1064, chapter.startFrame);
  // P9
  const deprecatedCue = cueFrame(clipC, "deprecated", 256, chapter.startFrame);
  const promotedCue = cueFrame(clipC, "promoted", 359, chapter.startFrame);
  const tradeoffsCue = cueFrame(clipC, "tradeoffs", 641, chapter.startFrame);
  const boundedCue = cueFrame(clipC, "bounded", 755, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const windowB = sceneWindow(frame, beatB.start, beatB.end);
  const windowC = sceneWindow(frame, beatC.start, beatC.end, { keepAtEnd: true });

  const bannerX = glideX(frame, replacesCue, replacesCue + 44, -470);
  const bannerY = interpolate(progressBetween(frame, replacesCue, replacesCue + 44), [0, 1], [0, -250]);
  const bannerScale = interpolate(progressBetween(frame, replacesCue, replacesCue + 44), [0, 1], [1, 0.78]);
  const checkCues = [lintWordCue, typeWordCue, securityWordCue, targetedWordCue];
  const checkLabels = ["Lint", "Types", "Security", "Unit tests"];

  const pillar1X = glideX(frame, curatedCue, curatedCue + 44, -440);
  const guardrailProgress = progressBetween(frame, tribalCue, tribalCue + 44);
  const splitProgress = progressBetween(frame, collideCue + 36, collideCue + 80);

  const commentShiftX = glideX(frame, promotedCue, promotedCue + 44, -220);
  const syntaxPercent = interpolate(
    progressBetween(frame, tradeoffsCue, tradeoffsCue + 70),
    [0, 1],
    [72, 24]
  );
  const designPercent = interpolate(
    progressBetween(frame, tradeoffsCue + 10, tradeoffsCue + 80),
    [0, 1],
    [28, 88]
  );

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="pop-in" from={payoffCue} volume={0.3} />
      <Sfx name="slide" from={replacesCue} volume={0.24} />
      <Sfx name="tick-digital" from={lintWordCue} volume={0.28} />
      <Sfx name="ping-radar" from={feedsCue} volume={0.26} />
      <Sfx name="pop-in" from={ephemeralCue} volume={0.3} />
      <Sfx name="error-buzz" from={collideCue} volume={0.28} />
      <Sfx name="slide" from={curatedCue} volume={0.24} />
      <Sfx name="magnetic-snap" from={tribalCue} volume={0.3} />
      <Sfx name="click-subtle" from={deprecatedCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={promotedCue} volume={0.3} />
      <Sfx name="scale-up" from={tradeoffsCue} volume={0.26} />
      <Sfx name="success-ding" from={boundedCue} volume={0.28} />

      {/* ---------- P7: gate -> loop (full-canvas) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          {/* transition banner: centered opening, glides up-left on "replaces" */}
          <div
            style={{
              position: "absolute",
              left: 490,
              top: 330,
              width: 700,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 20,
              transform: `translate(${bannerX}px, ${bannerY}px) scale(${bannerScale})`,
              transformOrigin: "left top",
            }}
          >
            <div
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 54,
                fontWeight: 800,
                letterSpacing: "0.04em",
                color: TOKENS.colors.accent,
              }}
            >
              LEVEL 1 <span style={{ color: TOKENS.colors.textMuted }}>→</span> LEVEL 2
            </div>
            {frame >= payoffCue ? (
              <Reveal frame={frame} fps={fps} start={payoffCue} distance={14}>
                <Tag tone="cyan" size={22}>
                  Hardest jump · highest ROI
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 48 }} />
            )}
          </div>

          {frame >= replacesCue ? (
            <>
              {/* LEFT: Level 1 validation gate */}
              <Reveal
                frame={frame}
                fps={fps}
                start={replacesCue}
                distance={24}
                style={{ position: "absolute", left: 30, top: 250, width: 790, height: 540 }}
              >
                <div
                  style={{
                    height: "100%",
                    borderRadius: 24,
                    border: `2.5px solid ${TONE_STYLES.amber.border}`,
                    backgroundColor: TOKENS.colors.surface,
                    padding: "28px 32px",
                    display: "flex",
                    flexDirection: "column",
                    gap: 18,
                  }}
                >
                  <Tag tone="amber" size={20}>
                    LEVEL 1 · VALIDATION GATE
                  </Tag>
                  <div style={{ display: "flex", alignItems: "center", gap: 16, marginTop: 6 }}>
                    <NodeBox title="Agent" subtitle="one branch, by hand" tone="amber" style={{ flex: 1, height: 130 }} />
                    <span style={{ fontSize: 38, color: TOKENS.colors.accentWarm }}>→</span>
                    <NodeBox title="Human gate" subtitle="at the end of the branch" tone="amber" style={{ flex: 1, height: 130 }} />
                  </div>
                  <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                    {["catches lint errors by hand", "hunts broken edge cases", "begs for missing coverage"].map((line) => (
                      <div
                        key={line}
                        style={{
                          display: "flex",
                          alignItems: "center",
                          gap: 12,
                          padding: "12px 18px",
                          borderRadius: 12,
                          backgroundColor: "rgba(245,158,11,0.08)",
                          border: `1.5px solid ${TOKENS.colors.border}`,
                          fontSize: 22,
                          color: TOKENS.colors.textSecondary,
                        }}
                      >
                        <User size={22} color={TOKENS.colors.accentWarm} /> {line}
                      </div>
                    ))}
                  </div>
                  <div style={{ marginTop: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textMuted }}>
                    linear chain · human is the safety net
                  </div>
                </div>
              </Reveal>

              {/* RIGHT: Level 2 verification loop */}
              <Reveal
                frame={frame}
                fps={fps}
                start={replacesCue + 26}
                distance={24}
                style={{ position: "absolute", left: 860, top: 250, width: 790, height: 540 }}
              >
                <div
                  style={{
                    height: "100%",
                    borderRadius: 24,
                    border: `2.5px solid ${TONE_STYLES.emerald.border}`,
                    backgroundColor: TOKENS.colors.surface,
                    padding: "28px 32px",
                    display: "flex",
                    flexDirection: "column",
                    gap: 16,
                  }}
                >
                  <Tag tone="emerald" size={20}>
                    LEVEL 2 · VERIFICATION LOOP
                  </Tag>
                  <svg width={726} height={250} viewBox="0 0 726 250" style={{ overflow: "visible" }}>
                    <rect x={10} y={86} width={180} height={92} rx={16} fill={TOKENS.colors.surfaceElevated} stroke={TOKENS.colors.accentEmerald} strokeWidth={2.5} />
                    <text x={100} y={140} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={27} fontWeight={700}>
                      Agent
                    </text>
                    <rect x={536} y={86} width={180} height={92} rx={16} fill={TOKENS.colors.surfaceElevated} stroke={TOKENS.colors.accent} strokeWidth={2.5} />
                    <text x={626} y={126} textAnchor="middle" fill={TOKENS.colors.textPrimary} fontFamily={TOKENS.fonts.display} fontSize={27} fontWeight={700}>
                      Checks
                    </text>
                    <text x={626} y={156} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={16}>
                      lint · types · tests
                    </text>
                    <SvgLink x1={196} y1={112} x2={530} y2={112} progress={1} tone="emerald" strokeWidth={4} arrow />
                    <SvgLink x1={530} y1={202} x2={196} y2={202} progress={1} tone="rose" strokeWidth={4} arrow />
                    <SvgPacket x1={200} y1={112} x2={526} y2={112} progress={pulse(frame, replacesCue + 40, 84)} tone="emerald" radius={9} />
                    <SvgPacket
                      x1={526}
                      y1={202}
                      x2={200}
                      y2={202}
                      progress={pulse(frame, replacesCue + 82, 84)}
                      tone="rose"
                      radius={9}
                      label={frame >= feedsCue ? "error trace → repairs itself" : undefined}
                    />
                    <text x={363} y={96} textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize={17}>
                      every edit, checked
                    </text>
                    <text x={363} y={232} textAnchor="middle" fill={TOKENS.colors.accentRose} fontFamily={TOKENS.fonts.mono} fontSize={17}>
                      failures feed straight back
                    </text>
                  </svg>
                  <div style={{ display: "flex", gap: 12 }}>
                    {checkLabels.map((label, i) => {
                      const active = frame >= checkCues[i];
                      const t = TONE_STYLES[active ? "emerald" : "neutral"];
                      return (
                        <span
                          key={label}
                          style={{
                            flex: 1,
                            textAlign: "center",
                            padding: "12px 8px",
                            borderRadius: 12,
                            backgroundColor: active ? t.bg : "rgba(255,255,255,0.03)",
                            border: `2px solid ${active ? t.main : TOKENS.colors.border}`,
                            color: active ? t.main : TOKENS.colors.textMuted,
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 19,
                            fontWeight: 700,
                          }}
                        >
                          {active ? "✓ " : ""}
                          {label}
                        </span>
                      );
                    })}
                  </div>
                  {frame >= feedsCue ? (
                    <Reveal frame={frame} fps={fps} start={feedsCue} distance={14} style={{ marginTop: "auto" }}>
                      <Tag tone="emerald" size={20}>
                        <CheckCircle2 size={20} /> clean result → human outcome review
                      </Tag>
                    </Reveal>
                  ) : (
                    <div style={{ marginTop: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textMuted }}>
                      reviewer sees outcomes, not syntax bugs
                    </div>
                  )}
                </div>
              </Reveal>
            </>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P8: sandboxes & shared context (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          {/* Pillar 1: ephemeral sandboxes */}
          <div
            style={{
              position: "absolute",
              left: 440,
              top: 200,
              width: 800,
              height: 480,
              transform: `translateX(${pillar1X}px)`,
            }}
          >
            <div
              style={{
                height: "100%",
                borderRadius: 24,
                border: `2.5px solid ${TONE_STYLES.cyan.border}`,
                backgroundColor: TOKENS.colors.surface,
                padding: "28px 32px",
                boxShadow: `0 0 36px ${TOKENS.colors.accentGlow}`,
                display: "flex",
                flexDirection: "column",
                gap: 16,
              }}
            >
              <Tag tone="cyan" size={21}>
                1 · EPHEMERAL SANDBOXES
              </Tag>
              {frame >= beatB.start + 8 ? (
                <Reveal frame={frame} fps={fps} start={beatB.start + 8} distance={18}>
                  <div
                    style={{
                      borderRadius: 16,
                      border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                      backgroundColor: TOKENS.colors.surfaceMuted,
                      padding: "16px 20px",
                      display: "flex",
                      alignItems: "center",
                      gap: 14,
                    }}
                  >
                    <Bot size={30} color={TOKENS.colors.accentWarm} />
                    <span style={{ fontSize: 23, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      3 agents · one laptop
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textMuted }}>
                      shared DB · shared ports · shared secrets
                    </span>
                  </div>
                </Reveal>
              ) : (
                <div style={{ height: 84 }} />
              )}

              {frame >= collideCue ? (
                <Reveal frame={frame} fps={fps} start={collideCue} distance={10}>
                  <Tag tone="rose" size={20}>
                    ✕ port conflicts · credential leaks · collisions
                  </Tag>
                </Reveal>
              ) : (
                <div style={{ height: 44 }} />
              )}

              {frame >= collideCue + 36 ? (
                <div style={{ display: "flex", gap: 14, marginTop: 4 }}>
                  {[0, 1, 2].map((i) => (
                    <Reveal
                      key={i}
                      frame={frame}
                      fps={fps}
                      start={collideCue + 36 + i * 20}
                      distance={18}
                      style={{ flex: 1 }}
                    >
                      <div
                        style={{
                          height: 150,
                          borderRadius: 16,
                          border: `2px solid ${TOKENS.colors.accent}`,
                          backgroundColor: "rgba(56,189,248,0.10)",
                          padding: "16px 18px",
                          display: "flex",
                          flexDirection: "column",
                          gap: 8,
                          opacity: interpolate(splitProgress, [0, 1], [1, 1]),
                        }}
                      >
                        <span style={{ display: "flex", alignItems: "center", gap: 8, fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accent }}>
                          <Lock size={19} /> sandbox {i + 1}
                        </span>
                        <span style={{ fontSize: 19, color: TOKENS.colors.textSecondary, lineHeight: 1.35 }}>
                          isolated branch · own DB · own ports
                        </span>
                      </div>
                    </Reveal>
                  ))}
                </div>
              ) : (
                <div style={{ height: 150 }} />
              )}
            </div>
          </div>

          {/* Pillar 2: versioned repo context on "curated" */}
          {frame >= curatedCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={curatedCue}
              distance={24}
              style={{ position: "absolute", left: 930, top: 200, width: 720, height: 480 }}
            >
              <div style={{ display: "flex", flexDirection: "column", gap: 16, height: "100%" }}>
                <Tag tone="emerald" size={21}>
                  2 · VERSIONED REPO CONTEXT
                </Tag>
                <CodePanel
                  title="repo instructions"
                  badge="IN GIT"
                  tone="emerald"
                  lines={CONTEXT_LINES}
                  revealProgress={1}
                  fontSize={20}
                />
                <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                  tribal knowledge becomes guardrails every agent obeys on every task
                </div>
              </div>
            </Reveal>
          ) : null}

          {/* guardrail links on "tribal" */}
          {frame >= tribalCue ? (
            <>
              <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
                {[300, 380, 460].map((y, i) => (
                  <SvgLink
                    key={y}
                    x1={922}
                    y1={y + 60}
                    x2={806}
                    y2={y + 150}
                    progress={guardrailProgress}
                    tone="emerald"
                    strokeWidth={3.5}
                    arrow
                  />
                ))}
              </svg>
              <Reveal frame={frame} fps={fps} start={tribalCue + 18} style={{ position: "absolute", left: 560, top: 700 }}>
                <Tag tone="emerald" size={20}>
                  <CheckCircle2 size={20} /> guardrails active in every sandbox
                </Tag>
              </Reveal>
            </>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P9: comments -> rules (spacious thesis) ---------- */}
      <SceneBeat window={windowC}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="LEVEL 2 COMPOUNDING"
              title="Compound Quality: Comments → Rules"
              tone="emerald"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              position: "absolute",
              left: 300,
              top: 180,
              width: 780,
              transform: `translateX(${commentShiftX}px)`,
            }}
          >
            <div style={{ position: "relative", height: 300 }}>
              {frame >= deprecatedCue ? (
                <>
                  {[2, 1].map((depth) => (
                    <div
                      key={depth}
                      style={{
                        position: "absolute",
                        left: depth * 14,
                        top: depth * 16,
                        width: 720,
                        height: 180,
                        borderRadius: 18,
                        backgroundColor: TOKENS.colors.surfaceMuted,
                        border: `2px solid ${TOKENS.colors.border}`,
                        transform: `rotate(${depth === 2 ? -2.5 : 1.8}deg)`,
                      }}
                    />
                  ))}
                  <Reveal frame={frame} fps={fps} start={deprecatedCue} distance={16} style={{ position: "absolute", left: 0, top: 0, width: 720 }}>
                    <div
                      style={{
                        height: 180,
                        borderRadius: 18,
                        backgroundColor: TOKENS.colors.surface,
                        border: `2.5px solid ${TOKENS.colors.accentWarm}`,
                        padding: "26px 30px",
                        display: "flex",
                        flexDirection: "column",
                        gap: 10,
                      }}
                    >
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: TOKENS.colors.accentWarm, fontWeight: 700 }}>
                        PR COMMENT · SENIOR REVIEWER
                      </span>
                      <span style={{ fontSize: 27, color: TOKENS.colors.textPrimary, lineHeight: 1.3 }}>
                        “Please don’t use oldAuthHelper()”
                      </span>
                    </div>
                  </Reveal>
                  <Reveal frame={frame} fps={fps} start={deprecatedCue + 24} style={{ position: "absolute", right: 6, top: -18 }}>
                    <Tag tone="amber" size={19}>
                      ×4 this week
                    </Tag>
                  </Reveal>
                </>
              ) : (
                <div
                  style={{
                    height: 180,
                    borderRadius: 18,
                    border: `2px dashed ${TOKENS.colors.borderStrong}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexDirection: "column",
                    gap: 14,
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 20,
                    color: TOKENS.colors.textMuted,
                  }}
                >
                  every repeated review comment is a platform bug
                  <span style={{ display: "flex", gap: 10 }}>
                    {[0, 1, 2].map((i) => (
                      <span
                        key={i}
                        style={{
                          width: 12,
                          height: 12,
                          borderRadius: "50%",
                          backgroundColor: TOKENS.colors.accentWarm,
                          opacity: 0.3 + 0.7 * pulse(frame, beatC.start + i * 16, 48),
                        }}
                      />
                    ))}
                  </span>
                </div>
              )}
            </div>
          </div>

          {frame >= promotedCue ? (
            <>
              <Reveal
                frame={frame}
                fps={fps}
                start={promotedCue}
                distance={20}
                style={{ position: "absolute", left: 1160, top: 210, width: 470, height: 240 }}
              >
                <NodeBox
                  tag="PROMOTED"
                  title="CI rule + repo skill"
                  subtitle="deprecated helper banned automatically"
                  tone="cyan"
                  glow
                  style={{ height: "100%" }}
                />
              </Reveal>
              <div style={{ position: "absolute", left: 1040, top: 280, fontSize: 52, color: TOKENS.colors.accent, opacity: fadeIn(frame, promotedCue, 16) }}>
                →
              </div>
            </>
          ) : null}

          {/* reviewer focus shift bars */}
          {frame >= tradeoffsCue ? (
            <div style={{ position: "absolute", left: 240, top: 540, width: 1200, display: "flex", flexDirection: "column", gap: 26 }}>
              <MeterBar label="Syntax hunting" percent={syntaxPercent} tone="amber" height={26} />
              <MeterBar label="Design & architecture" percent={designPercent} tone="emerald" height={26} />
            </div>
          ) : null}

          {frame >= boundedCue ? (
            <Reveal frame={frame} fps={fps} start={boundedCue} distance={16} style={{ position: "absolute", left: 500, top: 740, width: 680, display: "flex", justifyContent: "center" }}>
              <Tag tone="emerald" size={23}>
                <CheckCircle2 size={23} /> Human-approved · bounded risk
              </Tag>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
