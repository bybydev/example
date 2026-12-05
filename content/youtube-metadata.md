# YouTube Publish Metadata

## Recommended Title
**AI Agent Skills Explained: Progressive Disclosure, SKILL.md Anatomy & MCP vs. Skills**

### Alternative A/B Title Ideas
- Stop Stuffing AGENTS.md: How AI Agent Skills Cut Startup Tokens by 94%
- AI Agent Skills Explained (SKILL.md vs. MCP vs. Rules vs. Subagents)
- The Simple Folder Pattern Behind Modern AI Agents (SKILL.md Deep Dive)

---

## Thumbnail (`src/Thumbnail.tsx` → `out/thumbnail.png`, 1280×720)
- **Visual hook:** `AI AGENT SKILLS EXPLAINED` paired with `-94% CONTEXT TOKENS` on the left and a high-contrast `AGENTS.md (40K tok)` vs. `SKILL.md (~80 tok)` folder comparison on the right.
- **Safe zone:** Right-side comparison cards are lifted with `marginBottom: 84` so the bottom-right `250×110` YouTube duration badge zone stays completely unobstructed.

---

## Description (Copy-Paste Ready)

```text
Stuffing every coding standard, SQL checklist, and workflow into one giant AGENTS.md file burns thousands of tokens on every turn and makes your AI agent ignore half the rules. AI Agent Skills solve this with a deceptively simple folder of Markdown and scripts built around 3-tier progressive disclosure.

In this engineering deep dive, we break down exactly how Agent Skills work under the hood, how SKILL.md folders are structured, how Skills compose alongside MCP servers, always-on rules, and subagents, how to build and test your first skill, popular open-source collections on GitHub, and the supply-chain security hygiene every team needs.

Chapters:
00:00 The Bloated Prompt Paradox
00:30 Why Mega-Prompts Break Down
01:46 Progressive Disclosure: The 3-Tier Loading Engine
03:35 Anatomy of a Real Skill Folder
05:18 Skills vs. MCP vs. Rules vs. Subagents
07:09 Designing Great Skills (and Common Pitfalls)
08:56 Build Your First Agent Skill
10:05 Popular Agent Skills on GitHub
10:59 Open Standard Portability & Security Risks
12:16 Recap & Outro

Key Takeaways:
• Progressive disclosure keeps startup overhead around ~80 tokens per skill (saving 90%+ context compared to preloaded mega-prompts).
• Tier 3 scripts execute via shell so only compact stdout enters the context window—zero source code tokens wasted.
• MCP gives your agent hands (external tools & data), while Skills give your agent the playbook (repeatable workflows & guardrails).
• Treat third-party GitHub skills like executable dependencies: audit SKILL.md and scripts/, pin versions in Git, and sandbox untrusted runs.

Referenced Open-Source Repositories:
• Agent Skills Specification: github.com/agentskills/agentskills
• Anthropic Official Skills: github.com/anthropics/skills
• Vercel Agent Skills: github.com/vercel-labs/agent-skills
• Superpowers: github.com/obra/superpowers
• Skills Directory: skills.sh

#AIAgents #AgentSkills #MCP #ClaudeCode #Cursor #SoftwareEngineering
```

---

## Tags (Copy-Paste Comma-Separated — 478 chars, under 500-char limit)

```text
ai agent skills,agent skills explained,skill.md,progressive disclosure ai,mcp vs skills,model context protocol,agents.md,claude code skills,cursor agent skills,ai coding agents,llm context window,subagents ai,anthropic skills,vercel agent skills,superpowers github,skills.sh,ai engineering,prompt engineering,agentic workflows,ai agent architecture,llm tool use,ai agent security,spokio studio
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` generated via `mycli` (in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Verified verbatim against `content/youtube-chapters.txt` starting at `00:00`
- **Pinned Comment Idea:**
  > Which repetitive workflow from your week are you turning into your first Agent Skill—PR reviews, database migrations, docs/PDFs, or something else? Drop it below!
- **End Screen:** `10-outro` uses `<OutroScene />`, leaving the right-hand 680×360 end-screen zones completely open.
