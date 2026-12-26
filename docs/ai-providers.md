# AI Providers

Officially supported AI providers in BYOKchat across **iOS (`BYOKchat`)** and **macOS (`BYOKmac`)**, defined in [ProviderKind.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProviderKind.swift) and [BuiltInProviders.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BuiltInProviders.swift).

BYOKchat ships with **19 built-in providers** (**17 cloud** + **2 local servers**) plus **Custom OpenAI-Compatible** connections supporting both the Chat Completions and Responses APIs.

---

## Cloud Providers (17)

| Provider | ID | API Protocol | Auth | Default Base URL | Model Discovery |
| :--- | :--- | :--- | :--- | :--- | :---: |
| **Anthropic** | `anthropic` | Anthropic Messages (`/v1/messages`) | `x-api-key` header | `https://api.anthropic.com` | Yes (`/v1/models`) |
| **OpenAI** | `openai` | OpenAI Responses (`/responses`) | Bearer token | `https://api.openai.com/v1` | Yes (`/models`) |
| **xAI** | `xai` | OpenAI Responses (`/responses`) | Bearer token | `https://api.x.ai/v1` | Yes (`/models`) |
| **Gemini** | `gemini` | Gemini GenerateContent (`/models`) | `x-goog-api-key` header | `https://generativelanguage.googleapis.com/v1beta` | Yes (`/models`) |
| **Meta AI** | `meta` | OpenAI Chat Completions | Bearer token | `https://api.meta.ai/v1` | Yes (`/models`) |
| **DeepSeek** | `deepseek` | OpenAI Chat Completions | Bearer token | `https://api.deepseek.com` | Yes (`/models`) |
| **Z.ai** | `zai` | OpenAI Chat Completions | Bearer token | `https://api.z.ai/api/paas/v4` | Yes (`/models`) |
| **Moonshot AI** | `moonshot` | OpenAI Chat Completions | Bearer token | `https://api.moonshot.ai/v1` | Yes (`/models`) |
| **MiniMax** | `minimax` | OpenAI Chat Completions | Bearer token | `https://api.minimax.io/v1` | Yes (`/models`) |
| **Alibaba Qwen** | `qwen` | OpenAI Chat Completions | Bearer token | `https://dashscope-intl.aliyuncs.com/compatible-mode/v1` | No *(seed catalog)* |
| **Mistral AI** | `mistral` | OpenAI Chat Completions | Bearer token | `https://api.mistral.ai/v1` | Yes (`/models`) |
| **Groq** | `groq` | OpenAI Chat Completions | Bearer token | `https://api.groq.com/openai/v1` | Yes (`/models`) |
| **Together AI** | `together` | OpenAI Chat Completions | Bearer token | `https://api.together.ai/v1` | Yes (`/models`) |
| **Fireworks AI** | `fireworks` | OpenAI Chat Completions | Bearer token | `https://api.fireworks.ai/inference/v1` | Yes (`/models`) |
| **OpenRouter** | `openrouter` | OpenAI Chat Completions | Bearer token *(+ optional `X-Title` / `HTTP-Referer`)* | `https://openrouter.ai/api/v1` | Yes (`/models`) |
| **Vercel AI Gateway** | `vercel` | OpenAI Chat Completions | Bearer token | `https://ai-gateway.vercel.sh/v1` | Yes (`/models`) |
| **NVIDIA** | `nvidia` | OpenAI Chat Completions | Bearer token | `https://integrate.api.nvidia.com/v1` | Yes (`/models`) |

---

## Local Servers (2)

Both local server presets treat credentials as optional, allow cleartext `http://` on private/LAN hosts, and auto-append `/v1` when omitted from the base URL.

| Provider | ID | API Protocol | Auth | Default Base URL | Model Discovery |
| :--- | :--- | :--- | :--- | :--- | :---: |
| **Ollama** | `ollama` | OpenAI Chat Completions | Optional Bearer | `http://localhost:11434/v1` | Yes (`/models`) |
| **LM Studio** | `lmstudio` | OpenAI Chat Completions | Optional Bearer | `http://localhost:1234/v1` | Yes (`/models`) |

---

## Custom Providers

| Provider Kind | Supported Protocols | Auth | Endpoint & Paths |
| :--- | :--- | :--- | :--- |
| **OpenAI-Compatible** (`openAICompatible`) | OpenAI Chat Completions (`/chat/completions`) or OpenAI Responses (`/responses`) | User-configured (Bearer, custom header, or none; optional) | User-configured HTTPS or private/LAN HTTP URL, editable chat and optional models paths |
