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

const Bg: React.FC = () => (
  <AbsoluteFill
    style={{
      backgroundImage: `
        radial-gradient(circle at 16% 18%, rgba(56, 189, 248, 0.32), transparent 46%),
        radial-gradient(circle at 84% 26%, rgba(52, 211, 153, 0.26), transparent 44%),
        radial-gradient(circle at 70% 88%, rgba(245, 158, 11, 0.18), transparent 40%),
        linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        ${TOKENS.colors.backgroundGradient}
      `,
      backgroundSize: "100% 100%, 100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
    }}
  />
);

/** Primary — signature left title-keywords + right bespoke concentric illustration. */
export const Thumbnail: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, color: TOKENS.colors.textPrimary, fontFamily: TOKENS.fonts.sans, overflow: "hidden" }}>
      <Bg />
      <AbsoluteFill style={{ padding: "54px 62px 62px 62px", display: "grid", gridTemplateColumns: "1fr 1fr", gap: 40, alignItems: "center" }}>
        {/* Left: giant title keywords */}
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div style={{ display: "inline-flex", alignSelf: "flex-start", padding: "9px 20px", borderRadius: 999, backgroundColor: TONE_STYLES.cyan.bg, border: `2px solid ${TONE_STYLES.cyan.border}`, color: TOKENS.colors.accent, fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, letterSpacing: "0.08em", marginBottom: 26 }}>
            FROZEN MODEL · +13.7 PTS
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 92, fontWeight: 700, lineHeight: 1.0, letterSpacing: "-0.03em", textShadow: "0 12px 36px rgba(0,0,0,0.55)" }}>
            <span style={{ color: TOKENS.colors.textPrimary }}>WRAPPER</span>
            <br />
            <span style={{ color: TOKENS.colors.accent }}>BEATS</span>{" "}
            <span style={{ color: TOKENS.colors.accentEmerald }}>MODEL</span>
          </div>
          <div style={{ marginTop: 28, fontFamily: TOKENS.fonts.mono, fontSize: 24, fontWeight: 800, color: TOKENS.colors.textSecondary }}>
            52.8% <span style={{ color: TOKENS.colors.accentEmerald }}>→ 66.5%</span> · SAME MODEL
          </div>
          <div style={{ marginTop: 10, fontFamily: TOKENS.fonts.mono, fontSize: 21, color: TOKENS.colors.textMuted, letterSpacing: "0.06em" }}>
            HARNESS ENGINEERING EXPLAINED
          </div>
        </div>

        {/* Right: concentric engine-and-chassis illustration (clear of bottom-right badge) */}
        <div style={{ position: "relative", height: 520, marginBottom: 70 }}>
          <div style={{ position: "absolute", inset: "10px 30px 40px 30px", borderRadius: "50%", border: `4px dashed ${TOKENS.colors.accent}`, boxShadow: `0 0 40px ${TOKENS.colors.accentGlow}` }} />
          <div style={{ position: "absolute", inset: "70px 90px 100px 90px", borderRadius: "50%", border: `3px solid ${TONE_STYLES.cyan.border}`, backgroundColor: "rgba(56,189,248,0.06)" }} />
          <div style={{ position: "absolute", left: "50%", top: "42%", transform: "translate(-50%,-50%)", width: 240, height: 240, borderRadius: "50%", backgroundColor: TOKENS.colors.surfaceElevated, border: `4px solid ${TOKENS.colors.accent}`, boxShadow: `0 0 44px ${TOKENS.colors.accentGlow}`, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 6, textAlign: "center", padding: 16 }}>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, letterSpacing: "0.1em", color: TOKENS.colors.accent, fontWeight: 800 }}>MODEL CORE</span>
            <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 27, fontWeight: 700, lineHeight: 1.15 }}>gpt-5.2-codex</span>
            <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, color: TONE_STYLES.emerald.main, fontWeight: 800 }}>🔒 FROZEN</span>
          </div>
          <div style={{ position: "absolute", top: 0, left: "50%", transform: "translateX(-50%)", backgroundColor: TONE_STYLES.emerald.bg, border: `2px solid ${TONE_STYLES.emerald.main}`, borderRadius: 999, padding: "8px 20px", fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TONE_STYLES.emerald.main, whiteSpace: "nowrap" }}>
            OUTER HARNESS
          </div>
          <div style={{ position: "absolute", bottom: 8, left: "50%", transform: "translateX(-50%)", fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 800, color: TOKENS.colors.accent, whiteSpace: "nowrap" }}>
            MAP · LINTERS · HOOKS · EVALS
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant B — benchmark clash: two giant bars, curiosity gap. */
const ThumbnailB: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, color: TOKENS.colors.textPrimary, fontFamily: TOKENS.fonts.sans, overflow: "hidden" }}>
      <Bg />
      <AbsoluteFill style={{ padding: "48px 62px 62px 62px", display: "flex", flexDirection: "column", alignItems: "center" }}>
        <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 78, fontWeight: 700, lineHeight: 1.05, textAlign: "center", letterSpacing: "-0.02em" }}>
          SAME MODEL.
          <br />
          <span style={{ color: TOKENS.colors.accentWarm }}>20-POINT</span>{" "}
          <span style={{ color: TOKENS.colors.accentEmerald }}>SWING?</span>
        </div>
        <div style={{ display: "flex", gap: 60, alignItems: "flex-end", marginTop: 44 }}>
          <div style={{ textAlign: "center" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 44, fontWeight: 800, color: TOKENS.colors.accentWarm }}>68%</div>
            <div style={{ width: 170, height: 150, borderRadius: "16px 16px 0 0", backgroundColor: "rgba(245,158,11,0.35)", border: `3px solid ${TOKENS.colors.accentWarm}` }} />
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 10 }}>WEAK WRAPPER</div>
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 52, fontWeight: 700, color: TOKENS.colors.textMuted, paddingBottom: 90 }}>vs</div>
          <div style={{ textAlign: "center" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 44, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>88%</div>
            <div style={{ width: 170, height: 195, borderRadius: "16px 16px 0 0", backgroundColor: "rgba(52,211,153,0.4)", border: `3px solid ${TOKENS.colors.accentEmerald}`, boxShadow: `0 0 34px ${TOKENS.colors.accentEmeraldGlow}` }} />
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, color: TOKENS.colors.textSecondary, marginTop: 10 }}>STRONG HARNESS</div>
          </div>
        </div>
        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.textSecondary, marginTop: 22, letterSpacing: "0.06em" }}>
          8 HARNESSES · 25 IDENTICAL TASKS
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant C — editorial split: $9 vs $200 cost trap. */
const ThumbnailC: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: TOKENS.colors.background, color: TOKENS.colors.textPrimary, fontFamily: TOKENS.fonts.sans, overflow: "hidden" }}>
      <Bg />
      <AbsoluteFill style={{ padding: "54px 62px 62px 62px", display: "flex", flexDirection: "column", justifyContent: "center" }}>
        <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, letterSpacing: "0.1em", color: TOKENS.colors.accent, marginBottom: 18 }}>
          THE 20× COST TRAP
        </div>
        <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 84, fontWeight: 700, lineHeight: 1.02, letterSpacing: "-0.02em" }}>
          <span style={{ color: TOKENS.colors.accentWarm }}>$9</span>{" "}
          <span style={{ color: TOKENS.colors.textPrimary }}>vs</span>{" "}
          <span style={{ color: TOKENS.colors.accentRose }}>$200</span>
        </div>
        <div style={{ display: "flex", gap: 24, marginTop: 40, marginBottom: 10 }}>
          <div style={{ flex: 1, borderRadius: 22, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.amber.border}`, padding: "22px 26px" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentWarm }}>SOLO AGENT · 20 MIN</div>
            <div style={{ fontSize: 24, fontWeight: 700, marginTop: 10, color: TOKENS.colors.accentRose }}>Unplayable app</div>
          </div>
          <div style={{ flex: 1, borderRadius: 22, backgroundColor: TOKENS.colors.surface, border: `2px solid ${TONE_STYLES.rose.border}`, padding: "22px 26px" }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentRose }}>FULL HARNESS · 6 HRS</div>
            <div style={{ fontSize: 24, fontWeight: 700, marginTop: 10, color: TOKENS.colors.accentEmerald }}>16 working features</div>
          </div>
        </div>
        <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700, color: TOKENS.colors.textSecondary, marginTop: 22 }}>
          When does the wrapper stop helping?
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
