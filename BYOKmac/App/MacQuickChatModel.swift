import AppKit
import BYOKchatProviderCore
import Foundation
import Observation

struct MacHotkeyModifiers: OptionSet, Codable, Hashable, Sendable {
  let rawValue: UInt32

  static let command = MacHotkeyModifiers(rawValue: 1 << 0)
  static let option = MacHotkeyModifiers(rawValue: 1 << 1)
  static let control = MacHotkeyModifiers(rawValue: 1 << 2)
  static let shift = MacHotkeyModifiers(rawValue: 1 << 3)

  init(rawValue: UInt32) {
    self.rawValue = rawValue
  }

  init(eventFlags: NSEvent.ModifierFlags) {
    var result: MacHotkeyModifiers = []
    if eventFlags.contains(.command) { result.insert(.command) }
    if eventFlags.contains(.option) { result.insert(.option) }
    if eventFlags.contains(.control) { result.insert(.control) }
    if eventFlags.contains(.shift) { result.insert(.shift) }
    self = result
  }

  var hasPrimaryModifier: Bool {
    contains(.command) || contains(.option) || contains(.control)
  }

  var displaySymbols: String {
    var result = ""
    if contains(.control) { result.append("⌃") }
    if contains(.option) { result.append("⌥") }
    if contains(.shift) { result.append("⇧") }
    if contains(.command) { result.append("⌘") }
    return result
  }
}

struct MacQuickChatShortcut: Codable, Hashable, Sendable {
  static let spaceKeyCode: UInt16 = 49
  static let defaultShortcut = MacQuickChatShortcut(keyCode: spaceKeyCode, modifiers: [.option, .shift])

  private static let modifierOnlyKeyCodes: Set<UInt16> = [
    54, 55, 56, 57, 58, 59, 60, 61, 62, 63,
  ]

  private static let functionKeyCodes: Set<UInt16> = [
    122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
  ]

  let keyCode: UInt16
  let modifiers: MacHotkeyModifiers

  static func isValid(keyCode: UInt16, modifiers: MacHotkeyModifiers) -> Bool {
    guard !modifierOnlyKeyCodes.contains(keyCode) else { return false }
    guard !modifiers.isEmpty else { return false }
    if functionKeyCodes.contains(keyCode) {
      return true
    }
    return modifiers.hasPrimaryModifier
  }

  var isValid: Bool {
    Self.isValid(keyCode: keyCode, modifiers: modifiers)
  }

  var displayString: String {
    modifiers.displaySymbols + Self.keyLabel(for: keyCode)
  }

  static func keyLabel(for keyCode: UInt16) -> String {
    switch keyCode {
    case 0: "A"
    case 1: "S"
    case 2: "D"
    case 3: "F"
    case 4: "H"
    case 5: "G"
    case 6: "Z"
    case 7: "X"
    case 8: "C"
    case 9: "V"
    case 11: "B"
    case 12: "Q"
    case 13: "W"
    case 14: "E"
    case 15: "R"
    case 16: "Y"
    case 17: "T"
    case 18: "1"
    case 19: "2"
    case 20: "3"
    case 21: "4"
    case 22: "6"
    case 23: "5"
    case 24: "="
    case 25: "9"
    case 26: "7"
    case 27: "-"
    case 28: "8"
    case 29: "0"
    case 30: "]"
    case 31: "O"
    case 32: "U"
    case 33: "["
    case 34: "I"
    case 35: "P"
    case 36: "↩"
    case 37: "L"
    case 38: "J"
    case 39: "'"
    case 40: "K"
    case 41: ";"
    case 42: "\\"
    case 43: ","
    case 44: "/"
    case 45: "N"
    case 46: "M"
    case 47: "."
    case 48: "⇥"
    case 49: "Space"
    case 50: "`"
    case 51: "⌫"
    case 53: "⎋"
    case 122: "F1"
    case 120: "F2"
    case 99: "F3"
    case 118: "F4"
    case 96: "F5"
    case 97: "F6"
    case 98: "F7"
    case 100: "F8"
    case 101: "F9"
    case 109: "F10"
    case 103: "F11"
    case 111: "F12"
    case 123: "←"
    case 124: "→"
    case 125: "↓"
    case 126: "↑"
    default: "Key \(keyCode)"
    }
  }
}

enum MacQuickChatFramePolicy {
  static let defaultSize = CGSize(width: 420, height: 560)
  static let minimumSize = CGSize(width: 360, height: 380)
  static let edgeInset: CGFloat = 12
  static let menuBarGap: CGFloat = 8

  static func clampedFrame(_ frame: CGRect, visibleFrame: CGRect) -> CGRect {
    guard visibleFrame.width > 0, visibleFrame.height > 0 else { return frame }

    let maxWidth = visibleFrame.width
    let maxHeight = visibleFrame.height
    let width = min(max(frame.width, min(minimumSize.width, maxWidth)), maxWidth)
    let height = min(max(frame.height, min(minimumSize.height, maxHeight)), maxHeight)

    let minX = visibleFrame.minX
    let maxX = max(minX, visibleFrame.maxX - width)
    let minY = visibleFrame.minY
    let maxY = max(minY, visibleFrame.maxY - height)

    let x = min(max(frame.origin.x, minX), maxX)
    let y = min(max(frame.origin.y, minY), maxY)
    return CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: height.rounded())
  }

  static func defaultFrame(statusItemFrame: CGRect?, visibleFrame: CGRect) -> CGRect {
    let size = CGSize(
      width: min(defaultSize.width, max(visibleFrame.width - edgeInset * 2, minimumSize.width)),
      height: min(defaultSize.height, max(visibleFrame.height - edgeInset * 2, minimumSize.height))
    )

    let origin: CGPoint
    if let statusItemFrame, !statusItemFrame.isEmpty {
      let x = statusItemFrame.midX - size.width / 2
      let y = statusItemFrame.minY - menuBarGap - size.height
      origin = CGPoint(x: x, y: y)
    } else {
      let x = visibleFrame.maxX - size.width - edgeInset
      let y = visibleFrame.maxY - size.height - edgeInset
      origin = CGPoint(x: x, y: y)
    }

    return clampedFrame(CGRect(origin: origin, size: size), visibleFrame: visibleFrame)
  }
}

@MainActor
@Observable
final class MacQuickChatModel {
  static let freshAttachmentKey = "__quickchat_fresh__"

  var conversationID: ConversationID?
  var isTemporary: Bool
  private(set) var preferredTemporary: Bool
  var freshDraft = ""
  var freshTarget: MacChatTarget?
  var pendingAttachments: [ChatAttachment] = []
  var isSending = false
  var importingAttachmentCount = 0
  var isPanelVisible = false
  var composerFocusRequestID = 0
  var hotkeyConflictMessage: String?
  @ObservationIgnored var cancelActiveVoiceInput: (@MainActor () -> Bool)?

  init(defaultTemporary: Bool = true) {
    self.isTemporary = defaultTemporary
    self.preferredTemporary = defaultTemporary
  }

  var isImportingAttachments: Bool {
    importingAttachmentCount > 0
  }

  /// Temporary mode can only be toggled before the first message is sent.
  var canToggleTemporary: Bool {
    conversationID == nil && !isSending
  }

  var activeAttachmentKey: String {
    Self.attachmentKey(for: conversationID)
  }

  static func attachmentKey(for conversationID: ConversationID?) -> String {
    guard let conversationID else { return freshAttachmentKey }
    return MacPendingAttachmentStore.key(for: conversationID)
  }

  func activeChats(in appModel: MacAppModel) -> MacChatSessionModel? {
    isTemporary ? appModel.temporaryQuickChats : appModel.chats
  }

  func requestComposerFocus() {
    composerFocusRequestID &+= 1
  }

  func setTemporary(_ enabled: Bool, appModel: MacAppModel) async {
    guard canToggleTemporary, isTemporary != enabled else { return }

    preferredTemporary = enabled
    appModel.preferences.quickChatTemporaryDefault = enabled

    if enabled {
      // Switching Normal -> Temporary while empty: lift any staged attachments
      // into memory using their full original bytes and clear the disk manifest.
      if !pendingAttachments.isEmpty {
        var inMemory: [ChatAttachment] = []
        inMemory.reserveCapacity(pendingAttachments.count)
        for var attachment in pendingAttachments {
          if let fullData = await appModel.chats?.attachmentData(attachment.id), !fullData.isEmpty {
            attachment.data = fullData
            attachment.declaredByteCount = fullData.count
          }
          if !attachment.data.isEmpty {
            inMemory.append(attachment)
          }
        }
        pendingAttachments = inMemory
      }
      if let store = appModel.pendingAttachmentStore {
        try? await store.clear(Self.freshAttachmentKey)
      }
      isTemporary = true
    } else {
      // Switching Temporary -> Normal while empty: persist staged attachments
      // into the normal pending store if present.
      let staged = pendingAttachments
      isTemporary = false
      if !staged.isEmpty, let store = appModel.pendingAttachmentStore {
        do {
          try await store.clear(Self.freshAttachmentKey)
          pendingAttachments = try await store.append(staged, to: Self.freshAttachmentKey)
        } catch {
          MacAppAnalytics.reportError(
            operation: "pend_attach_transfer",
            component: "attachments",
            error: error
          )
          appModel.chats?.errorMessage = error.localizedDescription
        }
      }
    }

    requestComposerFocus()
  }

  func effectiveTarget(
    providers: MacProviderModel,
    chats: MacChatSessionModel
  ) -> MacChatTarget? {
    if let conversationID {
      return chats.target(for: conversationID)
    }
    return chats.validateQuickChatTarget(freshTarget)
  }

  @discardableResult
  func applyTarget(
    _ target: MacChatTarget,
    providers: MacProviderModel,
    chats: MacChatSessionModel
  ) async -> Bool {
    if let conversationID {
      return await chats.applyTarget(target, conversationID: conversationID)
    }

    var normalized = target
    normalized.reasoning = providers.capabilities(accountID: target.accountID, modelID: target.modelID)
      .reasoning.normalize(target.reasoning)
    guard let account = providers.account(normalized.accountID), providers.isReady(account) else {
      chats.errorMessage = "Choose a ready provider connection."
      return false
    }
    guard providers.models(for: normalized.accountID).contains(where: {
      $0.model.id == normalized.modelID && $0.isAvailable
    }) else {
      chats.errorMessage = "Choose an available model."
      return false
    }
    freshTarget = normalized
    return true
  }

  func startNewQuickChat(
    pendingStore: MacPendingAttachmentStore?,
    temporaryChats: MacChatSessionModel? = nil
  ) async {
    let previousID = conversationID
    let wasTemporary = isTemporary
    conversationID = nil
    isTemporary = preferredTemporary
    freshDraft = ""
    pendingAttachments = []

    if wasTemporary {
      if let previousID, let temporaryChats {
        _ = await temporaryChats.deleteConversation(previousID)
      }
    } else if previousID == nil, let pendingStore {
      try? await pendingStore.clear(Self.freshAttachmentKey)
    }
    requestComposerFocus()
  }

  /// Switches Quick Chat to display a persisted conversation (e.g., when
  /// popping out a conversation from the main window), discarding any active
  /// temporary session first.
  func openPersistedConversation(
    _ id: ConversationID,
    temporaryChats: MacChatSessionModel?
  ) {
    let previousTemporaryID = isTemporary ? conversationID : nil
    if isTemporary {
      isTemporary = false
      pendingAttachments = []
      freshDraft = ""
    }
    conversationID = id
    if let previousTemporaryID, let temporaryChats {
      Task { @MainActor in
        _ = await temporaryChats.deleteConversation(previousTemporaryID)
      }
    }
  }

  func reconcileDeletedConversations(
    validIDs: [ConversationID],
    pendingStore: MacPendingAttachmentStore?
  ) async {
    guard !isTemporary else { return }
    guard let activeID = conversationID, !validIDs.contains(activeID) else { return }
    conversationID = nil
    isTemporary = preferredTemporary
    freshDraft = ""
    pendingAttachments = []
    if let pendingStore {
      try? await pendingStore.clear(Self.attachmentKey(for: activeID))
    }
  }

  func loadPendingAttachments(
    for targetConversationID: ConversationID?,
    pendingStore: MacPendingAttachmentStore?
  ) async {
    guard !isTemporary else { return }
    guard let pendingStore else {
      pendingAttachments = []
      return
    }
    let key = Self.attachmentKey(for: targetConversationID)
    let snapshot = await pendingStore.snapshot()
    pendingAttachments = snapshot[key] ?? []
  }

  func appendAttachments(
    _ additions: [ChatAttachment],
    targetConversationID: ConversationID?,
    appModel: MacAppModel
  ) async {
    guard !additions.isEmpty, let chats = activeChats(in: appModel) else { return }

    if isTemporary {
      do {
        var hydratedAdditions: [ChatAttachment] = []
        hydratedAdditions.reserveCapacity(additions.count)
        for var attachment in additions {
          if attachment.data.isEmpty,
            let loaded = await appModel.chats?.attachmentData(attachment.id),
            !loaded.isEmpty
          {
            attachment.data = loaded
            attachment.declaredByteCount = loaded.count
          }
          guard !attachment.data.isEmpty else {
            throw ProviderError.invalidRequest("\(attachment.filename) is no longer available.")
          }
          hydratedAdditions.append(attachment)
        }
        guard isTemporary, conversationID == targetConversationID else { return }
        let existingIDs = Set(pendingAttachments.map(\.id))
        let uniqueAdditions = hydratedAdditions.filter { !existingIDs.contains($0.id) }
        guard !uniqueAdditions.isEmpty else { return }
        pendingAttachments = try MacAttachmentImporter.validateCombined(
          existing: pendingAttachments,
          additions: uniqueAdditions
        )
      } catch {
        chats.errorMessage = error.localizedDescription
      }
      return
    }

    let key = Self.attachmentKey(for: targetConversationID)
    do {
      if let store = appModel.pendingAttachmentStore {
        let updated = try await store.append(additions, to: key)
        if !isTemporary, conversationID == targetConversationID {
          pendingAttachments = updated
        }
      } else if !isTemporary, conversationID == targetConversationID {
        var existing = pendingAttachments
        for item in additions where !existing.contains(where: { $0.id == item.id }) {
          existing.append(item)
        }
        pendingAttachments = existing
      }
    } catch {
      MacAppAnalytics.reportError(
        operation: "pend_attach_add",
        component: "attachments",
        error: error
      )
      chats.errorMessage = error.localizedDescription
    }
  }

  func removeAttachment(
    _ id: String,
    appModel: MacAppModel
  ) async {
    guard let chats = activeChats(in: appModel) else { return }
    if isTemporary {
      pendingAttachments.removeAll { $0.id == id }
      return
    }

    let key = activeAttachmentKey
    do {
      if let store = appModel.pendingAttachmentStore {
        pendingAttachments = try await store.remove(id, from: key)
      } else {
        pendingAttachments.removeAll { $0.id == id }
      }
    } catch {
      MacAppAnalytics.reportError(
        operation: "pend_attach_remove",
        component: "attachments",
        error: error
      )
      chats.errorMessage = "Attachment could not be removed: \(error.localizedDescription)"
    }
  }

  func send(
    text: String,
    attachments: [ChatAttachment],
    appModel: MacAppModel
  ) async {
    guard !isSending,
      let chats = activeChats(in: appModel),
      let providers = appModel.providers
    else { return }

    let sourceConversationID = conversationID
    let sendIsTemporary = isTemporary
    isSending = true
    defer { isSending = false }

    var preparedAttachments = attachments
    if let target = effectiveTarget(providers: providers, chats: chats), !attachments.isEmpty {
      do {
        preparedAttachments = try await providers.prepareAttachments(attachments, for: target)
      } catch {
        chats.errorMessage = error.localizedDescription
        return
      }

      if preparedAttachments.map(\.id) != attachments.map(\.id) {
        await replacePendingAttachments(
          preparedAttachments,
          conversationID: sourceConversationID,
          isTemporary: sendIsTemporary,
          appModel: appModel
        )
      }
    }

    let createdOrActiveID = await chats.sendQuickChat(
      conversationID: sourceConversationID,
      text: text,
      attachments: preparedAttachments,
      target: sourceConversationID == nil ? effectiveTarget(providers: providers, chats: chats) : nil
    )

    guard let id = createdOrActiveID else { return }

    if sourceConversationID == nil {
      freshDraft = ""
      if !sendIsTemporary {
        await transferFreshAttachments(to: id, appModel: appModel)
      }
      if conversationID == nil {
        conversationID = id
      }
    }

    await chats.loadConversation(id)
    await clearPersistedPendingAttachments(conversationID: id, appModel: appModel)
  }

  /// Promotes the active temporary conversation into durable history and
  /// switches Quick Chat to that saved conversation.
  @discardableResult
  func saveTemporaryConversation(appModel: MacAppModel) async -> ConversationID? {
    guard isTemporary,
      let tempID = conversationID,
      !isSending,
      let tempChats = appModel.temporaryQuickChats,
      let persistedChats = appModel.chats,
      !tempChats.isGenerating(tempID)
    else { return nil }

    guard let exported = await tempChats.exportTemporaryConversation(tempID) else {
      return nil
    }
    guard let savedID = await persistedChats.saveConversationFromTemporary(exported) else {
      return nil
    }

    let stagedAttachments = pendingAttachments
    _ = await tempChats.deleteConversation(tempID)

    isTemporary = false
    conversationID = savedID
    if !stagedAttachments.isEmpty, let store = appModel.pendingAttachmentStore {
      do {
        pendingAttachments = try await store.append(
          stagedAttachments,
          to: Self.attachmentKey(for: savedID)
        )
      } catch {
        pendingAttachments = []
      }
    } else if stagedAttachments.isEmpty {
      pendingAttachments = []
    }

    await persistedChats.loadConversation(savedID)
    return savedID
  }

  func deleteActiveConversation(appModel: MacAppModel) async {
    guard let activeID = conversationID, let chats = activeChats(in: appModel) else { return }
    let wasTemporary = isTemporary
    if await chats.deleteConversation(activeID) {
      if !wasTemporary {
        await appModel.workspace?.reload()
        await appModel.mcp?.reloadFromStorage()
        if let store = appModel.pendingAttachmentStore {
          try? await store.clear(Self.attachmentKey(for: activeID))
        }
        appModel.preferences.prunePinnedConversations(
          keeping: Set(chats.conversationSummaries.map(\.id))
        )
      }
      conversationID = nil
      isTemporary = preferredTemporary
      freshDraft = ""
      pendingAttachments = []
      requestComposerFocus()
    }
  }

  func clearPersistedPendingAttachments(
    conversationID: ConversationID,
    appModel: MacAppModel
  ) async {
    guard !pendingAttachments.isEmpty, let chats = activeChats(in: appModel) else { return }
    let pendingIDs = Set(pendingAttachments.map(\.id))
    let persistedIDs = Set(
      chats.messages(for: conversationID)
        .flatMap { $0.attachments ?? [] }
        .map(\.id)
    )
    guard pendingIDs.isSubset(of: persistedIDs) else { return }

    if !isTemporary, let store = appModel.pendingAttachmentStore {
      try? await store.clear(Self.attachmentKey(for: conversationID))
    }
    if self.conversationID == conversationID {
      pendingAttachments = []
    }
  }

  private func replacePendingAttachments(
    _ replacements: [ChatAttachment],
    conversationID: ConversationID?,
    isTemporary: Bool,
    appModel: MacAppModel
  ) async {
    if isTemporary {
      if self.isTemporary, self.conversationID == conversationID {
        pendingAttachments = replacements
      }
      return
    }

    let key = Self.attachmentKey(for: conversationID)
    do {
      if let store = appModel.pendingAttachmentStore {
        try await store.clear(key)
        if replacements.isEmpty {
          if !self.isTemporary, self.conversationID == conversationID {
            pendingAttachments = []
          }
        } else {
          let updated = try await store.append(replacements, to: key)
          if !self.isTemporary, self.conversationID == conversationID {
            pendingAttachments = updated
          }
        }
      } else if !self.isTemporary, self.conversationID == conversationID {
        pendingAttachments = replacements
      }
    } catch {
      MacAppAnalytics.reportError(
        operation: "pend_attach_replace",
        component: "attachments",
        error: error
      )
      appModel.chats?.errorMessage =
        "Attachments were prepared, but pending-state update failed: \(error.localizedDescription)"
    }
  }

  private func transferFreshAttachments(
    to destinationID: ConversationID,
    appModel: MacAppModel
  ) async {
    do {
      if let store = appModel.pendingAttachmentStore {
        let transferred = try await store.transfer(
          from: Self.freshAttachmentKey,
          to: Self.attachmentKey(for: destinationID)
        )
        pendingAttachments = transferred
      }
    } catch {
      MacAppAnalytics.reportError(
        operation: "pend_attach_transfer",
        component: "attachments",
        error: error
      )
    }
  }
}
