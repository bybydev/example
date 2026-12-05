import React from "react";
import { Cpu, Lock } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, SvgLink, SvgPacket } from "../../ui/diagrams";
import { cueFrame, progressBetween, springAt } from "../../ui/motion";
import { Pill } from "../../ui/primitives";
import type { PortraitShortSceneProps } from "../SocialShort";

export const ZeroContextScriptsShort: React.FC<PortraitShortSceneProps> = ({
  clip,
  startGlobal,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const validationCue = cueFrame(clip, "validation", 160, startGlobal);
  const terminalCue = cueFrame(clip, "terminal", 420, startGlobal);
  const neverCue = cueFrame(clip, "never", 520, startGlobal);
  const outputCue = cueFrame(clip, "output", 640, startGlobal);

  const execPacket = progressBetween(frame, terminalCue, terminalCue + 40);
  const lockedOut = frame >= neverCue;
  const stdoutSpring = springAt(frame, fps, outputCue);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 18, width: "100%" }}>
      <Sfx name="slide" from={validationCue} durationInFrames={28} volume={0.26} />
      <Sfx name="typing-loop" from={terminalCue} durationInFrames={54} volume={0.16} />
      <Sfx name="toggle-off" from={neverCue} volume={0.3} />
      <Sfx name="chime-positive" from={outputCue} durationInFrames={44} volume={0.3} />

      {/* Top: Outside Context Sandbox */}
      <div
        style={{
          border: `2.5px dashed ${
            lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong
          }`,
          borderRadius: 28,
          padding: 24,
          backgroundColor: "rgba(23, 33, 56, 0.6)",
          display: "flex",
          flexDirection: "column",
          gap: 18,
        }}
      >
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <Pill tone="emerald" size="md">
            OUTSIDE CONTEXT WINDOW
          </Pill>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <Lock size={22} color={lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted} />
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 17,
                fontWeight: 800,
                color: lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted,
              }}
            >
              {lockedOut ? "0 TOK READ" : "ON DISK"}
            </span>
          </div>
        </div>

        <CodePanel
          title="scripts/validate_migration.py"
          badge="400 lines · ~3,200 tok"
          tone={frame >= validationCue ? "emerald" : "cyan"}
          fontSize={19}
          lines={[
            { text: "def check_migration(sql_path: str):", tone: "cyan" },
            { text: "    ast = parse_postgres_ddl(sql_path)" },
            { text: "    if not ast.has_lock_timeout():", tone: "amber", highlight: frame >= terminalCue },
            { text: '        return fail(line=14, err="missing lock")', tone: "rose", highlight: frame >= terminalCue },
            { text: "    # ... 390 lines never enter LLM context ...", tone: "neutral" },
          ]}
        />
      </div>

      {/* Middle: Vertical Shell Execution Gate */}
      <div style={{ display: "flex", alignItems: "center", justifyContent: "center", gap: 24 }}>
        <div
          style={{
            display: "inline-flex",
            alignItems: "center",
            gap: 14,
            padding: "14px 24px",
            borderRadius: 18,
            backgroundColor: TOKENS.colors.surface,
            border: `2px solid ${
              frame >= terminalCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border
            }`,
            boxShadow:
              frame >= terminalCue ? `0 0 32px ${TOKENS.colors.accentEmeraldGlow}` : "none",
          }}
        >
          <Cpu size={28} color={TOKENS.colors.accentEmerald} />
          <div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800 }}>
              SHELL EXEC GATE
            </div>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, color: TOKENS.colors.textSecondary }}>
              Code stays on disk · stdout returns
            </div>
          </div>
        </div>

        <svg width={90} height={116} viewBox="0 0 90 116">
          <SvgLink x1={45} y1={4} x2={45} y2={112} progress={execPacket} tone="emerald" strokeWidth={4.5} arrow />
          <SvgPacket x1={45} y1={4} x2={45} y2={112} progress={execPacket} tone="emerald" radius={9} />
        </svg>
      </div>

      {/* Bottom: Agent Context Window Receiving 28 Tokens */}
      <div
        style={{
          backgroundColor: TOKENS.colors.surface,
          border: `2.5px solid ${frame >= outputCue ? TOKENS.colors.accent : TOKENS.colors.borderStrong}`,
          borderRadius: 28,
          padding: 26,
          boxShadow: frame >= outputCue ? `0 0 42px ${TOKENS.colors.accentGlow}` : "none",
          display: "flex",
          flexDirection: "column",
          gap: 18,
        }}
      >
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <Pill tone="cyan" size="md">
            AGENT CONTEXT WINDOW
          </Pill>
          <span
            style={{
              fontFamily: TOKENS.fonts.mono,
              fontSize: 22,
              fontWeight: 800,
              color: TOKENS.colors.accentEmerald,
            }}
          >
            ONLY 28 TOKENS
          </span>
        </div>

        <div
          style={{
            opacity: 0.25 + stdoutSpring * 0.75,
            transform: `translateY(${interpolate(stdoutSpring, [0, 1], [14, 0])}px)`,
          }}
        >
          <CodePanel
            title="stdout · pass/fail JSON"
            badge="DETERMINISTIC"
            tone="emerald"
            fontSize={20}
            lines={[
              { text: "{" },
              { text: '  "ok": false,', tone: "rose", highlight: frame >= outputCue },
              { text: '  "line": 14,', tone: "amber" },
              { text: '  "error": "missing lock_timeout"', tone: "emerald" },
              { text: "}" },
            ]}
          />
        </div>
      </div>
    </div>
  );
};
