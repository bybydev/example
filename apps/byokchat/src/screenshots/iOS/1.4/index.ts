import { createSlide, type ScreenshotTarget } from "@promo-kit/core";
import { IosScreenshot } from "../../../components/IosScreenshot";
import { BYOKCHAT_THEME } from "../../../theme";

export const byokchatIOS14: ScreenshotTarget = {
  app: "BYOKchat",
  platform: "iOS",
  version: "1.4",
  slides: [
    createSlide({
      slug: "hero",
      component: IosScreenshot,
      props: {
        eyebrow: "BYOKchat for iOS 1.4",
        headline: "Your AI Keys, In Your Pocket.",
        subtitle:
          "Chat directly with OpenAI, Claude, and Gemini from a fast native iOS app—pay only for what you use.",
        badges: ["Native SwiftUI", "Direct API", "No Markups"],
        accentColor: BYOKCHAT_THEME.colors.cyan,
        // Drop a capture in public/apps/BYOKchat/iOS/1.4/01-hero.png and uncomment:
        // screenshotImage: "apps/BYOKchat/iOS/1.4/01-hero.png",
        mockModel: "claude-sonnet-4",
        mockPrompt: "Summarize today's meeting notes into 3 clear action items.",
        mockReply:
          "1. Ship iOS 1.4 App Store screenshots. 2. Verify streaming markdown on cellular. 3. Publish release notes.",
      },
    }),
    createSlide({
      slug: "models",
      component: IosScreenshot,
      props: {
        eyebrow: "Every Provider",
        headline: "Pick the Best Model for Every Prompt.",
        subtitle:
          "Switch seamlessly between reasoning, vision, and fast models mid-conversation with custom parameters.",
        badges: ["OpenAI", "Claude", "Gemini", "OpenRouter"],
        accentColor: BYOKCHAT_THEME.colors.indigo,
        mockModel: "gemini-2.5-pro",
        mockPrompt: "Explain Swift concurrency actors with a concise example.",
        mockReply:
          "Actors isolate mutable state so only one task accesses it at a time—eliminating data races while keeping async code clean.",
      },
    }),
    createSlide({
      slug: "privacy",
      component: IosScreenshot,
      props: {
        eyebrow: "Keychain Protected",
        headline: "Private, Fast & Built for iOS.",
        subtitle:
          "Your API keys stay secured in iOS Keychain with direct device-to-provider requests and zero telemetry.",
        badges: ["iOS Keychain", "Offline History", "Dark Mode"],
        accentColor: BYOKCHAT_THEME.colors.emerald,
        mockModel: "gpt-4.1-mini",
        mockPrompt: "How does BYOKchat protect my credentials on iPhone?",
        mockReply:
          "All API keys remain encrypted inside iOS Keychain and never pass through an intermediary server.",
      },
    }),
  ],
};
