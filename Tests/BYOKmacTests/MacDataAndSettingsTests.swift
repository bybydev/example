import AppKit
import BYOKchatProviderCore
import Foundation
import MacAppFoundation
import Testing

@testable import BYOKmac

@MainActor
@Suite("macOS storage usage, cache cleanup, analytics privacy, and preferences sync")
struct MacDataAndSettingsTests {
  @Test("Storage usage report measures categories and cleanup actions refresh usage")
  func storageUsageAndCleanupActions() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let app = MacAppModel(
      storageEnvironment: context.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await app.start()

    let services = try #require(app.coreServices)
    let dataManagement = try #require(app.dataManagement)

    let conversation = try await services.conversationStore.createConversation(
      providerID: BuiltInProviders.openAIID,
      accountID: ProviderAccountID(rawValue: "acct-storage"),
      modelID: ModelID(rawValue: "gpt-4o")
    )
    // Write a referenced attachment blob plus a derived cached thumbnail so
    // orphan sweeps during reload preserve the original attachment.
    let blobData = Data(repeating: 0xAB, count: 4_096)
    let attachment = ChatAttachment(
      id: "blob-1",
      kind: .file,
      filename: "attachment.bin",
      mimeType: "application/octet-stream",
      data: blobData
    )
    _ = try await services.conversationStore.beginTurn(
      conversationID: conversation.id,
      userText: "Storage breakdown verification message",
      attachments: [attachment]
    )
    try await services.conversationStore.rebuildSearchIndex()

    try await services.fileBlobStore.writeIfAbsent("blob-1", data: blobData, metadata: nil)
    let derivedDir = context.storage.layout.derivedThumbnailsDirectory
    try FileManager.default.createDirectory(at: derivedDir, withIntermediateDirectories: true)
    let thumbnailFile = derivedDir.appendingPathComponent("blob-1_256.jpg", isDirectory: false)
    try Data(repeating: 0xCD, count: 2_048).write(to: thumbnailFile)

    // Write a quarantined unreadable shard alongside the healthy conversation.
    let corruptFile = context.storage.layout.conversationsDirectory
      .appendingPathComponent("corrupt-shard.json.corrupt", isDirectory: false)
    try Data("{ invalid json".utf8).write(to: corruptFile)

    await dataManagement.refreshStorageUsage()

    let initialReport = try #require(dataManagement.storageReport)
    #expect(initialReport.conversationsBytes > 0)
    #expect(initialReport.attachmentsBytes > 0)
    #expect(initialReport.thumbnailCacheBytes > 0)
    #expect(initialReport.searchIndexBytes > 0)
    #expect(initialReport.quarantinedCount == 1)
    #expect(initialReport.quarantinedBytes > 0)
    #expect(initialReport.hasCleanupWarning)
    #expect(dataManagement.quarantinedShardCount == 1)

    // Clear cached thumbnails: derived cache disappears, original attachment stays intact.
    await dataManagement.clearThumbnailCache()
    let afterThumbnails = try #require(dataManagement.storageReport)
    #expect(afterThumbnails.thumbnailCacheBytes == 0)
    #expect(afterThumbnails.attachmentsBytes > 0)
    #expect(try await services.fileBlobStore.loadData("blob-1") == blobData)

    // Clear search index: FTS database files are removed and report refreshes.
    await dataManagement.clearSearchIndex()
    let afterSearch = try #require(dataManagement.storageReport)
    #expect(afterSearch.searchIndexBytes == 0)

    // Purge unreadable shards: corrupt shard removed, healthy conversation preserved.
    await dataManagement.purgeQuarantinedConversations()
    let afterPurge = try #require(dataManagement.storageReport)
    #expect(afterPurge.quarantinedCount == 0)
    #expect(afterPurge.quarantinedBytes == 0)
    #expect(dataManagement.quarantinedShardCount == 0)
    #expect(!FileManager.default.fileExists(atPath: corruptFile.path))
    #expect(await services.conversationStore.containsConversation(conversation.id))

    // Combined clearCache clears both thumbnails and search index together.
    try FileManager.default.createDirectory(at: derivedDir, withIntermediateDirectories: true)
    try Data(repeating: 0xEF, count: 1_024).write(to: thumbnailFile)
    try await services.conversationStore.rebuildSearchIndex()
    await dataManagement.refreshStorageUsage()
    #expect((dataManagement.storageReport?.thumbnailCacheBytes ?? 0) > 0)
    #expect((dataManagement.storageReport?.searchIndexBytes ?? 0) > 0)

    let cleared = await dataManagement.clearCache()
    #expect(cleared)
    let afterClearCache = try #require(dataManagement.storageReport)
    #expect(afterClearCache.thumbnailCacheBytes == 0)
    #expect(afterClearCache.searchIndexBytes == 0)
    #expect(try await services.fileBlobStore.loadData("blob-1") == blobData)
  }

  @Test("Delete all conversations clears pinned conversation IDs")
  func deleteAllConversationsClearsPinnedIDs() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let previousStandardPins = UserDefaults.standard.string(forKey: MacSidebarPinStore.storageKey)
    defer {
      if let previousStandardPins {
        UserDefaults.standard.set(previousStandardPins, forKey: MacSidebarPinStore.storageKey)
      } else {
        UserDefaults.standard.removeObject(forKey: MacSidebarPinStore.storageKey)
      }
    }

    let app = MacAppModel(
      storageEnvironment: context.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await app.start()

    let services = try #require(app.coreServices)
    let dataManagement = try #require(app.dataManagement)
    let conversation = try await services.conversationStore.createConversation(
      providerID: BuiltInProviders.openAIID,
      accountID: ProviderAccountID(rawValue: "acct-pin"),
      modelID: ModelID(rawValue: "gpt-4o")
    )

    UserDefaults.standard.set(conversation.id.rawValue, forKey: MacSidebarPinStore.storageKey)
    let suiteDefaults = context.storage.makeUserDefaults()
    suiteDefaults.set(conversation.id.rawValue, forKey: MacSidebarPinStore.storageKey)

    await dataManagement.deleteAllConversations()

    #expect((await services.conversationStore.conversationSummaries()).isEmpty)
    #expect(UserDefaults.standard.string(forKey: MacSidebarPinStore.storageKey) == nil)
    #expect(suiteDefaults.string(forKey: MacSidebarPinStore.storageKey) == nil)
  }

  @Test("Reset application data clears pinned conversation IDs and default system prompt")
  func resetClearsPinnedIDsAndDefaultPrompt() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let previousStandardPins = UserDefaults.standard.string(forKey: MacSidebarPinStore.storageKey)
    let previousStandardPrompt = UserDefaults.standard.string(forKey: "defaultSystemPrompt")
    defer {
      if let previousStandardPins {
        UserDefaults.standard.set(previousStandardPins, forKey: MacSidebarPinStore.storageKey)
      } else {
        UserDefaults.standard.removeObject(forKey: MacSidebarPinStore.storageKey)
      }
      if let previousStandardPrompt {
        UserDefaults.standard.set(previousStandardPrompt, forKey: "defaultSystemPrompt")
      } else {
        UserDefaults.standard.removeObject(forKey: "defaultSystemPrompt")
      }
    }

    let app = MacAppModel(
      storageEnvironment: context.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await app.start()

    app.preferences.defaultSystemPrompt = "Be concise."
    UserDefaults.standard.set("conv-pinned", forKey: MacSidebarPinStore.storageKey)
    let suiteDefaults = context.storage.makeUserDefaults()
    suiteDefaults.set("conv-pinned", forKey: MacSidebarPinStore.storageKey)

    let dataManagement = try #require(app.dataManagement)
    await dataManagement.resetApplicationDataKeepingBackup()

    #expect(app.isReady)
    #expect(app.preferences.defaultSystemPrompt.isEmpty)
    #expect(UserDefaults.standard.string(forKey: MacSidebarPinStore.storageKey) == nil)
    #expect(suiteDefaults.string(forKey: MacSidebarPinStore.storageKey) == nil)
  }

  @Test("Anonymous usage respects kill switch, uses in-memory configuration, and persists preference")
  func analyticsOptOutPersistenceAndConfiguration() async throws {
    let suiteName = "byokchat.mac.tests.analytics.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    // Kill switch disables collection and prevents exposing an active analytics client.
    #expect(BYOKProductAnalyticsPolicy.isDisabled)
    #expect(!MacAppAnalytics.isFeatureEnabled)
    #expect(MacAppAnalytics.activeClient == nil)
    #expect(MacAppAnalytics.isSuppressedForTesting)
    #expect(!MacAppAnalytics.isEnabled)
    #expect(!MacAppAnalytics.configuration.enabled)
    #expect(MacAppAnalytics.configuration.storageMode == .inMemory)
    #expect(
      MacAppAnalytics.configuration.uploadInterval == AppAnalyticsConfiguration.defaultUploadInterval
    )

    // Stored preference defaults to true, but kill switch still blocks collection.
    #expect(MacAppAnalytics.shareUsageDataPreference(in: defaults))
    #expect(!MacAppAnalytics.isCollectionAllowed(in: defaults, ignoreTestSuppression: true))
    #expect(
      MacAppAnalytics.isCollectionAllowed(
        in: defaults,
        ignoreTestSuppression: true,
        ignoreKillSwitch: true
      )
    )

    await MacAppAnalytics.setEnabled(false, defaults: defaults)
    #expect(!MacAppAnalytics.shareUsageDataPreference(in: defaults))
    #expect(!MacAppAnalytics.isCollectionAllowed(in: defaults, ignoreTestSuppression: true))
    #expect(
      !MacAppAnalytics.isCollectionAllowed(
        in: defaults,
        ignoreTestSuppression: true,
        ignoreKillSwitch: true
      )
    )

    // Preferences model reads and persists the same key while kill switch continues blocking sends.
    let reloadedPrefs = MacPreferencesModel(defaults: defaults)
    #expect(!reloadedPrefs.shareUsageData)
    reloadedPrefs.shareUsageData = true
    #expect(MacAppAnalytics.shareUsageDataPreference(in: defaults))
    #expect(!MacAppAnalytics.isCollectionAllowed(in: defaults, ignoreTestSuppression: true))
    #expect(
      MacAppAnalytics.isCollectionAllowed(
        in: defaults,
        ignoreTestSuppression: true,
        ignoreKillSwitch: true
      )
    )

    #expect(
      MacAppAnalytics.providerComponent(prefix: "chat", providerKind: .anthropic)
        == "chat_anthropic"
    )
    #expect(
      MacAppAnalytics.providerComponent(prefix: "provider", providerID: BuiltInProviders.openRouterID)
        == "provider_openrouter"
    )
    #expect(
      MacAppAnalytics.providerComponent(prefix: "chat", providerID: nil) == "chat_custom"
    )
  }

  @Test("Paywall URLs and simulated product prices match iOS parity")
  func paywallURLsAndSimulatedPrices() {
    #expect(
      MacPurchaseStore.appStoreURL.absoluteString
        == "https://apps.apple.com/app/id6799335915"
    )
    #expect(
      MacPurchaseStore.writeReviewURL.absoluteString
        == "https://apps.apple.com/app/id6799335915?action=write-review"
    )
    #expect(MacPurchaseStore.websiteURL.absoluteString == "https://byok.pro/")
    #expect(MacPurchaseStore.contactURL.absoluteString == "https://byok.pro/contact")
    #expect(MacPurchaseStore.privacyURL.absoluteString == "https://byok.pro/privacy")
    #expect(MacPurchaseStore.termsURL.absoluteString == "https://byok.pro/terms")
    #expect(MacPurchaseStore.paywallConfiguration.privacyURL == MacPurchaseStore.privacyURL)
    #expect(MacPurchaseStore.paywallConfiguration.termsURL == MacPurchaseStore.termsURL)

    let productsByID = Dictionary(
      uniqueKeysWithValues: MacPurchaseStore.simulatedProducts.map { ($0.id, $0) }
    )
    #expect(productsByID[MacPurchaseStore.monthlyProductID]?.displayPrice == "$6.99")
    #expect(productsByID[MacPurchaseStore.monthlyProductID]?.price == 6.99)
    #expect(productsByID[MacPurchaseStore.yearlyProductID]?.displayPrice == "$29.99")
    #expect(productsByID[MacPurchaseStore.yearlyProductID]?.price == 29.99)
    #expect(productsByID[MacPurchaseStore.lifetimeProductID]?.displayPrice == "$49.99")
    #expect(productsByID[MacPurchaseStore.lifetimeProductID]?.price == 49.99)
  }

  @Test("App Store promo QR code generator renders a valid square image")
  func appStorePromoQRCodeGeneration() throws {
    #expect(MacQRCodeGenerator.image(for: "") == nil)

    let image = try #require(MacQRCodeGenerator.appStoreQRImage)
    #expect(image.size.width > 0)
    #expect(image.size.width == image.size.height)
  }

  @Test("Default system prompt normalization trims outer whitespace while preserving internal newlines")
  func defaultSystemPromptNormalization() throws {
    let suiteName = "byokchat.mac.tests.defaultPrompt.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    defaults.set("   \n\t  ", forKey: "defaultSystemPrompt")
    let preferences = MacPreferencesModel(defaults: defaults)
    #expect(preferences.defaultSystemPrompt.isEmpty)
    #expect(!preferences.hasDefaultSystemPrompt)

    #expect(
      MacPreferencesModel.normalizedSystemPrompt("  Line 1\n\nLine 2  \n") == "Line 1\n\nLine 2"
    )

    preferences.defaultSystemPrompt = "   \n  "
    #expect(preferences.defaultSystemPrompt.isEmpty)
    #expect(!preferences.hasDefaultSystemPrompt)
    #expect(defaults.string(forKey: "defaultSystemPrompt") == "")

    preferences.defaultSystemPrompt = "  Be direct.\nExplain trade-offs.  "
    #expect(preferences.defaultSystemPrompt == "Be direct.\nExplain trade-offs.")
    #expect(preferences.hasDefaultSystemPrompt)
    #expect(defaults.string(forKey: "defaultSystemPrompt") == "Be direct.\nExplain trade-offs.")
  }

  @Test("Syncing default system prompt updates only untouched empty chats and matching new-chat drafts")
  func syncDefaultSystemPromptUpdatesOnlyEligibleChats() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let services = try makeIsolatedServices(environment: context.storage)
    try await services.loadStoredState()

    let account = try await services.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-test",
      defaultModelID: "gpt-4o"
    )
    let model = ProviderModel(
      providerID: BuiltInProviders.openAIID,
      id: "gpt-4o",
      displayName: "GPT-4o"
    )
    try await services.providerWorkspace.mergeModels([model], for: account.id)

    let projectWithInstructions = try await services.projectWorkspace.createProject(
      name: "Docs",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Always reply in JSON."
    )
    let projectWithoutInstructions = try await services.projectWorkspace.createProject(
      name: "Scratch",
      symbolName: "folder.fill",
      accentID: "green",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "   "
    )

    let defaults = context.storage.makeUserDefaults()
    let preferences = MacPreferencesModel(defaults: defaults)
    preferences.defaultSystemPrompt = "Old default"

    // 1. Untouched empty standalone chat -> should update.
    let emptyStandalone = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o",
      systemPrompt: "Old default"
    )
    // 2. Untouched empty chat in project without instructions -> should update.
    let emptyBlankProject = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o",
      systemPrompt: "Old default"
    )
    try await services.projectWorkspace.assignConversation(
      emptyBlankProject.id,
      to: projectWithoutInstructions.id
    )
    // 3. Empty chat in project WITH instructions -> must stay unchanged.
    let emptyInstructedProject = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o",
      systemPrompt: "Always reply in JSON."
    )
    try await services.projectWorkspace.assignConversation(
      emptyInstructedProject.id,
      to: projectWithInstructions.id
    )
    // 4. Empty chat with custom system prompt -> must stay unchanged.
    let emptyCustomPrompt = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o",
      systemPrompt: "Custom standalone prompt"
    )
    // 5. Chat with existing messages -> must stay unchanged.
    let sentChat = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o",
      systemPrompt: "Old default"
    )
    _ = try await services.conversationStore.beginTurn(
      conversationID: sentChat.id,
      userText: "Hello"
    )

    let providers = MacProviderModel(services: services)
    try await providers.load()
    let session = MacChatSessionModel(
      services: services,
      providers: providers,
      preferences: preferences,
      initialSummaries: await services.conversationStore.conversationSummaries()
    )

    // Draft new chat matching old default should also sync.
    _ = await session.updateChatSettings(
      conversationID: nil,
      systemPrompt: "Old default",
      options: ProviderRequestOptions()
    )

    preferences.defaultSystemPrompt = "New default"
    await session.syncDefaultSystemPrompt(from: "Old default", to: "New default")

    #expect(
      (try await services.conversationStore.conversation(id: emptyStandalone.id)).systemPrompt
        == "New default"
    )
    #expect(
      (try await services.conversationStore.conversation(id: emptyBlankProject.id)).systemPrompt
        == "New default"
    )
    #expect(
      (try await services.conversationStore.conversation(id: emptyInstructedProject.id)).systemPrompt
        == "Always reply in JSON."
    )
    #expect(
      (try await services.conversationStore.conversation(id: emptyCustomPrompt.id)).systemPrompt
        == "Custom standalone prompt"
    )
    #expect(
      (try await services.conversationStore.conversation(id: sentChat.id)).systemPrompt
        == "Old default"
    )
    #expect(session.effectiveSystemPrompt(for: nil, project: nil) == "New default")

    // Custom draft override must NOT be overwritten when default is cleared.
    _ = await session.updateChatSettings(
      conversationID: nil,
      systemPrompt: "Custom draft prompt",
      options: ProviderRequestOptions()
    )
    preferences.defaultSystemPrompt = ""
    await session.syncDefaultSystemPrompt(from: "New default", to: "")

    #expect(
      (try await services.conversationStore.conversation(id: emptyStandalone.id)).systemPrompt
        == ""
    )
    #expect(session.effectiveSystemPrompt(for: nil, project: nil) == "Custom draft prompt")
  }

  @Test("Global reusable prompts persist, validate, reset, and round-trip in backups")
  func globalPromptPresetsPersistenceResetAndBackup() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let defaults = context.storage.makeUserDefaults()
    let preferences = MacPreferencesModel(defaults: defaults)
    #expect(preferences.globalPromptPresets.isEmpty)

    let first = ProjectPromptPreset(id: "g1", name: "  Summarize  ", prompt: "  Give 3 bullets.  ")
    #expect(preferences.upsertGlobalPromptPreset(first) == nil)
    #expect(preferences.globalPromptPresets.count == 1)
    #expect(preferences.globalPromptPresets.first?.name == "Summarize")
    #expect(preferences.globalPromptPresets.first?.prompt == "Give 3 bullets.")

    // Duplicate name rejected.
    let duplicateError = preferences.upsertGlobalPromptPreset(
      ProjectPromptPreset(id: "g2", name: "summarize", prompt: "Other")
    )
    #expect(duplicateError != nil)

    // Persists across reload.
    let reloaded = MacPreferencesModel(defaults: defaults)
    #expect(reloaded.globalPromptPresets == preferences.globalPromptPresets)

    // Full backup export + import merge & replace.
    let app = MacAppModel(
      storageEnvironment: context.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await app.start()
    let dataManagement = try #require(app.dataManagement)

    #expect(
      app.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g3", name: "Proofread", prompt: "Fix grammar and clarity.")
      ) == nil
    )

    let backupURL = context.parent.appendingPathComponent("global-prompts-backup.byokchat")
    let preview = await dataManagement.loadExportPreview()
    let exportSelection = BYOKBackupSelection.allAvailable(for: preview.availability)
    let manifest = try #require(
      await dataManagement.exportBackupArchive(to: backupURL, selection: exportSelection)
    )
    #expect(manifest.sourcePlatform == .macos)
    #expect(manifest.availability.isAvailable(.prompts))

    app.preferences.deleteGlobalPromptPreset("g3")
    #expect(app.preferences.globalPromptPresets.map(\.id) == ["g1"])

    let inspection = try await dataManagement.inspectBackupArchive(at: backupURL)
    let restoreSelection = BYOKBackupSelection.allAvailable(for: inspection.manifest.availability)
    _ = await dataManagement.importBackupArchive(
      from: backupURL,
      strategy: .keepExisting,
      selection: restoreSelection
    )
    #expect(Set(app.preferences.globalPromptPresets.map(\.id)) == ["g1", "g3"])

    #expect(
      app.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g4", name: "Local Only", prompt: "Only before replace.")
      ) == nil
    )
    _ = await dataManagement.importBackupArchive(
      from: backupURL,
      strategy: .replaceExisting,
      selection: restoreSelection
    )
    #expect(Set(app.preferences.globalPromptPresets.map(\.id)) == ["g1", "g3"])

    app.preferences.reset()
    #expect(app.preferences.globalPromptPresets.isEmpty)
  }

  @Test("Replace backup import prunes stale pending attachments and clears stale Quick Chat selection")
  func replaceBackupPrunesPendingAttachmentsAndQuickChat() async throws {
    let context = makeTestContext()
    defer { context.cleanup() }

    let app = MacAppModel(
      storageEnvironment: context.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await app.start()

    let services = try #require(app.coreServices)
    let dataManagement = try #require(app.dataManagement)
    let pendingStore = try #require(app.pendingAttachmentStore)

    let account = try await services.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-test",
      defaultModelID: "gpt-4o"
    )
    try await services.providerWorkspace.mergeModels(
      [ProviderModel(providerID: account.providerID, id: "gpt-4o", displayName: "GPT-4o")],
      for: account.id
    )
    let conversation = try await services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o"
    )
    let turn = try await services.conversationStore.beginTurn(
      conversationID: conversation.id,
      userText: "Hello"
    )
    _ = try await services.conversationStore.completeMessage(
      conversationID: conversation.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "Hi",
        providerID: account.providerID,
        accountID: account.id,
        modelID: "gpt-4o"
      )
    )

    let backupURL = context.parent.appendingPathComponent("replace-cleanup-backup.byokchat")
    let preview = await dataManagement.loadExportPreview()
    let selection = BYOKBackupSelection.allAvailable(for: preview.availability)
    _ = try #require(await dataManagement.exportBackupArchive(to: backupURL, selection: selection))

    let staleAttachment = ChatAttachment(
      id: "pending-stale-1",
      kind: .file,
      filename: "draft.txt",
      mimeType: "text/plain",
      data: Data("pending".utf8)
    )
    _ = try await pendingStore.append([staleAttachment], to: MacPendingAttachmentStore.key(for: conversation.id))
    app.quickChat.conversationID = conversation.id
    app.quickChat.pendingAttachments = [staleAttachment]

    let inspection = try await dataManagement.inspectBackupArchive(at: backupURL)
    let restoreSelection = BYOKBackupSelection.allAvailable(for: inspection.manifest.availability)
    _ = await dataManagement.importBackupArchive(
      from: backupURL,
      strategy: .replaceExisting,
      selection: restoreSelection
    )

    let refreshedPendingStore = try #require(app.pendingAttachmentStore)
    #expect(await refreshedPendingStore.attachments(for: MacPendingAttachmentStore.key(for: conversation.id)).isEmpty)
    #expect(app.quickChat.conversationID == nil)
    #expect(app.quickChat.pendingAttachments.isEmpty)
  }

  @Test("MacPreferencesModel persists and resets Web Access toggles")
  func webAccessPreferencesPersistAndReset() {
    let context = makeTestContext()
    defer { context.cleanup() }

    let defaults = context.storage.makeUserDefaults()
    let preferences = MacPreferencesModel(defaults: defaults)
    #expect(preferences.webSearchEnabled == true)
    #expect(preferences.webFetchEnabled == true)

    preferences.webSearchEnabled = false
    preferences.webFetchEnabled = false

    let reloaded = MacPreferencesModel(defaults: defaults)
    #expect(reloaded.webSearchEnabled == false)
    #expect(reloaded.webFetchEnabled == false)

    reloaded.reset()
    #expect(reloaded.webSearchEnabled == true)
    #expect(reloaded.webFetchEnabled == true)
  }

  @Test("Full macOS backup export and import round-trips workspaces, prompts, and memory")
  func fullMacBackupRoundTripIncludesMemory() async throws {
    let sourceContext = makeTestContext()
    defer { sourceContext.cleanup() }

    let sourceApp = MacAppModel(
      storageEnvironment: sourceContext.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await sourceApp.start()
    #expect(sourceApp.isReady)

    let sourceServices = try #require(sourceApp.coreServices)
    let sourceMemory = try #require(sourceApp.memory)
    let sourceData = try #require(sourceApp.dataManagement)

    let account = try await sourceServices.accountManager.createAccount(
      kind: .openai,
      label: "OpenAI",
      credential: "sk-mac-backup",
      defaultModelID: "gpt-4o"
    )
    try await sourceServices.providerWorkspace.mergeModels(
      [ProviderModel(providerID: account.providerID, id: "gpt-4o", displayName: "GPT-4o")],
      for: account.id
    )
    let conversation = try await sourceServices.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "gpt-4o"
    )
    let turn = try await sourceServices.conversationStore.beginTurn(
      conversationID: conversation.id,
      userText: "Backup macOS state"
    )
    _ = try await sourceServices.conversationStore.completeMessage(
      conversationID: conversation.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "Backed up.",
        providerID: account.providerID,
        accountID: account.id,
        modelID: "gpt-4o"
      )
    )
    _ = try await sourceServices.projectWorkspace.createProject(
      name: "Mac Backup Project",
      symbolName: "folder.fill",
      accentID: "blue",
      accountID: account.id,
      modelID: "gpt-4o",
      instructions: "Project rules"
    )
    _ = try await sourceServices.libraryStore.add(
      filename: "mac-doc.txt",
      mimeType: "text/plain",
      data: Data("library bytes".utf8)
    )
    let server = MCPRemoteServer(
      id: "mac-backup-mcp",
      name: "Docs MCP",
      endpoint: try #require(URL(string: "https://mcp.example.com/mac"))
    )
    try await sourceServices.mcpRuntime.saveServer(server, credential: nil)

    sourceApp.preferences.defaultSystemPrompt = "Be concise on Mac."
    #expect(
      sourceApp.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g-mac", name: "Summarize", prompt: "Give 3 bullets.")
      ) == nil
    )
    await sourceMemory.setSavedMemoriesEnabled(true)
    await sourceMemory.setReferencePastChatsEnabled(true)
    #expect(await sourceMemory.addMemory("Works on macOS SwiftUI"))

    let backupURL = sourceContext.parent.appendingPathComponent("mac-full-backup.byokchat")
    let preview = await sourceData.loadExportPreview()
    #expect(preview.availability.isAvailable(.providers))
    #expect(preview.availability.isAvailable(.chats))
    #expect(preview.availability.isAvailable(.projects))
    #expect(preview.availability.isAvailable(.library))
    #expect(preview.availability.isAvailable(.mcp))
    #expect(preview.availability.isAvailable(.prompts))
    #expect(preview.availability.isAvailable(.memory))

    let exportSelection = BYOKBackupSelection.allAvailable(for: preview.availability)
    let manifest = try #require(
      await sourceData.exportBackupArchive(to: backupURL, selection: exportSelection)
    )
    #expect(manifest.sourcePlatform == .macos)
    #expect(manifest.availability.isAvailable(.memory))

    let destContext = makeTestContext()
    defer { destContext.cleanup() }

    let destApp = MacAppModel(
      storageEnvironment: destContext.storage,
      coreServicesFactory: { try makeIsolatedServices(environment: $0) }
    )
    await destApp.start()
    #expect(destApp.isReady)

    let destMemory = try #require(destApp.memory)
    let destData = try #require(destApp.dataManagement)
    destApp.preferences.defaultSystemPrompt = "Keep local Mac default."
    #expect(
      destApp.preferences.upsertGlobalPromptPreset(
        ProjectPromptPreset(id: "g-local-mac", name: "Local Only", prompt: "Keep on merge.")
      ) == nil
    )
    #expect(await destMemory.addMemory("Local Mac fact"))

    let inspection = try await destData.inspectBackupArchive(at: backupURL)
    let restoreSelection = BYOKBackupSelection.allAvailable(for: inspection.manifest.availability)

    _ = try #require(
      await destData.importBackupArchive(
        from: backupURL,
        strategy: .keepExisting,
        selection: restoreSelection
      )
    )
    #expect(destData.errorMessage == nil)
    #expect(destApp.providers?.accounts.map(\.id) == [account.id])
    #expect(destApp.chats?.conversationSummaries.count == 1)
    #expect(destApp.workspace?.projects.map(\.name) == ["Mac Backup Project"])
    #expect(destApp.workspace?.libraryEntries.map(\.filename) == ["mac-doc.txt"])
    #expect(destApp.mcp?.servers.map(\.id) == ["mac-backup-mcp"])
    #expect(destApp.preferences.defaultSystemPrompt == "Keep local Mac default.")
    #expect(Set(destApp.preferences.globalPromptPresets.map(\.id)) == ["g-local-mac", "g-mac"])
    #expect(
      Set((destApp.memory?.items ?? []).map(\.content))
        == ["Local Mac fact", "Works on macOS SwiftUI"]
    )

    _ = try #require(
      await destData.importBackupArchive(
        from: backupURL,
        strategy: .replaceExisting,
        selection: restoreSelection
      )
    )
    #expect(destData.errorMessage == nil)
    #expect(destApp.preferences.defaultSystemPrompt == "Be concise on Mac.")
    #expect(destApp.preferences.globalPromptPresets.map(\.id) == ["g-mac"])
    #expect(destApp.memory?.items.map(\.content) == ["Works on macOS SwiftUI"])
    #expect(destApp.memory?.settings.savedMemoriesEnabled == true)
    #expect(destApp.memory?.settings.referencePastChatsEnabled == true)
  }
}

private struct MacDataAndSettingsTestContext {
  let parent: URL
  let suiteName: String
  let storage: BYOKStorageEnvironment

  func cleanup() {
    try? FileManager.default.removeItem(at: parent)
    UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
  }
}

private func makeTestContext() -> MacDataAndSettingsTestContext {
  let parent = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-mac-data-settings-tests-\(UUID().uuidString)", isDirectory: true)
  let suiteName = "byok-mac-data-settings-tests-\(UUID().uuidString)"
  let storage = BYOKStorageEnvironment(
    rootDirectory: parent.appendingPathComponent("Workspace", isDirectory: true),
    userDefaultsSuiteName: suiteName,
    credentialService: "tests.byok.mac.data-settings.credentials.\(UUID().uuidString)",
    mcpCredentialService: "tests.byok.mac.data-settings.mcp.\(UUID().uuidString)",
    telemetryDirectory: parent.appendingPathComponent("Telemetry", isDirectory: true)
  )
  return MacDataAndSettingsTestContext(parent: parent, suiteName: suiteName, storage: storage)
}

private func makeIsolatedServices(environment: BYOKStorageEnvironment) throws -> BYOKCoreServices {
  try BYOKCoreServices(
    environment: environment,
    credentialVault: InMemoryCredentialVault(),
    mcpCredentialVault: InMemoryMCPCredentialVault()
  )
}
