# Proposal: `BYOKFiles` — Shared Stateless File Processing & Provider-Aware Attachment Sending

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* `Packages/BYOKFiles` package and upgraded attachment-sending pipeline across `BYOKchatProviderCore`, iOS (`BYOKchat`), and macOS (`BYOKmac`). None of the proposed package targets, extractors, derived text caches, or provider-sending fallbacks described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

- **Status:** Proposal only (not implemented)
- **Scope:** New local package `Packages/BYOKFiles` (stateless), shared core (`Packages/BYOKchatProviderCore`), iOS (`BYOKchat` — primary focus), and macOS (`BYOKmac`)
- **Related Proposals:** [library-tools-proposal.md](./library-tools-proposal.md), [project-structure-proposal.md](./project-structure-proposal.md), [ios-share-extension-proposal.md](./ios-share-extension-proposal.md)

---

## Plain-English Summary

Before building stateful Library indexing and agentic document tools, upgrade how BYOK Chat **imports, extracts, normalizes, and sends files** across all 19 providers.

- **One stateless foundation (`Packages/BYOKFiles`):** Centralize file import validation, encoding detection, `ImageIO` image normalization/downscaling, and document extraction—wrapping the author's existing Swift packages (`PDFKitAudio`, `TextExtractor`, `EpubKit`) plus a raw text/code reader—with zero dependency on chat runtime, SQLite, or provider types.
- **Attachments "just work" on every model:** Stop rejecting common code files (`.swift`, `.ts`, `.rs`, `.toml`, `.sql`), UTF-16 Excel CSVs, Office documents (`.docx`, `.pptx`, `.odt`, `.rtf`), EPUBs, oversized photos on Anthropic, or PDFs on text-only / cheap / local models (DeepSeek, Groq, Ollama, LM Studio).
- **Direct stepping stone for `BYOKLibrary`:** Because `BYOKFiles` returns structured units (`page`, `slide`, `chapter`, `lineRange`) rather than one flat string, future stateful features—`BYOKLibrary` (SQLite FTS5 indexing & search), built-in tools, file creation/export, and an iOS Share Extension—can build directly on top of it without duplicating parsers or pulling in SQLite.

---

## 1. Current Baseline & Gaps in the Codebase

Inspecting the current attachment pipeline across [ConversationTypes.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationTypes.swift), [ModelRequestPolicy.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelRequestPolicy.swift), [ChatContextBuilder.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatContextBuilder.swift), [LibraryView.swift](../../BYOKchat/Features/Library/LibraryView.swift), and the five provider adapters shows six concrete limitations:

1. **MIME-only text detection breaks common code & config files:**
   - [LibraryImportSupport.readImportedFile](../../BYOKchat/Features/Library/LibraryView.swift) falls back to `application/octet-stream` whenever `UTType.preferredMIMEType` is `nil` (common on iOS for `.ts`, `.tsx`, `.rs`, `.go`, `.toml`, `.sql`, `.env`, `.log`, and some `.swift`/`.md` files).
   - `ChatAttachment.isTextLike` ([ConversationTypes.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationTypes.swift)) checks only `mimeType`, so `utf8Text` returns `nil`.
   - `ModelRequestPolicy` then treats the file as binary `.fileInput`: Anthropic rejects it (*"must be converted first"*), text-only models reject it, and OpenAI/Gemini receive raw base64 instead of readable text.
2. **Non-UTF-8 text files fail silently:**
   - `ChatAttachment.utf8Text` uses `String(data: data, encoding: .utf8)` only. UTF-16 or Windows-1252 `.csv`/`.txt` exports from Excel or Windows become unsendable binary blobs.
3. **DOCX, PPTX, ODT, RTF, HTML, and EPUB fail on almost all providers:**
   - Anthropic rejects any non-image, non-text file other than `application/pdf` ([ModelRequestPolicy.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelRequestPolicy.swift)).
   - Gemini (`inlineData`), OpenAI Chat Completions (`type: "file"`), OpenRouter, and local endpoints receive raw base64 binaries that most endpoints cannot parse.
4. **PDFs are blocked on models without native PDF support:**
   - DeepSeek, Groq, Mistral, Ollama, LM Studio, and text-only models cannot read PDFs today, even though local text extraction (+ Vision OCR for scans) makes PDFs usable across every provider.
5. **Oversized images fail instead of adapting to provider limits:**
   - `ModelRequestPolicy` rejects images over **5 MB** on Anthropic, while `LibraryImportSupport` preserves PNG/JPEG files up to 20 MB untouched. A 6 MB photo or screenshot fails instead of downscaling cleanly on send.
6. **Flat token estimates and raw full-file dumps:**
   - `ChatContextBuilder` estimates every non-`isTextLike` attachment (whether a 1-page receipt or a 200-page PDF) as a flat `2,048` tokens, and text files are dumped verbatim (`"File: \(filename)\n\n\(text)"`) with no pre-send extraction preview or truncation warning.
7. **Duplicated platform import helpers:**
   - iOS ([LibraryView.swift](../../BYOKchat/Features/Library/LibraryView.swift)) and macOS ([MacAttachmentSupport.swift](../../BYOKmac/App/MacAttachmentSupport.swift)) maintain separate image/file import helpers tied to `UIImage` / `NSImage`.

---

## 2. Architecture & Package Boundaries

Keep **`Packages/BYOKFiles`** strictly **stateless** at the bottom of the dependency graph, aligned with [project-structure-proposal.md](./project-structure-proposal.md). Higher-level domain packages and app targets depend downward on it.

```text
BYOKchat (iOS)          BYOKmac (macOS)         (Future iOS Share Extension)
        \                      /                             /
         ▼                    ▼                             /
       Packages/BYOKchatProviderCore                       /
       (ModelRequestPolicy, adapters,                     /
        AttachmentBlobStore, derived cache)              /
            /            |            \                 /
           ▼             ▼             ▼               /
  (Future) BYOKLibrary  Built-In Tools  Export/Share  /
  (stateful: SQLite     (future)                      /
   FTS5, scope, search)                              /
            \            |            /             /
             ▼           ▼           ▼             ▼
                 Packages/BYOKFiles  (stateless)
                 ├── Import & validation (UTType, encoding, safety limits)
                 ├── Images (ImageIO / CoreGraphics normalize & fit-to-bytes)
                 ├── Extraction (raw text/code, PDFKitAudio, TextExtractor, EpubKit)
                 └── (Deferred) Export & file creation (.md, .csv, .json, .pdf)
```

### Responsibility Split

| Owner | Responsibilities | Explicitly Excluded |
|---|---|---|
| **`Packages/BYOKFiles`** | • Format sniffing & text/encoding decoding (UTF-8, UTF-16, Windows-1252, Latin-1, binary rejection)<br>• Cross-platform `ImageIO`/`CoreGraphics` image normalization & max-byte/dimension downscaling<br>• Document extraction via `PDFKitAudio`, `TextExtractor`, `EpubKit`, and a raw text/code/Markdown/CSV reader<br>• Structured `ExtractedDocument` output with addressable locations (`lineRange`, `page`, `slide`, `chapter`, `paragraph`) & warnings<br>• *(Later)* Stateless file creation and export builders | • No SQLite, FTS5, or persistent index state<br>• No `ChatAttachment`, `LibraryEntry`, `ConversationID`, `ProviderKind`, or `ModelRequestPolicy`<br>• No Anthropic/OpenAI/Gemini-specific size limits or wire formats<br>• No `UIKit` or `AppKit` imports |
| **`Packages/BYOKchatProviderCore`** | • Provider-aware send decisions: native PDF/image vs. `BYOKFiles` extracted text<br>• Provider-specific caps (e.g., requesting `maxBytes: 5_000_000` for Anthropic images)<br>• Derived extraction cache under `files-v1/derived/` keyed by blob ID + extractor version (excluded from backups/sync)<br>• Prompt framing, token budgeting in `ChatContextBuilder`, and context-overflow checks | • No XML/ZIP/PDF/RTF/EPUB parsing code<br>• No duplicate platform image encoders |
| **Future `Packages/BYOKLibrary`** | • Stateful SQLite FTS5 indexing, passage chunking, revision tracking, scoped retrieval, and tool result shaping—calling `BYOKFiles` for extraction | • Does not duplicate format readers |

---

## 3. Package Layout & Dependencies

### SwiftPM Targets & Optional Two-Product Split

Start with one clean package at `Packages/BYOKFiles/Package.swift` targeting **iOS 26+** and **macOS 15+** (`swift-tools-version: 6.2`, Swift 6 language mode).

Optionally expose two library products from the same package so memory-constrained targets (such as a future [iOS Share Extension](./ios-share-extension-proposal.md)) can link lightweight import/image code without pulling in document extractors:

- **`BYOKFileImport`** *(zero external dependencies)* — file/security-scoped reading, size/folder/empty validation, UTType & encoding sniffing, `ImageIO` image normalization and downscaling.
- **`BYOKFiles`** *(re-exports or depends on `BYOKFileImport`)* — adds document extraction wrapping `PDFKitAudio`, `TextExtractor`, and `EpubKit`, plus future export/creation builders.

```text
Packages/BYOKFiles/
├── Package.swift
├── Sources/
│   ├── BYOKFileImport/
│   │   ├── FileImportPolicy.swift          # Size, folder, empty, filename checks
│   │   ├── TextEncodingDetector.swift      # UTF-8, UTF-16 BOM/heuristics, Win-1252, binary check
│   │   ├── FileFormatSniffer.swift         # UTType + extension + magic-byte classification
│   │   └── ImageNormalizer.swift           # ImageIO/CoreGraphics HEIC→JPEG & fit-to-maxBytes
│   └── BYOKFiles/
│       ├── DocumentExtractor.swift         # Unified facade + DocumentReader protocol
│       ├── ExtractedDocument.swift         # ExtractedDocument, ExtractedUnit, DocumentLocation, warnings
│       ├── Readers/
│       │   ├── RawTextDocumentReader.swift # Markdown, source code, JSON, YAML, CSV, logs (exact text)
│       │   ├── PDFDocumentReader.swift     # Wraps PDFKitAudio (cleanup: .minimal, OCR auto/never)
│       │   ├── OfficeAndTextReader.swift   # Wraps TextExtractor (DOCX, PPTX, ODT, RTF, HTML, SRT, VTT, DOC)
│       │   └── EPUBDocumentReader.swift    # Wraps EpubKit (spine chapters + TOC)
│       └── Export/                         # Deferred until a concrete export/creation feature needs it
└── Tests/
    ├── BYOKFileImportTests/
    └── BYOKFilesTests/
        └── Fixtures/
```

### Shared External Dependencies (Author's Packages)

Declare all three by **GitHub URL + pinned tag or exact commit** (never local `~/Developer/...` paths) so GitHub Actions CI resolves them reliably:

| Dependency | URL | Products Used | Compatibility Notes |
|---|---|---|---|
| **PDFKitAudio** | `https://github.com/hoangbkit/PDFKitAudio.git` | `PDFKitAudio` | Zero third-party deps; iOS 26+ / macOS 15+. Provides geometry-first multi-column/table layout, selective Vision OCR (with auto/Vietnamese detection), `cleanup: .minimal`, `semanticDocument`, and `toMarkdown()`. |
| **TextExtractor** | `https://github.com/hoangbkit/TextExtractor.git` | `TextExtractor` *(not `TextExtractorWeb`)* | iOS 26+ / macOS 15+; requires Swift 6.2 compiler for package resolution (matches `BYOKchatProviderCore`). Uses `ZIPFoundation >= 0.9.19` and pins `SwiftSoup == 2.13.6`. |
| **EpubKit** | `https://github.com/hoangbkit/EpubKit.git` | `EpubKit` | Swift 6.0+; iOS 26+ / macOS 15+. Uses `ZIPFoundation >= 0.9.20` and `SwiftSoup >= 2.13.5` (resolves cleanly alongside `BYOKchatProviderCore`'s pinned `ZIPFoundation 0.9.20` and `TextExtractor`'s `SwiftSoup 2.13.6`). |

---

## 4. Core Capabilities & Public API Design

### 4.1 Import, Text Sniffing & Image Normalization (`BYOKFileImport`)

- **Text & code sniffing:** Classify a file as text when **any** of the following hold (and no NUL/binary-control signature is found):
  1. `UTType` conforms to `.plainText`, `.sourceCode`, `.json`, `.xml`, `.yaml`, or `.commaSeparatedText`
  2. Extension is in a curated source/config/data set (`.md`, `.swift`, `.ts`, `.tsx`, `.js`, `.py`, `.rs`, `.go`, `.java`, `.kt`, `.c`, `.cpp`, `.h`, `.sql`, `.toml`, `.ini`, `.env`, `.sh`, `.zsh`, `.csv`, `.tsv`, `.log`, `.graphql`, `.proto`, `.dockerfile`, etc.)
  3. Byte sniffing decodes cleanly as UTF-8, UTF-16 (with BOM or conservative BOM-less heuristic), or Windows-1252 / ISO Latin-1 with printable character ratio above threshold.
- **Cross-platform `ImageNormalizer` (`ImageIO` + `CoreGraphics`):**
  - Normalizes HEIC/TIFF/BMP into JPEG while preserving valid PNG/JPEG/GIF/WebP when within bounds.
  - Exposes `fitImage(data:mimeType:maxBytes:maxPixelDimension:allowedMIMETypes:)` so `BYOKchatProviderCore` can automatically downscale/recompress oversized images to fit provider caps (e.g., Anthropic's 5 MB image limit) at send time without mutating the user's stored original in `files-v1/`.

### 4.2 Document Extraction (`BYOKFiles`)

Route each file to the right reader so **LLMs receive exact syntax for code/Markdown/data** and **clean structured text for rich document containers**:

| Format Group | Reader | Why |
|---|---|---|
| Plain text, Markdown, source code, JSON, YAML, CSV, TSV, logs | `RawTextDocumentReader` | Preserves exact indentation, Markdown syntax, code fences, and CSV delimiters (avoids `TextExtractor`'s speech-oriented Markdown rewriting). |
| PDF & scanned PDF | `PDFDocumentReader` (`PDFKitAudio`) | Configured with `cleanup: .minimal`, `extractCoverImage: false`, `retainNativeText: false`, `layout: .auto`, `ocr: .auto` (or `.never` when fast mode is requested). Emits one `ExtractedUnit` per page (`.page(index)`) with `.native` / `.ocr` / `.empty` provenance and optional Markdown rendering. |
| DOCX, ODT, PPTX, RTF, HTML, SRT, VTT, DOC (macOS) | `OfficeAndTextReader` (`TextExtractor`) | Uses `TextExtractor` with bounded archive limits (`maxInputBytes`, `maxExpandedArchiveBytes`, `maxArchiveEntryCount`), `includePPTXSpeakerNotes: false` by default, and surfaces `TextExtractionWarning.Code` warnings. |
| EPUB | `EPUBDocumentReader` (`EpubKit`) | Uses `EPUBParser().parseAsync(fileURL:)` directly against the blob URL (avoiding extra RAM copies on iPhone). Emits spine-ordered `.chapter(order)` units and preserves TOC metadata and DRM/fixed-layout diagnostics. |
| XLSX *(Phase 2/3)* | Future `SpreadsheetReader` | Add using shared `ZIPFoundation` (either in `TextExtractor` or `BYOKFiles`) once core formats are live. |

#### Proposed Public Output Model

```swift
public enum DocumentLocation: Codable, Sendable, Hashable {
  case lineRange(start: Int, end: Int)
  case page(Int)          // 1-based display index
  case slide(Int)         // 1-based slide index
  case chapter(Int)       // 1-based spine order
  case paragraph(Int)     // 1-based paragraph index
  case timestamp(String)  // SRT/VTT cue range
  case sheet(String)      // Future XLSX sheet name
}

public struct ExtractedUnit: Codable, Sendable, Equatable {
  public let location: DocumentLocation
  public let title: String?
  public let text: String
  public let provenance: ExtractionProvenance // .native, .ocr, .empty
}

public struct ExtractedDocument: Codable, Sendable, Equatable {
  public let format: ExtractedFormat
  public let title: String?
  public let units: [ExtractedUnit]
  public let warnings: [ExtractionWarning]
  public let estimatedTokenCount: Int

  public func renderForPrompt(filename: String, maxCharacters: Int?) -> RenderedDocumentText
}
```

Prefer passing **`fileURL: URL`** (from `FileAttachmentBlobStore`) into `DocumentExtractor.extract(at:filename:mimeType:options:)` whenever available, with a `Data` overload for in-memory fixtures and small payloads.

### 4.3 Export & File Creation *(Deferred)*

Reserve `Sources/BYOKFiles/Export/` for future stateless writers (e.g., Markdown/TXT/JSON/CSV generation, PDF export, or sanitized filename + atomic write helpers). Do **not** implement speculative creation APIs until a concrete feature (such as `library_create` or conversation PDF export) requires them.

---

## 5. Provider-Aware Sending Strategy (`BYOKchatProviderCore`)

Move attachment preparation into a single shared step before adapter serialization (alongside [ModelRequestPolicy.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelRequestPolicy.swift) and [ChatRuntime.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatRuntime.swift)):

| Attachment Type | Provider Supports Native Format? | Proposed Sending Behavior |
|---|---|---|
| **Images** (`PNG`, `JPEG`, `GIF`, `WebP`, `HEIC`) | Yes (`imageInput`) | Send native image. If format is unsupported by provider or size exceeds provider cap (e.g., Anthropic > 5 MB), call `ImageNormalizer.fitImage(...)` on the fly for the request only (original blob unchanged). |
| **Text / Code / Markdown / JSON / CSV** | Always (`textInput`) | Decode via `BYOKFileImport` (UTF-8 / UTF-16 / Windows-1252) and send as framed text block (`File: <name>`), with clear truncation notice only if explicitly requested or over a safety cap. |
| **PDF** | **Yes** (OpenAI Responses, Anthropic, Gemini, xAI — when model supports `fileInput`) | Default: send native PDF (preserves charts, diagrams, layout). Optional future toggle: *"Send as extracted text"* for token savings. |
| **PDF** | **No** (DeepSeek, Groq, Mistral, Ollama, LM Studio, text-only models) | Automatically extract text via `BYOKFiles` (`PDFKitAudio`) and send structured page-labeled text (`--- Page 1 ---`, ...) so **every provider** can read PDFs. If PDF is encrypted or image-only with OCR disabled/empty, return a clear actionable error. |
| **DOCX, PPTX, ODT, RTF, HTML, EPUB, SRT, VTT** | No (almost no LLM API parses these natively) | Always extract via `BYOKFiles` and send structured text with slide/chapter/section markers across **all 19 providers**. |
| **Unsupported binary** (e.g. `.zip`, `.dmg`, `.mp4`, encrypted archive) | No | Fail fast with a clear, human-readable message explaining why the file cannot be read rather than sending garbage base64. |

### Derived Extraction Cache (Avoiding Repeated Parsing)

Store extracted results as lightweight JSON under `files-v1/derived/extracted/` (alongside existing thumbnails in `files-v1/derived/`):

- **Cache key:** `<blobID>-<extractorVersion>-<optionsHash>.json`
- **Benefits:**
  1. Multi-turn conversations don't re-run `PDFKitAudio` / Vision OCR / `EpubKit` on every follow-up message.
  2. [ChatContextBuilder.swift](../../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ChatContextBuilder.swift) can read the cached `estimatedTokenCount` instead of guessing a flat `2,048` tokens for PDFs/DOCX/EPUBs.
  3. Completely rebuildable and excluded from `.byokchat` backups and future iCloud sync; cleared alongside thumbnail cache or via Settings.

---

## 6. Optional Future Improvements to Shared Packages

All three packages work out of the box for Phase 1–2 attachment sending. Two small optional enhancements could be made later in those repos when needed:

1. **`PDFKitAudio` (for future Library progressive OCR):** Add a page-range or per-page callback API (e.g. `parsePages(at:pageIndexes:)`) so indexing a 200-page scanned PDF on iPhone can save checkpoints page-by-page instead of waiting for a full `PdfBook`. Not required for direct chat attachments.
2. **`TextExtractor` (for spreadsheets):** Optionally add a lightweight `.xlsx` reader using `TextExtractor`'s existing `ZIPFoundation` dependency so both BYOK Chat and other apps gain Excel support from one place.

---

## 7. Phased Rollout (iOS-First)

### Phase 1 — `BYOKFileImport` + Smart Text & Image Sending (Highest Immediate ROI)
- Create `Packages/BYOKFiles` with the `BYOKFileImport` target (`TextEncodingDetector`, `FileFormatSniffer`, `ImageNormalizer`, `FileImportPolicy`).
- Wire `BYOKchatProviderCore` to use `BYOKFileImport`:
  - Fix `ChatAttachment.isTextLike` / text decoding so `.swift`, `.ts`, `.rs`, `.toml`, `.sql`, `.log`, `.md`, and UTF-16/Windows-1252 `.csv`/`.txt` work across all 19 providers.
  - Auto-downscale oversized images at send time (eliminating Anthropic 5 MB failures).
- Migrate iOS [LibraryImportSupport](../../BYOKchat/Features/Library/LibraryView.swift) to delegate file/image prep to `BYOKFileImport` (reducing `UIImage`-only code).

### Phase 2 — `BYOKFiles` Document Extraction + Provider Fallback & Cache
- Add the `BYOKFiles` target depending on pinned `PDFKitAudio`, `TextExtractor`, and `EpubKit`.
- Implement `RawTextDocumentReader`, `PDFDocumentReader`, `OfficeAndTextReader`, and `EPUBDocumentReader`.
- Add the derived extraction cache under `files-v1/derived/extracted/` and wire `ModelRequestPolicy` + `ChatRuntime` + `ChatContextBuilder` so:
  - DOCX, PPTX, ODT, RTF, HTML, SRT, VTT, and EPUB work across all 19 providers.
  - PDFs automatically fall back to `PDFKitAudio` extracted text on models without native PDF support.
  - `ChatContextBuilder` budgets extracted documents using real token counts instead of `2,048`.
- Update iOS attachment chips / composer feedback to surface extraction status (e.g., *"Extracting…"*, *"PDF · ~14k tokens (text)"*, or actionable warnings for encrypted/empty files).

### Phase 3 — Expansion & Reuse
- Add `.xlsx` extraction.
- Unify macOS [MacAttachmentSupport.swift](../../BYOKmac/App/MacAttachmentSupport.swift) onto `BYOKFileImport`.
- Reuse `BYOKFiles` directly from future `Packages/BYOKLibrary` (SQLite FTS5 indexing & `library_list`/`library_search`/`library_read` tools) and add `Export/` writers when concrete export/creation features are approved.

---

## 8. Verification Plan (CI & Manual iOS Checks)

- **Package unit tests (`swift test --package-path Packages/BYOKFiles` in manual CI):**
  - Text sniffing & encoding fixtures: UTF-8, UTF-16 LE/BE with and without BOM, Windows-1252 CSV, `.swift`/`.ts`/`.toml`/`.md` with `application/octet-stream` MIME, binary NUL rejection.
  - `ImageNormalizer`: HEIC/large PNG/large JPEG fit cleanly under `5_000_000` bytes without corrupting aspect ratio.
  - Document fixtures: digital PDF, scanned/empty PDF, DOCX with tables/headings, PPTX slides (speaker notes off), ODT, RTF, HTML, SRT/VTT, EPUB 2/3, malformed/oversized ZIP rejection.
- **Core integration tests (`BYOKchatProviderCoreTests`):**
  - Anthropic accepts `.swift`, `.docx`, `.epub`, and a 7 MB PNG (auto-downscaled to < 5 MB) while still sending native PDFs.
  - DeepSeek / Ollama / text-only models receive `PDFKitAudio`-extracted text for PDFs and `TextExtractor`/`EpubKit` text for Office/EPUB files.
  - Derived extraction cache hits on turn 2 without re-parsing, and `ChatContextBuilder` uses real extracted token estimates.
  - Clear errors for encrypted PDFs, DRM EPUBs, and unsupported binaries (`.zip`, `.mp4`).

---

## 9. Open Decisions to Confirm Before Implementing

1. **Product split:** Start with two products (`BYOKFileImport` + `BYOKFiles`) from day one, or start with a single `BYOKFiles` product and split `BYOKFileImport` only if/when an iOS Share Extension target is added?
2. **PDF sending mode on native-PDF providers (OpenAI / Anthropic / Gemini):** Always prefer native PDF when supported (recommended default), or also expose a per-attachment toggle *"Send as extracted text"* in v1 for users who want lower token bills on text-heavy PDFs?
3. **OCR on direct PDF attachments:** Run `PDFKitAudio` with `ocr: .auto` automatically when a scanned PDF is sent to a text-only model (convenient, may take a few seconds on multi-page scans with a cancel button), or prompt before running OCR on PDFs over N pages?
4. **Oversized extracted text behavior:** If a user attaches a 2 MB `.csv` or 300-page `.epub` whose extracted text exceeds the selected model's context window, reject cleanly with a clear token count + suggestion (until `BYOKLibrary` on-demand tools exist), or offer an opt-in *"Send first N tokens"* truncation option?
