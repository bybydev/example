# Agent Sandboxing Explained

Long-form YouTube video template built with Remotion, Google Colab voiceover + Whisper timings (`mycli`), bundled fonts/SFX/music/logos, built-in KaTeX math/LaTeX, AI-assisted chapter implementation, thumbnail still rendering, and GitHub Actions CI rendering.

## Quick Start

Follow the step-by-step production SOP and live checklist in **[WORKFLOW.md](WORKFLOW.md)**:

0. Research the topic & write a concrete video plan with strong defaults in `content/plan.md` *(human approves or tweaks)*
1. Draft & approve `content/storyboard.md` *(gate before writing narration)*
2. Update `video.config.json` & extract `content/voiceover.md`
3. Sync audio, Whisper timings, timeline & SRT (`mycli remotion sync`)
4. Implement chapters in `src/chapters/` + mandatory post-Step-4 audit
5. Design thumbnail(s) in `src/Thumbnail.tsx` & persist title pairings in `content/youtube-metadata.md`
6. Finalize `content/youtube-metadata.md` *(with `content/plan.md` sources & timestamps)*
7. Run `mycli remotion doctor`, commit, push & dispatch `.github/workflows/render.yml` (`Main`, `ThumbnailsOnly`, `SocialOnly`, or `Full`)
8. *(Optional — only when requested)* Prepare social stills, native portrait Shorts & launch copy (`content/social-assets.json`, `src/social/shorts/`, `content/social-launch.md`)

## Reference Docs & Bundled Assets

- **Agent Constitution & Gates:** [AGENTS.md](AGENTS.md)
- **Production SOP & Checklist:** [WORKFLOW.md](WORKFLOW.md)
- **Phase Craft Guides (`docs/`):**
  - [docs/writing-and-tts.md](docs/writing-and-tts.md) — Storyboard format, Brand Sting config, Chatterbox TTS & Whisper cue checklists
  - [docs/visual-and-motion.md](docs/visual-and-motion.md) — Hard visual invariants, `1760×972` `<Stage>` layout defaults, UI toolkit index & Post-Step-4 Audit rubric
  - [docs/social-launch.md](docs/social-launch.md) — Optional Step 8 social stills, native portrait Shorts & launch copy
- **Fonts (`public/fonts/`):** `Inter`, `JetBrains Mono`, `Space Grotesk`, `Caveat` — see [public/fonts/README.md](public/fonts/README.md)
- **Sound Effects (`public/sfx/`):** 33 royalty-free SFX mapped to typed `<Sfx />` names — see [public/sfx/README.md](public/sfx/README.md)
- **Background Music (`public/music/`):** Looping ambient bed wired to `<BackgroundMusic />` — see [public/music/README.md](public/music/README.md)
- **Brand Logos & Icons (`public/assets/logos/` + `lucide-react`):** 37 curated AI/dev brand SVGs mapped to typed `<BrandLogo />` / `<BrandChip />` in `src/ui/logos.tsx`, plus `lucide-react` for UI/diagram icons — see [public/assets/logos/README.md](public/assets/logos/README.md)
- **Math & LaTeX (`src/ui/math.tsx` + `katex`):** Synchronous KaTeX typesetting via `<Latex />`, `<EquationBlock />`, `<EquationSteps />`, and `texTone()`/`texColor()` (tree-shaken out when unused)
