# Library

Official documentation for BYOKchat's local **Library** feature across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> **Related:** [Architecture & Repository Overview](./architecture.md) · [Backup & Restore](./backup-restore.md)

---

## 1. Overview

Library is a local, explicitly saved collection of images and files independent of individual chat conversations. Files can be added directly from the device, saved from chat attachments or assistant response images, or linked from Projects—and then reused as attachments in any chat or Project across all providers.

- **Metadata vs. bytes separation:** Library metadata lives in `library-v1.json`, while binary payloads live in the shared deduplicated `files-v1/` blob store (`FileAttachmentBlobStore`) so lists load without reading file bytes into memory.
- **Zero-copy reference sharing:** Saving an existing chat attachment or Project file to Library via `ensureListed(...)` reuses its existing blob ID without duplicating bytes on disk.
- **Safe garbage collection:** Deleting a Library entry removes only its metadata row (recording a tombstone) and never deletes the underlying blob if any chat or Project still references it; unreferenced blobs are cleaned up by the app-level `sweepOrphanFiles` pass once idle.

---

## 2. Data Model & Storage

Implemented in [LibraryTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LibraryTypes.swift), [LibraryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LibraryStore.swift), and [AttachmentBlobStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AttachmentBlobStore.swift).

### Metadata (`LibraryWorkspaceState`)
- **File:** `BYOKStorageLayout.libraryFile` (`library-v1.json`, `schemaVersion = 1`) written atomically via `JSONFileLibraryWorkspacePersistence`.
- **`LibraryEntry` fields:**
  - `id: LibraryEntryID` (doubles as the blob ID in `FileAttachmentBlobStore`)
  - `filename: String`, `kind: ChatAttachmentKind` (`.image` / `.file`), `mimeType: String`, `byteCount: Int`
  - `createdAt: Date`, `updatedAt: Date`
  - `source: LibraryEntrySource` — tracks origin:
    - `.manual` — imported directly into Library
    - `.chat(conversationID:messageID:)` — saved from a chat message or response image (enables jumping back to the source chat)
    - `.project(ProjectID)` — saved/referenced from a Project
- **Tombstones:** `tombstones: [String: Date]` records deletions and prunes expired tombstones on load (`SyncTombstonePolicy`).
- **Load-time integrity check:** `LibraryStore.load()` drops any metadata entries whose underlying blob is missing from `FileAttachmentBlobStore`.

### Shared Blob Store & Thumbnails (`FileAttachmentBlobStore`)
- **Location:** `BYOKStorageLayout.filesDirectory` (`files-v1/`) with a rebuildable metadata cache (`index.json`) and a regenerable derived thumbnail cache (`files-v1/derived/`).
- **Idempotent writes:** `writeIfAbsent` and `writeBatchIfAbsent` avoid rewriting already-stored blobs and serialize mutations inside `LibraryStore` so overlapping async saves never race.
- **Derived thumbnails:** `thumbnailData(for:maxPixelSize:)` downsamples images via `ImageIO` on first request and caches the result under `files-v1/derived/` so Library grids/lists never load full originals for thumbnails. Users can clear the derived thumbnail cache independently in Settings.

### Limits & Validation
- **Per-file size limit:** **20 MB** (`LibraryStore.maxByteCount = 20 * 1_024 * 1_024`), matching chat attachment and Project file limits (`ProjectWorkspaceStore.maxFileBytes`).
- **Filename validation:** Rejects empty names, `/`, NUL bytes, `.`, and `..` on rename and import.
- **Optional capacity guard:** `LibraryStore` supports an optional `maximumEntryCount` (`LibraryCapacityError.limitReached`).
- **Backup & restore:** Included under the selectable **Library** category (`BYOKBackupCategory.library`) in `.byokchat` archives, restoring both metadata and blobs with Merge (`keepExisting`) or Replace (`replaceExisting`) semantics ([backup-restore.md](./backup-restore.md)).

---

## 3. Platform Capabilities (iOS & macOS)

Both platforms expose the same core workflows backed by `LibraryStore` and `FileAttachmentBlobStore`:

- **Browse, search & filter:** Browse saved entries newest-first (grouped by date), search by filename, and filter by **kind** (All / Images / Files) and **source** (Saved / From Chats / Project Files).
- **Import & capture:** Import files/photos from the system picker into Library, save chat attachments or assistant-generated/inline response images directly into Library (`ensureListed` / `ResponseImageSaveSheet`), and attach saved Library items into any chat composer or Project via the Library picker.
- **Preview & manage:** Full-screen image preview (`LibraryImageViewerView` on iOS), QuickLook preview (`LibraryQuickLook.swift` / `MacLibraryQuickLookView` with safe temp-file materialization), rename, share/export, and single or multi-select delete (followed by idle orphan blob sweep).

---

## 4. Key Source & Test Files

- **Core:**
  - [LibraryTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LibraryTypes.swift)
  - [LibraryStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/LibraryStore.swift)
  - [AttachmentBlobStore.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/AttachmentBlobStore.swift)
  - [StorageEnvironment.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/StorageEnvironment.swift)
- **iOS:**
  - [LibraryManagementModel.swift](../BYOKchat/App/LibraryManagementModel.swift)
  - [LibraryView.swift](../BYOKchat/Features/Library/LibraryView.swift)
  - [LibraryAttachmentPickerView.swift](../BYOKchat/Features/Library/LibraryAttachmentPickerView.swift)
  - [LibraryImageViewerView.swift](../BYOKchat/Features/Library/LibraryImageViewerView.swift)
  - [LibraryQuickLook.swift](../BYOKchat/Features/Library/LibraryQuickLook.swift)
  - [LibraryThumbnailView.swift](../BYOKchat/Features/Library/LibraryThumbnailView.swift)
- **macOS:**
  - [MacLibraryView.swift](../BYOKmac/App/MacLibraryView.swift)
  - [MacLibraryAttachmentPickerView.swift](../BYOKmac/App/MacLibraryAttachmentPickerView.swift)
- **Tests:**
  - [LibraryStoreTransactionTests.swift](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests/LibraryStoreTransactionTests.swift)
