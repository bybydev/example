# Storyboard — Open-Weight vs Closed-Source AI Models

- **Target length:** **8–10 minutes** (~1,573 spoken words → **~9:02–9:49** finished runtime; calibration formula: `words / 180 * 60 + paragraphs * 0.7s + (chapters - 1) * 0.6s + 2.0s brandSting`; verified with `mycli remotion doctor --storyboard`)
- **Audience:** **Beginner developers & builders** — people starting to build AI apps who want a crystal-clear, jargon-light comparison of cloud APIs vs open weights, Hugging Face, Ollama, vLLM, and real cost/hardware trade-offs.
- **Format:** Head-to-head comparison featuring **real bundled brand logos** (`public/assets/logos/` via `<BrandLogo />` / `<BrandChip />`) and **real latest model badges** visually on screen while keeping spoken narration natural and evergreen around recognizable model families.
  - **Closed-Source Cast (Cyan):** `openai` (`GPT-6.2 Astra` / `Sol`), `claude` / `anthropic` (`Claude Fable 5.2` / `Opus 5.5` / `Sonnet 5.5`), `gemini` (`Gemini 4 Argon` / `Neon`)
  - **Open-Weight Cast (Emerald):** `deepseek` (`DeepSeek V4` / `R1`), `qwen` (`Qwen 3.8`), `meta` (`Llama 4`), `deepmind` (`Gemma 4`), `mistral` (`Mistral Large 3`)
  - **Builder Stack & Hardware:** `huggingface`, `ollama`, `vllm`, `nvidia`, `apple`, `aws` / `bedrock`, `gcp` / `vertexai`, `python`, `typescript`, `github`
- **Canvas & visual system (`src/theme/tokens.ts`, `src/ui/Stage.tsx`):** 1920×1080, 30 fps, full-canvas compact safe padding (`80px` X / `54px` Y → `1760×972px` live visual area), transient chapter badge (`0px` layout cost, fades out after `~2.5s`)
  - Background: `#131B2E` → `#0F172A` | Elevated surfaces: `#1C2842` / `#253456` | Subtle border: `rgba(255,255,255,0.14)`
  - **Semantic color coding (strictly consistent across every chapter):**
    - **Cyan (`#38BDF8`)** — Closed-Source / Cloud API path, frontier cloud models, simplicity
    - **Emerald (`#34D399`)** — Open-Weight / Local & Self-Hosted path, ownership, wins, hybrid payoff
    - **Amber (`#F59E0B`)** — Trade-offs, cost curves, hardware/RAM reality, licensing nuances
    - **Rose (`#FB7185`)** — Hard ceilings, data-leak risk, idle GPU burn, vendor lock-in / deprecation
  - Typography (`public/fonts/`, `src/theme/fonts.ts`): `Space Grotesk` (`display`), `Inter` (`sans`), `JetBrains Mono` (`mono`), `Caveat` (`handwritten`).
  - Audio (`src/lib/audio.tsx`): `VoiceoverTrack`, global `<BackgroundMusic />` (`volume={0.08}`), and typed `<Sfx />` cues (`public/sfx/*.mp3`, trimming long SFX like `typing-loop`, `riser-short`, `power-up`, `clock-tick`).
- **Anti-slide-deck rules:**
  - Vary visual archetypes across chapters: open-canvas split tension hero, 3-layer exploded anatomy SVG, license spectrum track, frontier benchmark radar/bars, Mixture-of-Experts active-node routing SVG, latency-path race, dual-axis cost crossover curve, memory-bar quantization shrinker, network firewall boundary SVG, LoRA adapter plug-in diagram, deprecation timeline fracture, code-vs-terminal split, interactive 4-node flowchart, and animated hybrid traffic router.
  - Use `<Card>` sparingly — lay bespoke SVGs, charts, bars, and brand logo clusters directly on `<Stage>`'s open backdrop with generous negative space.
  - Omit `<SectionTitle>` on busy diagram/split beats; use a crisp single-line title only on spacious thesis/summary beats.
  - Reveal primary framing elements near beat start in a calm/dimmed state (no empty-screen delays) and pass `{ keepAtEnd: true }` to `sceneWindow()` on each chapter's last paragraph.

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Focus | Target Words | Est. Time |
| --- | --- | --- | --- | ---: | ---: |
| 01 — Hook | `01-hook` | 1 | The Free-vs-Paid Paradox (tight < 60s before sting) | 95 | ~0:32 |
| *Brand sting* | — | — | Spokio 2.0s silent sting (`video.config.json`) | — | ~0:02 |
| 02 — The Recipe | `02-the-recipe` | 2–3 | Open-Source vs Open-Weight vs Closed-Source + licenses | 186 | ~1:03 |
| 03 — Intelligence & Speed | `03-intelligence-and-speed` | 4–6 | Frontier capabilities, MoE leap & local latency | 275 | ~1:34 |
| 04 — Cost & Hardware | `04-cost-and-hardware` | 7–9 | Pay-per-token APIs vs RAM/quantization & crossover curve | 270 | ~1:32 |
| 05 — Privacy & Control | `05-privacy-and-control` | 10–12 | Offline data perimeter, LoRA fine-tuning & vendor lock-in | 275 | ~1:34 |
| 06 — Ecosystem & Setup | `06-ecosystem-and-setup` | 13–14 | 5-line API call vs Hugging Face, Ollama & vLLM | 183 | ~1:02 |
| 07 — Decision Playbook | `07-decision-playbook` | 15–17 | 4-question flowchart, hybrid router & mental model | 264 | ~1:30 |
| 08 — Outro | `08-outro` | 18 | Recap + Spokio Studio CTA (`<OutroScene />`) | 80 | ~0:27 |
| **Total** | **8 chapters** | **18 paras** | **Beginner developer comparison (8–10 min target)** | **1,573** | **~9:02–9:49** |

---

## Chapter 01 — Hook (`01-hook`, paragraphs: 1)

**Goal:** Hook beginner developers immediately with the Free-vs-Paid Paradox using real brand logos and latest model badges, keeping total length tight (~32s, well under 60s) before the Spokio brand sting.

- **Paragraph 1 — The Free vs Paid Paradox *(Full-Canvas Split Hero Beat — No `SectionTitle`, `{ keepAtEnd: true }`, calm final state for brand sting wipe-in)*:**
  - **Voiceover:** *"Right now, you can head over to Hugging Face and download a frontier class AI model like DeepSeek or Qwen completely for free. No monthly fee, no credit card, and no API key required. Yet millions of developers still happily pay OpenAI, Anthropic, and Google every single day to call GPT, Claude, and Gemini over the cloud. Why pay for something when free weights are sitting right there? Understanding the real difference between open weight and closed source AI models will save you money, protect your data, and help you build much smarter apps."*
  - **Beat:** Open directly on a dramatic open-canvas split showdown: left side glows **Emerald** (`$0 DOWNLOAD` + Hugging Face hub feeding DeepSeek V4, Qwen 3.8, Llama 4, Gemma 4, Mistral Large 3 logos), right side glows **Cyan** (`PAID CLOUD API` + OpenAI GPT-6.2, Claude 5.5, Gemini 4 logos), separated by a glowing `VS` lightning divider and culminating in a crisp 3-pill takeaway bar (`Money · Privacy · Smarter Apps`). No transition whoosh/swish SFX at the end (brand sting owns the transition).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |        OPEN-WEIGHT (EMERALD)    |      CLOSED-SOURCE (CYAN)        |
    |          [🤗 Hugging Face]      |          [☁ Cloud APIs]          |
    |                                 |                                  |
    |   [DeepSeek] DeepSeek V4        |      [OpenAI]   GPT-6.2 Astra    |
    |   [Qwen]     Qwen 3.8           VS     [Claude]   Claude 5.5       |
    |   [Meta]     Llama 4            |      [Gemini]   Gemini 4 Argon   |
    |   [DeepMind] Gemma 4            |                                  |
    |                                 |                                  |
    |        [$0 FREE WEIGHTS]        |        [PAY PER TOKEN]           |
    |                                                                    |
    |      [ Save Money ]   [ Protect Data ]   [ Build Smarter Apps ]    |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Framing split and dimmed logo rows appear immediately at beat start; on `"download"` → `pop-in` SFX + Emerald glow & free badge on left open-weight logos; on `"OpenAI"` → `magnetic-snap` SFX + Cyan glow & `VS` pulse on right closed-source logos; on `"difference"` → `marker-draw` SFX + handwritten `Caveat` arrow (`Why pay?`) bridging both sides; on `"smarter"` → `chime-positive` SFX + reveal the 3 bottom takeaway pills cleanly (held steady for brand sting wipe-in).

> **Brand sting** — after `01-hook` · 2.0s · silent (no voiceover) · configured in `video.config.json → brandSting`

---

## Chapter 02 — The Recipe (`02-the-recipe`, paragraphs: 2–3)

**Goal:** Demystify the single biggest point of confusion for beginners — why "open-weight" is not the same as "open-source," and how licensing differs from closed API terms.

- **Paragraph 2 — The 3-Layer AI Model Anatomy *(Full-Canvas Exploded Architecture Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"First, let us clear up the biggest naming trap in AI today. People casually call models like Llama or DeepSeek open source, but most of them are actually open weight. Think of an AI model like a complex dish with three distinct parts. You have the training code, the massive dataset of raw ingredients, and the final learned weights inside the neural network. Closed source labs lock all three behind a private wall. Open weight releases give you those finished weights to download and run, while still keeping their original training data secret."*
  - **Beat:** No transition SFX at start (plays under brand sting wipe-out). Show an open-canvas 3-row horizontal matrix comparing **Closed-Source (Cyan)**, **Open-Weight (Emerald)**, and **True Open-Source (Amber accent)** across three exploded SVG layers: `1. Training Code`, `2. Training Dataset`, `3. Model Weights (Brain)`. Locks snap onto the private layers while an open download icon lights up on Open-Weight's Weights row.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |   LAYER                CLOSED-SOURCE   OPEN-WEIGHT    TRUE OPEN    |
    |                        [OpenAI/Claude] [DeepSeek/Llama]            |
    |  ----------------------------------------------------------------  |
    |  [<>] Training Code        [🔒]            [🔒 / ~]       [🔓]     |
    |                                                                    |
    |  [🗄] Training Dataset     [🔒]            [🔒]           [🔓]     |
    |                                                                    |
    |  [🧠] Learned Weights      [🔒]         ==> [⬇ OPEN] <==  [🔓]     |
    |                                         "This is what you get!"    |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Matrix skeleton enters cleanly; on `"trap"` → `glitch-short` SFX + strikethrough `Open-Source` → `Open-Weight` callout; on `"code"` → `pop-in` SFX + highlight Layer 1; on `"dataset"` → `pop-in` SFX + highlight Layer 2; on `"network"` → `data-blip` SFX + neural-node pulse on Layer 3; on `"wall"` → `thud-low` SFX + 3 Rose/Cyan locks shut on Closed-Source; on `"download"` → `success-ding` SFX + Emerald download glow on Open-Weight weights; on `"secret"` → `click-subtle` SFX + subtle lock shimmer on Open-Weight dataset row.

- **Paragraph 3 — Licenses & Rules Spectrum *(Spacious Comparison Beat — Single-Line Title Only, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"And open weight does not always mean zero rules. Before you ship a project, always glance at the model license. Families like Qwen, Gemma, and Mistral offer major releases under permissive Apache licensing, which lets you modify and sell products freely. Others, like Meta Llama, use a custom community license that adds extra rules once a business reaches massive scale. Closed source models skip downloading altogether. Instead, you agree to a provider's terms of service and simply rent intelligence one request at a time from their cloud."*
  - **Beat:** Single-line title `"Open-Weight Does Not Mean Zero Rules"` above an airy 3-stop horizontal spectrum bar directly on the canvas (no heavy outer box): **Permissive (`Apache 2.0 / MIT`)** on the left (Emerald — Qwen 3.8, Gemma 4, Mistral Large 3, DeepSeek R1/V4 chips), **Custom Community (`Llama License`)** in the center (Amber — Meta Llama 4 chip with scale-threshold note), and **Cloud Terms of Service (`Rent per Request`)** on the right (Cyan — OpenAI, Anthropic, Gemini chips).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |              Open-Weight Does Not Mean Zero Rules                  |
    |                                                                    |
    |   (EMERALD)                  (AMBER)                  (CYAN)       |
    |   PERMISSIVE             COMMUNITY TERMS           CLOUD API ToS   |
    |   Apache 2.0 / MIT       Custom Scale Rules        Rent per Call   |
    |   ●─────────────────────────────●─────────────────────────●        |
    |                                                                    |
    |   [Qwen]    Qwen 3.8      [Meta] Llama 4         [OpenAI] GPT-6.2  |
    |   [DeepMind] Gemma 4      "Check MAU / brand     [Claude] 5.5      |
    |   [Mistral] Large 3        terms at scale"       [Gemini] 4        |
    |   [DeepSeek] V4 / R1                                               |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Spectrum line and 3 stops reveal early; on `"Apache"` → `pop-in` SFX + Emerald cluster lights up; on `"community"` → `toggle-on` SFX + Amber middle node highlights Meta Llama 4; on `"skip"` → `swish` SFX + sweep pointer to right; on `"rent"` → `cash-chime` SFX + Cyan cloud API cards pulse with tiny animated token request packets.

---

## Chapter 03 — Intelligence & Speed (`03-intelligence-and-speed`, paragraphs: 4–6)

**Goal:** Show beginners how the capability race really looks today: closed flagships still lead the hardest frontier tasks, open-weight MoE models closed the gap dramatically, and compact local models win on predictable low-latency jobs.

- **Paragraph 4 — The Closed Frontier Crown *(Full-Canvas Capability Arena Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Now let us compare both sides directly where developers look first, raw intelligence. Closed source flagships from OpenAI, Anthropic, and Google still hold the crown on the hardest frontier work. Think multi hour coding agents, deep scientific reasoning, and tough computer use tasks where one small mistake derails everything. Because these labs spend billions on giant data centers and custom reinforcement learning, models like GPT, Claude, and Gemini keep pushing the ceiling upward. When you need maximum accuracy with zero tinkering, closed models remain hard to beat."*
  - **Beat:** Full-canvas open visualization: a rising frontier ceiling curve on the left/center with three large official logo medallions (`OpenAI GPT-6.2 Astra`, `Claude Fable 5.2 / Opus 5.5`, `Gemini 4 Argon`) pinned near the peak, paired on the right with 3 crisp capability meter tracks (`Long-Horizon Coding`, `Deep Reasoning`, `Autonomous Computer Use`) animated upward with Cyan progress fills.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |   FRONTIER CAPABILITY CEILING         WHERE CLOSED MODELS LEAD     |
    |                                                                    |
    |   High |           ★ [OpenAI] GPT-6.2 Astra                        |
    |        |        ★ [Claude] Fable 5.2   Long-Horizon Coding [█████] |
    |        |      ★ [Gemini] 4 Argon                                   |
    |        |    ╱                          Deep Reasoning      [█████] |
    |        |  ╱   Closed Frontier                                      |
    |   Low  |╱_____________________         Computer Use Agents [█████] |
    |                                                                    |
    |        "Zero tinkering · Maximum frontier reliability"             |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Chart axes and dimmed tracks visible immediately; on `"crown"` → `chime-positive` SFX + 3 flagship logo medallions glow near peak; on `"coding"` → `scale-up` SFX + 3 capability bars fill smoothly; on `"billions"` → `data-blip` SFX + subtle cluster badge (`100k+ GPU Clusters · Custom RL`); on `"ceiling"` → `riser-short` SFX (trimmed to 1.8s, low volume) + upper ceiling line nudges higher; on `"tinkering"` → `success-ding` SFX + handwritten annotation (`Zero setup · Highest ceiling`).

- **Paragraph 5 — The Open-Weight Leap & Mixture of Experts *(Full-Canvas Bespoke MoE SVG Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Here is the plot twist though. The gap between closed and open weight has shrunk dramatically. Modern open releases like DeepSeek, Qwen, and Llama now deliver reasoning and coding quality that rivals frontier systems from just months earlier. A big secret behind this leap is Mixture of Experts architecture. Instead of firing all of its parameters on each word, the model wakes up only a tiny slice of specialized experts for each prompt. That means you get flagship grade intelligence without needing a supercomputer just to generate one sentence."*
  - **Beat:** Two-part open canvas: top strip shows the closing capability gap (`Closed Frontier` Cyan bar vs rapidly catching `DeepSeek V4 · Qwen 3.8 · Llama 4` Emerald bar with real logos); main center-bottom owns a crisp custom SVG diagram of **Mixture of Experts (MoE)**: an incoming prompt token enters a central Router node and lights up only **2 of 8** expert blocks in Emerald (e.g., `Code Expert`, `Logic Expert`) while the other 6 stay calmly dimmed, displaying `Active params ≪ Total params`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Closed Frontier  [OpenAI/Claude/Gemini]  ████████████████████ 98% |
    |  Open-Weight      [DeepSeek V4 / Qwen 3.8]██████████████████░░ 93% |
    |  ----------------------------------------------------------------  |
    |                       MIXTURE OF EXPERTS (MoE)                     |
    |                                                                    |
    |   [Prompt] ──> (Router) ═══> [Expert 1: Dim]   [Expert 5: Dim]     |
    |                    ║    ═══> [Expert 2: LIVE]  [Expert 6: Dim]     |
    |                    ╚═══════> [Expert 3: Dim]   [Expert 7: LIVE]    |
    |                              [Expert 4: Dim]   [Expert 8: Dim]     |
    |                        "Only a small slice activates per token"    |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Top gap bars and 8 dim expert nodes appear immediately; on `"twist"` → `swish` SFX + `GAP CLOSING` pill; on `"shrunk"` → `scale-up` SFX + Emerald bar surges close to Cyan bar; on `"Mixture"` → `magnetic-snap` SFX + Router node activates; on `"slice"` → `data-blip` SFX + animated Emerald `SvgPacket` shoots from Prompt → Router → only 2 lit Expert blocks; on `"supercomputer"` → `chime-positive` SFX + handwritten note (`Big brain · Small active compute`).

- **Paragraph 6 — Cloud Throughput vs Local Latency *(Full-Canvas Dual-Track Race Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Speed tells an equally interesting story. Closed APIs stream tokens fast because providers spread your prompt across massive clusters, yet every single message still travels over the internet and waits in a shared queue. Compact open models like Gemma or smaller Qwen variants can run directly on a modern laptop with near instant startup and predictable speed. Even better, smaller open models are often tuned for one focused job, like extracting structured data or routing support tickets, where a nimble local model easily outruns a giant cloud brain."*
  - **Beat:** Open-canvas horizontal race diagram with 2 clean lanes:
    - **Top Lane (Cyan — Cloud API):** `[Your App]` → long network hop across `🌐 Internet + Queue` → `[Cloud Cluster]` → fast stream back.
    - **Bottom Lane (Emerald — Local Open-Weight):** `[Your App]` → ultra-short local wire → `[Apple Silicon / Laptop · Gemma 4 / Qwen 3.8 Small]` → instant response + task chips (`JSON Extraction`, `Ticket Routing`).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  CLOUD API PATH (CYAN)                                             |
    |  [App] ──> (🌐 Internet) ──> [Queue] ──> [Cloud Cluster] ──> Out   |
    |                                                                    |
    |  LOCAL OPEN-WEIGHT PATH (EMERALD)                                  |
    |  [App] ──> [Apple / Laptop · DeepMind Gemma 4 / Qwen] ──> Instant! |
    |                                                                    |
    |             [Extract JSON]   [Classify & Route Tickets]            |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Both lanes enter calmly; on `"internet"` → `data-blip` SFX + Cyan packet travels long cloud hop; on `"queue"` → `clock-tick` SFX (trimmed to 1.4s, quiet) + brief amber queue spinner on cloud lane; on `"laptop"` → `pop-in` SFX + Apple + Gemma 4 / Qwen chips glow on bottom lane with instant green packet completion; on `"focused"` → `click-subtle` SFX + task chips appear; on `"outruns"` → `success-ding` SFX + `LOCAL WINS LATENCY` badge.

---

## Chapter 04 — Cost & Hardware (`04-cost-and-hardware`, paragraphs: 7–9)

**Goal:** Give beginners an honest financial & hardware breakdown: why APIs win early, what RAM/VRAM & quantization mean for running models, and the crossover curve where self-hosting pays off.

- **Paragraph 7 — The Zero-Upfront Magic of APIs *(Spacious Comparison Beat — Single-Line Title Only)*:**
  - **Voiceover:** *"Next up is the factor that surprises beginners the most, true cost. Closed models are famously easy to start because you pay purely for what you use. Testing an idea with GPT, Claude, or Gemini might cost only pennies a day in API tokens, with zero upfront hardware investment. No graphics cards to buy, no servers to patch, and no power bills to monitor. For prototypes, weekend side projects, and early apps with light traffic, paying a few dollars per million tokens is almost impossible to beat."*
  - **Beat:** Single-line title `"Pay-Per-Token: Zero Upfront Friction"`. Left side shows a clean live token-meter counter (`$0.00 Upfront` + API pricing pill with OpenAI/Claude/Gemini logos); right side shows 3 crossed-out hardware headaches fading away cleanly (`No $3,000+ GPUs`, `No Server Patching`, `No 24/7 Power Bill`) + `Best for: Prototypes & Early Apps` Emerald badge.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |               Pay-Per-Token: Zero Upfront Friction                 |
    |                                                                    |
    |   +---------------------------+      WHAT YOU SKIP (DAY 1)         |
    |   |  [OpenAI] [Claude] [Gem]  |      ✕  Buying Expensive GPUs      |
    |   |       $0 UPFRONT          |      ✕  Managing Linux Servers     |
    |   |   Pay per 1M API tokens   |      ✕  Paying 24/7 Power Bills    |
    |   |   [██░░░░░░░░] ~$0.15/day |                                    |
    |   +---------------------------+      ✓  Prototypes & Side Projects |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Framing layout appears immediately; on `"surprises"` → `pop-in` SFX + `$0 UPFRONT` highlight; on `"pennies"` → `cash-chime` SFX + token counter ticks gently; on `"graphics"` → `click-subtle` SFX + strikethroughs cascade across the 3 skipped headaches; on `"prototypes"` → `success-ding` SFX + bottom green takeaway chip illuminates.

- **Paragraph 8 — Hardware Reality, Memory & Quantization *(Full-Canvas Memory-Bar SVG Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Open weight models flip that math completely. The download itself is free, but running the weights requires real compute. Think of memory like the desk space needed to hold a giant textbook open. Small models fit comfortably inside a laptop with sixteen or thirty two gigabytes of unified memory, especially after quantization shrinks each weight to take less room. Large frontier open models, however, demand expensive dedicated GPUs or rented cloud servers. If your server sits idle overnight, you still pay for the hardware every single hour."*
  - **Beat:** Open-canvas 3-tier hardware-memory visualization (no heavy outer cards):
    - **Top Tier (Emerald):** `[Apple Logo] Laptop · 16–32 GB Unified RAM` — shows a visual memory block shrinking smoothly via **Quantization (`FP16 → 4-bit`)** so `Gemma 4 12B` / `Qwen 3.8 Small` slots right in!
    - **Bottom Tier (Amber → Rose):** `[NVIDIA Logo] Dedicated GPU Cluster / Cloud VM` — shows `DeepSeek V4 / Llama 4 Large` requiring multi-GPU VRAM + an overnight ticking cost meter (`$ / hr even at 0% traffic`).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  FREE WEIGHTS ≠ FREE COMPUTE                                       |
    |                                                                    |
    |  [Apple] LAPTOP (16–32 GB RAM)                                     |
    |  [ FP16: 24 GB ████████████████ ] ──Quantize 4-bit──> [ 6 GB ████ ]|
    |  Fits: [DeepMind] Gemma 4 · [Qwen] Small · [Mistral] Small         |
    |                                                                    |
    |  [NVIDIA] DEDICATED GPU SERVER (80 GB+ VRAM)                       |
    |  Hosts: [DeepSeek] V4 · [Meta] Llama 4 Large                       |
    |  3:00 AM · 0 Users · Meter still running: [$$$$ / hr]  (ROSE WARN) |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Two hardware tiers enter calmly; on `"flip"` → `swish` SFX + `FREE WEIGHTS ≠ FREE COMPUTE` callout; on `"desk"` → `pop-in` SFX + memory bar outlines illuminate; on `"quantization"` → `scale-down` SFX + animated bar compresses from `FP16` down to `4-bit` in Emerald and snaps cleanly into the Laptop RAM slot; on `"dedicated"` → `thud-low` SFX + NVIDIA multi-GPU rack lights up in Amber; on `"idle"` → `error-buzz` SFX + Rose overnight clock & `$ / hr` warning pulses.

- **Paragraph 9 — The Cost Crossover Curve *(Full-Canvas SVG Line Chart Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"So when does open weight actually become cheaper? It comes down to volume and utilization. Picture a crossover graph where your app starts small and grows to millions of daily requests. With closed APIs, your bill climbs steadily with every token you send, and heavy reasoning features multiply that cost fast. Once your traffic stays consistently high, hosting an open model like DeepSeek, Qwen, or Mistral on dedicated GPUs flattens your cost curve dramatically. Low traffic favors closed APIs, while steady high volume unlocks massive open weight savings."*
  - **Beat:** Clean full-canvas animated SVG graph on `<Stage>`'s dark grid backdrop:
    - X-axis: `Daily Request Volume (Low → Millions)` | Y-axis: `Monthly Cost ($)`
    - **Cyan line (Closed API):** Starts at `$0`, climbs steeply upward (`Reasoning tokens = 3x slope`).
    - **Emerald line (Self-Hosted Open-Weight):** Starts higher (fixed GPU baseline), stays flat as volume explodes, crossing beneath Cyan at a glowing **Amber Crossover Point** (`Break-Even Zone`).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Monthly $                                      ╱ Closed API (Cyan)|
    |     ^                                         ╱   [OpenAI/Claude]  |
    |     |                                       ╱                      |
    |     |                       ★ CROSSOVER   ╱                        |
    |     |  --------------------------------●══════════ Open-Weight     |
    |     |  Fixed GPU Base                ╱             [DeepSeek/Qwen] |
    |     |                              ╱               (Emerald)       |
    |     +────────────────────────────┴──────────────────────> Requests |
    |          [ API Wins Early ]          [ Open-Weight Wins at Scale ] |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Axes and faint grid appear at beat start; on `"crossover"` → `slide` SFX + reveal axes labels; on `"climbs"` → `scale-up` SFX + Cyan API line draws upward via `SvgPathDraw`; on `"multiply"` → `thud-low` SFX + steep upper reasoning dashed branch flashes Amber; on `"flattens"` → `magnetic-snap` SFX + Emerald flat curve draws across and sparks the Amber crossover dot; on `"savings"` → `chime-positive` SFX + Emerald shaded savings wedge fills between the two lines.

---

## Chapter 05 — Privacy & Control (`05-privacy-and-control`, paragraphs: 10–12)

**Goal:** Show the three ownership superpowers of open-weight models — hard offline data boundaries, deep customization/fine-tuning, and immunity to silent provider changes or deprecations.

- **Paragraph 10 — The Data Perimeter Divide *(Full-Canvas Network Firewall SVG Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Beyond price, the sharpest divide between these two worlds is privacy and control. Whenever you call a closed API, your prompt leaves your machine and travels to someone else's cloud. Top providers offer strong enterprise agreements promising not to train on API data, which works well for most startups. Still, if you build software for hospitals, banks, legal teams, or air gapped internal tools, sending sensitive records outside your own network can be a dealbreaker. With open weights, every single token can stay completely offline inside your perimeter."*
  - **Beat:** Full-canvas split architectural diagram with a vertical dashed **Security Perimeter / Firewall**:
    - **Top/Left Flow (Cyan → Amber):** `[Your App]` → packet crosses outside the perimeter → `[External Cloud API]` (badge: `Zero-Data-Retention Enterprise Agreements OK for most apps`, warning badge for regulated industries).
    - **Bottom/Right Flow (Emerald Shield):** A glowing Emerald shield perimeter encloses `[Your App]` ↔ `[Local / Private VPC Open-Weight Model]` with `0 BYTES LEAVE NETWORK` + `OFFLINE CAPABLE` chips and icons for Healthcare, Finance, Legal.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  YOUR PRIVATE NETWORK        ¦        EXTERNAL CLOUD               |
    |                              ¦                                     |
    |  [App] ═════ prompt ═════════╬═══> [☁ Closed API Servers]          |
    |                              ¦     (Zero-training ToS available)   |
    |  - - - - - - - - - - - - - - ¦                                     |
    |  ┌─────────────────────────┐ ¦                                     |
    |  │ 🛡️ ZERO EXTERNAL TRAFFIC │ ¦     [🏥 Health] [🏦 Bank] [⚖️ Legal] |
    |  │ [App] <──> [Open Model] │ ¦     "Stays 100% inside your walls"  |
    |  └─────────────────────────┘ ¦                                     |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Perimeter divider and both zones visible early; on `"divide"` → `slide` SFX + vertical firewall draws cleanly; on `"leaves"` → `data-blip` SFX + Cyan packet crosses firewall to external cloud; on `"hospitals"` → `pop-in` SFX + 3 regulated-sector badges appear; on `"offline"` → `power-up` SFX (trimmed to 1.8s, quiet) + Emerald shield perimeter snaps closed around local loop; on `"perimeter"` → `success-ding` SFX + `0 BYTES EXTERNALLY SENT` pill glows.

- **Paragraph 11 — Customization & Fine-Tuning with LoRA *(Full-Canvas Modular Plug-In Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Ownership also unlocks deep customization that closed APIs rarely match. With a closed model, you mostly steer behavior through system prompts, tools, and limited hosted tuning. Because you hold the actual files of an open weight model, you can fine tune it on your own domain data using lightweight adapters like LoRA, adjust its safety filters for your specific use case, or distill a large model into a tiny specialist. You are no longer just a tenant following someone else's rules. You control the weights directly."*
  - **Beat:** Left side shows a sealed Cyan **Black Box** (`Closed Model`) with only small outer knobs (`System Prompt`, `Tool Schemas`). Right side opens up an Emerald **Base Open-Weight Model** (`Llama 4 / Qwen 3.8`) with modular plug-in chips snapping directly into it: `[+ LoRA Domain Adapter]`, `[Custom Guardrails]`, `[Distilled Tiny Specialist]`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |   CLOSED: STEER FROM OUTSIDE     |   OPEN-WEIGHT: MODIFY THE CORE  |
    |                                  |                                 |
    |   [System Prompt] ──> ┌───────┐  |   ┌─────────────────────────┐   |
    |                       │ BLACK │  |   │  BASE WEIGHTS (EMERALD) │   |
    |   [Tool Schemas]  ──> │  BOX  │  |   └──┬──────────┬────────┬──┘   |
    |                       └───────┘  |      │          │        │      |
    |     "Tenant on rented model"     |   [+LoRA]  [Guardrails] [Distill]|
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Both sides enter early; on `"customization"` → `pop-in` SFX + section contrast glows; on `"steer"` → `click-subtle` SFX + external prompt/tool arrows ping the Black Box; on `"adapters"` → `magnetic-snap` SFX + `[+ LoRA Domain Adapter]` clicks into Base Weights; on `"filters"` → `toggle-on` SFX + `[Custom Guardrails]` and `[Distilled Specialist]` lock in; on `"tenant"` → `chime-positive` SFX + highlight `Tenant vs Owner` bottom contrast.

- **Paragraph 12 — Vendor Lock-In & Model Deprecation *(Full-Canvas Timeline Fracture Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"There is one more hidden risk beginners overlook until it hurts, vendor lock in. Closed providers regularly update behavior behind the scenes, change pricing tiers, or retire older model versions completely. A prompt that worked flawlessly in January can suddenly behave differently six months later, forcing you to scramble and rewrite your workflow. When you pin an open weight checkpoint on your own infrastructure, that exact snapshot behaves identically today, tomorrow, and three years from now. Nobody can quietly deprecate a model sitting on your own drive."*
  - **Beat:** Two horizontal timelines stacked across the full canvas (`Jan → Jun → Year 3`):
    - **Top Timeline (Cyan → Rose fracture):** Shows a closed model endpoint shifting (`v1` → `Silent Update` → `Pricing Change` → `⚠ DEPRECATED`), with a cracked prompt check turning from green to Rose.
    - **Bottom Timeline (Emerald steady rail):** Shows a pinned open-weight checkpoint (`checkpoint-sha256` on your drive) passing identical green checkmarks across `Today`, `Month 6`, and `Year 3`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  CLOSED API TIMELINE                                               |
    |  [Jan ✓] ──> [Silent Drift !] ──> [Price Hike $] ──> [✕ RETIRED]   |
    |                                                                    |
    |  PINNED OPEN-WEIGHT CHECKPOINT (YOUR INFRA)                        |
    |  [Today ✓] ════════════> [Month 6 ✓] ════════════> [Year 3 ✓]      |
    |  sha256: pinned-weights · 100% reproducible · Zero deprecations    |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Both timelines draw lightly at beat start; on `"hurts"` → `thud-low` SFX + highlight `VENDOR LOCK-IN`; on `"retire"` → `error-buzz` SFX + Rose `✕ RETIRED` stamp hits top timeline; on `"scramble"` → `glitch-short` SFX + prompt drift warning flashes; on `"snapshot"` → `magnetic-snap` SFX + pinned checkpoint lock appears on bottom Emerald rail; on `"deprecate"` → `success-ding` SFX + all 3 Emerald checkmarks light up sequentially.

---

## Chapter 06 — Ecosystem & Setup (`06-ecosystem-and-setup`, paragraphs: 13–14)

**Goal:** Show beginners what the developer workflow actually looks like in code and terminal commands on both sides — making Hugging Face, Ollama, and vLLM immediately concrete.

- **Paragraph 13 — The 5-Line Cloud API Experience *(Full-Canvas Code + Features Split Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"Now let us compare how it actually feels to build with each side on day one. Closed source models win the simplicity contest by a mile. You create an account, grab an API key, paste five lines of Python or TypeScript, and your app is talking to GPT, Claude, or Gemini in under two minutes. Providers also bundle polished extras right out of the box, including built in web search, massive context windows, vision, and reliable tool calling, so beginners spend time shipping features instead of debugging infrastructure."*
  - **Beat:** Left half owns a crisp `<CodePanel>` (`app.ts` / `Python` & `TypeScript` chips) displaying a realistic 5-line SDK call (`client.responses.create({ model: "gpt-6.2-sol", input: "..." })`); right half fans out 4 clean bundled-feature pills (`Web Search`, `1M Context`, `Native Vision`, `Tool Calling`) connected to OpenAI, Claude, and Gemini logos, plus a stopwatch pill `< 2 min to first response`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  +----------------------------------+    BUNDLED OUT OF THE BOX    |
    |  | app.ts          [TS] [Python]    |    [OpenAI] [Claude] [Gemini]|
    |  | 1 import OpenAI from "openai";   |                              |
    |  | 2 const res = await ai.create({  |    ● Built-in Web Search     |
    |  | 3   model: "gpt-6.2-sol",        |    ● 1M Token Context        |
    |  | 4   input: "Summarize invoice"   |    ● Native Vision & Audio   |
    |  | 5 });                            |    ● Reliable Tool Calling   |
    |  +----------------------------------+                              |
    |        ⏱ < 2 MIN TO FIRST RESPONSE       "Ship features on Day 1"  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** CodePanel and feature column appear calmly; on `"simplicity"` → `pop-in` SFX + header badge; on `"paste"` → `typing-loop` SFX (trimmed to 1.6s, `volume={0.22}`) + 5 lines of code reveal line by line; on `"minutes"` → `success-ding` SFX + `< 2 MIN` stopwatch badge lights up; on `"extras"` → `click-subtle` SFX + 4 bundled capability pills cascade in; on `"debugging"` → `chime-positive` SFX + `Zero infra setup` highlight.

- **Paragraph 14 — The Modern Open-Weight Stack: Hugging Face → Ollama → vLLM *(Full-Canvas 3-Stage Pipeline Beat — No `SectionTitle`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"The open weight developer experience used to feel intimidating, but modern tooling has made it remarkably approachable. Everything starts on Hugging Face, which works like GitHub for AI models and datasets. To test a model locally on your laptop, tools like Ollama let you download and run Gemma, Qwen, or Llama with a single terminal command. When you are ready for real production traffic, serving engines like vLLM expose an OpenAI compatible endpoint on your own GPU server, meaning you can swap models without rewriting your entire app."*
  - **Beat:** Full-canvas 3-stage open progression connected by glowing Emerald `SvgLink` + `SvgPacket` pipes:
    1. **Discover (`[Hugging Face]` + `[GitHub]` analogy):** Browse weights (`Gemma 4`, `Qwen 3.8`, `DeepSeek V4`, `Llama 4`).
    2. **Local Laptop (`[Ollama]`):** Mini dark terminal showing `$ ollama run gemma4`.
    3. **Production Scale (`[vLLM]` + `[NVIDIA]` / `[AWS]` / `[GCP]`):** Shows `baseURL: "https://your-gpu/v1"` — drop-in OpenAI-compatible swap!
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  1. DISCOVER              2. RUN LOCALLY           3. PRODUCTION   |
    |  [🤗 Hugging Face]        [🦙 Ollama]              [⚡ vLLM]        |
    |  "GitHub for AI"   ───>   $ ollama run gemma4 ───> [NVIDIA / Cloud]|
    |                                                                    |
    |  [DeepSeek] [Qwen]        1 terminal command       Drop-in API:    |
    |  [Meta] [DeepMind]        Runs offline on Mac/PC   baseURL swap!   |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** 3 stage nodes appear calmly at beat start; on `"intimidating"` → `swish` SFX + stage 1 activates; on `"GitHub"` → `pop-in` SFX + Hugging Face + GitHub analogy badge glows; on `"Ollama"` → `magnetic-snap` SFX + pipe 1→2 fires packet; on `"terminal"` → `typing-loop` SFX (trimmed to 1.4s, `volume={0.22}`) + `$ ollama run gemma4` types out; on `"engines"` → `magnetic-snap` SFX + pipe 2→3 lights up vLLM + GPU cluster; on `"swap"` → `success-ding` SFX + `baseURL` drop-in highlight pulses.

---

## Chapter 07 — Decision Playbook (`07-decision-playbook`, paragraphs: 15–17)

**Goal:** Turn everything into an actionable beginner playbook: a visual 4-question decision flowchart, the industry-standard hybrid router pattern, and a clean one-glance final summary.

- **Paragraph 15 — The 4-Question Beginner Flowchart (Questions 1–3) *(Full-Canvas Interactive Flowchart Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"So as a beginner builder, which path should you actually pick? Let us walk through a simple four question checklist. First, are you still prototyping an idea and testing whether users even want it? Start with a closed API and move fast. Second, does your app touch strict private data that can never leave a local network? Choose an open weight model you can self host. Third, do you need the absolute highest frontier reasoning on complex tasks? Reach for a closed flagship like GPT, Claude, or Gemini."*
  - **Beat:** Open-canvas 4-row decision tree (rows 1–3 activate cleanly here, row 4 stays softly queued for P16): each row shows a concise question on the left branching right via a crisp `YES →` arrow to either a **Cyan Closed-API pill** (with OpenAI/Claude/Gemini marks) or an **Emerald Open-Weight pill** (with Ollama/vLLM/Qwen/DeepSeek marks).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Q1. Prototyping / validating fast?     ──YES──> [☁ Closed API]    |
    |                                                                    |
    |  Q2. Strict offline / private data?     ──YES──> [🔓 Open-Weight]  |
    |                                                                    |
    |  Q3. Peak frontier reasoning needed?    ──YES──> [☁ Closed Flagship]|
    |                                                                    |
    |  Q4. Millions of repetitive calls?      ·······> (queued for P16)  |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** All 4 question stems visible in calm state immediately; on `"checklist"` → `slide` SFX + subtle sweep down; on `"prototyping"` → `pop-in` SFX + Q1 lights up Cyan (`Closed API`); on `"strict"` → `magnetic-snap` SFX + Q2 lights up Emerald (`Open-Weight`); on `"highest"` → `chime-positive` SFX + Q3 lights up Cyan (`Closed Flagship` with GPT/Claude/Gemini logos).

- **Paragraph 16 — Question 4 & The Hybrid Router Secret *(Full-Canvas Traffic Router SVG Beat — No `SectionTitle`)*:**
  - **Voiceover:** *"And fourth, are you running millions of predictable, repetitive requests where API bills are eating your budget? That is the exact moment open weights start paying off. Here is the secret most experienced engineering teams eventually discover. This is rarely an all or nothing choice. The smartest production apps use a hybrid router. Easy, high volume tasks like tagging, summarizing, and local privacy filtering go to a fast open weight model, while only the toughest ten percent of prompts escalate to a frontier closed API."*
  - **Beat:** Briefly completes Q4 (`Millions of calls? → Open-Weight`) in a sleek top ribbon, then expands the center canvas into an animated **Hybrid Smart Router** diagram: incoming user prompts stream into a central `[Smart Router]` node that splits traffic **90% Emerald** (`Tagging · Summarizing · PII Filter` → `Gemma 4 / Qwen 3.8 / DeepSeek` via vLLM) and **10% Cyan** (`Hardest Reasoning & Agents` → `GPT-6.2 / Claude 5.5 / Gemini 4`).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Q4. Millions of repetitive calls?  ──YES──> [🔓 Self-Host Open]   |
    |  ----------------------------------------------------------------  |
    |                        THE HYBRID ROUTER                           |
    |                                                                    |
    |                         ╔═ 90% Easy/Private ═> [Open-Weight Pool]  |
    |   [App Prompts] ──> (Router)                   [Qwen / Gemma / DS] |
    |                         ╚═ 10% Hardest ══════> [Frontier Cloud API]|
    |                                                [GPT / Claude / Gem]|
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Top Q4 ribbon + router skeleton appear immediately; on `"budget"` → `cash-chime` SFX + Q4 snaps Emerald; on `"secret"` → `swish` SFX + Router hub illuminates; on `"router"` → `magnetic-snap` SFX + split pipes draw; on `"tagging"` → `data-blip` SFX + dense stream of Emerald packets flows along 90% branch; on `"escalate"` → `chime-positive` SFX + select glowing Cyan packet routes up/down the 10% frontier branch.

- **Paragraph 17 — The One-Glance Mental Model *(Spacious Side-by-Side Summary Beat — Single-Line Title Only, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"To lock this all in, remember the trade off in one clean mental model. Closed source models give you maximum frontier intelligence and instant convenience, in exchange for ongoing API costs and external dependency. Open weight models hand you ownership, offline privacy, deep customization, and lower cost at scale, in exchange for managing hardware and setup yourself. Neither side is universally better. Once you see both options as complementary tools in the same toolkit, you can build faster today and scale smarter tomorrow."*
  - **Beat:** Clean, airy side-by-side summary directly on `<Stage>` with single-line title `"Two Tools in the Same Builder Toolkit"`:
    - **Left Column (Cyan):** `Closed-Source` (`[OpenAI] [Claude] [Gemini]`) → `+ Peak Frontier IQ · + 2-Min Setup` | `− Per-Token Cost · − Vendor Lock-In`
    - **Right Column (Emerald):** `Open-Weight` (`[DeepSeek] [Qwen] [Meta] [DeepMind] [Mistral]`) → `+ Ownership & Privacy · + Scale Savings` | `− Hardware & Ops · − Setup Effort`
    - **Bottom Accent:** Glowing bridge pill `"Use Both Together → Build Fast, Scale Smart"`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |             Two Tools in the Same Builder Toolkit                  |
    |                                                                    |
    |   CLOSED-SOURCE (CYAN)            OPEN-WEIGHT (EMERALD)            |
    |   [OpenAI] [Claude] [Gemini]      [DS] [Qwen] [Meta] [Gem] [Mist]  |
    |   ✓ Maximum Frontier IQ           ✓ Full Ownership & Offline Data  |
    |   ✓ Instant 5-Line API Setup      ✓ Fine-Tuning & Scale Savings    |
    |   − Ongoing Token Bills           − Manage Hardware & Serving      |
    |   − External Dependency           − Extra Engineering Setup        |
    |                                                                    |
    |           [ Build Faster Today · Scale Smarter Tomorrow ]          |
    +--------------------------------------------------------------------+
    ```
  - **Motion & `cueFrame` cues:** Both summary halves appear early in calm contrast; on `"mental"` → `pop-in` SFX + subtle divider glow; on `"convenience"` → `click-subtle` SFX + Cyan pros/trade-offs highlight; on `"ownership"` → `click-subtle` SFX + Emerald pros/trade-offs highlight; on `"universally"` → `swish` SFX + both columns balance smoothly; on `"toolkit"` → `chime-positive` SFX + bottom unified bridge pill glows steady.

---

## Chapter 08 — Outro (`08-outro`, paragraphs: 18)

**Goal:** Close warmly with a beginner engagement question and the clean Spokio Studio CTA while leaving YouTube's right-hand end-screen card zone completely clear.

- **Paragraph 18 — Spokio Studio Outro *(Reusable `<OutroScene />`, `{ keepAtEnd: true }`)*:**
  - **Voiceover:** *"Now you know the real difference between open weight and closed source AI models, and how to pick the right one for your own build. Which side are you leaning toward for your current project, cloud APIs or running open models locally? Let me know in the comments below. If this breakdown helped you out, hit like, subscribe to Spokio Studio, and turn on notifications. Thanks so much for watching, and I will see you in the next one."*
  - **Beat:** `<OutroScene />` (`src/ui/OutroScene.tsx`) with Spokio Studio lockup + animated YouTube-style cursor clicking `Comment`, `Like`, `Subscribe → Subscribed` (with ringing bell) on the left, keeping the right-hand YouTube end-screen zone completely open and unobstructed.
  - **Motion & `cueFrame` cues:** On `"comments"` → `mouse-click` + `bubble-pop` SFX + comment prompt pulse (`Cloud APIs or Local Open Weights?`); on `"like"` → `mouse-click` + `pop-in` SFX + Like ripple; on `"subscribe"` → `mouse-click` + `success-ding` SFX + Subscribed state flip; on `"notifications"` → `chime-positive` SFX + bell wiggle; on `"next"` → warm brighten on handwritten `See you in the next one!`.
