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

const BG: React.CSSProperties = {
  backgroundColor: TOKENS.colors.background,
  color: TOKENS.colors.textPrimary,
  fontFamily: TOKENS.fonts.sans,
  overflow: "hidden",
};

const GRID_BG = (
  <AbsoluteFill
    style={{
      backgroundImage: `
        radial-gradient(circle at 12% 16%, rgba(56, 189, 248, 0.28), transparent 46%),
        radial-gradient(circle at 88% 78%, rgba(251, 113, 133, 0.26), transparent 48%),
        linear-gradient(rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        linear-gradient(90deg, rgba(255, 255, 255, 0.05) 1px, transparent 1px),
        ${TOKENS.colors.backgroundGradient}
      `,
      backgroundSize: "100% 100%, 100% 100%, 48px 48px, 48px 48px, 100% 100%",
    }}
  />
);

const pill = (tone: "cyan" | "rose" | "amber" | "emerald"): React.CSSProperties => ({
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
});

/**
 * Primary thumbnail — signature channel style:
 * giant title keywords on the left, bespoke geological-strata illustration on the right.
 * Bottom-right duration-badge zone (x 1030–1280, y 610–720) kept clear.
 */
export const Thumbnail: React.FC = () => {
  const strata = [
    { label: "agent endpoint v3", tone: "cyan" as const, frozen: false },
    { label: "service v2", tone: "cyan" as const, frozen: false },
    { label: "copy of pricing logic ×4", tone: "amber" as const, frozen: false },
    { label: "core v1 · never retired", tone: "amber" as const, frozen: true },
  ];
  return (
    <AbsoluteFill style={BG}>
      {GRID_BG}
      <AbsoluteFill style={{ padding: "52px 60px 92px 62px", display: "grid", gridTemplateColumns: "1.05fr 0.95fr", gap: 48, alignItems: "center" }}>
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div style={{ alignSelf: "flex-start", marginBottom: 22 }}>
            <span style={pill("cyan")}>TECH DEBT AT MACHINE SPEED</span>
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 66, fontWeight: 700, lineHeight: 1.04, letterSpacing: "-0.02em" }}>
            <span style={{ color: TOKENS.colors.accent }}>50× SPEED.</span>
            <br />
            <span style={{ color: TOKENS.colors.textPrimary }}>HIDDEN </span>
            <span style={{ color: TOKENS.colors.accentRose }}>TAX.</span>
          </div>
          <div style={{ marginTop: 26, display: "flex", gap: 14, flexWrap: "wrap" }}>
            <span style={pill("rose")}>+81% DUPLICATION</span>
            <span style={pill("amber")}>−70% REFACTORING</span>
          </div>
          <div style={{ marginTop: 20, fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
            GitClear · 623M code changes
          </div>
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
          <div style={{ alignSelf: "flex-end" }}>
            <span style={pill("rose")}>WRITE-ONLY MODE</span>
          </div>
          {strata.map((s, i) => (
            <div
              key={s.label}
              style={{
                height: 86,
                borderRadius: 16,
                border: `2.5px solid ${TONE_STYLES[s.tone].border}`,
                backgroundColor: s.frozen ? "#26314D" : TOKENS.colors.surface,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                padding: "0 22px",
                marginLeft: i * 14,
                marginRight: (3 - i) * 10,
              }}
            >
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 21, fontWeight: 800, color: TOKENS.colors.textPrimary }}>{s.label}</span>
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: s.frozen ? TOKENS.colors.textMuted : TONE_STYLES[s.tone].main }}>
                {s.frozen ? "❄ FROZEN" : "NEW LAYER ↑"}
              </span>
            </div>
          ))}
          <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, fontWeight: 700, color: TOKENS.colors.accentRose, textAlign: "right" }}>
            every layer still needs patches
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant B — feedback-loop spiral: messy code teaches the agent bad habits. */
export const ThumbnailB: React.FC = () => {
  return (
    <AbsoluteFill style={BG}>
      {GRID_BG}
      <AbsoluteFill style={{ padding: "52px 60px 96px 62px", display: "grid", gridTemplateColumns: "1.1fr 0.9fr", gap: 44, alignItems: "center" }}>
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center" }}>
          <div style={{ alignSelf: "flex-start", marginBottom: 22 }}>
            <span style={pill("amber")}>THE AI DEATH SPIRAL</span>
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 76, fontWeight: 700, lineHeight: 1.05, letterSpacing: "-0.02em" }}>
            AI WRITES CODE.
            <br />
            <span style={{ color: TOKENS.colors.accentRose }}>CODE WRITES BACK.</span>
          </div>
          <div style={{ marginTop: 26, fontSize: 26, lineHeight: 1.35, color: TOKENS.colors.textSecondary, maxWidth: 560 }}>
            Messy repos teach agents bad patterns — then agents copy them, everywhere.
          </div>
        </div>

        <div style={{ position: "relative", width: 520, height: 520, justifySelf: "center" }}>
          <svg width={520} height={520} viewBox="0 0 520 520" style={{ position: "absolute", inset: 0 }}>
            <path d="M 110 80 L 410 80 L 410 440 L 110 440 Z" fill="none" stroke={TOKENS.colors.accentRose} strokeWidth={5} strokeDasharray="14 10" opacity={0.75} />
            <path d="M 260 150 L 340 215" stroke={TOKENS.colors.accent} strokeWidth={5} />
            <path d="M 340 305 L 260 370" stroke={TOKENS.colors.accentRose} strokeWidth={5} />
            <path d="M 180 370 L 182 305" stroke={TOKENS.colors.accentRose} strokeWidth={5} />
            <path d="M 180 215 L 182 150" stroke={TOKENS.colors.accentWarm} strokeWidth={5} />
          </svg>
          {[
            { x: 24, y: 30, label: "MESSY CODE", tone: "amber" as const },
            { x: 300, y: 30, label: "AGENT IMITATES", tone: "cyan" as const },
            { x: 300, y: 410, label: "COPIES ×5", tone: "rose" as const },
            { x: 24, y: 410, label: "MORE DEBT", tone: "rose" as const },
          ].map((n) => (
            <div key={n.label} style={{ position: "absolute", left: n.x, top: n.y, width: 196, height: 74, borderRadius: 14, border: `2.5px solid ${TONE_STYLES[n.tone].border}`, backgroundColor: TOKENS.colors.surface, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TONE_STYLES[n.tone].main, textAlign: "center", padding: "0 10px" }}>
              {n.label}
            </div>
          ))}
          <div style={{ position: "absolute", left: "50%", top: "50%", transform: "translate(-50%, -50%)", fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, color: TOKENS.colors.accentRose, textAlign: "center", width: 220, lineHeight: 1.25 }}>
            debt sabotages machine speed
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Variant C — before/after split: clean repo vs tangled repo. */
export const ThumbnailC: React.FC = () => {
  return (
    <AbsoluteFill style={BG}>
      {GRID_BG}
      <AbsoluteFill style={{ padding: "48px 60px 100px 62px", display: "flex", flexDirection: "column", gap: 26 }}>
        <div style={{ textAlign: "center" }}>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 72, fontWeight: 700, lineHeight: 1.06, letterSpacing: "-0.02em" }}>
            CLEAN CODE = <span style={{ color: TOKENS.colors.accentEmerald }}>FASTER AI</span>
          </div>
          <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 44, fontWeight: 700, marginTop: 8, color: TOKENS.colors.accentRose }}>
            messy code = slower AI
          </div>
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 24, flex: 1 }}>
          <div style={{ borderRadius: 20, border: `3px solid ${TONE_STYLES.emerald.border}`, backgroundColor: TOKENS.colors.surface, padding: 24 }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>CLEAN MODULAR REPO</div>
            <div style={{ display: "grid", gridTemplateColumns: "repeat(3,1fr)", gap: 10, marginTop: 16 }}>
              {["core", "ports", "adapters", "shared", "api", "domain"].map((m) => (
                <div key={m} style={{ height: 52, borderRadius: 10, border: `1.5px solid ${TONE_STYLES.emerald.border}`, backgroundColor: TONE_STYLES.emerald.bg, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentEmerald }}>{m}</div>
              ))}
            </div>
            <div style={{ marginTop: 18 }}><span style={pill("emerald")}>HIGH AGENT ACCURACY ✓</span></div>
          </div>
          <div style={{ borderRadius: 20, border: `3px solid ${TONE_STYLES.rose.border}`, backgroundColor: TOKENS.colors.surface, padding: 24 }}>
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 19, fontWeight: 800, color: TOKENS.colors.accentRose }}>TANGLED DUPLICATED REPO</div>
            <div style={{ display: "flex", flexDirection: "column", gap: 9, marginTop: 16 }}>
              {["pricing copy…", "pricing copy…", "pricing copy…"].map((m, i) => (
                <div key={i} style={{ height: 46, borderRadius: 10, border: `1.5px dashed ${TONE_STYLES.rose.border}`, backgroundColor: TONE_STYLES.rose.bg, display: "flex", alignItems: "center", padding: "0 14px", fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800, color: TOKENS.colors.accentRose }}>{m}</div>
              ))}
            </div>
            <div style={{ marginTop: 18 }}><span style={pill("rose")}>DEGRADED ACCURACY ✗</span></div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
