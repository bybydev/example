import React from "react";
import { AbsoluteFill } from "remotion";
import { TOKENS, TONE_STYLES } from "./theme/tokens";

export type ThumbnailVariant = {
  /** Unique Remotion <Still id="..." /> (must not be "Thumbnail"). */
  id: string;
  /** Optional output slug (e.g. "b" or "thumbnail-b" -> out/thumbnail-b.png). Defaults to kebab-case of id. */
  slug?: string;
  /** 1280x720 thumbnail component. */
  component: React.FC;
};

const ThumbBackground: React.FC<{ glow?: string }> = ({ glow = "rgba(56,189,248,0.28)" }) => (
  <AbsoluteFill
    style={{
      backgroundImage: `
        radial-gradient(circle at 16% 18%, ${glow}, transparent 46%),
        radial-gradient(circle at 86% 78%, rgba(245,158,11,0.30), transparent 50%),
        linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        ${TOKENS.colors.backgroundGradient}
      `,
      backgroundSize: "100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
    }}
  />
);

const Eyebrow: React.FC<{ children: React.ReactNode; tone?: "cyan" | "amber" | "rose" | "emerald" }> = ({
  children,
  tone = "cyan",
}) => (
  <span
    style={{
      display: "inline-flex",
      alignItems: "center",
      padding: "9px 20px",
      borderRadius: 999,
      backgroundColor: TONE_STYLES[tone].bg,
      border: `2px solid ${TONE_STYLES[tone].border}`,
      color: TONE_STYLES[tone].main,
      fontFamily: TOKENS.fonts.mono,
      fontSize: 21,
      fontWeight: 800,
      letterSpacing: "0.08em",
    }}
  >
    {children}
  </span>
);

/**
 * Primary thumbnail — signature channel style:
 * giant title keywords on the left, bespoke 4-level factory staircase on the right.
 * Bottom-right duration-badge zone (x 1030..1280, y 610..720) kept clear.
 */
export const Thumbnail: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, overflow: "hidden" }}>
      <ThumbBackground />
      <AbsoluteFill
        style={{
          padding: "54px 62px 62px 62px",
          display: "grid",
          gridTemplateColumns: "1.08fr 0.92fr",
          gap: 40,
          alignItems: "center",
        }}
      >
        {/* Left: title keywords */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div style={{ marginBottom: 26 }}>
            <Eyebrow tone="cyan">AI SOFTWARE FACTORIES</Eyebrow>
          </div>
          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 88,
              fontWeight: 800,
              lineHeight: 1.02,
              letterSpacing: "-0.03em",
              color: TOKENS.colors.textPrimary,
              textShadow: "0 12px 36px rgba(0,0,0,0.55)",
            }}
          >
            THE 4 LEVELS
            <br />
            <span style={{ color: TOKENS.colors.accent }}>OF AI</span>{" "}
            <span style={{ color: TOKENS.colors.accentWarm }}>FACTORIES</span>
          </div>
          <div style={{ marginTop: 30 }}>
            <span
              style={{
                display: "inline-flex",
                padding: "12px 22px",
                borderRadius: 14,
                backgroundColor: TONE_STYLES.rose.bg,
                border: `2px solid ${TOKENS.colors.accentRose}`,
                color: TOKENS.colors.accentRose,
                fontFamily: TOKENS.fonts.mono,
                fontSize: 24,
                fontWeight: 800,
              }}
            >
              MOST TEAMS STUCK AT LEVEL 1
            </span>
          </div>
        </div>

        {/* Right: bespoke staircase illustration (kept above y=600) */}
        <div style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
          <svg width={540} height={530} viewBox="0 0 540 530" style={{ overflow: "visible" }}>
            {/* ascending factory steps */}
            <rect x={16} y={400} width={118} height={72} rx={12} fill="rgba(245,158,11,0.18)" stroke={TOKENS.colors.accentWarm} strokeWidth={3} />
            <rect x={152} y={322} width={118} height={150} rx={12} fill="rgba(56,189,248,0.14)" stroke={TOKENS.colors.accent} strokeWidth={3} />
            <rect x={288} y={242} width={118} height={230} rx={12} fill="rgba(56,189,248,0.20)" stroke={TOKENS.colors.accent} strokeWidth={3} />
            <rect x={424} y={158} width={104} height={314} rx={12} fill="rgba(52,211,153,0.18)" stroke={TOKENS.colors.accentEmerald} strokeWidth={3} />
            {/* human role dots climbing */}
            <circle cx={75} cy={378} r={13} fill={TOKENS.colors.accentWarm} />
            <circle cx={211} cy={300} r={13} fill={TOKENS.colors.accent} />
            <circle cx={347} cy={220} r={13} fill={TOKENS.colors.accent} />
            <circle cx={476} cy={132} r={15} fill={TOKENS.colors.accentEmerald} />
            {/* upstream leverage curve */}
            <path d="M 75 360 C 210 250, 350 190, 476 118" fill="none" stroke={TOKENS.colors.accentEmerald} strokeWidth={5} strokeLinecap="round" />
            <polygon points="476,118 452,124 466,142" fill={TOKENS.colors.accentEmerald} />
            {/* clogged PR queue on L1 */}
            <rect x={34} y={330} width={82} height={26} rx={7} fill={TOKENS.colors.surfaceElevated} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} />
            <rect x={42} y={306} width={66} height={22} rx={7} fill={TOKENS.colors.surfaceElevated} stroke={TOKENS.colors.accentRose} strokeWidth={2.5} />
            <text x={75} y={500} textAnchor="middle" fill={TOKENS.colors.accentWarm} fontFamily={TOKENS.fonts.mono} fontSize={25} fontWeight={800}>
              L1
            </text>
            <text x={211} y={500} textAnchor="middle" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize={25} fontWeight={800}>
              L2
            </text>
            <text x={347} y={500} textAnchor="middle" fill={TOKENS.colors.accent} fontFamily={TOKENS.fonts.mono} fontSize={25} fontWeight={800}>
              L3
            </text>
            <text x={476} y={500} textAnchor="middle" fill={TOKENS.colors.accentEmerald} fontFamily={TOKENS.fonts.mono} fontSize={25} fontWeight={800}>
              L4
            </text>
            <text x={270} y={40} textAnchor="middle" fill={TOKENS.colors.textSecondary} fontFamily={TOKENS.fonts.mono} fontSize={20} letterSpacing={3}>
              HUMAN ROLE MOVES UPSTREAM
            </text>
          </svg>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant B — stat clash: the speed paradox in three huge numbers. */
const ThumbnailB: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, overflow: "hidden" }}>
      <ThumbBackground glow="rgba(251,113,133,0.24)" />
      <AbsoluteFill style={{ padding: "48px 62px 54px 62px", display: "flex", flexDirection: "column", alignItems: "center" }}>
        <Eyebrow tone="rose">THE AI SPEED PARADOX</Eyebrow>
        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 168,
            fontWeight: 800,
            lineHeight: 1,
            color: TOKENS.colors.accentRose,
            marginTop: 22,
            textShadow: "0 14px 44px rgba(0,0,0,0.6)",
          }}
        >
          +441%
        </div>
        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 27, color: TOKENS.colors.textSecondary, letterSpacing: "0.06em" }}>
          TIME WAITING IN PR REVIEW
        </div>

        <div style={{ display: "flex", gap: 28, marginTop: 36 }}>
          <div
            style={{
              width: 500,
              borderRadius: 22,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentWarm}`,
              padding: "22px 28px",
              textAlign: "center",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 52, fontWeight: 800, color: TOKENS.colors.accentWarm }}>+51%</div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 6 }}>pull request size</div>
          </div>
          <div
            style={{
              width: 500,
              borderRadius: 22,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentRose}`,
              padding: "22px 28px",
              textAlign: "center",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 52, fontWeight: 800, color: TOKENS.colors.accentRose }}>−11.7%</div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 6 }}>weekly deployments</div>
          </div>
        </div>

        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 44,
            fontWeight: 800,
            color: TOKENS.colors.textPrimary,
            marginTop: 34,
          }}
        >
          Faster code. <span style={{ color: TOKENS.colors.accent }}>Slower factory.</span>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant C — before/after: clogged Level 1 gate vs. glowing Level 4 dark factory. */
const ThumbnailC: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, overflow: "hidden" }}>
      <ThumbBackground glow="rgba(52,211,153,0.22)" />
      <AbsoluteFill style={{ padding: "40px 62px 48px 62px", display: "flex", flexDirection: "column", alignItems: "center" }}>
        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 58,
            fontWeight: 800,
            letterSpacing: "-0.01em",
            color: TOKENS.colors.textPrimary,
            textAlign: "center",
          }}
        >
          WHERE IS <span style={{ color: TOKENS.colors.accentWarm }}>YOUR TEAM</span> STUCK?
        </div>

        <div style={{ display: "flex", gap: 78, marginTop: 34, alignItems: "stretch" }}>
          {/* Level 1 side */}
          <div
            style={{
              width: 500,
              height: 400,
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentWarm}`,
              padding: "26px 28px",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 46, fontWeight: 800, color: TOKENS.colors.accentWarm }}>LEVEL 1</div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>assisted coding · review wall</div>
            <div style={{ marginTop: 26, display: "flex", flexDirection: "column", gap: 12, width: 340 }}>
              {[0, 1, 2].map((i) => (
                <div
                  key={i}
                  style={{
                    height: 52,
                    borderRadius: 12,
                    border: `2px solid ${TOKENS.colors.accentRose}`,
                    backgroundColor: "rgba(251,113,133,0.10)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 20,
                    fontWeight: 700,
                    color: TOKENS.colors.accentRose,
                    transform: `rotate(${-2 + i * 1.6}deg)`,
                  }}
                >
                  PR QUEUED…
                </div>
              ))}
            </div>
            <div style={{ marginTop: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textMuted }}>
              bottleneck: human review
            </div>
          </div>

          {/* VS badge */}
          <div
            style={{
              alignSelf: "center",
              marginLeft: -58,
              marginRight: -58,
              zIndex: 2,
              width: 78,
              height: 78,
              borderRadius: "50%",
              backgroundColor: TOKENS.colors.surfaceElevated,
              border: `3px solid ${TOKENS.colors.textPrimary}`,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontFamily: TOKENS.fonts.display,
              fontSize: 30,
              fontWeight: 800,
              color: TOKENS.colors.textPrimary,
            }}
          >
            VS
          </div>

          {/* Level 4 side */}
          <div
            style={{
              width: 500,
              height: 400,
              borderRadius: 24,
              backgroundColor: TOKENS.colors.surface,
              border: `3px solid ${TOKENS.colors.accentEmerald}`,
              boxShadow: `0 0 44px ${TOKENS.colors.accentEmeraldGlow}`,
              padding: "26px 28px",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 46, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>LEVEL 4</div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>dark factory · lights off</div>
            <div style={{ marginTop: 30, display: "flex", alignItems: "center", gap: 16 }}>
              <span style={{ padding: "14px 18px", borderRadius: 12, border: `2px solid ${TOKENS.colors.accent}`, backgroundColor: "rgba(56,189,248,0.12)", fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.accent }}>
                SPECS IN
              </span>
              <span style={{ fontSize: 34, color: TOKENS.colors.accentEmerald }}>→</span>
              <span style={{ padding: "14px 18px", borderRadius: 12, border: `2px solid ${TOKENS.colors.accentEmerald}`, backgroundColor: "rgba(52,211,153,0.12)", fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                VERIFIED OUT
              </span>
            </div>
            <div style={{ display: "flex", gap: 12, marginTop: 22 }}>
              <Eyebrow tone="cyan">HOLDOUT TESTS</Eyebrow>
              <Eyebrow tone="emerald">DIGITAL TWINS</Eyebrow>
            </div>
            <div style={{ marginTop: "auto", fontFamily: TOKENS.fonts.mono, fontSize: 20, color: TOKENS.colors.textMuted }}>
              humans design the system
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/**
 * A/B/C variants for YouTube Test & Compare.
 * String-literal id/slug entries so CI discovery (scripts/render-thumbnails.mjs) finds them.
 */
export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
