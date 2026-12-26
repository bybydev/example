import BYOKchatProviderCore
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import Testing

@testable import BYOKmac

@MainActor
@Suite("macOS Menu Bar & Floating Quick Chat")
struct MacQuickChatTests {
  @Test("Shortcut validation requires primary modifier or function key and formats symbols")
  func shortcutValidationAndFormatting() {
    #expect(MacQuickChatShortcut.defaultShortcut.isValid)
    #expect(MacQuickChatShortcut.defaultShortcut.displayString == "⌥⇧Space")

    let custom = MacQuickChatShortcut(keyCode: 40, modifiers: [.command, .control, .shift, .option])
    #expect(custom.isValid)
    #expect(custom.displayString == "⌃⌥⇧⌘K")

    // Bare key or Shift-only printable key should be rejected to avoid breaking typing.
    #expect(!MacQuickChatShortcut.isValid(keyCode: 0, modifiers: []))
    #expect(!MacQuickChatShortcut.isValid(keyCode: 0, modifiers: [.shift]))
    // Modifier-only keyCodes (e.g. Command = 55) should be rejected.
    #expect(!MacQuickChatShortcut.isValid(keyCode: 55, modifiers: [.command]))
    // Function key with Shift is allowed.
    #expect(MacQuickChatShortcut.isValid(keyCode: 96, modifiers: [.shift]))
    #expect(MacQuickChatShortcut(keyCode: 96, modifiers: [.shift]).displayString == "⇧F5")
  }

  @Test("Carbon modifier conversion maps all four modifier flags")
  func carbonModifierMapping() {
    let all: MacHotkeyModifiers = [.command, .option, .control, .shift]
    let carbon = MacGlobalHotkeyManager.carbonModifiers(from: all)
    #expect(carbon & UInt32(cmdKey) != 0)
    #expect(carbon & UInt32(optionKey) != 0)
    #expect(carbon & UInt32(controlKey) != 0)
    #expect(carbon & UInt32(shiftKey) != 0)
    #expect(MacGlobalHotkeyManager.carbonModifiers(from: []) == 0)
  }

  @Test("Frame policy clamps oversized and off-screen frames into visible bounds")
  func framePolicyClampingAndAnchoring() {
    let screen = CGRect(x: 0, y: 25, width: 1440, height: 875)

    let offscreen = CGRect(x: 2000, y: -200, width: 200, height: 200)
    let clamped = MacQuickChatFramePolicy.clampedFrame(offscreen, visibleFrame: screen)
    #expect(clamped.width == MacQuickChatFramePolicy.minimumSize.width)
    #expect(clamped.height == MacQuickChatFramePolicy.minimumSize.height)
    #expect(clamped.maxX <= screen.maxX)
    #expect(clamped.minY >= screen.minY)

    let statusItemFrame = CGRect(x: 1380, y: 900, width: 28, height: 24)
    let anchored = MacQuickChatFramePolicy.defaultFrame(
      statusItemFrame: statusItemFrame,
      visibleFrame: screen
    )
    #expect(anchored.width == MacQuickChatFramePolicy.defaultSize.width)
    #expect(anchored.height == MacQuickChatFramePolicy.defaultSize.height)
    #expect(anchored.minX >= screen.minX)
    #expect(anchored.maxX <= screen.maxX)
    #expect(anchored.maxY <= screen.maxY)
  }

  @Test("Preferences persist Quick Chat settings including explicitly cleared shortcut")
  func quickChatPreferencesPersistence() throws {
    let suiteName = "byokchat.tests.quickchat.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let initial = MacPreferencesModel(defaults: defaults)
    #expect(initial.showMenuBarQuickChat == true)
    #expect(initial.quickChatAlwaysOnTop == true)
    #expect(initial.quickChatTemporaryDefault == true)
    #expect(initial.quickChatShortcut == .defaultShortcut)
    #expect(initial.quickChatPanelFrame == nil)

    initial.showMenuBarQuickChat = false
    initial.quickChatAlwaysOnTop = false
    initial.quickChatTemporaryDefault = false
    let customShortcut = MacQuickChatShortcut(keyCode: 40, modifiers: [.option, .command])
    initial.quickChatShortcut = customShortcut
    let savedFrame = CGRect(x: 120, y: 180, width: 440, height: 580)
    initial.quickChatPanelFrame = savedFrame

    let reloaded = MacPreferencesModel(defaults: defaults)
    #expect(reloaded.showMenuBarQuickChat == false)
    #expect(reloaded.quickChatAlwaysOnTop == false)
    #expect(reloaded.quickChatTemporaryDefault == false)
    #expect(reloaded.quickChatShortcut == customShortcut)
    #expect(reloaded.quickChatPanelFrame == savedFrame)

    // Clearing the shortcut must stay nil across restarts instead of reverting to default.
    reloaded.quickChatShortcut = nil
    let afterClear = MacPreferencesModel(defaults: defaults)
    #expect(afterClear.quickChatShortcut == nil)

    afterClear.reset()
    #expect(afterClear.showMenuBarQuickChat == true)
    #expect(afterClear.quickChatAlwaysOnTop == true)
    #expect(afterClear.quickChatTemporaryDefault == true)
    #expect(afterClear.quickChatShortcut == .defaultShortcut)
    #expect(afterClear.quickChatPanelFrame == nil)
    #expect(afterClear.webSearchEnabled == true)
    #expect(afterClear.webFetchEnabled == true)

    afterClear.webSearchEnabled = false
    afterClear.webFetchEnabled = false
    let reloadedWebAccess = MacPreferencesModel(defaults: defaults)
    #expect(reloadedWebAccess.webSearchEnabled == false)
    #expect(reloadedWebAccess.webFetchEnabled == false)
    reloadedWebAccess.reset()
    #expect(reloadedWebAccess.webSearchEnabled == true)
    #expect(reloadedWebAccess.webFetchEnabled == true)
  }

  @Test("Quick Chat model resets cleanly and reconciles deleted conversations")
  func quickChatModelResetAndReconcile() async {
    let quickChat = MacQuickChatModel(defaultTemporary: false)
    let convoA = ConversationID(rawValue: "conv-a")
    let convoB = ConversationID(rawValue: "conv-b")

    quickChat.conversationID = convoA
    quickChat.freshDraft = "hello"
    let focusBefore = quickChat.composerFocusRequestID

    await quickChat.startNewQuickChat(pendingStore: nil)
    #expect(quickChat.conversationID == nil)
    #expect(quickChat.freshDraft.isEmpty)
    #expect(quickChat.pendingAttachments.isEmpty)
    #expect(quickChat.composerFocusRequestID == focusBefore + 1)

    quickChat.openPersistedConversation(convoA, temporaryChats: nil)
    #expect(quickChat.conversationID == convoA)

    quickChat.conversationID = convoA
    await quickChat.reconcileDeletedConversations(validIDs: [convoA, convoB], pendingStore: nil)
    #expect(quickChat.conversationID == convoA)

    await quickChat.reconcileDeletedConversations(validIDs: [convoB], pendingStore: nil)
    #expect(quickChat.conversationID == nil)
  }

  @Test("App model main-window handoff and quick chat requests are consumed once")
  func appModelHandoffRequests() {
    let appModel = MacAppModel()
    let targetID = ConversationID(rawValue: "conv-handoff")

    #expect(appModel.consumeRequestedMainWindowConversationID() == nil)
    #expect(appModel.consumeRequestedOpenProvidersInMainWindow() == false)

    appModel.requestOpenConversationInMainWindow(targetID)
    #expect(appModel.openConversationRequestID == 1)
    #expect(appModel.consumeRequestedMainWindowConversationID() == targetID)
    #expect(appModel.consumeRequestedMainWindowConversationID() == nil)

    appModel.requestOpenProvidersInMainWindow()
    #expect(appModel.openProvidersRequestID == 1)
    #expect(appModel.consumeRequestedOpenProvidersInMainWindow() == true)
    #expect(appModel.consumeRequestedOpenProvidersInMainWindow() == false)

    appModel.requestToggleQuickChat()
    #expect(appModel.quickChatToggleRequestID == 1)

    appModel.requestNewQuickChat()
    #expect(appModel.quickChatNewRequestID == 1)

    let emptyPopOut = appModel.consumeRequestedQuickChatPopOut()
    #expect(emptyPopOut.hasRequest == false)
    #expect(emptyPopOut.conversationID == nil)

    appModel.requestToggleQuickChat(conversationID: targetID)
    #expect(appModel.quickChatPopOutRequestID == 1)
    let populatedPopOut = appModel.consumeRequestedQuickChatPopOut()
    #expect(populatedPopOut.hasRequest == true)
    #expect(populatedPopOut.conversationID == targetID)
    #expect(appModel.consumeRequestedQuickChatPopOut().hasRequest == false)

    appModel.requestToggleQuickChat(conversationID: nil)
    #expect(appModel.quickChatPopOutRequestID == 2)
    let freshPopOut = appModel.consumeRequestedQuickChatPopOut()
    #expect(freshPopOut.hasRequest == true)
    #expect(freshPopOut.conversationID == nil)
  }

  @Test("Temporary Quick Chat defaults ON, remembers last toggle, and ignores persisted reconciliation")
  func temporaryModeToggleGuardsAndReconciliation() async {
    let quickChat = MacQuickChatModel()
    let tempID = ConversationID(rawValue: "temp-conv")
    let persistedID = ConversationID(rawValue: "persisted-conv")

    #expect(quickChat.isTemporary == true)
    #expect(quickChat.canToggleTemporary == true)

    quickChat.conversationID = tempID
    #expect(quickChat.canToggleTemporary == false)

    // Main-window deletions must not clear an active temporary conversation.
    await quickChat.reconcileDeletedConversations(validIDs: [persistedID], pendingStore: nil)
    #expect(quickChat.isTemporary == true)
    #expect(quickChat.conversationID == tempID)

    // Popping out a persisted conversation exits temporary mode for that chat,
    // without forgetting the user's preferred temporary default for new chats.
    quickChat.openPersistedConversation(persistedID, temporaryChats: nil)
    #expect(quickChat.isTemporary == false)
    #expect(quickChat.conversationID == persistedID)

    // Starting a new Quick Chat restores the remembered temporary preference (ON by default).
    await quickChat.startNewQuickChat(pendingStore: nil)
    #expect(quickChat.conversationID == nil)
    #expect(quickChat.canToggleTemporary == true)
    #expect(quickChat.isTemporary == true)

    // A model initialized with remembered OFF starts new chats in normal mode.
    let savedDefault = MacQuickChatModel(defaultTemporary: false)
    #expect(savedDefault.isTemporary == false)
    savedDefault.conversationID = persistedID
    await savedDefault.startNewQuickChat(pendingStore: nil)
    #expect(savedDefault.conversationID == nil)
    #expect(savedDefault.isTemporary == false)
  }

  @Test("Temporary Quick Chat keeps data off disk until explicitly saved")
  func temporaryQuickChatIsolationAndPromotion() async throws {
    let parent = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-mac-quickchat-temp-\(UUID().uuidString)", isDirectory: true)
    let root = parent.appendingPathComponent("Workspace", isDirectory: true)
    let telemetry = parent.appendingPathComponent("Telemetry", isDirectory: true)
    let suiteName = "byok-mac-quickchat-temp-\(UUID().uuidString)"
    defer {
      try? FileManager.default.removeItem(at: parent)
      UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }

    let storage = BYOKStorageEnvironment(
      rootDirectory: root,
      userDefaultsSuiteName: suiteName,
      credentialService: "tests.byok.mac.quickchat.credentials.\(UUID().uuidString)",
      mcpCredentialService: "tests.byok.mac.quickchat.mcp.\(UUID().uuidString)",
      telemetryDirectory: telemetry
    )
    let appModel = MacAppModel(
      storageEnvironment: storage,
      coreServicesFactory: { env in
        try BYOKCoreServices(
          environment: env,
          credentialVault: InMemoryCredentialVault(),
          mcpCredentialVault: InMemoryMCPCredentialVault()
        )
      }
    )
    await appModel.start()

    let services = try #require(appModel.coreServices)
    let persistedChats = try #require(appModel.chats)
    let tempChats = try #require(appModel.temporaryQuickChats)
    let pendingStore = try #require(appModel.pendingAttachmentStore)
    let quickChat = appModel.quickChat
    #expect(quickChat.isTemporary == true)
    #expect(appModel.preferences.quickChatTemporaryDefault == true)

    // Toggling Temporary OFF persists the user's choice for future new Quick Chats.
    await quickChat.setTemporary(false, appModel: appModel)
    #expect(quickChat.isTemporary == false)
    #expect(appModel.preferences.quickChatTemporaryDefault == false)

    // Turning Temporary ON moves staged attachments out of the disk manifest into memory
    // and persists the choice back to ON.
    let payload = Data("ephemeral payload".utf8)
    let staged = ChatAttachment(
      kind: .file,
      filename: "scratch.txt",
      mimeType: "text/plain",
      data: payload
    )
    await quickChat.appendAttachments([staged], targetConversationID: nil, appModel: appModel)
    #expect(await pendingStore.attachments(for: MacQuickChatModel.freshAttachmentKey).count == 1)

    await quickChat.setTemporary(true, appModel: appModel)
    #expect(quickChat.isTemporary == true)
    #expect(appModel.preferences.quickChatTemporaryDefault == true)
    #expect(await pendingStore.attachments(for: MacQuickChatModel.freshAttachmentKey).isEmpty)
    #expect(quickChat.pendingAttachments.count == 1)
    #expect(quickChat.pendingAttachments.first?.data == payload)

    // Appending another attachment in temporary mode never writes to pendingAttachmentStore.
    let secondPayload = Data("second ephemeral payload".utf8)
    let second = ChatAttachment(
      kind: .file,
      filename: "scratch-2.txt",
      mimeType: "text/plain",
      data: secondPayload
    )
    await quickChat.appendAttachments([second], targetConversationID: nil, appModel: appModel)
    #expect(await pendingStore.attachments(for: MacQuickChatModel.freshAttachmentKey).isEmpty)
    #expect(quickChat.pendingAttachments.count == 2)

    // Simulate an active temporary conversation in temporaryQuickChats without touching disk.
    let tempStore = ConversationStore(
      persistence: InMemoryConversationWorkspacePersistence(),
      blobs: InMemoryAttachmentBlobStore(),
      searchIndex: nil
    )
    try await tempStore.load()
    let tempConversation = try await tempStore.createConversation(
      providerID: "deepseek",
      accountID: "test-account",
      modelID: "deepseek-v4-flash"
    )
    let turn = try await tempStore.beginTurn(
      conversationID: tempConversation.id,
      userText: "Keep this temporary note",
      attachments: [second]
    )
    _ = try await tempStore.completeMessage(
      conversationID: tempConversation.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "Saved response",
        providerID: "deepseek",
        accountID: "test-account",
        modelID: "deepseek-v4-flash",
        finishReason: "stop"
      )
    )
    let exported = try await tempStore.conversationWithHydratedAttachments(id: tempConversation.id)

    #expect(await services.conversationStore.conversationSummaries().isEmpty)
    #expect(tempChats.isTemporary == true)
    #expect(persistedChats.isTemporary == false)

    // Promoting persists the conversation and its attachment bytes into the durable store.
    let savedID = try #require(await persistedChats.saveConversationFromTemporary(exported))
    #expect(await services.conversationStore.containsConversation(savedID))
    #expect(await services.conversationStore.attachmentData(second.id) == secondPayload)
    #expect(persistedChats.summary(savedID) != nil)

    // Built-in Web Fetch defaults ON for both persisted and temporary chats and toggles cleanly.
    #expect(persistedChats.isBuiltInToolEnabled(.fetchURL, for: nil) == true)
    #expect(tempChats.isBuiltInToolEnabled(.fetchURL, for: nil) == true)
    _ = await persistedChats.setBuiltInToolEnabled(.fetchURL, enabled: false, for: nil)
    #expect(persistedChats.isBuiltInToolEnabled(.fetchURL, for: nil) == false)
    #expect(tempChats.isBuiltInToolEnabled(.fetchURL, for: nil) == true)
    #expect(BuiltInToolDescriptor.displayName(forToolName: "fetch_url") == "Web Fetch")
    #expect(BuiltInToolDescriptor.displayName(forToolName: "manage_memory") == "Memory")
    #expect(BuiltInToolDescriptor.displayName(forToolName: "search_conversations") == "Past Chats")

    // Unified Memory defaults OFF, updates via MacMemoryModel, and stays isolated from Temporary Quick Chat.
    let memoryModel = MacMemoryModel(store: services.memoryStore)
    await memoryModel.load()
    #expect(memoryModel.settings.savedMemoriesEnabled == false)
    #expect(memoryModel.settings.referencePastChatsEnabled == false)
    await memoryModel.setSavedMemoriesEnabled(true)
    await memoryModel.setReferencePastChatsEnabled(true)
    let added = await memoryModel.addMemory("Uses macOS menu bar quick chat")
    #expect(added == true)
    #expect(memoryModel.items.count == 1)

    await services.conversationStore.setFullTextSearchEnabled(true)
    let persistedTools = await services.builtInToolRuntime.availableTools(conversationID: savedID)
    #expect(persistedTools.map(\.name).contains("manage_memory"))
    #expect(persistedTools.map(\.name).contains("search_conversations"))
    #expect(persistedTools.map(\.name).contains("read_conversation_excerpt"))
  }
}
