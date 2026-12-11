import React from "react";
import { Bot } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { clipRange, cueFrame, fadeIn, progressBetween, sceneWindow, slideUpStyle, springAt } from "../../ui/motion";
import { CodePanel } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import { MeterBar, Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

const PR_LINES: CodeLine[] = [
  { text: "feat(payments): split checkout flow", tone: "cyan", highlight: true },
  { text: " src/checkout/session.ts  |  +212 -48", tone: "neutral" },
  { text: " src/checkout/retry.ts    |  +96 -12", tone: "neutral" },
  { text: " test/checkout.test.ts    |  +140 -0", tone: "neutral" },
];

const DIFF_LINES: CodeLine[] = [
  { text: "function notify(user) {", tone: "neutral" },
  { text: "  send(user.profile.email)", tone: "rose", highlight: true },
  { text: "}", tone: "neutral" },
  { text: "// reviewer: where is the null check?", tone: "amber" },
];

const NITPICKS = ["Style nitpick", "Speculative warning", "Minor rename", "Duplicate comment", "Formatting", "Unused variable"] as const;

export const BotsChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const [clip7, clip8, clip9] = clips;
  const beat7 = clipRange(clip7, chapter.startFrame, 0, chapter.durationInFrames);
  const beat8 = clipRange(clip8, chapter.startFrame, 0, chapter.durationInFrames);
  const beat9 = clipRange(clip9, chapter.startFrame, 0, chapter.durationInFrames);

  const floodCue = cueFrame(clip7, "flood", 422, chapter.startFrame);
  const collapseCue = cueFrame(clip7, "collapse", 584, chapter.startFrame);
  const maskingCue = cueFrame(clip7, "dashboards", 745, chapter.startFrame);
  const quicklyCue = cueFrame(clip8, "quickly", 718, chapter.startFrame);
  const automaticallyCue = cueFrame(clip9, "automatically", 179, chapter.startFrame);

  const boundariesCue = cueFrame(clip8, "boundaries", 285, chapter.startFrame);
  const standardsCue = cueFrame(clip8, "standards", 581, chapter.startFrame);
  const violatesCue = cueFrame(clip8, "violates", 794, chapter.startFrame);
  const duplicatesCue = cueFrame(clip8, "duplicates", 847, chapter.startFrame);

  const bounceCue = cueFrame(clip9, "bounce", 296, chapter.startFrame);
  const staleCue = cueFrame(clip9, "stale", 596, chapter.startFrame);
  const filtersCue = cueFrame(clip9, "filters", 764, chapter.startFrame);

  const window7 = sceneWindow(frame, beat7.start, beat7.end, {});
  const window8 = sceneWindow(frame, beat8.start, beat8.end, {});
  const window9 = sceneWindow(frame, beat9.start, beat9.end, { keepAtEnd: true });

  const botBadgeP = fadeIn(frame, beat7.start + 14, 16);
  const glide7P = progressBetween(frame, maskingCue, maskingCue + 40);
  const dashP = springAt(frame, fps, maskingCue + 30);
  const collapsed = frame >= collapseCue;

  const zoomP = progressBetween(frame, boundariesCue, boundariesCue + 52);
  const standardsP = springAt(frame, fps, standardsCue);
  const violatesP = springAt(frame, fps, violatesCue);
  const duplicatesP = springAt(frame, fps, duplicatesCue);

  const trapGlideP = progressBetween(frame, staleCue, staleCue + 40);
  const trap2P = springAt(frame, fps, staleCue + 34);
  const filtersP = springAt(frame, fps, filtersCue);
  const rounds = frame >= bounceCue ? Math.min(9, 1 + Math.floor((frame - bounceCue) / 42)) : 1;
  const packetFwd = frame >= automaticallyCue ? ((frame - automaticallyCue) % 56) / 56 : 0;
  const packetRet = frame >= automaticallyCue ? (((frame - automaticallyCue) + 28) % 56) / 56 : 0;

  const outerBoxes = [
    { label: "Auth Service", x: 40, y: 30, key: "auth" },
    { label: "Billing Service", x: 1180, y: 30, key: "billing" },
    { label: "Data Layer", x: 40, y: 430, key: "data" },
    { label: "API Gateway", x: 1180, y: 430, key: "gateway" },
  ] as const;

  return (
    <Stage chapterIndex="04" chapterTitle={chapter.title} tone="amber">
      <Sfx name="bubble-pop" from={floodCue} volume={0.3} />
      <Sfx name="bubble-pop" from={floodCue + 14} volume={0.2} />
      <Sfx name="bubble-pop" from={floodCue + 28} volume={0.2} />
      <Sfx name="toggle-off" from={collapseCue} volume={0.28} />
      <Sfx name="error-buzz" from={maskingCue} volume={0.3} />
      <Sfx name="scale-down" from={boundariesCue} volume={0.3} />
      <Sfx name="pop-in" from={standardsCue} volume={0.3} />
      <Sfx name="pop-in" from={violatesCue} volume={0.3} />
      <Sfx name="ping-radar" from={duplicatesCue} volume={0.3} />
      <Sfx name="typing-loop" from={bounceCue} durationInFrames={60} volume={0.14} />
      <Sfx name="glitch-short" from={staleCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={filtersCue} volume={0.32} />

      <SceneBeat window={window7}>
        <div style={{ position: "relative", width: "100%", height: 760 }}>
          <div
            style={{
              position: "absolute",
              left: "50%",
              top: 70,
              width: 900,
              marginLeft: -450,
              transform: `translateX(${interpolate(glide7P, [0, 1], [0, -420])}px)`,
            }}
          >
            <div style={{ position: "relative", backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.cyan.border}`, borderRadius: 26, padding: "26px 30px", minHeight: 520 }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 18 }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 32, fontWeight: 800, color: TOKENS.colors.textPrimary }}>PR #482 · feat(payments)</span>
                {botBadgeP > 0.01 ? (
                  <span
                    style={{
                      opacity: botBadgeP,
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 8,
                      padding: "8px 16px",
                      borderRadius: 999,
                      backgroundColor: TONE_STYLES.amber.bg,
                      border: `1.5px solid ${TONE_STYLES.amber.border}`,
                      color: TOKENS.colors.accentWarm,
                      fontFamily: TOKENS.fonts.mono,
                      fontSize: 19,
                      fontWeight: 800,
                    }}
                  >
                    <Bot size={20} /> AI Review Bot · 0m 12s
                  </span>
                ) : null}
              </div>
              <CodePanel title="files changed" tone="cyan" lines={PR_LINES} revealProgress={progressBetween(frame, beat7.start + 10, floodCue)} fontSize={20} />
              <div style={{ minHeight: 270, marginTop: 20 }}>
                {frame < floodCue ? (
                  <div style={{ display: "flex", gap: 10, alignItems: "center", color: TOKENS.colors.textSecondary, fontSize: 22 }}>
                    <span>Bot is reviewing</span>
                    {[0, 1, 2].map((i) => (
                      <span
                        key={i}
                        style={{
                          width: 10,
                          height: 10,
                          borderRadius: "50%",
                          backgroundColor: TOKENS.colors.accentWarm,
                          opacity: 0.45 + Math.abs(Math.sin((frame + i * 9) * 0.12)) * 0.7,
                        }}
                      />
                    ))}
                  </div>
                ) : !collapsed ? (
                  <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                    {NITPICKS.map((label, idx) => {
                      const p = springAt(frame, fps, floodCue + idx * 13);
                      return p > 0.01 ? (
                        <div
                          key={label}
                          style={{
                            opacity: p,
                            transform: `translateX(${interpolate(p, [0, 1], [36, 0])}px)`,
                            padding: "12px 18px",
                            borderRadius: 14,
                            backgroundColor: TONE_STYLES.amber.bg,
                            border: `1.5px solid ${TONE_STYLES.amber.border}`,
                            color: TOKENS.colors.accentWarm,
                            fontFamily: TOKENS.fonts.mono,
                            fontSize: 20,
                            fontWeight: 700,
                          }}
                        >
                          {label}
                        </div>
                      ) : (
                        <div key={label} style={{ height: 54 }} />
                      );
                    })}
                  </div>
                ) : (
                  <div style={slideUpStyle(frame, fps, collapseCue, 16)}>
                    <Pill tone="neutral" size="lg">Collapsed · Ignored by reviewer</Pill>
                  </div>
                )}
              </div>
            </div>
          </div>

          {dashP > 0.01 ? (
            <div style={{ position: "absolute", left: 1010, top: 150, width: 700, opacity: dashP, transform: `translateX(${interpolate(dashP, [0, 1], [40, 0])}px)` }}>
              <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, borderRadius: 26, padding: "30px 34px" }}>
                <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 22, fontWeight: 800, letterSpacing: "0.06em", color: TOKENS.colors.accentRose, marginBottom: 24 }}>
                  DASHBOARD · DX WARNING
                </div>
                <div style={{ marginBottom: 26 }}>
                  <MeterBar label="Bot first response — looks fast" percent={96 * dashP} tone="emerald" valueLabel="12s" height={26} />
                </div>
                <MeterBar label="First human review — the reality" percent={100 * dashP} tone="rose" valueLabel="17.6h" height={26} />
                <div style={{ marginTop: 24, fontSize: 24, color: TOKENS.colors.textSecondary, lineHeight: 1.4 }}>
                  Instant bot replies mask climbing human pickup times.
                </div>
              </div>
            </div>
          ) : null}
        </div>
      </SceneBeat>

      <SceneBeat window={window8}>
        <div style={{ width: "100%", maxWidth: 1620, margin: "0 auto" }}>
          <div
            style={{
              position: "relative",
              height: 600,
              transform: `scale(${interpolate(zoomP, [0, 1], [1.06, 0.94]) + interpolate(progressBetween(frame, boundariesCue + 52, standardsCue), [0, 1], [0, -0.04])})`,
              transformOrigin: "center center",
            }}
          >
            <div style={{ position: "absolute", inset: 0, border: `2px dashed rgba(255,255,255,0.18)`, borderRadius: 28, backgroundColor: "rgba(255,255,255,0.02)" }} />
            {outerBoxes.map((box) => {
              const isBilling = box.key === "billing";
              const isGateway = box.key === "gateway";
              const lit = (isBilling && frame >= violatesCue) || (isGateway && frame >= duplicatesCue);
              const litP = isBilling ? violatesP : isGateway ? duplicatesP : 0;
              return (
                <div
                  key={box.key}
                  style={{
                    position: "absolute",
                    left: box.x,
                    top: box.y,
                    width: 380,
                    height: 130,
                    borderRadius: 20,
                    backgroundColor: lit ? TONE_STYLES.rose.bg : "rgba(20,27,48,0.72)",
                    border: `2px solid ${lit ? TONE_STYLES.rose.main : TOKENS.colors.border}`,
                    boxShadow: lit ? `0 0 30px ${TONE_STYLES.rose.glow}` : "none",
                    padding: "18px 22px",
                    opacity: fadeIn(frame, boundariesCue, 20),
                  }}
                >
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: lit ? TOKENS.colors.accentRose : TOKENS.colors.textSecondary }}>
                    {box.label.toUpperCase()}
                  </div>
                  {lit && litP > 0.01 ? (
                    <div style={{ opacity: litP, marginTop: 10, fontSize: 21, fontWeight: 700, color: TOKENS.colors.accentRose }}>
                      {isBilling ? "Violates invariant" : "Duplicates existing service"}
                    </div>
                  ) : null}
                </div>
              );
            })}
            <div style={{ position: "absolute", left: "50%", top: 150, width: 640, marginLeft: -320, borderRadius: 18, boxShadow: frame >= quicklyCue ? `0 0 38px ${TONE_STYLES.emerald.glow}` : "none" }}>
              <CodePanel title="diff-window.ts" badge="CAUGHT ✓" tone="emerald" lines={DIFF_LINES} revealProgress={progressBetween(frame, beat8.start + 10, boundariesCue)} fontSize={21} />
              <div style={{ textAlign: "center", marginTop: 14, fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>
                Missing null check → caught
              </div>
            </div>
            {frame >= boundariesCue ? (
              <div
                style={{
                  position: "absolute",
                  left: "50%",
                  bottom: 10,
                  transform: "translateX(-50%)",
                  opacity: fadeIn(frame, boundariesCue, 20),
                  maxWidth: 760,
                  textAlign: "center",
                  padding: "12px 24px",
                  borderRadius: 18,
                  backgroundColor: TONE_STYLES.rose.bg,
                  border: `2px solid ${TONE_STYLES.rose.border}`,
                  color: TOKENS.colors.accentRose,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 22,
                  fontWeight: 800,
                }}
              >
                Architecture · Cross-Service Boundaries · Business Rules — 70% Missed (Qodo)
              </div>
            ) : null}
          </div>

          <div style={{ minHeight: 132, marginTop: 16 }}>
            {standardsP > 0.01 ? (
              <div
                style={{
                  opacity: standardsP,
                  transform: `translateY(${interpolate(standardsP, [0, 1], [18, 0])}px)`,
                  backgroundColor: TOKENS.colors.surface,
                  border: `2px solid ${TONE_STYLES.amber.border}`,
                  borderRadius: 22,
                  padding: "22px 30px",
                  display: "grid",
                  gridTemplateColumns: "1fr auto",
                  gap: 30,
                  alignItems: "center",
                }}
              >
                <MeterBar label="Standards documented vs reliably followed — access is not adherence" percent={34.6 * progressBetween(frame, standardsCue, standardsCue + 44)} tone="amber" valueLabel="34.6%" height={24} />
                <Pill tone="amber" size="lg">Access ≠ Adherence</Pill>
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>

      <SceneBeat window={window9}>
        <div style={{ width: "100%", maxWidth: 1620, margin: "0 auto" }}>
          <div style={slideUpStyle(frame, fps, beat9.start + 6, 18)}>
            <SectionTitle title="Two New Automation Traps" tone="amber" style={{ marginBottom: 24 }} />
          </div>

          <div style={{ position: "relative", height: 340 }}>
            <div
              style={{
                position: "absolute",
                left: "50%",
                top: 10,
                width: 980,
                marginLeft: -490,
                transform: `translateX(${interpolate(trapGlideP, [0, 1], [0, -310])}px)`,
              }}
            >
              <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, borderRadius: 24, padding: "24px 28px" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 14 }}>
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentWarm }}>TRAP 1 · AGENT ↔ BOT PING-PONG</span>
                  {frame >= bounceCue ? (
                    <Pill tone="rose" size="md">Token burn · Round {rounds}</Pill>
                  ) : (
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: TOKENS.colors.textMuted }}>no round cap</span>
                  )}
                </div>
                <div style={{ display: "grid", gridTemplateColumns: "1fr 420px 1fr", gap: 8, alignItems: "center" }}>
                  <div style={{ textAlign: "center", padding: "20px 12px", borderRadius: 16, backgroundColor: TONE_STYLES.cyan.bg, border: `2px solid ${TONE_STYLES.cyan.border}` }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Coding Agent</div>
                    <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 4 }}>pushes revision</div>
                  </div>
                  <svg width="420" height="170" viewBox="0 0 420 170" style={{ overflow: "visible" }}>
                    <line x1="8" x2="412" y1="55" y2="55" stroke={TOKENS.colors.accent} strokeWidth="4" strokeLinecap="round" />
                    <polygon points="412,55 390,44 390,66" fill={TOKENS.colors.accent} />
                    <line x1="412" x2="8" y1="118" y2="118" stroke={TOKENS.colors.accentWarm} strokeWidth="4" strokeLinecap="round" />
                    <polygon points="8,118 30,107 30,129" fill={TOKENS.colors.accentWarm} />
                    {frame >= automaticallyCue ? (
                      <g>
                        <circle cx={interpolate(packetFwd, [0, 1], [16, 400])} cy="55" r="24" fill={TONE_STYLES.cyan.glow} />
                        <circle cx={interpolate(packetFwd, [0, 1], [16, 400])} cy="55" r="10" fill={TOKENS.colors.accent} stroke="#fff" strokeWidth="2" />
                        <circle cx={interpolate(packetRet, [0, 1], [404, 20])} cy="118" r="24" fill={TONE_STYLES.amber.glow} />
                        <circle cx={interpolate(packetRet, [0, 1], [404, 20])} cy="118" r="10" fill={TOKENS.colors.accentWarm} stroke="#fff" strokeWidth="2" />
                      </g>
                    ) : null}
                    <text x="210" y="100" textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize="18">
                      v1 → v2 → v3 revisions bouncing
                    </text>
                  </svg>
                  <div style={{ textAlign: "center", padding: "20px 12px", borderRadius: 16, backgroundColor: TONE_STYLES.amber.bg, border: `2px solid ${TONE_STYLES.amber.border}` }}>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 800, color: TOKENS.colors.textPrimary }}>Review Bot</div>
                    <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, marginTop: 4 }}>requests changes</div>
                  </div>
                </div>
              </div>
            </div>

            {trap2P > 0.01 ? (
              <div style={{ position: "absolute", right: 0, top: 10, width: 600, opacity: trap2P, transform: `translateX(${interpolate(trap2P, [0, 1], [40, 0])}px)` }}>
                <div style={{ backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, borderRadius: 24, padding: "24px 28px" }}>
                  <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accentRose, marginBottom: 16 }}>TRAP 2 · STALE APPROVAL</div>
                  <div style={{ display: "flex", flexDirection: "column", gap: 12, fontSize: 23 }}>
                    <div style={{ display: "flex", justifyContent: "space-between", padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.emerald.bg, border: `1.5px solid ${TONE_STYLES.emerald.border}` }}>
                      <span>Approved commit v1</span><span style={{ color: TOKENS.colors.accentEmerald, fontWeight: 800 }}>✓ Approved</span>
                    </div>
                    <div style={{ display: "flex", justifyContent: "space-between", padding: "12px 16px", borderRadius: 12, backgroundColor: TONE_STYLES.rose.bg, border: `1.5px solid ${TONE_STYLES.rose.border}` }}>
                      <span>Silent push v2</span><span style={{ color: TOKENS.colors.accentRose, fontWeight: 800 }}>unverified</span>
                    </div>
                    <div style={{ textAlign: "center", fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textSecondary }}>badge never invalidated → main</div>
                  </div>
                </div>
              </div>
            ) : null}
          </div>

          <div style={{ minHeight: 100, marginTop: 14 }}>
            {filtersP > 0.01 ? (
              <div
                style={{
                  opacity: filtersP,
                  transform: `translateY(${interpolate(filtersP, [0, 1], [18, 0])}px)`,
                  textAlign: "center",
                  padding: "24px 30px",
                  borderRadius: 20,
                  backgroundColor: TONE_STYLES.emerald.bg,
                  border: `2px solid ${TONE_STYLES.emerald.border}`,
                  fontFamily: TOKENS.fonts.display,
                  fontSize: 34,
                  fontWeight: 800,
                  color: TOKENS.colors.textPrimary,
                }}
              >
                Fast first-pass filter <span style={{ color: TOKENS.colors.accentRose }}>≠</span> architectural accountability
              </div>
            ) : null}
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
