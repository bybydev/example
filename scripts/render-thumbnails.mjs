import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import ts from "typescript";

const thumbnailSourcePath = path.resolve("src/Thumbnail.tsx");

const toKebab = (value) =>
  value
    .replace(/([a-z0-9])([A-Z])/g, "$1-$2")
    .replace(/[^a-zA-Z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .toLowerCase();

const normalizeSlug = (id, rawSlug) => {
  const base = toKebab(rawSlug ?? id);
  if (!base) {
    throw new Error(`Could not derive a valid filename slug for thumbnail "${id}".`);
  }
  if (base === "thumbnail") {
    throw new Error(
      `Extra thumbnail "${id}" resolves to reserved slug "thumbnail". Choose a distinct slug (e.g. "thumbnail-b").`
    );
  }
  return base.startsWith("thumbnail-") ? base : `thumbnail-${base}`;
};

const unwrapExpression = (node) => {
  let current = node;
  while (
    current &&
    (ts.isAsExpression(current) ||
      ts.isSatisfiesExpression(current) ||
      ts.isParenthesizedExpression(current))
  ) {
    current = current.expression;
  }
  return current;
};

const readStringLiteral = (node) => {
  const unwrapped = unwrapExpression(node);
  if (
    unwrapped &&
    (ts.isStringLiteral(unwrapped) || ts.isNoSubstitutionTemplateLiteral(unwrapped))
  ) {
    return unwrapped.text;
  }
  return null;
};

const getPropertyName = (nameNode) => {
  if (ts.isIdentifier(nameNode) || ts.isStringLiteral(nameNode)) {
    return nameNode.text;
  }
  return null;
};

const discoverExtraThumbnails = () => {
  if (!fs.existsSync(thumbnailSourcePath)) {
    return [];
  }

  const sourceText = fs.readFileSync(thumbnailSourcePath, "utf8");
  const sourceFile = ts.createSourceFile(
    thumbnailSourcePath,
    sourceText,
    ts.ScriptTarget.Latest,
    true,
    ts.ScriptKind.TSX
  );

  let arrayNode = null;
  for (const statement of sourceFile.statements) {
    if (!ts.isVariableStatement(statement)) continue;
    const isExported = statement.modifiers?.some(
      (modifier) => modifier.kind === ts.SyntaxKind.ExportKeyword
    );
    if (!isExported) continue;

    for (const declaration of statement.declarationList.declarations) {
      if (
        ts.isIdentifier(declaration.name) &&
        declaration.name.text === "EXTRA_THUMBNAILS" &&
        declaration.initializer
      ) {
        const init = unwrapExpression(declaration.initializer);
        if (!ts.isArrayLiteralExpression(init)) {
          throw new Error(
            "EXTRA_THUMBNAILS in src/Thumbnail.tsx must be an array literal so CI can discover thumbnail variants."
          );
        }
        arrayNode = init;
      }
    }
  }

  if (!arrayNode) {
    return [];
  }

  const seenIds = new Set(["Thumbnail"]);
  const seenSlugs = new Set(["thumbnail"]);
  const variants = [];

  for (const element of arrayNode.elements) {
    const obj = unwrapExpression(element);
    if (!ts.isObjectLiteralExpression(obj)) {
      throw new Error(
        "Each entry in EXTRA_THUMBNAILS (src/Thumbnail.tsx) must be an object literal with a string literal `id`."
      );
    }

    let id = null;
    let rawSlug = undefined;

    for (const prop of obj.properties) {
      if (!ts.isPropertyAssignment(prop)) continue;
      const key = getPropertyName(prop.name);
      if (key === "id") {
        id = readStringLiteral(prop.initializer);
      } else if (key === "slug") {
        const parsed = readStringLiteral(prop.initializer);
        if (parsed === null) {
          throw new Error(
            "Thumbnail variant `slug` in EXTRA_THUMBNAILS (src/Thumbnail.tsx) must be a string literal."
          );
        }
        rawSlug = parsed;
      }
    }

    if (!id) {
      throw new Error(
        "Every entry in EXTRA_THUMBNAILS (src/Thumbnail.tsx) must specify a string literal `id` (e.g. `id: \"ThumbnailB\"`)."
      );
    }
    if (seenIds.has(id)) {
      throw new Error(`Duplicate thumbnail id "${id}" in EXTRA_THUMBNAILS (src/Thumbnail.tsx).`);
    }

    const slug = normalizeSlug(id, rawSlug);
    if (seenSlugs.has(slug)) {
      throw new Error(
        `Duplicate thumbnail output slug "${slug}" for "${id}" in EXTRA_THUMBNAILS (src/Thumbnail.tsx).`
      );
    }

    seenIds.add(id);
    seenSlugs.add(slug);
    variants.push({ id, slug });
  }

  return variants;
};

const extraOnly = process.argv.includes("--extra-only");
const extraThumbnails = discoverExtraThumbnails();
const targets = extraOnly
  ? extraThumbnails
  : [{ id: "Thumbnail", slug: "thumbnail" }, ...extraThumbnails];

if (targets.length === 0) {
  console.log("No extra thumbnail variants configured in EXTRA_THUMBNAILS — skipping.");
  process.exit(0);
}

const outDir = path.resolve("out");
fs.mkdirSync(outDir, { recursive: true });

const npxCmd = process.platform === "win32" ? "npx.cmd" : "npx";

for (const target of targets) {
  const outFile = path.join("out", `${target.slug}.png`);
  console.log(`Rendering thumbnail: ${target.id} -> ${outFile}`);
  execFileSync(npxCmd, ["remotion", "still", "src/index.ts", target.id, outFile], {
    stdio: "inherit",
  });
}
