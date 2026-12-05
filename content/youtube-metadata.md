# YouTube Publish Metadata

## Recommended Title
**A2A Explained: How Independent AI Agents Collaborate (A2A vs. MCP)**

### Alternative A/B Title Ideas
- MCP Wasn't Enough: Agent2Agent (A2A) Protocol Explained
- A2A vs MCP Explained Visually: Agent Cards, Tasks & Streaming
- Build Your First A2A Agent: The Open Protocol for Multi-Agent Systems

---

## Thumbnail (`src/Thumbnail.tsx` → `out/thumbnail.png`, 1280×720)
- **Visual hook:** `A2A Explained` + `MCP = TOOLS` / `A2A = AGENTS` pills paired with a glowing horizontal A2A bridge between `Agent A` and `Agent B` and vertical amber MCP tool links.
- **Safe zone:** Bottom-right `250×110` duration badge corner is completely clear.

---

## Description (Copy-Paste Ready)

```text
MCP gave AI agents a universal plug for tools and databases—so why can't two independent agents built by different teams collaborate? That's the missing horizontal layer solved by the Agent2Agent (A2A) Protocol.

In this visual engineering breakdown, we walk through how A2A complements MCP, dissect the Agent Card JSON contract, trace the stateful Task lifecycle (including multi-turn input-required pauses), compare JSON-RPC, SSE streaming, push webhooks, and gRPC, build a real Python A2A agent in 4 steps with a2a-sdk, and cover enterprise opacity, OAuth security, and production gotchas.

Chapters:
00:00 The Missing Half of the Agent Stack
00:31 A2A vs. MCP: Vertical vs. Horizontal
01:57 Discovery: The Agent Card
03:26 Core Primitives: Tasks, Parts & Artifacts
04:51 Async Communication: JSON-RPC, SSE & Push
06:09 Build Your First A2A Agent in 4 Steps
07:46 Ecosystem & Open Governance
09:09 Security, Opacity & Production Gotchas
11:11 Recap & Next Steps

Key Takeaways:
• MCP works vertically (Agent ↔ Tools & Data); A2A works horizontally (Agent ↔ Independent Peer Agents).
• Discovery starts with an Agent Card published at /.well-known/agent-card.json (or via private registries & signed cards).
• Work runs through durable stateful Tasks (submitted → working ⇄ input-required → completed) with typed Parts and immutable Artifacts.
• Remote agents stay opaque black boxes—protecting internal prompts, memory, and credentials behind standard OAuth/mTLS.
• In production, treat remote artifacts as untrusted input, cap delegation hops and token spend, and propagate OpenTelemetry trace IDs.

#A2A #AIAgents #MCP #Agent2Agent #SoftwareEngineering
```

---

## Tags (Copy-Paste Comma-Separated — keep under 500 chars)

```text
A2A protocol,Agent2Agent,A2A vs MCP,Model Context Protocol,AI agents,multi-agent systems,Agent Card,a2a-sdk,Google ADK,LangGraph,CrewAI,Linux Foundation A2A,JSON-RPC,Server-Sent Events,AI engineering,LLM architecture,Spokio Studio
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` generated via `mycli` (in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Timestamps match `content/youtube-chapters.txt` starting at `00:00`
- **Pinned Comment Idea:**
  > Which two AI agents or frameworks (e.g., LangGraph + CrewAI, ADK + internal microservice) would you wire together first over A2A? Drop your architecture below!
- **End Screen:** Clean right-hand `680×360` safe zones reserved in `09-outro` (`<OutroScene />`).
