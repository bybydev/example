# Storyboard — A2A Explained: How Independent AI Agents Collaborate

- **Target length:** **12–13 minutes** (~2,035 spoken words; quick calibration rule: **~175 words per finished minute** including clip/chapter padding and the 2.0s brand sting; verified with `mycli remotion doctor --storyboard`)
- **Audience:** AI engineers, backend developers, and technical builders who already know basic tool calling or MCP, wanting crisp mental models paired with concrete JSON, HTTP, and Python architecture diagrams.
- **Canvas & visual system (`src/theme/tokens.ts`, `src/ui/Stage.tsx`):** 1920×1080, 30 fps, full-canvas compact safe padding (`80px` X / `54px` Y → `1760×972px` live visual area).
  - Background: `#131B2E` (gradient to `#0F172A`) | Surface cards: `#1C2842` / `#253456` | Subtle border: `rgba(255,255,255,0.14)`
  - **Semantic color coding (consistent across every chapter):**
    - **Cyan (`#38BDF8`)** — A2A protocol, peer discovery, task delegation, primary architecture path
    - **Amber (`#F59E0B`)** — MCP / vertical tools, async waiting (`input-required`), trade-offs, latency pressure
    - **Emerald (`#34D399`)** — Completed artifacts, interoperability wins, Linux Foundation governance, security guardrails
    - **Rose (`#FB7185`)** — Brittle N×M glue code, failure/canceled states, prompt injection, production gotchas
  - Typography (`public/fonts/`, `src/theme/fonts.ts`): `Space Grotesk` (`display`) for titles & thumbnails, `Inter` (`sans`) for body & labels, `JetBrains Mono` (`mono`) for JSON payloads, endpoints, Python snippets, and counters, `Caveat` (`handwritten`) for margin annotations.
  - Audio (`src/lib/audio.tsx`): `VoiceoverTrack` (`public/voiceover/*.mp3`), global `<BackgroundMusic />` mounted once in `src/Video.tsx` (`public/music/bg-ambient.mp3`, `volume={0.08}`), and typed `<Sfx />` cues (`public/sfx/*.mp3`).
- **Motion-design & anti-slide-deck principles:**
  - Open-canvas diagrams directly on `<Stage>` with generous negative space; use `<Card>` selectively for contrast and grouping rather than boxing every element.
  - `<Stage>` transient chapter badge (`0px` layout cost, fades out after ~2.5s); never pin permanent header bars or legend strips.
  - Omit `<SectionTitle>` on busy diagram/code beats so illustrations own the full `1760×972px` live canvas; keep concise single-line titles only on spacious thesis, comparison, or checklist beats.
  - Reveal framing structure near beat start (dimmed/calm) and activate highlights, packets, meters, and status badges on exact `cueFrame()` spoken words.
  - Lay out closed loops as 4-node rectangle/diamond polygons so `SvgLink` straight lines never overlap.
  - Pass `{ keepAtEnd: true }` to `sceneWindow()` on the last paragraph of every chapter (and end `01-hook` on a calm, fully revealed frame for the brand sting wipe-in; no `whoosh`/`swish` SFX on the sting boundary).

---

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Focus | Target Words | Est. Time |
| --- | --- | --- | --- | ---: | ---: |
| 01 — Hook | `01-hook` | 1 | The MCP gap & A2A thesis (25–45s, < 60s) | ~88 | ~0:32 |
| *(Brand sting)* | — | — | *Spokio 2.0s silent transition wipe* | *0* | *0:02* |
| 02 — A2A vs. MCP | `02-a2a-vs-mcp` | 2–4 | Silo problem, vertical vs. horizontal, combined stack | ~250 | ~1:28 |
| 03 — The Agent Card | `03-agent-card` | 5–7 | Discovery path, JSON contract anatomy, registries & signing | ~235 | ~1:23 |
| 04 — Core Primitives | `04-core-primitives` | 8–10 | Stateful tasks, lifecycle state machine, messages/parts/artifacts | ~240 | ~1:25 |
| 05 — Async Communication | `05-communication` | 11–13 | JSON-RPC sync/poll, SSE streaming, push webhooks & gRPC | ~235 | ~1:23 |
| 06 — Build Your First Agent | `06-build-your-first` | 14–17 | 4-step Python `a2a-sdk` server & streaming client walkthrough | ~300 | ~1:46 |
| 07 — Ecosystem & Governance | `07-ecosystem` | 18–20 | Linux Foundation, cross-framework mesh, when to use A2A | ~245 | ~1:26 |
| 08 — Security & Gotchas | `08-security-limits` | 21–24 | Opaque boundaries, auth schemes, real-world failure modes & guardrails | ~325 | ~1:54 |
| 09 — Recap & Outro | `09-outro` | 25–26 | 4-pillar mental model recap + evergreen CTA | ~120 | ~0:43 |
| **Total** | **9 chapters** | **26 paras** | **Full engineering explainer + hands-on walkthrough** | **~2,038** | **~12:02–12:45** |

---

## Chapter 01 — Hook (`01-hook`, paragraphs: 1)

**Goal:** Land the opening paradox quickly (**~30–35 seconds, ~90 words, strictly under 60s**) before the Spokio brand sting: MCP solved connecting an agent to tools, yet independent agents across teams and frameworks remain trapped in silos. Introduce A2A as the missing horizontal standard.

- **Paragraph 1 — The Missing Half of the Agent Stack *(Spacious Thesis Beat — Keep at End)*:**
  - **Voiceover:** *"The Model Context Protocol gave language models a universal plug for databases, files, and developer tools. Yet the moment you try connecting two autonomous agents built by different teams, everything falls apart. Your planning agent cannot discover what a billing agent does, delegate a long job, or ask a clarifying question without brittle custom glue. That missing horizontal layer is why the Agent to Agent protocol exists. It turns isolated assistants into an open network of independent collaborators that work together across frameworks, vendors, and clouds."*
  - **Beat:** Open on a crisp visual showing an agent happily plugged downward into tools via MCP (amber), then hitting red brick walls horizontally against neighboring agents (rose). On `"Agent"`, break the walls with glowing cyan A2A bridges linking three distinct agents cleanly. Calm, fully revealed final state (`{ keepAtEnd: true }`) ready for the brand sting wipe-in.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |              MCP solved tools. What connects agents?               |
    |                                                                    |
    |    +--------------+         A2A         +--------------+           |
    |    |   Planner    | <=================> |   Billing    |           |
    |    |    Agent     |   [cyan bridge]     |    Agent     |           |
    |    +------+-------+                     +------+-------+           |
    |           | MCP                                | MCP               |
    |      [amber plug]                         [amber plug]             |
    |    (DB) (Files) (API)                    (Stripe) (ERP)            |
    |                                                                    |
    |         [ Caveat note: "Open horizontal collaboration" ]           |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Single-line `SectionTitle` (no subtitle). Open-canvas SVG topology with `<BrandChip name="mcp" tone="amber" />` on vertical links, glowing cyan horizontal `SvgLink` + `SvgPacket` beams, and a handwritten `Caveat` callout at bottom.
  - **Motion & `cueFrame` cues:**
    - `"universal"` → light up vertical amber MCP tool links (`magnetic-snap`, vol `0.30`).
    - `"apart"` → red isolation barriers drop between agents (`thud-low`, vol `0.32`).
    - `"horizontal"` → barriers dissolve; cyan A2A bridges draw across (`power-up`, `durationInFrames={45}`, vol `0.26`).
    - `"collaborators"` → animated cyan packets flow calmly between all three agents + handwritten `Caveat` note fades in (`chime-positive`, vol `0.28`).
  - **Sting boundary rule:** `{ keepAtEnd: true }`, **no** exit whoosh/swish SFX.

> **Brand sting** — after `01-hook` · 2.0s · silent (no voiceover) · configured in `video.config.json → brandSting`

---

## Chapter 02 — A2A vs. MCP: Vertical vs. Horizontal (`02-a2a-vs-mcp`, paragraphs: 2–4)

**Goal:** Show why custom multi-agent glue breaks down, establish the crystal-clear Vertical (MCP) vs. Horizontal (A2A) mental model, and demonstrate how both protocols operate together inside one production architecture.

- **Paragraph 2 — The Custom Glue Trap *(Full-Canvas Busy Diagram Beat — No SectionTitle)*:**
  - **Voiceover:** *"Picture a realistic enterprise hiring workflow. One team maintains a recruiting planner in Lang Graph, another runs a background screening agent in Crew, and a third manages calendar scheduling behind an internal service. Every time you wire these systems together by hand, you invent ad hoc webhook formats, fragile retry logic, and bespoke polling endpoints. Adding just a few more specialists turns clean architecture into a tangled web of custom connectors. Whenever one team updates a prompt or schema, downstream integrations silently shatter."*
  - **Beat:** Start with three calm agent islands on an open canvas (`LangGraph` planner, `CrewAI` screener, custom calendar agent). As custom integrations multiply into an N×M spiderweb of rose dashed lines, show a schema change breaking two links with red glitch sparks.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |   +----------------+                        +----------------+     |
    |   |  Planner Agent |====\   [rose tangled   | Screener Agent |     |
    |   |  (LangGraph)   |-----\   custom glue]   |    (CrewAI)    |     |
    |   +----------------+      \  X  /-------\   +----------------+     |
    |          |   \             \/  /         \       /                 |
    |          |    \-----------/\  /  X        \     /                  |
    |   +----------------+     /  \/             \---+-------------+     |
    |   | Calendar Agent |----/                   | HRIS / Billing |     |
    |   |  (Custom API)  |========================|     Agent      |     |
    |   +----------------+                        +----------------+     |
    |                                                                    |
    |      [Rose pill: N x M bespoke webhooks, retries, schemas]         |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Open-canvas 4-node polygon layout (no `<SectionTitle>`) using `<BrandLogo name="langgraph" />` and `lucide-react` icons (`Calendar`, `ShieldCheck`, `Users`). Tangled rose `SvgLink` connectors animate in, followed by error badges (`X`) pulsing on broken edges.
  - **Motion & `cueFrame` cues:**
    - `"workflow"` → three agent nodes illuminate cleanly (`pop-in`, vol `0.28`).
    - `"tangled"` → N×M rose spiderweb lines draw across all pairs (`data-blip`, vol `0.25`).
    - `"shatter"` → glitch spark on schema update + red failure icons (`glitch-short`, vol `0.30`).
  - **Sting entry rule:** Starts cleanly under sting wipe-out; **no** entry whoosh SFX.

- **Paragraph 3 — Vertical Tools vs. Horizontal Peers *(Spacious Comparison Beat)*:**
  - **Voiceover:** *"To understand where this open protocol fits, separate vertical and horizontal connections. The Model Context Protocol works vertically. It gives a single agent a clean standard for calling deterministic functions, querying databases, and reading local files. By contrast, Agent to Agent works horizontally. It connects autonomous peers that each keep their own memory, reasoning loops, and private toolkits. Instead of micro managing every function call, you hand a peer a high level goal and let it work."*
  - **Beat:** Clean split-axis geometric diagram on the open canvas. Left/vertical axis in Amber (`MCP — Agent ↔ Tools`, deterministic schemas, stateless calls). Right/horizontal axis in Cyan (`A2A — Agent ↔ Agent`, opaque reasoning, delegated goals).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |              Vertical Tools vs. Horizontal Peers                   |
    |                                                                    |
    |         MCP (Vertical)               A2A (Horizontal)              |
    |            [Agent]                                                 |
    |               |                 [Agent A] <=========> [Agent B]    |
    |         +-----+-----+            (opaque)  goal/task   (opaque)    |
    |         v     v     v                                              |
    |       [SQL] [API] [Doc]          - Private prompts & memory        |
    |      - Deterministic calls       - Multi-turn delegation           |
    |      - Structured schemas        - Async task lifecycle            |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Single-line `SectionTitle`, two spacious columns with generous negative space (minimal framing, bold typographic headers + SVG axis arrows).
  - **Motion & `cueFrame` cues:**
    - `"vertically"` → highlight left Amber MCP vertical tree (`slide`, vol `0.28`).
    - `"horizontally"` → draw right Cyan A2A horizontal bridge (`magnetic-snap`, vol `0.32`).
    - `"goal"` → cyan task envelope slides from Agent A to Agent B (`bubble-pop`, vol `0.28`).

- **Paragraph 4 — Better Together in One Stack *(Full-Canvas Busy Diagram Beat — No SectionTitle, Keep at End)*:**
  - **Voiceover:** *"These two standards never compete. In a real production system, they reinforce each other seamlessly. Imagine a customer request arriving at your front desk orchestrator. It speaks Agent to Agent horizontally to delegate invoice verification to a finance specialist. Inside its own private boundary, that specialist speaks the Model Context Protocol vertically to query your billing database and pull a signed receipt. Once finished, it hands a clean verified summary back across the wire without exposing a single internal tool."*
  - **Beat:** End-to-end layered architecture spanning the full canvas. Top row: User → Orchestrator → (Cyan A2A) → Finance Specialist. Bottom layer underneath Finance Specialist (inside a faint dashed boundary): (Amber MCP) → Billing Postgres DB + Receipt Storage. Show a request packet flowing right via A2A, dropping down via MCP, then returning a verified emerald artifact back left.
  - **Motion & `cueFrame` cues:**
    - `"orchestrator"` → user message enters Orchestrator node (`pop-in`, vol `0.28`).
    - `"delegate"` → cyan A2A packet travels horizontally to Finance Specialist (`data-blip`, vol `0.28`).
    - `"database"` → amber MCP packets drop down to `<BrandLogo name="postgres" />` and Receipt Store (`ping-radar`, `durationInFrames={36}`, vol `0.25`).
    - `"summary"` → emerald verified artifact glides back to Orchestrator (`success-ding`, vol `0.30`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 03 — Discovery: The Agent Card (`03-agent-card`, paragraphs: 5–7)

**Goal:** Explain how independent agents discover each other dynamically via the Agent Card (`/.well-known/agent-card.json`), dissect its concrete JSON contract, and cover discovery topologies plus cryptographic card signing.

- **Paragraph 5 — A Digital Passport at a Well-Known Path *(Full-Canvas Architecture Beat — No SectionTitle)*:**
  - **Voiceover:** *"Before two strangers can collaborate, they need an introduction. In the Agent to Agent protocol, every server publishes a small metadata document called an Agent Card. By convention, you host this file at a predictable well known address on your domain. Any client agent can fetch that location with a plain web request and immediately learn who the remote agent is, where its endpoints live, and what work it handles. Think of it like a machine readable passport built for automated software discovery."*
  - **Beat:** Open-canvas HTTP discovery handshake: Client Agent on the left fires `GET https://finance.corp/.well-known/agent-card.json` across a cyan arrow to Remote Agent on the right, which returns a glowing stylized "Agent Card" passport visual with name, URL, version, and skill tags.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                                                                    |
    |  +--------------+   GET /.well-known/agent-card.json   +--------+  |
    |  | Client Agent | -----------------------------------> | Remote |  |
    |  +--------------+ <----------------------------------- | Server |  |
    |                         200 OK  (JSON Card)            +--------+  |
    |                                                                    |
    |                 +--------------------------------+                 |
    |                 |  AGENT CARD  [verified badge]  |                 |
    |                 |  name: "Finance Verifier"      |                 |
    |                 |  url:  "https://finance.corp"  |                 |
    |                 |  skills: [invoice_audit, ...]  |                 |
    |                 +--------------------------------+                 |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Clean open-canvas sequence diagram on top + hero stylized passport card floating below. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"introduction"` → Client and Remote server nodes appear (`pop-in`, vol `0.28`).
    - `"address"` → `GET /.well-known/agent-card.json` packet shoots right (`data-blip`, vol `0.28`).
    - `"passport"` → stylized Agent Card flips/expands into center foreground (`camera-shutter`, vol `0.30`).

- **Paragraph 6 — Inside the JSON Contract *(Split Code + Annotation Beat — No SectionTitle)*:**
  - **Voiceover:** *"Open that file and the structure feels refreshingly familiar to any backend engineer. At the top you declare human readable identity, service address, and protocol version. Next come capabilities flags that announce whether the agent supports live streaming or asynchronous push notifications. Below that sits the skills array, describing concrete jobs alongside sample prompts and accepted input formats like plain text, binary files, or structured forms. Finally, security declarations specify which authentication tokens a caller must attach before sending real work."*
  - **Beat:** Full-canvas split: left 60% shows a crisp `CodePanel` with realistic `agent-card.json` syntax (`name`, `url`, `version`, `capabilities: { streaming, pushNotifications }`, `defaultInputModes`, `skills: [{ id, name, examples }]`, `securitySchemes`). Right 40% lights up four clean stacked callout annotations with SVG leader lines pointing to each highlighted JSON block as it is spoken.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  +-----------------------------------+   1. Identity & Endpoint    |
    |  | {                                 | <--- (name, url, version)   |
    |  |   "name": "Invoice Auditor",      |                             |
    |  |   "url": "https://api.corp/a2a",  |   2. Capabilities           |
    |  |   "capabilities": {               | <--- (streaming, push)      |
    |  |     "streaming": true,            |                             |
    |  |     "pushNotifications": true     |   3. Skills & Modalities    |
    |  |   },                              | <--- (text, file, JSON)     |
    |  |   "skills": [{ "id": "audit" }],  |                             |
    |  |   "securitySchemes": { ... }      |   4. Auth Requirements      |
    |  | }                                 | <--- (OAuth2 / API Key)     |
    |  +-----------------------------------+                             |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** `CodePanel` with active line-range glow + 4 lightweight borderless callouts on the open canvas with SVG pointer arrows.
  - **Motion & `cueFrame` cues:**
    - `"identity"` → highlight top JSON block + reveal Annotation 1 (`click-subtle`, vol `0.28`).
    - `"capabilities"` → shift highlight to `capabilities` + reveal Annotation 2 (`toggle-on`, `durationInFrames={30}`, vol `0.26`).
    - `"skills"` → shift highlight to `skills` array + reveal Annotation 3 (`marker-draw`, vol `0.28`).
    - `"tokens"` → shift highlight to `securitySchemes` + reveal Annotation 4 (`magnetic-snap`, vol `0.30`).

- **Paragraph 7 — Registries, Direct Links & Signed Cards *(Spacious 3-Column Archetype Beat — Keep at End)*:**
  - **Voiceover:** *"Teams discover these cards in three practical ways depending on their deployment footprint. Public web agents expose cards directly at their well known domain path. Large enterprises usually index internal cards inside a curated private registry so orchestrators can search approved specialists by skill tag. For high trust environments, the specification also supports cryptographically signed cards. A caller verifies the digital signature against a trusted key before routing sensitive tasks, preventing a spoofed endpoint from silently hijacking your workflow."*
  - **Beat:** Spacious 3-pillar layout directly on `<Stage>`: (1) Well-Known URL (cyan globe), (2) Enterprise Registry (amber catalog search), (3) Cryptographically Signed Card (emerald shield/seal). On `"hijacking"`, show a spoofed rose card rejected at the signature check.
  - **Visuals:** Concise single-line `SectionTitle`: `"Three Ways Agents Discover & Trust Cards"`. Three clean icon-led columns with minimal framing and a subtle signature-check graphic under column 3.
  - **Motion & `cueFrame` cues:**
    - `"domain"` → highlight Column 1 (`pop-in`, vol `0.28`).
    - `"registry"` → highlight Column 2 with search radar sweep (`ping-radar`, `durationInFrames={36}`, vol `0.25`).
    - `"signature"` → highlight Column 3 with emerald verification checkmark (`success-ding`, vol `0.30`).
    - `"hijacking"` → tiny rose spoofed card bounces off the emerald shield (`error-buzz`, vol `0.24`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 04 — Core Primitives: Tasks, Messages, Parts & Artifacts (`04-core-primitives`, paragraphs: 8–10)

**Goal:** Teach the core A2A data model clearly so engineers understand why A2A is centered on stateful Tasks rather than naive chat turns, how the Task state machine handles multi-turn `input-required` pauses, and how Messages, Parts, and Artifacts separate conversation from deliverables.

- **Paragraph 8 — Why Stateful Tasks Beat Raw Requests *(Split Timeline Comparison Beat — No SectionTitle)*:**
  - **Voiceover:** *"Once your client discovers a specialist, how do they actually exchange work? Classic web services assume every call finishes in milliseconds. Real autonomous agents break that assumption constantly. Researching a vendor, auditing fifty spreadsheets, or waiting on a human manager for approval can take minutes or even hours. That is why the central primitive in Agent to Agent is a stateful Task. Every job gets a durable task identifier alongside a shared conversation context key so work can pause, resume, and survive network drops cleanly."*
  - **Beat:** Full-canvas top-vs-bottom horizontal timeline comparison. Top lane (Rose): standard HTTP request bar stretching past `30s` and crashing with `504 Gateway Timeout`. Bottom lane (Cyan): A2A Task ID (`task_8f2a`) + `contextId` (`ctx_91`) smoothly persisting across minutes with checkpoints.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Classic RPC:  [==== 200ms ====]  ...  [======= 30s =======> 504!] |
    |                                                                    |
    |  A2A Task:     taskId: "task_8f2a"   |   contextId: "ctx_91"       |
    |  +-----------+    +-------------+    +------------+   +---------+  |
    |  | Submitted | -> |   Working   | -> |  Waiting   | ->|  Done   |  |
    |  +-----------+    +-------------+    +------------+   +---------+  |
    |                   (survives disconnects, resumes cleanly)          |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Open-canvas dual horizontal tracks, `MeterBar` timeout indicator on top, clean task badge pills below. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"milliseconds"` → classic fast RPC pulse (`tick-digital`, vol `0.30`).
    - `"hours"` → top bar stretches and hits `504 Timeout` (`clock-tick`, `durationInFrames={36}`, vol `0.22`, followed by `error-buzz`, vol `0.28`).
    - `"durable"` → bottom A2A Task strip illuminates with `taskId` and `contextId` chips (`chime-positive`, vol `0.28`).

- **Paragraph 9 — The Task State Machine *(Full-Canvas Polygon State Machine — No SectionTitle)*:**
  - **Voiceover:** *"Every task moves through an explicit lifecycle state machine so both sides stay synchronized. A new request starts as submitted, then transitions to working while the remote agent reasons and runs its tools. If something is ambiguous, the agent does not guess blindly. Instead, it pauses in an input required state and asks the caller for missing details, then resumes active execution once answered. Finally, every task settles into a clean terminal state, either completed, failed, or canceled by the client."*
  - **Beat:** Full-canvas open state machine built as a clean non-overlapping polygon! `submitted` (left) → `working` (top-center) ⇄ diamond/rectangle loop down to `input-required` (bottom-center, amber) and back up via separate non-overlapping forward/return arrows → right side splits cleanly to `completed` (emerald), `failed` (rose), and `canceled` (muted slate/rose).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                                                    +------------+  |
    |                                               /--> | completed  |  |
    |  +-----------+        +-------------+        /     +------------+  |
    |  | submitted | -----> |   working   | ------+----> |   failed   |  |
    |  +-----------+        +------+------+        \     +------------+  |
    |                         ^    |                \--> |  canceled  |  |
    |              (answer)   |    | (clarify)           +------------+  |
    |                         |    v                                     |
    |                       +------+--------+                            |
    |                       | input-required|  [amber multi-turn loop]   |
    |                       +---------------+                            |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Bespoke SVG state nodes + directional curved/offset `SvgLink` edges + traveling `SvgPacket` token that physically traverses `submitted → working → input-required → working → completed` on voice cues!
  - **Motion & `cueFrame` cues:**
    - `"submitted"` → `submitted` node glows cyan (`pop-in`, vol `0.28`).
    - `"working"` → packet travels to `working` node (`data-blip`, vol `0.28`).
    - `"ambiguous"` → packet drops down to amber `input-required` node (`bubble-pop`, vol `0.30`).
    - `"answered"` → packet loops cleanly back up to `working` (`magnetic-snap`, vol `0.28`).
    - `"completed"` → terminal states fan out on right, emerald `completed` lights up (`success-ding`, vol `0.32`).

- **Paragraph 10 — Messages, Parts & Artifacts *(Full-Canvas Data Anatomy Beat — No SectionTitle, Keep at End)*:**
  - **Voiceover:** *"Inside a task, data flows through three clean building blocks: messages, parts, and artifacts. Messages capture the ongoing dialogue between user and agent roles, carrying instructions, questions, and status replies. Each message is made of one or more typed parts, such as plain text, attached files, or structured data objects for rich forms and tables. When the specialist finishes producing a real deliverable like a report, chart, or compiled patch, it emits an immutable artifact so downstream systems can archive and reuse the result directly."*
  - **Beat:** Clean nested visual hierarchy on the open canvas: Left/Center shows a `Task` container holding `Messages[]` (`role: "user" | "agent"`), zooming into three crisp `Part` badges (`TextPart`, `FilePart`, `DataPart` with concrete micro-payloads). Right side separates the final output tray: `Artifacts[]` (immutable glowing emerald report/JSON deliverables) clearly distinguished from transient chat turns.
  - **Motion & `cueFrame` cues:**
    - `"dialogue"` → `Messages[]` dialogue stack lights up (`pop-in`, vol `0.28`).
    - `"typed"` → three typed `Part` tiles (`Text`, `File`, `Data/JSON`) fan out cleanly (`swish`, vol `0.28`).
    - `"deliverable"` → emerald `Artifact` card locks in on the right with immutable seal (`chime-positive`, vol `0.30`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 05 — Async Communication: JSON-RPC, SSE & Push (`05-communication`, paragraphs: 11–13)

**Goal:** Show how A2A rides on familiar web standards across three latency profiles (quick sync/poll, real-time SSE streaming, and long-running push webhooks), plus a concise nod to gRPC and protocol extensions.

- **Paragraph 11 — Synchronous Calls & Polling Over JSON-RPC *(Split Wire + Payload Beat — No SectionTitle)*:**
  - **Voiceover:** *"Under the hood, the protocol avoids exotic networking and builds directly on familiar web plumbing. For quick jobs that finish in a couple of seconds, a client posts a standard message send payload over secure web requests and receives the completed task or direct reply in one round trip. If the remote agent needs extra time, it immediately returns a working task handle. The client can later invoke a task lookup call using that identifier to inspect progress and collect finished artifacts."*
  - **Beat:** Full-canvas split: Left side shows a clean request/response wire diagram (`POST /a2a` `method: "message/send"` → `200 OK` Task/Message, plus optional `method: "tasks/get"` poll loop). Right side shows a crisp, concise JSON-RPC 2.0 request/response `CodePanel`.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  Client                  Server   |  {                             |
    |    | -- message/send -->   |      |    "jsonrpc": "2.0",           |
    |    | <-- working handle -- |      |    "method": "message/send",   |
    |    |                       |      |    "params": {                 |
    |    | -- tasks/get(id) -->  |      |      "message": {              |
    |    | <-- completed -----   |      |        "role": "user",         |
    |                                   |        "parts": [...]          |
    |  [Fast jobs: 1 round trip]        |      }                         |
    |  [Medium jobs: poll by taskId]    |    }                           |
    |                                   |  }                             |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Sequence diagram on left + dark-surface `CodePanel` on right. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"plumbing"` → JSON-RPC envelope highlights (`pop-in`, vol `0.28`).
    - `"round"` → single fast send/receive arrow animates (`data-blip`, vol `0.28`).
    - `"lookup"` → `tasks/get` poll arrow animates and resolves emerald (`success-ding`, vol `0.28`).

- **Paragraph 12 — Real-Time Streaming With Server-Sent Events *(Full-Canvas Waterfall Beat — No SectionTitle)*:**
  - **Voiceover:** *"Polling works fine for background scripts, yet human facing apps feel sluggish when users stare at a frozen spinner. When an Agent Card advertises streaming support, the client calls the streaming message method and keeps an open Server Sent Events channel. As the specialist progresses, it pushes incremental status updates and partial artifact chunks down the wire in real time. Your interface can render live reasoning milestones and stream output tokens smoothly while the task runs."*
  - **Beat:** Full-canvas streaming waterfall! Client opens one persistent cyan SSE pipe (`method: "message/stream"`) to Remote Agent. Down the vertical timeline, discrete labeled SSE events flow left (`TaskStatusUpdateEvent: working`, `TaskArtifactUpdateEvent: chunk 1`, `chunk 2`, `TaskStatusUpdateEvent: completed, final: true`) filling a live preview pane on the left.
  - **Visuals:** Vertical SSE stream tube with pulsing cyan/emerald event pills and a live progressive preview card on the left. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"spinner"` → dim amber loading spinner ticks briefly (`clock-tick`, `durationInFrames={28}`, vol `0.22`).
    - `"channel"` → cyan SSE pipe opens cleanly (`power-up`, `durationInFrames={36}`, vol `0.25`).
    - `"chunks"` → three artifact chunk packets stream across into the live UI preview (`tick-digital` staggered x3, vol `0.28`).
    - `"smoothly"` → final `completed` event closes the stream cleanly (`chime-positive`, vol `0.28`).

- **Paragraph 13 — Push Webhooks, gRPC & Protocol Extensions *(Spacious 3-Lane Comparison Beat — Keep at End)*:**
  - **Voiceover:** *"What about deep research or compliance reviews that run for hours after the user closes their laptop? Keeping an open stream alive that long is fragile. Instead, the client registers a push notification webhook address on the task. Whenever the remote agent finishes or needs human input, it sends a signed callback straight to your server. And as the specification has matured, it also added high performance binary transport options alongside clean protocol extensions for custom domain workflows."*
  - **Beat:** Clean 3-row architectural showcase on `<Stage>`:
    1. **Webhook Push (Async Hours):** Client disconnects → Remote Agent finishes later → fires signed `POST /webhook` callback (emerald badge).
    2. **Multi-Transport Binding:** Show HTTP JSON-RPC + REST side-by-side with **gRPC / Protobuf** (`SendMessage`, `SendStreamingMessage`) for low-latency microservice fleets (cyan badge).
    3. **Protocol Extensions:** Modular extension URI slot snapping cleanly onto the Agent Card (amber badge).
  - **Visuals:** Single-line `SectionTitle`: `"Beyond Streaming: Push, gRPC & Extensions"`. Three clean horizontal lanes with subtle icon badges and minimal borders.
  - **Motion & `cueFrame` cues:**
    - `"laptop"` → client node dims/disconnects while remote task timer keeps ticking (`toggle-off`, vol `0.24`).
    - `"callback"` → signed emerald webhook beam shoots back from Remote Server to Client Webhook Receiver (`magnetic-snap`, vol `0.30`).
    - `"binary"` → gRPC / Protobuf transport lane lights up (`pop-in`, vol `0.28`).
    - `"extensions"` → modular extension chip snaps onto the Agent Card (`click-subtle`, vol `0.28`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 06 — Build Your First A2A Agent in 4 Steps (`06-build-your-first`, paragraphs: 14–17)

**Goal:** Give engineers a concrete, confidence-building 4-step walkthrough using the official Python `a2a-sdk` (`AgentCard` → `AgentExecutor` → `A2AStarletteApplication` → Streaming Client). Keep code concise, idiomatic, and visually linked to a live architecture diagram!

- **Paragraph 14 — Step 1: Declare the Agent Card *(Split Code + Stepper Beat — No SectionTitle)*:**
  - **Voiceover:** *"Let us wire up a real specialist agent in four tight steps using the official Python toolkit. First, declare your Agent Card in code. You give the service a clear name, point to its host address, turn on the streaming capability flag, and register at least one skill describing what problems it solves. Think of this object as the public contract that downstream orchestrators inspect before they ever send a prompt."*
  - **Beat:** Top slim `StepperBar` (`1. Agent Card` active | `2. Executor` | `3. Server` | `4. Client`). Left 62%: concise Python `CodePanel` defining `AgentCard`, `AgentCapabilities(streaming=True)`, and `AgentSkill(id="summarize_pr", ...)`. Right 38%: mini live preview of the generated `/.well-known/agent-card.json` badge lighting up.
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |  [1. Agent Card] --- 2. Executor --- 3. Server --- 4. Client       |
    |                                                                    |
    |  +---------------------------------------+   +------------------+  |
    |  | card = AgentCard(                     |   | Live Preview     |  |
    |  |   name="PR Reviewer",                 |-->| /.well-known/    |  |
    |  |   url="http://localhost:9999/",       |   |  agent-card.json |  |
    |  |   capabilities=AgentCapabilities(     |   |                  |  |
    |  |     streaming=True),                  |   | [cyan: streaming]|  |
    |  |   skills=[AgentSkill(                 |   | [skill: review]  |  |
    |  |     id="review_pr", ...)])            |   +------------------+  |
    |  +---------------------------------------+                         |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** `StepperBar` + Python `<BrandChip name="python" />` badge + `CodePanel` + live preview card. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"declare"` → `CodePanel` reveals cleanly with brief typing sound (`typing-loop`, `durationInFrames={36}`, vol `0.14`).
    - `"streaming"` → `streaming=True` line glows cyan + streaming pill appears on right (`toggle-on`, `durationInFrames={28}`, vol `0.26`).
    - `"contract"` → right preview card locks in with verified outline (`pop-in`, vol `0.28`).

- **Paragraph 15 — Step 2: Implement the Agent Executor *(Split Code + Event Flow Beat — No SectionTitle)*:**
  - **Voiceover:** *"Second, implement an Agent Executor class that bridges incoming protocol requests to your own model or framework logic. Inside the execute method, you read the user message from the request context, run whatever reasoning pipeline or model calls you already prefer, and push status updates or completed messages onto the event queue. Notice how cleanly the protocol stays decoupled from your implementation. You can swap underlying language models or replace frameworks underneath without changing the external contract."*
  - **Beat:** `StepperBar` advances to `2. Executor`. Left 62%: concise Python `CodePanel` showing `class ReviewerExecutor(AgentExecutor): async def execute(self, context, event_queue): ... await event_queue.enqueue_event(new_agent_text_message(result))`. Right 38%: visual pipeline box showing `RequestContext` → `[Your LLM / Graph / Tools]` (swappable module!) → `EventQueue`.
  - **Motion & `cueFrame` cues:**
    - `"bridges"` → `StepperBar` steps to 2 + `CodePanel` highlights `AgentExecutor` (`slide`, vol `0.26`).
    - `"queue"` → cyan event packet flows out of `[Your Logic]` into `EventQueue` (`data-blip`, vol `0.28`).
    - `"swap"` → model badge inside `[Your Logic]` smoothly cycles (`<BrandLogo name="gemini" />` → `<BrandLogo name="claude" />` → `<BrandLogo name="openai" />`) while outer A2A border stays rock solid (`swish`, vol `0.26`).

- **Paragraph 16 — Step 3: Mount and Run the Server *(Split Code + Live Routes Beat — No SectionTitle)*:**
  - **Voiceover:** *"Third, plug your card and executor into the built in server wrapper. You pass your executor alongside a task store into a default request handler, hand both objects to the Starlette application builder, and launch it with a standard Python web server. With just a few lines of wiring, your service automatically exposes the discovery card route, handles incoming task creation, manages streaming connections, and tracks task state in memory or a persistent database."*
  - **Beat:** `StepperBar` advances to `3. Server`. Left 60%: concise `CodePanel` (`DefaultRequestHandler`, `InMemoryTaskStore`, `A2AStarletteApplication(agent_card=card, http_handler=handler)`, `uvicorn.run(app.build(), port=9999)`). Right 40%: glowing running server diagram showing live endpoints (`GET /.well-known/agent-card.json`, `POST /` JSON-RPC) + TaskStore icon (in-memory → `<BrandLogo name="postgres" />` toggle).
  - **Motion & `cueFrame` cues:**
    - `"wrapper"` → `StepperBar` steps to 3 + `CodePanel` reveals (`slide`, vol `0.26`).
    - `"launch"` → right server badge powers on with emerald `LISTENING :9999` indicator (`power-up`, `durationInFrames={36}`, vol `0.25`).
    - `"route"` → discovery & task endpoint chips pop live (`pop-in`, vol `0.28`).
    - `"persistent"` → TaskStore icon transitions from RAM chip to Postgres cylinder (`click-subtle`, vol `0.26`).

- **Paragraph 17 — Step 4: Discover and Stream From a Client *(Full-Canvas Split + Live Exchange — No SectionTitle, Keep at End)*:**
  - **Voiceover:** *"Fourth, call your new specialist from any client agent. The client first fetches the remote card to verify endpoints and capabilities, constructs a typed user message, and opens a streaming request. Live status updates and final text chunks stream back immediately. Best of all, the calling agent never imports your framework, inspects your source code, or cares which model answered. It only speaks the shared open wire format."*
  - **Beat:** `StepperBar` advances to `4. Client` (all 4 steps lit emerald at end!). Left 56%: concise client snippet (`A2ACardResolver` → `client.send_message_streaming(request)` → `async for chunk in stream:`). Right 44%: live terminal/wire exchange showing Step 1 card fetch (`200 OK`), Step 2 `message/stream`, Step 3 streaming output lines appearing cleanly.
  - **Motion & `cueFrame` cues:**
    - `"fetches"` → `StepperBar` steps to 4; card resolver fetches card (`data-blip`, vol `0.28`).
    - `"chunks"` → streaming response lines populate right output console (`tick-digital` x3, vol `0.26`).
    - `"shared"` → all 4 stepper pills lock emerald (`success-ding`, vol `0.32`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 07 — Ecosystem & Open Governance (`07-ecosystem`, paragraphs: 18–20)

**Goal:** Show real-world momentum (Google launch → Linux Foundation open governance), demonstrate cross-framework interoperability visually without reading a long list out loud, and give builders crisp architectural judgment on when A2A is worth the network hop vs. keeping things in-process.

- **Paragraph 18 — Open Governance Under the Linux Foundation *(Spacious Timeline / Governance Beat)*:**
  - **Voiceover:** *"Standards only succeed when developers trust that no single vendor holds the steering wheel. Google originally introduced the Agent to Agent protocol alongside dozens of enterprise technology partners, then contributed the entire project to the Linux Foundation. Moving governance into a neutral home means the specification, official toolkits across Python, TypeScript, and other languages, and conformance tests evolve in the open. Just like container standards unlocked portable cloud workloads, shared stewardship lets teams adopt agent interoperability without fearing platform lock in."*
  - **Beat:** Spacious milestone arc across the open canvas: Launch (50+ partners) → Linux Foundation Neutral Governance Hub (emerald emblem) → Open Spec + Multi-Language SDKs (`<BrandChip name="python" />`, `<BrandChip name="typescript" />`, Go, Java, .NET chips shown visually while VO only names Python and TypeScript!).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |              Neutral Open Governance & Ecosystem                   |
    |                                                                    |
    |   [Launch: 50+ Partners] ---> [Linux Foundation] ---> [Open Spec]  |
    |                                      |                             |
    |                     +----------------+----------------+            |
    |                     v                v                v            |
    |                [Python SDK]   [TypeScript SDK]   [Go/Java/.NET]    |
    |                [Conformance Tests]   [Community Extensions]        |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Crisp single-line `SectionTitle`, horizontal open-canvas governance timeline + SDK chips below.
  - **Motion & `cueFrame` cues:**
    - `"partners"` → launch milestone node lights up (`pop-in`, vol `0.28`).
    - `"neutral"` → central Linux Foundation hub glows emerald (`chime-positive`, vol `0.30`).
    - `"toolkits"` → multi-language SDK chips stagger in below (`swish`, vol `0.26`).

- **Paragraph 19 — Cross-Framework Mesh in Action *(Full-Canvas Hub-and-Spoke Mesh — No SectionTitle)*:**
  - **Voiceover:** *"Because the protocol defines the wire format rather than a runtime, your favorite agent frameworks stop being walled gardens. An orchestrator built with the Google Agent Development Kit can smoothly delegate deep research to a Lang Graph service, while that researcher asks a Crew specialist to draft a structured brief. On screen you can see how cloud platforms, workflow engines, and custom microservices all plug into the same bus. Each team keeps the stack they already know best."*
  - **Beat:** Full-canvas open mesh diagram! Center glowing cyan ring labeled `A2A Wire Protocol`. Around the ring, 6 distinct specialist nodes plug in seamlessly: `Google ADK` (`<BrandLogo name="gcp" />`), `LangGraph` (`<BrandLogo name="langgraph" />`), `CrewAI` (custom icon), `Vertex AI` (`<BrandLogo name="vertexai" />`), `AWS Bedrock` (`<BrandLogo name="bedrock" />`), `n8n / Custom` (`<BrandLogo name="n8n" />`). Notice: VO names only 3 representative frameworks (ADK, Lang Graph, Crew) while visuals showcase the wider mesh!
  - **Motion & `cueFrame` cues:**
    - `"gardens"` → walled boxes dissolve around the framework nodes (`pop-out`, `durationInFrames={30}`, vol `0.24`).
    - `"delegate"` → cyan packet routes from ADK node through A2A ring to LangGraph node (`data-blip`, vol `0.28`).
    - `"brief"` → packet routes from LangGraph to Crew node (`bubble-pop`, vol `0.28`).
    - `"bus"` → remaining cloud/workflow nodes (Vertex AI, Bedrock, n8n) snap onto the central A2A ring (`magnetic-snap`, vol `0.30`).

- **Paragraph 20 — When to Use A2A vs. Local Calls *(Spacious 2-Column Decision Matrix — Keep at End)*:**
  - **Voiceover:** *"That said, good engineering means knowing when not to add another network boundary. If three prompts share one memory buffer inside a single process owned by one small team, plain function calls or a local state graph remain dramatically faster and simpler to debug. Reach for Agent to Agent when you cross real organizational lines, separate deployments, mixed programming languages, or external vendor boundaries. Use local orchestration inside a team, and use the open protocol between teams."*
  - **Beat:** Clean two-column decision frame on `<Stage>`: Left (Amber) `"Keep It Local (In-Process)"` — single team, shared memory, sub-millisecond calls, simple debugging. Right (Cyan/Emerald) `"Use A2A (Network Boundary)"` — cross-team ownership, mixed languages/frameworks, third-party SaaS agents, independent scaling & auth. Bottom takeaway banner: `"Local inside a team · A2A between teams"`.
  - **Visuals:** Single-line `SectionTitle`: `"When to Use A2A vs. Local Orchestration"`. Clean 2-column layout with crisp `CheckRow` items and handwritten `Caveat` summary line.
  - **Motion & `cueFrame` cues:**
    - `"boundary"` → comparison frame reveals calmly (`slide`, vol `0.26`).
    - `"faster"` → left Amber "Keep It Local" checklist ticks in (`click-subtle`, vol `0.28`).
    - `"organizational"` → right Cyan/Emerald "Use A2A" checklist ticks in (`chime-positive`, vol `0.28`).
    - `"between"` → bottom rule-of-thumb mantra highlights (`success-ding`, vol `0.28`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 08 — Security, Opacity & Real-World Gotchas (`08-security-limits`, paragraphs: 21–24)

**Goal:** Give senior engineers honest, grounded guidance on A2A's opaque security boundary, enterprise authentication (`securitySchemes` + extended cards), real multi-agent failure modes (prompt injection, runaway loops, tracing blind spots), and concrete production guardrails.

- **Paragraph 21 — Opaque by Design *(Full-Canvas Black-Box Shield Diagram — No SectionTitle)*:**
  - **Voiceover:** *"One of the smartest architectural choices in this specification is opacity. Remote agents behave like sealed black boxes. A caller cannot see the specialist system prompt, inspect its private scratchpad, or touch its internal database credentials. Collaboration happens exclusively through declared skills, structured messages, and returned artifacts. That strict separation lets two competing enterprises or regulated internal departments cooperate safely without leaking proprietary workflows or raw secrets across the wire."*
  - **Beat:** Full-canvas open diagram showing two agents facing each other across a crisp translucent shield membrane (`A2A Boundary`). Inside the right agent's sealed dark box (visually dimmed behind a lock shield): `System Prompt`, `Private RAG Memory`, `Internal MCP Keys` — marked `PRIVATE / NEVER EXPOSED`. Passing cleanly through the shield aperture: only `Skill Request` (cyan in) and `Verified Artifact` (emerald out).
  - **ASCII Wireframe (16:9):**
    ```text
    +--------------------------------------------------------------------+
    |                           |  A2A SHIELD  |                         |
    |  +--------------+         |              |  +-------------------+  |
    |  | Caller Agent | --Skill Request (cyan)--> |   Remote Agent    |  |
    |  |              | <--Artifact (emerald)---- |  [LOCKED INTERNALS]  |
    |  +--------------+         |              |  | - System Prompt   |  |
    |                           |   (opaque    |  | - Private Memory  |  |
    |                           |   boundary)  |  | - DB / MCP Keys   |  |
    |                           |              |  +-------------------+  |
    +--------------------------------------------------------------------+
    ```
  - **Visuals:** Custom SVG shield membrane + lock badge (`lucide-react` `ShieldCheck`, `Lock`, `EyeOff`). No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"boxes"` → right sealed box outline snaps shut with lock icon (`magnetic-snap`, vol `0.30`).
    - `"credentials"` → internal prompt, memory, and key rows dim behind a privacy frost (`toggle-off`, vol `0.24`).
    - `"exclusively"` → cyan request and emerald artifact glide cleanly through the shield slot (`chime-positive`, vol `0.28`).

- **Paragraph 22 — Enterprise Authentication & Extended Cards *(Full-Canvas Auth Handshake Beat — No SectionTitle)*:**
  - **Voiceover:** *"For enterprise security, the protocol avoids inventing fragile custom cryptography and reuses battle tested web authentication standards. Every Agent Card declares familiar security schemes like O Auth bearer tokens, mutual certificates, or scoped keys directly in its metadata. Callers exchange credentials with their identity provider first, then attach short lived tokens in regular request headers. Need to hide sensitive internal skills from unauthenticated visitors? Servers can publish a minimal public card and return an extended authenticated card only after verifying caller identity."*
  - **Beat:** Full-canvas 3-node auth flow: `Client Agent` ↔ `Identity Provider (IdP / OAuth)` → gets short-lived JWT Bearer token → calls `Remote Agent` with `Authorization: Bearer ...` → unlocks `Extended Agent Card` (revealing hidden `approve_wire_transfer` skill that was invisible on the public card!).
  - **Visuals:** Clean horizontal 3-node security flow with animated token key packet and a public-vs-extended card reveal panel at bottom. No `<SectionTitle>`.
  - **Motion & `cueFrame` cues:**
    - `"standards"` → security scheme pills (`OAuth 2.0`, `mTLS`, `API Key`) appear (`pop-in`, vol `0.28`).
    - `"headers"` → glowing emerald Bearer token travels from IdP to Client and attaches to the request (`magnetic-snap`, vol `0.28`).
    - `"extended"` → bottom Agent Card expands from 2 public skills to reveal 2 locked enterprise skills (`toggle-on`, `durationInFrames={30}`, vol `0.28`).

- **Paragraph 23 — Three Real-World Production Gotchas *(Spacious 3-Hazard Warning Beat)*:**
  - **Voiceover:** *"Before shipping multi agent networks into production, watch closely for three very real failure modes. First is indirect prompt injection crossing trust boundaries, where malicious text buried inside a remote artifact tries to hijack your orchestrator. Second is runaway delegation loops, where two polite agents keep handing work back and forth until they burn through your token budget. Third is distributed debugging blindness. When a single user question hops across four autonomous services, figuring out which hop stalled or hallucinated becomes painful without disciplined telemetry."*
  - **Beat:** Spacious 3-column rose/amber hazard visualization on `<Stage>`:
    1. **Cross-Boundary Prompt Injection:** Inoculated artifact containing hidden red payload text targeting the orchestrator.
    2. **Runaway Delegation Loop:** 4-node ping-pong loop between Agent A and Agent B with a climbing token-cost `AnimatedNumber` / `MeterBar` turning rose.
    3. **Observability Blind Spot:** 4-hop chain (`A → B → C → D`) where hop C glows "?" with missing trace context.
  - **Visuals:** Single-line `SectionTitle`: `"Three Production Gotchas to Watch For"`. Open-canvas visual hazards with rose accents.
  - **Motion & `cueFrame` cues:**
    - `"injection"` → Hazard 1 lights up with red malicious text highlight (`thud-low`, vol `0.30`).
    - `"budget"` → Hazard 2 loop accelerates and token meter spikes red (`scale-up`, vol `0.26`).
    - `"blindness"` → Hazard 3 hops dim out with pulsing red `?` on hop C (`glitch-short`, vol `0.28`).

- **Paragraph 24 — Practical Production Guardrails *(Spacious 4-Row Checklist Beat — Keep at End)*:**
  - **Voiceover:** *"Thankfully, seasoned backend engineering habits tame all three risks effectively. Treat every returned artifact as untrusted data and validate structured schemas strictly before feeding results back into an orchestrator prompt. Enforce hard hop limits, task timeouts, and strict spend caps on every delegated context so loops terminate automatically. Pin trusted agent registries instead of blindly calling random internet cards. Finally, propagate Open Telemetry trace headers across every task hop so you can inspect latency, token usage, and failures in one unified timeline."*
  - **Beat:** Clean emerald guardrail strip directly on `<Stage>`: 4 crisp `CheckRow` bars with left icon badges and right live visual mini-indicators (`Schema Validator: PASS`, `Max Hops: 3 · Timeout: 60s`, `Pinned Registry Allowlist`, `OpenTelemetry Trace Waterfall`).
  - **Visuals:** Single-line `SectionTitle`: `"Four Guardrails for Production Agent Networks"`. Generous spacing, emerald check icons, and a mini unified trace bar lighting up along the bottom.
  - **Motion & `cueFrame` cues:**
    - `"untrusted"` → Guardrail 1 checks emerald (`success-ding`, vol `0.26`).
    - `"caps"` → Guardrail 2 checks emerald (`click-subtle`, vol `0.28`).
    - `"registries"` → Guardrail 3 checks emerald (`click-subtle`, vol `0.28`).
    - `"timeline"` → Guardrail 4 checks emerald + unified multi-hop trace bar illuminates (`chime-positive`, vol `0.30`).
  - **Persistence:** `{ keepAtEnd: true }`.

---

## Chapter 09 — Recap & Outro (`09-outro`, paragraphs: 25–26)

**Goal:** Cement the 4-part A2A mental model concisely, then close with an evergreen YouTube CTA (like, subscribe, comment, thank you, "see you in the next one") inside `<OutroScene />` with clean YouTube end-screen safe zones.

- **Paragraph 25 — The Complete Mental Model *(Spacious 4-Pillar Recap Beat)*:**
  - **Voiceover:** *"Let us pull the whole picture together into four simple rules. The Model Context Protocol connects an agent vertically to tools, while Agent to Agent connects independent peers horizontally. Discovery starts with an Agent Card advertising skills and auth rules. Collaboration runs through stateful tasks, typed parts, and immutable artifacts over standard streaming or push channels. And opacity keeps internal prompts and credentials safely locked inside each service."*
  - **Beat:** Clean 2×2 architectural summary grid on `<Stage>` — each tile maps directly to our semantic palette:
    1. **Vertical + Horizontal** (Amber + Cyan): MCP for tools · A2A for peer agents
    2. **Agent Card Discovery** (Cyan): `/.well-known/agent-card.json` + skills
    3. **Async Stateful Tasks** (Emerald): `submitted → working → input-required → completed`
    4. **Opaque & Secure** (Emerald + Shield): Zero leaked prompts, standard OAuth/mTLS
  - **Visuals:** Single-line `SectionTitle`: `"A2A Mental Model in Four Rules"`. Crisp minimal 2×2 summary tiles with icons.
  - **Motion & `cueFrame` cues:**
    - `"vertically"` → Tile 1 illuminates (`pop-in`, vol `0.28`).
    - `"discovery"` → Tile 2 illuminates (`pop-in`, vol `0.28`).
    - `"stateful"` → Tile 3 illuminates (`pop-in`, vol `0.28`).
    - `"opacity"` → Tile 4 illuminates (`chime-positive`, vol `0.30`).

- **Paragraph 26 — Evergreen Outro & CTA *(OutroScene Beat — Keep at End)*:**
  - **Voiceover:** *"If this breakdown helped clarify how independent agents work together, hit the like button and subscribe for more practical engineering explainers. Drop a comment below telling me which two agents or frameworks you would connect first with this protocol. Thanks so much for watching, and I will see you in the next one."*
  - **Beat:** Mount `<OutroScene />` (`keepAtEnd: true` built in) with crisp takeaway pills on the top/left and clean YouTube end-screen safe space (`YOUTUBE_SAFE_ZONES`) for subscribe + recommended video cards.
  - **Visuals:** `<OutroScene />` with A2A semantic cyan/emerald accents, clean CTA badges (`Like`, `Subscribe`, `Comment`), and uncluttered end-screen boxes.
  - **Motion & `cueFrame` cues:**
    - `"subscribe"` → subtle highlight pulse on Subscribe pill (`pop-in`, vol `0.26`).
    - `"comment"` → comment prompt badge highlights (`bubble-pop`, vol `0.26`).
    - `"watching"` → calm final glow holds cleanly to chapter end (`chime-positive`, vol `0.24`).
