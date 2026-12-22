import { getStaticFiles, staticFile } from "remotion";
import { DEFAULT_VARIANT, normalizeVariant } from "./ids";

/**
 * Resolves a raw image path under public/<baseDir>/ with automatic variant fallback:
 * 1. If a non-default variant is active and `<baseDir>/<variant>/<fileName>` exists in public/, uses it.
 * 2. Otherwise falls back to `<baseDir>/<fileName>`.
 *
 * Call inside a Remotion component render (not at module top-level) so getStaticFiles() is populated.
 */
export function resolveVariantAsset(
  baseDir: string,
  fileName: string,
  variant?: string
): string {
  const cleanBase = baseDir.replace(/^\/+|\/+$/g, "");
  const cleanFile = fileName.replace(/^\/+/, "");
  const resolvedVariant = normalizeVariant(variant);

  if (resolvedVariant !== DEFAULT_VARIANT) {
    const available = new Set(
      getStaticFiles().map((entry) => entry.name.replace(/^\/+/, ""))
    );
    const variantPath = `${cleanBase}/${resolvedVariant}/${cleanFile}`;
    if (available.has(variantPath)) {
      return staticFile(variantPath);
    }
  }

  return staticFile(`${cleanBase}/${cleanFile}`);
}

/** Resolves a shared asset from @promo-kit/media mounted at public/_shared/ */
export function sharedMediaFile(relativePath: string): string {
  const clean = relativePath.replace(/^\/+/, "");
  return staticFile(`_shared/${clean}`);
}
