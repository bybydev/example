import React from "react";
import { BookMarked, Code2, FileBox, FileCode, FolderTree, GitBranch, Package, ServerOff } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  slideUpStyle,
  stagger,
} from "../../ui/motion";
import { MeterBar, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const AnatomyChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p9 = clips[0];
  const p10 = clips[1];
  const p11 = clips[2];
  const p12 = clips[3];

  const b9 = clipRange(p9, chapter.startFrame, 0, 770);
  const b10 = clipRange(p10, chapter.startFrame, b9.end, 770);
  const b11 = clipRange(p11, chapter.startFrame, b10.end, 770);
  const b12 = clipRange(p12, chapter.startFrame, b11.end, 770);

  const w9 = sceneWindow(frame, b9.start, b9.end);
  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end);
  const w12 = sceneWindow(frame, b12.start, b12.end, { keepAtEnd: true });

  // Beat 9 cues
  const directoryCue = cueFrame(p9, "directory", 130, chapter.startFrame);
  const optionalCue = cueFrame(p9, "optional", 260, chapter.startFrame);
  const compilerCue = cueFrame(p9, "compiler", 400, chapter.startFrame);
  const gitCue = cueFrame(p9, "Git", 600, chapter.startFrame);

  // Beat 10 cues
  const frontmatterCue = cueFrame(p10, "frontmatter", 130, chapter.startFrame);
  const requiredCue = cueFrame(p10, "required", 250, chapter.startFrame);
  const optional10Cue = cueFrame(p10, "optional", 390, chapter.startFrame);
  const routerCue = cueFrame(p10, "router", 610, chapter.startFrame);

  // Beat 11 cues
  const leanCue = cueFrame(p11, "lean", 150, chapter.startFrame);
  const commitsCue = cueFrame(p11, "commits", 360, chapter.startFrame);
  const verificationCue = cueFrame(p11, "verification", 480, chapter.startFrame);
  const dedicatedCue = cueFrame(p11, "dedicated", 640, chapter.startFrame);

  // Beat 12 cues
  const deterministicCue = cueFrame(p12, "deterministic", 140, chapter.startFrame);
  const lookupCue = cueFrame(p12, "lookup", 360, chapter.startFrame);
  const templatesCue = cueFrame(p12, "templates", 540, chapter.startFrame);

  const refLinkProgress = progressBetween(frame, dedicatedCue - 8, dedicatedCue + 18);

  return (
    <Stage chapterIndex="04" chapterTitle="Anatomy of a Skill Folder" tone="cyan">
      {/* Beat 9 SFX */}
      <Sfx name="pop-in" from={directoryCue} volume={0.3} />
      <Sfx name="tick-digital" from={optionalCue} volume={0.28} />
      <Sfx name="click-subtle" from={compilerCue} volume={0.28} />
      <Sfx name="success-ding" from={gitCue} durationInFrames={36} volume={0.3} />

      {/* Beat 10 SFX */}
      <Sfx name="slide" from={frontmatterCue} durationInFrames={30} volume={0.28} />
      <Sfx name="marker-draw" from={requiredCue} volume={0.3} />
      <Sfx name="click-subtle" from={optional10Cue} volume={0.28} />
      <Sfx name="chime-positive" from={routerCue} durationInFrames={46} volume={0.32} />

      {/* Beat 11 SFX */}
      <Sfx name="pop-in" from={leanCue} volume={0.3} />
      <Sfx name="tick-digital" from={commitsCue} volume={0.28} />
      <Sfx name="data-blip" from={verificationCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={dedicatedCue} volume={0.34} />

      {/* Beat 12 SFX */}
      <Sfx name="success-ding" from={deterministicCue} durationInFrames={36} volume={0.3} />
      <Sfx name="page-turn" from={lookupCue} volume={0.32} />
      <Sfx name="pop-in" from={templatesCue} volume={0.3} />

      {/* BEAT 9: Self-Contained Folder Blueprint */}
      <SceneBeat window={w9}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.22fr 0.78fr",
            gap: 54,
            alignItems: "center",
          }}
        >
          {/* Left: Interactive File Tree */}
          <div style={slideUpStyle(frame, fps, b9.start + 4, 18)}>
            <div
              style={{
                backgroundColor: TOKENS.colors.surfaceMuted,
                border: `2px solid ${
                  frame >= directoryCue ? TOKENS.colors.accent : TOKENS.colors.borderStrong
                }`,
                borderRadius: 28,
                padding: "34px 36px",
                boxShadow:
                  frame >= directoryCue ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
              }}
            >
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  marginBottom: 26,
                  paddingBottom: 18,
                  borderBottom: `1px solid ${TOKENS.colors.border}`,
                }}
              >
                <FolderTree size={32} color={TOKENS.colors.accent} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 28,
                    fontWeight: 800,
                    color: TOKENS.colors.textPrimary,
                  }}
                >
                  skills/release-notes/
                </span>
              </div>

              <div
                style={{
                  display: "flex",
                  flexDirection: "column",
                  gap: 16,
                  fontFamily: TOKENS.fonts.mono,
                }}
              >
                {/* Required SKILL.md */}
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    padding: "16px 20px",
                    borderRadius: 16,
                    backgroundColor: TONE_STYLES.cyan.bg,
                    border: `2px solid ${TOKENS.colors.accent}`,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <FileCode size={24} color={TOKENS.colors.accent} />
                    <span style={{ fontSize: 24, fontWeight: 800, color: TOKENS.colors.accent }}>
                      SKILL.md
                    </span>
                  </div>
                  <Pill tone="cyan" size="sm">
                    REQUIRED · ENTRY POINT
                  </Pill>
                </div>

                {/* Optional Folders */}
                {[
                  {
                    dir: "scripts/",
                    child: "check_links.py",
                    desc: "Executable validators",
                    tone: "emerald" as const,
                  },
                  {
                    dir: "references/",
                    child: "style-guide.md",
                    desc: "Edge-case lookup docs",
                    tone: "amber" as const,
                  },
                  {
                    dir: "assets/",
                    child: "changelog.hbs",
                    desc: "Templates & boilerplate",
                    tone: "cyan" as const,
                  },
                ].map((folder, idx) => {
                  const active = frame >= stagger(optionalCue, idx, 8);
                  const t = TONE_STYLES[folder.tone];
                  return (
                    <div
                      key={folder.dir}
                      style={{
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        padding: "16px 20px",
                        borderRadius: 16,
                        backgroundColor: active ? t.bg : "rgba(255,255,255,0.03)",
                        border: `1.5px solid ${active ? t.border : TOKENS.colors.border}`,
                        opacity: active ? 1 : 0.42,
                      }}
                    >
                      <div>
                        <div style={{ fontSize: 23, fontWeight: 800, color: t.main }}>
                          ├── {folder.dir}
                        </div>
                        <div
                          style={{
                            fontSize: 16,
                            color: TOKENS.colors.textSecondary,
                            paddingLeft: 32,
                            marginTop: 4,
                          }}
                        >
                          └── {folder.child}
                        </div>
                      </div>
                      <span style={{ fontSize: 15, fontWeight: 700, color: t.main }}>
                        OPTIONAL · {folder.desc}
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>

          {/* Right: Plain-File Engineering Benefits */}
          <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
            {[
              {
                icon: <Package size={28} color={TOKENS.colors.accent} />,
                title: "No Compiler or Build Step",
                detail: "Pure Markdown + plain scripts ready immediately.",
                active: frame >= compilerCue,
                tone: "cyan" as const,
              },
              {
                icon: <ServerOff size={28} color={TOKENS.colors.accentWarm} />,
                title: "No Background Daemon",
                detail: "Zero long-running server processes to manage.",
                active: frame >= compilerCue + 10,
                tone: "amber" as const,
              },
              {
                icon: <BrandLogo name="github" size={28} />,
                title: "Versioned in Git",
                detail: "Branch, diff, and roll back skills alongside code.",
                active: frame >= gitCue,
                tone: "emerald" as const,
              },
              {
                icon: <GitBranch size={28} color={TOKENS.colors.accentEmerald} />,
                title: "Reviewed in Pull Requests",
                detail: "Teammates inherit updates on git pull.",
                active: frame >= gitCue + 12,
                tone: "emerald" as const,
              },
            ].map((item) => {
              const t = TONE_STYLES[item.tone];
              return (
                <div
                  key={item.title}
                  style={{
                    display: "flex",
                    alignItems: "center",
                    gap: 20,
                    padding: "20px 24px",
                    borderRadius: 20,
                    borderLeft: `4px solid ${item.active ? t.main : TOKENS.colors.border}`,
                    backgroundColor: item.active ? t.bg : "rgba(255,255,255,0.03)",
                    opacity: item.active ? 1 : 0.4,
                  }}
                >
                  <div style={{ flexShrink: 0 }}>{item.icon}</div>
                  <div>
                    <div
                      style={{
                        fontFamily: TOKENS.fonts.display,
                        fontSize: 26,
                        fontWeight: 700,
                        color: TOKENS.colors.textPrimary,
                      }}
                    >
                      {item.title}
                    </div>
                    <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                      {item.detail}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 10: YAML Frontmatter Dissection */}
      <SceneBeat window={w10}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.18fr 0.82fr",
            gap: 48,
            alignItems: "center",
          }}
        >
          <div style={slideUpStyle(frame, fps, b10.start + 4, 18)}>
            <CodePanel
              title="skills/release-notes/SKILL.md"
              badge="YAML FRONTMATTER"
              tone={frame >= routerCue ? "cyan" : "neutral"}
              fontSize={21}
              lines={[
                { text: "---", tone: "neutral" },
                {
                  text: "name: release-notes",
                  tone: "cyan",
                  highlight: frame >= requiredCue,
                },
                {
                  text: "description: >",
                  tone: frame >= routerCue ? "emerald" : "cyan",
                  highlight: frame >= requiredCue,
                },
                {
                  text: "  Generate customer-facing changelogs",
                  tone: frame >= routerCue ? "emerald" : "cyan",
                  highlight: frame >= routerCue,
                },
                {
                  text: "  from merged PRs and git commits.",
                  tone: frame >= routerCue ? "emerald" : "cyan",
                  highlight: frame >= routerCue,
                },
                {
                  text: "  Skip for internal refactor notes.",
                  tone: frame >= routerCue ? "emerald" : "cyan",
                  highlight: frame >= routerCue,
                },
                {
                  text: "license: MIT",
                  tone: "amber",
                  highlight: frame >= optional10Cue,
                },
                {
                  text: "compatibility: git, python3",
                  tone: "amber",
                  highlight: frame >= optional10Cue,
                },
                {
                  text: "metadata:",
                  tone: "amber",
                  highlight: frame >= optional10Cue,
                },
                {
                  text: '  owner: "platform-eng"',
                  tone: "amber",
                  highlight: frame >= optional10Cue,
                },
                { text: "---", tone: "neutral" },
              ]}
            />
          </div>

          {/* Right: Structured Annotations */}
          <div style={{ display: "flex", flexDirection: "column", gap: 28 }}>
            <div
              style={{
                padding: "22px 26px",
                borderRadius: 20,
                backgroundColor: frame >= requiredCue ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                border: `2px solid ${
                  frame >= requiredCue ? TOKENS.colors.accent : TOKENS.colors.border
                }`,
                opacity: frame >= requiredCue ? 1 : 0.4,
              }}
            >
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accent }}>
                REQUIRED · 2 FIELDS ONLY
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, marginTop: 6 }}>
                name + description
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                Lowercase slug matching folder name plus clear trigger summary.
              </div>
            </div>

            <div
              style={{
                padding: "22px 26px",
                borderRadius: 20,
                backgroundColor:
                  frame >= optional10Cue ? TONE_STYLES.amber.bg : "rgba(255,255,255,0.03)",
                border: `2px solid ${
                  frame >= optional10Cue ? TOKENS.colors.accentWarm : TOKENS.colors.border
                }`,
                opacity: frame >= optional10Cue ? 1 : 0.4,
              }}
            >
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                OPTIONAL METADATA
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700, marginTop: 6 }}>
                license · compatibility · owner
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                Documents runtime prerequisites like git or Python 3 cleanly.
              </div>
            </div>

            <div
              style={{
                padding: "24px 28px",
                borderRadius: 22,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                boxShadow:
                  frame >= routerCue ? `0 0 42px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= routerCue ? 1 : 0.3,
              }}
            >
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                TIER 1 SEMANTIC ROUTER
              </div>
              <div
                style={{
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 38,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                  marginTop: 6,
                }}
              >
                Most critical line in the entire folder!
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 11: Lean Markdown Playbook Body + Reference Link */}
      <SceneBeat window={w11}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.22fr 120px 0.78fr",
            alignItems: "center",
            gap: 8,
          }}
        >
          <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
            <CodePanel
              title="SKILL.md · Playbook Body"
              badge="IMPERATIVE STEPS"
              tone="cyan"
              fontSize={19}
              lines={[
                { text: "## Workflow", tone: "cyan" },
                {
                  text: "1. Run `git log v2.4..HEAD --oneline`",
                  tone: "cyan",
                  highlight: frame >= commitsCue && frame < verificationCue,
                },
                {
                  text: "2. Group changes: Breaking, Features, Fixes",
                  tone: "cyan",
                  highlight: frame >= commitsCue && frame < verificationCue,
                },
                {
                  text: "3. Execute `python scripts/check_links.py`",
                  tone: "emerald",
                  highlight: frame >= verificationCue,
                },
                {
                  text: "4. Format with customer-friendly verbs",
                  tone: "neutral",
                },
                { text: "" },
                { text: "## Edge Cases", tone: "amber" },
                {
                  text: "For enterprise compliance tone, read:",
                  tone: "amber",
                  highlight: frame >= dedicatedCue,
                },
                {
                  text: "→ `references/style-guide.md`",
                  tone: "amber",
                  highlight: frame >= dedicatedCue,
                },
              ]}
            />
            <div style={{ opacity: frame >= leanCue ? 1 : 0.45 }}>
              <MeterBar
                label="Recommended Body Length Budget"
                percent={28}
                tone="emerald"
                valueLabel="~140 / 500 lines max"
                height={22}
              />
            </div>
          </div>

          {/* Link Arrow to Reference Doc */}
          <svg width={120} height={240} viewBox="0 0 120 240">
            <SvgLink
              x1={6}
              y1={170}
              x2={114}
              y2={120}
              progress={refLinkProgress}
              tone="amber"
              strokeWidth={4}
              arrow
            />
            <SvgPacket
              x1={6}
              y1={170}
              x2={114}
              y2={120}
              progress={frame >= dedicatedCue ? pulse(frame, dedicatedCue, 54) : 0}
              tone="amber"
              radius={8}
            />
          </svg>

          {/* Right: Dedicated Reference File */}
          <div
            style={{
              opacity: frame >= dedicatedCue ? 1 : 0.35,
            }}
          >
            <CodePanel
              title="references/style-guide.md"
              badge="EDGE CASES ONLY"
              tone="amber"
              fontSize={18}
              lines={[
                { text: "# Enterprise Tone Guide", tone: "amber" },
                { text: "- Flag deprecations 90d early" },
                { text: "- Link CVE IDs on security fixes" },
                { text: "- Include upgrade SQL snippets" },
                { text: "" },
                { text: "# Loaded ONLY when needed", tone: "emerald" },
              ]}
            />
            <div
              style={{
                marginTop: 14,
                textAlign: "center",
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 34,
                fontWeight: 700,
                color: TOKENS.colors.accentWarm,
                opacity: fadeIn(frame, dedicatedCue + 6, 12),
              }}
            >
              Keep main playbook crisp!
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 12: Scripts, References & Assets Trio (keepAtEnd) */}
      <SceneBeat window={w12}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gap: 36,
            alignItems: "stretch",
          }}
        >
          {[
            {
              folder: "scripts/",
              role: "Execute, Don't Read",
              tone: "emerald" as const,
              icon: <Code2 size={38} color={TOKENS.colors.accentEmerald} />,
              active: frame >= deterministicCue,
              files: ["validate_sql.py", "check_pdf_margins.py", "check_links.py"],
              summary: "Deterministic validation & math via shell stdout — zero code tokens in context.",
              badge: "0 CONTEXT CODE",
            },
            {
              folder: "references/",
              role: "Read Selectively",
              tone: "amber" as const,
              icon: <BookMarked size={38} color={TOKENS.colors.accentWarm} />,
              active: frame >= lookupCue,
              files: ["postgres-schema.md", "api-errors.md", "style-guide.md"],
              summary: "Dense lookup tables & specs read only when a specific edge case triggers.",
              badge: "DEEP LOOKUP",
            },
            {
              folder: "assets/",
              role: "Copy or Render",
              tone: "cyan" as const,
              icon: <FileBox size={38} color={TOKENS.colors.accent} />,
              active: frame >= templatesCue,
              files: ["invoice-template.html", "brand-font.ttf", "pr-template.md"],
              summary: "Static templates, boilerplate & fonts copied directly into output artifacts.",
              badge: "STATIC OUTPUT",
            },
          ].map((col) => {
            const t = TONE_STYLES[col.tone];
            return (
              <div
                key={col.folder}
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${col.active ? t.main : TOKENS.colors.border}`,
                  borderRadius: 28,
                  padding: "34px 30px",
                  boxShadow: col.active ? `0 0 44px ${t.glow}` : "none",
                  opacity: col.active ? 1 : 0.42,
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  gap: 24,
                  minHeight: 580,
                }}
              >
                <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    {col.icon}
                    <Pill tone={col.tone} size="sm">
                      {col.badge}
                    </Pill>
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 34,
                      fontWeight: 800,
                      color: t.main,
                    }}
                  >
                    {col.folder}
                  </div>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 26,
                      fontWeight: 700,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {col.role}
                  </div>
                  <div style={{ fontSize: 20, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                    {col.summary}
                  </div>
                </div>

                <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                  {col.files.map((f) => (
                    <div
                      key={f}
                      style={{
                        padding: "11px 16px",
                        borderRadius: 12,
                        backgroundColor: TOKENS.colors.surfaceMuted,
                        border: `1px solid ${col.active ? t.border : TOKENS.colors.border}`,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 18,
                        color: col.active ? TOKENS.colors.textPrimary : TOKENS.colors.textMuted,
                      }}
                    >
                      {f}
                    </div>
                  ))}
                </div>
              </div>
            );
          })}
        </div>
      </SceneBeat>
    </Stage>
  );
};
