import React from "react";
import { CheckCircle2, FolderPlus, GitCommitHorizontal, Terminal } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CheckRow, CodePanel, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const StepperBar: React.FC<{ activeStep: number }> = ({ activeStep }) => {
  const steps = [
    { n: 1, label: "1. Pick Workflow" },
    { n: 2, label: "2. Scaffold SKILL.md" },
    { n: 3, label: "3. Playbook + Script" },
    { n: 4, label: "4. Test & Commit" },
  ];
  return (
    <div
      style={{
        display: "grid",
        gridTemplateColumns: "repeat(4, 1fr)",
        gap: 16,
        marginBottom: 34,
      }}
    >
      {steps.map((s) => {
        const done = s.n < activeStep;
        const active = s.n === activeStep;
        const t = done ? TONE_STYLES.emerald : active ? TONE_STYLES.cyan : TONE_STYLES.neutral;
        return (
          <div
            key={s.n}
            style={{
              padding: "14px 18px",
              borderRadius: 16,
              backgroundColor: active || done ? t.bg : "rgba(255,255,255,0.03)",
              border: `2px solid ${active || done ? t.main : TOKENS.colors.border}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 10,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 19,
              fontWeight: 800,
              color: active || done ? t.main : TOKENS.colors.textMuted,
            }}
          >
            {done ? <CheckCircle2 size={20} color={TOKENS.colors.accentEmerald} /> : null}
            <span>{s.label}</span>
          </div>
        );
      })}
    </div>
  );
};

export const BuildFirstSkillChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p21 = clips[0];
  const p22 = clips[1];
  const p23 = clips[2];

  const b21 = clipRange(p21, chapter.startFrame, 0, 700);
  const b22 = clipRange(p22, chapter.startFrame, b21.end, 680);
  const b23 = clipRange(p23, chapter.startFrame, b22.end, 700);

  const w21 = sceneWindow(frame, b21.start, b21.end);
  const w22 = sceneWindow(frame, b22.start, b22.end);
  const w23 = sceneWindow(frame, b23.start, b23.end, { keepAtEnd: true });

  // Beat 21 cues
  const repCue = cueFrame(p21, "repetitive", 100, chapter.startFrame);
  const folderCue = cueFrame(p21, "folder", 310, chapter.startFrame);
  const headerCue = cueFrame(p21, "header", 450, chapter.startFrame);
  const quietCue = cueFrame(p21, "quiet", 630, chapter.startFrame);

  // Beat 22 cues
  const numberedCue = cueFrame(p22, "numbered", 80, chapter.startFrame);
  const essaysCue = cueFrame(p22, "essays", 280, chapter.startFrame);
  const extractCue = cueFrame(p22, "extract", 470, chapter.startFrame);
  const improvCue = cueFrame(p22, "improvising", 620, chapter.startFrame);

  // Beat 23 cues
  const realisticCue = cueFrame(p23, "realistic", 200, chapter.startFrame);
  const decoyCue = cueFrame(p23, "decoy", 330, chapter.startFrame);
  const executesCue = cueFrame(p23, "executes", 480, chapter.startFrame);
  const inheritsCue = cueFrame(p23, "inherits", 640, chapter.startFrame);

  const extractLink = progressBetween(frame, extractCue - 6, extractCue + 16);

  return (
    <Stage chapterIndex="07" chapterTitle="Build Your First Agent Skill" tone="emerald">
      {/* Beat 21 SFX */}
      <Sfx name="pop-in" from={repCue} volume={0.3} />
      <Sfx name="typing-loop" from={folderCue} durationInFrames={48} volume={0.18} />
      <Sfx name="slide" from={headerCue} durationInFrames={30} volume={0.28} />
      <Sfx name="marker-draw" from={quietCue} volume={0.3} />

      {/* Beat 22 SFX */}
      <Sfx name="slide" from={numberedCue} durationInFrames={28} volume={0.28} />
      <Sfx name="click-subtle" from={essaysCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={extractCue} volume={0.34} />
      <Sfx name="success-ding" from={improvCue} durationInFrames={36} volume={0.32} />

      {/* Beat 23 SFX */}
      <Sfx name="pop-in" from={realisticCue} volume={0.3} />
      <Sfx name="toggle-off" from={decoyCue} volume={0.3} />
      <Sfx name="data-blip" from={executesCue} volume={0.3} />
      <Sfx name="chime-positive" from={inheritsCue} durationInFrames={46} volume={0.32} />

      {/* BEAT 21: Step 1 & 2 — Pick Workflow & Scaffold */}
      <SceneBeat window={w21}>
        <div style={{ display: "flex", flexDirection: "column" }}>
          <StepperBar activeStep={frame >= folderCue ? 2 : 1} />

          <div style={{ display: "grid", gridTemplateColumns: "0.92fr 1.08fr", gap: 40, alignItems: "center" }}>
            {/* Left: Terminal Scaffold */}
            <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
              <div
                style={{
                  padding: "18px 24px",
                  borderRadius: 18,
                  backgroundColor: frame >= repCue ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                  border: `1.5px solid ${frame >= repCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                }}
              >
                <FolderPlus size={28} color={TOKENS.colors.accent} />
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: TOKENS.colors.textPrimary }}>
                  Target: <strong>Weekly PR summary workflow</strong>
                </div>
              </div>

              <CodePanel
                title="Terminal · Scaffold Skill"
                badge="STEP 2"
                tone={frame >= folderCue ? "emerald" : "cyan"}
                fontSize={19}
                lines={[
                  { text: "$ mkdir -p .agents/skills/pr-summary", tone: "emerald", highlight: frame >= folderCue },
                  { text: "$ touch .agents/skills/pr-summary/SKILL.md", tone: "cyan" },
                  { text: "" },
                  { text: ".agents/skills/", tone: "neutral" },
                  { text: "└── pr-summary/", tone: "cyan" },
                  { text: "    └── SKILL.md", tone: "emerald" },
                ]}
              />
            </div>

            {/* Right: Starter YAML Frontmatter */}
            <div style={slideUpStyle(frame, fps, b21.start + 10, 18)}>
              <CodePanel
                title=".agents/skills/pr-summary/SKILL.md"
                badge="YAML FRONTMATTER"
                tone={frame >= headerCue ? "cyan" : "neutral"}
                fontSize={20}
                lines={[
                  { text: "---" },
                  { text: "name: pr-summary", tone: "cyan", highlight: frame >= headerCue },
                  { text: "description: >", tone: "cyan", highlight: frame >= headerCue },
                  { text: "  Draft structured pull request summaries", tone: "cyan" },
                  { text: "  from git diff with risk & test checklists.", tone: "cyan" },
                  {
                    text: "  Skip for trivial one-line commits.",
                    tone: "emerald",
                    highlight: frame >= quietCue,
                  },
                  { text: "---" },
                ]}
              />
              <div
                style={{
                  marginTop: 16,
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 36,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                  textAlign: "right",
                  opacity: frame >= quietCue ? 1 : 0.25,
                }}
              >
                State when to fire + when to stay quiet!
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 22: Step 3 — Lean Playbook + Extract Deterministic Script */}
      <SceneBeat window={w22}>
        <div style={{ display: "flex", flexDirection: "column" }}>
          <StepperBar activeStep={3} />

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1.15fr 120px 0.85fr",
              alignItems: "center",
              gap: 8,
            }}
          >
            <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
              <CodePanel
                title="SKILL.md · Numbered Workflow"
                badge="< 120 LINES · LEAN"
                tone="cyan"
                fontSize={19}
                lines={[
                  { text: "## Workflow", tone: "cyan" },
                  { text: "1. Run `git diff main...HEAD --stat`", highlight: frame >= numberedCue },
                  { text: "2. Group changes by risk & breaking impact" },
                  {
                    text: "3. Run `python scripts/check_diff.py`",
                    tone: "emerald",
                    highlight: frame >= extractCue,
                  },
                  { text: "4. Output Summary, Breaking, Verification" },
                ]}
              />
              <div style={{ display: "flex", gap: 12 }}>
                <Pill tone="emerald" size="sm">
                  Concrete imperative steps
                </Pill>
                <Pill tone="amber" size="sm" style={{ opacity: frame >= essaysCue ? 1 : 0.4 }}>
                  No edge-case essays upfront
                </Pill>
              </div>
            </div>

            <svg width={120} height={220} viewBox="0 0 120 220">
              <SvgLink x1={6} y1={115} x2={114} y2={115} progress={extractLink} tone="emerald" strokeWidth={4} arrow />
              <SvgPacket
                x1={6}
                y1={115}
                x2={114}
                y2={115}
                progress={frame >= extractCue ? pulse(frame, extractCue, 48) : 0}
                tone="emerald"
              />
            </svg>

            <div style={{ opacity: frame >= extractCue ? 1 : 0.35, display: "flex", flexDirection: "column", gap: 16 }}>
              <CodePanel
                title="scripts/check_diff.py"
                badge="DETERMINISTIC"
                tone="emerald"
                fontSize={18}
                lines={[
                  { text: "# Verify broken links & migrations", tone: "emerald" },
                  { text: "assert_no_dead_links(changed_md)" },
                  { text: "assert_migration_order(changed_sql)" },
                  { text: 'print("OK: all checks passed")', tone: "cyan", highlight: frame >= improvCue },
                ]}
              />
              <div
                style={{
                  alignSelf: "flex-end",
                  display: "flex",
                  alignItems: "center",
                  gap: 10,
                  opacity: frame >= improvCue ? 1 : 0.3,
                }}
              >
                <Terminal size={22} color={TOKENS.colors.accentEmerald} />
                <Pill tone="emerald" size="sm">
                  EXIT 0 · ZERO IMPROVISATION
                </Pill>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 23: Step 4 — Test Triggers & Commit to Git (keepAtEnd) */}
      <SceneBeat window={w23}>
        <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
          <StepperBar activeStep={4} />

          {/* 3-Prompt Trigger Test Bench */}
          <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
            <CheckRow
              label='Prompt 1: "Summarize my branch changes for PR #412"'
              detail="Positive test · loads pr-summary/SKILL.md + runs scripts/check_diff.py"
              status="TRIGGERED ✓"
              tone="emerald"
              active={frame >= realisticCue}
            />
            <CheckRow
              label='Prompt 2: "Draft a release review summary from this git diff"'
              detail="Positive test · discovers skill automatically without slash command"
              status="TRIGGERED ✓"
              tone="emerald"
              active={frame >= realisticCue + 12}
            />
            <CheckRow
              label='Prompt 3 (Decoy): "Rename local variable foo to bar"'
              detail="Negative boundary test · respects skip clause, stays completely idle"
              status="SKIPPED ✓"
              tone="cyan"
              icon="⊘"
              active={frame >= decoyCue}
            />
          </div>

          {/* Helper Script Verified + Git Commit Shipped Bar */}
          <div
            style={{
              marginTop: 8,
              padding: "24px 32px",
              borderRadius: 24,
              backgroundColor: frame >= inheritsCue ? TONE_STYLES.emerald.bg : TOKENS.colors.surface,
              border: `2px solid ${
                frame >= inheritsCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border
              }`,
              boxShadow:
                frame >= inheritsCue ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 20,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
              <GitCommitHorizontal size={36} color={TOKENS.colors.accentEmerald} />
              <div>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                  git add .agents/skills/pr-summary &amp;&amp; git commit
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                  {frame >= executesCue
                    ? "Playbook discovered · check_diff.py verified · ready for team PR"
                    : "Verify script execution and refine description before merging"}
                </div>
              </div>
            </div>

            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              <BrandLogo name="github" size={34} />
              <Pill tone="emerald" size="md">
                TEAM INHERITED
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
