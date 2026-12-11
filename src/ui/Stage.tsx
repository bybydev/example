import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import type { SemanticTone } from "../theme/tokens";

export type StageLegendItem = {
  label: string;
  tone: SemanticTone;
};

export const Stage: React.FC<{
  children: React.ReactNode;
  chapterIndex?: string;
  chapterTitle?: string;
  tone?: SemanticTone;
  showHeader?: boolean;
  transientHeader?: boolean;
  compactPadding?: boolean;
  legend?: StageLegendItem[];
  headerRight?: React.ReactNode;
}> = ({
  children,
  chapterIndex,
  chapterTitle,
  tone = "cyan",
  showHeader = false,
  transientHeader = true,
  compactPadding = true,
  legend,
  headerRight,
}) => {
  const frame = useCurrentFrame();
  const toneStyle = TONE_STYLES[tone];
  const hasStaticHeader =
    showHeader &&
    !transientHeader &&
    Boolean(chapterIndex || chapterTitle || legend?.length || headerRight);

  // Lightweight ~2.5s chapter entry badge overlay (0px layout footprint, fades out cleanly)
  const transientOpacity =
    transientHeader && !hasStaticHeader
      ? Math.min(
          interpolate(frame, [0, 12], [0, 1], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
          interpolate(frame, [66, 86], [1, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        )
      : 0;

  const padY = compactPadding ? 54 : TOKENS.layout.safeMarginY;
  const padX = compactPadding ? 80 : TOKENS.layout.safeMarginX;

  return (
    <AbsoluteFill
      style={{
        backgroundColor: TOKENS.colors.background,
        color: TOKENS.colors.textPrimary,
        fontFamily: TOKENS.fonts.sans,
        overflow: "hidden",
      }}
    >
      {/* Subtle engineering dot/grid backdrop */}
      <AbsoluteFill
        style={{
          backgroundImage: `
            radial-gradient(circle at 18% 15%, ${toneStyle.glow}, transparent 44%),
            radial-gradient(circle at 84% 82%, rgba(245, 158, 11, 0.12), transparent 46%),
            linear-gradient(rgba(255, 255, 255, 0.045) 1px, transparent 1px),
            linear-gradient(90deg, rgba(255, 255, 255, 0.045) 1px, transparent 1px),
            ${TOKENS.colors.backgroundGradient}
          `,
          backgroundSize: "100% 100%, 100% 100%, 64px 64px, 64px 64px, 100% 100%",
        }}
      />

      {/* Transient chapter entry badge (takes zero vertical space and fades out after ~2.5s) */}
      {transientOpacity > 0.01 && (chapterIndex || chapterTitle) ? (
        <div
          style={{
            position: "absolute",
            top: 26,
            left: padX,
            zIndex: 20,
            display: "inline-flex",
            alignItems: "center",
            gap: 12,
            padding: "7px 16px 7px 10px",
            borderRadius: 999,
            backgroundColor: "rgba(19, 27, 46, 0.86)",
            border: `1px solid ${toneStyle.border}`,
            opacity: transientOpacity,
            transform: `translateY(${interpolate(transientOpacity, [0, 1], [-8, 0])}px)`,
            pointerEvents: "none",
          }}
        >
          {chapterIndex ? (
            <span
              style={{
                fontFamily: TOKENS.fonts.mono,
                fontSize: 15,
                fontWeight: 800,
                color: toneStyle.main,
                backgroundColor: toneStyle.bg,
                padding: "3px 10px",
                borderRadius: 999,
                letterSpacing: "0.08em",
              }}
            >
              {chapterIndex}
            </span>
          ) : null}
          {chapterTitle ? (
            <span
              style={{
                fontFamily: TOKENS.fonts.display,
                fontSize: 18,
                fontWeight: 600,
                letterSpacing: "0.05em",
                textTransform: "uppercase",
                color: TOKENS.colors.textSecondary,
              }}
            >
              {chapterTitle}
            </span>
          ) : null}
        </div>
      ) : null}

      {/* Safe-margin full-canvas content container */}
      <AbsoluteFill
        style={{
          padding: `${padY}px ${padX}px`,
          display: "flex",
          flexDirection: "column",
        }}
      >
        {hasStaticHeader ? (
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              marginBottom: 28,
              minHeight: 42,
              flexShrink: 0,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
              {chapterIndex ? (
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 18,
                    fontWeight: 700,
                    color: toneStyle.main,
                    backgroundColor: toneStyle.bg,
                    border: `1px solid ${toneStyle.border}`,
                    padding: "6px 14px",
                    borderRadius: 999,
                    letterSpacing: "0.08em",
                  }}
                >
                  {chapterIndex}
                </span>
              ) : null}
              {chapterTitle ? (
                <span
                  style={{
                    fontFamily: TOKENS.fonts.display,
                    fontSize: 22,
                    fontWeight: 600,
                    letterSpacing: "0.06em",
                    textTransform: "uppercase",
                    color: TOKENS.colors.textSecondary,
                  }}
                >
                  {chapterTitle}
                </span>
              ) : null}
            </div>

            {headerRight ? (
              headerRight
            ) : legend && legend.length > 0 ? (
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 18,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 15,
                  color: TOKENS.colors.textMuted,
                }}
              >
                {legend.map((item) => (
                  <span
                    key={`${item.tone}-${item.label}`}
                    style={{ display: "flex", alignItems: "center", gap: 8 }}
                  >
                    <span
                      style={{
                        width: 10,
                        height: 10,
                        borderRadius: "50%",
                        backgroundColor: TONE_STYLES[item.tone].main,
                      }}
                    />
                    {item.label}
                  </span>
                ))}
              </div>
            ) : null}
          </div>
        ) : null}

        <div
          style={{
            flex: 1,
            position: "relative",
            display: "flex",
            flexDirection: "column",
            justifyContent: "center",
          }}
        >
          {children}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
