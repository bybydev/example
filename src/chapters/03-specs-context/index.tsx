import React from "react";
import { BookOpen, FileCode2, FolderTree, Lock, PlusCircle, Scissors, XCircle } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CodePanel, SvgLink } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
  stagger,
} from "../../ui/motion";
import { Pill, SceneBeat, StackedBar } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const SpecsContextChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p5 = clips[0];
  const p6 = clips[1];
  const p7 = clips[2];

  const b5 = clipRange(p5, chapter.startFrame, 0, 750);
  const b6 = clipRange(p6, chapter.startFrame, b5.end, 750);
  const b7 = clipRange(p7, chapter.startFrame, b6.end, 750);

  // Beat 5 cues
  const vagueCue = cueFrame(p5, "vague", 140, chapter.startFrame);
  const executableCue = cueFrame(p5, "executable", 360, chapter.startFrame);
  const acceptanceCue = cueFrame(p5, "acceptance", 520, chapter.startFrame);
  const untouchedCue = cueFrame(p5, "untouched", 610, chapter.startFrame);

  // Beat 6 cues
  const rulebookCue = cueFrame(p6, "rulebook", 120, chapter.startFrame);
  const forbiddenCue = cueFrame(p6, "forbidden", 340, chapter.startFrame);
  const bloatedCue = cueFrame(p6, "bloated", 490, chapter.startFrame);
  const mistakeCue = cueFrame(p6, "mistake", 660, chapter.startFrame);

  // Beat 7 cues
  const epicCue = cueFrame(p7, "epic", 140, chapter.startFrame);
  const crowdCue = cueFrame(p7, "crowd", 290, chapter.startFrame);
  const atomicCue = cueFrame(p7, "atomic", 480, chapter.startFrame);
  const freshCue = cueFrame(p7, "fresh", 610, chapter.startFrame);

  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end);
  const w7 = sceneWindow(frame, b7.start, b7.end, { keepAtEnd: true });

  const crowdProgress = progressBetween(frame, crowdCue, crowdCue + 70);
  const conciseGauge = interpolate(
    frame,
    [b6.start, bloatedCue, bloatedCue + 32, mistakeCue],
    [22, 86, 86, 26],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );

  return (
    <Stage chapterIndex="03" chapterTitle={chapter.title} tone="cyan">
      {/* Beat 5 SFX */}
      <Sfx name="error-buzz" from={vagueCue} volume={0.28} />
      <Sfx name="page-turn" from={executableCue} volume={0.34} />
      <Sfx name="marker-draw" from={acceptanceCue} volume={0.3} />
      <Sfx name="pop-in" from={untouchedCue} volume={0.3} />

      {/* Beat 6 SFX */}
      <Sfx name="pop-in" from={rulebookCue} volume={0.3} />
      <Sfx name="click-subtle" from={forbiddenCue} volume={0.3} />
      <Sfx name="thud-low" from={bloatedCue} volume={0.32} />
      <Sfx name="success-ding" from={mistakeCue} durationInFrames={36} volume={0.32} />

      {/* Beat 7 SFX */}
      <Sfx name="slide" from={epicCue} durationInFrames={26} volume={0.24} />
      <Sfx name="clock-tick" from={crowdCue} durationInFrames={35} volume={0.2} />
      <Sfx name="swish" from={atomicCue} volume={0.32} />
      <Sfx name="chime-positive" from={freshCue} durationInFrames={38} volume={0.3} />

      {/* BEAT 5: Specs as Executable Input (No SectionTitle) */}
      <SceneBeat window={w5}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.78fr 1.22fr",
            gap: 54,
            alignItems: "center",
            height: 840,
          }}
        >
          {/* Left: Vague Prompt -> Side Effects */}
          <div style={slideUpStyle(frame, fps, b5.start + 4, 18)}>
            <div style={{ display: "flex", flexDirection: "column", gap: 26, opacity: frame >= executableCue ? 0.58 : 1 }}>
              <Pill tone="rose" size="md" style={{ alignSelf: "flex-start" }}>
                VAGUE PROMPT → DRIFT
              </Pill>

              <div
                style={{
                  padding: "26px 28px",
                  borderRadius: 22,
                  backgroundColor: "rgba(251, 113, 133, 0.1)",
                  border: `2px solid ${frame >= vagueCue ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
                  boxShadow: frame >= vagueCue ? `0 0 32px ${TOKENS.colors.accentRoseGlow}` : "none",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.accentRose, marginBottom: 10 }}>
                  QUEUE INPUT
                </div>
                <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                  &ldquo;Make checkout faster&rdquo;
                </div>
              </div>

              <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                {[
                  "Guesses your latency target",
                  "Installs random Redis package",
                  "Quietly refactors auth.ts",
                ].map((err, idx) => {
                  const sp = springAt(frame, fps, stagger(vagueCue + 6, idx, 7));
                  return (
                    <div
                      key={err}
                      style={{
                        opacity: frame >= vagueCue ? sp : 0.2,
                        transform: `translateX(${interpolate(sp, [0, 1], [-16, 0])}px)`,
                        display: "flex",
                        alignItems: "center",
                        gap: 12,
                        padding: "13px 18px",
                        borderRadius: 14,
                        backgroundColor: TONE_STYLES.rose.bg,
                        border: `1.5px solid ${TONE_STYLES.rose.border}`,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        fontWeight: 700,
                        color: TOKENS.colors.accentRose,
                      }}
                    >
                      <XCircle size={20} />
                      {err}
                    </div>
                  );
                })}
              </div>

              <div
                style={{
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 36,
                  fontWeight: 700,
                  color: TOKENS.colors.accentWarm,
                  opacity: fadeIn(frame, untouchedCue, 14),
                }}
              >
                5 min spec saves 2 hrs of cleanup
              </div>
            </div>
          </div>

          {/* Right: Executable Spec CodePanel */}
          <div style={slideUpStyle(frame, fps, b5.start + 10, 18)}>
            <div style={{ position: "relative", opacity: frame >= executableCue ? 1 : 0.35 }}>
              <CodePanel
                title="specs/042-checkout-cache.md"
                badge="EXECUTABLE SPEC"
                tone={frame >= acceptanceCue ? "emerald" : "cyan"}
                fontSize={21}
                revealProgress={progressBetween(frame, executableCue - 10, executableCue + 40)}
                lines={[
                  { text: "## 1. User Outcome", tone: "cyan", highlight: frame >= executableCue },
                  { text: "Cut checkout cart lookup p95 under 180ms." },
                  { text: "" },
                  { text: "## 2. Files In Scope", tone: "cyan", highlight: frame >= acceptanceCue - 20 },
                  { text: "- src/checkout/cartCache.ts" },
                  { text: "- src/checkout/cartCache.test.ts" },
                  { text: "" },
                  { text: "## 3. Acceptance Criteria", tone: "emerald", highlight: frame >= acceptanceCue },
                  { text: "- [ ] Cache hit avoids redundant DB query" },
                  { text: "- [ ] TTL expires cleanly after 60 seconds" },
                  { text: "- [ ] Existing checkout suite stays 100% green" },
                  { text: "" },
                  { text: "## 4. Out of Scope (Do Not Touch)", tone: "amber", highlight: frame >= untouchedCue },
                  { text: "- Billing webhooks, auth middleware, package.json" },
                ]}
              />

              {frame >= untouchedCue ? (
                <div
                  style={{
                    position: "absolute",
                    right: 26,
                    bottom: 24,
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 8,
                    padding: "8px 16px",
                    borderRadius: 999,
                    backgroundColor: TONE_STYLES.amber.bg,
                    border: `1.5px solid ${TOKENS.colors.accentWarm}`,
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 15,
                    fontWeight: 800,
                    color: TOKENS.colors.accentWarm,
                    opacity: springAt(frame, fps, untouchedCue),
                  }}
                >
                  <Lock size={16} />
                  BOUNDARY LOCKED
                </div>
              ) : null}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 6: Repo Contract AGENTS.md (No SectionTitle) */}
      <SceneBeat window={w6}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.75fr 1.25fr",
            gap: 50,
            alignItems: "center",
            height: 840,
          }}
        >
          {/* Left: Repo Tree & Compounding Rule Loop */}
          <div style={slideUpStyle(frame, fps, b6.start + 4, 18)}>
            <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
              <Pill tone="cyan" size="md" style={{ alignSelf: "flex-start" }}>
                <FolderTree size={18} />
                STANDING REPO RULEBOOK
              </Pill>

              <div
                style={{
                  position: "relative",
                  padding: "28px 28px",
                  borderRadius: 22,
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  border: `1.5px solid ${TOKENS.colors.border}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 21,
                  display: "flex",
                  flexDirection: "column",
                  gap: 16,
                }}
              >
                <div style={{ color: TOKENS.colors.textSecondary }}>my-saas-app/</div>
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    padding: "12px 16px",
                    borderRadius: 14,
                    backgroundColor: frame >= rulebookCue ? TONE_STYLES.cyan.bg : "transparent",
                    border: `2px solid ${frame >= rulebookCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                    boxShadow: frame >= rulebookCue ? `0 0 26px ${TOKENS.colors.accentGlow}` : "none",
                  }}
                >
                  <span style={{ display: "flex", alignItems: "center", gap: 10, color: TOKENS.colors.accent, fontWeight: 800 }}>
                    <BookOpen size={20} />
                    AGENTS.md
                  </span>
                  <span style={{ fontSize: 13, color: TOKENS.colors.textSecondary }}>auto-loaded</span>
                </div>
                <div style={{ paddingLeft: 20, color: TOKENS.colors.textSecondary, display: "flex", alignItems: "center", gap: 10 }}>
                  <FileCode2 size={18} color={TOKENS.colors.accentEmerald} />
                  src/api/AGENTS.md <span style={{ fontSize: 14, color: TOKENS.colors.textMuted }}>(local notes)</span>
                </div>
                <div style={{ paddingLeft: 20, color: TOKENS.colors.textMuted }}>specs/ · src/ · tests/</div>
              </div>

              {/* Concise vs Bloated Dilution Gauge */}
              <div
                style={{
                  padding: "20px 24px",
                  borderRadius: 18,
                  backgroundColor: TOKENS.colors.surface,
                  border: `1.5px solid ${
                    frame >= bloatedCue && frame < mistakeCue
                      ? TONE_STYLES.rose.border
                      : TONE_STYLES.emerald.border
                  }`,
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 700, marginBottom: 12 }}>
                  <span style={{ color: TOKENS.colors.accentEmerald }}>CONCISE (~120 LINES)</span>
                  <span style={{ color: TOKENS.colors.accentRose }}>40-PAGE MANUAL (DILUTION)</span>
                </div>
                <div style={{ height: 18, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.08)", position: "relative" }}>
                  <div
                    style={{
                      width: `${conciseGauge}%`,
                      height: "100%",
                      borderRadius: 999,
                      background:
                        conciseGauge > 60
                          ? TOKENS.colors.accentRose
                          : TOKENS.colors.accentEmerald,
                    }}
                  />
                </div>
              </div>

              {/* Compounding rule update pill */}
              <div
                style={{
                  opacity: frame >= mistakeCue ? springAt(frame, fps, mistakeCue) : 0.2,
                  display: "flex",
                  alignItems: "center",
                  gap: 12,
                  padding: "14px 20px",
                  borderRadius: 16,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `1.5px solid ${TOKENS.colors.accentEmerald}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                <PlusCircle size={22} />
                Repeat mistake → Add 1 crisp rule → Fixed forever
              </div>
            </div>
          </div>

          {/* Right: AGENTS.md Contents */}
          <div style={slideUpStyle(frame, fps, b6.start + 10, 18)}>
            <CodePanel
              title="AGENTS.md"
              badge="CLAUDE.md / CODEX"
              tone={frame >= mistakeCue ? "emerald" : "cyan"}
              fontSize={20}
              revealProgress={progressBetween(frame, rulebookCue - 8, rulebookCue + 40)}
              lines={[
                { text: "# Build & Verify Commands", tone: "cyan", highlight: frame >= rulebookCue },
                { text: "- Typecheck: npm run typecheck" },
                { text: "- Tests:     npm test -- --run" },
                { text: "" },
                { text: "# Architecture Boundaries", tone: "cyan" },
                { text: "- DB queries live only inside src/db/repos/" },
                { text: "- Never import server secrets into src/ui/" },
                { text: "" },
                { text: "# Forbidden Actions", tone: "rose", highlight: frame >= forbiddenCue },
                { text: "- NEVER use `as any` or disable lint rules" },
                { text: "- NEVER skip or delete failing test assertions" },
                { text: "- NEVER edit migrations/ without human flag" },
                { text: "" },
                {
                  text: "+ Rule #14: Always invalidate cart cache on refund",
                  tone: "emerald",
                  highlight: frame >= mistakeCue,
                },
              ]}
            />
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 7: Atomic Tickets & Context Hygiene (No SectionTitle, keepAtEnd: true) */}
      <SceneBeat window={w7}>
        <div style={{ display: "flex", flexDirection: "column", gap: 46, height: 820, justifyContent: "center" }}>
          {/* Top Half: Giant Bloated Epic Session -> Context Rot */}
          <div style={slideUpStyle(frame, fps, b7.start + 4, 18)}>
            <div style={{ opacity: frame >= atomicCue ? 0.48 : 1 }}>
              <StackedBar
                headerLeft="SINGLE GIANT EPIC SESSION (1 LONG THREAD)"
                headerRight={
                  frame >= crowdCue ? "CONTEXT ROT · QUALITY SAGGING (88% FULL)" : "FILLING CONTEXT WINDOW..."
                }
                borderTone={frame >= crowdCue ? "rose" : "amber"}
                height={138}
                segments={[
                  { label: "Spec", sublabel: "8%", widthPct: 12, tone: "cyan" },
                  {
                    label: "Stale Error Logs",
                    sublabel: "32%",
                    widthPct: 16 + crowdProgress * 20,
                    tone: "amber",
                  },
                  {
                    label: "Old Reverted Diffs",
                    sublabel: "28%",
                    widthPct: 10 + crowdProgress * 22,
                    tone: "rose",
                  },
                  {
                    label: "DRIFT ZONE",
                    sublabel: "Hallucinations",
                    widthPct: crowdProgress * 24,
                    tone: "rose",
                    dashed: true,
                  },
                ]}
              />
            </div>
          </div>

          {/* Center Slice Divider */}
          <div style={{ display: "flex", alignItems: "center", justifyContent: "center", gap: 18 }}>
            <svg width={180} height={24} viewBox="0 0 180 24">
              <SvgLink x1={0} y1={12} x2={170} y2={12} progress={progressBetween(frame, atomicCue - 6, atomicCue + 14)} tone="emerald" dashed />
            </svg>
            <Pill tone={frame >= atomicCue ? "emerald" : "neutral"} size="lg">
              <Scissors size={22} />
              SLICE INTO ATOMIC FRESH SESSIONS
            </Pill>
            <svg width={180} height={24} viewBox="0 0 180 24">
              <SvgLink x1={10} y1={12} x2={180} y2={12} progress={progressBetween(frame, atomicCue - 6, atomicCue + 14)} tone="emerald" dashed />
            </svg>
          </div>

          {/* Bottom Half: 3 Compact Parallel Fresh Sessions */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 28,
              opacity: frame >= atomicCue ? 1 : 0.22,
            }}
          >
            {[
              { id: "Ticket #101", scope: "2 files · Cart cache", pct: 28 },
              { id: "Ticket #102", scope: "3 files · Retry helper", pct: 34 },
              { id: "Ticket #103", scope: "2 files · CSV export", pct: 24 },
            ].map((ticket, idx) => {
              const sp = springAt(frame, fps, stagger(atomicCue + 4, idx, 7));
              const isFresh = frame >= freshCue;
              return (
                <div
                  key={ticket.id}
                  style={{
                    transform: `translateY(${interpolate(sp, [0, 1], [18, 0])}px)`,
                    padding: "24px 26px",
                    borderRadius: 22,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2px solid ${isFresh ? TOKENS.colors.accentEmerald : TONE_STYLES.cyan.border}`,
                    boxShadow: isFresh ? `0 0 30px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                    display: "flex",
                    flexDirection: "column",
                    gap: 16,
                  }}
                >
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      {ticket.id}
                    </span>
                    <Pill tone={isFresh ? "emerald" : "cyan"} size="sm">
                      {isFresh ? "0% DRIFT" : "FRESH"}
                    </Pill>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
                    {ticket.scope}
                  </div>
                  <div style={{ height: 22, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.07)", overflow: "hidden" }}>
                    <div
                      style={{
                        width: `${ticket.pct}%`,
                        height: "100%",
                        borderRadius: 999,
                        backgroundColor: isFresh ? TOKENS.colors.accentEmerald : TOKENS.colors.accent,
                      }}
                    />
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textMuted }}>
                    Context used: {ticket.pct}% · Discard after merge
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
