import { createSlide, type ScreenshotTarget } from "../../../../shared/types";
import { IosAppStoreScreenshot } from "../../components/IosAppStoreScreenshot";
import { IosFancyScreenshot } from "../../components/IosFancyScreenshot";

export const byokchatIOS18: ScreenshotTarget = {
  app: "BYOKchat",
  platform: "iOS",
  version: "1.8",
  slides: [
    createSlide({
      slug: "hero",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Your keys. Your models.", "Your AI."],
        highlightLine: 1,
        headlineSize: 98,
        subheadLines: [
          "Bring your own API keys and chat with any AI model",
          "— directly from your iPhone.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/01-chat-hero.png",
      },
    }),
    createSlide({
      slug: "providers",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["All your AI.", "One app."],
        highlightLine: 1,
        subheadLines: [
          "Connect Anthropic, OpenAI, Gemini, xAI, DeepSeek,",
          "Mistral, Ollama, LM Studio, and more.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/04-providers.png",
      },
    }),
    createSlide({
      slug: "rich-render",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Every answer,", "beautifully rendered."],
        highlightLine: 1,
        headlineSize: 104,
        subheadLines: [
          "Streaming markdown, syntax-highlighted code, LaTeX",
          "math, tables, diagrams, and footnotes — all native.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/03-chat-rich-render.png",
      },
    }),
    createSlide({
      slug: "tools",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Give every chat", "its own tools."],
        highlightLine: 1,
        subheadLines: [
          "Connect GitHub, Linear, Notion, Context7, and Exa.",
          "Choose exactly which tools each chat can use.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/07-chat-tools.png",
      },
    }),
    createSlide({
      slug: "projects",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Start every chat", "with full context."],
        highlightLine: 1,
        subheadLines: [
          "Keep chats, instructions, files, prompts, model",
          "defaults, and tool presets together in projects.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/13-projects-list.png",
      },
    }),
    createSlide({
      slug: "analytics",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Know your spend,", "down to the token."],
        highlightLine: 1,
        subheadLines: [
          "Track cost, tokens, cache hits, speed, and model",
          "share across chats and providers — all on-device.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/09-analytics.png",
      },
    }),
    createSlide({
      slug: "themes",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["A theme for", "every mood."],
        highlightLine: 1,
        subheadLines: [
          "Aubergine, Daylight, Midnight, and richly crafted",
          "themes — make BYOK Chat feel like yours.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/10-settings-themes.png",
      },
    }),
    createSlide({
      slug: "privacy",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Private", "by design."],
        highlightLine: 1,
        subheadLines: [
          "Keys stay in Apple Keychain. Chats stay on-device.",
          "Requests go straight to your AI provider.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/14-sidebar.png",
      },
    }),
    createSlide({
      slug: "library",
      component: IosAppStoreScreenshot,
      props: {
        headlineLines: ["Every file,", "within reach."],
        highlightLine: 1,
        subheadLines: [
          "Search, preview, and reuse images, documents, and",
          "screenshots saved across every chat.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/15-library.png",
      },
    }),
  ],
};

export const byokchatIOS18Fancy: ScreenshotTarget = {
  app: "BYOKchat",
  platform: "iOS",
  version: "1.8",
  variant: "fancy",
  slides: [
    createSlide({
      slug: "hero",
      component: IosFancyScreenshot,
      props: {
        scene: "hero",
        headlineLines: ["Your keys.", "Your models.", "Your AI."],
        highlightLine: 2,
        subheadLines: [
          "Bring your own API keys and chat with any AI model",
          "— directly from your iPhone.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/01-chat-hero.png",
      },
    }),
    createSlide({
      slug: "providers",
      component: IosFancyScreenshot,
      props: {
        scene: "providers",
        headlineLines: ["All your AI.", "One app."],
        highlightLine: 1,
        subheadLines: [
          "Connect cloud and local providers with your own keys —",
          "switch models in a tap.",
        ],
      },
    }),
    createSlide({
      slug: "rich-render",
      component: IosFancyScreenshot,
      props: {
        scene: "rich-render",
        headlineLines: ["Every answer,", "beautifully rendered."],
        highlightLine: 1,
        subheadLines: [
          "Streaming markdown with diagrams, benchmark tables,",
          "LaTeX math, and syntax-highlighted code — all native.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/03-chat-rich-render.png",
      },
    }),
    createSlide({
      slug: "tools",
      component: IosFancyScreenshot,
      props: {
        scene: "tools",
        headlineLines: ["Give every chat", "its own tools."],
        highlightLine: 1,
        subheadLines: [
          "Connect remote MCP servers like GitHub, Linear, and Exa.",
          "Choose exactly which tools each chat can use.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/07-chat-tools.png",
      },
    }),
    createSlide({
      slug: "projects",
      component: IosFancyScreenshot,
      props: {
        scene: "projects",
        headlineLines: ["Start every chat", "with full context."],
        highlightLine: 1,
        subheadLines: [
          "Bundle instructions, reference files, prompt presets,",
          "default models, and MCP tools inside every project.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/13-projects-list.png",
      },
    }),
    createSlide({
      slug: "analytics",
      component: IosFancyScreenshot,
      props: {
        scene: "analytics",
        headlineLines: ["Know your spend,", "down to the token."],
        highlightLine: 1,
        subheadLines: [
          "Track cost, cache hits, speed, and model share across",
          "every provider — computed locally on your iPhone.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/09-analytics.png",
      },
    }),
    createSlide({
      slug: "themes",
      component: IosFancyScreenshot,
      props: {
        scene: "themes",
        headlineLines: ["A theme for", "every mood."],
        highlightLine: 1,
        subheadLines: [
          "From Aubergine and Velvet to Daylight and Paper —",
          "richly crafted themes that feel native to iOS.",
        ],
      },
    }),
    createSlide({
      slug: "privacy",
      component: IosFancyScreenshot,
      props: {
        scene: "privacy",
        headlineLines: ["Private", "by design."],
        highlightLine: 1,
        subheadLines: [
          "Your API keys stay in Apple Keychain. Your chats stay",
          "on-device. Requests go straight to your AI provider.",
        ],
      },
    }),
    createSlide({
      slug: "library",
      component: IosFancyScreenshot,
      props: {
        scene: "library",
        headlineLines: ["Every file,", "within reach."],
        highlightLine: 1,
        subheadLines: [
          "Search, preview, and reuse images, documents, and",
          "screenshots saved across every conversation.",
        ],
        mainImage: "apps/BYOKchat/iOS/1.8/15-library.png",
      },
    }),
  ],
};

export const byokchatIOS18Targets: readonly ScreenshotTarget[] = [
  byokchatIOS18,
  byokchatIOS18Fancy,
];
