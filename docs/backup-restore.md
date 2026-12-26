# Backup & Restore

Official documentation for BYOKchat's `.byokchat` backup and restore system across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

---

## 1. Archive Format (`.byokchat`)

Backups are ZIP archives using the exported UTType `com.hoangbkit.byokchat.backup` (`.byokchat`, declared in [project.yml](../project.yml)), managed by `BYOKBackupArchiveIO` in [BackupArchive.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BackupArchive.swift):

```text
backup.byokchat (ZIP)
├── manifest.json     # Format version (v1), source platform/version, category availability, counts, sizes
├── workspace.json    # Schema v1 workspace snapshot (providers, chats, MCP, projects, library, prompts, memory, blob metadata)
└── blobs/<blob-id>   # Deduplicated attachment, project file, and Library binary blobs
```

### Security & Excluded Data

- **Credentials are never exported:** Provider API keys (`CredentialVault`) and MCP server credentials (`MCPCredentialVault`) stay in the Keychain and are never written to `.byokchat` archives. After restore, the completion summary lists newly added/replaced connections and MCP servers that need credentials re-entered.
- **Device-local caches are excluded:** Full-text search indexes (`conversations-fts.sqlite`), derived thumbnails, telemetry (`telemetry.sqlite`), and recovery backups are not included in archives and are regenerated locally as needed.
- **Hard archive limits & entry validation:**
  - `manifest.json`: max **2 MB**
  - `workspace.json`: max **256 MB**
  - Individual blob entry: max **20 MB**
  - Strict ZIP entry checks reject path traversal (`..`), backslashes, NUL bytes, symlinks, duplicate entry paths, and unsupported `formatVersion` / `schemaVersion` values.

---

## 2. Selectable Backup Categories

Both export and restore support selective categories (`BYOKBackupCategory` in [BackupArchive.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BackupArchive.swift)):

| Category | UI Title | Included Data |
| :--- | :--- | :--- |
| `providers` | **Connections & Models** | Provider accounts, custom provider definitions, model records, defaults (no API keys) |
| `chats` | **Chats** | Conversations, messages, usage metadata, citations, tool history |
| `attachments` | **Chat & Project Attachments** | Binary blobs referenced by chats and project files (deduplicated) |
| `projects` | **Projects** | Projects, memberships, project-scoped prompts/tool presets, project file metadata |
| `library` | **Library** | Library entries and their binary blobs |
| `mcp` | **MCP Servers** | Remote MCP server definitions, tool snapshots, per-chat MCP configurations (no credentials) |
| `prompts` | **Prompts** | Default system prompt and global prompt presets (`GlobalPromptPresetPolicy`) |
| `memory` | **Memory** | Saved user memories (`MemoryStore`) |

### Restore Strategies

- **Merge (`keepExisting`):** Preserves existing local data and imports non-conflicting items from the backup. `importedAccountLabels` and `importedMCPServerNames` report only newly added accounts/servers requiring credential entry.
- **Replace (`replaceExisting`):** Replaces selected local categories with the backup's contents, reconciles cross-store references (projects, MCP chat configurations, pinned conversations), clears stale local notifications, and triggers orphan blob cleanup.
- **Dependency locking:** `ProjectAwareDataPortabilityService.requiresProvidersForChatsImport` ([ProjectAwareDataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift)) only locks **Connections & Models** alongside **Chats** when the backup actually contains accounts referenced by those chats that are not already satisfied locally. Chats whose original connection was deleted—or Starter Preview chats (`starter-preview`)—restore cleanly without requiring a provider account; both apps show a connection-removed prompt with model switching when opening such chats.

---

## 3. Resilience & Validation Model

Restore enforces **strict security and schema boundaries** while applying **best-effort sanitization and repair** to per-item anomalies so one bad item or blob does not block recovery of an entire backup.

### Strict Boundaries (Abort Restore)
- Malformed ZIP, path traversal, symlinks, or duplicate archive entry paths
- Unsupported archive `formatVersion` or `workspace.json` `schemaVersion`
- Conflicting `providerID` for an existing local `accountID`
- Complete decode failure where no selected category can be restored

### Best-Effort Sanitization & Repair (Warn & Continue)
- **Section-isolated `workspace.json` decoding (`BackupArchive.swift`):** Each top-level workspace section is decoded independently; unselected categories are skipped, and a malformed selected section emits a warning rather than failing other valid categories.
- **Per-blob isolation (`BackupArchive.swift` & `ProjectAwareDataPortability.swift`):** Corrupt, 0-byte, >20 MB, or unwritable blobs are skipped individually with a warning. Missing chat attachments are stripped cleanly and empty user messages fall back to `ConversationStore.missingAttachmentFallbackContent`.
- **Providers (`WorkspaceImportValidator.sanitizeProviderWorkspace` in [ImportValidation.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ImportValidation.swift)):** Clears stale `defaultAccountID` / `providerDefaultAccountIDs`, drops orphan `modelRecords`, strips invalid `capabilityEvidence`, and skips individual invalid custom providers or accounts with a warning.
- **Conversations (`WorkspaceImportValidator.sanitizeConversationWorkspace` & [ConversationStore+Portability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore+Portability.swift)):** Deduplicates colliding `message.id`s, normalizes attachment filenames/MIME types, clamps or drops invalid attachments, tool rounds, or oversized `providerContinuation` payloads, prepares all conversations before destructive deletion in Replace mode, and skips individual unrecoverable chats with a warning.
- **Projects ([ProjectPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectPortability.swift) & [ProjectWorkspace.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectWorkspace.swift)):** Drops dangling `conversationProjectIDs`, sanitizes/deduplicates project names, and filters invalid presets or file entries with a warning.
- **MCP ([MCPWorkspace.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPWorkspace.swift) & [DataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/DataPortability.swift)):** Skips invalid server definitions, drops snapshots or chat configurations pointing to missing servers/conversations, and resolves Merge chat-configuration collisions by keeping the existing/first configuration with a warning.

---

## 4. Transactional Commit, Rollback & Post-Restore Cleanup

1. **Two-phase logical transaction (`DataPortabilityService` & `ProjectAwareDataPortabilityService`):**
   - Core stores (providers, conversations, MCP) commit first, followed by projects, library, and memory.
   - If any stage throws, previous snapshots are rolled back atomically. Conversation rollback uses `skipStrictValidation: true` so quirks in pre-existing local data cannot break rollback.
   - Keychain credential cleanup for replaced accounts/MCP servers runs only after the entire restore commits; any cleanup failure is reported as a non-fatal warning rather than rolling back restored data.
2. **Post-replace reconciliation:**
   - Replacing **Chats** without replacing **Projects** or **MCP** calls `projects.reconcileConversationIDs(...)` and `mcp.reconcileConversationIDs(...)` to remove stale conversation links.
   - Both iOS ([DataPortabilityModel.swift](../BYOKchat/App/DataPortabilityModel.swift)) and macOS ([MacDataManagementModel.swift](../BYOKmac/App/MacDataManagementModel.swift)) stop active generations before restore, reload UI models, refresh storage metrics, and sweep orphan blobs once idle.

---

## 5. Platform Integration & Reporting

- **Security-scoped staging (iOS & macOS):** Both iOS ([SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift)) and macOS ([MacDataManagementView.swift](../BYOKmac/App/MacDataManagementView.swift)) copy the user-selected `.byokchat` file into a local temporary directory via `BYOKBackupPolicy.stageSecurityScopedArchive(from:)` ([DataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/DataPortability.swift)) using security-scoped access and `NSFileCoordinator`, avoiding permission-loss or iCloud Drive eviction issues between manifest inspection and restore. Temporary staging directories are cleaned up after the wizard finishes.
- **Completion summary & warnings:** `BYOKchatImportSummary` carries counts, newly imported credential prompts (`importedAccountLabels`, `importedMCPServerNames`), cleanup failures, and aggregated non-fatal `warnings: [String]`. Both [BackupRestoreWizardView.swift](../BYOKchat/Features/Settings/BackupRestoreWizardView.swift) (iOS) and [MacBackupRestoreWizardView.swift](../BYOKmac/App/MacBackupRestoreWizardView.swift) (macOS) render `summary.warnings` and credential cleanup notices in the wizard's **Attention** section.

---

## 6. Key Source & Test Files

- **Core:**
  - [BackupArchive.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/BackupArchive.swift)
  - [DataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/DataPortability.swift)
  - [ProjectAwareDataPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift)
  - [ProjectPortability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ProjectPortability.swift)
  - [ImportValidation.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ImportValidation.swift)
  - [ConversationStore+Portability.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/ConversationStore+Portability.swift)
- **iOS:**
  - [DataPortabilityModel.swift](../BYOKchat/App/DataPortabilityModel.swift)
  - [BackupRestoreWizardView.swift](../BYOKchat/Features/Settings/BackupRestoreWizardView.swift)
  - [SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift)
- **macOS:**
  - [MacDataManagementModel.swift](../BYOKmac/App/MacDataManagementModel.swift)
  - [MacBackupRestoreWizardView.swift](../BYOKmac/App/MacBackupRestoreWizardView.swift)
  - [MacDataManagementView.swift](../BYOKmac/App/MacDataManagementView.swift)
- **Tests:**
  - [DataPortabilityTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/DataPortabilityTransactionTests.swift)
  - [AttachmentImportValidationTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/AttachmentImportValidationTests.swift)
  - [ConversationPortabilityRegressionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/ConversationPortabilityRegressionTests.swift)
  - [MasterReviewRegressionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/MasterReviewRegressionTests.swift)
