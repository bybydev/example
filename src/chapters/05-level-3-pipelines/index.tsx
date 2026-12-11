import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, Bug, FileText, Lock, MessageSquare, ShieldCheck, User, Zap } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { AnimatedNumber, MeterBar, NodeBox, SceneBeat, SectionTitle } from "../../ui/primitives";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

const TRIGGERS = [
  { label: "CVE advisory", sub: "security signal", Icon: Lock },
  { label: "Flaky test alert", sub: "CI fired it", Icon: Bug },
  { label: "Customer bug ticket", sub: "filed automatically", Icon: FileText },
  { label: "Slack thread", sub: "team signal", Icon: MessageSquare },
];

const BLUEPRINT_NODES = [
  { title: "Git branch", kind: "Deterministic", tone: "cyan" as const },
  { title: "Implement", kind: "Agentic", tone: "amber" as const },
  { title: "Lint & test", kind: "Deterministic", tone: "cyan" as const },
  { title: "Fix errors", kind: "Agentic", tone: "amber" as const },
  { title: "Open PR", kind: "Deterministic", tone: "cyan" as const },
];

export const Level3PipelinesChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const clipC = clips[2];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);
  const beatC = clipRange(clipC, chapter.startFrame, beatB.end, chapter.durationInFrames);

  // P10
  const dispatchCue = cueFrame(clipA, "dispatch", 220, chapter.startFrame);
  const signalsCue = cueFrame(clipA, "signals", 358, chapter.startFrame);
  const advisoryCue = cueFrame(clipA, "advisory", 465, chapter.startFrame);
  const policiesCue = cueFrame(clipA, "policies", 913, chapter.startFrame);
  // P11
  const mergingCue = cueFrame(clipB, "merging", 242, chapter.startFrame);
  const boxesCue = cueFrame(clipB, "boxes", 615, chapter.startFrame);
  const alternatesCue = cueFrame(clipB, "alternates", 834, chapter.startFrame);
  const focusedCue = cueFrame(clipB, "focused", 943, chapter.startFrame);
  // P12
  const dividendsCue = cueFrame(clipC, "dividends", 341, chapter.startFrame);
  const stubbornCue = cueFrame(clipC, "stubborn", 457, chapter.startFrame);
  const ambiguousCue = cueFrame(clipC, "ambiguous", 641, chapter.startFrame);
  const budgetsCue = cueFrame(clipC, "budgets", 999, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const windowB = sceneWindow(frame, beatB.start, beatB.end);
  const windowC = sceneWindow(frame, beatC.start, beatC.end, { keepAtEnd: true });

  const humanX = glideX(frame, dispatchCue, dispatchCue + 44, -220);
  const humanY = interpolate(progressBetween(frame, dispatchCue, dispatchCue + 44), [0, 1], [0, -230]);
  const statX = glideX(frame, boxesCue, boxesCue + 44, -380);
  const statY = interpolate(progressBetween(frame, boxesCue, boxesCue + 44), [0, 1], [0, -150]);
  const statScale = interpolate(progressBetween(frame, boxesCue, boxesCue + 44), [0, 1], [1, 0.6]);
  const card1X = glideX(frame, budgetsCue, budgetsCue + 44, -380);
  const spendPercent = interpolate(progressBetween(frame, budgetsCue, budgetsCue + 80), [0, 1], [18, 94]);
  const busPulse = pulse(frame, signalsCue + 10, 56);

  return (
    <Stage chapterIndex="05" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="slide" from={dispatchCue} volume={0.24} />
      <Sfx name="power-up" from={signalsCue} durationInFrames={36} volume={0.18} />
      <Sfx name="data-blip" from={advisoryCue} volume={0.28} />
      <Sfx name="data-blip" from={advisoryCue + 30} volume={0.2} />
      <Sfx name="toggle-on" from={policiesCue} volume={0.26} />
      <Sfx name="chime-positive" from={mergingCue} volume={0.28} />
      <Sfx name="scale-up" from={boxesCue} volume={0.26} />
      <Sfx name="pop-in" from={alternatesCue} volume={0.28} />
      <Sfx name="pop-in" from={alternatesCue + 40} volume={0.2} />
      <Sfx name="ping-radar" from={focusedCue} volume={0.26} />
      <Sfx name="chime-positive" from={dividendsCue} volume={0.28} />
      <Sfx name="slide" from={stubbornCue} volume={0.24} />
      <Sfx name="pop-in" from={ambiguousCue} volume={0.3} />
      <Sfx name="cash-chime" from={budgetsCue} volume={0.28} />

      {/* ---------- P10: human prompts -> system signals (full-canvas) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          {/* human node: centered opener, elevates to orchestrator balcony on "dispatch" */}
          <div
            style={{
              position: "absolute",
              left: 620,
              top: 330,
              width: 440,
              transform: `translate(${humanX}px, ${humanY}px)`,
            }}
          >
            <div
              style={{
                position: "absolute",
                left: -22,
                top: -22,
                width: 484,
                height: 234,
                borderRadius: 28,
                border: `2px solid ${TOKENS.colors.accentWarm}`,
                opacity: 0.5 * (1 - pulse(frame, beatA.start + 8, 60)),
                transform: `scale(${0.98 + 0.05 * pulse(frame, beatA.start + 8, 60)})`,
              }}
            />
            <NodeBox
              tag={frame >= dispatchCue ? "ROLE SHIFT" : "LEVEL 2 HABIT"}
              title={frame >= dispatchCue ? "Orchestrator" : "Human dispatcher"}
              subtitle={frame >= dispatchCue ? "specs · limits · exceptions" : "opens a session, prompts, nudges"}
              tone={frame >= dispatchCue ? "cyan" : "amber"}
              glow
              style={{ height: 190 }}
            >
              <div style={{ display: "flex", gap: 10, marginTop: 12, alignItems: "center" }}>
                <User size={26} color={frame >= dispatchCue ? TOKENS.colors.accent : TOKENS.colors.accentWarm} />
                {frame >= dispatchCue ? (
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary }}>
                    supervises the system, not the prompt
                  </span>
                ) : (
                  <Tag tone="amber" size={18}>
                    ↓ Start session (manual)
                  </Tag>
                )}
              </div>
            </NodeBox>
          </div>

          {/* event bus on "signals" */}
          {frame >= signalsCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={signalsCue}
              distance={20}
              style={{ position: "absolute", left: 60, top: 350, width: 360, height: 200 }}
            >
              <div
                style={{
                  height: "100%",
                  borderRadius: 20,
                  border: `2.5px solid ${TOKENS.colors.accent}`,
                  backgroundColor: "rgba(56,189,248,0.12)",
                  boxShadow: `0 0 ${26 + 18 * busPulse}px ${TOKENS.colors.accentGlow}`,
                  padding: "22px 26px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 10,
                }}
              >
                <span style={{ display: "flex", alignItems: "center", gap: 10, fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                  <Zap size={28} color={TOKENS.colors.accent} /> Event bus
                </span>
                <span style={{ fontSize: 20, color: TOKENS.colors.textSecondary, lineHeight: 1.35 }}>
                  the platform listens — nobody touches an editor
                </span>
              </div>
            </Reveal>
          ) : null}

          {/* trigger chips on "advisory" */}
          {frame >= advisoryCue
            ? TRIGGERS.map((trig, i) => (
                <Reveal
                  key={trig.label}
                  frame={frame}
                  fps={fps}
                  start={advisoryCue + i * 24}
                  distance={16}
                  style={{ position: "absolute", left: 60, top: 120 + i * 58, width: 330 }}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 12,
                      padding: "10px 16px",
                      borderRadius: 14,
                      backgroundColor: TOKENS.colors.surface,
                      border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                    }}
                  >
                    <trig.Icon size={22} color={TOKENS.colors.accent} />
                    <span style={{ fontSize: 20, fontWeight: 700, color: TOKENS.colors.textPrimary }}>{trig.label}</span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textMuted }}>{trig.sub}</span>
                  </div>
                </Reveal>
              ))
            : null}

          {/* headless runs (right) */}
          {frame >= advisoryCue + 40
            ? [0, 1, 2].map((i) => (
                <Reveal
                  key={i}
                  frame={frame}
                  fps={fps}
                  start={advisoryCue + 40 + i * 26}
                  distance={18}
                  style={{ position: "absolute", left: 860, top: 330 + i * 120, width: 760, height: 96 }}
                >
                  <div
                    style={{
                      height: "100%",
                      borderRadius: 16,
                      backgroundColor: TOKENS.colors.surface,
                      border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                      padding: "0 24px",
                      display: "flex",
                      alignItems: "center",
                      gap: 16,
                    }}
                  >
                    <Bot size={28} color={TOKENS.colors.accentEmerald} />
                    <span style={{ fontSize: 24, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      Isolated agent run #{i + 1}
                    </span>
                    <span style={{ marginLeft: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.accentEmerald }}>
                      headless · sandboxed
                    </span>
                  </div>
                </Reveal>
              ))
            : null}

          {frame >= signalsCue ? (
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              <SvgLink x1={426} y1={450} x2={854} y2={540} progress={progressBetween(frame, signalsCue, signalsCue + 40)} tone="cyan" strokeWidth={3.5} arrow />
              {frame >= advisoryCue + 60 ? (
                <SvgPacket x1={430} y1={450} x2={850} y2={540} progress={pulse(frame, advisoryCue + 80, 64)} tone="cyan" radius={10} />
              ) : null}
              {frame >= policiesCue ? (
                <>
                  {[300, 430, 560].map((x) => (
                    <SvgLink
                      key={x}
                      x1={420 + (x - 300) * 0.9}
                      y1={300}
                      x2={700 + (x - 300)}
                      y2={330}
                      progress={progressBetween(frame, policiesCue, policiesCue + 40)}
                      tone="emerald"
                      strokeWidth={3}
                      dashed
                    />
                  ))}
                </>
              ) : null}
            </svg>
          ) : null}

          {frame >= policiesCue ? (
            <Reveal frame={frame} fps={fps} start={policiesCue} style={{ position: "absolute", left: 760, top: 250, width: 860 }}>
              <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
                <Tag tone="emerald" size={19}>
                  <ShieldCheck size={19} /> specifications
                </Tag>
                <Tag tone="emerald" size={19}>
                  blast-radius limits
                </Tag>
                <Tag tone="emerald" size={19}>
                  exception review
                </Tag>
              </div>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P11: Stripe Minions blueprint (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680, display: "flex", justifyContent: "center" }}>
            <Tag tone="emerald" size={21}>
              STRIPE ENGINEERING · MINIONS · FEB 2026
            </Tag>
          </div>

          {/* headline stat: centered opener, shrinks top-left on "boxes" */}
          <div
            style={{
              position: "absolute",
              left: 440,
              top: 210,
              width: 800,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 14,
              transform: `translate(${statX}px, ${statY}px) scale(${statScale})`,
              transformOrigin: "left top",
            }}
          >
            {frame < mergingCue ? (
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 110, fontWeight: 800, letterSpacing: "0.02em", color: TOKENS.colors.accentEmerald, opacity: 0.82 + 0.18 * pulse(frame, beatB.start + 10, 54) }}>
                MINIONS
              </div>
            ) : (
              <AnimatedNumber
                to={1300}
                progress={progressBetween(frame, mergingCue, mergingCue + 70)}
                suffix="+"
                tone="emerald"
                size={130}
              />
            )}
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 36, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
              agent-generated PRs merged weekly
            </div>
            <Tag tone="cyan" size={20}>
              0 human-typed lines · still 100% human-reviewed
            </Tag>
          </div>

          {/* warm devbox + blueprint pipeline on "boxes"/"alternates" */}
          {frame >= boxesCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={boxesCue}
              distance={24}
              style={{ position: "absolute", left: 90, top: 410, width: 1500, height: 360 }}
            >
              <div
                style={{
                  position: "relative",
                  height: "100%",
                  borderRadius: 24,
                  border: `2.5px solid ${TONE_STYLES.cyan.border}`,
                  backgroundColor: "rgba(56,189,248,0.06)",
                  padding: "54px 36px 30px 36px",
                }}
              >
                <div style={{ position: "absolute", left: 28, top: -20, display: "flex", gap: 12 }}>
                  <Tag tone="cyan" size={20}>
                    AWS EC2 WARM DEVBOX
                  </Tag>
                  <Tag tone="emerald" size={20}>
                    boots in ~10s
                  </Tag>
                </div>

                <div style={{ display: "flex", gap: 22, alignItems: "stretch" }}>
                  {BLUEPRINT_NODES.map((node, i) => (
                    <React.Fragment key={node.title}>
                      {frame >= alternatesCue + i * 22 ? (
                        <Reveal
                          frame={frame}
                          fps={fps}
                          start={alternatesCue + i * 22}
                          distance={18}
                          style={{ flex: 1, height: 190 }}
                        >
                          <div
                            style={{
                              height: "100%",
                              borderRadius: 18,
                              border: `2.5px solid ${TONE_STYLES[node.tone].border}`,
                              backgroundColor: node.tone === "cyan" ? "rgba(56,189,248,0.12)" : "rgba(245,158,11,0.12)",
                              padding: "20px 18px",
                              display: "flex",
                              flexDirection: "column",
                              gap: 10,
                            }}
                          >
                            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 700, color: TOKENS.colors.textPrimary, lineHeight: 1.15 }}>
                              {node.title}
                            </span>
                            <Tag tone={node.tone} size={17}>
                              {node.kind}
                            </Tag>
                            {frame >= focusedCue ? (
                              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textMuted }}>
                                {node.tone === "cyan" ? "zero variance" : "scoped reasoning"}
                              </span>
                            ) : null}
                          </div>
                        </Reveal>
                      ) : (
                        <div style={{ flex: 1, height: 190 }} />
                      )}
                      {i < BLUEPRINT_NODES.length - 1 ? (
                        <span style={{ alignSelf: "center", fontSize: 36, color: TOKENS.colors.accent, fontFamily: TOKENS.fonts.mono }}>→</span>
                      ) : null}
                    </React.Fragment>
                  ))}
                </div>
              </div>
            </Reveal>
          ) : null}

          {frame >= focusedCue ? (
            <svg width={1680} height={880} viewBox="0 0 1680 880" style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}>
              <SvgPacket
                x1={230}
                y1={559}
                x2={1460}
                y2={559}
                progress={progressBetween(frame, focusedCue + 10, focusedCue + 170)}
                tone="emerald"
                radius={12}
                label="one Blueprint run"
              />
            </svg>
          ) : null}
        </div>
      </SceneBeat>

      {/* ---------- P12: leverage & bottlenecks (spacious thesis) ---------- */}
      <SceneBeat window={windowC}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="LEVEL 3 ECONOMICS"
              title="Level 3: Leverage & New Bottlenecks"
              tone="cyan"
              style={{ marginBottom: 0 }}
            />
          </div>

          {/* twin-beneficiary opener (lifts away on "stubborn") */}
          <div
            style={{
              position: "absolute",
              left: 440,
              top: 170,
              width: 800,
              transform: `translateY(${-interpolate(progressBetween(frame, stubbornCue, stubbornCue + 40), [0, 1], [0, 40])}px) scale(${interpolate(progressBetween(frame, stubbornCue, stubbornCue + 40), [0, 1], [1, 0.8])})`,
              transformOrigin: "center top",
              opacity: interpolate(progressBetween(frame, stubbornCue, stubbornCue + 40), [0, 1], [1, 0.55]),
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 16,
            }}
          >
            <NodeBox
              tag="SHARED PLATFORM"
              title="Fast devbox · strict linters · modular docs"
              subtitle="one investment, two users"
              tone="cyan"
              glow
              style={{ width: 800, height: 140 }}
            />
            <div style={{ display: "flex", gap: 16, alignItems: "center" }}>
              {[0, 1, 2].map((i) => (
                <span
                  key={i}
                  style={{
                    width: 14,
                    height: 14,
                    borderRadius: "50%",
                    backgroundColor: TOKENS.colors.accent,
                    opacity: 0.3 + 0.7 * pulse(frame, beatC.start + i * 16, 48),
                  }}
                />
              ))}
            </div>
            <div style={{ display: "flex", gap: 90 }}>
              <Tag tone="neutral" size={20}>
                <User size={19} /> Human devs
              </Tag>
              <Tag tone="emerald" size={20}>
                <Bot size={19} /> AI agents
              </Tag>
            </div>
            {frame >= dividendsCue ? (
              <Reveal frame={frame} fps={fps} start={dividendsCue} distance={12}>
                <Tag tone="emerald" size={24}>
                  2× platform ROI
                </Tag>
              </Reveal>
            ) : null}
          </div>

          {/* bottleneck cards */}
          {frame >= stubbornCue ? (
            <div style={{ position: "absolute", left: 460, top: 460, width: 760, height: 340, transform: `translateX(${card1X}px)` }}>
            <Reveal frame={frame} fps={fps} start={stubbornCue} distance={20} style={{ width: "100%", height: "100%" }}>
              <div
                style={{
                  height: "100%",
                  borderRadius: 24,
                  border: `2.5px solid ${TONE_STYLES.amber.border}`,
                  backgroundColor: TOKENS.colors.surface,
                  padding: "28px 32px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 14,
                }}
              >
                <Tag tone="amber" size={20}>
                  BOTTLENECK 1 · SPEC CLARITY
                </Tag>
                {frame >= ambiguousCue ? (
                  <>
                    <div style={{ fontSize: 27, lineHeight: 1.4, color: TOKENS.colors.textPrimary }}>
                      Vague ticket → <span style={{ color: TOKENS.colors.accentWarm, fontWeight: 800 }}>12 confidently wrong PRs</span>
                    </div>
                    <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                      {Array.from({ length: 12 }, (_, i) => (
                        <span
                          key={i}
                          style={{
                            width: 44,
                            height: 34,
                            borderRadius: 9,
                            border: `1.5px solid ${TOKENS.colors.accentWarm}`,
                            backgroundColor: "rgba(245,158,11,0.12)",
                            display: "inline-flex",
                            alignItems: "center",
                            justifyContent: "center",
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 14,
                            color: TOKENS.colors.accentWarm,
                          }}
                        >
                          PR
                        </span>
                      ))}
                    </div>
                  </>
                ) : (
                  <div style={{ fontSize: 24, color: TOKENS.colors.textSecondary }}>
                    ambiguous tickets, multiplied by parallel runs…
                  </div>
                )}
              </div>
            </Reveal>
            </div>
          ) : null}

          {frame >= budgetsCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={budgetsCue}
              distance={22}
              style={{ position: "absolute", left: 860, top: 460, width: 760, height: 340 }}
            >
              <div
                style={{
                  height: "100%",
                  borderRadius: 24,
                  border: `2.5px solid ${TONE_STYLES.rose.border}`,
                  backgroundColor: TOKENS.colors.surface,
                  padding: "28px 32px",
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                }}
              >
                <Tag tone="rose" size={20}>
                  BOTTLENECK 2 · TOKEN ECONOMICS
                </Tag>
                <div style={{ fontSize: 25, lineHeight: 1.4, color: TOKENS.colors.textPrimary }}>
                  unbounded retries → <span style={{ color: TOKENS.colors.accentRose, fontWeight: 800 }}>spend spike</span>
                </div>
                <MeterBar label="compute burn" percent={spendPercent} tone="rose" valueLabel="" height={28} />
                <div style={{ fontSize: 21, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                  bound the retry loops · curate what enters every prompt
                </div>
              </div>
            </Reveal>
          ) : null}
        </div>
      </SceneBeat>
    </Stage>
  );
};
