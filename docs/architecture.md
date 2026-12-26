# Architecture & Repository Overview

Official architectural reference for BYOKchat across **iOS (`BYOKchat`)**, **macOS (`BYOKmac`)**, and local Swift packages under [Packages/](../Packages).

---

## 1. Repository Layout

```text
BYOKchat/
├── BYOKchat/                                  # iOS application (iOS 26.0+, Swift 6, iPhone)
├── BYOKmac/                                   # macOS application (macOS 15.0+, Swift 6, sandboxed AppKit/SwiftUI)
├── BYOKchatUITests/                           # iOS UI & screenshot tests
├── Tests/
│   ├── BYOKchatAppTests/                      # iOS app-level unit tests
│   └── BYOKmacTests/                          # macOS app-level unit tests
├── Packages/
│   ├── BYOKchatProviderCore/                  # Shared non-UI app core + BYOKVoiceInput + CSQLite
│   │   ├── Package.swift                      # swift-tools-version: 6.2 (Swift 6)
│   │   ├── Sources/
│   │   │   ├── BYOKchatProviderCore/          # Providers, ChatRuntime, stores, MCP, built-in tools, telemetry, portability
│   │   │   ├── BYOKVoiceInput/                # Shared Apple Speech voice input library product
│   │   │   └── CSQLite/                       # System libsqlite3 shim (FTS5 + telemetry)
│   │   └── Tests/
│   │       ├── BYOKchatProviderCoreTests/     # Core unit tests
│   │       └── BYOKVoiceInputTests/           # Voice input unit tests
│   ├── BYOKChatRenderer/                      # Shared block-virtualized native chat renderer
│   │   ├── Package.swift                      # swift-tools-version: 6.2 (Swift 6)
│   │   ├── Sources/
│   │   │   ├── BYOKChatRendererCore/          # Platform-agnostic CoreText/CoreGraphics engine
│   │   │   ├── BYOKChatRendererUIKit/         # iOS UICollectionView host
│   │   │   └── BYOKChatRendererAppKit/        # macOS NSTableView host
│   │   └── Tests/BYOKChatRendererCoreTests/
│   └── BYOKFiles/                             # Stateless file import, image normalization & document/media extraction
│       ├── Package.swift                      # swift-tools-version: 6.2 (Swift 6)
│       ├── Sources/
│       │   ├── BYOKFileImport/                # Zero-dep format sniffing, text decoding & ImageIO normalization
│       │   └── BYOKFiles/                     # DocumentExtractor (PDFKitAudio, TextExtractor, EpubKit, AVFoundation + Speech)
│       └── Tests/
│           ├── BYOKFileImportTests/
│           └── BYOKFilesTests/
├── project.yml                                # Single source of truth for XcodeGen (never edit .xcodeproj directly)
├── scripts/                                   # Catalog validators (model & MCP server) and screenshot helpers
├── ci_scripts/                                # Xcode Cloud pre/post archive hooks
├── .github/workflows/                         # Manual-only (workflow_dispatch) GitHub Actions CI
└── docs/                                      # Official documentation (+ docs/proposals/ for unapproved proposals)
```

---

## 2. Targets, Packages & Dependency Boundaries

Both app targets share bundle ID `com.hoangbkit.byokchat`, Swift 6 (`SWIFT_STRICT_CONCURRENCY: complete`), and the App Store sandbox (macOS enables `ENABLE_APP_SANDBOX: YES`, outgoing network, user-selected file read/write, and audio input; neither platform spawns local subprocesses).

```text
          BYOKchat (iOS)                      BYOKmac (macOS)
      (AppFoundation + UIKit)           (MacAppFoundation + AppKit)
          │            │                      │            │
          ▼            ▼                      ▼            ▼
BYOKChatRendererUIKit  │                      │   BYOKChatRendererAppKit
          │            │                      │            │
          ▼            │                      │            ▼
    BYOKChatRendererCore                      └──► BYOKChatRendererCore
    (decoupled from ProviderCore                   (swift-markdown, SwaTex)
     and app shell foundations)

                       ▼                      ▼
            Packages/BYOKchatProviderCore (Products: BYOKchatProviderCore, BYOKVoiceInput)
            (CSQLite, ZIPFoundation — zero UIKit/AppKit/AppFoundation/MacAppFoundation)
```

### External Dependencies
- **In [project.yml](../project.yml):**
  - Local `Packages/BYOKFiles` (`BYOKFileImport` linked directly by `BYOKchat`, `BYOKmac`, `BYOKchatTests`, and `BYOKmacTests`)
  - `AppFoundation` (`1.7.0`, iOS app shell/theme) and `MacAppFoundation` (`1.9.0`, macOS app shell/theme)
  - `HighlighterSwift` (`4.0.0`, code syntax highlighting injected into `BYOKChatRenderer`)
  - `BeautifulMermaid` (`1.0.4`, Mermaid diagram rendering injected into `BYOKChatRenderer`)
- **In [Packages/BYOKchatProviderCore/Package.swift](../Packages/BYOKchatProviderCore/Package.swift):**
  - Local `../BYOKFiles` (`BYOKFiles` document extraction & `BYOKFileImport`)
  - `ZIPFoundation` (`0.9.20`, `.byokchat` backup archives)
- **In [Packages/BYOKFiles/Package.swift](../Packages/BYOKFiles/Package.swift):**
  - `PDFKitAudio` (`1.2.1`), `TextExtractor` (`1.2.0`), `EpubKit` (`1.1.0`), and `ZIPFoundation` (`0.9.20`, tests)
- **In [Packages/BYOKChatRenderer/Package.swift](../Packages/BYOKChatRenderer/Package.swift):**
  - `swiftlang/swift-markdown` (`0.9.0`) and `PhraseHQ/SwaTex` (`0.6.0`)

---

## 3. Shared Composition Root (`BYOKCoreServices`)

[BYOKCoreServices.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BYOKCoreServices.swift) is the single platform-neutral composition root for both apps. Each app provides only its host storage policy ([AppStorageEnvironment.swift](../BYOKchat/App/AppStorageEnvironment.swift) / [MacStorageEnvironment.swift](../BYOKmac/App/MacStorageEnvironment.swift)) and Keychain vaults; `BYOKCoreServices` wires every shared actor identically:

| Layer | Core Services & Stores | Responsibilities |
| :--- | :--- | :--- |
| **Providers & Models** | `ProviderRegistry`, `ProviderWorkspaceStore`, `ModelCatalogStore`, `ProviderAccountManager`, `ProviderRuntime`, `RoutingStreamingRuntime` | 19 built-in providers + custom OpenAI-compatible accounts, 2-layer model catalog (`ModelCatalog.json`), wire adapters (OpenAI Responses, Anthropic Messages, Gemini GenerateContent, xAI Responses, OpenAI-Compatible), SSE streaming, and capability/pricing resolution ([ai-providers.md](./ai-providers.md)). |
| **Chat & Context** | `ChatRuntime`, `ChatContextBuilder`, `ConversationStore`, `ConversationSearchIndexStore`, `FileAttachmentBlobStore` | Turn lifecycle, prefix-stable request building ([prompt-caching.md](./prompt-caching.md)), sharded conversation persistence, SQLite FTS5 search, and deduplicated attachment blobs. |
| **Workspaces** | `ProjectWorkspaceStore`, `LibraryStore`, `MemoryStore` | Projects (instructions, defaults, files, presets, MCP inheritance), saved Library items, and Unified Memory ([memory.md](./memory.md)). |
| **Tools & MCP** | `BuiltInToolRuntime`, `ToolRuntime`, `MCPRemoteRuntime`, `MCPWorkspaceStore`, `MCPToolApprovalCenter`, `MCPElicitationCenter`, `MCPConversationToolRuntime` | Local sandboxed built-in tools ([built-in-tools.md](./built-in-tools.md)) composed with Streamable HTTP remote MCP servers, per-tool approval policies, and interactive elicitations. |
| **Telemetry & Billing** | `TelemetryRecorder`, `TelemetrySQLiteStore`, `UsageBilling`, `UsageAnalytics` | Local-only SQLite performance/error telemetry with privacy sanitization and daily rollups (remote product analytics is hard-disabled via `BYOKProductAnalyticsPolicy.isDisabled = true`). |
| **Portability** | `DataPortabilityService`, `ProjectAwareDataPortabilityService` | Transactional selective `.byokchat` ZIP backup/restore with best-effort sanitization and rollback ([backup-restore.md](./backup-restore.md)). |

> **macOS Temporary Quick Chat:** [MacChatSessionModel.swift](../BYOKmac/App/MacChatSessionModel.swift) constructs an isolated in-memory `ConversationStore`, `InMemoryAttachmentBlobStore`, `BuiltInToolRuntime` (no `MemoryStore`, no MCP), and `ChatRuntime` so temporary chats never write to disk or access saved memories.

---

## 4. Canonical Storage Layout & Secrets

Both iOS and macOS use identical relative paths under `Application Support/BYOKchat/` (owned by [StorageEnvironment.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageEnvironment.swift)) and identical Keychain service identifiers:

```text
Application Support/
├── BYOKchat/                                  # BYOKStorageEnvironment.rootDirectory
│   ├── providers-v1.json                      # Accounts, custom providers, discovered models
│   ├── model-catalog-v1.json                  # Refreshed model catalog overrides
│   ├── model-catalog-meta-v1.json             # Catalog sync metadata
│   ├── conversations-v1/                      # Sharded per-chat JSON files + index.json (+ .json.corrupt quarantine)
│   ├── projects-v1.json                       # Projects, memberships, prompts/tool presets, file refs
│   ├── library-v1.json                        # Library metadata
│   ├── mcp-servers-v1.json                    # Remote MCP servers, snapshots, per-chat configs
│   ├── memory-v1.json                         # Saved Memories + settings
│   ├── files-v1/                              # Immutable ID-keyed attachment & Library blobs
│   │   └── derived/                           # Regenerable thumbnail & extracted-text (`extracted/`) cache
│   ├── search-v1/
│   │   └── conversations-fts.sqlite           # Rebuildable SQLite FTS5 index (excluded from backup)
│   ├── Recovery/                              # Startup recovery metadata
│   └── ResetBackups/                          # Move-aside copies created on reset/recovery
└── com.hoangbkit.byokchat/
    └── Telemetry/
        └── telemetry.sqlite                   # Local SQLite telemetry & daily rollups (excluded from backup)
```

- **Keychain services (never exported in `.byokchat` backups):**
  - Provider credentials: `com.hoangbkit.byokchat.credentials`
  - MCP server credentials: `com.hoangbkit.byokchat.mcp.credentials`
- **Startup recovery (`BYOKStorageBootstrap` in [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift)):** Supports moving a broken workspace aside for manual recovery while recreating a clean workspace.

---

## 5. Build, Project Generation & CI

- **XcodeGen:** [project.yml](../project.yml) defines all targets (`BYOKchat`, `BYOKmac`, `BYOKchatTests`, `BYOKmacTests`, `BYOKchatUITests`) and schemes (`BYOKchat`, `BYOKmac`, `BYOKchatScreenshots`). Always edit `project.yml` and run `xcodegen generate` rather than editing `BYOKchat.xcodeproj` directly.
- **Catalog validation scripts:**
  - [validate_model_catalog.py](../scripts/validate_model_catalog.py) validates `Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/ModelCatalog.json`.
  - [validate_mcp_server_catalog.py](../scripts/validate_mcp_server_catalog.py) validates `Resources/MCPServerCatalog.json` and logo entries in `MCPServerCatalog.swift`.
- **GitHub Actions (all manually triggered via `workflow_dispatch`):**
  - [fast-ci.yml](../.github/workflows/fast-ci.yml) — selectable `target` (`All (iOS)` / `All (macOS)` / `All (Both)` / `BYOKFiles` / `BYOKChatRenderer` / `BYOKchatProviderCore` / `All Packages` / `BYOKchatTests (iOS)` / `BYOKmacTests (macOS)`) + optional `filter` for catalog validation, SwiftPM package tests, and XcodeGen/Simulator unit tests.
  - [full-ci.yml](../.github/workflows/full-ci.yml) — full package + app unit test suites and Release build validation.
  - [release.yml](../.github/workflows/release.yml) — unsigned Debug/Release archives (`iOS` / `macOS` / `both`).
  - [screenshots.yml](../.github/workflows/screenshots.yml) — automated iOS App Store screenshot capture.
- **Xcode Cloud:** [ci_pre_xcodebuild.sh](../ci_scripts/ci_pre_xcodebuild.sh) and [ci_post_xcodebuild.sh](../ci_scripts/ci_post_xcodebuild.sh) handle optional build-time `Info.plist` key injection and post-archive verification.

---

## 6. Official Feature Documentation Index

- [ai-providers.md](./ai-providers.md) — Supported cloud, local, and custom AI providers
- [file-formats.md](./file-formats.md) — Supported file formats, `Packages/BYOKFiles` extraction, image normalization, metadata framing, and provider-aware attachment sending
- [storage.md](./storage.md) — Canonical storage layout, schema versions, Keychain/SQLite, and **strict data migration guardrails**
- [chat-renderer.md](./chat-renderer.md) — Production native block-virtualized chat renderer (`Packages/BYOKChatRenderer`)
- [reasoning-timeline-design.md](./reasoning-timeline-design.md) — Reasoning & tool-call timeline visual/motion spec
- [built-in-tools.md](./built-in-tools.md) — Shipped local built-in client tools and runtime limits
- [mcp.md](./mcp.md) — Remote Streamable HTTP MCP servers, catalog, approvals, and elicitations
- [web-search.md](./web-search.md) — Native server-side web search across 6 providers
- [memory.md](./memory.md) — Unified Memory (Saved Memories + Pro Reference Past Chats)
- [library.md](./library.md) — Local Library store, deduplicated blob storage, thumbnails, and previews
- [prompt-caching.md](./prompt-caching.md) — Prefix ordering, provider cache controls, and cache billing
- [backup-restore.md](./backup-restore.md) — `.byokchat` backup format, selective restore, and resilience
- [local-notifications.md](./local-notifications.md) — iOS & macOS local notifications and deep-linking
- [declared-age-range.md](./declared-age-range.md) — Apple `DeclaredAgeRange` AB 1043 pass-through compliance
- [starter-preview.md](./starter-preview.md) — Starter Preview architecture (currently hard-disabled)

> Unapproved design and architecture proposals live separately in [docs/proposals/](./proposals/) (not current behavior or committed roadmap). Working scratchpads, reviews, and handoffs go in gitignored `tmp/`.
