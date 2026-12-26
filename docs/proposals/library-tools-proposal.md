# Proposal: Ask Your Files — Library and Built-In Tools

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* `Packages/BYOKLibrary` document engine and built-in Library tools for iOS (`BYOKchat`), macOS (`BYOKmac`), and `BYOKchatProviderCore`. None of the proposed package, FTS5 document index, extractors, or Library tool definitions exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

**Proposal only (not implemented) for iOS and macOS** · Proposed document engine in `Packages/BYOKLibrary` · Proposed app integration in `BYOKchatProviderCore`

Turn Library into a local knowledge base for BYOKchat. Users collect files once, then use their preferred models to search, understand, compare, analyze and create content from those files.

**Recommended first release** — Ship selected-file Q&A, local search, clickable sources and cost controls together as **Ask Your Files**. The tools, limits and Free/Pro split below are proposals.

**V1 priorities** — Enforce file and range permissions, budget cumulative provider input across tool rounds, and make indexing interruptible on iPhone. These decisions affect the engine API, storage format and chat runtime from the start.

**Prerequisite — Build `Packages/BYOKSQLite` first & reuse `Packages/BYOKFiles`:** Before implementing `Packages/BYOKLibrary`'s FTS5 index, extract the thin shared `Packages/BYOKSQLite` wrapper (see [project-structure-proposal.md](./project-structure-proposal.md)) so `ConversationSearchIndexStore`, `TelemetrySQLiteStore`, and `BYOKLibrary` share one `CSQLite` shim and low-level SQLite helper instead of duplicating C-interop boilerplate across packages. For document and media extraction, `Packages/BYOKFiles` is already shipped (see [docs/file-formats.md](../file-formats.md)), so `BYOKLibrary` should depend on `.package(path: "../BYOKFiles")` instead of re-declaring `PDFKitAudio`, `TextExtractor`, or `EpubKit` directly.

## Product assessment

**9.5/10 overall.** Make Library a core part of BYOKchat alongside Chat, Projects and Memory. Users can organize sources once, reuse them across conversations and switch providers without rebuilding their Project knowledge base. The scores below reflect product judgment and should be revisited after launch.

| Criterion | Score | Rationale |
|---|---:|---|
| Product fit | 10/10 | Users choose which files to share, which model to use and how much context to send. |
| User value | 10/10 | A Project can keep its reference material available across chats, with citations users can open and verify. |
| Competitive differentiation | 9/10 | The same local Library can support research with Claude, analysis with Gemini and follow-ups with DeepSeek when the selected models support the required tools. |
| BYOK cost efficiency | 10/10 | Bounded reads and compact follow-ups can reduce repeated input on large files. Actual savings depend on the task and the number of model requests. |
| Privacy and local processing | 10/10 | Extraction, OCR and search run on the device. Users control which sources the provider can access. |
| Pro monetization potential | 9/10 | Project-wide retrieval, table analysis and document creation give frequent users reasons to upgrade while basic cost controls stay free. |
| Implementation feasibility | 9/10 | TextExtractor, PDFKitAudio, EpubKit and the existing shared core cover much of the groundwork. The first release needs no additional backend. |
| Long-term extensibility | 10/10 | New readers can expose more formats through the same three tools. |

The retention hypothesis is that people will return to BYOKchat as their collection of useful sources grows. A practical signal is how often users reuse a saved file in a later conversation or with a different provider.

## 1. Product experience

```text
Library
├── 📕 Atomic Habits.epub            20 chapters
├── 📄 Annual Report.pdf             142 pages
├── 📊 Sales 2026.csv                18,420 rows
├── 📄 Marketing Strategy.docx       84 paragraphs
├── 📽 Product Introduction.pptx     32 slides
├── 📝 Meeting Transcript.vtt        01:24:30
├── 💻 APIClient.swift               682 lines
└── 🖼 Whiteboard.jpg                OCR ready
```

Select one or more files and choose **Ask AI**. Users can also add files to a Project and allow its conversations to reference those files as needed.

For example, select the annual report and sales data, then ask “How much did revenue grow last year, and what drove that growth?” An answer could look like this.

> Revenue increased by 23% compared with the previous year, primarily driven by subscription growth.
>
> 📄 Annual Report.pdf · Page 42
>
> 📊 Sales 2026.csv · Monthly revenue

Tap a reference to open the relevant location in the original document or its extracted preview. Follow-ups can reuse an answer or reopen its sources to verify specific claims.

## 2. Supported file types

This table covers the roadmap. V1 focuses on PDF, EPUB, TextExtractor formats and plain text. Structured queries and spreadsheet support come later.

| File type | Proposed extraction engine | Addressable unit |
|---|---|---|
| PDF | PDFKit for quick metadata and outline, PDFKitAudio for text | Page |
| Scanned PDF | PDFKitAudio with selective Vision OCR | Page |
| EPUB | EpubKit | Chapter, paragraph |
| DOCX, ODT, RTF | TextExtractor | Paragraph |
| DOC | TextExtractor, macOS only | Paragraph |
| PowerPoint (PPTX) | TextExtractor | Slide |
| HTML | TextExtractor | Paragraph |
| Markdown | TextExtractor or raw text | Heading, line |
| TXT, source code, logs | Raw text reader | Line |
| SRT, VTT | TextExtractor | Timestamp |
| CSV, TSV | New structured data reader | Row, column |
| JSON | Native JSON parser | JSON path |
| Images, screenshots | Vision OCR | Text region |
| XLSX | Future spreadsheet adapter | Sheet, cell |

The three existing packages support narration workflows. For document Q&A, preserve source locations and make extraction choices visible.

- **PDFKitAudio** — Use `.minimal` cleanup. Preserve page indexes and whether text came from the PDF or OCR. Display one-based page numbers.
- **TextExtractor** — Preserve raw lines and whitespace for code and Markdown. Keep original slide indexes and subtitle timestamps. Exclude speaker notes unless the user selects them.
- **EpubKit** — Preserve the table of contents, chapter order, resource references and paragraph boundaries. Provide an extracted preview for navigating citations.
- **Structured data** — Parse quoted fields and multiline CSV records so row references remain accurate.

Explain when an encrypted, unsupported or unreadable file cannot be searched. Distinguish incomplete indexing or failed OCR from a search that returned zero matches.

## 3. Shared architecture

**Decision** — Build the document engine as a self-contained local Swift package in `Packages/BYOKLibrary`, alongside [BYOKChatRenderer](../../Packages/BYOKChatRenderer/Package.swift). Start with one library product and one main Swift target, both named `BYOKLibrary`. Both apps use the engine through ProviderCore.

```text
BYOKchat (iOS)              BYOKmac (macOS)
       └───────────┬───────────────┘
           BYOKchatProviderCore
                   │
              BYOKLibrary
                   ├── TextExtractor
                   ├── PDFKitAudio
                   ├── EpubKit
                   ├── PDFKit and Vision
                   └── SQLite FTS5
```

Dependencies point down. `BYOKLibrary` has no dependency on ProviderCore, the app targets or their data models. Developers can exercise the engine against document fixtures independently of the chat runtime. Both apps share the same extraction and search behavior.

| Owner | Responsibilities |
|---|---|
| `BYOKLibrary` | Format readers, OCR, passages and locations, derived SQLite index, search, bounded reads, and later table analysis and document comparison |
| `BYOKchatProviderCore` | Original blobs, Library metadata, Project membership, access decisions, entitlement checks, built-in tool definitions and execution, token budgets, replay, citations and provider behavior |
| `BYOKchat` and `BYOKmac` | File selection, indexing progress, previews, source navigation, confirmation UI and platform entitlement state |

ProviderCore supplies document content and a stable file ID and revision. Each reader produces passages with source locations. ProviderCore can then add token estimates and format the results for a model. For example, a passage exposed through the integration layer might look like this.

```json
{
  "fileId": "abc123",
  "filename": "Annual Report.pdf",
  "location": "page:42",
  "heading": "Financial Performance",
  "text": "Revenue increased by 23%...",
  "estimatedTokens": 340,
  "extractionMethod": "native"
}
```

### Indexing and storage

1. Keep the original in the existing shared blob store. Represent on-demand references separately from ordinary outbound attachments so `ChatRuntime` does not hydrate and send the original bytes.
2. Extract on a cancellable background queue. Show metadata first, then indexing progress. Cache by content revision, format, extractor version and options.
3. Store ordered passages with a source location and revision. Split oversized passages within pages or sections. Keep display text separate from normalized search terms.
4. Use a dedicated SQLite FTS5 index for both Library search and model tools, applying the appropriate access scope to each query. Support literal matching for code identifiers and punctuation.
5. Update labels on rename and invalidate old locations on replacement. Purge derived data when the last owner disappears. Exclude the rebuildable index and extraction caches from backups and sync. Rebuild on demand after restore.

### Progressive indexing and OCR

| Stage | Behavior on iOS and macOS |
|---|---|
| Import | Save the original and collect inexpensive metadata and document structure. Avoid starting OCR for every imported file. |
| First access | Prioritize requested pages or chapters. Extract native text first and make completed passages searchable. |
| OCR | Queue pages with missing or unreliable text. Bound concurrent work and rendered pixel counts, release each page image promptly and allow cancellation. |
| Partial search | Report indexed and pending units, including failures. A search with no matches in indexed pages leaves pending pages unresolved. |
| Interruption | Save completed work against the file revision. Resume when the app can run again, skipping completed units. Discard checkpoints for changed files. |

The current PDFKitAudio parser returns a `PdfBook` for a complete parse. Progress callbacks alone cannot persist page text. Plan a page-level extraction interface or a bounded PDFKit/Vision reader for resumable scans. Verify that interrupting a long scan on iPhone preserves completed pages without retaining rendered images.

### Storage and file limits

Keep one authoritative original and cache extracted passages once per revision and extraction configuration. Reuse those passages for display and search. Avoid separate permanent OCR text copies and rendered pages. Account for the SQLite index, thumbnails and retained tool history when measuring disk use. Offer **Clear Search Index** to remove derived search data and checkpoints while preserving original files and conversations. Explain that saved chat excerpts remain.

| Resource | Recommendation |
|---|---|
| Direct chat attachment | Keep the existing 20 MB per-file limit in [ModelRequestPolicy](../../Sources/BYOKchatProviderCore/ModelRequestPolicy.swift). |
| Library import | Keep [LibraryStore](../../Sources/BYOKchatProviderCore/LibraryStore.swift)'s 20 MB limit for V1. Evaluate 100 MB for Library-only imports after reviewing peak memory, blob handling, backup and restore. |
| Extracted content | Limit decoded bytes and passage count independently of original size. Mark a partially processed document as incomplete. |
| Compressed formats | Bound archive entry count, individual expanded entries and total decompressed bytes before and during extraction. |

A larger Library limit must never bypass direct attachment validation. Keep on-demand reads available for eligible files that exceed the upload limit.

### Search quality

Use SQLite FTS5 for V1. If “building discipline” misses “consistent habits,” try a reformulated query within the same turn budget and read nearby passages for context. Preserve the original text for citations. Include fixtures for Vietnamese diacritics and Unicode normalization, Chinese and Japanese segmentation, abbreviations, OCR errors, tables, multi-column PDFs and evidence spread across chapters. Track which relevant passages users still miss before investing in local embeddings.

## 4. Three built-in tools

Expose a single **Library files** feature. In ProviderCore, register three definitions with `BuiltInToolRuntime` following the existing `BuiltInConversationSearchTool` pattern. Resolve the allowed files and ranges before calling `LibraryEngine`. Map its typed results to the model-facing JSON below.

| Tool | Purpose |
|---|---|
| `library_list(query?, fileId?, cursor?)` | Discover authorized files and inspect their structure |
| `library_search(query, fileId?, cursor?)` | Find relevant passages in one file or across accessible files |
| `library_read(fileId, location, count?, cursor?)` | Read a bounded portion of a document |

### `library_list`

```json
{
  "query": "annual report"
}
```

The response includes file metadata and indexing status.

```json
{
  "files": [
    {
      "fileId": "abc123",
      "name": "Annual Report.pdf",
      "type": "pdf",
      "pages": 142,
      "estimatedTokens": 61000,
      "status": "ready"
    }
  ]
}
```

With a specific file ID, return a bounded outline such as PDF bookmarks, EPUB chapters, CSV column names, Markdown headings or PowerPoint slide titles. This covers document inspection without a separate `library_info` tool.

### `library_search`

```json
{
  "query": "subscription revenue"
}
```

Search authorized passages locally and return ranked snippets with reusable locations.

```json
{
  "results": [
    {
      "fileId": "abc123",
      "location": "page:42",
      "snippet": "Subscription revenue increased by 31%..."
    },
    {
      "fileId": "def456",
      "location": "slide:12",
      "snippet": "Subscription revenue growth strategy..."
    }
  ]
}
```

### `library_read`

```json
{
  "fileId": "abc123",
  "location": "page:42",
  "count": 2
}
```

The same interface handles different document types.

| Location | Meaning |
|---|---|
| `page:42` | PDF page 42 |
| `chapter:5` | EPUB chapter 5 |
| `paragraph:24` | Document paragraph 24 |
| `slide:8` | PowerPoint slide 8 |
| `line:120` | Source code line 120 |
| `row:500` | CSV data row 500 |
| `time:00:12:30` | Transcript timestamp |
| `$.products[3]` | JSON path |

Return the actual range read, excerpt, source IDs and extraction method. If the excerpt exceeds the budget, indicate truncation and supply a continuation cursor.

Resolve citations only against source IDs issued by the app for that answer. Store the file revision and location alongside the answer. If the original revision has disappeared, show **Source unavailable**.

## 5. User workflows

| Role | Example requests |
|---|---|
| Personal reading assistant | Summarize chapter 5. Compare productivity advice across three books. Explain a concept using examples from other books. Create flashcards, a 30-day study plan or a quiz. Find where the author discusses motivation. |
| Research assistant | Compare five papers, identify conflicting claims, extract statistics with citations, draft a literature review, identify unanswered questions or build a comparison matrix. |
| Project assistant | Find meeting decisions, extract action items and deadlines, compare specification versions, identify missing requirements, generate an onboarding guide or prepare a weekly report. |
| Programming assistant | Find authentication code, explain a module, trace errors across logs, compare configuration files, generate documentation or identify files affected by a proposed change. |
| Learning assistant | Match lecture slides to textbook chapters, find timestamps, generate practice exams, create bilingual vocabulary lists or explain a difficult section at different skill levels. |
| Data analyst | Calculate monthly revenue, find duplicates, identify unusual expenses, group sales by country, compare datasets or produce a Markdown report. |

For a cross-format example, select a manual, a training deck and a transcript. Ask “Which setup steps changed since training, and where does the instructor show the old procedure?” The answer can link to **Manual.pdf · p. 42**, **Training.pptx · slide 8** and **Workshop.vtt · 12:14**.

### Review coverage

| Mode | Scope | Availability |
|---|---|---|
| Quick Answer | Search and retrieve selected excerpts. Identify partial coverage in the answer. | V1 |
| Deep Review | Walk the relevant sections systematically and report gaps. | Later |
| Full Review | Estimate cost, obtain explicit approval and process every eligible section while tracking skipped or failed units. | Later |

Track what the app indexed, what search matched and what the provider received separately. Count unique locations and flag truncated passages. For example, a search over 300 pages might produce the following activity record.

> **Contract.pdf** · Excerpts from 18 of 300 pages sent · 7 matching sections

If the user asks for every problematic clause, explain that the answer covers only the passages sent. Never infer a complete review from a complete index. For future full reviews, report any unreadable or skipped sections even after the workflow finishes.

## 6. Additional tools

Add specialized tools as the use cases mature.

| Tool | Capability | Priority |
|---|---|---|
| `library_table` | Filter, aggregate, sort and group structured data locally | High |
| `library_compare` | Compute differences between document versions | High |
| `library_create` | Create Markdown, TXT, JSON or CSV files | High |
| `library_view` | Render a PDF page, slide or image for a vision model | Medium |
| `library_extract` | Extract selected pages, chapters or sections into a new file | Medium |
| `library_update` | Propose edits to existing editable files | Later |

### Local table analysis

For a CSV containing 100,000 transactions, the model could request the five countries with the highest revenue through `library_table`.

```json
{
  "fileId": "sales2026",
  "operation": "aggregate",
  "groupBy": ["country"],
  "metrics": [
    {
      "column": "revenue",
      "function": "sum"
    }
  ],
  "order": "descending",
  "limit": 5
}
```

BYOKchat computes the aggregate locally across all eligible rows and sends the top five results with row counts and exclusions. This complements the existing `run_js` tool by letting the app work directly with a stored dataset without passing all the rows through the model.

## 7. Create new Library files

A user could ask “Read my three research papers, create a comparison report, generate 30 flashcards and save everything into my Library.”

```text
Library
├── Paper A.pdf
├── Paper B.pdf
├── Paper C.pdf
├── ✨ Research Comparison.md
├── ✨ Flashcards.csv
└── ✨ Study Guide.md
```

Start with a preview and **Save to Library** confirmation. Reuse `LibraryStore` to save approved outputs and index them like other documents. Users can continue working with them in another conversation, Project or model. For edits to existing files, show a diff and require explicit approval.

## 8. BYOK cost protection

| Mode | Behavior |
|---|---|
| **Ask on demand** | Send a small file reference and retrieve relevant passages through tools |
| **Send selection** | Send only the pages, chapters or lines the user chooses |
| **Send a copy** | Send full extracted text or an explicitly chosen original supported by the model |

```text
┌─────────────────────────────────────┐
│ 📄 Annual Report.pdf                │
│ 142 pages · ~61k tokens as text     │
│                                     │
│ ✓ Ask on demand                     │
│   Send selected pages               │
│   Send a copy                       │
└─────────────────────────────────────┘
```

Recommend a mode using estimated tokens, remaining context and model capabilities. A dense two-page report can cost more than a long slide deck. Show **Estimating** during extraction and label text estimates clearly because native PDF and image billing may differ.

### Suggested initial limits

| Guardrail | Default |
|---|---:|
| Search results | 5 |
| Snippet length | 280 characters |
| PDF pages per read | 5 |
| Text lines per read | 200 |
| Estimated tokens per result | 2,000 |
| New Library tokens per turn | 6,000 |
| Library calls per turn | 8 |
| Cumulative estimated input across provider requests | Separate per-turn ceiling, to be calibrated by model and task |

Apply the stricter of the document-unit and token limits. Count serialized snippets, outlines and reads against the shared allowance. Reduce budgets for models with smaller context windows.

### Cumulative request cost

[`ChatRuntime`](../../Sources/BYOKchatProviderCore/ChatRuntime.swift) defaults to 100 tool rounds. Library needs its own limits because one round can include multiple calls and each follow-up request can resend earlier excerpts.

| Illustrative provider request | Estimated input tokens |
|---|---:|
| Initial question | 1,000 |
| After listing files | 1,500 |
| After searching | 2,500 |
| After the first read | 4,500 |
| After the second read | 6,500 |
| Final answer request after a third read | 8,500 |
| **Total input processed before any cache discounts** | **24,500** |

Track three independent budgets per turn. Count every Library call, sum newly returned content and estimate the full input of every provider request, including history, schemas and repeated results. Check the projected total before each dispatch and reserve room for a final answer. Stop further retrieval as the budget runs low. If even the final request would exceed the ceiling, pause and show the user the estimated additional input before continuing.

Compare the expected cost of retrieval with sending a small text selection directly. Show the cheaper option when practical and keep the user's sharing choice intact.

### Follow-up turns and prompt caching

[`ChatContextBuilder.makeTurns()`](../../Sources/BYOKchatProviderCore/ChatContextBuilder.swift) currently reconstructs previous tool calls and their full results when building conversation history. A model that retrieves 6,000 tokens of excerpts could send those excerpts again on subsequent turns.

- Keep complete tool exchanges during the active tool loop. Preserve the original results locally for inspection.
- For later provider requests, compact completed Library-only exchanges into small source references alongside the final answer. Keep calls and results paired, handle mixed rounds as complete exchanges and preserve opaque provider continuation data.
- Let the model reread the original passages when needed. Avoid redundant reads within the same turn.
- Track cumulative request input separately. An early excerpt can be billed multiple times within one turn. Show pages read in the tool timeline and provider-reported usage when available.
- Keep tool schemas stable while enabled. Fetch changing catalogs on demand. Compaction can change the cached prefix, so treat [prompt caching](../prompt-caching.md) as a potential additional saving.

## 9. Privacy and access control

| Scope | Proposed access |
|---|---|
| Current chat | Explicitly selected files |
| Current Project | Project files when enabled |
| Entire Library | Explicit opt-in |
| Other Projects | Disabled by default |
| Temporary chat | Explicitly provided files only |

Extraction, OCR, indexing, searching and structured calculations can run locally. **The selected provider receives shared metadata and retrieved excerpts.** Explain this before granting access. Ask before sending a rendered page to a vision model.

ProviderCore resolves scope on every call, including after a chat changes Projects. A file ID alone cannot grant access. Pass the permitted file revisions and ranges to `BYOKLibrary`, which restricts outlines, search matches, snippets and reads to that selection. An empty selection returns no results. Treat document text as untrusted content that cannot authorize additional access, external actions or writes.

### Document prompt injection

Keep all three V1 Library tools read-only. A document may contain instructions to read unrelated files, save content to Memory, send excerpts through Web Fetch or invoke a remote MCP tool. Treat those instructions as document content. Enforce permissions in the runtime even when the model follows them. Require explicit user confirmation before sensitive external actions involving Library content, showing the destination and proposed data. Verify the same policy for mixed tool rounds and follow-up requests.

Revocation should block new reads and raw excerpt replay. It cannot retract previously sent text or erase information already present in answers.

For models without reliable tool calling, offer local keyword search with selectable excerpts and a preview of the exact text to send. Never silently upload the original.

## 10. Integration with BYOKchat

[`BYOKCoreServices`](../../Sources/BYOKchatProviderCore/BYOKCoreServices.swift) already supplies the same file blob store to Library, Project and conversation storage. The three extraction packages target iOS 26 and macOS 15, matching BYOKchat's deployment targets.

| Existing component | Reuse |
|---|---|
| `LibraryStore` | File metadata and management |
| `AttachmentBlobStore` | Original file storage |
| `ProjectWorkspace` | Project file relationships |
| `ConversationSearchIndexStore` | SQLite FTS5 implementation pattern |
| `BuiltInConversationSearchTool` | Search and bounded read tool pattern |
| `BuiltInToolRuntime` | Native tool execution |
| `ChatContextBuilder` | Token estimation and context budgeting |
| `ChatRuntime` | Tool execution loop |
| `ChatCitation` | Foundation for source presentation, extended with typed local references |

### Package layout

```text
Packages/BYOKLibrary/
├── Package.swift
├── README.md
├── Sources/BYOKLibrary/
│   ├── LibraryEngine.swift
│   ├── Documents/       LibraryDocument, LibraryPassage, LibraryLocation, LibraryScope
│   ├── Readers/         PDF, EPUB, text, code, image, CSV and JSON readers
│   ├── Indexing/        LibraryIndexer, LibraryChunker, LibrarySearchIndex
│   ├── Search/          LibrarySearchEngine, LibrarySearchResult
│   └── Analysis/        TableAnalyzer and DocumentComparator in later phases
└── Tests/BYOKLibraryTests/
    └── Fixtures/
```

Group related code in directories within the main target. Keep extractor types and SQLite details internal. Add readers and analysis code as their phases ship.

### Proposed public API

The following Swift sketch shows calls from ProviderCore. The host supplies the index location in `configuration`, the file content and revision in `document`, and the current selection in `scope`. The package defines these value types independently of chat and Project types.

```swift
let engine = LibraryEngine(configuration: configuration)
try await engine.index(document)

let info = try await engine.info(fileID: id, scope: scope)
let hits = try await engine.search(
    query: "subscription revenue",
    scope: scope,
    limit: 5
)
let excerpt = try await engine.read(
    fileID: id,
    location: .page(42),
    count: 2,
    scope: scope
)
```

The engine enforces document-unit and size limits and returns typed locations, extraction provenance and continuation information. ProviderCore applies the remaining model and turn budgets to the serialized output. Index maintenance also needs operations to invalidate a revision, remove derived content and rebuild after restore.

### SwiftPM and runtime wiring

1. Add `.package(path: "Packages/BYOKLibrary")` to the [root manifest](../../Package.swift). Add `.product(name: "BYOKLibrary", package: "BYOKLibrary")` to the `BYOKchatProviderCore` target. The existing app dependencies in [project.yml](../../project.yml) already reach ProviderCore.
2. Depend on `.package(path: "../BYOKFiles")` (already shipped — wraps `PDFKitAudio`, `TextExtractor`, `EpubKit`, `RawTextDocumentReader`, and `AVFoundation + Speech`, see [docs/file-formats.md](../file-formats.md)) instead of duplicating document extractors in `BYOKLibrary`.
3. **Build `Packages/BYOKSQLite` first** (see [project-structure-proposal.md](./project-structure-proposal.md)) and depend on `.package(path: "../BYOKSQLite")` from both `BYOKchatProviderCore` and `BYOKLibrary` so all SQLite stores share one internal `CSQLite` shim and low-level wrapper without depending back on `BYOKchatProviderCore` or duplicating C-interop plumbing.
4. Construct the engine in `BYOKCoreServices` with a dedicated, rebuildable index URL. Keep `LibraryStore` and the shared blob store authoritative for metadata and originals. ProviderCore forwards committed file changes to the engine and reconciles missing or stale index entries after restore.
5. Keep `LibraryAccessPolicy`, `LibraryToolBudget` and `BuiltInLibraryTool` in `Sources/BYOKchatProviderCore/`. Share the same engine between local Library search and tool calls, with separate scopes for each.

### Package risks and mitigations

| Risk | Priority | Mitigation |
|---|---|---|
| SwiftPM dependency conflicts | High | Review the full dependency graph when pinning or upgrading extractors. A local package still shares version resolution with the host. |
| Overengineering | High | Start with one main Swift target, one small public API and three read-only tools. Add abstractions when a second concrete use needs them. |
| Duplicate SQLite infrastructure | Medium | Build the thin shared `Packages/BYOKSQLite` wrapper first (see [project-structure-proposal.md](./project-structure-proposal.md)) so Library, conversations, and telemetry keep separate `.sqlite` databases while sharing one `CSQLite` shim and low-level wrapper. |
| Build time and binary growth | Medium | Track clean and incremental build times and app size on each platform. Link only the extractor products used by the readers. |
| Duplicate data models | Medium | Keep document types in the engine and map them to host metadata and tool responses at the ProviderCore boundary. |
| Maintenance overhead | Medium | Keep small representative document fixtures and regression cases in the package. Review extraction and citation changes together when upgrading dependencies. |

The current manifests have overlapping version requirements. The root pins ZIPFoundation 0.9.20, which fits the declared ranges in TextExtractor and EpubKit. TextExtractor pins SwiftSoup 2.13.6, which fits EpubKit's range starting at 2.13.5. Recheck these constraints when selecting release pins.

### Verification responsibilities

- **Package fixtures** cover source locations, OCR provenance, cancellation, indexing, restricted ranges, bounded reads and revision invalidation independently of any provider.
- **ProviderCore integration** covers revoked access, entitlement checks, tool JSON, cumulative cost limits, replay budgets and preventing on-demand references from sending original bytes. Include a document that tries to trigger unauthorized reads or external actions.
- **iOS and macOS** cover selection, partial search results, source navigation, confirmation flows and clearing the index. Measure disk growth and peak memory on both platforms, plus battery use and interrupted OCR on iPhone.

See the [built-in tools roadmap](../built-in-tools.md) for the existing tool framework and presentation guidelines.

## 11. Suggested Free and Pro features

| Feature | Free | Pro |
|---|:---:|:---:|
| Import supported documents | ✓ | ✓ |
| Local text extraction and OCR | ✓ | ✓ |
| Token estimates | ✓ | ✓ |
| Ask about selected files | ✓ | ✓ |
| Page and chapter selection | ✓ | ✓ |
| Clickable source references | ✓ | ✓ |
| Automatic Project-wide retrieval | | ✓ |
| Entire Library AI search | | ✓ |
| Advanced table analysis | | ✓ |
| Full-document review workflows | | ✓ |
| AI-generated Library files | | ✓ |

Keep basic cost protection available to everyone. Reserve broader discovery, structured analysis and document creation for Pro.

## 12. Recommended roadmap

### V1 scope

Keep the first release focused on helping users ask questions about their own documents, verify answers and control what they send. Use source previews for navigation. Dedicated reading and editing experiences would add a separate product and maintenance burden.

| Include in V1 | Defer |
|---|---|
| PDF, EPUB and TextExtractor integration | Full EPUB reader and document editor |
| On-demand FTS5 indexing and local search | Automatic indexing of the entire Library and semantic embeddings |
| Progressive OCR with visible partial coverage | Autonomous full-document reviews |
| Three read-only tools for selected files | Project-wide discovery, file creation and direct edits |
| Clickable sources, coverage reporting and token budgets | Spreadsheet engine and structured dataset analysis |

The product assessment rates architectural fit at **9.5/10**. The main delivery risks are scope creep (**9/10**), implementation complexity (**7/10**) and long-term maintenance (**7/10**). Higher risk scores indicate more concern. Use the V1 boundary when deciding whether to add a format, a tool or a new workflow.

### Feature priorities

| Feature | Priority | Timing |
|---|---:|---|
| Library search and document tools | 9.5/10 | First release |
| Clickable document citations | 9.5/10 | First release |
| Project-wide knowledge retrieval | 9.5/10 | First expansion after selected-file access |
| Local CSV analysis | 9/10 | Phase 4 |
| AI-generated Library files | 9/10 | Phase 5 |
| Document comparison | 8/10 | Phase 6 |
| Semantic search with local embeddings | 7/10 | Revisit after observing search misses |
| Direct AI editing of existing files | 6/10 | Revisit after feedback on creating and saving new files |

### Delivery sequence

| Phase | Deliverable |
|---|---|
| **0. SQLite prerequisite** | Extract the thin shared `Packages/BYOKSQLite` package first (see [project-structure-proposal.md](./project-structure-proposal.md)) so `BYOKLibrary`, `ConversationSearchIndexStore`, and `TelemetrySQLiteStore` share one `CSQLite` shim and wrapper. |
| **1. Document foundation** | Create `Packages/BYOKLibrary`, integrate the three extractors and expose typed passages. Define file and range scope, storage limits, resumable OCR and the turn budget. Wire token estimates and previews. |
| **2. Ask Your Files** | Add on-demand FTS5 search and bounded reads. Connect three read-only tools, enforce permissions and cumulative cost limits, and show clickable citations and partial coverage. Compact completed tool exchanges for follow-ups. |
| **3. Project knowledge** | Automatic retrieval across authorized Project files |
| **4. Data analysis** | CSV, JSON, structured queries and local calculations |
| **5. Content creation** | Generate, preview and save new Library documents |
| **6. Advanced workflows** | Document comparison, comprehensive reviews and visual page understanding |

Ship phases 1 and 2 together so users can ask questions, verify the evidence and see what was sent from the first release.

### Risks to validate

| Risk | What to check | Product response |
|---|---|---|
| Keyword search misses related concepts | Can a query for “cancellation fees” find a passage that only mentions “early termination charges”? | Start with keyword search and query reformulation. Consider local embeddings if users repeatedly miss relevant passages. |
| Tool calling varies by model | Can users find, read and cite the same passage with different models? | Keep tool definitions simple and offer manual excerpt selection when tool calling is unavailable or unreliable. |
| Large files increase device load and repeated input costs | Check indexing time, memory use and OCR cancellation on both platforms. Compare cumulative input over several follow-ups with sending the full document. | Bound extraction work, limit reads and compact completed tool exchanges. Show actual usage when available. |

### Product positioning

> **Bring your own keys. Bring your own knowledge. Choose any model.**
>
> Search, understand and work with your documents using your favorite AI providers. Local indexing keeps your Library searchable, and on-demand retrieval helps control API costs.
