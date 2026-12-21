import { useEffect, useState } from "react";
import { cancelRender, continueRender, delayRender, staticFile } from "remotion";
import type { FontSpec } from "./types";

/**
 * Reusable bundled variable fonts stored under public/fonts/.
 * Use in any app component via `useAppFonts(SHARED_FONTS)`.
 */
export const SHARED_FONTS: readonly FontSpec[] = [
  {
    family: "Inter",
    file: "fonts/Inter-Variable.woff2",
    weight: "100 900",
    style: "normal",
  },
  {
    family: "JetBrains Mono",
    file: "fonts/JetBrainsMono-Variable.woff2",
    weight: "100 800",
    style: "normal",
  },
  {
    family: "Space Grotesk",
    file: "fonts/SpaceGrotesk-Variable.woff2",
    weight: "300 700",
    style: "normal",
  },
  {
    family: "Caveat",
    file: "fonts/Caveat-Variable.woff2",
    weight: "400 700",
    style: "normal",
  },
];

/** CSS font-family stacks matching SHARED_FONTS. */
export const SHARED_FONT_FAMILIES = {
  sans: 'Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
  mono: '"JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, monospace',
  display:
    '"Space Grotesk", Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
  handwritten: "Caveat, cursive",
} as const;

const loadedFontPromises = new Map<string, Promise<void>>();

function loadSingleFont(font: FontSpec): Promise<void> {
  const weight = font.weight !== undefined ? String(font.weight) : "400";
  const style = font.style ?? "normal";
  const unicodeRange = font.unicodeRange;
  const cacheKey = `${font.family}|${weight}|${style}|${unicodeRange ?? "*"}|${font.file}`;

  const existing = loadedFontPromises.get(cacheKey);
  if (existing) {
    return existing;
  }

  const promise = (async () => {
    const descriptors: FontFaceDescriptors = {
      weight,
      style,
      ...(unicodeRange ? { unicodeRange } : {}),
    };
    const face = new FontFace(
      font.family,
      `url('${staticFile(font.file)}')`,
      descriptors
    );
    const loadedFace = await face.load();
    document.fonts.add(loadedFace);
  })();

  loadedFontPromises.set(cacheKey, promise);
  return promise;
}

/**
 * Loads app-specific font files from public/ via FontFace + staticFile()
 * and pauses Remotion rendering until all fonts are ready.
 */
export function useAppFonts(fonts: readonly FontSpec[]): void {
  const [handle] = useState<number | null>(() =>
    fonts.length > 0 ? delayRender("Loading app fonts") : null
  );

  useEffect(() => {
    if (handle === null) {
      return;
    }

    let cancelled = false;

    Promise.all(fonts.map((font) => loadSingleFont(font)))
      .then(() => document.fonts.ready)
      .then(() => {
        if (!cancelled) {
          continueRender(handle);
        }
      })
      .catch((error: unknown) => {
        if (!cancelled) {
          cancelRender(
            error instanceof Error ? error : new Error(String(error))
          );
        }
      });

    return () => {
      cancelled = true;
    };
  }, [fonts, handle]);
}
