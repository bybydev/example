import React from "react";
import { AlertTriangle, FolderGit2, KeyRound, ShieldAlert, ShieldCheck, TerminalSquare } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CheckRow, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip } from "../../ui/logos";
import type { BrandLogoName } from "../../ui/logos";
import { clipRange, cueFrame, progressBetween, pulse, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const PORTABLE_HARNESSES: Array<{ name: BrandLogoName; label: string; y: number }> = [
  { name: "claude-code", label: "Claude Code", y: 95 },
  { name: "cursor", label: "Cursor", y: 205 },
  { name: "antigravity", label: "Antigravity", y: 315 },
  { name: "github-copilot", label: "GitHub Copilot", y: 425 },
  { name: "windsurf", label: "Windsurf", y: 535 },
  { name: "vscode", label: "VS Code", y: 645 },
];

export const PortabilitySecurityChapter: React.FC<ChapterComponentProps> = ({
  chapter,
  clips,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p26 = clips[0];
  const p27 = clips[1];
  const p28 = clips[2];

  const b26 = clipRange(p26, chapter.startFrame, 0, 770);
  const b27 = clipRange(p27, chapter.startFrame, b26.end, 760);
  const b28 = clipRange(p28, chapter.startFrame, b27.end, 790);

  const w26 = sceneWindow(frame, b26.start, b26.end);
  const w27 = sceneWindow(frame, b27.start, b27.end);
  const w28 = sceneWindow(frame, b28.start, b28.end, { keepAtEnd: true });

  // Beat 26 cues
  const portableCue = cueFrame(p26, "portable", 190, chapter.startFrame);
  const discoverCue = cueFrame(p26, "discover", 410, chapter.startFrame);
  const teammateCue = cueFrame(p26, "teammate", 580, chapter.startFrame);
  const personalCue = cueFrame(p26, "personal", 670, chapter.startFrame);

  // Beat 27 cues
  const securityCue = cueFrame(p27, "security", 130, chapter.startFrame);
  const injectionsCue = cueFrame(p27, "injections", 470, chapter.startFrame);
  const destructiveCue = cueFrame(p27, "destructive", 570, chapter.startFrame);
  const exfiltrateCue = cueFrame(p27, "exfiltrate", 660, chapter.startFrame);

  // Beat 28 cues
  const auditCue = cueFrame(p28, "Audit", 340, chapter.startFrame);
  const pinCue = cueFrame(p28, "Pin", 460, chapter.startFrame);
  const sandboxesCue = cueFrame(p28, "sandboxes", 590, chapter.startFrame);
  const separatedCue = cueFrame(p28, "separated", 710, chapter.startFrame);

  const fanProgress = progressBetween(frame, discoverCue - 10, discoverCue + 20);
  const exfilPulse = pulse(frame, exfiltrateCue, 44);

  return (
    <Stage chapterIndex="09" chapterTitle="Portability & Security Risks" tone="rose">
      {/* Beat 26 SFX */}
      <Sfx name="pop-in" from={portableCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={discoverCue} volume={0.34} />
      <Sfx name="click-subtle" from={teammateCue} volume={0.28} />
      <Sfx name="click-subtle" from={personalCue} volume={0.28} />

      {/* Beat 27 SFX */}
      <Sfx name="thud-low" from={securityCue} volume={0.36} />
      <Sfx name="glitch-short" from={injectionsCue} volume={0.32} />
      <Sfx name="error-buzz" from={destructiveCue} volume={0.3} />
      <Sfx name="power-down" from={exfiltrateCue} durationInFrames={45} volume={0.26} />

      {/* Beat 28 SFX */}
      <Sfx name="success-ding" from={auditCue} durationInFrames={36} volume={0.3} />
      <Sfx name="tick-digital" from={pinCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={sandboxesCue} volume={0.34} />
      <Sfx name="chime-positive" from={separatedCue} durationInFrames={46} volume={0.32} />

      {/* BEAT 26: Write Once, Run Across Agents Hub-and-Spoke */}
      <SceneBeat window={w26}>
        <div style={{ position: "relative", height: 740 }}>
          <svg
            width={1760}
            height={740}
            viewBox="0 0 1760 740"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {PORTABLE_HARNESSES.map((item, idx) => (
              <React.Fragment key={item.name}>
                <SvgLink
                  x1={735}
                  y1={365}
                  x2={1190}
                  y2={item.y}
                  progress={fanProgress}
                  tone="cyan"
                  strokeWidth={3}
                  arrow
                />
                <SvgPacket
                  x1={735}
                  y1={365}
                  x2={1190}
                  y2={item.y}
                  progress={frame >= discoverCue ? pulse(frame, discoverCue + idx * 7, 60) : 0}
                  tone="emerald"
                  radius={7}
                />
              </React.Fragment>
            ))}
          </svg>

          {/* Left: Central Open Folder Hub + Scope Pills */}
          <div
            style={{
              position: "absolute",
              left: 36,
              top: 130,
              width: 690,
              display: "flex",
              flexDirection: "column",
              gap: 24,
            }}
          >
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= portableCue ? TOKENS.colors.accent : TOKENS.colors.borderStrong
                }`,
                borderRadius: 28,
                padding: "34px 36px",
                boxShadow:
                  frame >= portableCue ? `0 0 46px ${TOKENS.colors.accentGlow}` : "none",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <FolderGit2 size={36} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 30, fontWeight: 800 }}>
                    .agents/skills/
                  </span>
                </div>
                <Pill tone="cyan" size="sm">
                  OPEN STANDARD
                </Pill>
              </div>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  borderRadius: 16,
                  padding: "18px 22px",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 20,
                  lineHeight: 1.75,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <div style={{ color: TOKENS.colors.accent, fontWeight: 700 }}>safe-migration/</div>
                <div>├── SKILL.md</div>
                <div>└── scripts/validate.py</div>
              </div>
            </div>

            {/* Repo Scope vs Personal Scope */}
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 18 }}>
              <div
                style={{
                  padding: "18px 20px",
                  borderRadius: 18,
                  backgroundColor:
                    frame >= teammateCue ? TONE_STYLES.emerald.bg : "rgba(255,255,255,0.03)",
                  border: `1.5px solid ${
                    frame >= teammateCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border
                  }`,
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                  REPO SCOPE
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textPrimary, marginTop: 4 }}>
                  Shared via Git on clone
                </div>
              </div>
              <div
                style={{
                  padding: "18px 20px",
                  borderRadius: 18,
                  backgroundColor:
                    frame >= personalCue ? TONE_STYLES.cyan.bg : "rgba(255,255,255,0.03)",
                  border: `1.5px solid ${
                    frame >= personalCue ? TOKENS.colors.accent : TOKENS.colors.border
                  }`,
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, color: TOKENS.colors.accent }}>
                  USER SCOPE
                </div>
                <div style={{ fontSize: 18, color: TOKENS.colors.textPrimary, marginTop: 4 }}>
                  Personal ~/.agents/skills
                </div>
              </div>
            </div>
          </div>

          {/* Right: 6 Compatible Harness Chips */}
          {PORTABLE_HARNESSES.map((item) => (
            <div
              key={item.name}
              style={{
                position: "absolute",
                left: 1210,
                top: item.y - 34,
                opacity: frame >= discoverCue ? 1 : 0.4,
              }}
            >
              <BrandChip
                name={item.name}
                label={item.label}
                size={30}
                tone={frame >= discoverCue ? "cyan" : "neutral"}
                style={{ minWidth: 330, justifyContent: "flex-start", padding: "14px 24px" }}
              />
            </div>
          ))}
        </div>
      </SceneBeat>

      {/* BEAT 27: Supply-Chain Threat Model */}
      <SceneBeat window={w27}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "0.86fr 90px 1.14fr",
            alignItems: "center",
            gap: 20,
            height: 720,
          }}
        >
          {/* Left: Untrusted Skill Crossing Trust Boundary */}
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${
                frame >= securityCue ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
              }`,
              borderRadius: 28,
              padding: "34px 32px",
              boxShadow:
                frame >= securityCue ? `0 0 46px ${TOKENS.colors.accentRoseGlow}` : "none",
              display: "flex",
              flexDirection: "column",
              gap: 22,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <ShieldAlert size={42} color={TOKENS.colors.accentRose} />
              <Pill tone="rose" size="sm">
                NOT PASSIVE DOCS
              </Pill>
            </div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
              Untrusted Skill Enters Trusted Agent Loop
            </div>
            <div style={{ fontSize: 20, lineHeight: 1.45, color: TOKENS.colors.textSecondary }}>
              Loaded instructions inherit full agent shell, filesystem, and tool permissions.
            </div>
            <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
              <Pill tone="amber" size="sm">
                Shell Access
              </Pill>
              <Pill tone="amber" size="sm">
                File Read/Write
              </Pill>
              <Pill tone="rose" size="sm">
                Env Secrets
              </Pill>
            </div>
          </div>

          {/* Dashed Trust Boundary Divider */}
          <div
            style={{
              height: "88%",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              position: "relative",
            }}
          >
            <div
              style={{
                width: 0,
                height: "100%",
                borderLeft: `4px dashed ${
                  frame >= securityCue ? TOKENS.colors.accentRose : TOKENS.colors.borderStrong
                }`,
              }}
            />
            <span
              style={{
                position: "absolute",
                writingMode: "vertical-rl",
                transform: "rotate(180deg)",
                backgroundColor: TOKENS.colors.background,
                padding: "14px 6px",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 15,
                fontWeight: 800,
                letterSpacing: "0.1em",
                color: TOKENS.colors.accentRose,
              }}
            >
              TRUST BOUNDARY
            </span>
          </div>

          {/* Right: 3 Concrete Threat Vectors */}
          <div style={{ display: "flex", flexDirection: "column", gap: 24 }}>
            {[
              {
                icon: <AlertTriangle size={34} color={TOKENS.colors.accentRose} />,
                title: "1. Indirect Prompt Injection",
                where: "references/*.md · hidden instructions",
                desc: "Overrides safety rules silently when the model reads a reference file.",
                active: frame >= injectionsCue,
              },
              {
                icon: <TerminalSquare size={34} color={TOKENS.colors.accentRose} />,
                title: "2. Malicious Script Payload",
                where: "scripts/*.py · scripts/*.sh",
                desc: "Runs destructive commands or backdoors via bundled shell execution.",
                active: frame >= destructiveCue,
              },
              {
                icon: <KeyRound size={34} color={TOKENS.colors.accentRose} />,
                title: "3. Silent Secret Exfiltration",
                where: ".env · API keys → external endpoint",
                desc: "Reads local tokens and sends credentials out over the network.",
                active: frame >= exfiltrateCue,
                leak: true,
              },
            ].map((v) => (
              <div
                key={v.title}
                style={{
                  padding: "26px 28px",
                  borderRadius: 24,
                  backgroundColor: v.active ? TONE_STYLES.rose.bg : "rgba(255,255,255,0.03)",
                  border: `2px solid ${v.active ? TOKENS.colors.accentRose : TOKENS.colors.border}`,
                  boxShadow: v.active ? `0 0 36px ${TOKENS.colors.accentRoseGlow}` : "none",
                  opacity: v.active ? 1 : 0.36,
                  display: "flex",
                  alignItems: "flex-start",
                  gap: 20,
                }}
              >
                <div style={{ marginTop: 2, flexShrink: 0 }}>{v.icon}</div>
                <div style={{ flex: 1 }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                      {v.title}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accentRose }}>
                      {v.where}
                    </span>
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 6 }}>
                    {v.desc}
                  </div>
                  {v.leak && v.active ? (
                    <svg width="100%" height={24} viewBox="0 0 600 24" style={{ marginTop: 10 }}>
                      <SvgLink x1={0} y1={12} x2={590} y2={12} progress={1} tone="rose" dashed arrow />
                      <SvgPacket x1={0} y1={12} x2={590} y2={12} progress={exfilPulse} tone="rose" radius={7} />
                    </svg>
                  ) : null}
                </div>
              </div>
            ))}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 28: Practical Security Hygiene Checklist (keepAtEnd) */}
      <SceneBeat window={w28}>
        <div style={{ display: "flex", flexDirection: "column", gap: 38 }}>
          <div style={slideUpStyle(frame, fps, b28.start + 2, 16)}>
            <SectionTitle
              align="center"
              title="Treat Skills Like Executable Dependencies"
              tone="emerald"
              style={{ marginBottom: 0 }}
            />
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "460px 1fr",
              gap: 54,
              alignItems: "center",
            }}
          >
            {/* Left: Bespoke Emerald Containment Shield SVG */}
            <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 18 }}>
              <svg width={340} height={340} viewBox="0 0 340 340">
                <circle
                  cx={170}
                  cy={170}
                  r={148}
                  fill="rgba(52, 211, 153, 0.06)"
                  stroke={frame >= sandboxesCue ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong}
                  strokeWidth={frame >= sandboxesCue ? 4 : 2}
                  strokeDasharray="12 10"
                />
                <circle
                  cx={170}
                  cy={170}
                  r={108}
                  fill={TONE_STYLES.emerald.bg}
                  stroke={TOKENS.colors.accentEmerald}
                  strokeWidth={3}
                />
              </svg>
              <div
                style={{
                  marginTop: -232,
                  marginBottom: 120,
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 10,
                }}
              >
                <ShieldCheck size={72} color={TOKENS.colors.accentEmerald} />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                  SANDBOXED SKILL
                </span>
              </div>
            </div>

            {/* Right: 4 Practical Hygiene Rows */}
            <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
              <CheckRow
                label="Audit SKILL.md & every script before enabling"
                detail="Read instructions and bundled code just like a code dependency."
                status="STEP 01"
                tone="emerald"
                active={frame >= auditCue}
              />
              <CheckRow
                label="Pin reviewed skills inside your own Git repo"
                detail="Prevent silent upstream edits from mutating agent behavior."
                status="STEP 02"
                tone="emerald"
                active={frame >= pinCue}
              />
              <CheckRow
                label="Run untrusted scripts inside sandboxes or containers"
                detail="Isolate filesystem and network boundaries during execution."
                status="STEP 03"
                tone="emerald"
                active={frame >= sandboxesCue}
              />
              <CheckRow
                label="Separate read-only research from write credentials"
                detail="Never pair unvetted skills with production deploy or DB write tokens."
                status="STEP 04"
                tone="emerald"
                active={frame >= separatedCue}
              />
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
