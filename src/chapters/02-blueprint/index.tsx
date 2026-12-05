import React from "react";
import {
  CheckCircle2,
  Compass,
  Cpu,
  Layers,
  MessageSquare,
  RefreshCw,
  Terminal,
  User,
  Wrench,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { MeterBar, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const BlueprintChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p2 = clips[0];
  const p3 = clips[1];
  const p4 = clips[2];

  const b2 = clipRange(p2, chapter.startFrame, 0, 750);
  const b3 = clipRange(p3, chapter.startFrame, b2.end, 750);
  const b4 = clipRange(p4, chapter.startFrame, b3.end, 750);

  // Beat 2 cues
  const interactiveCue = cueFrame(p2, "interactive", 210, chapter.startFrame);
  const threeCue = cueFrame(p2, "three", 430, chapter.startFrame);
  const trappedCue = cueFrame(p2, "trapped", 560, chapter.startFrame);
  const attentionCue = cueFrame(p2, "attention", 690, chapter.startFrame);

  // Beat 3 cues
  const designerCue = cueFrame(p3, "designer", 80, chapter.startFrame);
  const specsCue = cueFrame(p3, "specifications", 260, chapter.startFrame);
  const isolatedCue = cueFrame(p3, "isolated", 400, chapter.startFrame);
  const ruthlesslyCue = cueFrame(p3, "ruthlessly", 530, chapter.startFrame);
  const queueCue = cueFrame(p3, "queue", 690, chapter.startFrame);

  // Beat 4 cues
  const advantageCue = cueFrame(p4, "advantage", 240, chapter.startFrame);
  const mechanicalCue = cueFrame(p4, "mechanical", 380, chapter.startFrame);
  const judgmentCue = cueFrame(p4, "judgment", 520, chapter.startFrame);
  const studioCue = cueFrame(p4, "studio", 680, chapter.startFrame);

  const w2 = sceneWindow(frame, b2.start, b2.end);
  const w3 = sceneWindow(frame, b3.start, b3.end);
  const w4 = sceneWindow(frame, b4.start, b4.end, { keepAtEnd: true });

  const loadPercent = interpolate(
    frame,
    [b2.start, interactiveCue, threeCue, trappedCue, attentionCue],
    [18, 24, 66, 88, 100],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );
  const p2Pulse = pulse(frame, interactiveCue, 54);
  const p3Pulse = pulse(frame, specsCue, 72);
  const overload = frame >= trappedCue;

  const activeTone = frame >= b4.start ? "emerald" : frame >= b3.start ? "cyan" : overload ? "rose" : "cyan";

  return (
    <Stage chapterIndex="02" chapterTitle={chapter.title} tone={activeTone}>
      {/* Beat 2 SFX (no intro whoosh — chapter starts under brand sting wipe-out) */}
      <Sfx name="pop-in" from={interactiveCue} volume={0.3} />
      <Sfx name="data-blip" from={threeCue} volume={0.32} />
      <Sfx name="error-buzz" from={trappedCue} volume={0.28} />
      <Sfx name="thud-low" from={attentionCue} volume={0.34} />

      {/* Beat 3 SFX */}
      <Sfx name="pop-in" from={designerCue} volume={0.28} />
      <Sfx name="click-subtle" from={specsCue} volume={0.3} />
      <Sfx name="data-blip" from={isolatedCue} volume={0.32} />
      <Sfx name="magnetic-snap" from={ruthlesslyCue} volume={0.32} />
      <Sfx name="chime-positive" from={queueCue} durationInFrames={36} volume={0.3} />

      {/* Beat 4 SFX */}
      <Sfx name="slide" from={advantageCue} durationInFrames={26} volume={0.25} />
      <Sfx name="pop-in" from={mechanicalCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={judgmentCue} volume={0.3} />
      <Sfx name="chime-positive" from={studioCue} durationInFrames={38} volume={0.3} />

      {/* BEAT 2: The Craftsman Ceiling (No SectionTitle — Full-Canvas Topology) */}
      <SceneBeat window={w2}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            gap: 32,
            height: 860,
            justifyContent: "space-between",
          }}
        >
          <div style={{ display: "grid", gridTemplateColumns: "0.9fr 1.1fr", gap: 48, flex: 1, alignItems: "center" }}>
            {/* Left: Single Interactive Chat Loop */}
            <div style={slideUpStyle(frame, fps, b2.start + 4, 18)}>
              <div style={{ display: "flex", flexDirection: "column", gap: 22, opacity: frame >= threeCue ? 0.55 : 1 }}>
                <Pill tone="cyan" size="md">
                  <MessageSquare size={18} />
                  1 TASK · INTERACTIVE PAIR LOOP
                </Pill>

                <div style={{ position: "relative", height: 420 }}>
                  <svg width={700} height={420} viewBox="0 0 700 420">
                    {/* Top forward arc: You -> Agent */}
                    <SvgPathDraw
                      d="M 190 165 C 280 95, 410 95, 495 165"
                      progress={progressBetween(frame, b2.start + 12, interactiveCue + 24)}
                      tone="cyan"
                      strokeWidth={3.5}
                    />
                    {/* Bottom return arc: Agent -> You */}
                    <SvgPathDraw
                      d="M 495 255 C 410 325, 280 325, 190 255"
                      progress={progressBetween(frame, b2.start + 18, interactiveCue + 30)}
                      tone="emerald"
                      strokeWidth={3.5}
                    />
                    <text
                      x={342}
                      y={96}
                      textAnchor="middle"
                      fill={TOKENS.colors.accent}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize={16}
                      fontWeight={700}
                    >
                      Prompt + Context
                    </text>
                    <text
                      x={342}
                      y={336}
                      textAnchor="middle"
                      fill={TOKENS.colors.accentEmerald}
                      fontFamily={TOKENS.fonts.mono}
                      fontSize={16}
                      fontWeight={700}
                    >
                      Diff + Error Logs
                    </text>
                  </svg>

                  <div
                    style={{
                      position: "absolute",
                      left: 24,
                      top: 152,
                      width: 170,
                      height: 118,
                      borderRadius: 20,
                      backgroundColor: TOKENS.colors.surface,
                      border: `2px solid ${TOKENS.colors.accent}`,
                      boxShadow: `0 0 28px ${TOKENS.colors.accentGlow}`,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 8,
                    }}
                  >
                    <User size={34} color={TOKENS.colors.accent} />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700 }}>
                      You
                    </span>
                  </div>

                  <div
                    style={{
                      position: "absolute",
                      left: 492,
                      top: 152,
                      width: 186,
                      height: 118,
                      borderRadius: 20,
                      backgroundColor: TOKENS.colors.surface,
                      border: `2px solid ${TOKENS.colors.accentEmerald}`,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 8,
                    }}
                  >
                    <Terminal size={32} color={TOKENS.colors.accentEmerald} />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700 }}>
                      1 Agent
                    </span>
                  </div>
                </div>
              </div>
            </div>

            {/* Right: 3 Competing Tabs -> Human Dispatcher Overload */}
            <div style={slideUpStyle(frame, fps, b2.start + 10, 18)}>
              <div style={{ display: "flex", flexDirection: "column", gap: 22, opacity: frame >= threeCue ? 1 : 0.24 }}>
                <Pill tone={overload ? "rose" : "amber"} size="md">
                  <RefreshCw size={18} />
                  3+ TASKS · TAB-SWITCHING TRAP
                </Pill>

                <div style={{ position: "relative", height: 420 }}>
                  <svg width={880} height={420} viewBox="0 0 880 420">
                    {[72, 210, 348].map((ty, idx) => (
                      <g key={ty}>
                        <SvgLink
                          x1={230}
                          y1={210}
                          x2={505}
                          y2={ty}
                          progress={progressBetween(frame, threeCue + idx * 8, threeCue + 28 + idx * 8)}
                          tone={overload ? "rose" : "amber"}
                          strokeWidth={3}
                          dashed
                          arrow
                        />
                        {frame >= threeCue ? (
                          <SvgPacket
                            x1={505}
                            y1={ty}
                            x2={230}
                            y2={210}
                            progress={(p2Pulse + idx * 0.33) % 1}
                            tone={overload ? "rose" : "amber"}
                            radius={8}
                          />
                        ) : null}
                      </g>
                    ))}
                  </svg>

                  {/* Center Human Dispatcher node under load */}
                  <div
                    style={{
                      position: "absolute",
                      left: 14,
                      top: 136,
                      width: 214,
                      height: 148,
                      borderRadius: 24,
                      backgroundColor: overload ? "rgba(251, 113, 133, 0.16)" : TOKENS.colors.surface,
                      border: `2.5px solid ${overload ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm}`,
                      boxShadow: overload ? `0 0 38px ${TOKENS.colors.accentRoseGlow}` : "none",
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center",
                      gap: 8,
                    }}
                  >
                    <User size={36} color={overload ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm} />
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700 }}>
                      You = Bottleneck
                    </span>
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 13,
                        fontWeight: 700,
                        color: overload ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm,
                      }}
                    >
                      {overload ? "CONTEXT OVERFLOW" : "DISPATCHING..."}
                    </span>
                  </div>

                  {/* 3 Competing Terminal Tabs */}
                  {[
                    { title: "Tab 1 · Auth Fix", alert: "Waiting for log paste...", y: 20 },
                    { title: "Tab 2 · Billing UI", alert: "Wrong CSS token used", y: 158 },
                    { title: "Tab 3 · DB Cache", alert: "Test failed — approve?", y: 296 },
                  ].map((tab, idx) => {
                    const sp = springAt(frame, fps, threeCue + idx * 6);
                    return (
                      <div
                        key={tab.title}
                        style={{
                          position: "absolute",
                          left: 512,
                          top: tab.y,
                          width: 344,
                          padding: "16px 20px",
                          borderRadius: 16,
                          backgroundColor: TOKENS.colors.surface,
                          border: `1.5px solid ${overload ? TONE_STYLES.rose.border : TONE_STYLES.amber.border}`,
                          transform: `translateX(${interpolate(sp, [0, 1], [18, 0])}px)`,
                        }}
                      >
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                          {tab.title}
                        </div>
                        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: overload ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm, marginTop: 4 }}>
                          {tab.alert}
                        </div>
                      </div>
                    );
                  })}
                </div>
              </div>
            </div>
          </div>

          {/* Bottom Attention Saturation Meter */}
          <div style={{ maxWidth: 1180, width: "100%", margin: "0 auto" }}>
            <MeterBar
              label="Human Attention & Context-Switching Load"
              percent={loadPercent}
              tone={loadPercent > 80 ? "rose" : loadPercent > 45 ? "amber" : "cyan"}
              valueLabel={loadPercent >= 98 ? "SATURATED · 100%" : `${Math.round(loadPercent)}%`}
              height={32}
            />
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 3: The 4-Stage Solo Factory Closed Polygon Loop (No SectionTitle) */}
      <SceneBeat window={w3}>
        <div style={{ position: "relative", width: 1760, height: 860 }}>
          {/* Orthogonal 4-Node Closed Polygon SVG (no overlapping forward/return arrows) */}
          <svg width={1760} height={860} viewBox="0 0 1760 860" style={{ position: "absolute", inset: 0 }}>
            {/* 01 -> 02 (top horizontal) */}
            <SvgLink
              x1={680}
              y1={195}
              x2={1060}
              y2={195}
              progress={progressBetween(frame, specsCue, specsCue + 30)}
              tone="cyan"
              strokeWidth={4}
              arrow
            />
            {/* 02 -> 03 (right vertical) */}
            <SvgLink
              x1={1340}
              y1={300}
              x2={1340}
              y2={530}
              progress={progressBetween(frame, isolatedCue, isolatedCue + 30)}
              tone="cyan"
              strokeWidth={4}
              arrow
            />
            {/* 03 -> 04 (bottom horizontal) */}
            <SvgLink
              x1={1060}
              y1={640}
              x2={680}
              y2={640}
              progress={progressBetween(frame, queueCue - 12, queueCue + 18)}
              tone="emerald"
              strokeWidth={4}
              arrow
            />
            {/* 04 -> 01 (left vertical — human direction loop) */}
            <SvgLink
              x1={400}
              y1={530}
              x2={400}
              y2={300}
              progress={progressBetween(frame, queueCue + 8, queueCue + 36)}
              tone="cyan"
              strokeWidth={3}
              dashed
              arrow
            />

            {/* Self-healing outer repair arc from 03 back to 02 (outside right edge, zero overlap) */}
            <SvgPathDraw
              d="M 1625 615 L 1710 615 L 1710 215 L 1632 215"
              progress={progressBetween(frame, ruthlesslyCue, ruthlesslyCue + 32)}
              tone="amber"
              strokeWidth={3.5}
            />
            {frame >= ruthlesslyCue + 24 ? (
              <polygon points="1624,215 1638,207 1638,223" fill={TOKENS.colors.accentWarm} />
            ) : null}
            <text
              x={1726}
              y={420}
              textAnchor="middle"
              transform="rotate(90 1726 420)"
              fill={TOKENS.colors.accentWarm}
              fontFamily={TOKENS.fonts.mono}
              fontSize={16}
              fontWeight={700}
              opacity={fadeIn(frame, ruthlesslyCue + 10, 12)}
            >
              FAIL → AUTO-REPAIR RETRY
            </text>

            {/* Left return label */}
            <text
              x={374}
              y={420}
              textAnchor="middle"
              transform="rotate(-90 374 420)"
              fill={TOKENS.colors.textSecondary}
              fontFamily={TOKENS.fonts.mono}
              fontSize={15}
              fontWeight={700}
              opacity={fadeIn(frame, queueCue, 14)}
            >
              NEXT PRIORITY SPEC
            </text>

            {/* Animated packets circulating cleanly */}
            {frame >= specsCue + 10 ? (
              <SvgPacket x1={680} y1={195} x2={1060} y2={195} progress={p3Pulse} tone="cyan" radius={8} />
            ) : null}
            {frame >= isolatedCue + 10 ? (
              <SvgPacket x1={1340} y1={300} x2={1340} y2={530} progress={(p3Pulse + 0.25) % 1} tone="cyan" radius={8} />
            ) : null}
            {frame >= queueCue ? (
              <SvgPacket x1={1060} y1={640} x2={680} y2={640} progress={(p3Pulse + 0.5) % 1} tone="emerald" radius={8} />
            ) : null}
          </svg>

          {/* Center Watermark Emblem */}
          <div
            style={{
              position: "absolute",
              left: 690,
              top: 345,
              width: 380,
              textAlign: "center",
              opacity: fadeIn(frame, designerCue, 16),
            }}
          >
            <div
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 16,
                fontWeight: 700,
                letterSpacing: "0.14em",
                color: TOKENS.colors.textMuted,
              }}
            >
              CLOSED-LOOP ARCHITECTURE
            </div>
            <div
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 40,
                fontWeight: 700,
                color: TOKENS.colors.textPrimary,
                marginTop: 6,
              }}
            >
              4 Factory Stations
            </div>
          </div>

          {/* The 4 Station Nodes */}
          {[
            {
              num: "01",
              title: "Spec Intake",
              sub: "Scoped PRDs · AGENTS.md · Clear acceptance criteria",
              tone: "cyan" as const,
              left: 120,
              top: 90,
              active: frame >= specsCue,
            },
            {
              num: "02",
              title: "Isolated Workers",
              sub: "Git worktrees · Docker pods · Model routing",
              tone: "cyan" as const,
              left: 1060,
              top: 90,
              active: frame >= isolatedCue,
            },
            {
              num: "03",
              title: "Verify Harness",
              sub: "Deterministic CI · Holdout twins · Clean AI review",
              tone: "amber" as const,
              left: 1060,
              top: 535,
              active: frame >= ruthlesslyCue,
            },
            {
              num: "04",
              title: "Calm Merge Queue",
              sub: "Pre-vetted green PRs · Fast morning decisions",
              tone: "emerald" as const,
              left: 120,
              top: 535,
              active: frame >= queueCue,
            },
          ].map((node) => {
            const nt = TONE_STYLES[node.tone];
            return (
              <div
                key={node.num}
                style={{
                  position: "absolute",
                  left: node.left,
                  top: node.top,
                  width: 560,
                  height: 210,
                  borderRadius: 24,
                  padding: "26px 30px",
                  backgroundColor: node.active ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted,
                  border: `2.5px solid ${node.active ? nt.main : TOKENS.colors.border}`,
                  boxShadow: node.active ? `0 0 36px ${nt.glow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "center",
                  gap: 10,
                  opacity: node.active ? 1 : 0.42,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 22,
                      fontWeight: 800,
                      color: nt.main,
                      backgroundColor: nt.bg,
                      border: `1.5px solid ${nt.border}`,
                      padding: "6px 14px",
                      borderRadius: 12,
                    }}
                  >
                    {node.num}
                  </span>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 34,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {node.title}
                  </span>
                </div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 17,
                    color: TOKENS.colors.textSecondary,
                    lineHeight: 1.4,
                  }}
                >
                  {node.sub}
                </div>
              </div>
            );
          })}
        </div>
      </SceneBeat>

      {/* BEAT 4: Taste vs. Throughput (Spacious Thesis Beat, keepAtEnd: true) */}
      <SceneBeat window={w4}>
        <div style={{ display: "flex", flexDirection: "column", height: 840, justifyContent: "space-between" }}>
          <SectionTitle
            title="Own the Taste. Automate the Grind."
            tone="cyan"
            align="center"
            style={{ marginBottom: 16 }}
          />

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1fr 4px 1fr",
              gap: 64,
              alignItems: "center",
              flex: 1,
            }}
          >
            {/* Left Unboxed Column: Solo Builder */}
            <div style={slideUpStyle(frame, fps, b4.start + 6, 20)}>
              <div style={{ display: "flex", flexDirection: "column", gap: 28, opacity: frame >= advantageCue ? 1 : 0.4 }}>
                <Pill tone="cyan" size="lg" style={{ alignSelf: "flex-start" }}>
                  SOLO BUILDER OWNS
                </Pill>
                {[
                  { icon: Compass, label: "Product Taste & Direction", desc: "What is actually worth building next" },
                  { icon: Layers, label: "System Architecture", desc: "Boundaries, data models, and repo contracts" },
                  { icon: CheckCircle2, label: "Final Merge Judgment", desc: "Fast high-leverage review on green diffs" },
                ].map((item) => (
                  <div key={item.label} style={{ display: "flex", alignItems: "flex-start", gap: 20 }}>
                    <div
                      style={{
                        width: 54,
                        height: 54,
                        borderRadius: 16,
                        backgroundColor: TONE_STYLES.cyan.bg,
                        border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <item.icon size={28} color={TOKENS.colors.accent} />
                    </div>
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                        {item.label}
                      </div>
                      <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                        {item.desc}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* Center Glowing Beam */}
            <div
              style={{
                width: 4,
                height: "78%",
                borderRadius: 999,
                background: `linear-gradient(180deg, ${TOKENS.colors.accent}, ${TOKENS.colors.accentEmerald})`,
                boxShadow: frame >= judgmentCue ? `0 0 28px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= judgmentCue ? 1 : 0.35,
              }}
            />

            {/* Right Unboxed Column: AI Factory */}
            <div style={slideUpStyle(frame, fps, b4.start + 12, 20)}>
              <div style={{ display: "flex", flexDirection: "column", gap: 28, opacity: frame >= mechanicalCue ? 1 : 0.32 }}>
                <Pill tone="emerald" size="lg" style={{ alignSelf: "flex-start" }}>
                  FACTORY AUTOMATES
                </Pill>
                {[
                  { icon: Cpu, label: "Mechanical Implementation", desc: "Scoped feature code across isolated branches" },
                  { icon: Wrench, label: "Repetitive Test Suites", desc: "Unit tests, edge cases, and build checks" },
                  { icon: RefreshCw, label: "Overnight Bug Chasing", desc: "Capped CI retry loops while you sleep" },
                ].map((item) => (
                  <div key={item.label} style={{ display: "flex", alignItems: "flex-start", gap: 20 }}>
                    <div
                      style={{
                        width: 54,
                        height: 54,
                        borderRadius: 16,
                        backgroundColor: TONE_STYLES.emerald.bg,
                        border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <item.icon size={28} color={TOKENS.colors.accentEmerald} />
                    </div>
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                        {item.label}
                      </div>
                      <div style={{ fontSize: 20, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                        {item.desc}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* Bottom Leverage Callout */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 24,
              opacity: 0.25 + fadeIn(frame, studioCue, 14) * 0.75,
            }}
          >
            <Pill tone="emerald" size="lg">
              1 LAPTOP + MODEST TOKEN BUDGET → SMALL STUDIO OUTPUT
            </Pill>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
