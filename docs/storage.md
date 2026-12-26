# Storage, Schemas & Data Migration

Official documentation for local persistence, on-disk schemas, Keychain namespaces, SQLite databases, and migration safety across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> [!CAUTION]
> **CRITICAL WARNING FOR AI AGENTS — DATA MIGRATION SAFETY**
>
> **Stop and ask the user for explicit permission before making ANY change that can affect persisted user data or data migrations.**
>
> Existing users on iOS and macOS have real conversations, providers, projects, libraries, memories, MCP configurations, Keychain secrets, and `.byokchat` backups on disk. A silent breaking change to persistence can lock users out on startup, quarantine/corrupt chats, lose Keychain credentials, or break backup restores.
>
> **You MUST ask the user before:**
> - Changing any `currentSchemaVersion`, `currentReaderVersion`, `minimumReaderVersion`, `currentFormatVersion`, or SQLite `PRAGMA user_version`
> - Renaming, removing, or changing the type of any persisted `Codable` property, `CodingKeys` value, or persisted `enum` `rawValue`
> - Adding a **non-optional** `Codable` property to a persisted model without backward-compatible `decodeIfPresent` default decoding
> - Changing any filename, directory name, or root path in `BYOKStorageEnvironment` / `BYOKStorageLayout`
> - Changing any Keychain `kSecAttrService` / `kSecAttrAccount` identifier or `UserDefaults` key
> - Editing migration steps in `BYOKStorageBootstrap`, `ConversationStore`, `ConversationSearchIndexStore`, `TelemetrySQLiteStore`, or `.byokchat` backup/restore decoding
> - Changing tombstone retention, shard quarantine rules, or destructive reset / orphan-blob deletion behavior
>
> When in doubt, **treat any edit to a persisted struct, enum, store, or SQLite table as migration-sensitive and confirm with the user first.**

---

## 1. Host Environment & On-Disk Layout

Both iOS ([AppStorageEnvironment.swift](../BYOKchat/App/AppStorageEnvironment.swift)) and macOS ([MacStorageEnvironment.swift](../BYOKmac/App/MacStorageEnvironment.swift)) configure an identical `BYOKStorageEnvironment`, while [StorageEnvironment.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageEnvironment.swift) owns every canonical path beneath it (`BYOKStorageLayout`):

```text
Application Support/
├── BYOKchat/                                  # BYOKStorageEnvironment.rootDirectory
│   ├── providers-v1.json                      # Accounts, custom providers, discovered models
│   ├── model-catalog-v1.json                  # Cached 2-layer model catalog overrides
│   ├── model-catalog-meta-v1.json             # Model catalog sync metadata
│   ├── conversations-v1/                      # One JSON shard per conversation + startup index
│   │   ├── index.json                         # Startup list cache (rebuildable from shards)
│   │   ├── <conversationID>.json              # ConversationShardRecord (metadata + messages, no blob bytes)
│   │   └── <conversationID>.json.corrupt      # Quarantined unreadable shards
│   ├── projects-v1.json                       # Projects, memberships, presets, file refs
│   ├── library-v1.json                        # Library metadata + tombstones
│   ├── mcp-servers-v1.json                    # Remote MCP servers, snapshots, per-chat configs
│   ├── memory-v1.json                         # Saved Memories + settings
│   ├── files-v1/                              # Immutable ID-keyed attachment & Library blobs
│   │   ├── index.json                         # Rebuildable blob metadata cache (directory is authoritative)
│   │   ├── <blobID>                           # Raw attachment / file bytes
│   │   └── derived/                           # Regenerable downsampled image thumbnails
│   ├── search-v1/
│   │   └── conversations-fts.sqlite           # Rebuildable SQLite FTS5 index
│   ├── Recovery/
│   │   └── MigrationBackups/                  # Pre-migration JSON copies (up to 3 kept)
│   └── ResetBackups/                          # Move-aside workspace backups
└── com.hoangbkit.byokchat/
    └── Telemetry/
        └── telemetry.sqlite                   # Local SQLite telemetry & daily rollups (backup-excluded)
```

---

## 2. Schema Version Inventory (Source of Truth)

Every persisted format enforces explicit version checks. **Do not bump or alter any version below without explicit user approval.**

| Store / Format | File / Location | Model Type | Current Version | Migration / Compatibility Owner |
| :--- | :--- | :--- | :---: | :--- |
| **Providers** | `providers-v1.json` | `ProviderWorkspaceState` | `schemaVersion = 2` | [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift) (v0→v1, v1→v2 `migrateProvidersWorkspaceToKind`) |
| **Conversation Shards** | `conversations-v1/<id>.json` | `ConversationShardRecord` | `schemaVersion = 1`<br>`currentReaderVersion = 1` | [ConversationStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore.swift) (checks `schemaVersion` & `minimumReaderVersion`) |
| **Conversation Index** | `conversations-v1/index.json` | `ConversationIndexState` | `schemaVersion = 2` | [ConversationStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore.swift) (rebuildable cache from shards) |
| **Projects** | `projects-v1.json` | `ProjectWorkspaceState` | `schemaVersion = 1` | [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift) (v0→v1) |
| **MCP Servers** | `mcp-servers-v1.json` | `MCPWorkspaceState` | `schemaVersion = 1` | [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift) (v0→v1) |
| **Library** | `library-v1.json` | `LibraryWorkspaceState` | `schemaVersion = 1` | [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift) (v0→v1) |
| **Memory** | `memory-v1.json` | `MemoryWorkspaceState` | `schemaVersion = 1` | [MemoryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MemoryStore.swift) *(not registered in `BYOKStorageBootstrap`)* |
| **Blob Index Cache** | `files-v1/index.json` | `AttachmentBlobIndex` | `schemaVersion = 1` | [AttachmentBlobStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AttachmentBlobStore.swift) (rebuildable from `files-v1/`) |
| **FTS5 Search DB** | `search-v1/conversations-fts.sqlite` | `ConversationSearchIndexStore` | `user_version = 1` | [ConversationSearchIndexStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationSearchIndexStore.swift) (rebuilds on corruption/unsupported schema) |
| **Telemetry DB** | `Telemetry/telemetry.sqlite` | `TelemetrySQLiteStore` | `user_version = 2` | [TelemetrySQLiteStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Telemetry/TelemetrySQLiteStore.swift) (v1→v2 daily rollups; recreates on corruption/unsupported schema) |
| **Backup Manifest** | `.byokchat` → `manifest.json` | `BYOKBackupManifest` | `formatVersion = 1` | [BackupArchive.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BackupArchive.swift) |
| **Backup Workspace** | `.byokchat` → `workspace.json` | `BYOKBackupArchiveWorkspace` / `BYOKchatBackup` | `schemaVersion = 1` | [BackupArchive.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BackupArchive.swift) & [DataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/DataPortability.swift) |
| **Bundled Catalogs** | `ModelCatalog.json`, `MCPServerCatalog.json` | `ModelCatalog`, `MCPServerCatalog` | `supportedSchemaVersion = 1` | [ModelCatalog.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ModelCatalog.swift), [MCPServerCatalog.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPServerCatalog.swift) |

---

## 3. Migration, Integrity & Recovery Mechanics

### Startup Migration Pipeline (`BYOKStorageBootstrap`)
Implemented in [StorageBootstrap.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageBootstrap.swift):
- Runs before stores load (`BYOKStorageBootstrap.prepare(environment:)`), validating and migrating versioned JSON workspaces (`providers-v1.json`, `projects-v1.json`, `mcp-servers-v1.json`, `library-v1.json`).
- **Forward-version protection:** If `storedVersion > currentSchemaVersion`, throws `BYOKStorageMigrationError.newerVersion`—never silently downgrades or overwrites newer data.
- **Pre-migration backups:** Before writing migrated JSON atomically, copies the original file into `Recovery/MigrationBackups/` (retaining the 3 most recent backup sets) and validates the migrated output before committing.
- **Move-aside recovery:** `moveWorkspaceAside(...)` moves a broken workspace to a timestamped sibling folder (`BYOKchat-Recovery-<timestamp>-<uuid>`, keeping up to 3 copies) and recreates a clean root while leaving Keychain credentials and telemetry intact.

### Conversation Shards & Quarantine Policy
Implemented in [ConversationStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore.swift) and [ConversationShardPersistence.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationShardPersistence.swift):
- Each conversation is stored in its own shard (`conversations-v1/<id>.json`) with attachment bytes stored separately in `files-v1/`.
- `index.json` is strictly a startup cache; full message history loads lazily per conversation.
- **Quarantine invariant:** Only genuinely corrupt/unreadable JSON shards may be quarantined to `.json.corrupt`. Shards with an unsupported or newer `schemaVersion` / `minimumReaderVersion` must **never** be quarantined or deleted.

### Blobs, Tombstones & SQLite Caches
- **Shared blob GC (`FileAttachmentBlobStore`):** Blobs are write-once, ID-keyed, and referenced across chats, Projects, and Library. Never delete a blob directly from a single store—deletion only removes metadata and lets the app-level `sweepOrphanFiles` pass remove unreferenced IDs once idle.
- **Tombstones ([SyncTombstones.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/SyncTombstones.swift)):** `ConversationWorkspaceState`, `ProjectWorkspaceState`, `MCPWorkspaceState`, and `LibraryWorkspaceState` track deletion tombstones pruned after **30 days** (`SyncTombstonePolicy.retention`).
- **Rebuildable SQLite databases:** Both `conversations-fts.sqlite` and `telemetry.sqlite` use WAL mode (`PRAGMA journal_mode = WAL`, `synchronous = NORMAL`, `temp_store = MEMORY`), check `PRAGMA user_version` + required columns on open, and recreate cleanly on `SQLITE_CORRUPT` / `SQLITE_NOTADB`.

### Keychain & `UserDefaults`
- **Keychain services:**
  - Provider API keys: `com.hoangbkit.byokchat.credentials` ([CredentialVault.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/CredentialVault.swift))
  - MCP server credentials: `com.hoangbkit.byokchat.mcp.credentials` ([MCPCredentialVault.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPCredentialVault.swift))
  - Accessibility: `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. Never exported in `.byokchat` backups.
- **`UserDefaults` (`.standard`):** Holds lightweight UI/app preferences (`defaultSystemPrompt`, `byokchat.webAccess.webSearchEnabled`, `byokchat.webAccess.webFetchEnabled`, `byokchat.notifications.*`, `byokchat.ageRange.requested.v1`, `byokchat.telemetry.deviceID`, macOS font size/Quick Chat prefs).

---

## 4. Safe Evolution Guidelines (After User Approval)

When the user explicitly approves a persisted-model or schema change:

1. **Prefer additive, backward-compatible changes first:**
   - Add new properties as `Optional` (or decode with `decodeIfPresent(... ) ?? defaultValue` in a custom `init(from:)`).
   - Never rename or reuse existing `CodingKeys` or persisted `enum` `rawValue`s without a migration step and legacy decode fallback.
2. **Preserve round-trip compatibility across both live storage and `.byokchat` backups:**
   - Verify old JSON fixtures still decode cleanly in both store loads and [backup-restore.md](./backup-restore.md) (`BackupArchive.swift`, `DataPortability.swift`, `ProjectAwareDataPortability.swift`, `ImportValidation.swift`).
3. **When a true schema version bump is approved:**
   - Implement an explicit step in `BYOKStorageBootstrap.migrateOneStep` (or the store's own versioned migration path for shards/SQLite).
   - Update `validate(...)` and all portability importers/validators consistently.
   - Add unit tests covering old-version fixture migration, round-trip persistence, and rejection of `storedVersion > currentSchemaVersion`.

---

## 5. Key Test Files

- [StorageEnvironmentTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/StorageEnvironmentTests.swift)
- [ConversationStoreAndLifecycleTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ConversationStoreAndLifecycleTests.swift), [ConversationLazyLoadingTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ConversationLazyLoadingTests.swift), and [ConversationRuntimeAndCompatibilityTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ConversationRuntimeAndCompatibilityTests.swift)
- [DataPortabilityTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/DataPortabilityTransactionTests.swift)
- [LibraryStoreTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/LibraryStoreTransactionTests.swift)
- [ProjectWorkspaceTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ProjectWorkspaceTransactionTests.swift)
- [MCPWorkspaceTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/MCPWorkspaceTransactionTests.swift)
- [TelemetryStoreTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/TelemetryStoreTests.swift)
- [ConversationSearchIndexTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ConversationSearchIndexTests.swift)
