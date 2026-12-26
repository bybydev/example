# Proposal: Project Structure — Monorepo Package Layout

> [!WARNING]
> **Unapproved Architecture Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* repository and SwiftPM package reorganization (`Packages/BYOKchatProviderCore`, `Packages/BYOKSQLite`, `Packages/BYOKTelemetry`, etc.). None of the proposed package moves or new packages described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future layout when making decisions elsewhere in this repository. Always verify against the actual repository structure and source code.

> **Status:** Proposal only (draft — not implemented).
> **Scope:** Repository layout, local Swift packages (`Packages/`), iOS (`BYOKchat`), macOS (`BYOKmac`), XcodeGen ([project.yml](../../project.yml)), scripts, and CI workflows.

---

## Summary

Move `BYOKchatProviderCore` out of the repository root into `Packages/BYOKchatProviderCore` so every local Swift package lives under `Packages/` with a clear, one-way dependency hierarchy:

- **Keep the `BYOKchatProviderCore` module name for now** to avoid widespread import churn across `BYOKchat` (iOS), `BYOKmac` (macOS), and test targets.
- **Enforce a strict boundary:** domain packages under `Packages/` must **never** import `BYOKchatProviderCore`.
- **Keep bottom-layer shared packages minimal and concrete:** introduce thin, domain-agnostic infrastructure packages only when multiple packages genuinely share them—most concretely an anticipated `Packages/BYOKSQLite` wrapper once `BYOKLibrary` joins `ConversationSearchIndexStore` and `TelemetrySQLiteStore`—while deferring general shared domain primitives until needed.

---

## 1. Current State & Motivation

Today, local Swift packages are split across two locations:

- **Repository root ([Package.swift](../../Package.swift)):** defines the `BYOKchatProviderCore` package, containing:
  - `Sources/BYOKchatProviderCore/` (~80 files spanning providers, models, chat runtime, persistence, projects, library, memory, MCP, built-in tools, telemetry, usage analytics, and `BYOKCoreServices` composition)
  - `Sources/CSQLite/` (system library shim used by `ConversationSearchIndexStore` and `TelemetrySQLiteStore`)
  - `Sources/BYOKVoiceInput/` (voice input module with zero dependency on `BYOKchatProviderCore`)
  - `Tests/BYOKchatProviderCoreTests/` and `Tests/BYOKVoiceInputTests/`
- **`Packages/` directory:** holds standalone local packages starting with [Packages/BYOKChatRenderer](../../Packages/BYOKChatRenderer/Package.swift), with additional domain packages proposed (such as `Packages/BYOKLibrary` in [library-tools-proposal.md](./library-tools-proposal.md)).

### Why change it

1. **Misleading root layout:** Having `Package.swift` and `Sources/` at the repository root makes the repo look like a single Swift library with apps attached, rather than a multi-platform app monorepo (`BYOKchat` + `BYOKmac`) consuming local packages.
2. **Role clarity:** Despite its name, `BYOKchatProviderCore` is **not** a low-level leaf library—it is the higher-level shared application core and composition layer. Treating it as a peer package under `Packages/` (with a clear rule against downward imports) prevents domain packages from accidentally coupling back to app-level orchestration.
3. **Cleaner path for future extractions:** As standalone subsystems (voice input, library indexing, telemetry, renderer) live in `Packages/`, keeping `BYOKchatProviderCore` inside `Packages/` makes sibling dependencies uniform (`../BYOKTelemetry`, `../BYOKLibrary`, etc.) and keeps the repository root focused on apps and project tooling.

---

## 2. Target Architecture & Dependency Rules

```text
BYOKchat (iOS)        BYOKmac (macOS)          ← Platform app shells & UI
       \                 /
        ▼               ▼
   Packages/BYOKchatProviderCore               ← Shared app core & composition
     (name kept for now)                         (providers, runtime, stores, adapters)
        │        │        │
        ▼        ▼        ▼
  Packages/<Standalone Domain Packages>        ← Narrow, self-contained engines
  (BYOKChatRenderer, BYOKVoiceInput,             (NO dependency on BYOKchatProviderCore)
   future BYOKTelemetry, BYOKLibrary, ...)
                 │
                 ▼
  Packages/<Bottom-Layer Infrastructure>       ← Thin, domain-agnostic foundations
  (anticipated BYOKSQLite; deferred              (Foundation + system libs only)
   small shared primitives only if needed)
```

### Dependency Rules

| Consumer | Allowed Local Dependencies | Forbidden |
|---|---|---|
| `BYOKchat` (iOS) / `BYOKmac` (macOS) | `BYOKchatProviderCore`, any domain package in `Packages/` | — |
| `Packages/BYOKchatProviderCore` | Domain packages in `Packages/`, bottom-layer packages (`BYOKSQLite`, etc.) | App targets (`BYOKchat`, `BYOKmac`) |
| Domain packages (`BYOKChatRenderer`, `BYOKVoiceInput`, future `BYOKTelemetry`, `BYOKLibrary`, …) | Bottom-layer packages (`BYOKSQLite`, future shared primitives), external SPM deps | **`BYOKchatProviderCore`**, app targets, circular sibling deps |
| Bottom-layer packages (`BYOKSQLite`, deferred shared primitives) | Foundation / stdlib / system C libraries only | Everything else in the repo |

---

## 3. Proposed Repository Layout

```text
BYOKchat/
├── BYOKchat/                                  # iOS app target
├── BYOKmac/                                   # macOS app target
├── BYOKchatUITests/                           # iOS UI tests
├── Tests/
│   ├── BYOKchatAppTests/                      # iOS app unit tests
│   └── BYOKmacTests/                          # macOS app unit tests
├── Packages/
│   ├── BYOKchatProviderCore/                  # Moved from repo root (module name unchanged)
│   │   ├── Package.swift
│   │   ├── Package.resolved                   # If present
│   │   ├── Sources/
│   │   │   ├── BYOKchatProviderCore/
│   │   │   └── CSQLite/
│   │   └── Tests/
│   │       └── BYOKchatProviderCoreTests/
│   ├── BYOKVoiceInput/                        # Recommended Phase 1 split (already independent)
│   │   ├── Package.swift
│   │   ├── Sources/BYOKVoiceInput/
│   │   └── Tests/BYOKVoiceInputTests/
│   ├── BYOKChatRenderer/                      # Existing standalone package
│   ├── (anticipated) BYOKSQLite/              # Thin shared SQLite wrapper + single internal CSQLite shim
│   ├── (future) BYOKTelemetry/                # Extracted core telemetry engine
│   └── (future) BYOKLibrary/                  # Document indexing & retrieval engine
├── project.yml                                # XcodeGen spec (references Packages/*)
├── scripts/
├── ci_scripts/
├── docs/
└── .github/workflows/
```

---

## 4. Phased Migration Plan

### Phase 1 — Move `BYOKchatProviderCore` into `Packages/` (Zero Import Churn)

Move the root Swift package into `Packages/BYOKchatProviderCore/` without renaming the `BYOKchatProviderCore` module or changing Swift imports in app code.

**Scope of move:**
- Relocate root [Package.swift](../../Package.swift), `Sources/BYOKchatProviderCore/`, `Sources/CSQLite/`, and `Tests/BYOKchatProviderCoreTests/` into `Packages/BYOKchatProviderCore/`.
- Optionally split `Sources/BYOKVoiceInput/` and `Tests/BYOKVoiceInputTests/` into `Packages/BYOKVoiceInput/` in the same pass (it only imports Apple system frameworks and has zero dependency on `BYOKchatProviderCore`).
- Keep `Tests/BYOKchatAppTests/` and `Tests/BYOKmacTests/` at root `Tests/`, since they test the iOS and macOS app targets.

**Tooling & configuration updates required:**
1. **XcodeGen ([project.yml](../../project.yml)):**
   - Change `packages.BYOKchatProviderCore.path` from `.` to `Packages/BYOKchatProviderCore`.
   - If `BYOKVoiceInput` is split out, add `packages.BYOKVoiceInput.path: Packages/BYOKVoiceInput` and point the `BYOKVoiceInput` product entries on `BYOKchat`, `BYOKmac`, `BYOKchatTests`, and `BYOKmacTests` to it.
   - Update test source paths in `BYOKchatTests` (`Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests`, and `BYOKVoiceInputTests` path in both `BYOKchatTests` and `BYOKmacTests`).
   - Regenerate `BYOKchat.xcodeproj` via `xcodegen generate` (never edit `.xcodeproj` directly).
2. **CI workflows ([.github/workflows/](../../.github/workflows)):**
   - [fast-ci.yml](../../.github/workflows/fast-ci.yml) and [full-ci.yml](../../.github/workflows/full-ci.yml):
     - Replace `swift test` with `swift test --package-path Packages/BYOKchatProviderCore` (and `swift test --package-path Packages/BYOKVoiceInput` if split).
     - Update SwiftPM build cache paths (`.build` → `Packages/BYOKchatProviderCore/.build`, etc.) and `hashFiles(...)` keys for both SwiftPM and source-packages caches.
   - [release.yml](../../.github/workflows/release.yml) and [screenshots.yml](../../.github/workflows/screenshots.yml):
     - Update `hashFiles('project.yml', 'Package.swift')` cache keys to reference `Packages/BYOKchatProviderCore/Package.swift` (and sibling packages).
3. **Validation scripts ([scripts/](../../scripts)):**
   - [validate_model_catalog.py](../../scripts/validate_model_catalog.py): update default catalog path from `Sources/BYOKchatProviderCore/Resources/ModelCatalog.json` to `Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/ModelCatalog.json`.
   - [validate_mcp_server_catalog.py](../../scripts/validate_mcp_server_catalog.py): update `MCPServerCatalog.swift` and `Resources/MCPServerCatalog.json` default paths similarly.
4. **Ignore rules & docs:**
   - Confirm `.gitignore` covers `Packages/*/.build/` (current `.build/` pattern in [.gitignore](../../.gitignore) already matches nested `.build/` directories in Git).
   - Update path references in `README.md` and active design docs as needed.

---

### Phase 2 — Shared SQLite Foundation & Standalone Domain Packages

#### Anticipated Foundation: `Packages/BYOKSQLite`

With [library-tools-proposal.md](./library-tools-proposal.md) proposing a dedicated SQLite FTS5 index inside `Packages/BYOKLibrary`, the codebase would have **three SQLite stores across up to three packages**:

1. `ConversationSearchIndexStore` (in `Packages/BYOKchatProviderCore`)
2. `TelemetrySQLiteStore` (in `Packages/BYOKchatProviderCore`, or extracted into `Packages/BYOKTelemetry`)
3. Library passage / FTS5 index (in `Packages/BYOKLibrary`)

Today, `ConversationSearchIndexStore` and `TelemetrySQLiteStore` already duplicate ~150+ lines of nearly identical C-interop plumbing (`sqlite3_open_v2`, `sqlite3_busy_timeout`, WAL / `synchronous = NORMAL` / `temp_store = MEMORY`, backup-excluded directory setup, `.sqlite`/`-wal`/`-shm` footprint and corruption recovery, `BEGIN IMMEDIATE` transactions, `PRAGMA user_version` / `table_info`, `execute`, `prepare`, `stepDone`, typed `bind`/`column` helpers, and `sqlite3_destructor_type`). Without a shared wrapper, each SQLite-backed package would also need its own distinctly named system-library shim (`CSQLite`, `CBYOKLibrarySQLite`, `CBYOKTelemetrySQLite`) solely to avoid C-module name collisions.

Introducing a thin `Packages/BYOKSQLite` solves both cleanly:

- **Scope (~200–300 lines, zero external dependencies):**
  - Owns the single internal `CSQLite` system-library target (`libsqlite3`) so consumers never import `CSQLite` directly or duplicate modulemaps.
  - Exposes a minimal Swift 6 API (`SQLiteDatabase`, `SQLiteStatement`, `SQLiteError`) covering open/WAL configuration, corruption-recreation hooks, backup-excluded directory + footprint helpers, `BEGIN IMMEDIATE` transactions, `user_version`, prepared statement binding, and column readers.
- **Strict guardrails:**
  - **Not an ORM or query builder**—keep raw SQL explicit and readable.
  - **No shared database file or domain logic:** each consumer still owns its own `.sqlite` file, schema/migrations, FTS5 query logic, and retention/compaction rules (preserving the separation in [library-tools-proposal.md](./library-tools-proposal.md)).
  - **Dependency-clean:** depends only on `Foundation` and system `sqlite3`, so `BYOKchatProviderCore`, `BYOKLibrary`, and `BYOKTelemetry` can all import it without violating the package boundary rules.

#### Example Domain Extraction: `Packages/BYOKTelemetry`

With the no-upward-import rule in place, cohesive subsystems can be extracted cleanly from `Packages/BYOKchatProviderCore` one at a time.

Auditing `Sources/BYOKchatProviderCore/Telemetry/` shows how the boundary works in practice:

- **Move to `Packages/BYOKTelemetry` (7 core files + unit tests):**
  - `TelemetryConfiguration.swift`, `TelemetryPrivacy.swift`, `TelemetryAnalytics.swift` (already zero core deps)
  - `TelemetryEvent.swift`, `TelemetryDiagnostics.swift`, `TelemetryRecorder.swift`, `TelemetrySQLiteStore.swift`
- **Keep in `Packages/BYOKchatProviderCore` (3 domain emitter adapters):**
  - `ChatRuntimeTelemetry.swift`, `ChatToolTelemetry.swift`, `MCPTransportTelemetry.swift` (tightly coupled to `ChatConversation`, `ProviderError`, `MCPError`, `ChatBilling`, etc.)
- **Decoupling needed so `BYOKTelemetry` does not import `BYOKchatProviderCore`:**
  1. Replace the 5 typed ID wrappers (`ConversationID`, `ChatMessageID`, `ProviderID`, `ProviderAccountID`, `ModelID`) with `String?` inside `BYOKTelemetry` (SQLite and `TelemetryDailyRollup` already use plain strings), adding thin typed-ID convenience overloads in `BYOKchatProviderCore` if desired.
  2. Change `TelemetryRecorder.loadAnalytics` to accept `since startDate: Date?` and keep the `UsageAnalyticsRange` overload as an extension in `BYOKchatProviderCore`.
  3. Depend on `../BYOKSQLite` instead of root `CSQLite` (or, if `BYOKTelemetry` is extracted before `BYOKSQLite`, temporarily use a distinctly named system-library target like `CBYOKTelemetrySQLite`).
- **Wiring:** `Packages/BYOKchatProviderCore/Package.swift` adds `.package(path: "../BYOKTelemetry")`.

---

### Phase 3 — Future Small Shared Core & Optional Rename (Deferred)

- **Shared primitives package (only when needed):** If two or more domain packages under `Packages/` eventually need shared types (e.g. canonical ID wrappers, common error/redaction protocols, or clock/storage helpers), introduce a tiny bottom-layer package (e.g. `Packages/BYOKCorePrimitives`) with zero domain logic.
- **Optional rename of `BYOKchatProviderCore`:** Once domain extractions settle, `BYOKchatProviderCore` can optionally be renamed (e.g. to `BYOKAppCore` or `BYOKCore`) in a dedicated mechanical PR so its module name matches its orchestration role.

---

## 5. Open Decisions to Confirm Before Implementing

1. **`BYOKVoiceInput` timing:** Split `BYOKVoiceInput` into `Packages/BYOKVoiceInput` during Phase 1, or keep it bundled inside `Packages/BYOKchatProviderCore/Package.swift` temporarily?
2. **Package tests in Xcode schemes:** Keep compiling `BYOKchatProviderCoreTests` and `BYOKVoiceInputTests` inside the Xcode `BYOKchatTests` / `BYOKmacTests` targets (in addition to `swift test --package-path`), or run package tests exclusively via SwiftPM?
3. **Re-export policy for extracted packages:** When `BYOKchatProviderCore` depends on a newly extracted package whose types appear in its public API (e.g., `BYOKTelemetry`), should `BYOKchatProviderCore` use `@_exported import` to minimize app import churn, or should `BYOKchat` and `BYOKmac` explicitly link and import each package?
4. **`BYOKSQLite` timing:** Extract `Packages/BYOKSQLite` right before (or alongside) `Packages/BYOKLibrary` / `Packages/BYOKTelemetry` so all three SQLite stores share one `CSQLite` shim from the start, or introduce `BYOKSQLite` only after the second SQLite-backed package is in place?
