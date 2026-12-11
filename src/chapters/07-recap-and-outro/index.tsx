import React from "react";
import { Activity, Compass, Map, Scissors, Server } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import type { SemanticTone } from "../../theme/tokens";
import { clipRange, cueFrame, sceneWindow, slideUpStyle } from "../../ui/motion";
import { OutroScene } from "../../ui/OutroScene";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

type PlaybookRow = {
  num: string;
  title: string;
  sub: string;
  badge: string;
  tone: SemanticTone;
  startWord: string;
  accentWord: string;
  icon: (color: string) => React.ReactNode;
};

const ROWS: PlaybookRow[] = [
  {
    num: "01",
    title: "Thin ~100-Line Map, Not a Giant Manual",
    sub: "Treat your repository as the outer harness pointing to versioned docs.",
    badge: "MAP > MANUAL",
    tone: "cyan",
    startWord: "first",
    accentWord: "map",
    icon: (c) => <Map size={26} color={c} />,
  },
  {
    num: "02",
    title: "Pair Upfront Guides With Deterministic Sensors",
    sub: "Steer before action and mechanically verify & repair afterward.",
    badge: "GUIDES + SENSORS",
    tone: "cyan",
    startWord: "second",
    accentWord: "sensors",
    icon: (c) => <Compass size={26} color={c} />,
  },
  {
    num: "03",
    title: "Inspect Traces → Ship Scripts & Actionable Linters",
    sub: "Turn recurring failures into self-correcting checks with fix hints.",
    badge: "TRACE → SCRIPT",
    tone: "emerald",
    startWord: "third",
    accentWord: "linters",
    icon: (c) => <Activity size={26} color={c} />,
  },
  {
    num: "04",
    title: "Pin Container Floors + Verify Against the Live App",
    sub: "Eliminate OOM noise and close the loop with real runtime ground truth.",
    badge: "LIVE SANDBOX",
    tone: "emerald",
    startWord: "fourth",
    accentWord: "live",
    icon: (c) => <Server size={26} color={c} />,
  },
  {
    num: "05",
    title: "Measure Harness Cost & Delete Outdated Scaffolding",
    sub: "Benchmark regularly and prune dead assumptions as models improve.",
    badge: "MEASURE & PRUNE",
    tone: "amber",
    startWord: "finally",
    accentWord: "delete",
    icon: (c) => <Scissors size={26} color={c} />,
  },
];

export const RecapOutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const c16 = clips[0];
  const c17 = clips[1];
  const b16 = clipRange(c16, chapter.startFrame, 0, chapter.durationInFrames);
  const b17 = clipRange(c17, chapter.startFrame, b16.end, chapter.durationInFrames);
  const d16 = c16?.durationInFrames ?? 300;

  const startCues = ROWS.map((r, i) =>
    cueFrame(c16, r.startWord, Math.round(d16 * (0.1 + i * 0.15)), chapter.startFrame)
  );
  const accentCues = ROWS.map((r, i) =>
    cueFrame(c16, r.accentWord, Math.round(d16 * (0.2 + i * 0.15)), chapter.startFrame)
  );
  const closingCue = cueFrame(c16, "strong", Math.round(d16 * 0.87), chapter.startFrame);

  const w16 = sceneWindow(frame, b16.start, b16.end);

  return (
    <Stage chapterIndex="07" chapterTitle={chapter.title} tone="emerald">
      <Sfx name="pop-in" from={startCues[0]} volume={0.26} />
      <Sfx name="pop-in" from={startCues[1]} volume={0.26} />
      <Sfx name="pop-in" from={startCues[2]} volume={0.26} />
      <Sfx name="pop-in" from={startCues[3]} volume={0.26} />
      <Sfx name="pop-in" from={startCues[4]} volume={0.26} />
      <Sfx name="success-ding" from={closingCue} durationInFrames={36} volume={0.28} />

      {/* Paragraph 16 — 5-rule playbook, fixed-height rows, flex-start so nothing jumps */}
      <SceneBeat window={w16}>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "stretch",
            justifyContent: "flex-start",
            height: 972,
            paddingTop: 24,
            width: 1460,
            margin: "0 auto",
          }}
        >
          <SectionTitle
            title="The 5-Rule Harness Engineering Playbook"
            tone="emerald"
            align="center"
            style={{ marginBottom: 24 }}
          />

          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            {ROWS.map((row, i) => {
              const startCue = startCues[i];
              const accentCue = accentCues[i];
              const t = TONE_STYLES[row.tone];
              const isAccented = frame >= accentCue;

              return (
                <div key={row.num} style={{ height: 102 }}>
                  {frame >= startCue ? (
                    <div
                      style={{
                        ...slideUpStyle(frame, fps, startCue, 20),
                        height: 102,
                        borderRadius: 20,
                        backgroundColor: TOKENS.colors.surface,
                        border: `2px solid ${isAccented ? t.main : t.border}`,
                        boxShadow: isAccented
                          ? `0 0 32px ${t.glow}, 0 12px 26px rgba(0,0,0,0.34)`
                          : `0 0 16px ${t.glow}`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        padding: "0 28px",
                        gap: 20,
                      }}
                    >
                      <div style={{ display: "flex", alignItems: "center", gap: 20 }}>
                        <div
                          style={{
                            width: 56,
                            height: 56,
                            borderRadius: 16,
                            backgroundColor: t.bg,
                            border: `1.5px solid ${t.border}`,
                            display: "flex",
                            alignItems: "center",
                            justifyContent: "center",
                            flexShrink: 0,
                          }}
                        >
                          {row.icon(t.main)}
                        </div>
                        <div>
                          <div style={{ display: "flex", alignItems: "baseline", gap: 12 }}>
                            <span
                              style={{
                                fontFamily: TOKENS.fonts.mono,
                                fontSize: 18,
                                fontWeight: 800,
                                color: t.main,
                              }}
                            >
                              {row.num}
                            </span>
                            <span
                              style={{
                                fontFamily: TOKENS.fonts.display,
                                fontSize: 30,
                                fontWeight: 700,
                                color: TOKENS.colors.textPrimary,
                              }}
                            >
                              {row.title}
                            </span>
                          </div>
                          <div
                            style={{
                              fontSize: 17,
                              color: TOKENS.colors.textSecondary,
                              marginTop: 4,
                            }}
                          >
                            {row.sub}
                          </div>
                        </div>
                      </div>

                      <div
                        style={{
                          opacity: isAccented ? 1 : 0.65,
                          flexShrink: 0,
                        }}
                      >
                        <Pill tone={row.tone} size="sm">
                          {row.badge}
                        </Pill>
                      </div>
                    </div>
                  ) : (
                    <div
                      style={{
                        height: 102,
                        borderRadius: 20,
                        border: "1.5px dashed rgba(255, 255, 255, 0.08)",
                      }}
                    />
                  )}
                </div>
              );
            })}
          </div>

          {/* Closing thesis banner — mounts cleanly on "strong" (4.5s settle time) */}
          {frame >= closingCue ? (
            <div
              style={{
                ...slideUpStyle(frame, fps, closingCue, 18),
                display: "flex",
                justifyContent: "center",
                marginTop: 28,
              }}
            >
              <div
                style={{
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.main}`,
                  borderRadius: 999,
                  padding: "14px 36px",
                  boxShadow: `0 0 38px ${TONE_STYLES.emerald.glow}`,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 23,
                  fontWeight: 800,
                  color: TONE_STYLES.emerald.main,
                }}
              >
                Well-Harnessed Agent &gt; Unconstrained Frontier Model
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      {/* Paragraph 17 — CTA-only OutroScene */}
      <OutroScene
        clip={c17}
        chapterStartFrame={chapter.startFrame}
        durationInFrames={chapter.durationInFrames}
        startFrame={b17.start}
      />
    </Stage>
  );
};
