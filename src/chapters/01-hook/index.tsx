import React from "react";
import { AlertTriangle, FileText, FolderOpen, Sparkles, Zap } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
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
import { AnimatedNumber, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const HookChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p1 = clips[0];
  const beat = clipRange(p1, chapter.startFrame, 0, chapter.durationInFrames);
  const window = sceneWindow(frame, beat.start, beat.end, { keepAtEnd: true });

  const wallCue = cueFrame(p1, "wall", 140, chapter.startFrame);
  const tokensCue = cueFrame(p1, "tokens", 280, chapter.startFrame);
  const folderCue = cueFrame(p1, "folder", 520, chapter.startFrame);
  const trickCue = cueFrame(p1, "trick", 660, chapter.startFrame);

  const wallHit = frame >= wallCue;
  const tokenBurnProgress = progressBetween(frame, tokensCue, tokensCue + 75);
  const folderSpring = springAt(frame, fps, folderCue);
  const bridgeProgress = progressBetween(frame, folderCue - 8, folderCue + 18);
  const trickActive = frame >= trickCue;
  const trickPulse = pulse(frame, trickCue, 54);
  const noteOpacity = fadeIn(frame, trickCue + 6, 14);

  const docLines = [
    { label: "PR review style guide", width: 88 },
    { label: "Postgres migration locks", width: 94 },
    { label: "PDF invoice layout spec", width: 78 },
    { label: "Release changelog rules", width: 91 },
    { label: "Terraform module checks", width: 84 },
    { label: "Incident triage runbook", width: 96 },
  ];

  return (
    <Stage chapterIndex="01" chapterTitle="Hook" tone={trickActive ? "cyan" : "rose"}>
      <Sfx name="thud-low" from={wallCue} volume={0.34} />
      <Sfx name="scale-up" from={tokensCue} durationInFrames={48} volume={0.26} />
      <Sfx name="magnetic-snap" from={folderCue} volume={0.34} />
      <Sfx name="chime-positive" from={trickCue} durationInFrames={48} volume={0.32} />

      <SceneBeat window={window}>
        <div style={{ display: "flex", flexDirection: "column", gap: 36 }}>
          <div style={slideUpStyle(frame, fps, beat.start + 2, 16)}>
            <SectionTitle
              align="center"
              title={trickActive ? "Agent Skills: On-Demand Knowledge" : "The Mega-Prompt Paradox"}
              tone={trickActive ? "cyan" : "rose"}
              style={{ marginBottom: 4 }}
            />
          </div>

          {/* Open-canvas contrast layout */}
          <div
            style={{
              position: "relative",
              display: "grid",
              gridTemplateColumns: "1fr 220px 1fr",
              alignItems: "center",
              gap: 12,
              minHeight: 620,
            }}
          >
            {/* Left: Bloated AGENTS.md stack */}
            <div style={slideUpStyle(frame, fps, beat.start + 6, 20)}>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${
                    wallHit ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
                  }`,
                  borderRadius: 28,
                  padding: "30px 34px",
                  boxShadow: wallHit
                    ? `0 0 46px ${TOKENS.colors.accentRoseGlow}, 0 22px 44px rgba(0,0,0,0.4)`
                    : "0 18px 36px rgba(0,0,0,0.32)",
                  opacity: trickActive ? 0.58 : 1,
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    marginBottom: 22,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <FileText
                      size={32}
                      color={wallHit ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm}
                    />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 28,
                          fontWeight: 800,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        AGENTS.md
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          color: TOKENS.colors.textSecondary,
                        }}
                      >
                        1,840 lines · 42 KB · Loaded every turn
                      </div>
                    </div>
                  </div>
                  <Pill tone={wallHit ? "rose" : "amber"} size="sm">
                    {wallHit ? "OVERFLOW" : "ALWAYS ON"}
                  </Pill>
                </div>

                {/* Stacked rule bars */}
                <div style={{ display: "flex", flexDirection: "column", gap: 11, marginBottom: 26 }}>
                  {docLines.map((item, idx) => {
                    const isIgnored = wallHit && idx % 2 === 1;
                    return (
                      <div
                        key={item.label}
                        style={{
                          display: "flex",
                          alignItems: "center",
                          justifyContent: "space-between",
                          padding: "10px 14px",
                          borderRadius: 12,
                          backgroundColor: isIgnored
                            ? TONE_STYLES.rose.bg
                            : "rgba(255,255,255,0.04)",
                          border: `1px solid ${
                            isIgnored ? TONE_STYLES.rose.border : TOKENS.colors.border
                          }`,
                        }}
                      >
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 17,
                            color: isIgnored
                              ? TOKENS.colors.accentRose
                              : TOKENS.colors.textSecondary,
                            textDecoration: isIgnored ? "line-through" : "none",
                          }}
                        >
                          {item.label}
                        </span>
                        <span
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 14,
                            fontWeight: 700,
                            color: isIgnored
                              ? TOKENS.colors.accentRose
                              : TOKENS.colors.textMuted,
                          }}
                        >
                          {isIgnored ? "IGNORED" : `${item.width * 70} tok`}
                        </span>
                      </div>
                    );
                  })}
                </div>

                {/* Token burn footer */}
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 18,
                    borderTop: `1px solid ${TOKENS.colors.border}`,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                    <AlertTriangle size={22} color={TOKENS.colors.accentRose} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 17,
                        fontWeight: 700,
                        color: TOKENS.colors.textSecondary,
                      }}
                    >
                      BURNED PER TURN
                    </span>
                  </div>
                  <AnimatedNumber
                    from={4200}
                    to={36000}
                    progress={tokenBurnProgress}
                    suffix=" tok"
                    tone={wallHit ? "rose" : "amber"}
                    size={36}
                  />
                </div>
              </div>
            </div>

            {/* Center SVG Transition Beam */}
            <div style={{ position: "relative", height: 180 }}>
              <svg width={220} height={180} viewBox="0 0 220 180" style={{ overflow: "visible" }}>
                <SvgLink
                  x1={10}
                  y1={90}
                  x2={208}
                  y2={90}
                  progress={bridgeProgress}
                  tone="cyan"
                  strokeWidth={4}
                  arrow
                />
                <SvgPacket
                  x1={10}
                  y1={90}
                  x2={208}
                  y2={90}
                  progress={trickActive ? trickPulse : 0}
                  tone="emerald"
                  radius={9}
                  label="ON DEMAND"
                />
              </svg>
            </div>

            {/* Right: Sleek Agent Skill Folder */}
            <div
              style={{
                opacity: 0.25 + folderSpring * 0.75,
                transform: `translateY(${interpolate(folderSpring, [0, 1], [24, 0])}px) scale(${interpolate(folderSpring, [0, 1], [0.96, 1])})`,
              }}
            >
              <div
                style={{
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${
                    trickActive ? TOKENS.colors.accent : TONE_STYLES.cyan.border
                  }`,
                  borderRadius: 28,
                  padding: "30px 34px",
                  boxShadow: trickActive
                    ? `0 0 54px ${TOKENS.colors.accentGlow}, 0 22px 44px rgba(0,0,0,0.42)`
                    : "0 18px 36px rgba(0,0,0,0.3)",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    marginBottom: 22,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <FolderOpen size={34} color={TOKENS.colors.accent} />
                    <div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.display,
                          fontSize: 30,
                          fontWeight: 700,
                          color: TOKENS.colors.textPrimary,
                        }}
                      >
                        Agent Skill
                      </div>
                      <div
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 16,
                          color: TOKENS.colors.accent,
                        }}
                      >
                        .agents/skills/safe-migration/
                      </div>
                    </div>
                  </div>
                  <Pill tone="emerald" size="sm">
                    <Zap size={15} /> ON DEMAND
                  </Pill>
                </div>

                {/* Clean tree structure */}
                <div
                  style={{
                    backgroundColor: TOKENS.colors.surfaceMuted,
                    borderRadius: 18,
                    border: `1px solid ${TOKENS.colors.border}`,
                    padding: "20px 24px",
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 21,
                    lineHeight: 1.85,
                    marginBottom: 24,
                  }}
                >
                  <div style={{ color: TOKENS.colors.accent, fontWeight: 700 }}>
                    ├── SKILL.md{" "}
                    <span style={{ color: TOKENS.colors.textMuted, fontSize: 16 }}>
                      ← YAML + playbook
                    </span>
                  </div>
                  <div style={{ color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                    ├── scripts/{" "}
                    <span style={{ color: TOKENS.colors.textMuted, fontSize: 16 }}>
                      ← deterministic code
                    </span>
                  </div>
                  <div style={{ color: TOKENS.colors.accentWarm, fontWeight: 700 }}>
                    └── references/{" "}
                    <span style={{ color: TOKENS.colors.textMuted, fontSize: 16 }}>
                      ← deep edge-case docs
                    </span>
                  </div>
                </div>

                {/* Idle context stat */}
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 18,
                    borderTop: `1px solid ${TOKENS.colors.border}`,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                    <Sparkles size={22} color={TOKENS.colors.accentEmerald} />
                    <span
                      style={{
                        fontFamily: TOKENS.fonts.mono,
                        fontSize: 17,
                        fontWeight: 700,
                        color: TOKENS.colors.textSecondary,
                      }}
                    >
                      IDLE FOOTPRINT
                    </span>
                  </div>
                  <span
                    style={{
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 36,
                      fontWeight: 800,
                      color: TOKENS.colors.accentEmerald,
                    }}
                  >
                    ~80 tok
                  </span>
                </div>
              </div>

              {/* Handwritten Callout */}
              <div
                style={{
                  marginTop: 16,
                  textAlign: "right",
                  fontFamily: TOKENS.fonts.handwritten,
                  fontSize: 38,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                  opacity: noteOpacity,
                }}
              >
                loaded only when your agent actually needs it ↗
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
