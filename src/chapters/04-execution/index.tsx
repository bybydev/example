import React from "react";
import {
  AlertOctagon,
  CheckCircle2,
  Database,
  Folder,
  GitBranch,
  KeyRound,
  Laptop,
  Shield,
  Terminal,
  Zap,
} from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandLogo } from "../../ui/logos";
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
import { Pill, SceneBeat } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const ExecutionChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p8 = clips[0];
  const p9 = clips[1];
  const p10 = clips[2];
  const p11 = clips[3];

  const b8 = clipRange(p8, chapter.startFrame, 0, 750);
  const b9 = clipRange(p9, chapter.startFrame, b8.end, 750);
  const b10 = clipRange(p10, chapter.startFrame, b9.end, 750);
  const b11 = clipRange(p11, chapter.startFrame, b10.end, 750);

  // Beat 8 cues
  const threeCue = cueFrame(p8, "three", 130, chapter.startFrame);
  const corruptingCue = cueFrame(p8, "corrupting", 290, chapter.startFrame);
  const isolationCue = cueFrame(p8, "isolation", 470, chapter.startFrame);
  const primitiveCue = cueFrame(p8, "primitive", 680, chapter.startFrame);

  // Beat 9 cues
  const worktreesCue = cueFrame(p9, "worktrees", 40, chapter.startFrame);
  const cachingCue = cueFrame(p9, "caching", 250, chapter.startFrame);
  const onboardingCue = cueFrame(p9, "onboarding", 370, chapter.startFrame);
  const databaseCue = cueFrame(p9, "database", 500, chapter.startFrame);
  const deletesCue = cueFrame(p9, "deletes", 690, chapter.startFrame);

  // Beat 10 cues
  const hostCue = cueFrame(p10, "host", 120, chapter.startFrame);
  const containerCue = cueFrame(p10, "container", 370, chapter.startFrame);
  const stripCue = cueFrame(p10, "strip", 490, chapter.startFrame);
  const freedomCue = cueFrame(p10, "freedom", 660, chapter.startFrame);

  // Beat 11 cues
  const drainsCue = cueFrame(p11, "drains", 230, chapter.startFrame);
  const reasoningCue = cueFrame(p11, "reasoning", 380, chapter.startFrame);
  const fasterCue = cueFrame(p11, "faster", 560, chapter.startFrame);
  const halfCue = cueFrame(p11, "half", 690, chapter.startFrame);

  const w8 = sceneWindow(frame, b8.start, b8.end);
  const w9 = sceneWindow(frame, b9.start, b9.end);
  const w10 = sceneWindow(frame, b10.start, b10.end);
  const w11 = sceneWindow(frame, b11.start, b11.end, { keepAtEnd: true });

  const wtPulse = pulse(frame, cachingCue, 64);
  const routePulse = pulse(frame, reasoningCue, 68);
  const routedBarPct = interpolate(frame, [drainsCue, halfCue, halfCue + 28], [100, 100, 45], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone={frame >= b11.start ? "emerald" : "cyan"}>
      {/* Beat 8 SFX */}
      <Sfx name="pop-in" from={threeCue} volume={0.3} />
      <Sfx name="glitch-short" from={corruptingCue} volume={0.32} />
      <Sfx name="magnetic-snap" from={isolationCue} volume={0.3} />
      <Sfx name="chime-positive" from={primitiveCue} durationInFrames={36} volume={0.3} />

      {/* Beat 9 SFX */}
      <Sfx name="pop-in" from={worktreesCue} volume={0.28} />
      <Sfx name="data-blip" from={cachingCue} volume={0.3} />
      <Sfx name="data-blip" from={onboardingCue} volume={0.3} />
      <Sfx name="data-blip" from={databaseCue} volume={0.3} />
      <Sfx name="swish" from={deletesCue} volume={0.3} />

      {/* Beat 10 SFX */}
      <Sfx name="thud-low" from={hostCue} volume={0.32} />
      <Sfx name="power-up" from={containerCue} durationInFrames={36} volume={0.25} />
      <Sfx name="click-subtle" from={stripCue} volume={0.3} />
      <Sfx name="success-ding" from={freedomCue} durationInFrames={34} volume={0.3} />

      {/* Beat 11 SFX */}
      <Sfx name="cash-chime" from={drainsCue} volume={0.28} />
      <Sfx name="click-subtle" from={reasoningCue} volume={0.3} />
      <Sfx name="data-blip" from={fasterCue} volume={0.3} />
      <Sfx name="scale-down" from={halfCue} volume={0.32} />

      {/* BEAT 8: Shared Folder Collision -> Git Worktree Primitive */}
      <SceneBeat window={w8}>
        <div style={{ position: "relative", width: 1760, height: 840 }}>
          <svg width={1760} height={840} viewBox="0 0 1760 840" style={{ position: "absolute", inset: 0 }}>
            {[200, 420, 640].map((y, idx) => (
              <SvgLink
                key={y}
                x1={400}
                y1={y}
                x2={740}
                y2={420}
                progress={progressBetween(frame, threeCue + idx * 6, threeCue + 26 + idx * 6)}
                tone={frame >= corruptingCue ? "rose" : "amber"}
                strokeWidth={3.5}
                dashed
                arrow
              />
            ))}
            {frame >= isolationCue ? (
              <SvgLink
                x1={1170}
                y1={420}
                x2={1320}
                y2={420}
                progress={progressBetween(frame, isolationCue, primitiveCue + 16)}
                tone="cyan"
                strokeWidth={4}
                arrow
              />
            ) : null}
          </svg>

          {/* Left: 3 Competing Terminal Windows */}
          {[
            { name: "Terminal 1", cmd: "git checkout feat/a", y: 144 },
            { name: "Terminal 2", cmd: "npm install stripe", y: 364 },
            { name: "Terminal 3", cmd: "edit checkout.ts", y: 584 },
          ].map((t, idx) => (
            <div
              key={t.name}
              style={{
                position: "absolute",
                left: 60,
                top: t.y,
                width: 340,
                padding: "18px 22px",
                borderRadius: 18,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= corruptingCue ? TONE_STYLES.rose.border : TOKENS.colors.border}`,
                opacity: frame >= threeCue ? springAt(frame, fps, stagger(threeCue, idx, 5)) : 0.35,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 10, fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                <Terminal size={20} color={frame >= corruptingCue ? TOKENS.colors.accentRose : TOKENS.colors.accentWarm} />
                {t.name}
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accentWarm, marginTop: 6 }}>
                $ {t.cmd}
              </div>
            </div>
          ))}

          {/* Center: Single Shared Project Folder Exploding */}
          <div
            style={{
              position: "absolute",
              left: 745,
              top: 255,
              width: 420,
              padding: "30px 32px",
              borderRadius: 26,
              backgroundColor: frame >= corruptingCue ? "rgba(251, 113, 133, 0.14)" : TOKENS.colors.surface,
              border: `2.5px solid ${frame >= corruptingCue ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong}`,
              boxShadow: frame >= corruptingCue ? `0 0 42px ${TOKENS.colors.accentRoseGlow}` : "none",
              textAlign: "center",
            }}
          >
            <div style={{ display: "flex", justifyContent: "center", marginBottom: 12 }}>
              {frame >= corruptingCue ? (
                <AlertOctagon size={46} color={TOKENS.colors.accentRose} />
              ) : (
                <Folder size={46} color={TOKENS.colors.accentWarm} />
              )}
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 30, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
              ~/my-app
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accentRose, marginTop: 12, display: "flex", flexDirection: "column", gap: 6 }}>
              {frame >= corruptingCue ? (
                <>
                  <span>ERR: package-lock.json corrupted</span>
                  <span>ERR: index.lock file exists</span>
                  <span>ERR: unstaged edits overwritten</span>
                </>
              ) : (
                <span style={{ color: TOKENS.colors.textSecondary }}>Shared working tree</span>
              )}
            </div>
          </div>

          {/* Right: Clean Git Worktree Primitive Reveal */}
          <div
            style={{
              position: "absolute",
              left: 1326,
              top: 280,
              width: 390,
              padding: "32px 28px",
              borderRadius: 26,
              backgroundColor: TOKENS.colors.surface,
              border: `2.5px solid ${frame >= primitiveCue ? TOKENS.colors.accent : TOKENS.colors.border}`,
              boxShadow: frame >= primitiveCue ? `0 0 38px ${TOKENS.colors.accentGlow}` : "none",
              opacity: frame >= isolationCue ? 1 : 0.2,
              textAlign: "center",
            }}
          >
            <div style={{ display: "flex", justifyContent: "center", marginBottom: 14 }}>
              <GitBranch size={46} color={TOKENS.colors.accent} />
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 700, color: TOKENS.colors.accent, letterSpacing: "0.08em" }}>
              BUILT-IN PRIMITIVE
            </div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 38, fontWeight: 700, color: TOKENS.colors.textPrimary, marginTop: 6 }}>
              git worktree
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 10 }}>
              1 repo · N isolated folders
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 9: Git Worktrees in Action (No SectionTitle) */}
      <SceneBeat window={w9}>
        <div style={{ position: "relative", width: 1760, height: 850 }}>
          <svg width={1760} height={850} viewBox="0 0 1760 850" style={{ position: "absolute", inset: 0 }}>
            {[
              { y: 100, start: worktreesCue, tone: "emerald" as const },
              { y: 270, start: cachingCue, tone: "cyan" as const },
              { y: 440, start: onboardingCue, tone: "cyan" as const },
              { y: 610, start: databaseCue, tone: "cyan" as const },
            ].map((branch, idx) => (
              <g key={branch.y}>
                <SvgLink
                  x1={370}
                  y1={360}
                  x2={740}
                  y2={branch.y}
                  progress={progressBetween(frame, branch.start, branch.start + 26)}
                  tone={branch.tone}
                  strokeWidth={idx === 0 ? 3 : 4}
                  dashed={idx === 0}
                  arrow
                />
                {idx > 0 && frame >= branch.start + 14 ? (
                  <SvgPacket
                    x1={370}
                    y1={360}
                    x2={740}
                    y2={branch.y}
                    progress={(wtPulse + idx * 0.3) % 1}
                    tone="cyan"
                    radius={7}
                  />
                ) : null}
              </g>
            ))}
          </svg>

          {/* Left: Shared .git Core */}
          <div
            style={{
              position: "absolute",
              left: 40,
              top: 255,
              width: 330,
              height: 210,
              borderRadius: 26,
              backgroundColor: TOKENS.colors.surface,
              border: `2.5px solid ${TOKENS.colors.accent}`,
              boxShadow: `0 0 36px ${TOKENS.colors.accentGlow}`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              gap: 10,
            }}
          >
            <GitBranch size={44} color={TOKENS.colors.accent} />
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
              Shared .git
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.textSecondary }}>
              1 commit history · 0 clones
            </div>
          </div>

          {/* Right: 4 Parallel Worktree Lanes */}
          {[
            {
              dir: "~/my-app (main)",
              branch: "main",
              worker: "Clean · Untouched by agents",
              top: 38,
              active: frame >= worktreesCue,
              tone: "emerald" as const,
            },
            {
              dir: "../wt-cache",
              branch: "feat/checkout-cache",
              worker: "Worker 1 · Checkout caching · tests passing",
              top: 208,
              active: frame >= cachingCue,
              tone: "cyan" as const,
            },
            {
              dir: "../wt-email",
              branch: "feat/onboarding-email",
              worker: "Worker 2 · Onboarding email flow · building",
              top: 378,
              active: frame >= onboardingCue,
              tone: "cyan" as const,
            },
            {
              dir: "../wt-tests",
              branch: "test/db-coverage",
              worker: "Worker 3 · Missing DB tests · running",
              top: 548,
              active: frame >= databaseCue,
              tone: "cyan" as const,
            },
          ].map((lane) => {
            const lt = TONE_STYLES[lane.tone];
            return (
              <div
                key={lane.dir}
                style={{
                  position: "absolute",
                  left: 750,
                  right: 40,
                  top: lane.top,
                  height: 124,
                  borderRadius: 20,
                  padding: "0 28px",
                  backgroundColor: lane.active ? TOKENS.colors.surface : TOKENS.colors.surfaceMuted,
                  border: `2px solid ${lane.active ? lt.main : TOKENS.colors.border}`,
                  boxShadow: lane.active ? `0 0 26px ${lt.glow}` : "none",
                  opacity: lane.active ? 1 : 0.25,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div>
                  <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.textPrimary }}>
                      {lane.dir}
                    </span>
                    <Pill tone={lane.tone} size="sm">
                      {lane.branch}
                    </Pill>
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                    {lane.worker}
                  </div>
                </div>
                {lane.active ? <CheckCircle2 size={30} color={lt.main} /> : null}
              </div>
            );
          })}

          {/* Bottom 1-Command Cleanup Bar */}
          <div
            style={{
              position: "absolute",
              left: 40,
              right: 40,
              bottom: 18,
              padding: "16px 26px",
              borderRadius: 16,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `1.5px solid ${frame >= deletesCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              fontFamily: TOKENS.fonts.mono,
              fontSize: 19,
            }}
          >
            <span style={{ color: TOKENS.colors.accent }}>
              $ git worktree add ../wt-cache -b feat/checkout-cache
            </span>
            <span style={{ color: frame >= deletesCue ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted, fontWeight: 700 }}>
              Merge done → $ git worktree remove ../wt-cache ✓
            </span>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 10: Docker Blast-Radius Containment Shield (No SectionTitle) */}
      <SceneBeat window={w10}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.15fr 0.85fr",
            gap: 56,
            alignItems: "center",
            height: 840,
          }}
        >
          {/* Left: Glowing Docker Container Box */}
          <div style={slideUpStyle(frame, fps, b10.start + 4, 18)}>
            <div
              style={{
                position: "relative",
                padding: "38px 36px",
                borderRadius: 32,
                backgroundColor: frame >= containerCue ? "rgba(56, 189, 248, 0.08)" : TOKENS.colors.surfaceMuted,
                border: `3px dashed ${
                  frame >= freedomCue
                    ? TOKENS.colors.accentEmerald
                    : frame >= containerCue
                      ? TOKENS.colors.accent
                      : TOKENS.colors.borderStrong
                }`,
                boxShadow:
                  frame >= containerCue ? `0 0 48px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 26,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <BrandLogo name="docker" size={40} badge tone="cyan" />
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      Ephemeral Worker Container
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accent }}>
                      --network=restricted · single worktree mounted
                    </div>
                  </div>
                </div>
                <Pill tone={frame >= freedomCue ? "emerald" : "cyan"} size="sm">
                  {frame >= freedomCue ? "SAFE AUTONOMY" : "SANDBOX"}
                </Pill>
              </div>

              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 20 }}>
                <div
                  style={{
                    padding: "22px 24px",
                    borderRadius: 20,
                    backgroundColor: TOKENS.colors.surface,
                    border: `1.5px solid ${TONE_STYLES.cyan.border}`,
                  }}
                >
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accent, fontWeight: 700 }}>
                    MOUNTED ONLY
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, marginTop: 6 }}>
                    /workspace/wt-cache
                  </div>
                  <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                    Full read/write freedom inside branch
                  </div>
                </div>

                <div
                  style={{
                    padding: "22px 24px",
                    borderRadius: 20,
                    backgroundColor: TOKENS.colors.surface,
                    border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                  }}
                >
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                    DISPOSABLE SERVICES
                  </div>
                  <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, marginTop: 6 }}>
                    Local Test DB + Redis
                  </div>
                  <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                    Reset cleanly after every run
                  </div>
                </div>
              </div>

              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  padding: "16px 22px",
                  borderRadius: 16,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `1.5px solid ${TONE_STYLES.emerald.border}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  color: TOKENS.colors.accentEmerald,
                  opacity: 0.35 + fadeIn(frame, freedomCue, 14) * 0.65,
                }}
              >
                <Shield size={24} />
                Agent iterates freely inside · Zero blast radius outside
              </div>
            </div>
          </div>

          {/* Right: 3 Protected Host / Prod Assets Blocked by Shield */}
          <div style={slideUpStyle(frame, fps, b10.start + 10, 18)}>
            <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
              <Pill tone={frame >= stripCue ? "emerald" : "rose"} size="md" style={{ alignSelf: "flex-start" }}>
                {frame >= stripCue ? "BLOCKED AT BOUNDARY" : "EXPOSED ON HOST MACHINE"}
              </Pill>

              {[
                {
                  icon: Laptop,
                  title: "Host Home Directory",
                  threat: "Blocked: accidental rm -rf ~",
                },
                {
                  icon: KeyRound,
                  title: "Production Secrets (.env.prod)",
                  threat: "Stripped from container env",
                },
                {
                  icon: Database,
                  title: "Live Production Database",
                  threat: "Outbound network calls blocked",
                },
              ].map((asset, idx) => {
                const shielded = frame >= stripCue + idx * 5;
                return (
                  <div
                    key={asset.title}
                    style={{
                      padding: "22px 26px",
                      borderRadius: 20,
                      backgroundColor: TOKENS.colors.surface,
                      border: `2px solid ${
                        shielded
                          ? TONE_STYLES.emerald.border
                          : frame >= hostCue
                            ? TOKENS.colors.accentRose
                            : TOKENS.colors.border
                      }`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      gap: 18,
                    }}
                  >
                    <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
                      <asset.icon
                        size={30}
                        color={shielded ? TOKENS.colors.accentEmerald : TOKENS.colors.accentRose}
                      />
                      <div>
                        <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 24, fontWeight: 700 }}>
                          {asset.title}
                        </div>
                        <div
                          style={{
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 15,
                            color: shielded ? TOKENS.colors.accentEmerald : TOKENS.colors.accentRose,
                            marginTop: 4,
                          }}
                        >
                          {asset.threat}
                        </div>
                      </div>
                    </div>
                    <Pill tone={shielded ? "emerald" : "rose"} size="sm">
                      {shielded ? "SAFE" : "AT RISK"}
                    </Pill>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 11: Smart Model Routing Switchboard (No SectionTitle, keepAtEnd: true) */}
      <SceneBeat window={w11}>
        <div style={{ position: "relative", width: 1760, height: 840 }}>
          <svg width={1760} height={840} viewBox="0 0 1760 840" style={{ position: "absolute", inset: 0 }}>
            {/* Tickets -> Top Frontier Lane */}
            <SvgLink
              x1={370}
              y1={230}
              x2={640}
              y2={230}
              progress={progressBetween(frame, reasoningCue, reasoningCue + 24)}
              tone="amber"
              strokeWidth={4}
              arrow
            />
            {/* Tickets -> Bottom Fast Worker Lane */}
            <SvgLink
              x1={370}
              y1={560}
              x2={640}
              y2={560}
              progress={progressBetween(frame, fasterCue, fasterCue + 24)}
              tone="emerald"
              strokeWidth={4}
              arrow
            />
            {frame >= reasoningCue + 10 ? (
              <SvgPacket x1={370} y1={230} x2={640} y2={230} progress={routePulse} tone="amber" radius={8} />
            ) : null}
            {frame >= fasterCue + 10 ? (
              <SvgPacket x1={370} y1={560} x2={640} y2={560} progress={(routePulse + 0.5) % 1} tone="emerald" radius={8} />
            ) : null}
          </svg>

          {/* Left Column: Incoming Tasks */}
          <div style={{ position: "absolute", left: 20, top: 96, width: 345, display: "flex", flexDirection: "column", gap: 22 }}>
            <Pill tone="cyan" size="md" style={{ alignSelf: "flex-start" }}>
              INCOMING QUEUE
            </Pill>
            {[
              { label: "Architecture Plan", tier: "HIGH", tone: "amber" as const },
              { label: "Gnarly Race Bug", tier: "HIGH", tone: "amber" as const },
              { label: "Scoped Component", tier: "FAST", tone: "emerald" as const },
              { label: "Unit Test Suite", tier: "FAST", tone: "emerald" as const },
            ].map((task) => (
              <div
                key={task.label}
                style={{
                  padding: "18px 20px",
                  borderRadius: 16,
                  backgroundColor: TOKENS.colors.surface,
                  border: `1.5px solid ${TONE_STYLES[task.tone].border}`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 22, fontWeight: 700 }}>{task.label}</span>
                <Pill tone={task.tone} size="sm">
                  {task.tier}
                </Pill>
              </div>
            ))}
          </div>

          {/* Center Column: 2 Routing Lanes */}
          <div style={{ position: "absolute", left: 648, top: 100, width: 570, display: "flex", flexDirection: "column", gap: 66 }}>
            <div
              style={{
                padding: "32px 30px",
                borderRadius: 24,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= reasoningCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                boxShadow: frame >= reasoningCue ? `0 0 34px ${TOKENS.colors.accentWarmGlow}` : "none",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 14 }}>
                <Pill tone="amber" size="md">
                  TIER 1 · FRONTIER REASONING
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accentWarm }}>
                  ~20% calls
                </span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>
                Plan · Debug · Final Review
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                Highest intelligence where ambiguity actually lives
              </div>
            </div>

            <div
              style={{
                padding: "32px 30px",
                borderRadius: 24,
                backgroundColor: TOKENS.colors.surface,
                border: `2.5px solid ${frame >= fasterCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                boxShadow: frame >= fasterCue ? `0 0 34px ${TOKENS.colors.accentEmeraldGlow}` : "none",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 14 }}>
                <Pill tone="emerald" size="md">
                  <Zap size={18} />
                  TIER 2 · FAST WORKER MODELS
                </Pill>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                  ~80% calls
                </span>
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700 }}>
                Scoped Code · Tests · Lint Fixes
              </div>
              <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 8 }}>
                Fast, cheap execution against clear specs &amp; CI gates
              </div>
            </div>
          </div>

          {/* Right Column: Monthly Spend Drop Comparison */}
          <div
            style={{
              position: "absolute",
              right: 20,
              top: 100,
              width: 440,
              height: 615,
              padding: "30px 28px",
              borderRadius: 26,
              backgroundColor: TOKENS.colors.surfaceMuted,
              border: `2px solid ${frame >= halfCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.textSecondary, letterSpacing: "0.08em" }}>
              MONTHLY TOKEN SPEND
            </div>

            <div style={{ display: "flex", alignItems: "flex-end", justifyContent: "space-around", height: 390, paddingBottom: 10 }}>
              {/* All-Frontier Bar */}
              <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 28, fontWeight: 800, color: TOKENS.colors.accentRose }}>
                  100%
                </span>
                <div
                  style={{
                    width: 112,
                    height: 310,
                    borderRadius: 18,
                    background: `linear-gradient(180deg, ${TOKENS.colors.accentRose}, ${TOKENS.colors.accentWarm})`,
                    boxShadow: frame >= drainsCue ? `0 0 28px ${TOKENS.colors.accentRoseGlow}` : "none",
                  }}
                />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                  All Frontier
                </span>
              </div>

              {/* Routed Factory Bar */}
              <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 28, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                  {Math.round(routedBarPct)}%
                </span>
                <div
                  style={{
                    width: 112,
                    height: Math.round((routedBarPct / 100) * 310),
                    borderRadius: 18,
                    backgroundColor: TOKENS.colors.accentEmerald,
                    boxShadow: frame >= halfCue ? `0 0 32px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                  }}
                />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                  Routed
                </span>
              </div>
            </div>

            <div style={{ textAlign: "center", opacity: 0.25 + fadeIn(frame, halfCue, 14) * 0.75 }}>
              <Pill tone="emerald" size="md">
                CUTS TOKEN SPEND IN HALF · SAME QUALITY
              </Pill>
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
