# Supported File Formats & Attachment Processing

Official documentation for BYOKchat's file detection, local document extraction, image normalization, and provider-aware attachment sending across **shared packages (`Packages/BYOKFiles`, `Packages/BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> **Related:** [Architecture & Repository Overview](./architecture.md) · [AI Providers](./ai-providers.md) · [Library](./library.md) · [Storage](./storage.md)

---

## 1. Overview

Attachment processing is split cleanly into two layers:

- **`Packages/BYOKFiles` (stateless file processing):**
  - `BYOKFileImport` (zero external dependencies): filename/size validation, magic-byte & `UTType`/extension format sniffing, deterministic text encoding detection, and cross-platform `ImageIO`/`CoreGraphics` image normalization & downscaling.
  - `BYOKFiles`: unified `DocumentExtractor` facade wrapping `PDFKitAudio` (`1.2.1`), `TextExtractor` (`1.2.0`), `EpubKit` (`1.1.0`), and `RawTextDocumentReader`.
- **`Packages/BYOKchatProviderCore` (provider-aware orchestration):**
  - `AttachmentPreparation` prepares an in-memory copy of eligible conversation messages before `ChatContextBuilder.build` and provider adapters run—never mutating persisted messages or original blobs in `files-v1/`.
  - `FileAttachmentBlobStore` stores original blobs and caches rebuildable extracted documents under `files-v1/derived/extracted/`.

---

## 2. Supported File Formats

| Category | Extensions / Inputs | Reader / Handler | Library / Technology | Addressable Units | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Images** | `.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.heic`, `.heif`, `.tif`, `.tiff`, `.bmp` | `ImageNormalizer` | Apple `ImageIO` + `CoreGraphics` + `UniformTypeIdentifiers` | Raster image | Preserves original bytes when format & size satisfy the target provider; converts unsupported raster types (e.g. HEIC/TIFF) and downscales oversized images to JPEG in memory on send. SVG (`image/svg+xml`) is not rasterized and is rejected on providers that do not accept SVG images. |
| **Markdown** | `.md`, `.markdown`, `.mdown`, `.mkd`, `.mdx` | `RawTextDocumentReader` | Native Swift (`BYOKFileImport` + `Foundation`, zero third-party deps) | `.lineRange(start:end:)` | Preserves exact Markdown syntax and indentation; splits by ATX headings while ignoring `#` inside fenced code blocks (` ``` ` / `~~~`). |
| **Source Code** | `.swift`, `.ts`, `.tsx`, `.js`, `.jsx`, `.py`, `.rs`, `.go`, `.java`, `.kt`, `.c`, `.cpp`, `.h`, `.sql`, `.sh`, `.css`, `.vue`, `.dart`, `Dockerfile`, `Makefile`, etc. | `RawTextDocumentReader` | Native Swift (`BYOKFileImport` + `UniformTypeIdentifiers` + `Foundation`) | `.lineRange(start:end:)` | Detected even when OS/picker reports `application/octet-stream`; preserves exact formatting and indentation. |
| **Structured Text & Config** | `.json`, `.jsonl`, `.yaml`, `.yml`, `.xml`, `.plist`, `.csv`, `.tsv`, `.toml`, `.ini`, `.cfg`, `.conf`, `.env`, `.properties`, `.xcconfig` | `RawTextDocumentReader` | Native Swift (`BYOKFileImport` + `Foundation`) | `.lineRange(start:end:)` | Preserves exact delimiters and structure. |
| **Plain Text** | `.txt`, `.text`, `.log`, `.diff`, `.patch`, `.tex`, `.org`, `.rst`, `.adoc`, plus unknown extensions that decode cleanly as text | `RawTextDocumentReader` | Native Swift (`TextEncodingDetector` + `Foundation`) | `.lineRange(start:end:)` | Supports UTF-8, UTF-8 BOM, UTF-16 LE/BE (with BOM or conservative BOM-less heuristic), UTF-32 BOM, Windows-1252, and ISO Latin-1; rejects NUL-heavy binaries. |
| **PDF** | `.pdf` (or `%PDF-` magic bytes) | Native PDF or `PDFDocumentReader` | Native passthrough, or `PDFKitAudio` (`1.2.1`) + Apple `PDFKit` & `Vision` OCR | `.page(n)` (1-based) | Sent natively on native-PDF providers; automatically falls back to local `PDFKitAudio` extraction (`cleanup: .minimal`, `layout: .auto`, selective Vision OCR `.auto`) on models without native PDF support. |
| **Word & OpenDocument** | `.docx`, `.odt` | `OfficeAndTextReader` | `TextExtractor` (`1.2.0`) + `ZIPFoundation` (`0.9.20`) + `XMLParser` | `.paragraph(n)` | Extracts logical paragraphs, headings, lists, and tables with bounded ZIP expansion limits. |
| **Legacy Word** | `.doc` *(macOS only)* | `OfficeAndTextReader` | `TextExtractor` (`1.2.0`) + Apple `AppKit` `NSAttributedString` importer | `.paragraph(n)` | Supported on macOS only; throws `.unsupportedOnCurrentPlatform` on iOS. |
| **PowerPoint** | `.pptx` | `OfficeAndTextReader` | `TextExtractor` (`1.2.0`) + `ZIPFoundation` (`0.9.20`) + `XMLParser` | `.slide(n)` (1-based) | Extracts slide text and tables in presentation order; speaker notes are excluded by default (`includePPTXSpeakerNotes: false`). |
| **Rich Text & HTML** | `.rtf` (or `{\rtf` magic), `.html`, `.htm`, `.xhtml` | `OfficeAndTextReader` | `TextExtractor` (`1.2.0`) + Apple `NSAttributedString` (with Swift HTML fallback) | `.paragraph(n)` | Strips HTML `<script>` / `<style>` blocks and preserves paragraph boundaries. |
| **Subtitles / Transcripts** | `.srt`, `.vtt`, `.webvtt` | `OfficeAndTextReader` | `TextExtractor` (`1.2.0`, pure Swift cue parser) | `.timestamp(range)` | Groups cues with formatted timestamps (`MM:SS` / `HH:MM:SS`). |
| **EPUB** | `.epub` | `EPUBDocumentReader` | `EpubKit` (`1.1.0`) + `ZIPFoundation` (`0.9.20`) + `SwiftSoup` (`2.13.6`) | `.chapter(n)` (1-based) | Extracts EPUB 2 & 3 spine-ordered chapters with TOC titles, metadata, and DRM/fixed-layout diagnostics directly from blob file URLs when available. |
| **Audio** | `.m4a`, `.mp3`, `.wav`, `.aac`, `.aif`, `.aiff`, `.caf`, `.flac` | Native Audio or `AudioDocumentReader` | Native passthrough on `gemini-*` (≤ 14 MiB raw), or Apple `AVFoundation` (`AVAssetReader` PCM) + `Speech` (`SpeechAnalyzer` with `.audioTimeRange` on iOS/macOS 26+, `SFSpeechRecognizer` fallback on macOS 15) | `.timestamp(range)` | Sent natively on Gemini (`audioInput`, ≤ 14 MiB raw); automatically transcribed on-device with duration/metadata on larger files (14–20 MiB), non-Gemini Gemini-endpoint models (e.g. Gemma), and all other 18 providers. |
| **Video** | `.mp4`, `.mov`, `.m4v` | Native Video or `VideoDocumentReader` | Native passthrough on `gemini-*` (≤ 14 MiB raw), or Apple `AVFoundation` (`AVAssetReader` PCM on 26+, `AVAssetExportSession` on macOS 15) + `Speech` | `.timestamp(range)` | Sent natively on Gemini (`fileInput`, ≤ 14 MiB raw, `.m4v` normalized to `video/mp4`, `.mov` to `video/mov`); on larger clips (14–20 MiB), non-video models (e.g. Gemma), and all other 18 providers, transcribes the audio track on-device with an explicit *"Audio transcript only; visual video frames were not included."* note (silent videos return `.noAudioTrack`). Pickable from both Files and the iOS Photo Library. |
| **Unsupported Binaries** | `.zip`, `.ogg`, `.webm`, `.mkv`, `.dmg`, `.exe`, etc. | Rejected (`binaryUnknown`) | `BYOKFileImport` (`FileFormatSniffer` magic bytes & binary check) | — | Fails cleanly with a readable error on the latest user turn; omitted gracefully on historical turns. |

---

## 3. Provider-Aware Sending Behavior

`AttachmentPreparation.prepare(conversation:kind:capabilities:backend:)` runs in [ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift) on an in-memory conversation copy **before** `ChatContextBuilder.build`:

| Attachment Type | Target Model / Provider | Wire Behavior |
| :--- | :--- | :--- |
| **Raw text / code / Markdown / CSV** | All 19 providers + custom endpoints | Decoded via `TextEncodingDetector`, normalized to UTF-8, and sent as inline text (`File: <name>\n\n<text>`). |
| **DOCX, PPTX, ODT, DOC (macOS), RTF, HTML, SRT, VTT, EPUB** | All 19 providers + custom endpoints | Extracted locally via `BYOKFiles` (using derived cache), rendered with metadata + section markers, and sent as `text/plain` UTF-8. |
| **PDF** | **Anthropic, OpenAI, Gemini, xAI** *(when `fileInput != .unsupported`)*, or any provider with explicit `fileInput == .supported` | Kept as **native `application/pdf`** (preserves charts, diagrams, and visual layout). |
| **PDF** | **DeepSeek, Groq, Mistral, Ollama, LM Studio, custom / text-only models** *(without native `fileInput`)* | Automatically extracted locally via `PDFKitAudio` (cached) and sent as page-labeled `text/plain` UTF-8. |
| **Audio** | **Gemini (`gemini-*`)** *(when `audioInput != .unsupported` and ≤ 14 MiB raw)* | Sent as **native audio** (`inlineData`, preserving tone, music, and speakers). |
| **Audio** | **All other 18 providers** *(plus >14 MiB or non-Gemini models like Gemma)* | Automatically transcribed on-device via Apple `Speech` (cached) and sent as timestamped `text/plain` UTF-8. |
| **Video** | **Gemini (`gemini-*`)** *(when `fileInput != .unsupported` and ≤ 14 MiB raw)* | Sent as **native video** (`inlineData`, with `.m4v` → `video/mp4` and `.mov` → `video/mov`). |
| **Video** | **All other 18 providers** *(plus >14 MiB or non-Gemini models like Gemma)* | Transcribes the audio track on-device via Apple `AVFoundation` + `Speech` (cached) and sends timestamped `text/plain` UTF-8 with an explicit *"Audio transcript only; visual video frames were not included."* note. |
| **Images** | Models with `imageInput != .unsupported` | Sent as-is if MIME is supported and byte count is within provider limit (**5 MB** on Anthropic; **20 MB** elsewhere). Otherwise auto-downscaled/recompressed to JPEG in memory for that request only. |
| **Images** | Text-only models (`imageInput == .unsupported`) | Rejected on the latest user turn; omitted with an inline placeholder note on historical turns. |

### Mid-Chat Model Switching & Multi-Turn Behavior
- Because preparation runs per turn from original blobs (plus derived cache), switching mid-chat from Claude (native PDF) to DeepSeek or Ollama automatically extracts and caches the earlier PDF on the next turn so the new model can read it.
- Because prepared text attachments are materialized before `ChatContextBuilder.build`, token budgeting uses **actual extracted UTF-8 token counts** rather than a flat `2,048`-token binary estimate.
- Cancelling a turn (`Task.cancel()`) propagates cancellation cleanly into `PDFDocumentReader` and `EPUBDocumentReader`.

---

## 4. Prompt Framing & Document Metadata

All five provider adapters prepend `File: <filename>\n\n` before inline text attachments. For extracted documents, `AttachmentPreparation` renders a compact metadata header (from `ExtractedDocument.promptMetadataHeaderLines()`) followed by labeled structural sections:

```text
File: focus-handbook.epub

Title: Focus Handbook
Author: Jane Doe
Publisher: BYOK Press
Language: en
Chapters: 2

--- Chapter 1: Building Habits ---
...

--- Chapter 2: Deep Work ---
...
```

- **Metadata fields emitted when present:** `Title` (omitted when blank, `"Untitled"`, or identical to filename), `Author`, `Publisher`, `Language`, `Subject`, `Pages` (PDF), `Chapters` (EPUB), `Slides` (PPTX), `Duration` (Audio/Video).
- **Coverage & extraction notes:** Non-fatal warnings with codes `.ocrUsed`, `.emptyPages`, `.fixedLayout`, `.partialContent`, or `.truncated` are appended as `Note: ...` lines so models know when OCR ran, pages were empty, or content was truncated.

---

## 5. Limits & Validation Boundaries

| Guardrail | Default Limit | Enforced By |
| :--- | ---: | :--- |
| Maximum attachments per message | **8** | `AttachmentPreparation.validateBeforeSend`, `ModelRequestPolicy.validateAttachments` |
| Maximum total attachment bytes per message | **40 MB** | `AttachmentPreparation.validateBeforeSend`, `ModelRequestPolicy.validateAttachments` |
| Maximum single-file input size | **20 MB** | `FileImportOptions`, `DocumentExtractionOptions`, `LibraryStore`, `ModelRequestPolicy` |
| Gemini native `inlineData` audio/video cap | **14 MiB** *(~18.7 MiB base64)* | `AttachmentPreparation.maxGeminiInlineMediaBytes` (larger 14–20 MiB clips fall back to local transcription to stay within Gemini's 20 MB HTTP request cap) |
| Anthropic wire image byte cap | **5 MB** | Auto-fitted by `AttachmentPreparation`; strict wire check in `ModelRequestPolicy` |
| Max archive entry / expanded bytes / entry count | **32 MiB** / **128 MiB** / **2,048** | `DocumentExtractionOptions` (`TextExtractor` / `EpubKit`) |
| Max extracted characters per document | **2,000,000** | `DocumentExtractor` (truncates cleanly and adds `.truncated` warning) |

### Unified Import & Pre-Send vs. Wire Validation
- **Unified platform import (`BYOKFileImport`):** Chat, Library, and Project file/photo importers on both iOS ([LibraryView.swift](../BYOKchat/Features/Library/LibraryView.swift), [ProjectViews.swift](../BYOKchat/Features/Chats/ProjectViews.swift), [ChatView.swift](../BYOKchat/Features/Chats/ChatView.swift)) and macOS ([MacAttachmentSupport.swift](../BYOKmac/App/MacAttachmentSupport.swift), [MacLibraryView.swift](../BYOKmac/App/MacLibraryView.swift), [MacProjectsView.swift](../BYOKmac/App/MacProjectsView.swift)) route through `FileImporter`, `ImageNormalizer`, and `FileFormatSniffer` for canonical MIME detection, low-RAM `ImageIO` normalization (preserving PNG/JPEG/GIF/WebP within caps and normalizing HEIC/TIFF to JPEG with EXIF orientation), and consistent 20 MB/folder/empty-file validation. On iOS, the Photos picker accepts both photos and videos (validating the 20 MB cap on disk via `FileRepresentation` before reading bytes into RAM).
- **Pre-send (`AttachmentPreparation.validateBeforeSend`):** Run client-side on Send across both iOS ([ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift)) and macOS ([MacProviderModel+Attachments.swift](../BYOKmac/App/MacProviderModel+Attachments.swift)) to reject unsupported binaries, SVG images, missing modalities, and >20 MB / >8-file payloads via an alert while keeping Send clickable and preserving the user's draft and attachments for editing. Extractable documents, fallback PDFs, audio/video, and >5 MB raster images pass through to `ChatRuntime`.
- **Wire-level (`ModelRequestPolicy.validateAttachments` / `prepare`):** Validates final provider-ready requests inside `ChatContextBuilder` and every provider adapter after `AttachmentPreparation` has transformed attachments.

---

## 6. Derived Extraction Cache & Originals

- **Original blobs stay immutable:** Raw uploaded bytes in `files-v1/<id>` are never overwritten by image downscaling or text extraction.
- **Derived cache path:** `Application Support/BYOKchat/files-v1/derived/extracted/<blobID>--<cacheKey>.json` (schema version `ExtractedDocument.currentExtractorVersion = 4`).
- **Backup & storage behavior:**
  - Inherits `isExcludedFromBackup = true` from `files-v1/derived/` and is excluded from `.byokchat` backups.
  - Counted inside derived-cache storage by [StorageEnvironment.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageEnvironment.swift) (not double-counted as attachment bytes).
  - Automatically cleaned up by `FileAttachmentBlobStore.deleteIDs(_:)`, `sweepOrphanedDerivatives(validBlobIDs:)`, and `clearDerivedCache()`.
- **Disk-direct extraction:** `FileAttachmentBlobStore.blobFileURL(_:)` passes local disk URLs into `DocumentExtractor.extract(at:filename:mimeType:options:)` so `PDFKitAudio` and `EpubKit` read large files without redundant RAM copies while still dispatching on logical filename for extensionless UUID blobs.

---

## 7. Key Source & Test Files

- **Stateless File Package (`Packages/BYOKFiles`):**
  - [Package.swift](../Packages/BYOKFiles/Package.swift)
  - [FileFormatSniffer.swift](../Packages/BYOKFiles/Sources/BYOKFileImport/FileFormatSniffer.swift), [TextEncodingDetector.swift](../Packages/BYOKFiles/Sources/BYOKFileImport/TextEncodingDetector.swift), [ImageNormalizer.swift](../Packages/BYOKFiles/Sources/BYOKFileImport/ImageNormalizer.swift), [FileImportPolicy.swift](../Packages/BYOKFiles/Sources/BYOKFileImport/FileImportPolicy.swift), [BYOKFileError.swift](../Packages/BYOKFiles/Sources/BYOKFileImport/BYOKFileError.swift)
  - [DocumentExtractor.swift](../Packages/BYOKFiles/Sources/BYOKFiles/DocumentExtractor.swift), [ExtractedDocument.swift](../Packages/BYOKFiles/Sources/BYOKFiles/ExtractedDocument.swift), [DocumentExtractionOptions.swift](../Packages/BYOKFiles/Sources/BYOKFiles/DocumentExtractionOptions.swift)
  - Readers: [RawTextDocumentReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/RawTextDocumentReader.swift), [PDFDocumentReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/PDFDocumentReader.swift), [OfficeAndTextReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/OfficeAndTextReader.swift), [EPUBDocumentReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/EPUBDocumentReader.swift), [AudioDocumentReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/AudioDocumentReader.swift), [VideoDocumentReader.swift](../Packages/BYOKFiles/Sources/BYOKFiles/Readers/VideoDocumentReader.swift)
- **Core Integration (`Packages/BYOKchatProviderCore`):**
  - [AttachmentPreparation.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AttachmentPreparation.swift)
  - [ConversationTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationTypes.swift)
  - [AttachmentBlobStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AttachmentBlobStore.swift)
  - [ChatRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift)
  - [ModelRequestPolicy.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelRequestPolicy.swift)
- **Platform Import, Pre-Send & Tests:**
  - **iOS:** [LibraryView.swift](../BYOKchat/Features/Library/LibraryView.swift), [ProjectViews.swift](../BYOKchat/Features/Chats/ProjectViews.swift), [ChatView.swift](../BYOKchat/Features/Chats/ChatView.swift), [ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift), [ChatComponents.swift](../BYOKchat/Features/Chats/ChatComponents.swift), [LibraryThumbnailView.swift](../BYOKchat/Features/Library/LibraryThumbnailView.swift)
  - **macOS:** [MacAttachmentSupport.swift](../BYOKmac/App/MacAttachmentSupport.swift), [MacLibraryView.swift](../BYOKmac/App/MacLibraryView.swift), [MacProjectsView.swift](../BYOKmac/App/MacProjectsView.swift), [MacProviderModel+Attachments.swift](../BYOKmac/App/MacProviderModel+Attachments.swift)
  - **Tests:** `Packages/BYOKFiles/Tests/BYOKFileImportTests/`, `Packages/BYOKFiles/Tests/BYOKFilesTests/`, [AttachmentPreparationTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/AttachmentPreparationTests.swift), [ComposerTargetLabelFormatterTests.swift](../Tests/BYOKchatAppTests/ComposerTargetLabelFormatterTests.swift), [MacAttachmentWorkflowTests.swift](../Tests/BYOKmacTests/MacAttachmentWorkflowTests.swift)
