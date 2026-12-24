import React from "react";
import { Img, staticFile } from "remotion";
import { TOKENS, TONE_STYLES } from "../theme/tokens";
import type { SemanticTone } from "../theme/tokens";

export type BrandLogoCategory =
  | "labs"
  | "coding"
  | "frameworks"
  | "infra";

export const BRAND_LOGOS = {
  // Frontier Labs & Models
  openai: { label: "OpenAI", category: "labs" },
  anthropic: { label: "Anthropic", category: "labs" },
  claude: { label: "Claude", category: "labs" },
  gemini: { label: "Gemini", category: "labs" },
  deepmind: { label: "Google DeepMind", category: "labs" },
  xai: { label: "xAI", category: "labs" },
  grok: { label: "Grok", category: "labs" },
  meta: { label: "Meta", category: "labs" },
  mistral: { label: "Mistral AI", category: "labs" },
  deepseek: { label: "DeepSeek", category: "labs" },
  qwen: { label: "Qwen", category: "labs" },
  perplexity: { label: "Perplexity", category: "labs" },

  // AI Coding & Agent Tools
  "claude-code": { label: "Claude Code", category: "coding" },
  cursor: { label: "Cursor", category: "coding" },
  "github-copilot": { label: "GitHub Copilot", category: "coding" },
  windsurf: { label: "Windsurf", category: "coding" },
  antigravity: { label: "Antigravity", category: "coding" },
  github: { label: "GitHub", category: "coding" },
  vscode: { label: "VS Code", category: "coding" },

  // Protocols & Frameworks
  mcp: { label: "MCP", category: "frameworks" },
  langchain: { label: "LangChain", category: "frameworks" },
  langgraph: { label: "LangGraph", category: "frameworks" },
  huggingface: { label: "Hugging Face", category: "frameworks" },
  ollama: { label: "Ollama", category: "frameworks" },
  vllm: { label: "vLLM", category: "frameworks" },
  pytorch: { label: "PyTorch", category: "frameworks" },
  vercel: { label: "Vercel", category: "frameworks" },
  n8n: { label: "n8n", category: "frameworks" },

  // Hardware, Cloud & Infra
  nvidia: { label: "NVIDIA", category: "infra" },
  apple: { label: "Apple", category: "infra" },
  aws: { label: "AWS", category: "infra" },
  bedrock: { label: "AWS Bedrock", category: "infra" },
  gcp: { label: "Google Cloud", category: "infra" },
  vertexai: { label: "Vertex AI", category: "infra" },
  cloudflare: { label: "Cloudflare", category: "infra" },
  docker: { label: "Docker", category: "infra" },
  supabase: { label: "Supabase", category: "infra" },
  postgres: { label: "PostgreSQL", category: "infra" },
  python: { label: "Python", category: "infra" },
  typescript: { label: "TypeScript", category: "infra" },
} as const satisfies Record<
  string,
  { label: string; category: BrandLogoCategory }
>;

export type BrandLogoName = keyof typeof BRAND_LOGOS;

export const BRAND_LOGO_NAMES = Object.keys(BRAND_LOGOS) as BrandLogoName[];

/** Returns the Remotion `staticFile()` URL for a bundled logo in `public/assets/logos/`. */
export const brandLogoSrc = (name: BrandLogoName): string =>
  staticFile(`assets/logos/${name}.svg`);

/** Renders a curated official SVG logo from `public/assets/logos/<name>.svg`. */
export const BrandLogo: React.FC<{
  name: BrandLogoName;
  size?: number;
  badge?: boolean;
  tone?: SemanticTone;
  badgePadding?: number;
  badgeRadius?: number;
  alt?: string;
  style?: React.CSSProperties;
  imgStyle?: React.CSSProperties;
}> = ({
  name,
  size = 40,
  badge = false,
  tone = "neutral",
  badgePadding,
  badgeRadius,
  alt,
  style,
  imgStyle,
}) => {
  const meta = BRAND_LOGOS[name];
  const img = (
    <Img
      src={brandLogoSrc(name)}
      alt={alt ?? meta.label}
      style={{
        width: size,
        height: size,
        objectFit: "contain",
        display: "block",
        flexShrink: 0,
        ...imgStyle,
      }}
    />
  );

  if (!badge) {
    return (
      <span
        style={{
          display: "inline-flex",
          alignItems: "center",
          justifyContent: "center",
          flexShrink: 0,
          ...style,
        }}
      >
        {img}
      </span>
    );
  }

  const t = TONE_STYLES[tone];
  const pad = badgePadding ?? Math.round(size * 0.28);
  const radius = badgeRadius ?? Math.round(size * 0.32);

  return (
    <span
      style={{
        display: "inline-flex",
        alignItems: "center",
        justifyContent: "center",
        flexShrink: 0,
        padding: pad,
        borderRadius: radius,
        backgroundColor:
          tone === "neutral" ? TOKENS.colors.surfaceElevated : t.bg,
        border: `1.5px solid ${tone === "neutral" ? TOKENS.colors.border : t.border}`,
        ...style,
      }}
    >
      {img}
    </span>
  );
};

/** Renders a compact pill/chip pairing a bundled brand logo with its label. */
export const BrandChip: React.FC<{
  name: BrandLogoName;
  label?: string;
  size?: number;
  tone?: SemanticTone;
  style?: React.CSSProperties;
}> = ({ name, label, size = 24, tone = "neutral", style }) => {
  const meta = BRAND_LOGOS[name];
  const t = TONE_STYLES[tone];

  return (
    <span
      style={{
        display: "inline-flex",
        alignItems: "center",
        gap: Math.round(size * 0.45),
        padding: `${Math.round(size * 0.35)}px ${Math.round(size * 0.7)}px`,
        borderRadius: 999,
        backgroundColor:
          tone === "neutral" ? TOKENS.colors.surfaceElevated : t.bg,
        border: `1.5px solid ${tone === "neutral" ? TOKENS.colors.border : t.border}`,
        color: tone === "neutral" ? TOKENS.colors.textPrimary : t.main,
        fontFamily: TOKENS.fonts.sans,
        fontSize: Math.max(16, Math.round(size * 0.85)),
        fontWeight: 600,
        lineHeight: 1.1,
        whiteSpace: "nowrap",
        ...style,
      }}
    >
      <BrandLogo name={name} size={size} />
      <span>{label ?? meta.label}</span>
    </span>
  );
};
