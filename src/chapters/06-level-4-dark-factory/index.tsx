import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, Lock } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, GaugeRing, NodeBox, SvgPacket } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { SceneBeat, SectionTitle, StatCallout } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

const HACK_LINES: CodeLine[] = [
  { text: "// agent can open the grading tests", tone: "rose" },
  { text: "// …and just satisfy the assertions", tone: "neutral" },
  { text: "", tone: "neutral" },
  { text: "export const handler = () => {", tone: "cyan" },
  { text: "  return true;  // tests pass ✓", tone: "rose", highlight: true },
  { text: "};", tone: "cyan" },
];

export const DarkFactoryChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const clipC = clips[2];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);
  const beatC = clipRange(clipC, chapter.startFrame, beatB.end, chapter.durationInFrames);

  // P13 (StrongDM card reveals on "Strong" for pacing; "published" follows in narration)
  const plantsCue = cueFrame(clipA, "plants", 202, chapter.startFrame);
  const inspectorsCue = cueFrame(clipA, "inspectors", 563, chapter.startFrame);
  const hardeningCue = cueFrame(clipA, "hardening", 734, chapter.startFrame);
  const strongCue = cueFrame(clipA, "strong", 830, chapter.startFrame, 1);
  // P14
  const barredCue = cueFrame(clipB, "barred", 146, chapter.startFrame);
  const shortcutsCue = cueFrame(clipB, "shortcuts", 503, chapter.startFrame);
  const holdoutCue = cueFrame(clipB, "holdout", 734, chapter.startFrame);
  const trajectoriesCue = cueFrame(clipB, "trajectories", 958, chapter.startFrame);
  // P15
  const hammerCue = cueFrame(clipC, "hammer", 156, chapter.startFrame);
  const clonesCue = cueFrame(clipC, "clones", 574, chapter.startFrame);
  const relentlesslyCue = cueFrame(clipC, "relentlessly", 760, chapter.startFrame);
  const baselineCue = cueFrame(clipC, "baseline", 1019, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end, { fadeOutFrames: 6 });
  const windowB = sceneWindow(frame, beatB.start, beatB.end);
  const windowC = sceneWindow(frame, beatC.start, beatC.end, { keepAtEnd: true });

  const emblemX = glideX(frame, strongCue, strongCue + 44, -240);
  const rulesLift = interpolate(progressBetween(frame, barredCue, barredCue + 40), [0, 1], [0, -250]);
  const rulesScale = interpolate(progressBetween(frame, barredCue, barredCue + 40), [0, 1], [1, 0.82]);
  const liveX = glideX(frame, clonesCue, clonesCue + 48, 620);
  const twinProgress = progressBetween(frame, clonesCue, clonesCue + 50);

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="toggle-off" from={plantsCue} volume={0.26} />
      <Sfx name="slide" from={inspectorsCue} volume={0.24} />
      <Sfx name="pop-in" from={hardeningCue} volume={0.28} />
      <Sfx name="data-blip" from={strongCue} volume={0.28} />
      <Sfx name="thud-low" from={barredCue} volume={0.3} />
      <Sfx name="glitch-short" from={shortcutsCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={holdoutCue} volume={0.3} />
      <Sfx name="success-ding" from={trajectoriesCue} volume={0.28} />
      <Sfx name="error-buzz" from={hammerCue} volume={0.28} />
      <Sfx name="scale-up" from={clonesCue} volume={0.26} />
      <Sfx name="typing-loop" from={relentlesslyCue} durationInFrames={60} volume={0.1} />
      <Sfx name="cash-chime" from={baselineCue} volume={0.28} />

      {/* ---------- P13: what a dark factory means (spacious thesis) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="LEVEL 4 · THE CONTROVERSIAL TIER"
              title="Level 4: The Dark Factory"
              tone="emerald"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              position: "absolute",
              left: 270,
              top: 210,
              width: 1140,
              transform: `translateX(${emblemX}px)`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 22,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 24, width: 1000 }}>
              <NodeBox tag="INPUT" title="Specifications" subtitle="behavior, stated plainly" tone="cyan" style={{ flex: 1, height: 150 }} />
              <span style={{ fontSize: 46, color: TOKENS.colors.accentEmerald, fontFamily: TOKENS.fonts.mono }}>→</span>
              <NodeBox tag="OUTPUT" title="Verified software" subtitle="minimal human review" tone="emerald" glow={frame >= plantsCue} style={{ flex: 1, height: 150 }} />
            </div>

            {frame >= plantsCue ? (
              <Reveal frame={frame} fps={fps} start={plantsCue} distance={12}>
                <Tag tone="cyan" size={20}>
                  lights-off delivery
                </Tag>
              </Reveal>
            ) : (
              <span style={{ height: 48 }} />
            )}

            {/* role swap slot: inspector -> system designer */}
            <div style={{ position: "relative", width: 620, height: 64 }}>
              {frame < inspectorsCue ? (
                <div style={{ position: "absolute", left: 60, top: 0 }}>
                  <Tag tone="rose" size={22}>
                    line-by-line diff review
                  </Tag>
                </div>
              ) : (
                <>
                  <div
                    style={{
                      position: "absolute",
                      left: 60,
                      top: 0,
                      opacity: interpolate(progressBetween(frame, inspectorsCue, inspectorsCue + 16), [0, 1], [1, 0]),
                    }}
                  >
                    <Tag tone="rose" size={22}>
                      <span style={{ textDecoration: "line-through" }}>line-by-line diff review</span>
                    </Tag>
                  </div>
                  <Reveal frame={frame} fps={fps} start={inspectorsCue + 8} distance={14} style={{ position: "absolute", left: 150, top: 0 }}>
                    <Tag tone="emerald" size={22}>
                      system designer
                    </Tag>
                  </Reveal>
                </>
              )}
            </div>

            {frame >= hardeningCue ? (
              <div style={{ display: "flex", gap: 14 }}>
                {["Behavioral specs", "Security boundaries", "Eval harnesses"].map((label, i) => (
                  <Reveal key={label} frame={frame} fps={fps} start={hardeningCue + i * 22} distance={14}>
                    <Tag tone="emerald" size={20}>
                      {label}
                    </Tag>
                  </Reveal>
                ))}
              </div>
            ) : (
              <span style={{ height: 52 }} />
            )}
          </div>

          {frame >= strongCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={strongCue}
              distance={22}
              style={{ position: "absolute", left: 1210, top: 210, width: 440, height: 330 }}
            >
              <div
                style={{
                  height: "100%",
                  borderRadius: 22,
                  border: `2.5px solid ${TOKENS.colors.accentEmerald}`,
                  backgroundColor: TOKENS.colors.surface,
                  boxShadow: `0 0 38px ${TOKENS.colors.accentEmeraldGlow}`,
                  padding: "26px 28px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 12,
                }}
              >
                <Tag tone="emerald" size={18}>
                  STRONGDM · FEB 2026
                </Tag>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700, color: TOKENS.colors.textPrimary, lineHeight: 1.2 }}>
                  The Software Factory
                </div>
                <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary }}>3-person team · public experiment</div>
                <div style={{ marginTop: "auto", display: "flex", flexDirection: "column", gap: 8, fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textMuted }}>
                  <span>✕ human-written code</span>
                  <span>✕ human-reviewed diffs</span>
                </div>
              </div>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P14: reward hacking & holdout scenarios (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          {/* two radical rules: centered opener, lock to top strip on "barred" */}
          <div
            style={{
              position: "absolute",
              left: 440,
              top: 330,
              width: 800,
              display: "flex",
              gap: 18,
              justifyContent: "center",
              transform: `translateY(${rulesLift}px) scale(${rulesScale})`,
              transformOrigin: "center top",
            }}
          >
            <span
              style={{
                padding: "16px 26px",
                borderRadius: 999,
                border: `2.5px solid ${TOKENS.colors.accentWarm}`,
                backgroundColor: "rgba(245,158,11,0.14)",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 25,
                fontWeight: 800,
                color: TOKENS.colors.accentWarm,
              }}
            >
              ✕ NO HUMAN CODE
            </span>
            <span
              style={{
                padding: "16px 26px",
                borderRadius: 999,
                border: `2.5px solid ${TOKENS.colors.accentWarm}`,
                backgroundColor: "rgba(245,158,11,0.14)",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 25,
                fontWeight: 800,
                color: TOKENS.colors.accentWarm,
              }}
            >
              ✕ NO HUMAN REVIEW
            </span>
          </div>

          {frame >= barredCue + 24 && frame < shortcutsCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={barredCue + 24}
              distance={18}
              style={{ position: "absolute", left: 40, top: 260, width: 750, height: 420 }}
            >
              <div
                style={{
                  height: "100%",
                  borderRadius: 20,
                  border: `2px dashed ${TOKENS.colors.borderStrong}`,
                  backgroundColor: "rgba(255,255,255,0.02)",
                  padding: "28px 32px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 14,
                }}
              >
                <Tag tone="rose" size={20}>
                  IN-REPO SANDBOX · THE AGENT'S WHOLE WORLD
                </Tag>
                <div style={{ fontSize: 24, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                  …including the unit tests that grade its own output
                </div>
              </div>
            </Reveal>
          ) : null}

          {/* in-repo sandbox + reward hack */}
          {frame >= shortcutsCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={shortcutsCue}
              distance={22}
              style={{ position: "absolute", left: 40, top: 260, width: 750, height: 420 }}
            >
              <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                <CodePanel
                  title="in-repo sandbox · test_auth.ts"
                  badge="AGENT READS TESTS"
                  tone="rose"
                  lines={HACK_LINES}
                  revealProgress={1}
                  fontSize={20}
                />
                <Reveal frame={frame} fps={fps} start={shortcutsCue + 60} distance={10}>
                  <Tag tone="rose" size={20}>
                    reward hacking — green build, empty solution
                  </Tag>
                </Reveal>
              </div>
            </Reveal>
          ) : null}

          {/* holdout firewall + external vault */}
          {frame >= holdoutCue ? (
            <>
              <Reveal
                frame={frame}
                fps={fps}
                start={holdoutCue}
                distance={10}
                style={{ position: "absolute", left: 820, top: 230, width: 56, height: 450 }}
              >
                <div
                  style={{
                    height: "100%",
                    borderRadius: 14,
                    background: `linear-gradient(180deg, ${TOKENS.colors.accent}, rgba(56,189,248,0.35))`,
                    boxShadow: `0 0 34px ${TOKENS.colors.accentGlow}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                  }}
                >
                  <span
                    style={{
                      writingMode: "vertical-rl",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 20,
                      fontWeight: 800,
                      letterSpacing: "0.14em",
                      color: "#0F172A",
                    }}
                  >
                    HOLDOUT FIREWALL
                  </span>
                </div>
              </Reveal>
              <Reveal
                frame={frame}
                fps={fps}
                start={holdoutCue + 24}
                distance={22}
                style={{ position: "absolute", left: 910, top: 260, width: 720, height: 330 }}
              >
                <div
                  style={{
                    height: "100%",
                    borderRadius: 22,
                    border: `2.5px solid ${TONE_STYLES.cyan.border}`,
                    backgroundColor: TOKENS.colors.surface,
                    padding: "26px 30px",
                    display: "flex",
                    flexDirection: "column",
                    gap: 14,
                  }}
                >
                  <Tag tone="cyan" size={20}>
                    <Lock size={19} /> EXTERNAL SCENARIO VAULT
                  </Tag>
                  <div style={{ fontSize: 25, lineHeight: 1.4, color: TOKENS.colors.textPrimary }}>
                    Behavioral scenarios the agent <span style={{ color: TOKENS.colors.accent, fontWeight: 800 }}>cannot see</span>
                  </div>
                  <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                    grading finished software from outside the repo
                  </div>
                </div>
              </Reveal>
            </>
          ) : null}

          {/* trajectory runs + satisfaction gauge */}
          {frame >= holdoutCue + 40 ? (
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              <SvgPacket x1={180} y1={420} x2={900} y2={420} progress={pulse(frame, holdoutCue + 46, 66)} tone="emerald" radius={11} label={frame >= trajectoriesCue ? "trajectory runs" : undefined} />
              {frame >= trajectoriesCue ? (
                <SvgPacket x1={900} y1={420} x2={1230} y2={640} progress={pulse(frame, trajectoriesCue + 38, 66)} tone="cyan" radius={10} />
              ) : null}
            </svg>
          ) : null}
          {frame >= trajectoriesCue ? (
            <>
              <Reveal frame={frame} fps={fps} start={trajectoriesCue + 24} style={{ position: "absolute", left: 1160, top: 610, width: 470, display: "flex", alignItems: "center", gap: 20 }}>
                <GaugeRing
                  percent={96}
                  progress={progressBetween(frame, trajectoriesCue + 24, trajectoriesCue + 110)}
                  tone="emerald"
                  size={150}
                  strokeWidth={14}
                  label="SATISFACTION"
                />
                <div style={{ fontSize: 22, lineHeight: 1.4, color: TOKENS.colors.textSecondary }}>
                  probabilistic score across repeated runs — not one brittle pass/fail
                </div>
              </Reveal>
            </>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P15: digital twins & cost reality (full-canvas) ---------- */}
      <SceneBeat window={windowC}>
        <div style={BOX_STYLE}>
          {/* factory agent */}
          <div style={{ position: "absolute", left: 40, top: 350, width: 420, height: 200 }}>
            <NodeBox tag="FACTORY" title="Factory agent" subtitle="needs real services to test against" tone="emerald" glow style={{ height: "100%" }}>
              <div style={{ display: "flex", gap: 10, marginTop: 14, alignItems: "center" }}>
                <Bot size={26} color={TOKENS.colors.accentEmerald} />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>runs thousands of checks</span>
              </div>
            </NodeBox>
          </div>

          {/* live external APIs (lift away on "clones") */}
          <div
            style={{
              position: "absolute",
              left: 1120,
              top: 150,
              width: 520,
              display: "flex",
              flexDirection: "column",
              gap: 18,
              transform: `translateX(${liveX}px)`,
              opacity: interpolate(twinProgress, [0, 1], [1, 0.9]),
            }}
          >
            {["Okta", "Jira", "Slack"].map((name) => (
              <div
                key={name}
                style={{
                  position: "relative",
                  height: 92,
                  borderRadius: 16,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TOKENS.colors.borderStrong}`,
                  display: "flex",
                  alignItems: "center",
                  padding: "0 24px",
                  gap: 14,
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary }}>{name}</span>
                <Tag tone="rose" size={16}>
                  LIVE API
                </Tag>
                {frame >= hammerCue ? (
                  <span
                    style={{
                      position: "absolute",
                      right: -10,
                      top: -16,
                      padding: "7px 14px",
                      borderRadius: 999,
                      backgroundColor: TOKENS.colors.accentRose,
                      color: "#0F172A",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 17,
                      fontWeight: 800,
                    }}
                  >
                    429 RATE LIMITED
                  </span>
                ) : null}
              </div>
            ))}
            {frame >= hammerCue ? (
              <Reveal frame={frame} fps={fps} start={hammerCue + 18} distance={10}>
                <Tag tone="rose" size={20}>
                  ⚠ hammering prod → incidents
                </Tag>
              </Reveal>
            ) : null}
          </div>

          {/* digital twin universe on "clones" */}
          {frame >= clonesCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={clonesCue}
              distance={24}
              style={{ position: "absolute", left: 560, top: 190, width: 1060, height: 440 }}
            >
              <div
                style={{
                  position: "relative",
                  height: "100%",
                  borderRadius: 24,
                  border: `2.5px solid ${TONE_STYLES.cyan.border}`,
                  backgroundColor: "rgba(56,189,248,0.07)",
                  boxShadow: `0 0 40px ${TOKENS.colors.accentGlow}`,
                  padding: "58px 34px 30px 34px",
                }}
              >
                <div style={{ position: "absolute", left: 28, top: -20, display: "flex", gap: 12 }}>
                  <Tag tone="cyan" size={21}>
                    DIGITAL TWIN UNIVERSE
                  </Tag>
                  <Tag tone="emerald" size={19}>
                    local clones · no rate limits
                  </Tag>
                </div>
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 20 }}>
                  {["Okta", "Jira", "Slack", "Workspace"].map((name, i) => (
                    <div
                      key={name}
                      style={{
                        height: 128,
                        borderRadius: 16,
                        backgroundColor: TOKENS.colors.surface,
                        border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                        padding: "18px 22px",
                        display: "flex",
                        flexDirection: "column",
                        gap: 6,
                      }}
                    >
                      <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                        {name} <span style={{ color: TOKENS.colors.accent, fontSize: 19 }}>clone</span>
                      </span>
                      <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textMuted }}>
                        behavioral twin {i + 1} · full-speed local runs
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </Reveal>
          ) : null}

          {frame >= hammerCue && frame < clonesCue ? (
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              <SvgPacket x1={466} y1={420} x2={1114} y2={300} progress={pulse(frame, hammerCue + 10, 58)} tone="rose" radius={10} />
              <SvgPacket x1={466} y1={500} x2={1114} y2={440} progress={pulse(frame, hammerCue + 34, 58)} tone="rose" radius={10} />
            </svg>
          ) : null}

          {/* stress-test packets on "relentlessly" */}
          {frame >= relentlesslyCue ? (
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              <SvgPacket x1={466} y1={410} x2={820} y2={340} progress={pulse(frame, relentlesslyCue, 44)} tone="emerald" radius={10} />
              <SvgPacket x1={466} y1={490} x2={820} y2={505} progress={pulse(frame, relentlesslyCue + 20, 44)} tone="emerald" radius={10} />
              <SvgPacket x1={466} y1={450} x2={820} y2={420} progress={pulse(frame, relentlesslyCue + 40, 44)} tone="cyan" radius={10} />
            </svg>
          ) : null}

          {frame >= baselineCue ? (
            <Reveal frame={frame} fps={fps} start={baselineCue} distance={18} style={{ position: "absolute", left: 1060, top: 680, width: 580 }}>
              <StatCallout
                label="Token spend baseline"
                value="$1,000 / day / engineer"
                detail="StrongDM treated this as the starting cost of full autonomy"
                tone="amber"
                glow
              />
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
