# Backup & Restore Resilience Plan

> **Status:** Proposal / Implementation Plan — not yet implemented.
> **Scope:** Shared core (`BYOKchatProviderCore`), plus platform-specific restore flows for iOS (`BYOKchat`) and macOS (`BYOKmac`).

---

## 1. Problem Statement & Design Principle

Backup restore currently uses **all-or-nothing strict validation**: any single orphaned reference, stale metadata field, corrupt blob, or minor schema/field mismatch aborts the entire restore—leaving the user unable to recover otherwise healthy chats, projects, connections, or files.

**Target principle:**
- Keep **security and integrity boundaries strict** (archive path traversal, symlinks, schema version checks, duplicate IDs that would corrupt storage, or conflicting `providerID` when an account actually exists).
- Switch **referential and per-item validation to best-effort sanitization & repair**: repair what can be safely repaired, skip individual unrecoverable items/blobs, and surface non-fatal `warnings` in the completion summary instead of failing the whole restore.

---

## 2. Issues Identified in the Current Pipeline

### 2.1 Critical — Valid Backups Fail Outright on Restore

1. **Orphaned & Starter Preview chats fail restore**
   - **Where:** `WorkspaceImportValidator.validateConversationTargets` ([ImportValidation.swift](../Sources/BYOKchatProviderCore/ImportValidation.swift#L224-L246)), `DataPortabilityService.beginSelectiveImport` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L554-L585)), `ProjectAwareDataPortabilityService.requiresProvidersForChatsImport` ([ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L304-L319)).
   - **Cause:** Every imported conversation's `accountID` is required to exist in the effective accounts list (local + imported).
     - Deleting a connection in `ProviderManagementModel.deleteAccount` ([ProviderManagementModel.swift](../BYOKchat/App/ProviderManagementModel.swift#L472-L480)) intentionally preserves its chats, and both iOS ([ChatView+Content.swift](../BYOKchat/Features/Chats/ChatView+Content.swift#L1047-L1058)) and macOS ([MacChatPaneView.swift](../BYOKmac/App/MacChatPaneView.swift#L2136-L2146)) already render a **"Connection removed"** banner with **Switch model / Connect provider** actions.
     - Starter Preview chats use virtual `StarterPreviewTarget.accountID` (`"starter-preview"`), which is never persisted as a `ProviderAccount` ([StarterPreviewTypes.swift](../Sources/BYOKchatProviderCore/StarterPreviewTypes.swift#L3-L8)).
     - Replacing **Connections & Models** without replacing **Chats** also fails if any local chat references a removed connection ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L580-L585)).

2. **Dangling Project / MCP conversation or server references fail restore**
   - **Where:** `ProjectAwareDataPortabilityService.validateProjectConversationReferences` ([ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L565-L577)), `ProjectPortabilityService.validateConversationReferences` & `remappedMemberships` ([ProjectPortability.swift](../Sources/BYOKchatProviderCore/ProjectPortability.swift#L133-L176)), `DataPortabilityService.validateMCPConversationReferences` & `remapMCPWorkspace` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L811-L850)), `MCPWorkspaceStore.validate` ([MCPWorkspace.swift](../Sources/BYOKchatProviderCore/MCPWorkspace.swift#L492-L540)).
   - **Cause:** Any membership or MCP chat configuration pointing to a missing conversation (e.g., deleted, quarantined, or excluded), any MCP snapshot/config pointing to a missing server, or a Merge collision where two source chats map to the same local chat with different MCP configs aborts the entire restore.

3. **One corrupt, oversized, or unreadable blob aborts the entire restore**
   - **Where:** `BYOKBackupArchiveIO.extractArchiveForImport` ([BackupArchive.swift](../Sources/BYOKchatProviderCore/BackupArchive.swift#L748-L777)), `ProjectAwareDataPortabilityService.importBackupArchive` ([ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L356-L376)).
   - **Cause:** Although `ProjectAwareDataPortabilityService` already strips missing attachment blobs and falls back to `ConversationStore.missingAttachmentFallbackContent` ([ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L397-L407)), any ZIP extraction error, 0-byte entry, >20 MB entry, or disk write failure throws and aborts the whole restore.

4. **One invalid item inside Providers, Chats, Projects, or MCP aborts the entire backup**
   - **Providers** (`WorkspaceImportValidator.validateProviderWorkspace`, [ImportValidation.swift](../Sources/BYOKchatProviderCore/ImportValidation.swift#L39-L187)): A single invalid `capabilityEvidence`, orphan `AccountModelRecord`, stale `defaultAccountID` / `providerDefaultAccountIDs`, or invalid custom provider rejects all providers.
   - **Chats** (`WorkspaceImportValidator.validateConversationWorkspace`, [ImportValidation.swift](../Sources/BYOKchatProviderCore/ImportValidation.swift#L189-L222); `ConversationStore.restorePortableConversation`, [ConversationStore+Portability.swift](../Sources/BYOKchatProviderCore/ConversationStore+Portability.swift#L96-L100)): A single empty user message, duplicate `message.id`, >8 attachments, >8 tool rounds, or oversized `providerContinuation` rejects all chats.
   - **Projects** (`ProjectWorkspaceStore.validatedForImport`, [ProjectWorkspace.swift](../Sources/BYOKchatProviderCore/ProjectWorkspace.swift#L1011-L1123)): One bad/duplicate prompt/tool preset or invalid file metadata rejects all projects.
   - **MCP** (`MCPWorkspaceStore.validate`, [MCPWorkspace.swift](../Sources/BYOKchatProviderCore/MCPWorkspace.swift#L492-L580)): One server failing URL/header validation rejects all MCP servers.

---

### 2.2 High — Structural & Platform Reliability Gaps

5. **Rigid all-or-nothing `workspace.json` decode**
   - **Where:** `BYOKBackupArchiveWorkspace` & `BYOKBackupArchiveIO.extractArchiveForImport` ([BackupArchive.swift](../Sources/BYOKchatProviderCore/BackupArchive.swift#L454-L485), [L728-L734](../Sources/BYOKchatProviderCore/BackupArchive.swift#L728-L734)).
   - **Cause:** Decoding all categories in one rigid struct means an unexpected/incompatible field in an *unselected* section (or a single corrupted section) fails the entire restore.

6. **iOS security-scoped URL access & iCloud coordination**
   - **Where:** `SettingsView` `.fileImporter` ([SettingsView.swift](../BYOKchat/Features/Settings/SettingsView.swift#L145-L162)), `BYOKBackupArchiveIO.readManifest` & `extractArchiveForImport` ([BackupArchive.swift](../Sources/BYOKchatProviderCore/BackupArchive.swift#L503-L508), [L685-L688](../Sources/BYOKchatProviderCore/BackupArchive.swift#L685-L688)).
   - **Cause:** `readManifest` starts and immediately stops security-scoped access during manifest inspection. When the user later taps **Restore Backup**, re-acquiring security-scoped access on third-party File Providers or iCloud Drive can fail (`Code=257`), and reading without `NSFileCoordinator` can fail for non-local iCloud items.

7. **Rollback fragility & premature destructive delete**
   - **Where:** `DataPortabilityService.restoreCore` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L756-L786)), `ConversationStore.importWorkspaceState` ([ConversationStore+Portability.swift](../Sources/BYOKchatProviderCore/ConversationStore+Portability.swift#L39-L70)).
   - **Cause:**
     - `ConversationStore.importWorkspaceState` calls `deleteAllConversations()` in Replace mode *before* restoring individual conversations. If restoration of one conversation throws, rollback has to recreate all previous chats with new IDs.
     - `restoreCore` routes `previousConversations` back through `importWorkspaceState`, which re-runs strict validation—meaning a quirk in pre-existing local data can cause rollback itself to fail.

---

### 2.3 Medium — Cleanup & Reporting Gaps

8. **Stale MCP chat configs, pinned chats, and orphan blobs after Replace**
   - Replacing **Chats** while keeping **MCP** unselected leaves stale `conversationID` keys in `MCPWorkspaceStore.chatConfigurations` (unlike Projects, which runs `reconcileConversationIDs` at [ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L494-L497)).
   - Replacing **Chats** does not prune stale pinned conversation IDs immediately in `DataPortabilityModel` / `MacDataManagementModel`.
   - `MacDataManagementModel.importBackupArchive` ([MacDataManagementModel.swift](../BYOKmac/App/MacDataManagementModel.swift#L229-L252)) does not trigger an orphan blob sweep after restore (unlike iOS `DataPortabilityModel`, [DataPortabilityModel.swift](../BYOKchat/App/DataPortabilityModel.swift#L295-L298)).

9. **Misleading completion summary & missing non-fatal warnings UI**
   - **Where:** `DataPortabilityService.beginSelectiveImport` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L640-L660)), `BackupRestoreWizardSheet` ([BackupRestoreWizardView.swift](../BYOKchat/Features/Settings/BackupRestoreWizardView.swift#L611-L635)), `MacBackupRestoreWizardSheet` ([MacBackupRestoreWizardView.swift](../BYOKmac/App/MacBackupRestoreWizardView.swift#L589-L625)).
   - **Cause:** In Merge mode, `importedAccountLabels` and `importedMCPServerNames` include accounts/servers that already existed locally (and already have Keychain credentials), and `conversationCount` reports total backup count rather than newly imported count. Non-fatal skipped items have no `warnings: [String]` field on `BYOKchatImportSummary` to surface to the user.

---

## 3. Proposed Design & Changes

### 3.1 Summary Warnings Model (`BYOKchatProviderCore`)
Add `public var warnings: [String] = []` to `BYOKchatImportSummary` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L322-L369)).
- Keep warnings concise and aggregated by category (e.g., `"2 unavailable attachments were omitted"`, `"1 invalid MCP server was skipped"`), rather than dumping raw UUIDs or per-item walls of text.

### 3.2 Resilient Archive Decoding & Blob Extraction (`BackupArchive.swift`)
- **Section-isolated `workspace.json` decoding:**
  - Decode `BYOKBackupArchiveWorkspace` via a tolerant container wrapper (or `JSONSerialization` / `AnyDecodable` / per-key `Data` extraction) so each top-level key (`providerWorkspace`, `conversationWorkspace`, `mcpWorkspace`, `projectWorkspace`, `libraryEntries`, `preferences`, `blobRecords`) is decoded independently.
  - Skip decoding unselected categories entirely.
  - If a selected category fails to decode, append a warning and continue restoring the other selected categories. Fail the restore only if *no* selected category could be decoded/restored at all.
- **Best-effort blob extraction:**
  - Keep `validateArchiveEntries` strict for path traversal, `..`, backslashes, NUL bytes, symlinks, and duplicate entry paths.
  - Inside the per-blob extraction loop in `extractArchiveForImport`: if a single blob fails `extract`, is 0 bytes, or exceeds `maxBlobBytes` (20 MB), remove any partial temp file, record it as skipped/unavailable, and continue extracting remaining blobs.
  - In `ProjectAwareDataPortabilityService.importBackupArchive`, similarly wrap per-blob `blobs.writeIfAbsent` in `do/catch` so one write failure drops that attachment/file/library entry with a warning instead of aborting the whole restore.

### 3.3 Best-Effort Validation & Sanitization (`BYOKchatProviderCore`)
Add sanitization helpers alongside existing strict validators (keep strict `WorkspaceImportValidator` APIs where unit tests or external callers expect strict checks, or add `sanitize*` variants used by backup restore):

1. **Conversation targets (`validateConversationTargets` / `requiresProvidersForChatsImport`):**
   - Allow missing `accountID`s (covers deleted connections and `StarterPreviewTarget.accountID`).
   - Only throw `importConflict` if an account with `conversation.accountID` *does* exist in `effectiveAccounts` and has a mismatched `providerID` (unless it's a Starter Preview conversation).
   - In `ProjectAwareDataPortabilityService.requiresProvidersForChatsImport` ([ProjectAwareDataPortability.swift](../Sources/BYOKchatProviderCore/ProjectAwareDataPortability.swift#L304-L319)): only auto-lock **Connections & Models** when the backup actually contains at least one account ID referenced by the backup's chats (intersection of `manifest.conversationAccountIDs` and backup's provider accounts is non-empty, and not already satisfied locally in Merge mode).

2. **Providers (`ProviderWorkspaceState`):**
   - Repair stale `defaultAccountID` / `providerDefaultAccountIDs` by clearing references to missing accounts.
   - Drop orphan `modelRecords` whose `accountID` doesn't exist or whose `providerID` doesn't match.
   - Strip invalid `capabilityEvidence` on models rather than failing the model or account.
   - Skip individual invalid custom provider definitions or accounts (with a warning) while keeping valid ones.

3. **Conversations (`ConversationWorkspaceState` & `ConversationStore+Portability.swift`):**
   - Deduplicate colliding `message.id`s by regenerating a fresh `ChatMessageID`.
   - Clamp/repair minor message anomalies:
     - If a user message has empty content and no attachments (e.g., after stripping missing attachments), fill `ConversationStore.missingAttachmentFallbackContent` instead of throwing `ProviderError.invalidMessages`.
     - Truncate attachments beyond 8 or drop individual invalid/oversized attachments with a warning.
     - Drop invalid tool rounds or oversized `providerContinuation` payloads instead of failing the conversation.
     - Trim/fallback empty attachment filenames (`"file"`) and MIME types (`"application/octet-stream"`).
   - Validate/prepare all conversations *before* calling `deleteAllConversations()` in Replace mode.
   - Skip individual unrecoverable conversations with a warning rather than aborting all chats.

4. **Projects (`ProjectWorkspaceState` & `ProjectPortability.swift`):**
   - Drop `conversationProjectIDs` entries whose conversation or project is missing instead of throwing.
   - Sanitize project names (trim, truncate to `maxNameLength`, disambiguate duplicates) and drop invalid/duplicate prompt or tool presets or invalid `ProjectFile` entries with a warning.
   - In `ProjectWorkspaceStore.replaceStateForImport`, allow unbackfilled metadata and preserve atomicity.

5. **MCP (`MCPWorkspaceState` & `MCPWorkspace.swift`):**
   - Filter out invalid `MCPRemoteServer` entries with a warning rather than rejecting the whole MCP workspace.
   - Drop `snapshots` referencing unknown servers.
   - Drop `chatConfigurations` referencing missing conversations or unknown servers; filter out invalid tool policy keys.
   - In `remapMCPWorkspace` ([DataPortability.swift](../Sources/BYOKchatProviderCore/DataPortability.swift#L826-L850)): drop unmapped conversation IDs; on Merge collision where two source chats map to the same local conversation, keep the first/existing config instead of throwing.

### 3.4 Safe Rollback & Post-Replace Reconciliation
- **Rollback bypasses strict import validation:** `DataPortabilityService.restoreCore` should restore `previousConversations` with a `skipStrictValidation: true` / internal restore path so pre-existing local quirks can never cause rollback to fail.
- **Reconcile MCP chat configs on Replace Chats:** When `selection.includeChats` is true with `.replaceExisting` and `!shouldImportMCP`, call `mcp.reconcileConversationIDs(...)` (matching `projects.reconcileConversationIDs`) to clear stale `chatConfigurations` for deleted conversations.
- **Prune pinned conversations & sweep orphans:**
  - Ensure both iOS (`DataPortabilityModel`) and macOS (`MacDataManagementModel`) prune stale pinned conversation IDs after `reloadAfterDataMutation()` and trigger an orphan blob sweep when idle.

### 3.5 Platform File Access & UI Polish (iOS & macOS)
- **iOS security-scoped URL & iCloud coordination:**
  - In `SettingsView` / `BackupRestoreWizardSheet` (or a small helper in `DataPortabilityModel`), copy the picked `.byokchat` file to a temporary URL using `startAccessingSecurityScopedResource()` + `NSFileCoordinator` as soon as the user picks it, and clean up that temp copy when the sheet dismisses. Both `inspectBackupArchive` and `importBackupArchive` then read reliably from the local temp file without permission-loss or iCloud eviction races.
- **Accurate Merge credential prompts & counts:**
  - Track newly added account IDs and newly added MCP server IDs during `beginSelectiveImport` so `importedAccountLabels` and `importedMCPServerNames` only list connections/servers that were *actually added* (or replaced) and need credentials re-entered.
  - Report actual newly imported conversation count in `BYOKchatImportSummary.conversationCount` (or keep backup count clear in UI).
- **Surface `summary.warnings` in UI:**
  - Update the **Attention** section in `BackupRestoreWizardSheet` ([BackupRestoreWizardView.swift](../BYOKchat/Features/Settings/BackupRestoreWizardView.swift#L628-L635)) and `MacBackupRestoreWizardSheet` ([MacBackupRestoreWizardView.swift](../BYOKmac/App/MacBackupRestoreWizardView.swift#L618-L625)) to display both `summary.warnings` and `cleanupWarning`.

---

## 4. Test Plan (`Tests/BYOKchatProviderCoreTests/`)

Add/update tests in `DataPortabilityTransactionTests.swift`, `MasterReviewRegressionTests.swift`, and `AttachmentImportValidationTests.swift`:
1. **Orphaned & Starter Preview chats:** Backup containing chats whose `accountID` was deleted (including 0-provider backups) and `starter-preview` chats restores cleanly on both Merge and Replace, and `requiresProvidersForChatsImport` does not falsely lock Connections.
2. **Corrupt/oversized single blob:** Archive with one corrupted/truncated blob entry skips that attachment with a warning and restores the rest of the chat, other attachments, projects, and library entries.
3. **Dangling Project & MCP links:** Archive with `conversationProjectIDs` or `mcpWorkspace.chatConfigurations` pointing to non-existent conversations, or MCP snapshots pointing to missing servers, drops the dangling links and restores cleanly.
4. **Partial `workspace.json` decode failure:** Archive where one unselected or selected category has malformed JSON still restores the remaining valid categories and reports a warning.
5. **Best-effort sanitization:** Backup with stale `defaultAccountID`, duplicate `message.id`, empty user message after attachment drop, or invalid preset/MCP server repairs/skips the bad item and completes restore.
6. **Replace Chats reconciles MCP chat configs & Merge credential labels:** Replacing chats without MCP selected clears stale MCP `chatConfigurations`; merging providers only prompts credential re-entry for newly added accounts.
