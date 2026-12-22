export const HOOK_TENSION_LINES = [
  { text: "Four AI apps.", start: 6, accent: false },
  { text: "Four $20 bills.", start: 22, accent: false },
  { text: "There's a better way.", start: 38, accent: true },
] as const;

export const HOOK_FLASH_SCREENS = [
  "iOS/1.8/01-chat-hero.png",
  "iOS/1.8/03-chat-rich-render.png",
  "iOS/1.8/04-providers.png",
  "iOS/1.8/09-analytics.png",
] as const;

export const CHAT_PROMPT_TEXT =
  "Design a low-latency edge caching plan & benchmark providers.";
export const CHAT_ANSWER_TEXT =
  "Serve stale-while-revalidate on catalog reads so p95 stays under 40 ms, partition cache keys by tenant, and track hit rates live.";

export const PROVIDER_RHYTHM_LINES = [
  { text: "Claude for code.", start: 12, color: "#D97757" },
  { text: "Gemini for speed.", start: 42, color: "#6E8BFF" },
  { text: "Ollama on Wi-Fi.", start: 72, color: "#B783F2" },
] as const;

export const SPOTLIGHT_PROVIDERS = [
  {
    name: "Vercel AI Gateway",
    model: "Multi-provider routing · New in 1.8",
    icon: "shared/icons/provider-vercel-ai.svg",
    bg: "#18181B",
    badge: "NEW 1.8",
    at: 34,
  },
  {
    name: "Ollama & LM Studio",
    model: "Local models over Wi-Fi",
    icon: "shared/icons/provider-ollama.svg",
    bg: "#7C3AED",
    badge: "LOCAL",
    at: 64,
  },
] as const;

export type SpotlightProvider = (typeof SPOTLIGHT_PROVIDERS)[number];

export const EXTRA_PROVIDER_ICONS = [
  { icon: "shared/icons/provider-anthropic.svg", bg: "#D97757" },
  { icon: "shared/icons/provider-openai.svg", bg: "#10A37F" },
  { icon: "shared/icons/provider-gemini.svg", bg: "#3B82F6" },
  { icon: "shared/icons/provider-deepseek.svg", bg: "#4D6BFE" },
  { icon: "shared/icons/provider-xai.svg", bg: "#18181B" },
  { icon: "shared/icons/provider-openrouter.svg", bg: "#6D28D9" },
  { icon: "shared/icons/provider-mistral.svg", bg: "#F97316" },
  { icon: "shared/icons/provider-lmstudio.svg", bg: "#2563EB" },
] as const;

export const BUILT_IN_V18_TOOLS = [
  {
    name: "Web Search",
    desc: "Live web results across supported models",
    flipAt: 22,
    tag: "WEB",
    color: "#38BDF8",
  },
  {
    name: "Web Fetch",
    desc: "Read public webpages locally — zero search fee",
    flipAt: 38,
    tag: "LOCAL",
    color: "#34D399",
  },
  {
    name: "Saved Memories",
    desc: "Remember preferences across every provider",
    flipAt: 54,
    tag: "MEMORY",
    color: "#B783F2",
  },
  {
    name: "Reference Past Chats",
    desc: "Recall earlier conversations locally via FTS5",
    flipAt: 70,
    tag: "RECALL",
    color: "#F59E0B",
  },
] as const;

export const MCP_SERVERS = [
  { name: "GitHub", icon: "shared/icons/mcp-github.svg", permAt: 138, perm: "Always" },
  { name: "Linear", icon: "shared/icons/mcp-linear.svg", permAt: 150, perm: "Ask" },
  { name: "Exa Search", icon: "shared/icons/mcp-exa.svg", permAt: 162, perm: "Always" },
  { name: "Context7 Docs", icon: "shared/icons/mcp-context7.svg", permAt: 174, perm: "Always" },
  { name: "Supabase", icon: "shared/icons/mcp-supabase.svg", permAt: 186, perm: "Ask" },
] as const;

export type McpServerItem = (typeof MCP_SERVERS)[number];

export const SQUARE_MCP_SERVERS: readonly McpServerItem[] = [
  MCP_SERVERS[0],
  MCP_SERVERS[1],
  MCP_SERVERS[2],
  MCP_SERVERS[4],
];

export const WORKSPACE_SLIDES = [
  {
    image: "iOS/1.8/13-projects-list.png",
    finish: "burgundy" as const,
    label: "Projects",
    accent: "#B783F2",
  },
  {
    image: "iOS/1.8/08-project-detail.png",
    finish: "black" as const,
    label: "Shared Context",
    accent: "#6E8BFF",
  },
  {
    image: "iOS/1.8/14-sidebar.png",
    finish: "burgundy" as const,
    label: "Instant Search",
    accent: "#38BDF8",
  },
  {
    image: "iOS/1.8/15-library.png",
    finish: "black" as const,
    label: "File Library",
    accent: "#34D399",
  },
] as const;

export const ANALYTICS_DAILY_BARS = [
  0.5, 0.44, 0.16, 0.25, 0.48, 0.72, 0.48, 0.36, 0.72, 1.0,
] as const;

export const ANALYTICS_MODEL_SHARES = [
  { name: "Claude Opus", share: 25.2, color: "#B783F2", cost: "$4.18" },
  { name: "Claude Sonnet", share: 22.8, color: "#34D399", cost: "$3.78" },
  { name: "Gemini Pro", share: 19.4, color: "#6E8BFF", cost: "$3.21" },
  { name: "GPT-6.3", share: 18.0, color: "#F59E0B", cost: "$2.98" },
  { name: "DeepSeek V4", share: 14.6, color: "#FB7185", cost: "$2.41" },
] as const;

export const PRIVACY_PILLARS = [
  {
    title: "API Keys in Apple Keychain",
    desc: "Encrypted on-device — never stored on our servers.",
    badge: "KEYCHAIN",
  },
  {
    title: "Chats & Files Stay Local",
    desc: "Conversations, projects, and attachments live on your iPhone.",
    badge: "ON-DEVICE",
  },
  {
    title: "Portable .byokchat Backup",
    desc: "Export or restore your workspace whenever you choose.",
    badge: "PORTABLE",
  },
] as const;

export const MONTAGE_BEATS = [
  {
    image: "iOS/1.8/01-chat-hero.png",
    word: "THINK.",
    finish: "burgundy" as const,
    accent: "#B783F2",
  },
  {
    image: "iOS/1.8/03-chat-rich-render.png",
    word: "FETCH.",
    finish: "black" as const,
    accent: "#6E8BFF",
  },
  {
    image: "iOS/1.8/04-providers.png",
    word: "SWITCH.",
    finish: "burgundy" as const,
    accent: "#38BDF8",
  },
  {
    image: "iOS/1.8/07-chat-tools.png",
    word: "SHIP.",
    finish: "black" as const,
    accent: "#F59E0B",
  },
  {
    image: "iOS/1.8/09-analytics.png",
    word: "TRACK.",
    finish: "burgundy" as const,
    accent: "#34D399",
  },
  {
    image: "iOS/1.8/10-settings-themes.png",
    word: "OWN IT.",
    finish: "black" as const,
    accent: "#FB7185",
  },
] as const;
