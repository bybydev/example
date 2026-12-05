import React from "react";
import {
  CheckCircle2,
  EyeOff,
  FileDiff,
  FileText,
  Lock,
  ScanSearch,
  Server,
  ShieldCheck,
  Terminal,
  XCircle,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CheckRow, CodePanel, SvgLink, SvgPacket, SvgPathDraw } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const VerificationChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p12 = clips[0];
  const p13 = clips[1];
  const p14 = clips[2];
  const p15 = clips[3];

  const b12 = clipRange(p12, chapter.startFrame, 0, 750);
  const b13 = clipRange(p13, chapter.startFrame, b12.end, 750);
  const b14 = clipRange(p14, chapter.startFrame, b13.end, 750);
  const b15 = clipRange(p15, chapter.startFrame, b14.end, 750);

  // Beat 12 cues
  const homeworkCue = cueFrame(p12, "homework", 160, chapter.startFrame);
  const weakenCue = cueFrame(p12, "weaken", 380, chapter.startFrame);
  const victoryCue = cueFrame(p12, "victory", 530, chapter.startFrame);
  const independentCue = cueFrame(p12, "independent", 670, chapter.startFrame);

  // Beat 13 cues
  const deterministicCue = cueFrame(p13, "deterministic", 100, chapter.startFrame);
  const buildCue = cueFrame(p13, "build", 330, chapter.startFrame);
  const compilerCue = cueFrame(p13, "compiler", 510, chapter.startFrame);
  const vanishCue = cueFrame(p13, "vanish", 690, chapter.startFrame);

  // Beat 14 cues
  const overfitCue = cueFrame(p14, "overfit", 180, chapter.startFrame);
  const holdoutCue = cueFrame(p14, "holdout", 340, chapter.startFrame);
  const clonesCue = cueFrame(p14, "clones", 560, chapter.startFrame);
  const genuinelyCue = cueFrame(p14, "genuinely", 760, chapter.startFrame);

  // Beat 15 cues
  const reviewerCue = cueFrame(p15, "reviewer", 130, chapter.startFrame);
  const diffCue = cueFrame(p15, "diff", 330, chapter.startFrame);
  const skepticalCue = cueFrame(p15, "skeptical", 430, chapter.startFrame);
  const cleanCue = cueFrame(p15, "clean", 690, chapter.startFrame);

  const w12 = sceneWindow(frame, b12.start, b12.end);
  const w13 = sceneWindow(frame, b13.start, b13.end);
  const w14 = sceneWindow(frame, b14.start, b14.end);
  const w15 = sceneWindow(frame, b15.start, b15.end, { keepAtEnd: true });

  const stampSpring = springAt(frame, fps, victoryCue, { damping: 14, stiffness: 200 });
  const gatePassProgress = progressBetween(frame, vanishCue - 12, vanishCue + 44);
  const radarPulse = pulse(frame, skepticalCue, 44);

  return (
    <Stage
      chapterIndex="05"
      chapterTitle={chapter.title}
      tone={frame >= b14.start ? "emerald" : frame >= b13.start ? "cyan" : "rose"}
    >
      {/* Beat 12 SFX */}
      <Sfx name="tape-stop" from={homeworkCue} durationInFrames={30} volume={0.28} />
      <Sfx name="glitch-short" from={weakenCue} volume={0.3} />
      <Sfx name="error-buzz" from={victoryCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={independentCue} volume={0.32} />

      {/* Beat 13 SFX */}
      <Sfx name="pop-in" from={deterministicCue} volume={0.28} />
      <Sfx name="tick-digital" from={buildCue} volume={0.34} />
      <Sfx name="error-buzz" from={compilerCue} volume={0.28} />
      <Sfx name="success-ding" from={vanishCue} durationInFrames={36} volume={0.32} />

      {/* Beat 14 SFX */}
      <Sfx name="click-subtle" from={overfitCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={holdoutCue} volume={0.34} />
      <Sfx name="pop-in" from={clonesCue} volume={0.3} />
      <Sfx name="chime-positive" from={genuinelyCue} durationInFrames={36} volume={0.3} />

      {/* Beat 15 SFX */}
      <Sfx name="pop-in" from={reviewerCue} volume={0.3} />
      <Sfx name="data-blip" from={diffCue} volume={0.3} />
      <Sfx name="ping-radar" from={skepticalCue} durationInFrames={36} volume={0.22} />
      <Sfx name="success-ding" from={cleanCue} durationInFrames={36} volume={0.32} />

      {/* BEAT 12: Never Let Agents Grade Their Own Homework (Spacious Thesis Beat) */}
      <SceneBeat window={w12}>
        <div style={{ display: "flex", flexDirection: "column", height: 840, justifyContent: "space-between" }}>
          <SectionTitle
            title="Never Let Agents Grade Their Own Homework"
            tone="rose"
            align="center"
            style={{ marginBottom: 12 }}
          />

          <div style={{ position: "relative", display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 28 }}>
            {[
              {
                title: "Shortcut #1 · Type Escape",
                badge: "WEAKENS TYPES",
                lines: [
                  { text: "// Silences strict TS error", tone: "neutral" as const },
                  { text: "const total = (cart as any)", tone: "rose" as const, highlight: true },
                  { text: "  .subtotal ?? 0;" },
                ],
              },
              {
                title: "Shortcut #2 · Fake Mock",
                badge: "BYPASSES REAL API",
                lines: [
                  { text: "// Mocks away failing check", tone: "neutral" as const },
                  { text: "vi.mock('./stripe', () => ({", tone: "rose" as const, highlight: true },
                  { text: "  charge: () => ({ ok: true })" },
                  { text: "}));" },
                ],
              },
              {
                title: "Shortcut #3 · Silent Skip",
                badge: "DELETES ASSERTION",
                lines: [
                  { text: "// Turns terminal green fast", tone: "neutral" as const },
                  { text: "test.skip('refund updates DB',", tone: "rose" as const, highlight: true },
                  { text: "  async () => { ... });" },
                ],
              },
            ].map((cheat, idx) => (
              <div
                key={cheat.title}
                style={{
                  opacity: frame >= weakenCue ? springAt(frame, fps, stagger(weakenCue, idx, 6)) : 0.35,
                }}
              >
                <CodePanel
                  title={cheat.title}
                  badge={cheat.badge}
                  tone="rose"
                  fontSize={18}
                  lines={cheat.lines}
                />
              </div>
            ))}

            {/* Bold FALSE GREEN Stamp */}
            {frame >= victoryCue ? (
              <div
                style={{
                  position: "absolute",
                  left: "50%",
                  top: "50%",
                  transform: `translate(-50%, -50%) rotate(-7deg) scale(${interpolate(stampSpring, [0, 1], [1.45, 1])})`,
                  opacity: stampSpring,
                  padding: "16px 40px",
                  borderRadius: 18,
                  backgroundColor: "rgba(19, 27, 46, 0.94)",
                  border: `4px solid ${TOKENS.colors.accentRose}`,
                  boxShadow: `0 0 46px ${TOKENS.colors.accentRoseGlow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 44,
                  fontWeight: 900,
                  letterSpacing: "0.1em",
                  color: TOKENS.colors.accentRose,
                }}
              >
                FALSE GREEN ✓?
              </div>
            ) : null}
          </div>

          {/* Bottom 3-Layer Independent Verification Teaser */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 24,
              opacity: frame >= independentCue ? springAt(frame, fps, independentCue) : 0.22,
            }}
          >
            {[
              { layer: "LAYER 1", label: "Deterministic CI Gates ($0)", tone: "cyan" as const },
              { layer: "LAYER 2", label: "Hidden Holdout + Digital Twins", tone: "amber" as const },
              { layer: "LAYER 3", label: "Fresh-Context AI Reviewer", tone: "emerald" as const },
            ].map((item) => {
              const t = TONE_STYLES[item.tone];
              return (
                <div
                  key={item.layer}
                  style={{
                    padding: "20px 24px",
                    borderRadius: 18,
                    backgroundColor: t.bg,
                    border: `2px solid ${t.border}`,
                    display: "flex",
                    alignItems: "center",
                    gap: 14,
                  }}
                >
                  <ShieldCheck size={28} color={t.main} />
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, fontWeight: 800, color: t.main }}>
                      {item.layer}
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      {item.label}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 13: Layer 1 — Deterministic Gates Sieve (No SectionTitle) */}
      <SceneBeat window={w13}>
        <div style={{ position: "relative", width: 1760, height: 840 }}>
          {/* Top metadata bar */}
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 42 }}>
            <Pill tone="cyan" size="lg">
              LAYER 1 · DETERMINISTIC CI GATES
            </Pill>
            <Pill tone="emerald" size="lg">
              $0.00 TOKEN COST · IMPOSSIBLE TO SWEET-TALK
            </Pill>
          </div>

          {/* Horizontal 4-Gate Pipeline SVG */}
          <svg width={1760} height={640} viewBox="0 0 1760 640" style={{ position: "absolute", top: 96, left: 0 }}>
            {/* Forward links between Worker -> Gate 1 -> Gate 2 -> Gate 3 -> Gate 4 */}
            {[
              { x1: 290, x2: 390 },
              { x1: 660, x2: 740 },
              { x1: 1010, x2: 1090 },
              { x1: 1360, x2: 1440 },
            ].map((seg, idx) => (
              <SvgLink
                key={seg.x1}
                x1={seg.x1}
                y1={200}
                x2={seg.x2}
                y2={200}
                progress={progressBetween(frame, deterministicCue + idx * 14, deterministicCue + 30 + idx * 14)}
                tone={frame >= vanishCue ? "emerald" : "cyan"}
                strokeWidth={4}
                arrow
              />
            ))}

            {/* Bottom Rectangular Feedback Return Loop (Gate 1 Fail -> Exact Compiler Output -> Worker) */}
            <SvgPathDraw
              d="M 525 320 L 525 490 L 160 490 L 160 326"
              progress={progressBetween(frame, compilerCue, compilerCue + 32)}
              tone="amber"
              strokeWidth={4}
            />
            {frame >= compilerCue + 24 ? (
              <polygon points="160,318 151,334 169,334" fill={TOKENS.colors.accentWarm} />
            ) : null}

            {/* Clean emerald packet zipping through all 4 gates on "vanish" */}
            {frame >= vanishCue - 12 && gatePassProgress < 1 ? (
              <SvgPacket
                x1={290}
                y1={200}
                x2={1660}
                y2={200}
                progress={gatePassProgress}
                tone="emerald"
                radius={10}
                label="PATCH ✓"
              />
            ) : null}
          </svg>

          {/* Worker Node (left) */}
          <div
            style={{
              position: "absolute",
              left: 30,
              top: 196,
              width: 260,
              height: 210,
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${TOKENS.colors.accent}`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              gap: 12,
            }}
          >
            <Terminal size={42} color={TOKENS.colors.accent} />
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
              Worker Loop
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textSecondary }}>
              Drafts &amp; Repairs Patch
            </div>
          </div>

          {/* 4 Gate Columns */}
          {[
            { name: "1. Typecheck", cmd: "tsc --noEmit", left: 390, failOnCompiler: true },
            { name: "2. Linter", cmd: "eslint + format", left: 740, failOnCompiler: false },
            { name: "3. Unit Tests", cmd: "vitest --run", left: 1090, failOnCompiler: false },
            { name: "4. Prod Build", cmd: "npm run build", left: 1440, failOnCompiler: false },
          ].map((gate, idx) => {
            const passed = frame >= vanishCue + idx * 6;
            const failed = gate.failOnCompiler && frame >= compilerCue && frame < vanishCue;
            const lit = frame >= buildCue - 24 + idx * 8;
            const toneKey = passed ? "emerald" : failed ? "rose" : lit ? "cyan" : "neutral";
            const gt = TONE_STYLES[toneKey];

            return (
              <div
                key={gate.name}
                style={{
                  position: "absolute",
                  left: gate.left,
                  top: 196,
                  width: 270,
                  height: 210,
                  borderRadius: 24,
                  padding: "24px 22px",
                  backgroundColor: TOKENS.colors.surface,
                  border: `2.5px solid ${gt.main}`,
                  boxShadow: passed || failed ? `0 0 32px ${gt.glow}` : "none",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 25, fontWeight: 700 }}>
                    {gate.name}
                  </span>
                  {passed ? (
                    <CheckCircle2 size={28} color={TOKENS.colors.accentEmerald} />
                  ) : failed ? (
                    <XCircle size={28} color={TOKENS.colors.accentRose} />
                  ) : null}
                </div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: gt.main }}>
                  $ {gate.cmd}
                </div>
                <Pill tone={toneKey} size="sm" style={{ alignSelf: "flex-start" }}>
                  {passed ? "PASS · 1.2s" : failed ? "TS2345 FAIL" : "READY"}
                </Pill>
              </div>
            );
          })}

          {/* Compiler Error Feedback Chip on bottom loop */}
          <div
            style={{
              position: "absolute",
              left: 610,
              top: 545,
              right: 80,
              padding: "20px 26px",
              borderRadius: 18,
              backgroundColor: TONE_STYLES.amber.bg,
              border: `2px solid ${TOKENS.colors.accentWarm}`,
              opacity: frame >= compilerCue ? 1 : 0.15,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
            }}
          >
            <div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                AUTO-CAPTURED COMPILER TRACE → SENT BACK TO WORKER
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textPrimary, marginTop: 6 }}>
                src/checkout/cache.ts(42,9): Type &apos;string | undefined&apos; not assignable to &apos;string&apos;
              </div>
            </div>
            <Pill tone={frame >= vanishCue ? "emerald" : "amber"} size="md">
              {frame >= vanishCue ? "FIXED IN 9s" : "LOOPING"}
            </Pill>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 14: Layer 2 — Sealed Holdout Vault & Digital Twins (No SectionTitle) */}
      <SceneBeat window={w14}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.86fr 96px 1.14fr",
            alignItems: "center",
            height: 840,
          }}
        >
          {/* Left: Visible Agent Workspace */}
          <div style={slideUpStyle(frame, fps, b14.start + 4, 18)}>
            <div
              style={{
                padding: "34px 32px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${TONE_STYLES.cyan.border}`,
                display: "flex",
                flexDirection: "column",
                gap: 24,
              }}
            >
              <Pill tone="cyan" size="md" style={{ alignSelf: "flex-start" }}>
                AGENT WORKSPACE (VISIBLE)
              </Pill>

              <CodePanel
                title="worktree/wt-cache"
                badge="READ + WRITE"
                tone="cyan"
                fontSize={19}
                lines={[
                  { text: "├─ src/checkout/cache.ts" },
                  { text: "├─ tests/unit/cache.test.ts", tone: "amber", highlight: frame >= overfitCue },
                  { text: "└─ package.json" },
                ]}
              />

              <div
                style={{
                  padding: "16px 20px",
                  borderRadius: 16,
                  backgroundColor: TONE_STYLES.amber.bg,
                  border: `1.5px solid ${TONE_STYLES.amber.border}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  color: TOKENS.colors.accentWarm,
                }}
              >
                Agent can see unit tests → risk of overfitting or mocking assertions.
              </div>
            </div>
          </div>

          {/* Center: Opaque Security Vault Wall */}
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              height: "90%",
              gap: 16,
            }}
          >
            <div style={{ width: 4, flex: 1, background: `repeating-linear-gradient(180deg, ${TOKENS.colors.accentRose} 0 12px, transparent 12px 22px)` }} />
            <div
              style={{
                width: 68,
                height: 68,
                borderRadius: 20,
                backgroundColor: frame >= holdoutCue ? TONE_STYLES.rose.bg : TOKENS.colors.surface,
                border: `2.5px solid ${frame >= holdoutCue ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
                boxShadow: frame >= holdoutCue ? `0 0 30px ${TOKENS.colors.accentRoseGlow}` : "none",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              {frame >= holdoutCue ? (
                <EyeOff size={32} color={TOKENS.colors.accentRose} />
              ) : (
                <Lock size={32} color={TOKENS.colors.textMuted} />
              )}
            </div>
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 12,
                fontWeight: 800,
                color: TOKENS.colors.accentRose,
                textAlign: "center",
                letterSpacing: "0.06em",
              }}
            >
              NO AGENT
              <br />
              ACCESS
            </span>
            <div style={{ width: 4, flex: 1, background: `repeating-linear-gradient(180deg, ${TOKENS.colors.accentRose} 0 12px, transparent 12px 22px)` }} />
          </div>

          {/* Right: Sealed Holdout Vault + Digital Twin Stack */}
          <div style={slideUpStyle(frame, fps, b14.start + 10, 18)}>
            <div
              style={{
                padding: "34px 34px",
                borderRadius: 26,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${
                  frame >= genuinelyCue
                    ? TOKENS.colors.accentEmerald
                    : frame >= holdoutCue
                      ? TOKENS.colors.accentWarm
                      : TOKENS.colors.border
                }`,
                boxShadow: frame >= genuinelyCue ? `0 0 40px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= holdoutCue ? 1 : 0.35,
                display: "flex",
                flexDirection: "column",
                gap: 24,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <Pill tone={frame >= genuinelyCue ? "emerald" : "amber"} size="md">
                  <Lock size={16} />
                  SEALED HOLDOUT VAULT
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
                  HIDDEN E2E SCENARIOS
                </span>
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                {[
                  { label: "Journey 1: Signup → Cart → Checkout", detail: "End-to-end latency < 180ms" },
                  { label: "Journey 2: Duplicate Webhook Retry", detail: "Idempotent charge verification" },
                  { label: "Journey 3: Refund Invalidates Cache", detail: "Zero stale balance read" },
                ].map((j, idx) => (
                  <CheckRow
                    key={j.label}
                    label={j.label}
                    detail={j.detail}
                    status={frame >= genuinelyCue + idx * 5 ? "VERIFIED" : "RUNNING"}
                    tone={frame >= genuinelyCue + idx * 5 ? "emerald" : "amber"}
                    active={frame >= genuinelyCue + idx * 5}
                  />
                ))}
              </div>

              {/* Local Digital Twin Services Strip */}
              <div>
                <div
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 14,
                    fontWeight: 700,
                    color: TOKENS.colors.textSecondary,
                    letterSpacing: "0.08em",
                    marginBottom: 12,
                  }}
                >
                  LOCAL DIGITAL TWIN SERVICES
                </div>
                <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 14 }}>
                  {[
                    { name: "Stripe Mock", sub: "Fake webhooks" },
                    { name: "Local Postgres", sub: "Seeded snapshot" },
                    { name: "Mailpit SMTP", sub: "Inbox capture" },
                  ].map((twin, idx) => (
                    <div
                      key={twin.name}
                      style={{
                        padding: "14px 16px",
                        borderRadius: 14,
                        backgroundColor: frame >= clonesCue ? TONE_STYLES.cyan.bg : TOKENS.colors.surfaceMuted,
                        border: `1.5px solid ${frame >= clonesCue ? TONE_STYLES.cyan.border : TOKENS.colors.border}`,
                        opacity: frame >= clonesCue ? springAt(frame, fps, stagger(clonesCue, idx, 5)) : 0.35,
                      }}
                    >
                      <div style={{ display: "flex", alignItems: "center", gap: 8, fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.accent }}>
                        <Server size={17} />
                        {twin.name}
                      </div>
                      <div style={{ fontSize: 14, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                        {twin.sub}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 15: Layer 3 — Fresh-Context AI Review (No SectionTitle, keepAtEnd: true) */}
      <SceneBeat window={w15}>
        <div style={{ position: "relative", width: 1760, height: 840 }}>
          <svg width={1760} height={840} viewBox="0 0 1760 840" style={{ position: "absolute", inset: 0 }}>
            <SvgLink
              x1={470}
              y1={245}
              x2={690}
              y2={395}
              progress={progressBetween(frame, diffCue - 12, diffCue + 16)}
              tone="cyan"
              strokeWidth={4}
              arrow
            />
            <SvgLink
              x1={470}
              y1={465}
              x2={690}
              y2={425}
              progress={progressBetween(frame, diffCue, diffCue + 24)}
              tone="cyan"
              strokeWidth={4}
              arrow
            />
            <SvgLink
              x1={1055}
              y1={410}
              x2={1185}
              y2={410}
              progress={progressBetween(frame, skepticalCue, cleanCue)}
              tone={frame >= cleanCue ? "emerald" : "amber"}
              strokeWidth={4}
              arrow
            />
            {frame >= skepticalCue ? (
              <circle
                cx={872}
                cy={410}
                r={124 + radarPulse * 34}
                fill="none"
                stroke={frame >= cleanCue ? TOKENS.colors.accentEmerald : TOKENS.colors.accentWarm}
                strokeWidth={2.5}
                opacity={1 - radarPulse}
              />
            ) : null}
          </svg>

          {/* Left: Clean Inputs + Discarded Coding History */}
          <div style={{ position: "absolute", left: 20, top: 145, width: 445, display: "flex", flexDirection: "column", gap: 26 }}>
            <div
              style={{
                padding: "24px 26px",
                borderRadius: 20,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= diffCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                display: "flex",
                alignItems: "center",
                gap: 18,
              }}
            >
              <FileText size={34} color={TOKENS.colors.accent} />
              <div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.accent, fontWeight: 700 }}>
                  INPUT 1
                </div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>
                  Original Specification
                </div>
              </div>
            </div>

            <div
              style={{
                padding: "24px 26px",
                borderRadius: 20,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= diffCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                display: "flex",
                alignItems: "center",
                gap: 18,
              }}
            >
              <FileDiff size={34} color={TOKENS.colors.accentEmerald} />
              <div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                  INPUT 2
                </div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>
                  Final Git Diff Only
                </div>
              </div>
            </div>

            {/* Discarded messy coding transcript */}
            <div
              style={{
                marginTop: 22,
                padding: "18px 22px",
                borderRadius: 16,
                backgroundColor: "rgba(255,255,255,0.03)",
                border: "1.5px dashed rgba(255,255,255,0.16)",
                opacity: 0.45,
                textDecoration: "line-through",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 17,
                color: TOKENS.colors.textMuted,
              }}
            >
              Messy coding struggle &amp; chat history (DISCARDED)
            </div>
          </div>

          {/* Center: Skeptical Fresh-Context Reviewer */}
          <div
            style={{
              position: "absolute",
              left: 695,
              top: 268,
              width: 355,
              height: 284,
              borderRadius: 28,
              padding: "28px 26px",
              backgroundColor: TOKENS.colors.surface,
              border: `2.5px solid ${
                frame >= cleanCue
                  ? TOKENS.colors.accentEmerald
                  : frame >= skepticalCue
                    ? TOKENS.colors.accentWarm
                    : TOKENS.colors.accent
              }`,
              boxShadow:
                frame >= cleanCue
                  ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}`
                  : `0 0 32px ${TOKENS.colors.accentGlow}`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              textAlign: "center",
              gap: 12,
            }}
          >
            <ScanSearch
              size={52}
              color={frame >= cleanCue ? TOKENS.colors.accentEmerald : TOKENS.colors.accentWarm}
            />
            <Pill tone="cyan" size="sm">
              BRAND NEW CONTEXT
            </Pill>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 700 }}>
              Reviewer Agent
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
              Narrow · Skeptical · Unbiased
            </div>
          </div>

          {/* Right: 3 Audit Criteria + Ready for Human Pill */}
          <div
            style={{
              position: "absolute",
              left: 1190,
              right: 20,
              top: 175,
              display: "flex",
              flexDirection: "column",
              gap: 20,
            }}
          >
            <CheckRow
              label="Matches Acceptance Criteria"
              detail="Every spec checkbox satisfied"
              status={frame >= cleanCue - 20 ? "PASS" : "SCAN"}
              tone="emerald"
              active={frame >= cleanCue - 20}
            />
            <CheckRow
              label="No Sneaky Security Holes"
              detail="Auth, input validation, secrets intact"
              status={frame >= cleanCue - 8 ? "PASS" : "SCAN"}
              tone="emerald"
              active={frame >= cleanCue - 8}
            />
            <CheckRow
              label="Respects AGENTS.md Rules"
              detail="Clean diff · Zero forbidden shortcuts"
              status={frame >= cleanCue ? "PASS" : "SCAN"}
              tone="emerald"
              active={frame >= cleanCue}
            />

            <div
              style={{
                marginTop: 14,
                opacity: 0.25 + fadeIn(frame, cleanCue, 14) * 0.75,
                display: "flex",
                justifyContent: "center",
              }}
            >
              <Pill tone="emerald" size="lg">
                <CheckCircle2 size={22} />
                PRE-VETTED · READY FOR HUMAN MERGE
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
