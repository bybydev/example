import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Bot, User } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { NodeBox, SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import { BOX_STYLE, glideX, Reveal, Tag } from "../shared";

const FACTORY_STAGES: { title: string; sub: string }[] = [
  { title: "Intake", sub: "tickets & signals" },
  { title: "Sandbox", sub: "isolated run" },
  { title: "Tests", sub: "automated checks" },
  { title: "Governance", sub: "release rules" },
];

const LADDER: {
  level: string;
  title: string;
  role: string;
  desc: string;
  tone: SemanticTone;
}[] = [
  {
    level: "L1",
    title: "Assisted Coding",
    role: "Execution Engine",
    desc: "Human prompts locally and approves every diff.",
    tone: "amber",
  },
  {
    level: "L2",
    title: "Verification Loops",
    role: "Reviewer",
    desc: "Parallel agents repair against automated checks.",
    tone: "cyan",
  },
  {
    level: "L3",
    title: "Event Pipelines",
    role: "Orchestrator",
    desc: "Signals trigger runs; humans handle exceptions.",
    tone: "cyan",
  },
  {
    level: "L4",
    title: "Dark Factory",
    role: "System Designer",
    desc: "Specs compile into verified software.",
    tone: "emerald",
  },
];

export const OrgVsDevChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const clipA = clips[0];
  const clipB = clips[1];
  const beatA = clipRange(clipA, chapter.startFrame, 0, chapter.durationInFrames);
  const beatB = clipRange(clipB, chapter.startFrame, beatA.end, chapter.durationInFrames);

  // P2 cues (Shapiro sub-chips land on the name mention, ahead of "individual")
  const shapiroCue = cueFrame(clipA, "Shapiro", 236, chapter.startFrame);
  const biggerCue = cueFrame(clipA, "bigger", 589, chapter.startFrame);
  const intakeCue = cueFrame(clipA, "intake", 713, chapter.startFrame);
  const parallelCue = cueFrame(clipA, "parallel", 881, chapter.startFrame);

  // P3 cues
  const executionCue = cueFrame(clipB, "execution", 288, chapter.startFrame);
  const loopsCue = cueFrame(clipB, "loops", 523, chapter.startFrame);
  const orchestratorsCue = cueFrame(clipB, "orchestrators", 768, chapter.startFrame);
  const designersCue = cueFrame(clipB, "designers", 1058, chapter.startFrame);

  const windowA = sceneWindow(frame, beatA.start, beatA.end);
  const windowB = sceneWindow(frame, beatB.start, beatB.end, { keepAtEnd: true });

  const nodeGlideX = glideX(frame, biggerCue, biggerCue + 40, -560);
  const nodeGlideY = interpolate(progressBetween(frame, biggerCue, biggerCue + 40), [0, 1], [0, 250]);
  const intakeProgress = (i: number) => progressBetween(frame, intakeCue + i * 20, intakeCue + i * 20 + 34);
  const arcProgress = progressBetween(frame, executionCue, designersCue + 40);
  const ladderX = interpolate(
    frame,
    [
      executionCue,
      loopsCue - 40,
      loopsCue,
      orchestratorsCue - 40,
      orchestratorsCue,
      designersCue - 40,
      designersCue,
    ],
    [645, 645, 430, 430, 215, 215, 0],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );
  const haloPulse = pulse(frame, beatA.start + 10, 64);

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone="cyan">
      <Sfx name="click-subtle" from={shapiroCue} volume={0.3} />
      <Sfx name="scale-up" from={biggerCue} volume={0.26} />
      <Sfx name="data-blip" from={intakeCue} volume={0.28} />
      <Sfx name="data-blip" from={intakeCue + 36} volume={0.2} />
      <Sfx name="error-buzz" from={parallelCue} volume={0.28} />
      <Sfx name="pop-in" from={executionCue} volume={0.3} />
      <Sfx name="slide" from={loopsCue} volume={0.24} />
      <Sfx name="slide" from={orchestratorsCue} volume={0.24} />
      <Sfx name="chime-positive" from={designersCue} volume={0.28} />

      {/* ---------- P2: personal tiers vs org factory (spacious thesis) ---------- */}
      <SceneBeat window={windowA}>
        <div style={BOX_STYLE}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1680 }}>
            <SectionTitle
              eyebrow="THE CONFUSION TO CLEAR UP FIRST"
              title="Developer Speed vs. Factory Maturity"
              tone="cyan"
              style={{ marginBottom: 0 }}
            />
          </div>

          {/* Org factory frame (drawn on "bigger") */}
          {frame >= biggerCue ? (
            <Reveal
              frame={frame}
              fps={fps}
              start={biggerCue}
              distance={18}
              style={{ position: "absolute", left: 30, top: 150, width: 1620, height: 660 }}
            >
              <div
                style={{
                  position: "relative",
                  width: "100%",
                  height: "100%",
                  borderRadius: 26,
                  border: `2.5px solid ${TONE_STYLES.cyan.border}`,
                  backgroundColor: "rgba(56,189,248,0.05)",
                }}
              >
                <div style={{ position: "absolute", left: 28, top: -20 }}>
                  <Tag tone="cyan" size={20}>
                    ORG SOFTWARE FACTORY
                  </Tag>
                </div>

                {/* 4 pipeline stages on "intake" */}
                {FACTORY_STAGES.map((stage, i) => {
                  const x = 36 + i * 402;
                  return frame >= intakeCue + i * 20 ? (
                    <Reveal
                      key={stage.title}
                      frame={frame}
                      fps={fps}
                      start={intakeCue + i * 20}
                      distance={20}
                      style={{ position: "absolute", left: x, top: 64, width: 360, height: 150 }}
                    >
                      <NodeBox
                        tag={`STAGE ${i + 1}`}
                        title={stage.title}
                        subtitle={stage.sub}
                        tone="cyan"
                        style={{ height: "100%" }}
                      />
                    </Reveal>
                  ) : null;
                })}
                {frame >= intakeCue + 80 ? (
                  <svg
                    width={1620}
                    height={660}
                    viewBox="0 0 1620 660"
                    style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}
                  >
                    {[396, 798, 1200].map((x) => (
                      <SvgLink
                        key={x}
                        x1={x}
                        y1={139}
                        x2={x + 34}
                        y2={139}
                        progress={intakeProgress(3)}
                        tone="cyan"
                        strokeWidth={3.5}
                        arrow
                      />
                    ))}
                  </svg>
                ) : null}

                {/* manual review choke point on "parallel" */}
                {frame >= parallelCue ? (
                  <Reveal
                    frame={frame}
                    fps={fps}
                    start={parallelCue}
                    distance={16}
                    style={{ position: "absolute", left: 1230, top: 330, width: 350, height: 170 }}
                  >
                    <NodeBox
                      tag="BOTTLENECK"
                      title="Manual Review"
                      subtitle="one human gate"
                      tone="amber"
                      glow
                      style={{ height: "100%" }}
                    />
                  </Reveal>
                ) : null}

                {/* agent packets: local laptop -> choke point */}
                {frame >= parallelCue ? (
                  <svg
                    width={1620}
                    height={660}
                    viewBox="0 0 1620 660"
                    style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }}
                  >
                    {[0, 1, 2, 3, 4].map((i) => (
                      <SvgPacket
                        key={i}
                        x1={470}
                        y1={360 + i * 22}
                        x2={1224}
                        y2={415}
                        progress={pulse(frame, parallelCue + i * 9, 58)}
                        tone="emerald"
                        radius={10}
                      />
                    ))}
                  </svg>
                ) : null}
              </div>
            </Reveal>
          ) : null}

          {/* Local dev node: centered opening subject, glides left on "bigger" */}
          <div
            style={{
              position: "absolute",
              left: 650,
              top: 180,
              width: 380,
              transform: `translate(${nodeGlideX}px, ${nodeGlideY}px)`,
            }}
          >
            <div
              style={{
                position: "absolute",
                left: -28,
                top: -28,
                width: 436,
                height: 210,
                borderRadius: "50%",
                border: `2px solid ${TONE_STYLES.amber.border}`,
                opacity: 0.55 * (1 - haloPulse),
                transform: `scale(${0.96 + 0.1 * haloPulse})`,
              }}
            />
            <NodeBox
              tag="INDIVIDUAL · LEVELS 0–5"
              title="Local Dev"
              subtitle="one laptop, one human"
              tone="amber"
              glow
            >
              <div style={{ display: "flex", gap: 10, marginTop: 14, alignItems: "center" }}>
                <User size={26} color={TOKENS.colors.accentWarm} />
                <Bot size={26} color={TOKENS.colors.accentEmerald} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 16,
                    color: TOKENS.colors.textSecondary,
                  }}
                >
                  Shapiro tiers measure this node
                </span>
              </div>
            </NodeBox>

            {frame >= shapiroCue ? (
              <div style={{ display: "flex", gap: 14, marginTop: 22 }}>
                <Reveal frame={frame} fps={fps} start={shapiroCue} distance={16}>
                  <Tag tone="amber" size={18}>
                    Autocomplete
                  </Tag>
                </Reveal>
                <Reveal frame={frame} fps={fps} start={shapiroCue + 26} distance={16}>
                  <Tag tone="amber" size={18}>
                    → Local multi-agent
                  </Tag>
                </Reveal>
              </div>
            ) : (
              <div style={{ height: 62 }} />
            )}
          </div>
        </div>
      </SceneBeat>

      {/* ---------- P3: the four-level ladder (full-canvas) ---------- */}
      <SceneBeat window={windowB}>
        <div style={BOX_STYLE}>
          <div
            style={{
              position: "absolute",
              left: 0,
              top: 8,
              width: 1680,
              textAlign: "center",
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 800,
              letterSpacing: "0.14em",
              color: TOKENS.colors.textMuted,
            }}
          >
            HUMAN ROLE MOVES UPSTREAM →
          </div>

          <svg
            width={1680}
            height={190}
            viewBox="0 0 1680 190"
            style={{ position: "absolute", left: 0, top: 34, overflow: "visible" }}
          >
            <SvgPathDraw
              d="M 60 196 L 1620 196"
              progress={progressBetween(frame, beatB.start + 8, executionCue)}
              tone="neutral"
              strokeWidth={3}
              opacity={0.7}
            />
            <SvgPathDraw
              d="M 195 165 C 620 30, 1060 30, 1485 165"
              progress={arcProgress}
              tone="emerald"
              strokeWidth={5}
            />
          </svg>

          <div
            style={{
              position: "absolute",
              left: 0,
              top: 240,
              width: 1680,
              height: 540,
              transform: `translateX(${ladderX}px)`,
            }}
          >
            <div style={{ display: "flex", gap: 40 }}>
              {LADDER.map((lvl, i) => {
                const cues = [executionCue, loopsCue, orchestratorsCue, designersCue];
                const visible = frame >= cues[i];
                if (!visible) {
                  return <div key={lvl.level} style={{ width: 390, height: 540 }} />;
                }
                const t = TONE_STYLES[lvl.tone];
                return (
                  <Reveal
                    key={lvl.level}
                    frame={frame}
                    fps={fps}
                    start={cues[i]}
                    distance={26}
                    style={{ width: 390, height: 540, flexShrink: 0 }}
                  >
                    <div
                      style={{
                        height: "100%",
                        backgroundColor: TOKENS.colors.surface,
                        border: `2.5px solid ${t.border}`,
                        borderRadius: 24,
                        padding: "30px 30px",
                        boxShadow: `0 0 34px ${t.glow}`,
                        display: "flex",
                        flexDirection: "column",
                      }}
                    >
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 64,
                          fontWeight: 800,
                          color: t.main,
                          lineHeight: 1,
                        }}
                      >
                        {lvl.level}
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 34,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                          marginTop: 14,
                          lineHeight: 1.15,
                        }}
                      >
                        {lvl.title}
                      </div>
                      <div style={{ marginTop: 20 }}>
                        <Tag tone={lvl.tone} size={19}>
                          {lvl.role}
                        </Tag>
                      </div>
                      <div
                        style={{
                          fontSize: 23,
                          lineHeight: 1.45,
                          color: TOKENS.colors.textSecondary,
                          marginTop: 22,
                        }}
                      >
                        {lvl.desc}
                      </div>
                      <div
                        style={{
                          marginTop: "auto",
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 17,
                          color: TOKENS.colors.textMuted,
                        }}
                      >
                        {i === 0
                          ? "bottleneck: review queue"
                          : i === 1
                            ? "bottleneck: loop quality"
                            : i === 2
                              ? "bottleneck: spec clarity"
                              : "bottleneck: verification"}
                      </div>
                    </div>
                  </Reveal>
                );
              })}
            </div>
          </div>

          <div style={{ position: "absolute", left: 0, bottom: 0, width: 1680, textAlign: "center" }}>
            <Pill tone="cyan">typing syntax → shaping constraints</Pill>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
