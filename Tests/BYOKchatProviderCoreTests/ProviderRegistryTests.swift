import Foundation
import Testing

@testable import BYOKchatProviderCore

@Test func builtInRegistryContainsPriorityProviders() async throws {
  let registry = try ProviderRegistry.builtIn()
  let definitions = await registry.allDefinitions()
  #expect(
    Set(definitions.map(\.id))
      == [
        "openai", "xai", "meta", "deepseek", "zai", "moonshot", "minimax", "qwen", "mistral",
        "groq", "together", "fireworks", "openrouter", "vercel", "nvidia", "anthropic", "gemini",
        "ollama", "lmstudio",
      ]
  )
  #expect(definitions.first { $0.id == "anthropic" }?.apiFamily == .anthropicMessages)
  #expect(definitions.first { $0.id == "gemini" }?.apiFamily == .geminiGenerateContent)

  let openAI = try #require(definitions.first { $0.id == "openai" })
  #expect(openAI.defaultBaseURL.absoluteString == "https://api.openai.com/v1")
  #expect(openAI.apiFamily == .openAIResponses)
  #expect(openAI.authentication == .bearer)
  #expect(openAI.modelsPath == "/models")
  #expect(openAI.chatCompletionsPath == "/responses")
  #expect(openAI.seedModels.first?.id == "gpt-6-luna")
  #expect(openAI.seedModels.contains { $0.id == "gpt-6.3-astra" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6.2-astra" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6.2-sol" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6.1-terra" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6-luna" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6.1-sol" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-6-astra" })
  #expect(openAI.seedModels.contains { $0.id == "gpt-5.6-sol" })

  let xAI = try #require(definitions.first { $0.id == "xai" })
  #expect(xAI.defaultBaseURL.absoluteString == "https://api.x.ai/v1")
  #expect(xAI.apiFamily == .openAIResponses)
  #expect(xAI.authentication == .bearer)
  #expect(xAI.modelsPath == "/models")
  #expect(xAI.chatCompletionsPath == "/responses")
  #expect(xAI.kind == .xAI)
  #expect(xAI.seedModels.first?.id == "grok-4.7")
  let grok47 = try #require(xAI.seedModels.first { $0.id == "grok-4.7" })
  #expect(grok47.contextWindow == 500_000)
  let grok43 = try #require(xAI.seedModels.first { $0.id == "grok-4.3" })
  #expect(grok43.contextWindow == 1_000_000)
  #expect(xAI.seedModels.contains { $0.id == "grok-4.6" })
  #expect(xAI.seedModels.contains { $0.id == "grok-4.20-0309-reasoning" })
  #expect(xAI.seedModels.contains { $0.id == "grok-4.20-non-reasoning" })
  #expect(xAI.seedModels.contains { $0.id == "grok-4.20-multi-agent" })
  #expect(xAI.seedModels.contains { $0.id == "grok-4.7" })

  #expect(ProviderKind.catalog.contains(.xAI))
  #expect(ProviderKind.xAI.defaultProviderID == "xai")
  #expect(ProviderKind.xAI.logo == .brand(assetName: "provider.xai"))
  #expect(ProviderKind.xAI.reasoningDefault == .init(enabled: true, effort: .high))

  let meta = try #require(definitions.first { $0.id == "meta" })
  #expect(meta.defaultBaseURL.absoluteString == "https://api.meta.ai/v1")
  #expect(meta.apiFamily == .openAIChatCompletions)
  #expect(meta.behavior == .meta)
  #expect(meta.authentication == .bearer)
  #expect(meta.modelsPath == "/models")
  #expect(meta.chatCompletionsPath == "/chat/completions")
  #expect(meta.kind == .meta)
  #expect(ProviderKind.meta.supportsDiscovery)
  #expect(
    meta.seedModels.map(\.id)
      == ["muse-ember-1.1", "muse-wonder-1.0", "muse-spark-1.3"]
  )
  let museWonder = try #require(meta.seedModels.first { $0.id == "muse-wonder-1.0" })
  #expect(museWonder.contextWindow == 1_048_576)
  #expect(museWonder.inputModalities.contains("image"))
  #expect(museWonder.inputModalities.contains("file"))
  #expect(museWonder.supportedParameters.contains("reasoning_effort"))
  #expect(museWonder.supportedParameters.contains("tools"))
  let museSpark = try #require(meta.seedModels.first { $0.id == "muse-spark-1.3" })
  #expect(museSpark.contextWindow == 1_048_576)
  #expect(museSpark.maxOutputTokens == 131_072)
  let museEmber = try #require(meta.seedModels.first { $0.id == "muse-ember-1.1" })
  #expect(museEmber.contextWindow == 1_048_576)
  #expect(museEmber.maxOutputTokens == 524_288)

  #expect(ProviderKind.catalog.contains(.meta))
  #expect(ProviderKind.meta.defaultProviderID == "meta")
  #expect(ProviderKind.meta.logo == .brand(assetName: "provider.meta"))
  #expect(ProviderKind.meta.reasoningDefault == nil)

  let deepSeek = try #require(definitions.first { $0.id == "deepseek" })
  #expect(deepSeek.defaultBaseURL.absoluteString == "https://api.deepseek.com")
  #expect(deepSeek.behavior == .deepSeek)
  let deepSeekFlash = try #require(deepSeek.seedModels.first { $0.id == "deepseek-flash" })
  #expect(deepSeekFlash.inputModalities.contains("image"))
  #expect(deepSeekFlash.capabilityEvidence?.facts[.imageInput]?.support == .supported)
  let deepSeekPro = try #require(deepSeek.seedModels.first { $0.id == "deepseek-v4-pro" })
  #expect(!deepSeekPro.inputModalities.contains("image"))
  #expect(deepSeekPro.contextWindow == 1_000_000)
  #expect(deepSeekPro.maxOutputTokens == 384_000)

  let zAI = try #require(definitions.first { $0.id == "zai" })
  #expect(zAI.defaultBaseURL.absoluteString == "https://api.z.ai/api/paas/v4")
  #expect(zAI.apiFamily == .openAIChatCompletions)
  #expect(zAI.behavior == .zAI)
  #expect(zAI.authentication == .bearer)
  #expect(zAI.modelsPath == "/models")
  #expect(zAI.chatCompletionsPath == "/chat/completions")
  #expect(zAI.kind == .zAI)
  #expect(zAI.seedModels.first?.id == "glm-5.3-flash")
  #expect(zAI.seedModels.contains { $0.id == "glm-5.4" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5.3" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5.3-flash" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5.3-flashx" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5.2" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5.1" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5v-turbo" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5-turbo" })
  #expect(zAI.seedModels.contains { $0.id == "glm-5" })
  #expect(zAI.seedModels.contains { $0.id == "glm-4.7" })
  #expect(zAI.seedModels.contains { $0.id == "glm-4.7-flash" })
  let glm54 = try #require(zAI.seedModels.first { $0.id == "glm-5.4" })
  #expect(glm54.contextWindow == 1_000_000)
  #expect(glm54.maxOutputTokens == 128_000)
  #expect(glm54.inputModalities.contains("image"))
  let glm53 = try #require(zAI.seedModels.first { $0.id == "glm-5.3" })
  #expect(glm53.contextWindow == 1_000_000)
  #expect(glm53.maxOutputTokens == 128_000)
  let glm53Flash = try #require(zAI.seedModels.first { $0.id == "glm-5.3-flash" })
  #expect(glm53Flash.inputModalities.contains("image"))

  #expect(ProviderKind.catalog.contains(.zAI))
  #expect(ProviderKind.zAI.defaultProviderID == "zai")
  #expect(ProviderKind.zAI.logo == .brand(assetName: "provider.zai"))
  #expect(ProviderKind.zAI.reasoningDefault == nil)

  let moonshot = try #require(definitions.first { $0.id == "moonshot" })
  #expect(moonshot.defaultBaseURL.absoluteString == "https://api.moonshot.ai/v1")
  #expect(moonshot.apiFamily == .openAIChatCompletions)
  #expect(moonshot.behavior == .moonshot)
  #expect(moonshot.authentication == .bearer)
  #expect(moonshot.modelsPath == "/models")
  #expect(moonshot.chatCompletionsPath == "/chat/completions")
  #expect(moonshot.kind == .moonshot)
  #expect(moonshot.seedModels.map(\.id) == ["kimi-k3.1-pro", "kimi-k3.1-pro-highspeed", "kimi-k3"])
  let kimiPro = try #require(moonshot.seedModels.first)
  #expect(kimiPro.id == "kimi-k3.1-pro")
  #expect(kimiPro.contextWindow == 1_048_576)
  #expect(kimiPro.inputModalities.contains("image"))
  #expect(kimiPro.supportedParameters.contains("temperature") == false)

  #expect(ProviderKind.catalog.contains(.moonshot))
  #expect(ProviderKind.moonshot.defaultProviderID == "moonshot")
  #expect(ProviderKind.moonshot.logo == .brand(assetName: "provider.moonshot"))
  #expect(ProviderKind.moonshot.reasoningDefault == nil)

  let minimax = try #require(definitions.first { $0.id == "minimax" })
  #expect(minimax.defaultBaseURL.absoluteString == "https://api.minimax.io/v1")
  #expect(minimax.apiFamily == .openAIChatCompletions)
  #expect(minimax.behavior == .minimax)
  #expect(minimax.authentication == .bearer)
  #expect(minimax.modelsPath == "/models")
  #expect(minimax.chatCompletionsPath == "/chat/completions")
  #expect(minimax.kind == .minimax)
  #expect(minimax.seedModels.map(\.id) == ["MiniMax-M3.1-Flash", "MiniMax-M4", "MiniMax-M4-Highspeed", "MiniMax-M3"])
  let m31Flash = try #require(minimax.seedModels.first)
  #expect(m31Flash.id == "MiniMax-M3.1-Flash")
  #expect(m31Flash.contextWindow == 1_000_000)
  #expect(m31Flash.maxOutputTokens == 512_000)
  #expect(m31Flash.inputModalities.contains("image"))
  let m4 = try #require(minimax.seedModels.first { $0.id == "MiniMax-M4" })
  #expect(m4.contextWindow == 1_000_000)
  #expect(m4.maxOutputTokens == 524_288)
  #expect(m4.inputModalities.contains("image"))

  #expect(ProviderKind.catalog.contains(.minimax))
  #expect(ProviderKind.minimax.defaultProviderID == "minimax")
  #expect(ProviderKind.minimax.logo == .brand(assetName: "provider.minimax"))
  #expect(ProviderKind.minimax.reasoningDefault == nil)

  let qwen = try #require(definitions.first { $0.id == "qwen" })
  #expect(
    qwen.defaultBaseURL.absoluteString == "https://dashscope-intl.aliyuncs.com/compatible-mode/v1"
  )
  #expect(qwen.apiFamily == .openAIChatCompletions)
  #expect(qwen.behavior == .qwen)
  #expect(qwen.authentication == .bearer)
  #expect(qwen.modelsPath == nil)
  #expect(qwen.chatCompletionsPath == "/chat/completions")
  #expect(qwen.kind == .qwen)
  #expect(!ProviderKind.qwen.supportsDiscovery)
  #expect(
    qwen.seedModels.map(\.id)
      == ["qwen4-35b-a3b", "qwen4-max", "qwen3.8-max", "qwen3.8-flash", "qwen3.7-plus"]
  )
  let qwen435B = try #require(qwen.seedModels.first)
  #expect(qwen435B.id == "qwen4-35b-a3b")
  #expect(qwen435B.contextWindow == 1_000_000)
  #expect(qwen435B.maxOutputTokens == 256_000)
  #expect(qwen435B.inputModalities.contains("image"))
  let qwen4Max = try #require(qwen.seedModels.first { $0.id == "qwen4-max" })
  #expect(qwen4Max.contextWindow == 1_000_000)
  #expect(qwen4Max.maxOutputTokens == 393_216)
  #expect(qwen4Max.inputModalities.contains("image"))
  #expect(qwen4Max.supportedParameters.contains("tools"))

  #expect(ProviderKind.catalog.contains(.qwen))
  #expect(ProviderKind.qwen.defaultProviderID == "qwen")
  #expect(ProviderKind.qwen.logo == .brand(assetName: "provider.qwen"))
  #expect(ProviderKind.qwen.reasoningDefault == nil)

  let mistral = try #require(definitions.first { $0.id == "mistral" })
  #expect(mistral.defaultBaseURL.absoluteString == "https://api.mistral.ai/v1")
  #expect(mistral.apiFamily == .openAIChatCompletions)
  #expect(mistral.behavior == .mistral)
  #expect(mistral.authentication == .bearer)
  #expect(mistral.modelsPath == "/models")
  #expect(mistral.chatCompletionsPath == "/chat/completions")
  #expect(mistral.kind == .mistral)
  #expect(
    mistral.seedModels.map(\.id)
      == ["mistral-5-flash", "mistral-5-nano", "mistral-large-4-0", "mistral-small-2603", "codestral-2508"]
  )
  let mistral5Flash = try #require(mistral.seedModels.first)
  #expect(mistral5Flash.id == "mistral-5-flash")
  #expect(mistral5Flash.contextWindow == 1_048_576)
  #expect(mistral5Flash.maxOutputTokens == 262_144)
  #expect(mistral5Flash.inputModalities.contains("image"))
  let large4 = try #require(mistral.seedModels.first { $0.id == "mistral-large-4-0" })
  #expect(large4.contextWindow == 1_048_576)
  #expect(large4.inputModalities.contains("image"))

  #expect(ProviderKind.catalog.contains(.mistral))
  #expect(ProviderKind.mistral.defaultProviderID == "mistral")
  #expect(ProviderKind.mistral.logo == .brand(assetName: "provider.mistral"))
  #expect(ProviderKind.mistral.reasoningDefault == nil)

  let groq = try #require(definitions.first { $0.id == "groq" })
  #expect(groq.defaultBaseURL.absoluteString == "https://api.groq.com/openai/v1")
  #expect(groq.apiFamily == .openAIChatCompletions)
  #expect(groq.behavior == .groq)
  #expect(groq.authentication == .bearer)
  #expect(groq.modelsPath == "/models")
  #expect(groq.chatCompletionsPath == "/chat/completions")
  #expect(groq.kind == .groq)
  #expect(
    groq.seedModels.map(\.id)
      == ["openai/gpt-oss-120b", "openai/gpt-oss-20b", "qwen/qwen3.8-27b"]
  )
  let gptOSS120B = try #require(groq.seedModels.first)
  #expect(gptOSS120B.id == "openai/gpt-oss-120b")
  #expect(gptOSS120B.contextWindow == 131_072)
  #expect(gptOSS120B.maxOutputTokens == 65_536)
  #expect(gptOSS120B.supportedParameters.contains("tools"))
  let qwen38 = try #require(groq.seedModels.first { $0.id == "qwen/qwen3.8-27b" })
  #expect(qwen38.contextWindow == 131_072)
  #expect(qwen38.maxOutputTokens == 16_384)
  #expect(qwen38.inputModalities.contains("image"))

  #expect(ProviderKind.catalog.contains(.groq))
  #expect(ProviderKind.groq.defaultProviderID == "groq")
  #expect(ProviderKind.groq.logo == .brand(assetName: "provider.groq"))
  #expect(ProviderKind.groq.reasoningDefault == nil)

  let together = try #require(definitions.first { $0.id == "together" })
  #expect(together.defaultBaseURL.absoluteString == "https://api.together.ai/v1")
  #expect(together.apiFamily == .openAIChatCompletions)
  #expect(together.behavior == .together)
  #expect(together.authentication == .bearer)
  #expect(together.modelsPath == "/models")
  #expect(together.chatCompletionsPath == "/chat/completions")
  #expect(together.kind == .together)
  #expect(ProviderKind.together.supportsDiscovery)
  #expect(
    together.seedModels.map(\.id)
      == [
        "deepseek-ai/DeepSeek-V4.1-Flash",
        "deepseek-ai/DeepSeek-V4-Pro-0813",
        "moonshotai/Kimi-K3.1-Pro",
        "zai-org/GLM-5.3-Flash",
        "Qwen/Qwen4-Max",
        "openai/gpt-oss-120b",
        "zai-org/GLM-5.3",
        "MiniMaxAI/MiniMax-M3.1-Flash",
      ]
  )
  let togetherFlash = try #require(together.seedModels.first)
  #expect(togetherFlash.id == "deepseek-ai/DeepSeek-V4.1-Flash")
  #expect(togetherFlash.contextWindow == 1_000_000)
  #expect(togetherFlash.inputModalities.contains("image"))
  #expect(togetherFlash.supportedParameters.contains("tools"))

  #expect(ProviderKind.catalog.contains(.together))
  #expect(ProviderKind.together.defaultProviderID == "together")
  #expect(ProviderKind.together.logo == .brand(assetName: "provider.together"))
  #expect(ProviderKind.together.reasoningDefault == nil)

  let fireworks = try #require(definitions.first { $0.id == "fireworks" })
  #expect(fireworks.defaultBaseURL.absoluteString == "https://api.fireworks.ai/inference/v1")
  #expect(fireworks.apiFamily == .openAIChatCompletions)
  #expect(fireworks.behavior == .fireworks)
  #expect(fireworks.authentication == .bearer)
  #expect(fireworks.modelsPath == "/models")
  #expect(fireworks.chatCompletionsPath == "/chat/completions")
  #expect(fireworks.kind == .fireworks)
  #expect(ProviderKind.fireworks.supportsDiscovery)
  #expect(
    fireworks.seedModels.map(\.id)
      == [
        "accounts/fireworks/models/deepseek-v4p1-flash",
        "accounts/fireworks/models/kimi-k3p1-pro",
        "accounts/fireworks/models/glm-5p3-flash",
        "accounts/fireworks/models/minimax-m4",
        "accounts/fireworks/models/qwen4-max",
        "accounts/fireworks/models/glm-5p3",
        "accounts/fireworks/models/gpt-oss-120b",
      ]
  )
  let fireworksFlash = try #require(fireworks.seedModels.first)
  #expect(fireworksFlash.id == "accounts/fireworks/models/deepseek-v4p1-flash")
  #expect(fireworksFlash.contextWindow == 1_048_576)
  #expect(fireworksFlash.inputModalities.contains("image"))
  #expect(fireworksFlash.supportedParameters.contains("tools"))

  #expect(ProviderKind.catalog.contains(.fireworks))
  #expect(ProviderKind.fireworks.defaultProviderID == "fireworks")
  #expect(ProviderKind.fireworks.logo == .brand(assetName: "provider.fireworks"))
  #expect(ProviderKind.fireworks.reasoningDefault == nil)

  let openRouter = try #require(definitions.first { $0.id == "openrouter" })
  #expect(
    openRouter.seedModels.map(\.id)
      == [
        "openrouter/free",
        "openrouter/auto",
        "deepseek/deepseek-v4.1-flash",
        "anthropic/claude-sonnet-5.6",
        "anthropic/claude-opus-5.6",
        "openai/gpt-6.2-sol",
        "openai/gpt-6.3-astra",
        "google/gemini-helium",
        "z-ai/glm-5.3-flash",
      ]
  )
  #expect(openRouter.seedModels.first?.id == "openrouter/free")

  let vercel = try #require(definitions.first { $0.id == "vercel" })
  #expect(vercel.defaultBaseURL.absoluteString == "https://ai-gateway.vercel.sh/v1")
  #expect(vercel.apiFamily == .openAIChatCompletions)
  #expect(vercel.behavior == .vercelAI)
  #expect(vercel.authentication == .bearer)
  #expect(vercel.modelsPath == "/models")
  #expect(vercel.chatCompletionsPath == "/chat/completions")
  #expect(vercel.kind == .vercelAI)
  #expect(ProviderKind.vercelAI.supportsDiscovery)
  #expect(
    vercel.seedModels.map(\.id)
      == [
        "deepseek/deepseek-v4.1-flash",
        "anthropic/claude-sonnet-5.6",
        "anthropic/claude-opus-5.6",
        "google/gemini-helium",
        "openai/gpt-6.2-sol",
        "openai/gpt-6.3-astra",
        "spacexai/grok-4.7",
        "zai/glm-5.4",
        "zai/glm-5.3-flash",
      ]
  )
  let vercelDefault = try #require(vercel.seedModels.first)
  #expect(vercelDefault.id == "deepseek/deepseek-v4.1-flash")
  #expect(vercelDefault.contextWindow == 1_000_000)
  #expect(vercelDefault.maxOutputTokens == 384_000)
  #expect(vercelDefault.inputModalities.contains("image"))
  let vercelAstra = try #require(vercel.seedModels.first { $0.id == "openai/gpt-6.3-astra" })
  #expect(vercelAstra.contextWindow == 1_050_000)
  #expect(vercelAstra.maxOutputTokens == 128_000)
  #expect(vercelAstra.inputModalities.contains("image"))
  #expect(vercelAstra.inputModalities.contains("file"))
  #expect(vercelAstra.supportedParameters.contains("tools"))
  #expect(vercelAstra.supportedParameters.contains("reasoning"))

  #expect(ProviderKind.catalog.contains(.vercelAI))
  #expect(ProviderKind.vercelAI.defaultProviderID == "vercel")
  #expect(ProviderKind.vercelAI.logo == .brand(assetName: "provider.vercel-ai"))
  #expect(ProviderKind.vercelAI.reasoningDefault == nil)

  let nvidia = try #require(definitions.first { $0.id == "nvidia" })
  #expect(nvidia.defaultBaseURL.absoluteString == "https://integrate.api.nvidia.com/v1")
  #expect(nvidia.apiFamily == .openAIChatCompletions)
  #expect(nvidia.behavior == .nvidia)
  #expect(nvidia.authentication == .bearer)
  #expect(nvidia.modelsPath == "/models")
  #expect(nvidia.chatCompletionsPath == "/chat/completions")
  #expect(nvidia.kind == .nvidia)
  #expect(ProviderKind.nvidia.supportsDiscovery)
  let nvFlash = try #require(nvidia.seedModels.first { $0.id == "deepseek-ai/deepseek-v4.1-flash" })
  #expect(nvFlash.contextWindow == 1_048_576)
  #expect(nvFlash.supportedParameters.contains("tools"))
  #expect(nvFlash.inputModalities.contains("image"))
  #expect(nvFlash.capabilityEvidence?.facts[.imageInput]?.support == .supported)
  let nvNemotron = try #require(
    nvidia.seedModels.first { $0.id == "nvidia/nemotron-3-ultra-550b-a55b" }
  )
  #expect(nvNemotron.contextWindow == 1_000_000)
  #expect(nvNemotron.supportedParameters.contains("tools"))
  #expect(!nvNemotron.inputModalities.contains("image"))
  let nvSuperVL = try #require(
    nvidia.seedModels.first { $0.id == "nvidia/nemotron-3.5-super-vl-120b-a12b" }
  )
  #expect(nvSuperVL.contextWindow == 1_048_576)
  #expect(nvSuperVL.inputModalities.contains("image"))
  #expect(
    nvidia.seedModels.map(\.id)
      == [
        "deepseek-ai/deepseek-v4.1-flash",
        "deepseek-ai/deepseek-v4-pro",
        "nvidia/nemotron-3.5-super-vl-120b-a12b",
        "nvidia/nemotron-3-ultra-550b-a55b",
        "qwen/qwen4-35b-a3b",
        "z-ai/glm-5.3-flash",
        "moonshotai/kimi-k3.1-pro",
      ]
  )
  let nvQwen = try #require(nvidia.seedModels.first { $0.id == "qwen/qwen4-35b-a3b" })
  #expect(nvQwen.contextWindow == 1_000_000)
  #expect(nvQwen.maxOutputTokens == 256_000)
  #expect(nvQwen.inputModalities.contains("image"))

  #expect(ProviderKind.catalog.contains(.nvidia))
  #expect(ProviderKind.nvidia.defaultProviderID == "nvidia")
  #expect(ProviderKind.nvidia.logo == .brand(assetName: "provider.nvidia"))
  #expect(ProviderKind.nvidia.reasoningDefault == nil)

  let ollama = try #require(definitions.first { $0.id == "ollama" })
  #expect(ollama.defaultBaseURL.absoluteString == "http://localhost:11434/v1")
  #expect(ollama.apiFamily == .openAIChatCompletions)
  #expect(ollama.behavior == .genericOpenAICompatible)
  #expect(ollama.authentication == .bearer)
  #expect(ollama.modelsPath == "/models")
  #expect(ollama.chatCompletionsPath == "/chat/completions")
  #expect(ollama.kind == .ollama)
  #expect(ollama.allowsLocalHTTP)
  #expect(!ollama.requiresCredential)
  #expect(ollama.seedModels.isEmpty)
  #expect(ProviderKind.localAndCustomCatalog == [.ollama, .lmStudio, .openAICompatible])
  #expect(ProviderKind.ollama.logo == .brand(assetName: "provider.ollama"))

  let lmStudio = try #require(definitions.first { $0.id == "lmstudio" })
  #expect(lmStudio.defaultBaseURL.absoluteString == "http://localhost:1234/v1")
  #expect(lmStudio.apiFamily == .openAIChatCompletions)
  #expect(lmStudio.behavior == .genericOpenAICompatible)
  #expect(lmStudio.authentication == .bearer)
  #expect(lmStudio.modelsPath == "/models")
  #expect(lmStudio.chatCompletionsPath == "/chat/completions")
  #expect(lmStudio.kind == .lmStudio)
  #expect(lmStudio.allowsLocalHTTP)
  #expect(!lmStudio.requiresCredential)
  #expect(lmStudio.seedModels.isEmpty)
  #expect(ProviderKind.lmStudio.logo == .brand(assetName: "provider.lmstudio"))

  let anthropic = try #require(definitions.first { $0.id == "anthropic" })
  #expect(anthropic.seedModels.first?.id == "claude-sonnet-5-6")
  let sonnet56 = try #require(anthropic.seedModels.first { $0.id == "claude-sonnet-5-6" })
  #expect(sonnet56.contextWindow == 1_000_000)
  #expect(sonnet56.maxOutputTokens == 128_000)
  #expect(sonnet56.supportedParameters.contains("temperature") == false)
  let sonnet = try #require(anthropic.seedModels.first { $0.id == "claude-sonnet-5-5" })
  #expect(sonnet.contextWindow == 1_000_000)
  #expect(sonnet.maxOutputTokens == 128_000)
  #expect(sonnet.supportedParameters.contains("temperature") == false)
  #expect(
    Set(anthropic.seedModels.map(\.id))
      == [
        "claude-sonnet-5-6", "claude-opus-5-6",
        "claude-sonnet-5-5", "claude-opus-5-5", "claude-haiku-5-5",
        "claude-fable-5-1", "claude-mythos-5-1", "claude-fable-5-2", "claude-mythos-5-2",
      ]
  )

  let gemini = try #require(definitions.first { $0.id == "gemini" })
  #expect(gemini.seedModels.first?.id == "gemini-helium")
  let helium = try #require(gemini.seedModels.first { $0.id == "gemini-helium" })
  #expect(helium.contextWindow == 1_048_576)
  #expect(helium.contextWindowKind == .combined)
  #expect(helium.maxOutputTokens == 65_536)
  #expect(helium.supportedParameters.contains("temperature") == false)
  let flash = try #require(gemini.seedModels.first { $0.id == "gemini-3.8-flash" })
  #expect(flash.contextWindow == 1_048_576)
  #expect(flash.contextWindowKind == .inputOnly)
  #expect(flash.maxOutputTokens == 65_536)
  #expect(flash.supportedParameters.contains("temperature") == false)
  #expect(
    gemini.seedModels.map(\.id)
      == [
        "gemini-helium", "gemini-4-hydrogen", "gemini-4-carbon", "gemini-4-neon",
        "gemini-3.8-flash",
      ]
  )
}

@Test func duplicateProviderIsRejected() throws {
  #expect(throws: ProviderError.self) {
    _ = try ProviderRegistry(definitions: [BuiltInProviders.deepSeek, BuiltInProviders.deepSeek])
  }
}

@Test func customProviderCannotReplaceBuiltInRegistryEntry() async throws {
  let registry = try ProviderRegistry.builtIn()
  let customXAI = try CustomProviderFactory.makeOpenAICompatible(
    id: "xai",
    displayName: "Custom xAI",
    baseURL: URL(string: "https://legacy-xai.example.test/v1")!
  )

  await #expect(throws: ProviderError.self) {
    try await registry.replace(customXAI)
  }

  let xAI = try await registry.definition(for: BuiltInProviders.xAIID)
  #expect(xAI.isBuiltIn)
  #expect(xAI.defaultBaseURL == BuiltInProviders.xAI.defaultBaseURL)
}

@Test func nonHTTPSProviderIsRejected() throws {
  let definition = ProviderDefinition(
    id: "unsafe",
    displayName: "Unsafe",
    behavior: .genericOpenAICompatible,
    defaultBaseURL: URL(string: "http://example.com")!
  )
  #expect(throws: ProviderError.self) {
    _ = try ProviderRegistry(definitions: [definition])
  }
}
