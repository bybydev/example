import React from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Activity, Layers, RefreshCw, ShieldCheck } from "lucide-react";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, sceneWindow, slideUpStyle } from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";
import type { SemanticTone } from "../../theme/tokens";

const ROWS: Array<{
  n: string;
  title: string;
  detail: string;
  tag: string;
  tone: SemanticTone;
  cueWord: string;
  fallback: number;
  Icon: React.FC<{ size?: number; color?: string }>;
}> = [
  {
    n: "01",
    title: "Machine-Enforced Boundaries Up Front",
    detail: "Automated import-linter / ArchUnit contracts so agents copy clean patterns from day one",
    tag: "ENFORCE",
    tone: "cyan",
    cueWord: "boundaries",
    fallback: 241,
    Icon: ShieldCheck,
  },
  {
    n: "02",
    title: "Structural CI & IDE Tripwires",
    detail: "Duplication, cross-file reuse, complexity & error-masking gates in CI and Quality MCP",
    tag: "GUARD",
    tone: "cyan",
    cueWord: "tripwires",
    fallback: 437,
    Icon: Activity,
  },
  {
    n: "03",
    title: "Dedicated Refactoring & Legacy Budget",
    detail: "Protected capacity every cycle so shared modules and >12m legacy code stop calcifying",
    tag: "BUDGET",
    tone: "amber",
    cueWord: "budget",
    fallback: 696,
    Icon: Layers,
  },
  {
    n: "04",
    title: "TDD-Guarded Generative Ref-AI-ctoring",
    detail: "Lock external behavior with tests and use agents to pay down existing debt continuously",
    tag: "PAY DOWN",
    tone: "emerald",
    cueWord: "driven",
    fallback: 845,
    Icon: RefreshCw,
  },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const recap = clips[0];
  const outro = clips[1];
  const b16 = clipRange(recap, chapter.startFrame, 0, chapter.durationInFrames);

  const guardrailsCue = cueFrame(recap, "guardrails", 143, chapter.startFrame);
  const cues = ROWS.map((r) => cueFrame(recap, r.cueWord, r.fallback, chapter.startFrame));
  const trueCue = cueFrame(recap, "True", 977, chapter.startFrame);
  const teamCue = cueFrame(recap, "team", 1109, chapter.startFrame);

  const w16 = sceneWindow(frame, b16.start, b16.end);

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={cues[0]} volume={0.28} />
      <Sfx name="pop-in" from={cues[1]} volume={0.28} />
      <Sfx name="pop-in" from={cues[2]} volume={0.28} />
      <Sfx name="pop-in" from={cues[3]} volume={0.28} />
      <Sfx name="data-blip" from={trueCue} volume={0.24} />
      <Sfx name="success-ding" from={teamCue} volume={0.3} />

      <SceneBeat window={w16}>
        <div style={{ display: "flex", flexDirection: "column", gap: 18, paddingTop: 28 }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-end" }}>
            <div>
              <SectionTitle
                title="The Anti-Debt Playbook for Autonomous Coding"
                tone="emerald"
                style={{ marginBottom: 6 }}
              />
              <div style={slideUpStyle(frame, fps, b16.start + 6, 14)}>
                <span style={{ fontSize: 22, color: TOKENS.colors.textSecondary }}>
                  Keep machine-speed delivery without drowning in the hidden tax — put four guardrails in place now:
                </span>
              </div>
            </div>

            {/* 4-Guardrail Live Progress Indicator */}
            <div style={{ ...slideUpStyle(frame, fps, guardrailsCue, 12), display: "flex", gap: 10, paddingBottom: 4 }}>
              {ROWS.map((r, i) => {
                const active = frame >= cues[i];
                const t = TONE_STYLES[r.tone];
                return (
                  <div
                    key={r.n}
                    style={{
                      width: 52,
                      height: 36,
                      borderRadius: 10,
                      backgroundColor: active ? t.bg : "rgba(255,255,255,0.04)",
                      border: `1.5px solid ${active ? t.main : TOKENS.colors.border}`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 16,
                      fontWeight: 800,
                      color: active ? t.main : TOKENS.colors.textMuted,
                    }}
                  >
                    {r.n}
                  </div>
                );
              })}
            </div>
          </div>

          {/* 4 Fixed-Height Playbook Rows (flex-start, semantic color accents) */}
          <div style={{ display: "flex", flexDirection: "column", justifyContent: "flex-start", gap: 14 }}>
            {ROWS.map((row, i) => {
              const t = TONE_STYLES[row.tone];
              const nextCue = i < ROWS.length - 1 ? cues[i + 1] : trueCue;
              const spotlight = frame >= cues[i] && frame < nextCue;
              return (
                <div key={row.n} style={slideUpStyle(frame, fps, cues[i], 20)}>
                  <div
                    style={{
                      height: 108,
                      borderRadius: 20,
                      border: `2px solid ${spotlight ? t.main : t.border}`,
                      borderLeft: `6px solid ${t.main}`,
                      backgroundColor: TOKENS.colors.surface,
                      boxShadow: spotlight
                        ? `0 0 32px ${t.glow}, 0 14px 32px rgba(0,0,0,0.32)`
                        : "0 10px 24px rgba(0,0,0,0.24)",
                      display: "flex",
                      alignItems: "center",
                      gap: 22,
                      padding: "0 28px",
                    }}
                  >
                    <div
                      style={{
                        width: 54,
                        height: 54,
                        borderRadius: 16,
                        backgroundColor: t.bg,
                        border: `1.5px solid ${t.border}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        flexShrink: 0,
                      }}
                    >
                      <row.Icon size={26} color={t.main} />
                    </div>

                    <div style={{ flex: 1 }}>
                      <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                        <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 900, color: t.main }}>
                          {row.n}
                        </span>
                        <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 29, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                          {row.title}
                        </span>
                      </div>
                      <div style={{ fontSize: 18, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
                        {row.detail}
                      </div>
                    </div>

                    <Pill tone={row.tone} size="sm">{row.tag}</Pill>
                  </div>
                </div>
              );
            })}
          </div>

          {/* 2-Phase Closing Thesis Takeaway Banner */}
          <div style={{ height: 106 }}>
            <div style={slideUpStyle(frame, fps, trueCue, 18)}>
              <div
                style={{
                  height: 106,
                  borderRadius: 20,
                  border: `2px solid ${frame >= teamCue ? TOKENS.colors.accentEmerald : TONE_STYLES.emerald.border}`,
                  backgroundColor: "rgba(52, 211, 153, 0.10)",
                  boxShadow: frame >= teamCue ? `0 0 40px ${TOKENS.colors.accentEmeraldGlow}` : "0 12px 28px rgba(0,0,0,0.28)",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 6,
                  padding: "0 32px",
                  textAlign: "center",
                }}
              >
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.textSecondary }}>
                  TRUE ENGINEERING SPEED ≠ HOW FAST YOU GENERATE CODE TODAY
                </div>
                <div style={slideUpStyle(frame, fps, teamCue, 12)}>
                  <div
                    style={{
                      fontFamily: TOKENS.fonts.display,
                      fontSize: 32,
                      fontWeight: 700,
                      color: TOKENS.colors.accentEmerald,
                    }}
                  >
                    It&apos;s how fast your team &amp; agents can still change that code a year from now.
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      <OutroScene
        clip={outro}
        chapterStartFrame={chapter.startFrame}
        durationInFrames={chapter.durationInFrames}
      />
    </Stage>
  );
};
