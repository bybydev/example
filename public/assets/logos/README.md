# Brand & Tool Logos (`public/assets/logos/`)

Curated official SVG logos normalized for dark backgrounds (`#131B2E` / `#1C2842`), ready to use in Remotion scenes and thumbnails via `<BrandLogo />` and `<BrandChip />` in `src/ui/logos.tsx` (or directly via `staticFile('assets/logos/<name>.svg')`).

All logos are sourced from [Lobe Icons](https://lobehub.com/icons) (`@lobehub/icons-static-svg`) and [Devicon](https://devicon.dev/). Monochrome marks are normalized to `#F8FAFC` so they remain crisp inside Remotion `<Img>` tags on dark surfaces.

---

## Frontier Labs & Models

| Name (`BrandLogoName`) | Label | File |
| --- | --- | --- |
| `openai` | OpenAI | `openai.svg` |
| `anthropic` | Anthropic | `anthropic.svg` |
| `claude` | Claude | `claude.svg` |
| `gemini` | Gemini | `gemini.svg` |
| `deepmind` | Google DeepMind | `deepmind.svg` |
| `xai` | xAI | `xai.svg` |
| `grok` | Grok | `grok.svg` |
| `meta` | Meta | `meta.svg` |
| `mistral` | Mistral AI | `mistral.svg` |
| `deepseek` | DeepSeek | `deepseek.svg` |
| `qwen` | Qwen | `qwen.svg` |
| `perplexity` | Perplexity | `perplexity.svg` |

## AI Coding & Agent Tools

| Name (`BrandLogoName`) | Label | File |
| --- | --- | --- |
| `claude-code` | Claude Code | `claude-code.svg` |
| `cursor` | Cursor | `cursor.svg` |
| `github-copilot` | GitHub Copilot | `github-copilot.svg` |
| `windsurf` | Windsurf | `windsurf.svg` |
| `antigravity` | Antigravity | `antigravity.svg` |
| `github` | GitHub | `github.svg` |
| `vscode` | VS Code | `vscode.svg` |

## Protocols & Frameworks

| Name (`BrandLogoName`) | Label | File |
| --- | --- | --- |
| `mcp` | MCP | `mcp.svg` |
| `langchain` | LangChain | `langchain.svg` |
| `langgraph` | LangGraph | `langgraph.svg` |
| `huggingface` | Hugging Face | `huggingface.svg` |
| `ollama` | Ollama | `ollama.svg` |
| `vllm` | vLLM | `vllm.svg` |
| `pytorch` | PyTorch | `pytorch.svg` |
| `vercel` | Vercel | `vercel.svg` |
| `n8n` | n8n | `n8n.svg` |

## Hardware, Cloud & Infra

| Name (`BrandLogoName`) | Label | File |
| --- | --- | --- |
| `nvidia` | NVIDIA | `nvidia.svg` |
| `apple` | Apple | `apple.svg` |
| `aws` | AWS | `aws.svg` |
| `bedrock` | AWS Bedrock | `bedrock.svg` |
| `gcp` | Google Cloud | `gcp.svg` |
| `vertexai` | Vertex AI | `vertexai.svg` |
| `cloudflare` | Cloudflare | `cloudflare.svg` |
| `docker` | Docker | `docker.svg` |
| `supabase` | Supabase | `supabase.svg` |
| `postgres` | PostgreSQL | `postgres.svg` |
| `python` | Python | `python.svg` |
| `typescript` | TypeScript | `typescript.svg` |

---

## Remotion Usage

```tsx
import { BrandLogo, BrandChip } from "../../ui/logos";
import { Terminal, ShieldCheck, Database } from "lucide-react";

// Standalone logo or inside a dark-surface badge
<BrandLogo name="claude" size={48} />
<BrandLogo name="openai" size={40} badge tone="cyan" />

// Compact logo + label pill
<BrandChip name="mcp" size={24} tone="emerald" />

// Generic UI / diagram icons via lucide-react
<Terminal size={28} color="#38BDF8" strokeWidth={2} />
```

## Adding a New Logo

1. Place a clean `.svg` file in `public/assets/logos/<slug>.svg` (replace `fill="currentColor"` or near-black fills with `#F8FAFC` so it stays visible on dark cards).
2. Register `<slug>` in `BRAND_LOGOS` inside `src/ui/logos.tsx`.
