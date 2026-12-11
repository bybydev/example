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

const Backdrop: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <AbsoluteFill
    style={{
      backgroundColor: TOKENS.colors.background,
      color: TOKENS.colors.textPrimary,
      fontFamily: TOKENS.fonts.sans,
      overflow: "hidden",
    }}
  >
    <AbsoluteFill
      style={{
        backgroundImage: `
          radial-gradient(circle at 14% 20%, rgba(56, 189, 248, 0.30), transparent 46%),
          radial-gradient(circle at 86% 74%, rgba(245, 158, 11, 0.32), transparent 50%),
          radial-gradient(circle at 74% 22%, rgba(251, 113, 133, 0.20), transparent 42%),
          linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
          linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
          ${TOKENS.colors.backgroundGradient}
        `,
        backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
      }}
    />
    {children}
  </AbsoluteFill>
);

const Eyebrow: React.FC<{ children: React.ReactNode; tone?: "cyan" | "rose" | "amber" }> = ({ children, tone = "cyan" }) => (
  <div
    style={{
      display: "inline-flex",
      alignSelf: "flex-start",
      alignItems: "center",
      gap: 10,
      padding: "9px 20px",
      borderRadius: 999,
      backgroundColor: TONE_STYLES[tone].bg,
      border: `2px solid ${TONE_STYLES[tone].border}`,
      color: TONE_STYLES[tone].main,
      fontFamily: TOKENS.fonts.mono,
      fontSize: 21,
      fontWeight: 800,
      letterSpacing: "0.08em",
      marginBottom: 24,
    }}
  >
    {children}
  </div>
);

/** Primary Thumbnail — signature left title-keywords + right bespoke PR funnel/gate illustration. */
export const Thumbnail: React.FC = () => {
  return (
    <Backdrop>
      <AbsoluteFill
        style={{
          padding: "54px 62px 62px 62px",
          display: "grid",
          gridTemplateColumns: "1.05fr 0.95fr",
          gap: 40,
          alignItems: "center",
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <Eyebrow>8.1M PRs ANALYZED</Eyebrow>
          <div
            style={{
              fontFamily: TOKENS.fonts.display,
              fontSize: 70,
              fontWeight: 800,
              lineHeight: 1.04,
              letterSpacing: "-0.03em",
              textShadow: "0 12px 36px rgba(0, 0, 0, 0.55)",
            }}
          >
            AI MADE
            <br />
            <span style={{ color: TOKENS.colors.accentRose }}>CODE REVIEW</span>
            <br />
            THE BOTTLENECK
          </div>
          <div
            style={{
              marginTop: 28,
              display: "inline-flex",
              alignSelf: "flex-start",
              padding: "12px 22px",
              borderRadius: 14,
              backgroundColor: TONE_STYLES.rose.bg,
              border: `2px solid ${TOKENS.colors.accentRose}`,
              fontFamily: TOKENS.fonts.mono,
              fontSize: 24,
              fontWeight: 800,
              color: TOKENS.colors.accentRose,
            }}
          >
            3.4h → 17.6h pickup wait
          </div>
        </div>

        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center", marginBottom: 96 }}>
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `2.5px solid ${TONE_STYLES.cyan.border}`,
              borderRadius: 26,
              padding: "28px 30px",
              boxShadow: `0 0 40px ${TOKENS.colors.accentGlow}, 0 20px 40px rgba(0,0,0,0.45)`,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", marginBottom: 18 }}>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.accent }}>GENERATED CODE</span>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, color: TOKENS.colors.textSecondary }}>widening river</span>
            </div>
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <div style={{ width: "38%", height: 30, borderRadius: 999, backgroundColor: TOKENS.colors.accentEmerald }} />
              <div style={{ width: "68%", height: 30, borderRadius: 999, backgroundColor: TOKENS.colors.accent }} />
              <div style={{ position: "relative", width: "100%", height: 34 }}>
                <div style={{ width: "100%", height: 34, borderRadius: 999, backgroundColor: TOKENS.colors.accentRose, boxShadow: `0 0 24px ${TOKENS.colors.accentRoseGlow}` }} />
                <div
                  style={{
                    position: "absolute",
                    right: -6,
                    top: -16,
                    width: 26,
                    height: 66,
                    borderRadius: 8,
                    backgroundColor: TOKENS.colors.accentWarm,
                    border: "3px solid #F8FAFC",
                    boxShadow: `0 0 26px ${TOKENS.colors.accentWarmGlow}`,
                  }}
                />
              </div>
            </div>
            <div style={{ display: "flex", justifyContent: "space-between", marginTop: 22, fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800 }}>
              <span style={{ color: TOKENS.colors.accentEmerald }}>HUMAN 3.4h</span>
              <span style={{ color: TOKENS.colors.accentWarm }}>REVIEW GATE</span>
              <span style={{ color: TOKENS.colors.accentRose }}>AGENTIC 17.6h</span>
            </div>
            <div
              style={{
                marginTop: 20,
                padding: "12px 16px",
                borderRadius: 12,
                backgroundColor: TONE_STYLES.amber.bg,
                border: `2px solid ${TOKENS.colors.accentWarm}`,
                textAlign: "center",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 22,
                fontWeight: 900,
                letterSpacing: "0.05em",
                color: TOKENS.colors.accentWarm,
              }}
            >
              HUMAN ATTENTION STAYED FIXED
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </Backdrop>
  );
};

/** Variant B — bold benchmark stat clash (17.6h vs 3.4h pickup wait). */
export const ThumbnailB: React.FC = () => {
  return (
    <Backdrop>
      <AbsoluteFill style={{ padding: "52px 62px 62px 62px", display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center" }}>
        <div style={{ display: "flex", justifyContent: "center", width: "100%" }}>
          <Eyebrow tone="rose">WHY AI PRs WAIT 5x LONGER</Eyebrow>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 36, marginTop: 6 }}>
          <div style={{ textAlign: "center" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>HUMAN PRs</div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 128, fontWeight: 800, color: TOKENS.colors.accentEmerald, lineHeight: 1.05 }}>3.4h</div>
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 64, fontWeight: 800, color: TOKENS.colors.textSecondary }}>→</div>
          <div style={{ textAlign: "center" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.accentRose }}>AGENTIC PRs</div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 128, fontWeight: 800, color: TOKENS.colors.accentRose, lineHeight: 1.05, textShadow: `0 0 44px ${TOKENS.colors.accentRoseGlow}` }}>17.6h</div>
          </div>
        </div>
        <div
          style={{
            marginTop: 30,
            padding: "14px 28px",
            borderRadius: 999,
            backgroundColor: TONE_STYLES.amber.bg,
            border: `2px solid ${TOKENS.colors.accentWarm}`,
            fontFamily: TOKENS.fonts.mono,
            fontSize: 26,
            fontWeight: 800,
            color: TOKENS.colors.accentWarm,
          }}
        >
          PICKUP WAIT · 5.2x SLOWER
        </div>
        <div style={{ marginTop: 22, fontSize: 26, color: TOKENS.colors.textSecondary }}>
          and only <span style={{ color: TOKENS.colors.accentRose, fontWeight: 800 }}>32.7%</span> get merged
        </div>
      </AbsoluteFill>
    </Backdrop>
  );
};

/** Variant C — editorial before/after: writing is free, review is the queue. */
export const ThumbnailC: React.FC = () => {
  return (
    <Backdrop>
      <AbsoluteFill style={{ padding: "52px 62px 62px 62px", display: "flex", flexDirection: "column", justifyContent: "center" }}>
        <div
          style={{
            fontFamily: TOKENS.fonts.display,
            fontSize: 92,
            fontWeight: 800,
            lineHeight: 1.05,
            letterSpacing: "-0.03em",
            textShadow: "0 12px 36px rgba(0, 0, 0, 0.55)",
          }}
        >
          CODE IS FREE.
          <br />
          <span style={{ color: TOKENS.colors.accentRose }}>REVIEW ISN&apos;T.</span>
        </div>
        <div style={{ display: "grid", gridTemplateColumns: "1fr 90px 1fr", gap: 10, alignItems: "stretch", marginTop: 34 }}>
          <div style={{ backgroundColor: TOKENS.colors.surface, border: `2.5px solid ${TONE_STYLES.cyan.border}`, borderRadius: 22, padding: "22px 26px" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accent }}>WRITING CODE</div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 54, fontWeight: 800, color: TOKENS.colors.textPrimary, marginTop: 8 }}>~instant</div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 4 }}>agents generate in minutes</div>
          </div>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.display, fontSize: 56, fontWeight: 800, color: TOKENS.colors.accentWarm }}>→</div>
          <div style={{ backgroundColor: TOKENS.colors.surface, border: `2.5px solid ${TOKENS.colors.accentRose}`, borderRadius: 22, padding: "22px 26px", boxShadow: `0 0 36px ${TOKENS.colors.accentRoseGlow}` }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 800, color: TOKENS.colors.accentRose }}>REVIEWING IT</div>
            <div style={{ display: "flex", gap: 8, marginTop: 14 }}>
              {[0, 1, 2, 3].map((i) => (
                <div key={i} style={{ flex: 1, height: 54, borderRadius: 10, backgroundColor: "rgba(251,113,133,0.22)", border: `1.5px solid ${TOKENS.colors.accentRose}` }} />
              ))}
            </div>
            <div style={{ fontSize: 22, color: TOKENS.colors.textSecondary, marginTop: 12 }}>the queue nobody scaled</div>
          </div>
        </div>
      </AbsoluteFill>
    </Backdrop>
  );
};

export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
