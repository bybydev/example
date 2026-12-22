export const V2_TOOLS = [
  {
    name: "Web Search",
    desc: "Live web results across supported models",
    color: "#38BDF8",
    toggleAt: 52,
  },
  {
    name: "Web Fetch",
    desc: "Read public webpages locally — zero search fee",
    color: "#34D399",
    toggleAt: 74,
  },
  {
    name: "Saved Memories",
    desc: "Remember preferences across every provider",
    color: "#B783F2",
    toggleAt: 96,
  },
  {
    name: "Reference Past Chats",
    desc: "Recall earlier conversations locally via FTS5",
    color: "#F59E0B",
    toggleAt: 118,
  },
] as const;

export const V2_PROVIDERS = [
  { name: "Anthropic", icon: "shared/icons/provider-anthropic.svg", bg: "#D97757" },
  { name: "OpenAI", icon: "shared/icons/provider-openai.svg", bg: "#10A37F" },
  { name: "Gemini", icon: "shared/icons/provider-gemini.svg", bg: "#3B82F6" },
  { name: "DeepSeek", icon: "shared/icons/provider-deepseek.svg", bg: "#4D6BFE" },
  { name: "xAI", icon: "shared/icons/provider-xai.svg", bg: "#1D1A24" },
  { name: "OpenRouter", icon: "shared/icons/provider-openrouter.svg", bg: "#6D28D9" },
  { name: "Mistral AI", icon: "shared/icons/provider-mistral.svg", bg: "#F97316" },
  { name: "Ollama", icon: "shared/icons/provider-ollama.svg", bg: "#7C3AED" },
  { name: "LM Studio", icon: "shared/icons/provider-lmstudio.svg", bg: "#2563EB" },
  { name: "Vercel AI Gateway", icon: "shared/icons/provider-vercel-ai.svg", bg: "#18181B" },
] as const;

export const V2_PROVIDER_HIGHLIGHT = {
  name: "Vercel AI Gateway",
  icon: "shared/icons/provider-vercel-ai.svg",
  bg: "#18181B",
  badge: "NEW 1.8",
} as const;

export const V2_MCP_SERVERS = [
  {
    name: "Context7 Docs",
    icon: "shared/icons/mcp-context7.svg",
    meta: "2 of 2 active",
    permission: "Always",
    active: true,
  },
  {
    name: "Exa Search",
    icon: "shared/icons/mcp-exa.svg",
    meta: "3 of 3 active",
    permission: "Always",
    active: true,
  },
  {
    name: "GitHub",
    icon: "shared/icons/mcp-github.svg",
    meta: "3 of 4 active",
    permission: "Ask",
    active: true,
  },
  {
    name: "Linear",
    icon: "shared/icons/mcp-linear.svg",
    meta: "4 of 4 active",
    permission: "Ask",
    active: true,
  },
  {
    name: "Supabase",
    icon: "shared/icons/mcp-supabase.svg",
    meta: "3 tools",
    permission: "Off",
    active: false,
  },
] as const;

export type V2McpPermission = "Always" | "Ask" | "Off";

export const V2_THEMES = [
  { name: "Aubergine", bg: "#1B1326", surface: "#3A2B4C", accent: "#B783F2", light: false },
  { name: "Daylight", bg: "#F5F1EA", surface: "#FFFFFF", accent: "#7C3AED", light: true },
  { name: "Midnight", bg: "#0B1220", surface: "#1B2942", accent: "#6E8BFF", light: false },
  { name: "Ember", bg: "#20130F", surface: "#3A2218", accent: "#F97316", light: false },
  { name: "Fjord", bg: "#0C1B24", surface: "#18313E", accent: "#38BDF8", light: false },
  { name: "Glacier", bg: "#EDF4F9", surface: "#FFFFFF", accent: "#0EA5E9", light: true },
  { name: "Blossom", bg: "#FBEFF5", surface: "#FFFFFF", accent: "#EC4899", light: true },
  { name: "Ocean", bg: "#081A22", surface: "#12323F", accent: "#2DD4BF", light: false },
] as const;

export const V2_PRIVACY_POINTS = [
  "Keys in Apple Keychain.",
  "Chats, projects & files on-device.",
  "Direct TLS from your iPhone to your provider.",
  "No BYOK account or proxy required.",
  "Portable .byokchat backup & restore.",
] as const;
