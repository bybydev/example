# Spokio — Official App Facts & Marketing Brief

> Canonical marketing/product truth for `apps/spokio`. Read this and `app.config.json` before writing any copy, still, or video script. **Never invent features, numbers, pricing, or platform claims not listed here.**
> Sources: `~/Developer/Spokio`, `~/Developer/spokio.pro`

## 1. Identity & Links
- **Official Display Name**: `Spokio` (App Store title: `Spokio: Offline Text to Speech`)
- **Tagline**: *Offline Text-to-Speech for Mac.* *(Universal Purchase also covers Spokio on iPhone)*
- **Category**: Productivity / Audio & Offline Text-to-Speech
- **Website**: `https://spokio.pro` (Support: `hi@spokio.pro`)
- **App Store**: `https://apps.apple.com/app/id6761289149`
  - iPhone: `https://apps.apple.com/app/id6761289149?platform=iphone` (live snapshot: [app-store/ios.md](app-store/ios.md))
  - Mac: `https://apps.apple.com/app/id6761289149?platform=mac` (live snapshot: [app-store/macos.md](app-store/macos.md))
- **Bundle ID**: `com.hoangbkit.spokio` (Single Universal Purchase record across Mac & iPhone)

## 2. Supported Platforms & OS Requirements
- **Mac (`Spokio`)**: `macOS 15.6+` — on-device **Chatterbox Turbo** (`Q4` ONNX) engine.
- **iPhone (`SpokioNano`)**: `iOS 26.0+` — iPhone only (`TARGETED_DEVICE_FAMILY: 1`), on-device **Chatterbox Nano** (`Q4F16` ONNX) engine. *(Note: `apps/spokio/app.config.json` currently targets `macOS` promo assets first; flip `platforms.iOS: true` when adding iPhone captures.)*
- **iPadOS**: **Not supported** (`platforms.iPadOS: false`) — do not generate iPad shots or claim iPad support.

## 3. Verified Core Features
- **100% Offline On-Device Synthesis**: Runs locally on Apple Silicon / iPhone via ONNX models with zero cloud audio uploads and zero per-character API fees.
- **185 Built-In English Voices + Local Voice Cloning**: Multiple built-in English accents ready offline, plus zero-shot local voice cloning from a short `6–10s` reference audio sample.
- **Long-Form `.spokio` Projects (macOS)**: Portable project packages supporting **PDF** (with Reading Options to toggle headers/footers, footnotes, captions, tables), **EPUB**, and **Bulk** sources (files, inline text, and public HTTP(S) web article URLs).
- **Chapter Studio & Paragraph Cache**: Edit text chapter by chapter; audio-scoped paragraph caching reuses unchanged paragraphs so regenerating edits is fast.
- **Persistent Background Queue**: Multi-job background synthesis queue with progress tracking, pause/resume, retry, edit-and-requeue, and crash-safe relaunch recovery.
- **Flexible Export & Audiobooks**: Export single clips, folders, combined audio, or **chaptered M4B audiobooks** (macOS supports `MP3`, `WAV`, `AIFF`, `M4A`, `M4B`; iPhone supports `WAV`, `M4A`).
- **Themes**: 15 themes on macOS (3 free: `System`, `Spokio Light`, `Spokio Dark` + 12 Pro themes including `GitHub Dark`, `Sunrise`, `Blossom`, etc.); 10 themes on iPhone.

## 4. Pricing & Plans (Universal Purchase — Reference US Prices)
- **Spokio Pro** unlocks Pro on **both Mac and iPhone** for the same Apple Account:
  - Lifetime: `$49.99` (one-time) | Yearly: `$29.99/yr` | Monthly: `$6.99/mo` *(reference US prices on `spokio.pro`; runtime App Store pricing varies by region)*.
- **Mac Free vs Pro**:
  - Free: Quick text up to `1,000` chars/job, Long-Form Projects up to `3` items/project, all `185` built-in voices, `1` custom cloned voice, `3` queue jobs/week, single-file export (`MP3`, `WAV`, `AIFF`, `M4A`), `3` free themes.
  - Pro: Quick text up to `20,000` chars/job, unlimited Project items, unlimited custom voices, unlimited queue jobs, batch/folder/combined & chaptered `M4B` audiobook export, all `15` themes.
- **iPhone Free vs Pro**:
  - Free: Up to `500` chars/generation, `1` custom voice, `1` theme, `10` single-file exports/month, `5` queued jobs/month.
  - Pro: Up to `20,000` chars/generation, unlimited custom voices, all `10` themes, unlimited single/batch/folder exports, unlimited queued jobs.

## 5. Claims Guardrails (Do Say / Never Say)
- **Do say**:
  - 100% offline speech synthesis — text and audio generation happen locally on-device with zero cloud uploads.
  - Universal Purchase unlocks Spokio Pro across Mac and iPhone.
  - Free to try with all 185 built-in English voices and up to 3 items in Projects.
- **Never say**:
  - Never present the `20,000`-character per-job synthesis limit as unlockable to unlimited via Pro (it is a per-job engine cap).
  - Never market Spokio as realtime/live conversational voice chat (it is generation-first offline narration/voiceover).
  - Never claim multilingual voice support beyond English unless confirmed in `~/Developer/Spokio`.
  - Never claim iPad, Windows, or Android support, or cloud sync across devices.

## 6. Brand & Visual Direction
- **Fonts**: `Plus Jakarta Sans` (display/headlines), `Inter` (body/UI).
- **Palette** (`src/theme.ts`):
  - Light variant backdrop: vibrant brand-violet `#1D1042` → `#5C2DD2`, white ink `#FFFFFF`, accent `#6D3CEB`
  - Dark variant backdrop: plum-obsidian `#12101B` → `#1C1929`, ink `#F6F4FC`, accent `#9A63F5` / `#B082FF`
- **Icon**: `public/shared/icon.png`

## 7. Current Asset Inventory (`apps/spokio/public/`)
- `shared/icon.png` (official 1024×1024 full-bleed icon)
- `macOS/1.14/light/` & `macOS/1.14/dark/`: 7-slide macOS captures + `macOS/1.14/themes/` (5 theme captures)
- `recordings/`: Pending (`mac-preview` disabled until real Mac recording is added)
