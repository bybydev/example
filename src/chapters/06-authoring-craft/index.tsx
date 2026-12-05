import React from "react";
import { AlertOctagon, CheckCircle2, Lock, Sliders, XCircle } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  progressBetween,
  pulse,
  sceneWindow,
  springAt,
} from "../../ui/motion";
import { GaugeRing, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const AuthoringCraftChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p17 = clips[0];
  const p18 = clips[1];
  const p19 = clips[2];
  const p20 = clips[3];

  const b17 = clipRange(p17, chapter.startFrame, 0, 800);
  const b18 = clipRange(p18, chapter.startFrame, b17.end, 780);
  const b19 = clipRange(p19, chapter.startFrame, b18.end, 820);
  const b20 = clipRange(p20, chapter.startFrame, b19.end, 780);

  const w17 = sceneWindow(frame, b17.start, b17.end);
  const w18 = sceneWindow(frame, b18.start, b18.end);
  const w19 = sceneWindow(frame, b19.start, b19.end);
  const w20 = sceneWindow(frame, b20.start, b20.end, { keepAtEnd: true });

  // Beat 17 cues
  const vagueCue = cueFrame(p17, "vague", 140, chapter.startFrame);
  const intentsCue = cueFrame(p17, "intents", 440, chapter.startFrame);
  const boundariesCue = cueFrame(p17, "boundaries", 540, chapter.startFrame);
  const sharpCue = cueFrame(p17, "sharp", 700, chapter.startFrame);

  // Beat 18 cues
  const heuristicsCue = cueFrame(p18, "heuristics", 290, chapter.startFrame);
  const templatesCue = cueFrame(p18, "templates", 490, chapter.startFrame);
  const fragileCue = cueFrame(p18, "fragile", 590, chapter.startFrame);

  // Beat 19 cues
  const guaranteeCue = cueFrame(p19, "guarantee", 240, chapter.startFrame);
  const validatorCue = cueFrame(p19, "validator", 520, chapter.startFrame);
  const structuredCue = cueFrame(p19, "structured", 630, chapter.startFrame);
  const autoCue = cueFrame(p19, "automatically", 750, chapter.startFrame);

  // Beat 20 cues
  const novelCue = cueFrame(p20, "novel", 200, chapter.startFrame);
  const catchallCue = cueFrame(p20, "catchall", 320, chapter.startFrame);
  const verifyCue = cueFrame(p20, "verification", 430, chapter.startFrame);
  const testingCue = cueFrame(p20, "testing", 530, chapter.startFrame);
  const evalsCue = cueFrame(p20, "evals", 640, chapter.startFrame);

  // Beat 18 slider position (0.16 -> 0.50 -> 0.84)
  const sliderToMid = springAt(frame, fps, templatesCue, { damping: 16, stiffness: 120 });
  const sliderToLow = springAt(frame, fps, fragileCue, { damping: 16, stiffness: 120 });
  const sliderPos = 0.16 + sliderToMid * 0.34 + sliderToLow * 0.34;
  const sliderColor =
    frame >= fragileCue
      ? TOKENS.colors.accentEmerald
      : frame >= templatesCue
        ? TOKENS.colors.accentWarm
        : TOKENS.colors.accent;

  // Beat 19 self-healing loop edges (4-node rectangle)
  const healEdge1 = progressBetween(frame, validatorCue - 6, validatorCue + 14);
  const healEdge2 = progressBetween(frame, structuredCue - 6, structuredCue + 14);
  const healEdge3 = progressBetween(frame, autoCue - 14, autoCue + 6);
  const healEdge4 = progressBetween(frame, autoCue, autoCue + 18);

  // Beat 20 eval gauges
  const evalProgress = progressBetween(frame, evalsCue, evalsCue + 38);

  return (
    <Stage chapterIndex="06" chapterTitle="Designing Great Skills" tone="amber">
      {/* Beat 17 SFX */}
      <Sfx name="error-buzz" from={vagueCue} volume={0.28} />
      <Sfx name="slide" from={intentsCue} durationInFrames={30} volume={0.28} />
      <Sfx name="marker-draw" from={boundariesCue} volume={0.3} />
      <Sfx name="success-ding" from={sharpCue} durationInFrames={36} volume={0.32} />

      {/* Beat 18 SFX */}
      <Sfx name="pop-in" from={heuristicsCue} volume={0.3} />
      <Sfx name="click-subtle" from={templatesCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={fragileCue} volume={0.34} />

      {/* Beat 19 SFX */}
      <Sfx name="tape-stop" from={guaranteeCue} durationInFrames={30} volume={0.26} />
      <Sfx name="magnetic-snap" from={validatorCue} volume={0.34} />
      <Sfx name="data-blip" from={structuredCue} volume={0.3} />
      <Sfx name="success-ding" from={autoCue} durationInFrames={36} volume={0.32} />

      {/* Beat 20 SFX */}
      <Sfx name="error-buzz" from={novelCue} volume={0.24} />
      <Sfx name="click-subtle" from={catchallCue} volume={0.28} />
      <Sfx name="click-subtle" from={verifyCue} volume={0.28} />
      <Sfx name="click-subtle" from={testingCue} volume={0.28} />
      <Sfx name="chime-positive" from={evalsCue} durationInFrames={46} volume={0.32} />

      {/* BEAT 17: Weak vs. Sharp Trigger Descriptions */}
      <SceneBeat window={w17}>
        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 44, alignItems: "start" }}>
          {/* Left: Weak Description */}
          <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
              <XCircle size={32} color={TOKENS.colors.accentRose} />
              <span
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 32,
                  fontWeight: 700,
                  color: TOKENS.colors.accentRose,
                }}
              >
                Weak Description
              </span>
            </div>

            <CodePanel
              title="SKILL.md · BEFORE"
              badge="ZERO SIGNAL"
              tone="rose"
              fontSize={20}
              lines={[
                { text: "---" },
                { text: "name: pdf-invoice" },
                {
                  text: "description: Helps with documents and reports.",
                  tone: "rose",
                  highlight: frame >= vagueCue,
                },
                { text: "---" },
              ]}
            />

            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              {[
                { prompt: '"Export Q4 invoice PDF from CSV"', res: "MISSED", bad: true },
                { prompt: '"Edit project README.md"', res: "FALSE TRIGGER!", bad: true },
                { prompt: '"Format quarterly client report"', res: "UNRELIABLE", bad: true },
              ].map((row) => (
                <div
                  key={row.prompt}
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    padding: "14px 18px",
                    borderRadius: 14,
                    backgroundColor: frame >= vagueCue ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.03)",
                    border: `1.5px solid ${
                      frame >= vagueCue ? TONE_STYLES.rose.border : TOKENS.colors.border
                    }`,
                  }}
                >
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textPrimary }}>
                    {row.prompt}
                  </span>
                  <Pill tone="rose" size="sm">
                    {row.res}
                  </Pill>
                </div>
              ))}
            </div>
          </div>

          {/* Right: Sharp Description */}
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              gap: 22,
              opacity: frame >= intentsCue ? 1 : 0.36,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
              <CheckCircle2 size={32} color={TOKENS.colors.accentEmerald} />
              <span
                style={{
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 32,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                Sharp Routing Description
              </span>
            </div>

            <CodePanel
              title="SKILL.md · AFTER"
              badge="HIGH PRECISION"
              tone="emerald"
              fontSize={19}
              lines={[
                { text: "---" },
                { text: "name: pdf-invoice" },
                { text: "description: >", tone: "emerald" },
                {
                  text: "  Generate branded PDF invoices and client",
                  tone: "cyan",
                  highlight: frame >= intentsCue,
                },
                {
                  text: "  reports from CSV or JSON billing data.",
                  tone: "cyan",
                  highlight: frame >= intentsCue,
                },
                {
                  text: "  Skip for plain Markdown notes or READMEs.",
                  tone: "emerald",
                  highlight: frame >= boundariesCue,
                },
                { text: "---" },
              ]}
            />

            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              {[
                { prompt: '"Export Q4 invoice PDF from CSV"', res: "HIT ✓", tone: "emerald" as const },
                { prompt: '"Edit project README.md"', res: "SKIPPED ✓", tone: "cyan" as const },
                { prompt: '"Format quarterly client report"', res: "HIT ✓", tone: "emerald" as const },
              ].map((row) => {
                const t = TONE_STYLES[row.tone];
                return (
                  <div
                    key={row.prompt}
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      padding: "14px 18px",
                      borderRadius: 14,
                      backgroundColor: frame >= sharpCue ? t.bg : "rgba(255,255,255,0.03)",
                      border: `1.5px solid ${frame >= sharpCue ? t.border : TOKENS.colors.border}`,
                    }}
                  >
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textPrimary }}>
                      {row.prompt}
                    </span>
                    <Pill tone={row.tone} size="sm">
                      {row.res}
                    </Pill>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 18: Degrees of Freedom Spectrum Slider */}
      <SceneBeat window={w18}>
        <div style={{ display: "flex", flexDirection: "column", gap: 48 }}>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <Sliders size={34} color={sliderColor} />
              <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 40, fontWeight: 700 }}>
                Degrees of Freedom Spectrum
              </span>
            </div>
            <Pill
              tone={frame >= fragileCue ? "emerald" : frame >= templatesCue ? "amber" : "cyan"}
              size="md"
            >
              Match strictness to task fragility
            </Pill>
          </div>

          {/* Wide Animated Track */}
          <div style={{ position: "relative", height: 96, display: "flex", alignItems: "center" }}>
            <div
              style={{
                width: "100%",
                height: 22,
                borderRadius: 999,
                background: `linear-gradient(90deg, ${TOKENS.colors.accent} 0%, ${TOKENS.colors.accentWarm} 50%, ${TOKENS.colors.accentEmerald} 100%)`,
                opacity: 0.35,
              }}
            />
            <div
              style={{
                position: "absolute",
                left: `${sliderPos * 100}%`,
                transform: "translateX(-50%)",
                width: 68,
                height: 68,
                borderRadius: "50%",
                backgroundColor: TOKENS.colors.surface,
                border: `4px solid ${sliderColor}`,
                boxShadow: `0 0 36px ${sliderColor}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              {frame >= fragileCue ? (
                <Lock size={28} color={TOKENS.colors.accentEmerald} />
              ) : (
                <div
                  style={{
                    width: 22,
                    height: 22,
                    borderRadius: "50%",
                    backgroundColor: sliderColor,
                  }}
                />
              )}
            </div>
          </div>

          {/* 3 Station Columns */}
          <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 36 }}>
            {[
              {
                zone: "HIGH FREEDOM",
                tone: "cyan" as const,
                active: frame >= heuristicsCue && frame < templatesCue,
                reached: frame >= heuristicsCue,
                approach: "Heuristics & Quality Goals",
                example: "Architecture & PR Reviews",
                note: "Multiple valid solutions — let the model reason freely.",
              },
              {
                zone: "MEDIUM FREEDOM",
                tone: "amber" as const,
                active: frame >= templatesCue && frame < fragileCue,
                reached: frame >= templatesCue,
                approach: "Parameterized Templates",
                example: "API Endpoint Scaffolding",
                note: "Preferred conventions with room for local adaptation.",
              },
              {
                zone: "LOW FREEDOM",
                tone: "emerald" as const,
                active: frame >= fragileCue,
                reached: frame >= fragileCue,
                approach: "Exact Scripts · Zero Guesswork",
                example: "SQL Migrations & PDF Forms",
                note: "Fragile high-stakes ops — lock down every command.",
              },
            ].map((st) => {
              const t = TONE_STYLES[st.tone];
              return (
                <div
                  key={st.zone}
                  style={{
                    padding: "30px 28px",
                    borderRadius: 24,
                    backgroundColor: st.active ? TOKENS.colors.surface : "rgba(28,40,66,0.45)",
                    border: `2px solid ${st.active ? t.main : st.reached ? t.border : TOKENS.colors.border}`,
                    boxShadow: st.active ? `0 0 42px ${t.glow}` : "none",
                    opacity: st.reached ? (st.active ? 1 : 0.72) : 0.35,
                    display: "flex",
                    flexDirection: "column",
                    gap: 14,
                  }}
                >
                  <Pill tone={st.tone} size="sm" style={{ alignSelf: "flex-start" }}>
                    {st.zone}
                  </Pill>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>
                    {st.approach}
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: t.main, fontWeight: 700 }}>
                    e.g. {st.example}
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, lineHeight: 1.45 }}>
                    {st.note}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 19: Offloading Determinism to Scripts (Self-Healing 4-Node Loop) */}
      <SceneBeat window={w19}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.78fr 1.22fr",
            gap: 44,
            alignItems: "center",
            height: 760,
          }}
        >
          {/* Left: Brittle Prompt Prose Crossed Out */}
          <div style={{ position: "relative" }}>
            <CodePanel
              title="Fragile Prompt Prose"
              badge="FLAKY"
              tone="rose"
              fontSize={18}
              lines={[
                { text: "## Formatting Rules", tone: "rose" },
                { text: "- ALWAYS count every CSV column" },
                { text: "- NEVER overflow 72pt PDF margins" },
                { text: "- Double-check SHA256 checksums" },
                { text: "- Verify row totals manually" },
                { text: "- Make sure no links return 404" },
                { text: "- Please do not forget any step!" },
              ]}
            />
            {frame >= guaranteeCue ? (
              <svg
                width="100%"
                height="100%"
                viewBox="0 0 580 340"
                style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
              >
                <line x1={26} y1={28} x2={554} y2={312} stroke={TOKENS.colors.accentRose} strokeWidth={8} strokeLinecap="round" opacity={0.85} />
                <line x1={554} y1={28} x2={26} y2={312} stroke={TOKENS.colors.accentRose} strokeWidth={8} strokeLinecap="round" opacity={0.85} />
              </svg>
            ) : null}
            <div
              style={{
                marginTop: 18,
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 36,
                fontWeight: 700,
                color: TOKENS.colors.accentRose,
                textAlign: "center",
                opacity: frame >= guaranteeCue ? 1 : 0.25,
              }}
            >
              Use code for deterministic checks!
            </div>
          </div>

          {/* Right: 4-Node Rectangular Self-Correction Loop */}
          <div style={{ position: "relative", height: 640 }}>
            <svg
              width={1020}
              height={640}
              viewBox="0 0 1020 640"
              style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
            >
              <SvgLink x1={430} y1={130} x2={560} y2={130} progress={healEdge1} tone="cyan" strokeWidth={4} arrow />
              <SvgLink x1={790} y1={230} x2={790} y2={380} progress={healEdge2} tone="amber" strokeWidth={4} arrow />
              <SvgPacket
                x1={790}
                y1={230}
                x2={790}
                y2={380}
                progress={frame >= structuredCue ? pulse(frame, structuredCue, 48) : 0}
                tone="amber"
              />
              <SvgLink x1={560} y1={485} x2={430} y2={485} progress={healEdge3} tone="emerald" strokeWidth={4} arrow />
              <SvgLink x1={215} y1={380} x2={215} y2={230} progress={healEdge4} tone="emerald" strokeWidth={4} arrow />
            </svg>

            <div style={{ position: "absolute", left: 10, top: 44, width: 410 }}>
              <NodeBox
                tag="1 · AGENT JUDGMENT"
                title="Draft Artifact"
                subtitle="Model handles structure, copy & edge reasoning."
                tone="cyan"
                glow
              />
            </div>

            <div style={{ position: "absolute", right: 10, top: 44, width: 430 }}>
              <NodeBox
                tag="2 · DETERMINISTIC CODE"
                title="scripts/verify.py"
                subtitle="20-line validator checks schema, math & margins."
                tone="emerald"
                glow={frame >= validatorCue}
              />
            </div>

            <div style={{ position: "absolute", right: 10, bottom: 52, width: 430 }}>
              <NodeBox
                tag="3 · STRUCTURED FEEDBACK"
                title='{"line": 12, "err": "overflow"}'
                subtitle="Exact machine-readable error pinpoints the bug."
                tone="amber"
                glow={frame >= structuredCue}
              />
            </div>

            <div style={{ position: "absolute", left: 10, bottom: 52, width: 410 }}>
              <NodeBox
                tag="4 · SELF-HEALING PASS"
                title={frame >= autoCue ? "Auto-Patched & PASS ✓" : "Targeted Patch"}
                subtitle="Agent repairs line 12 and re-runs validator cleanly."
                tone="emerald"
                glow={frame >= autoCue}
              />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 20: Four Anti-Patterns + Skill Eval Suite (keepAtEnd) */}
      <SceneBeat window={w20}>
        <div style={{ display: "flex", flexDirection: "column", gap: 38 }}>
          {/* Top 2x2 Anti-Patterns */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 24 }}>
            {[
              {
                num: "01",
                title: "The 2,000-Line Novel",
                desc: "Dumping every detail inline destroys Tier 2 token efficiency.",
                active: frame >= novelCue,
              },
              {
                num: "02",
                title: "Kitchen-Sink Catchall",
                desc: "Cramming 5 unrelated workflows into one skill ruins routing.",
                active: frame >= catchallCue,
              },
              {
                num: "03",
                title: "No Verification Step",
                desc: "Omitting scripts or exit checks lets silent bugs ship.",
                active: frame >= verifyCue,
              },
              {
                num: "04",
                title: "Untested Triggers",
                desc: "Merging without testing real prompts invites false fires.",
                active: frame >= testingCue,
              },
            ].map((item) => (
              <div
                key={item.num}
                style={{
                  display: "flex",
                  alignItems: "flex-start",
                  gap: 18,
                  padding: "24px 26px",
                  borderRadius: 22,
                  backgroundColor: item.active ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.03)",
                  border: `1.5px solid ${
                    item.active ? TOKENS.colors.accentRose : TOKENS.colors.border
                  }`,
                  opacity: item.active ? 1 : 0.35,
                }}
              >
                <AlertOctagon size={32} color={TOKENS.colors.accentRose} style={{ flexShrink: 0, marginTop: 2 }} />
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, color: TOKENS.colors.accentRose, marginRight: 10 }}>
                      {item.num}
                    </span>
                    {item.title}
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                    {item.desc}
                  </div>
                </div>
              </div>
            ))}
          </div>

          {/* Bottom: Skill Eval Suite Bar */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1fr auto auto auto",
              alignItems: "center",
              gap: 44,
              padding: "24px 36px",
              borderRadius: 26,
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${
                frame >= evalsCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border
              }`,
              boxShadow:
                frame >= evalsCue ? `0 0 44px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              opacity: frame >= evalsCue ? 1 : 0.32,
              transform: `translateY(${interpolate(evalProgress, [0, 1], [14, 0])}px)`,
            }}
          >
            <div>
              <Pill tone="emerald" size="sm">
                TREAT SKILLS LIKE SOFTWARE
              </Pill>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, marginTop: 10 }}>
                Lightweight Skill Evals
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                Benchmark sample prompts before merging to main.
              </div>
            </div>

            <GaugeRing percent={96} progress={evalProgress} tone="cyan" size={146} label="TRIGGER RECALL" />
            <GaugeRing percent={100} progress={evalProgress} tone="emerald" size={146} label="COMPLIANCE" />
            <GaugeRing
              percent={91}
              progress={evalProgress}
              tone="emerald"
              size={146}
              valueLabel={`-${Math.round(91 * evalProgress)}%`}
              label="TOKEN SAVINGS"
            />
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
