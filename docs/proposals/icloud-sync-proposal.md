# Proposal: iCloud Drive & iCloud Keychain Sync

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* iCloud Drive & iCloud Keychain sync architecture for `BYOKchatProviderCore`, iOS (`BYOKchat`), and macOS (`BYOKmac`). None of the sync engine, cloud container layout, or iCloud Keychain changes described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

> **Status:** Proposal only (draft, not implemented).
> **Scope:** Shared core (`BYOKchatProviderCore`), iOS (`BYOKchat` — iPhone and future iPad), and macOS (`BYOKmac`).

---

## Plain-English Summary

- **Your device stays fast and offline-first:** iPhone, Mac (and later iPad) always read and write to their own fast local folder first, so typing and AI streaming never lag or depend on the internet.
- **Quiet background sync to iCloud Drive:** Whenever you finish a chat turn, edit a project, save a memory, or add a file, a background engine copies just the changed item into a private iCloud Drive folder for BYOK Chat. Other devices pick it up automatically and update their local copy.
- **Files and images download only when needed:** Large attachments stay in iCloud until you actually open that chat or file on another device, saving storage on iPhone.
- **API keys sync separately via iCloud Keychain:** Provider and MCP API keys are never stored in iCloud Drive files—they stay end-to-end encrypted inside Apple's iCloud Keychain, with a separate on/off switch in case you prefer different keys per device.
- **Device-only clutter stays local:** Search indexes, thumbnails, diagnostics, and Mac-only settings (such as Quick Chat shortcuts and window position) are never synced.
- **Deletions and edits stay safe:** Deleted items leave short-lived deletion markers so an offline Mac will not accidentally bring back a chat deleted on iPhone, and enabling sync on a second device always **merges** data rather than overwriting it.

---

## 1. Current Readiness

BYOKchat is already well positioned for iCloud Drive + iCloud Keychain sync across iPhone, Mac, and future iPad:

- Both `BYOKchat` (iOS) and `BYOKmac` (macOS) already share the exact same bundle identifier (`com.hoangbkit.byokchat`) and team ID in [project.yml](../../project.yml), plus the same shared core package (`BYOKchatProviderCore`) and canonical on-disk layout in [StorageEnvironment.swift](../../Sources/BYOKchatProviderCore/StorageEnvironment.swift).
- Conversations are already sharded one file per chat ([ConversationShardPersistence.swift](../../Sources/BYOKchatProviderCore/ConversationShardPersistence.swift)), attachments are already immutable ID-keyed blobs ([AttachmentBlobStore.swift](../../Sources/BYOKchatProviderCore/AttachmentBlobStore.swift)), and 4 of the 6 stores already track deletion tombstones via [SyncTombstones.swift](../../Sources/BYOKchatProviderCore/SyncTombstones.swift).
- Both Apple app targets already use identical Keychain service names (`com.hoangbkit.byokchat.credentials` and `com.hoangbkit.byokchat.mcp.credentials`) in [AppStorageEnvironment.swift](../../BYOKchat/App/AppStorageEnvironment.swift) and [MacStorageEnvironment.swift](../../BYOKmac/App/MacStorageEnvironment.swift).
- When iPad support is enabled later (`TARGETED_DEVICE_FAMILY: "1,2"` on the `BYOKchat` target), it will inherit the entire sync stack automatically.

---

## 2. Data Split Into 4 Sync Tiers

Do **not** point `BYOKStorageEnvironment.rootDirectory` directly at iCloud Drive (SQLite databases and caches corrupt easily under file-based cloud sync). Separate data into four explicit tiers:

| Tier | Transport | What Belongs Here | Notes |
|---|---|---|---|
| **1. Workspace Data** | **iCloud Drive** (private app container) | Conversation shards (`conversations-v1/<id>.json`), attachment blobs (`files-v1/<id>`), providers, projects, MCP servers, memory, library metadata, deletion tombstones | Keep in the **non-public** container root (outside `Documents/`) so users cannot accidentally edit/delete raw JSON files in Files or Finder. |
| **2. Secrets** | **iCloud Keychain** | Provider API keys/tokens ([CredentialVault.swift](../../Sources/BYOKchatProviderCore/CredentialVault.swift)) & MCP server credentials ([MCPCredentialVault.swift](../../Sources/BYOKchatProviderCore/MCPCredentialVault.swift)) | Optional separate sub-toggle (some BYOK users want synced chats but per-device API keys). |
| **3. Shared Preferences** | **iCloud Drive** (`preferences-v1.json`) or `NSUbiquitousKeyValueStore` | `defaultSystemPrompt`, `webSearchEnabled`, `webFetchEnabled`, `pinnedConversationIDs` (from [AppPreferencesModel.swift](../../BYOKchat/App/AppPreferencesModel.swift) & [MacPreferencesModel.swift](../../BYOKmac/App/MacPreferencesModel.swift)) | Keeping them in a small synced JSON file keeps everything under one sync toggle without needing an extra KVS entitlement. |
| **4. Strictly Local** | **Never synced** | `conversations-fts.sqlite` (rebuilt incrementally via `updatedAt`), `files-v1/derived/` thumbnails, `telemetry.sqlite`, `model-catalog*.json`, `Recovery/`, `ResetBackups/`, Mac Quick Chat frame/shortcut/font size, notification settings, starter preview installation ID | Local `conversations-v1/index.json` should also remain a **local cache** rebuilt from synced shards, so rapid index updates never cause cloud conflicts. |

---

## 3. Recommended iCloud Drive Architecture: Local-First Sync Engine

Rather than having stores read/write directly inside the iCloud container (which causes upload storms during token streaming, UI stalls on cloud downloads, and fragile offline behavior), keep **`Application Support/BYOKchat` as the fast local source of truth** and add a shared `iCloudDriveSyncEngine` actor in `BYOKchatProviderCore`:

```text
Local Stores (Application Support/BYOKchat)   <--->   iCloudDriveSyncEngine   <--->   iCloud Container (NSFileCoordinator)
  - Fast, offline-safe, streaming-safe                  - Debounced push                - sync/conversations/<id>.json
  - Local FTS index + thumbnails                        - NSMetadataQuery pull          - sync/blobs/<id> (lazy download)
                                                        - Semantic merge                - sync/records/<store>/<id>.json
                                                        - Conflict resolution           - sync/tombstones/<store>.json
```

### Key Design Points

1. **Per-entity files in the cloud container (eliminates ~95% of conflicts):**
   - Conversations are already one file per chat (`<id>.json`).
   - For the monolithic local JSON stores (`providers-v1.json`, `projects-v1.json`, `mcp-servers-v1.json`, `library-v1.json`, `memory-v1.json`), either:
     - **Preferred:** mirror each record as its own small file in iCloud Drive (e.g. `sync/projects/<id>.json`, `sync/memory/<id>.json`) plus a compact `tombstones` file per store. Editing Project A on iPhone and Project B on Mac will never collide.
     - **Alternative:** sync the single JSON file and run a deterministic record-level merge (`id` + `updatedAt` + `tombstones`) whenever `NSFileVersion.unresolvedConflictVersionsOfItem(at:)` appears.
2. **Add missing tombstones:**
   - `ConversationStore`, `ProjectWorkspace`, `MCPWorkspace`, and `LibraryStore` already use [SyncTombstones.swift](../../Sources/BYOKchatProviderCore/SyncTombstones.swift).
   - Add `tombstones: [String: Date]` to `ProviderWorkspaceState` ([ProviderWorkspace.swift](../../Sources/BYOKchatProviderCore/ProviderWorkspace.swift)) and `MemoryWorkspaceState` ([MemoryStore.swift](../../Sources/BYOKchatProviderCore/MemoryStore.swift)) so deletions propagate everywhere and offline devices do not resurrect deleted items.
   - Move conversation tombstones out of local `index.json` into a synced tombstone file.
3. **Push / Pull cadence:**
   - **Push:** debounced (e.g. 2–5s) after mutations, and **only after a streaming turn finishes or pauses** (never mid-token). Always wrap reads/writes in `NSFileCoordinator`.
   - **Pull:** observe the ubiquity container with `NSMetadataQuery` (`NSMetadataQueryUbiquitousDataScope`) and reconcile on app launch / foreground. After importing updated shards, notify the in-memory stores to reload changed IDs and let `ConversationSearchIndexStore` incrementally re-index only changed `updatedAt` shards.
4. **Conflict resolution for same-chat edits:**
   - If the same conversation shard is edited offline on both iPhone and Mac, resolve `NSFileVersion` conflicts programmatically: merge messages by ID/timestamp when histories diverge cleanly, or keep the newer revision and optionally fork the conflicting branch so user messages are never silently lost.
5. **Lazy on-demand attachments (`files-v1/`):**
   - Because blobs are write-once and ID-addressed, they never conflict.
   - Do not eagerly download all blobs on iPhone. When a chat or Library item needs a blob that is not local yet, call `FileManager.default.startDownloadingUbiquitousItem(at:)` and show a small cloud-download state until the bytes arrive.
6. **Version safety across devices:**
   - Stores already validate `schemaVersion` / `minimumReaderVersion`. If Mac updates to a newer schema before iPhone does, the older iPhone build should **skip** unrecognized cloud files rather than quarantining or overwriting them.

---

## 4. iCloud Keychain Design (macOS / iOS / iPadOS Requirements)

Both vaults ([CredentialVault.swift](../../Sources/BYOKchatProviderCore/CredentialVault.swift) and [MCPCredentialVault.swift](../../Sources/BYOKchatProviderCore/MCPCredentialVault.swift)) already share service names across iOS and macOS, but three Apple-platform requirements are mandatory for cross-device Keychain sync to work reliably:

1. **Accessibility attribute:**
   - Currently both vaults save with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. The `ThisDeviceOnly` suffix explicitly **forbids** iCloud Keychain sync.
   - Synced items must use `kSecAttrAccessibleAfterFirstUnlock` + `kSecAttrSynchronizable: true`.
2. **macOS Data Protection Keychain (`kSecUseDataProtectionKeychain: true`):**
   - On macOS, Security.framework defaults to the legacy file-based login keychain, which **does not** sync properly with iOS/iPadOS.
   - Passing `kSecUseDataProtectionKeychain: true` (paired with a shared `keychain-access-groups` entitlement) puts macOS in the same Data Protection Keychain used on iOS/iPadOS.
3. **Shared Keychain Access Group:**
   - Add the same `keychain-access-groups` entry (e.g. `$(AppIdentifierPrefix)com.hoangbkit.byokchat.sync`) to both `BYOKchat` and `BYOKmac` in [project.yml](../../project.yml) and pass `kSecAttrAccessGroup` in queries.
4. **Safe toggle migration & deletion semantics:**
   - **Local → Synced (user turns Keychain sync ON):** read existing local-only items, write synchronizable copies (without overwriting newer synced values if present), and clean up local-only duplicates.
   - **Synced → Local (user turns Keychain sync OFF on one device):** copy secrets into local-only items **without** deleting the synchronizable items (deleting a synchronizable item deletes it on all other devices).
   - **Deleting a provider account or MCP server:** delete the synchronizable item so the removal propagates across devices.
   - **Refresh behavior:** iCloud Keychain does not deliver instant per-item push callbacks to apps; re-check credential availability on foreground and when `ProviderWorkspace` pulls a synced account whose secret arrives shortly afterward.

---

## 5. Entitlements & `project.yml` Setup

Both `BYOKchat` and `BYOKmac` in [project.yml](../../project.yml) (along with [BYOKchat.entitlements](../../BYOKchat/Resources/BYOKchat.entitlements) and [BYOKmac.entitlements](../../BYOKmac/Resources/BYOKmac.entitlements)) will need:

- `com.apple.developer.icloud-container-identifiers`: `["iCloud.com.hoangbkit.byokchat"]`
- `com.apple.developer.icloud-services`: `["CloudDocuments"]`
- `com.apple.developer.ubiquity-container-identifiers`: `["iCloud.com.hoangbkit.byokchat"]`
- `keychain-access-groups`: `["$(AppIdentifierPrefix)com.hoangbkit.byokchat.sync"]`
- In both `Info.plist` files: `NSUbiquitousContainers` with `NSUbiquitousContainerIsDocumentScopePublic = false` (private container).

---

## 6. UX & Edge Cases

- **Two clear Settings toggles:**
  - **iCloud Sync** (chats, projects, providers, MCP configs, memory, library, attachments)
  - **Sync API Keys (iCloud Keychain)** (nested/optional toggle explaining that keys stay end-to-end encrypted in Apple's iCloud Keychain)
- **First-enable merge:** When enabling sync on a second device that already has local chats or providers, **merge** local + cloud (union by ID + `updatedAt`); never wipe either side.
- **Local network providers (Ollama / LM Studio / `localhost`):** Syncing `http://127.0.0.1:11434` from Mac to iPhone will not be reachable on iPhone. Either allow a per-account "Keep on this device only" flag or clearly indicate when a synced local endpoint is unreachable on the current device.
- **Account changes / Offline / Quota full:** Observe `Notification.Name.NSUbiquityIdentityDidChange` to pause sync cleanly (keeping local data intact) if the user signs out or switches Apple Accounts, and surface clear status in Settings (Last synced, Syncing, iCloud unavailable, Storage full).
- **Reset Data safety:** Update the reset flow in [MacStorageEnvironment.swift](../../BYOKmac/App/MacStorageEnvironment.swift) (and iOS) so users explicitly choose **Reset This Device** vs **Reset All Devices (including iCloud)**.
- **Free vs Pro limits** ([BYOKProPolicy.swift](../../Sources/BYOKchatProviderCore/BYOKProPolicy.swift)): Decide whether iCloud Sync is Free or Pro. Either way, never silently delete synced records if a user hits a Free limit across two devices — only gate creating new ones.

---

## 7. Trade-Off Scorecard

| Criterion | Score | Rationale |
|---|---:|---|
| **Privacy & Security** | **9.5 / 10** | Zero third-party servers. Everything stays in the user's own Apple Account; API keys live end-to-end encrypted in Apple's iCloud Keychain and can be kept device-only. |
| **Operating Cost** | **10 / 10** | $0 server/database hosting and $0 bandwidth costs—storage counts against the user's own iCloud quota. |
| **Offline & Streaming Reliability** | **9.5 / 10** | Local-first design ensures streaming AI replies never stall on network/iCloud locks, and full offline use works naturally. |
| **Multi-Device Fit (iPhone + Mac + iPad)** | **9 / 10** | Shared bundle ID, shared core library, and matching storage layout make iPhone/Mac sync clean and give iPad support nearly for free later. |
| **Implementation Complexity** | **7 / 10** | Moderate. Easier than running a custom sync backend, but still requires careful conflict merging, deletion tombstones, macOS Data Protection Keychain migration, and lazy blob downloads. |
| **Conflict Safety** | **8 / 10** | One-file-per-chat and one-file-per-record in iCloud avoids ~95% of file conflicts; simultaneous offline edits to the *same* chat still require custom merge logic. |
| **Sync Speed / Real-Time Feel** | **6.5 / 10** | Good enough for switching devices (typically a few seconds), but not instant push like CloudKit—delivery timing is controlled by iOS/macOS and can pause in Low Power Mode or background. |
| **Attachment / Storage Efficiency** | **8.5 / 10** | Immutable blob files + on-demand downloads keep iPhone storage lean, though users on 5 GB free iCloud plans may still hit quota limits with heavy attachments. |
| **Cross-Platform Future (Non-Apple)** | **2 / 10** | Tied to Apple's ecosystem (iPhone, iPad, Mac); not reusable for Android/Windows/Web. |

**Bottom line:** For an Apple-only, privacy-first BYOK app, **local-first + iCloud Drive + iCloud Keychain** is a strong fit—zero server cost, top-tier privacy, and fast local performance—with the main trade-off being occasional iCloud Drive sync latency (seconds, not instant) compared to CloudKit or a custom backend.

---

## 8. Suggested Phased Rollout

1. **Phase 1 — Prep & Keychain Sync:** Add entitlements in [project.yml](../../project.yml), migrate `KeychainCredentialVault` & `KeychainMCPCredentialVault` to support Data Protection Keychain + opt-in `kSecAttrSynchronizable`, and add tombstones to `ProviderWorkspaceState` and `MemoryWorkspaceState`.
2. **Phase 2 — Core iCloud Drive Sync Engine:** Build `iCloudDriveSyncEngine` in `BYOKchatProviderCore` syncing sharded conversations, per-entity workspace records, tombstones, and shared preferences with `NSFileCoordinator`, `NSMetadataQuery`, and deterministic conflict resolution; wire status UI into iOS & macOS Settings.
3. **Phase 3 — On-Demand Attachments & Hardening:** Add lazy blob downloads for `files-v1/`, iCloud identity-change handling, local-endpoint UX, and local-vs-cloud reset options.
