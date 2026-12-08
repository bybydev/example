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
    #expect(initial.quickChatShortcut == .defaultShortcut)
    #expect(initial.quickChatPanelFrame == nil)

    initial.showMenuBarQuickChat = false
    initial.quickChatAlwaysOnTop = false
    let customShortcut = MacQuickChatShortcut(keyCode: 40, modifiers: [.option, .command])
    initial.quickChatShortcut = customShortcut
    let savedFrame = CGRect(x: 120, y: 180, width: 440, height: 580)
    initial.quickChatPanelFrame = savedFrame

    let reloaded = MacPreferencesModel(defaults: defaults)
    #expect(reloaded.showMenuBarQuickChat == false)
    #expect(reloaded.quickChatAlwaysOnTop == false)
    #expect(reloaded.quickChatShortcut == customShortcut)
    #expect(reloaded.quickChatPanelFrame == savedFrame)

    // Clearing the shortcut must stay nil across restarts instead of reverting to default.
    reloaded.quickChatShortcut = nil
    let afterClear = MacPreferencesModel(defaults: defaults)
    #expect(afterClear.quickChatShortcut == nil)

    afterClear.reset()
    #expect(afterClear.showMenuBarQuickChat == true)
    #expect(afterClear.quickChatAlwaysOnTop == true)
    #expect(afterClear.quickChatShortcut == .defaultShortcut)
    #expect(afterClear.quickChatPanelFrame == nil)
  }

  @Test("Quick Chat model resets cleanly and reconciles deleted conversations")
  func quickChatModelResetAndReconcile() async {
    let quickChat = MacQuickChatModel()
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
}
