import React, { useLayoutEffect, useMemo, useRef } from "react";
import katex from "katex";
import "katex/dist/katex.min.css";
import {
  continueRender,
  delayRender,
  interpolate,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import type { SemanticTone } from "../theme/tokens";
import { springAt } from "./motion";
import "./math.css";

/**
 * Wrap a LaTeX sub-expression with `\textcolor{...}{...}` for highlighting terms inside a formula.
 * Use `String.raw` for outer LaTeX strings or double-escape backslashes.
 */
export const texColor = (color: string, expr: string): string =>
  `\\textcolor{${color}}{${expr}}`;

/**
 * Wrap a LaTeX sub-expression using a semantic design-system tone (`cyan`, `amber`, `emerald`, `rose`, `neutral`).
 */
export const texTone = (tone: SemanticTone, expr: string): string =>
  texColor(TONE_STYLES[tone].main, expr);

export type LatexProps = {
  /** LaTeX expression string (prefer `String.raw` to avoid JS backslash escaping pitfalls like `\t`, `\f`, `\n`). */
  tex: string;
  /** Render in KaTeX display mode (`true` for full-size fractions/limits/sums; `false` for inline math). */
  display?: boolean;
  /** Base font size in pixels (defaults to `48` in display mode, `32` inline). */
  size?: number;
  /** Semantic color token from `TONE_STYLES` (defaults to `"neutral"` -> `TOKENS.colors.textPrimary`). */
  tone?: SemanticTone;
  /** Explicit CSS color override (takes precedence over `tone`). */
  color?: string;
  /** Horizontal alignment in display mode (defaults to `"center"`). */
  align?: "left" | "center" | "right";
  /** Optional custom KaTeX macro definitions (e.g. `{ "\\R": "\\mathbb{R}" }`). */
  macros?: Record<string, string>;
  /**
   * Throw on invalid LaTeX syntax so CI catches typos immediately instead of rendering red error text.
   * Defaults to `true`.
   */
  throwOnError?: boolean;
  /** Optional wrapper style overrides. */
  style?: React.CSSProperties;
};

/**
 * Synchronous, deterministic LaTeX renderer powered by KaTeX.
 * Automatically blocks Remotion capture via `delayRender()` until KaTeX webfonts finish loading.
 */
export const Latex: React.FC<LatexProps> = ({
  tex,
  display = false,
  size,
  tone = "neutral",
  color,
  align = "center",
  macros,
  throwOnError = true,
  style,
}) => {
  const containerRef = useRef<HTMLSpanElement>(null);
  const macrosKey = macros ? JSON.stringify(macros) : "";

  const html = useMemo(() => {
    const resolvedMacros = macrosKey
      ? (JSON.parse(macrosKey) as Record<string, string>)
      : undefined;

    return katex.renderToString(tex, {
      displayMode: display,
      output: "html",
      throwOnError,
      errorColor: TOKENS.colors.accentRose,
      strict: false,
      trust: true,
      macros: resolvedMacros,
    });
  }, [tex, display, throwOnError, macrosKey]);

  // KaTeX webfonts load lazily per face (Main, Math, AMS, Size1-4, etc.) once referenced in the DOM.
  // Force layout after commit and wait for `document.fonts.ready` so frame 0 and newly mounted beats never flicker.
  useLayoutEffect(() => {
    if (typeof document === "undefined" || !("fonts" in document)) {
      return;
    }

    let settled = false;
    const handle = delayRender("Loading KaTeX fonts");
    const finish = () => {
      if (!settled) {
        settled = true;
        continueRender(handle);
      }
    };

    containerRef.current?.getBoundingClientRect();
    document.fonts.ready.then(finish, finish);

    return finish;
  }, [html]);

  const resolvedColor = color ?? TONE_STYLES[tone].main;
  const resolvedSize = size ?? (display ? 48 : 32);

  return (
    <span
      ref={containerRef}
      className="remotion-latex"
      style={{
        display: display ? "block" : "inline-block",
        fontSize: resolvedSize,
        color: resolvedColor,
        textAlign: display ? align : undefined,
        ...style,
      }}
      dangerouslySetInnerHTML={{ __html: html }}
    />
  );
};

export type EquationBlockProps = {
  /** Display LaTeX expression. */
  tex: string;
  /** Optional concise uppercase eyebrow above the equation. */
  eyebrow?: string;
  /** Optional brief caption below the equation. */
  caption?: string;
  /** Formula font size in pixels (default `52`). */
  size?: number;
  /** Semantic accent tone for eyebrow/border/glow (equation text stays high-contrast `textPrimary` unless `color` is set). */
  tone?: SemanticTone;
  /** Explicit CSS color for the equation itself (defaults to `TOKENS.colors.textPrimary`). */
  color?: string;
  /** Horizontal alignment (default `"center"`). */
  align?: "left" | "center";
  /**
   * Optional soft surface frame. Defaults to `false` so equations sit directly on `<Stage>`'s open backdrop
   * with breathing room; enable selectively when grouping or contrast helps.
   */
  framed?: boolean;
  /** Subtle colored glow when `framed` is true (default `false`). */
  glow?: boolean;
  /** Optional local chapter frame to spring-enter on (anchor with `cueFrame(...)`). Omit to render immediately. */
  startFrame?: number;
  /** Optional custom KaTeX macro definitions. */
  macros?: Record<string, string>;
  /** Throw on invalid LaTeX syntax (default `true`). */
  throwOnError?: boolean;
  style?: React.CSSProperties;
};

/**
 * Standalone hero or focal display equation with optional eyebrow, caption, subtle frame, and cue-synced entrance.
 */
export const EquationBlock: React.FC<EquationBlockProps> = ({
  tex,
  eyebrow,
  caption,
  size = 52,
  tone = "cyan",
  color = TOKENS.colors.textPrimary,
  align = "center",
  framed = false,
  glow = false,
  startFrame,
  macros,
  throwOnError = true,
  style,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p = startFrame === undefined ? 1 : springAt(frame, fps, startFrame);
  if (p <= 0.01) {
    return null;
  }

  const t = TONE_STYLES[tone];
  const translateY = startFrame === undefined ? 0 : interpolate(p, [0, 1], [18, 0]);
  const isCentered = align === "center";

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: isCentered ? "center" : "flex-start",
        gap: 14,
        opacity: p,
        transform: `translateY(${translateY}px)`,
        ...(framed
          ? {
              padding: "28px 40px",
              borderRadius: 22,
              backgroundColor: tone === "neutral" ? TOKENS.colors.surface : t.bg,
              border: `1.5px solid ${tone === "neutral" ? TOKENS.colors.border : t.border}`,
              boxShadow: glow
                ? `0 0 42px ${t.glow}, 0 18px 40px rgba(0, 0, 0, 0.3)`
                : "0 16px 36px rgba(0, 0, 0, 0.25)",
            }
          : {}),
        ...style,
      }}
    >
      {eyebrow ? (
        <div
          style={{
            fontFamily: TOKENS.fonts.mono,
            fontSize: 18,
            fontWeight: 700,
            letterSpacing: "0.1em",
            textTransform: "uppercase",
            color: tone === "neutral" ? TOKENS.colors.textMuted : t.main,
          }}
        >
          {eyebrow}
        </div>
      ) : null}

      <Latex
        tex={tex}
        display
        size={size}
        color={color}
        align={align}
        macros={macros}
        throwOnError={throwOnError}
      />

      {caption ? (
        <div
          style={{
            fontFamily: TOKENS.fonts.sans,
            fontSize: 22,
            lineHeight: 1.4,
            color: TOKENS.colors.textSecondary,
            textAlign: align,
          }}
        >
          {caption}
        </div>
      ) : null}
    </div>
  );
};

export type EquationStepItem = {
  /** LaTeX expression for this derivation step. */
  tex: string;
  /** Local chapter frame when this step springs in fresh (anchor with `cueFrame(...)`). Omit to show immediately. */
  startFrame?: number;
  /** Optional short side annotation explaining the algebraic step (e.g. `"divide by √d_k"`). */
  note?: string;
  /** Optional semantic color accent for the step note/highlight. */
  tone?: SemanticTone;
  /** Emphasize this line as a key result with a subtle accent highlight band. */
  highlight?: boolean;
};

export type EquationStepsProps = {
  /** Ordered derivation lines revealed progressively without dimmed spoilers. */
  steps: EquationStepItem[];
  /** Formula font size in pixels (default `42`). */
  size?: number;
  /** Vertical gap between derivation lines in pixels (default `20`). */
  gap?: number;
  /** Horizontal alignment of the stack (default `"center"`). */
  align?: "left" | "center";
  /** Shared KaTeX macro map applied to every line. */
  macros?: Record<string, string>;
  /** Throw on invalid LaTeX syntax (default `true`). */
  throwOnError?: boolean;
  style?: React.CSSProperties;
};

/**
 * Progressive multi-line derivation stack where each line enters fresh (`0 -> 1`) on its `cueFrame()` without
 * pre-rendering dimmed spoilers or shifting earlier lines.
 */
export const EquationSteps: React.FC<EquationStepsProps> = ({
  steps,
  size = 42,
  gap = 20,
  align = "center",
  macros,
  throwOnError = true,
  style,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  return (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        justifyContent: "flex-start",
        alignItems: align === "center" ? "center" : "flex-start",
        gap,
        ...style,
      }}
    >
      {steps.map((step, index) => {
        const p =
          step.startFrame === undefined ? 1 : springAt(frame, fps, step.startFrame);
        if (p <= 0.01) {
          return null;
        }

        const tone = step.tone ?? (step.highlight ? "cyan" : "neutral");
        const t = TONE_STYLES[tone];
        const translateY =
          step.startFrame === undefined ? 0 : interpolate(p, [0, 1], [16, 0]);

        return (
          <div
            key={`${index}-${step.tex}`}
            style={{
              display: "flex",
              alignItems: "center",
              gap: 24,
              opacity: p,
              transform: `translateY(${translateY}px)`,
              ...(step.highlight
                ? {
                    padding: "14px 28px",
                    borderRadius: 16,
                    backgroundColor: t.bg,
                    border: `1.5px solid ${t.border}`,
                    boxShadow: `0 0 32px ${t.glow}`,
                  }
                : {
                    padding: "4px 8px",
                  }),
            }}
          >
            <Latex
              tex={step.tex}
              display
              size={size}
              color={TOKENS.colors.textPrimary}
              align={align}
              macros={macros}
              throwOnError={throwOnError}
            />
            {step.note ? (
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 19,
                  fontWeight: 600,
                  color: tone === "neutral" ? TOKENS.colors.textSecondary : t.main,
                  whiteSpace: "nowrap",
                }}
              >
                ← {step.note}
              </span>
            ) : null}
          </div>
        );
      })}
    </div>
  );
};
