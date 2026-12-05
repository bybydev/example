import React from "react";
import {
  CheckCircle2,
  Clock,
  Coffee,
  FolderPlus,
  GitPullRequest,
  PauseCircle,
  RefreshCw,
  Terminal,
  UserCheck,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CodePanel, SvgLink, SvgPathDraw } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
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
import { Pill, SceneBeat, StepperBar } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

const MINI_FACTORY_STEPS = [
  { label: "1. Contract" },
  { label: "2. Runner" },
  { label: "3. Gates" },
  { label: "4. Digest" },
];

export const BuildMiniFactoryChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p16 = clips[0];
  const p17 = clips[1];
  const p18 = clips[2];
  const p19 = clips[3];

  const b16 = clipRange(p16, chapter.startFrame, 0, 750);
  const b17 = clipRange(p17, chapter.startFrame, b16.end, 750);
  const b18 = clipRange(p18, chapter.startFrame, b17.end, 750);
  const b19 = clipRange(p19, chapter.startFrame, b18.end, 750);

  // Beat 16 cues
  const weekendCue = cueFrame(p16, "weekend", 160, chapter.startFrame);
  const templateCue = cueFrame(p16, "template", 450, chapter.startFrame);
  const backlogCue = cueFrame(p16, "backlog", 610, chapter.startFrame);

  // Beat 17 cues
  const runnerCue = cueFrame(p17, "runner", 50, chapter.startFrame);
  const headlessCue = cueFrame(p17, "headless", 300, chapter.startFrame);
  const timeoutCue = cueFrame(p17, "timeout", 470, chapter.startFrame);
  const draftCue = cueFrame(p17, "draft", 540, chapter.startFrame);

  // Beat 18 cues
  const continuousCue = cueFrame(p18, "continuous", 90, chapter.startFrame);
  const logsCue = cueFrame(p18, "logs", 360, chapter.startFrame);
  const attemptsCue = cueFrame(p18, "attempts", 560, chapter.startFrame);
  const inspectionCue = cueFrame(p18, "inspection", 730, chapter.startFrame);

  // Beat 19 cues
  const habitCue = cueFrame(p19, "habit", 100, chapter.startFrame);
  const costCue = cueFrame(p19, "cost", 310, chapter.startFrame);
  const coffeeCue = cueFrame(p19, "coffee", 460, chapter.startFrame);
  const parkedCue = cueFrame(p19, "parked", 640, chapter.startFrame);

  const w16 = sceneWindow(frame, b16.start, b16.end);
  const w17 = sceneWindow(frame, b17.start, b17.end);
  const w18 = sceneWindow(frame, b18.start, b18.end);
  const w19 = sceneWindow(frame, b19.start, b19.end, { keepAtEnd: true });

  const activeAttempt =
    frame >= attemptsCue + 24 ? 3 : frame >= attemptsCue + 10 ? 2 : frame >= logsCue ? 1 : 0;

  return (
    <Stage chapterIndex="06" chapterTitle={chapter.title} tone={frame >= b19.start ? "emerald" : "cyan"}>
      {/* Beat 16 SFX */}
      <Sfx name="pop-in" from={weekendCue} volume={0.28} />
      <Sfx name="typing-loop" from={templateCue} durationInFrames={36} volume={0.18} />
      <Sfx name="data-blip" from={backlogCue} volume={0.3} />

      {/* Beat 17 SFX */}
      <Sfx name="click-subtle" from={runnerCue} volume={0.28} />
      <Sfx name="power-up" from={headlessCue} durationInFrames={30} volume={0.22} />
      <Sfx name="pop-in" from={timeoutCue} volume={0.3} />
      <Sfx name="success-ding" from={draftCue} durationInFrames={34} volume={0.3} />

      {/* Beat 18 SFX */}
      <Sfx name="click-subtle" from={continuousCue} volume={0.28} />
      <Sfx name="data-blip" from={logsCue} volume={0.3} />
      <Sfx name="tick-digital" from={attemptsCue} volume={0.34} />
      <Sfx name="pop-in" from={inspectionCue} volume={0.3} />

      {/* Beat 19 SFX */}
      <Sfx name="chime-positive" from={habitCue} durationInFrames={34} volume={0.28} />
      <Sfx name="cash-chime" from={costCue} volume={0.26} />
      <Sfx name="mouse-click" from={coffeeCue} volume={0.36} />
      <Sfx name="click-subtle" from={parkedCue} volume={0.28} />

      {/* BEAT 16: Step 1 — Repo Contract & Spec Folder */}
      <SceneBeat window={w16}>
        <div style={{ display: "flex", flexDirection: "column", height: 850 }}>
          <StepperBar steps={MINI_FACTORY_STEPS} activeStep={1} />
          <div style={{ display: "grid", gridTemplateColumns: "0.86fr 1.14fr", gap: 48, flex: 1, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b16.start + 4, 18)}>
              <div
                style={{
                  padding: "30px 32px",
                  borderRadius: 24,
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  border: `2px solid ${TONE_STYLES.cyan.border}`,
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                  fontFamily: TOKENS.fonts.mono,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 12, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accent }}>
                  <FolderPlus size={24} />
                  WEEKEND REPO SETUP
                </div>

                <div style={{ padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}`, fontSize: 19, color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                  ✓ AGENTS.md (build, lint, test commands)
                </div>

                <div style={{ padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.cyan.bg, border: `1.5px solid ${TONE_STYLES.cyan.border}`, fontSize: 19, color: TOKENS.colors.accent, fontWeight: 700 }}>
                  ✓ specs/template.md (1-page contract)
                </div>

                <div style={{ marginTop: 8, fontSize: 15, color: TOKENS.colors.textSecondary }}>
                  FIRST LOW-RISK TEST BATCH:
                </div>

                {[
                  "specs/001-fix-csv-quotes.md",
                  "specs/002-add-http-retry.md",
                  "specs/003-cache-key-ttl.md",
                ].map((ticket, idx) => {
                  const sp = springAt(frame, fps, stagger(backlogCue, idx, 6));
                  return (
                    <div
                      key={ticket}
                      style={{
                        opacity: frame >= backlogCue ? sp : 0.25,
                        transform: `translateX(${interpolate(sp, [0, 1], [-14, 0])}px)`,
                        padding: "11px 16px",
                        borderRadius: 12,
                        backgroundColor: TOKENS.colors.surface,
                        border: `1px solid ${TOKENS.colors.border}`,
                        fontSize: 17,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      • {ticket}
                    </div>
                  );
                })}
              </div>
            </div>

            <div style={slideUpStyle(frame, fps, b16.start + 10, 18)}>
              <CodePanel
                title="specs/template.md"
                badge="1-PAGE SPEC"
                tone="cyan"
                fontSize={21}
                revealProgress={progressBetween(frame, templateCue - 20, templateCue + 36)}
                lines={[
                  { text: "# Ticket: <short outcome>", tone: "cyan", highlight: true },
                  { text: "" },
                  { text: "## Goal", tone: "cyan" },
                  { text: "One concrete user-visible fix or feature." },
                  { text: "" },
                  { text: "## Files in Scope", tone: "cyan" },
                  { text: "- src/<module>/*" },
                  { text: "" },
                  { text: "## Done When", tone: "emerald", highlight: frame >= templateCue },
                  { text: "- [ ] Unit test reproduces bug & passes" },
                  { text: "- [ ] npm run typecheck && npm test green" },
                  { text: "" },
                  { text: "## Do Not Touch", tone: "amber" },
                  { text: "- Auth, billing, migrations" },
                ]}
              />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 17: Step 2 — 50-Line Worktree + Docker Runner */}
      <SceneBeat window={w17}>
        <div style={{ display: "flex", flexDirection: "column", height: 850 }}>
          <StepperBar steps={MINI_FACTORY_STEPS} activeStep={2} />
          <div style={{ display: "grid", gridTemplateColumns: "1.08fr 0.92fr", gap: 48, flex: 1, alignItems: "center" }}>
            <div style={slideUpStyle(frame, fps, b17.start + 4, 18)}>
              <CodePanel
                title="scripts/factory-run.sh"
                badge="~50 LINES"
                tone="cyan"
                fontSize={19}
                revealProgress={progressBetween(frame, runnerCue, headlessCue + 24)}
                lines={[
                  { text: "#!/usr/bin/env bash", tone: "neutral" },
                  { text: "SPEC=$1; BRANCH=factory/$(basename $SPEC .md)" },
                  { text: "" },
                  { text: "# 1. Isolated git worktree", tone: "cyan", highlight: true },
                  { text: "git worktree add ../wt-$BRANCH -b $BRANCH" },
                  { text: "" },
                  { text: "# 2. Headless agent inside Docker + timeout", tone: "amber", highlight: frame >= headlessCue },
                  { text: "timeout 15m docker run --rm --network=none \\" },
                  { text: "  -v ../wt-$BRANCH:/work factory-worker \\" },
                  { text: "  claude -p \"$(cat $SPEC)\" --max-turns 25" },
                  { text: "" },
                  { text: "# 3. Push branch & open draft PR", tone: "emerald", highlight: frame >= draftCue },
                  { text: "gh pr create --draft --fill" },
                ]}
              />
            </div>

            {/* Right: Live Execution Pod */}
            <div style={slideUpStyle(frame, fps, b17.start + 10, 18)}>
              <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
                <div
                  style={{
                    padding: "28px 28px",
                    borderRadius: 24,
                    backgroundColor: TOKENS.colors.surface,
                    border: `2.5px dashed ${frame >= headlessCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                    boxShadow: frame >= headlessCue ? `0 0 36px ${TOKENS.colors.accentGlow}` : "none",
                    display: "flex",
                    flexDirection: "column",
                    gap: 20,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                    <BrandChip name="docker" label="Docker Sandbox" size={26} tone="cyan" />
                    <Pill tone={frame >= timeoutCue ? "amber" : "neutral"} size="sm">
                      <Clock size={16} />
                      MAX 15m CAP
                    </Pill>
                  </div>

                  <div style={{ display: "flex", alignItems: "center", gap: 14, flexWrap: "wrap" }}>
                    <BrandChip name="claude-code" size={26} tone="cyan" />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textMuted }}>or</span>
                    <BrandChip name="openai" label="Codex CLI" size={26} tone="emerald" />
                  </div>

                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary }}>
                    Runs 2–3 queued tickets in parallel while you sleep — zero heavy orchestrator needed.
                  </div>
                </div>

                {/* Output: Draft PR */}
                <div
                  style={{
                    padding: "24px 28px",
                    borderRadius: 22,
                    backgroundColor: frame >= draftCue ? TONE_STYLES.emerald.bg : TOKENS.colors.surfaceMuted,
                    border: `2px solid ${frame >= draftCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                    boxShadow: frame >= draftCue ? `0 0 30px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                    opacity: frame >= draftCue ? springAt(frame, fps, draftCue) : 0.3,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                    <GitPullRequest size={34} color={TOKENS.colors.accentEmerald} />
                    <div>
                      <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                        Draft PR #42 Opened
                      </div>
                      <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
                        feat/001-fix-csv-quotes → waiting on CI
                      </div>
                    </div>
                  </div>
                  <Pill tone="emerald" size="sm">
                    DRAFT
                  </Pill>
                </div>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 18: Step 3 — Self-Healing CI Loop (Capped at 3 Attempts) */}
      <SceneBeat window={w18}>
        <div style={{ display: "flex", flexDirection: "column", height: 850 }}>
          <StepperBar steps={MINI_FACTORY_STEPS} activeStep={3} />

          <div style={{ position: "relative", flex: 1 }}>
            <svg width={1760} height={720} viewBox="0 0 1760 720" style={{ position: "absolute", inset: 0 }}>
              {/* Draft PR -> GitHub Actions */}
              <SvgLink x1={470} y1={170} x2={720} y2={170} progress={progressBetween(frame, continuousCue, continuousCue + 24)} tone="cyan" strokeWidth={4} arrow />
              {/* GitHub Actions -> Fail Logs (down) */}
              <SvgLink x1={990} y1={265} x2={990} y2={425} progress={progressBetween(frame, logsCue, logsCue + 24)} tone="amber" strokeWidth={4} arrow />
              {/* Fail Logs -> Same Worktree Fix (left) */}
              <SvgLink x1={720} y1={520} x2={470} y2={520} progress={progressBetween(frame, logsCue + 12, logsCue + 36)} tone="amber" strokeWidth={4} arrow />
              {/* Same Worktree Fix -> Draft PR (up) */}
              <SvgLink x1={260} y1={425} x2={260} y2={265} progress={progressBetween(frame, attemptsCue - 12, attemptsCue + 14)} tone="cyan" strokeWidth={4} arrow />
              {/* Escalation branch from Attempt Cap -> Human Inspection */}
              <SvgPathDraw
                d="M 1255 520 L 1385 520"
                progress={progressBetween(frame, inspectionCue - 10, inspectionCue + 14)}
                tone="rose"
                strokeWidth={4}
              />
              {frame >= inspectionCue + 10 ? (
                <polygon points="1392,520 1378,512 1378,528" fill={TOKENS.colors.accentRose} />
              ) : null}
            </svg>

            {/* 4 Loop Nodes */}
            <div style={{ position: "absolute", left: 50, top: 78, width: 420, height: 185, borderRadius: 22, padding: "24px 26px", backgroundColor: TOKENS.colors.surface, border: `2px solid ${TOKENS.colors.accent}`, display: "flex", flexDirection: "column", justifyContent: "center", gap: 8 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <GitPullRequest size={28} color={TOKENS.colors.accent} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>Draft Pull Request</span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
                Triggers automated checks on push
              </div>
            </div>

            <div style={{ position: "absolute", left: 725, top: 78, width: 530, height: 185, borderRadius: 22, padding: "24px 26px", backgroundColor: TOKENS.colors.surface, border: `2.5px solid ${frame >= continuousCue ? TOKENS.colors.accent : TOKENS.colors.border}`, boxShadow: frame >= continuousCue ? `0 0 32px ${TOKENS.colors.accentGlow}` : "none", display: "flex", flexDirection: "column", justifyContent: "center", gap: 12 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <BrandLogo name="github" size={34} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>GitHub Actions + Holdout</span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
                Typecheck · Unit Suite · Private Holdout Check
              </div>
            </div>

            <div style={{ position: "absolute", left: 725, top: 430, width: 530, height: 185, borderRadius: 22, padding: "24px 26px", backgroundColor: TOKENS.colors.surface, border: `2.5px solid ${frame >= attemptsCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`, display: "flex", flexDirection: "column", justifyContent: "center", gap: 14 }}>
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>Hard Retry Cap</span>
                <Pill tone={activeAttempt >= 3 ? "rose" : "amber"} size="md">
                  ATTEMPT {activeAttempt} / 3
                </Pill>
              </div>
              {/* 3 Attempt Slots */}
              <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 12 }}>
                {[1, 2, 3].map((n) => {
                  const used = activeAttempt >= n;
                  return (
                    <div
                      key={n}
                      style={{
                        height: 36,
                        borderRadius: 10,
                        backgroundColor: used
                          ? n === 3
                            ? TONE_STYLES.rose.bg
                            : TONE_STYLES.amber.bg
                          : "rgba(255,255,255,0.05)",
                        border: `2px solid ${
                          used
                            ? n === 3
                              ? TOKENS.colors.accentRose
                              : TOKENS.colors.accentWarm
                            : TOKENS.colors.border
                        }`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 16,
                        fontWeight: 800,
                        color: used
                          ? n === 3
                            ? TOKENS.colors.accentRose
                            : TOKENS.colors.accentWarm
                          : TOKENS.colors.textMuted,
                      }}
                    >
                      Pass #{n}
                    </div>
                  );
                })}
              </div>
            </div>

            <div style={{ position: "absolute", left: 50, top: 430, width: 420, height: 185, borderRadius: 22, padding: "24px 26px", backgroundColor: TOKENS.colors.surface, border: `2px solid ${frame >= logsCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`, display: "flex", flexDirection: "column", justifyContent: "center", gap: 8 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <RefreshCw size={28} color={TOKENS.colors.accentWarm} />
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>Targeted Repair</span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
                Failing logs fed into same worktree
              </div>
            </div>

            {/* Side Escalation Exit: Human Inspection */}
            <div
              style={{
                position: "absolute",
                left: 1396,
                right: 20,
                top: 416,
                padding: "26px 24px",
                borderRadius: 22,
                backgroundColor: TONE_STYLES.rose.bg,
                border: `2.5px solid ${TOKENS.colors.accentRose}`,
                opacity: frame >= inspectionCue ? springAt(frame, fps, inspectionCue) : 0.2,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                textAlign: "center",
                gap: 10,
              }}
            >
              <UserCheck size={38} color={TOKENS.colors.accentRose} />
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700 }}>
                Stop &amp; Flag Human
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textSecondary }}>
                Zero infinite burn · Branch parked safely
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 19: Step 4 — Morning Merge Digest (keepAtEnd: true) */}
      <SceneBeat window={w19}>
        <div style={{ display: "flex", flexDirection: "column", height: 850 }}>
          <StepperBar steps={MINI_FACTORY_STEPS} activeStep={5} />

          <div
            style={{
              flex: 1,
              borderRadius: 28,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `2px solid ${frame >= habitCue ? TONE_STYLES.emerald.border : TOKENS.colors.border}`,
              padding: "32px 38px",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
            }}
          >
            {/* Header */}
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                <Coffee size={34} color={TOKENS.colors.accentWarm} />
                <div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                    08:00 AM · Overnight Factory Digest
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary }}>
                    15-minute coffee review · 3 isolated branches processed
                  </div>
                </div>
              </div>
              <Pill tone="emerald" size="lg">
                TOTAL OVERNIGHT COST: $1.15
              </Pill>
            </div>

            {/* 3 PR Digest Rows */}
            <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
              {[
                {
                  id: "PR #42",
                  title: "Fix CSV quote escaping on export",
                  diff: "+84  -12",
                  checks: "CI ✓ · Holdout ✓ · Review ✓",
                  cost: "$0.42",
                  merged: frame >= coffeeCue,
                  paused: false,
                },
                {
                  id: "PR #43",
                  title: "Add exponential backoff to webhook helper",
                  diff: "+52  -09",
                  checks: "CI ✓ · Holdout ✓ · Review ✓",
                  cost: "$0.38",
                  merged: frame >= coffeeCue + 12,
                  paused: false,
                },
                {
                  id: "PR #44",
                  title: "Edge case in OAuth refresh token flow",
                  diff: "+31  -14",
                  checks: "Paused after 3/3 retries · Needs spec detail",
                  cost: "$0.35",
                  merged: false,
                  paused: true,
                },
              ].map((pr, idx) => {
                const isPaused = pr.paused;
                const rowTone = isPaused ? "amber" : "emerald";
                const rt = TONE_STYLES[rowTone];
                return (
                  <div
                    key={pr.id}
                    style={{
                      padding: "22px 28px",
                      borderRadius: 20,
                      backgroundColor: pr.merged ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
                      border: `2px solid ${
                        pr.merged
                          ? TOKENS.colors.accentEmerald
                          : isPaused && frame >= parkedCue
                            ? TOKENS.colors.accentWarm
                            : TOKENS.colors.border
                      }`,
                      display: "grid",
                      gridTemplateColumns: "110px 1.2fr 150px 1fr 110px 170px",
                      alignItems: "center",
                      gap: 18,
                      opacity: frame >= costCue - 18 ? springAt(frame, fps, stagger(costCue - 18, idx, 5)) : 0.4,
                    }}
                  >
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: rt.main }}>
                      {pr.id}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      {pr.title}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.accentEmerald }}>
                      {pr.diff}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: isPaused ? TOKENS.colors.accentWarm : TOKENS.colors.textSecondary }}>
                      {pr.checks}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                      {pr.cost}
                    </span>
                    <div style={{ display: "flex", justifyContent: "flex-end" }}>
                      {isPaused ? (
                        <Pill tone="amber" size="sm">
                          <PauseCircle size={16} />
                          PARKED
                        </Pill>
                      ) : (
                        <Pill tone="emerald" size="sm">
                          <CheckCircle2 size={16} />
                          {pr.merged ? "MERGED ✓" : "READY"}
                        </Pill>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Bottom Main Status Bar */}
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                paddingTop: 8,
                opacity: 0.4 + fadeIn(frame, parkedCue, 14) * 0.6,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 10, fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.textSecondary }}>
                <Terminal size={20} color={TOKENS.colors.accentEmerald} />
                Failed tickets stay neatly parked on isolated branches
              </div>
              <Pill tone="emerald" size="lg">
                main BRANCH: 100% GREEN
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
