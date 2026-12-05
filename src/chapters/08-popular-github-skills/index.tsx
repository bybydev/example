import React from "react";
import { Globe, SearchCheck, Star, Terminal } from "lucide-react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow } from "../../ui/motion";
import { Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const PopularGitHubSkillsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();

  const p24 = clips[0];
  const p25 = clips[1];

  const b24 = clipRange(p24, chapter.startFrame, 0, 790);
  const b25 = clipRange(p25, chapter.startFrame, b24.end, 790);

  const w24 = sceneWindow(frame, b24.start, b24.end);
  const w25 = sceneWindow(frame, b25.start, b25.end, { keepAtEnd: true });

  // Beat 24 cues
  const anthropicCue = cueFrame(p24, "Anthropic", 170, chapter.startFrame);
  const vercelCue = cueFrame(p24, "Vercel", 430, chapter.startFrame);
  const superpowersCue = cueFrame(p24, "Superpowers", 600, chapter.startFrame);

  // Beat 25 cues
  const leaderboardCue = cueFrame(p25, "leaderboard", 240, chapter.startFrame);
  const commandCue = cueFrame(p25, "command", 440, chapter.startFrame);
  const secondsCue = cueFrame(p25, "seconds", 600, chapter.startFrame);
  const inspectCue = cueFrame(p25, "inspect", 680, chapter.startFrame);

  const link1 = progressBetween(frame, commandCue - 8, commandCue + 16);
  const link2 = progressBetween(frame, secondsCue - 8, secondsCue + 16);

  return (
    <Stage chapterIndex="08" chapterTitle="Popular Skills on GitHub" tone="cyan">
      {/* Beat 24 SFX */}
      <Sfx name="pop-in" from={anthropicCue} volume={0.3} />
      <Sfx name="pop-in" from={vercelCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={superpowersCue} volume={0.34} />

      {/* Beat 25 SFX */}
      <Sfx name="ping-radar" from={leaderboardCue} durationInFrames={45} volume={0.28} />
      <Sfx name="typing-loop" from={commandCue} durationInFrames={54} volume={0.18} />
      <Sfx name="data-blip" from={secondsCue} volume={0.3} />
      <Sfx name="chime-positive" from={inspectCue} durationInFrames={46} volume={0.32} />

      {/* BEAT 24: Curated 2x2 GitHub Ecosystem Showcase */}
      <SceneBeat window={w24}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            gap: 32,
            alignItems: "stretch",
          }}
        >
          {[
            {
              slug: "anthropics/skills",
              label: "OFFICIAL REFERENCE COLLECTION",
              tone: "cyan" as const,
              logos: [<BrandLogo key="a" name="anthropic" size={34} badge tone="cyan" />],
              active: frame >= anthropicCue,
              desc: "Reference Agent Skills for polished PDF, DOCX, XLSX, PPTX generation and frontend design systems.",
              tags: ["pdf", "docx", "xlsx", "pptx", "frontend-design"],
            },
            {
              slug: "vercel-labs/agent-skills",
              label: "WEB & FRAMEWORK PLAYBOOKS",
              tone: "emerald" as const,
              logos: [<BrandLogo key="v" name="vercel" size={34} badge tone="emerald" />],
              active: frame >= vercelCue,
              desc: "Production playbooks for modern React, Next.js architecture, bundle performance, and UI audits.",
              tags: ["react-best-practices", "nextjs", "web-design-guidelines"],
            },
            {
              slug: "obra/superpowers",
              label: "COMMUNITY ENGINEERING DISCIPLINE",
              tone: "amber" as const,
              logos: [<BrandLogo key="g" name="github" size={34} badge tone="amber" />],
              active: frame >= superpowersCue,
              desc: "Full software workflow skills covering structured brainstorming, task planning, and strict TDD loops.",
              tags: ["brainstorming", "writing-plans", "test-driven-dev"],
            },
            {
              slug: "agentskills & Ecosystem Repos",
              label: "OPEN SPEC & INFRA COLLECTIONS",
              tone: "cyan" as const,
              logos: [
                <BrandLogo key="s" name="supabase" size={30} badge tone="cyan" />,
                <BrandLogo key="c" name="cloudflare" size={30} badge tone="amber" />,
              ],
              active: frame >= superpowersCue + 12,
              desc: "Open Agent Skills spec plus framework-maintained repos for Supabase, Cloudflare, and Remotion.",
              tags: ["agentskills/agentskills", "supabase", "cloudflare", "remotion"],
            },
          ].map((repo) => {
            const t = TONE_STYLES[repo.tone];
            return (
              <div
                key={repo.slug}
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${repo.active ? t.main : TOKENS.colors.border}`,
                  borderRadius: 26,
                  padding: "30px 32px",
                  boxShadow: repo.active ? `0 0 42px ${t.glow}` : "none",
                  opacity: repo.active ? 1 : 0.4,
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  gap: 20,
                  minHeight: 330,
                }}
              >
                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <div style={{ display: "flex", gap: 10, alignItems: "center" }}>{repo.logos}</div>
                    <span
                      style={{
                        display: "inline-flex",
                        alignItems: "center",
                        gap: 6,
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 14,
                        fontWeight: 800,
                        color: t.main,
                        letterSpacing: "0.06em",
                      }}
                    >
                      <Star size={16} color={t.main} /> {repo.label}
                    </span>
                  </div>

                  <div
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 30,
                      fontWeight: 800,
                      color: TOKENS.colors.textPrimary,
                    }}
                  >
                    {repo.slug}
                  </div>

                  <div style={{ fontSize: 20, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
                    {repo.desc}
                  </div>
                </div>

                <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
                  {repo.tags.map((tag) => (
                    <Pill key={tag} tone={repo.tone} size="sm">
                      {tag}
                    </Pill>
                  ))}
                </div>
              </div>
            );
          })}
        </div>
      </SceneBeat>

      {/* BEAT 25: Discovering & Installing Community Skills via CLI (keepAtEnd) */}
      <SceneBeat window={w25}>
        <div style={{ position: "relative", height: 680 }}>
          <svg
            width={1760}
            height={680}
            viewBox="0 0 1760 680"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            <SvgLink x1={525} y1={340} x2={615} y2={340} progress={link1} tone="cyan" strokeWidth={4} arrow />
            <SvgPacket
              x1={525}
              y1={340}
              x2={615}
              y2={340}
              progress={frame >= commandCue ? pulse(frame, commandCue, 48) : 0}
              tone="cyan"
            />
            <SvgLink x1={1155} y1={340} x2={1245} y2={340} progress={link2} tone="emerald" strokeWidth={4} arrow />
            <SvgPacket
              x1={1155}
              y1={340}
              x2={1245}
              y2={340}
              progress={frame >= secondsCue ? pulse(frame, secondsCue, 48) : 0}
              tone="emerald"
            />
          </svg>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "520px 95px 535px 95px 515px",
              alignItems: "center",
              height: "100%",
            }}
          >
            {/* Left: skills.sh Directory */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= leaderboardCue ? TOKENS.colors.accent : TOKENS.colors.border
                }`,
                borderRadius: 26,
                padding: "30px 28px",
                boxShadow:
                  frame >= leaderboardCue ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 18,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <Globe size={28} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 28, fontWeight: 800 }}>
                    skills.sh
                  </span>
                </div>
                <Pill tone="cyan" size="sm">
                  DIRECTORY
                </Pill>
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary }}>
                Browse community skills by framework, category &amp; installs.
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: 10, fontFamily: TOKENS.fonts.mono, fontSize: 17 }}>
                <div style={{ padding: "10px 14px", borderRadius: 12, backgroundColor: TOKENS.colors.surfaceMuted }}>
                  #1 · vercel-labs/agent-skills
                </div>
                <div style={{ padding: "10px 14px", borderRadius: 12, backgroundColor: TOKENS.colors.surfaceMuted }}>
                  #2 · anthropics/skills
                </div>
                <div style={{ padding: "10px 14px", borderRadius: 12, backgroundColor: TOKENS.colors.surfaceMuted }}>
                  #3 · obra/superpowers
                </div>
              </div>
            </div>

            <div />

            {/* Center: CLI Install */}
            <div style={{ opacity: frame >= commandCue ? 1 : 0.4 }}>
              <CodePanel
                title="Package-Manager Style CLI"
                badge="1 COMMAND"
                tone="emerald"
                fontSize={19}
                lines={[
                  { text: "$ npx skills add obra/superpowers", tone: "emerald", highlight: frame >= commandCue },
                  { text: "" },
                  { text: "✔ Resolved github.com/obra/superpowers", tone: "cyan" },
                  { text: "✔ Copied SKILL.md + scripts/", tone: "emerald" },
                  { text: "✔ Installed to .agents/skills/", tone: "emerald", highlight: frame >= secondsCue },
                ]}
              />
              <div
                style={{
                  marginTop: 14,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 10,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <Terminal size={18} color={TOKENS.colors.accentEmerald} />
                Pulled straight into your workspace in seconds
              </div>
            </div>

            <div />

            {/* Right: Local Folder + Inspect Spotlight */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= inspectCue ? TOKENS.colors.accentWarm : TOKENS.colors.border
                }`,
                borderRadius: 26,
                padding: "30px 28px",
                boxShadow:
                  frame >= inspectCue ? `0 0 44px ${TOKENS.colors.accentWarmGlow}` : "none",
                opacity: frame >= secondsCue ? 1 : 0.4,
                display: "flex",
                flexDirection: "column",
                gap: 18,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <SearchCheck size={34} color={TOKENS.colors.accentWarm} />
                <Pill tone="amber" size="sm">
                  AUDIT FIRST
                </Pill>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800 }}>
                .agents/skills/
              </div>
              <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, lineHeight: 1.45 }}>
                Plain files on disk — inspect every line of Markdown and every script before your agent runs it.
              </div>
              <div
                style={{
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 34,
                  fontWeight: 700,
                  color: TOKENS.colors.accentWarm,
                }}
              >
                Read before you trust →
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
