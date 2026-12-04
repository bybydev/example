# Social Media Launch Kit — Open-Weight vs Closed-Source AI Models

Ready-to-paste social copy paired with the Remotion-rendered social stills and vertical Shorts defined in `content/social-assets.json` (rendered automatically by `.github/workflows/render.yml` into the GitHub pre-release).

> Replace `<YOUTUBE_URL>` with your published YouTube link before posting.

---

## Rendered Social Visual Assets (`content/social-assets.json`)

### Social Stills (`1920×1080` PNG)
| Composition ID | Release Asset Suffix | Best Used For |
| --- | --- | --- |
| `SocialStill01Showdown` | `social-01-showdown` | X / LinkedIn launch hero image |
| `SocialStill02ThreeLayers` | `social-02-three-layers` | X thread post #2 / LinkedIn carousel slide 2 |
| `SocialStill03CostCrossover` | `social-03-cost-crossover` | X thread post #3 / developer discussion bait |
| `SocialStill04HybridRouter` | `social-04-hybrid-router` | X thread post #4 / architecture share |
| `SocialStill05ToolkitSummary` | `social-05-toolkit-summary` | Carousel finale / bookmarkable cheat sheet |

### Vertical Shorts (`1080×1920` MP4 — YouTube Shorts / TikTok / Reels)
| Composition ID | Release Asset Suffix | Length | Hook |
| --- | --- | ---: | --- |
| `Short01OpenWeightMyth` | `social-short-01-open-weight-myth` | ~28s | Stop Calling It Open-Source AI |
| `Short02CostCrossover` | `social-short-02-cost-crossover` | ~30s | When Free AI Beats Paid APIs |
| `Short03HybridRouter` | `social-short-03-hybrid-router` | ~28s | The 90/10 AI Router Secret |

---

## X / Twitter

### Single Launch Post *(attach `social-01-showdown.png` or `social-05-toolkit-summary.png`; put link in Reply #1)*
```text
You can download DeepSeek, Qwen, Llama, and Gemma for $0 on Hugging Face.

So why do millions of devs still pay OpenAI, Anthropic, and Google every day?

I put together a beginner-friendly visual breakdown comparing Open-Weight vs Closed-Source AI across:
• What "open-weight" really means (code vs data vs weights)
• Frontier reasoning vs Mixture-of-Experts & local latency
• True hardware cost & the volume crossover curve
• Offline privacy, LoRA fine-tuning & vendor lock-in
• The 90/10 hybrid router pattern

Full video in the reply below 👇
```

**Reply #1:**
```text
Watch the full breakdown here: <YOUTUBE_URL>

Which stack are you building on right now — cloud APIs, local Ollama/vLLM, or hybrid?
```

### 5-Post Mini Thread *(attach matching PNGs)*
- **1/5 *(attach `social-01-showdown.png`)*:**
  `Free weights on Hugging Face vs paid APIs from OpenAI, Anthropic, and Google. Here is the 60-second cheat sheet every beginner AI builder needs before picking a model 🧵👇`
- **2/5 *(attach `social-02-three-layers.png`)*:**
  `First: most "open-source" AI is actually open-weight. You get the finished neural weights to download and run, while the training code and dataset usually stay private. And always check the license (Apache 2.0/MIT vs community scale terms).`
- **3/5 *(attach `social-03-cost-crossover.png`)*:**
  `Free weights ≠ free compute. For prototypes and light traffic, pay-per-token APIs cost pennies with $0 upfront hardware. Once traffic hits steady high volume, self-hosting flattens your cost curve dramatically.`
- **4/5 *(attach `social-04-hybrid-router.png`)*:**
  `The pro pattern isn't all-or-nothing. Smart production teams use a 90/10 hybrid router: fast open-weight models handle 90% of tagging, summarizing, and private filtering, while only the hardest 10% escalate to frontier cloud APIs.`
- **5/5 *(attach `social-05-toolkit-summary.png`)*:**
  `Save this cheat sheet for your next build. Full visual walkthrough (including Hugging Face → Ollama → vLLM setup) here: <YOUTUBE_URL>`

---

## LinkedIn *(attach `social-05-toolkit-summary.png` or carousel of all 5 PNGs)*

```text
One of the most common questions I hear from developers starting with AI:

"If DeepSeek, Qwen, Llama, and Gemma are free to download on Hugging Face, why are teams still paying for GPT, Claude, and Gemini APIs?"

The short answer: free weights do not mean free compute — and each side solves a completely different problem.

Here is the clean mental model I wish I had on day one:

1. Start with Closed APIs when you are validating an idea, need peak frontier reasoning, or want to ship in 5 lines of code with $0 upfront hardware.
2. Reach for Open-Weight models when sensitive data must stay offline inside your network, you need LoRA domain fine-tuning, you want zero vendor deprecation risk, or steady high volume makes token bills painful.
3. Combine both as you scale — route 90% of predictable tasks to fast open-weight models (via Ollama/vLLM) and escalate only the toughest 10% to frontier cloud APIs.

I put together a beginner-friendly visual comparison walking through the architecture, cost crossover curve, privacy perimeter, and developer workflow (Hugging Face → Ollama → vLLM).

Watch the full breakdown here: <YOUTUBE_URL>

What is your default stack for new AI projects right now — Cloud APIs, self-hosted open weights, or hybrid?

#AI #SoftwareEngineering #LLM #OpenWeightAI #DeveloperTools
```

---

## Short-Form Video Captions (YouTube Shorts / Reels / TikTok)

### Short 1 — `social-short-01-open-weight-myth.mp4`
- **Title:** Stop Calling It "Open-Source" AI (Open-Weight Explained)
- **Caption:** Most "open-source" AI models like Llama or DeepSeek are actually open-weight. Here is the 3-layer difference every beginner developer should know. Full visual guide on Spokio Studio: <YOUTUBE_URL>
- **Hashtags:** `#AI #OpenWeight #LLM #Coding #Developer`

### Short 2 — `social-short-02-cost-crossover.mp4`
- **Title:** When "Free" Open-Weight AI Actually Beats Paid APIs
- **Caption:** Downloading an open AI model is free, but GPUs are not. Here is the exact crossover point where self-hosting starts saving serious money over cloud APIs. Full breakdown: <YOUTUBE_URL>
- **Hashtags:** `#AI #OpenAI #DeepSeek #TechExplained #Programming`

### Short 3 — `social-short-03-hybrid-router.mp4`
- **Title:** The 90/10 AI Router Pattern Senior Engineers Use
- **Caption:** Open-weight vs closed APIs is rarely all-or-nothing. Route 90% of easy, private tasks to fast open models and escalate only the hardest 10% to frontier cloud APIs. Watch the full guide: <YOUTUBE_URL>
- **Hashtags:** `#AIEngineering #LLM #Ollama #vLLM #SoftwareEngineering`

---

## Reddit / Developer Communities *(e.g. `r/learnprogramming`, `r/webdev`, `r/LocalLLaMA`)*

**Title:** `A visual beginner guide to Open-Weight vs Closed-Source AI models (cost crossover, privacy perimeter, and the 90/10 hybrid router)`

```text
I noticed a lot of beginners getting tripped up by the "free on Hugging Face vs paid OpenAI/Claude/Gemini API" trade-off, so I put together a visual comparison covering the practical engineering differences:

- **Open-Source vs Open-Weight:** Why almost all major releases (Llama 4, Qwen 3.8, DeepSeek V4, Gemma 4, Mistral Large 3) ship the learned weights while keeping training data/code private, plus Apache 2.0 vs custom community licenses.
- **Cost & Hardware Reality:** Why pay-per-token APIs win for prototypes ($0 upfront, no idle GPU burn), how 4-bit quantization fits 12B-class models onto 16–32 GB laptops, and where the high-volume crossover curve flips toward self-hosting.
- **Privacy & Lock-In:** Hard offline network boundaries, LoRA fine-tuning, and avoiding silent endpoint drift or model deprecations.
- **Modern Dev Workflow:** 5-line cloud SDK vs Hugging Face → `ollama run` locally → OpenAI-compatible `vLLM` endpoints in production.
- **Decision Checklist + Hybrid Router:** A 4-question picker and how teams split 90% easy/private traffic to open weights while escalating the hardest 10% to frontier APIs.

If you prefer a visual walkthrough with animated diagrams, here's the full video: <YOUTUBE_URL>

Curious what everyone here recommends to beginners building their first AI app — start with APIs or jump straight into Ollama?
```

---

## YouTube Community Tab Poll & Rollout Cadence

### Community Poll
- **Question:** `For your current AI project, which model setup are you using?`
- **Options:**
  1. `Closed Cloud APIs (GPT / Claude / Gemini)`
  2. `Local Open-Weight (Ollama / LM Studio)`
  3. `Self-Hosted Open-Weight (vLLM / Cloud GPUs)`
  4. `Hybrid (Open-Weight + Cloud APIs together)`

### Suggested 72-Hour Launch Rollout
- **T+0h:** Publish YouTube video (`main.mp4`, `thumbnail.png`, `subtitles.srt`, metadata from `content/youtube-metadata.md`) + post pinned comment.
- **T+1h:** Post X single launch post (`social-01-showdown.png` + link in Reply #1) & LinkedIn post (`social-05-toolkit-summary.png`).
- **T+6h:** Publish YouTube Community Poll linking back to the video.
- **T+24h:** Publish **Short 1** (`social-short-01-open-weight-myth.mp4`) as a YouTube Short (linked as Related Video to the main video) + TikTok/Reels.
- **T+48h:** Publish **Short 2** (`social-short-02-cost-crossover.mp4`) + post the 5-part X mini-thread.
- **T+72h:** Publish **Short 3** (`social-short-03-hybrid-router.mp4`) + share discussion post in 1–2 relevant dev communities.
