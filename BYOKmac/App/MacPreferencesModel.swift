import BYOKchatProviderCore
import CoreGraphics
import Foundation
import Observation

enum MacSidebarPinStore {
  static let storageKey = "byokchat.sidebar.pinnedConversationIDs"

  static func parse(_ raw: String) -> Set<String> {
    Set(raw.split(separator: "\n").map(String.init).filter { !$0.isEmpty })
  }

  static func serialize(_ ids: Set<String>) -> String {
    ids.sorted().joined(separator: "\n")
  }

  static func toggled(_ id: ConversationID, in raw: String) -> String {
    var ids = parse(raw)
    if ids.contains(id.rawValue) {
      ids.remove(id.rawValue)
    } else {
      ids.insert(id.rawValue)
    }
    return serialize(ids)
  }

  static func removing(_ id: ConversationID, from raw: String) -> String {
    var ids = parse(raw)
    guard ids.remove(id.rawValue) != nil else { return raw }
    return serialize(ids)
  }

  static func prune(keeping validIDs: Set<ConversationID>, in defaults: UserDefaults = .standard) {
    guard let raw = defaults.string(forKey: storageKey), !raw.isEmpty else { return }
    let validRawIDs = Set(validIDs.map(\.rawValue))
    let updated = serialize(parse(raw).intersection(validRawIDs))
    if updated != raw {
      defaults.set(updated, forKey: storageKey)
    }
  }

  static func clear(in defaults: UserDefaults = .standard) {
    defaults.removeObject(forKey: storageKey)
  }
}

@MainActor
@Observable
final class MacPreferencesModel {
  static let defaultTranscriptFontSize: Double = 15
  static let minimumTranscriptFontSize: Double = 12
  static let maximumTranscriptFontSize: Double = 22

  private enum Key {
    static let defaultSystemPrompt = "defaultSystemPrompt"
    static let webSearchEnabled = "byokchat.webAccess.webSearchEnabled"
    static let webFetchEnabled = "byokchat.webAccess.webFetchEnabled"
    static let transcriptFontSize = "byokchat.transcriptFontSize"
    static let showMenuBarQuickChat = "byokchat.quickChat.showMenuBar"
    static let quickChatAlwaysOnTop = "byokchat.quickChat.alwaysOnTop"
    static let quickChatTemporaryDefault = "byokchat.quickChat.temporaryDefault"
    static let quickChatShortcut = "byokchat.quickChat.shortcut"
    static let quickChatShortcutCleared = "byokchat.quickChat.shortcutCleared"
    static let quickChatPanelFrame = "byokchat.quickChat.panelFrame"
    static let notificationsEnabled = "byokchat.notifications.enabled"
    static let notifyOnTurnCompleted = "byokchat.notifications.turnCompleted"
    static let notifyOnActionRequired = "byokchat.notifications.actionRequired"
    static let notifyOnTurnFailed = "byokchat.notifications.turnFailed"
    static let notificationSoundEnabled = "byokchat.notifications.soundEnabled"
  }

  private let defaults: UserDefaults

  static func normalizedSystemPrompt(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  static func clampedTranscriptFontSize(_ value: Double) -> Double {
    min(max(value.rounded(), minimumTranscriptFontSize), maximumTranscriptFontSize)
  }

  var defaultSystemPrompt: String {
    didSet {
      let normalized = Self.normalizedSystemPrompt(defaultSystemPrompt)
      if defaultSystemPrompt != normalized {
        defaultSystemPrompt = normalized
        return
      }
      guard oldValue != defaultSystemPrompt else { return }
      defaults.set(defaultSystemPrompt, forKey: Key.defaultSystemPrompt)
    }
  }

  var hasDefaultSystemPrompt: Bool {
    !Self.normalizedSystemPrompt(defaultSystemPrompt).isEmpty
  }

  var webSearchEnabled: Bool {
    didSet {
      guard oldValue != webSearchEnabled else { return }
      defaults.set(webSearchEnabled, forKey: Key.webSearchEnabled)
    }
  }

  var webFetchEnabled: Bool {
    didSet {
      guard oldValue != webFetchEnabled else { return }
      defaults.set(webFetchEnabled, forKey: Key.webFetchEnabled)
    }
  }

  var notificationsEnabled: Bool {
    didSet {
      guard oldValue != notificationsEnabled else { return }
      defaults.set(notificationsEnabled, forKey: Key.notificationsEnabled)
    }
  }

  var notifyOnTurnCompleted: Bool {
    didSet {
      guard oldValue != notifyOnTurnCompleted else { return }
      defaults.set(notifyOnTurnCompleted, forKey: Key.notifyOnTurnCompleted)
    }
  }

  var notifyOnActionRequired: Bool {
    didSet {
      guard oldValue != notifyOnActionRequired else { return }
      defaults.set(notifyOnActionRequired, forKey: Key.notifyOnActionRequired)
    }
  }

  var notifyOnTurnFailed: Bool {
    didSet {
      guard oldValue != notifyOnTurnFailed else { return }
      defaults.set(notifyOnTurnFailed, forKey: Key.notifyOnTurnFailed)
    }
  }

  var notificationSoundEnabled: Bool {
    didSet {
      guard oldValue != notificationSoundEnabled else { return }
      defaults.set(notificationSoundEnabled, forKey: Key.notificationSoundEnabled)
    }
  }

  var notificationPreferences: LocalNotificationPreferences {
    LocalNotificationPreferences(
      isEnabled: notificationsEnabled,
      notifyOnTurnCompleted: notifyOnTurnCompleted,
      notifyOnActionRequired: notifyOnActionRequired,
      notifyOnTurnFailed: notifyOnTurnFailed,
      playSound: notificationSoundEnabled
    )
  }

  private(set) var globalPromptPresets: [ProjectPromptPreset] = [] {
    didSet {
      guard oldValue != globalPromptPresets else { return }
      persistGlobalPromptPresets()
    }
  }

  var transcriptFontSize: Double {
    didSet {
      let clamped = Self.clampedTranscriptFontSize(transcriptFontSize)
      if transcriptFontSize != clamped {
        transcriptFontSize = clamped
        return
      }
      guard oldValue != transcriptFontSize else { return }
      defaults.set(transcriptFontSize, forKey: Key.transcriptFontSize)
    }
  }

  var canIncreaseTranscriptFontSize: Bool {
    transcriptFontSize < Self.maximumTranscriptFontSize
  }

  var canDecreaseTranscriptFontSize: Bool {
    transcriptFontSize > Self.minimumTranscriptFontSize
  }

  func increaseTranscriptFontSize() {
    transcriptFontSize = Self.clampedTranscriptFontSize(transcriptFontSize + 1)
  }

  func decreaseTranscriptFontSize() {
    transcriptFontSize = Self.clampedTranscriptFontSize(transcriptFontSize - 1)
  }

  func resetTranscriptFontSize() {
    transcriptFontSize = Self.defaultTranscriptFontSize
  }

  var shareUsageData: Bool {
    didSet {
      guard oldValue != shareUsageData else { return }
      defaults.set(shareUsageData, forKey: MacAppAnalytics.preferenceKey)
    }
  }

  var showMenuBarQuickChat: Bool {
    didSet {
      guard oldValue != showMenuBarQuickChat else { return }
      defaults.set(showMenuBarQuickChat, forKey: Key.showMenuBarQuickChat)
    }
  }

  var quickChatAlwaysOnTop: Bool {
    didSet {
      guard oldValue != quickChatAlwaysOnTop else { return }
      defaults.set(quickChatAlwaysOnTop, forKey: Key.quickChatAlwaysOnTop)
    }
  }

  var quickChatTemporaryDefault: Bool {
    didSet {
      guard oldValue != quickChatTemporaryDefault else { return }
      defaults.set(quickChatTemporaryDefault, forKey: Key.quickChatTemporaryDefault)
    }
  }

  var quickChatShortcut: MacQuickChatShortcut? {
    didSet {
      guard oldValue != quickChatShortcut else { return }
      if let shortcut = quickChatShortcut {
        defaults.set(false, forKey: Key.quickChatShortcutCleared)
        if let encoded = try? JSONEncoder().encode(shortcut) {
          defaults.set(encoded, forKey: Key.quickChatShortcut)
        }
      } else {
        defaults.removeObject(forKey: Key.quickChatShortcut)
        defaults.set(true, forKey: Key.quickChatShortcutCleared)
      }
    }
  }

  var quickChatPanelFrame: CGRect? {
    didSet {
      guard oldValue != quickChatPanelFrame else { return }
      if let frame = quickChatPanelFrame {
        let raw: [Double] = [
          Double(frame.origin.x),
          Double(frame.origin.y),
          Double(frame.size.width),
          Double(frame.size.height),
        ]
        defaults.set(raw, forKey: Key.quickChatPanelFrame)
      } else {
        defaults.removeObject(forKey: Key.quickChatPanelFrame)
      }
    }
  }

  var sendOnReturn: Bool { true }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    defaultSystemPrompt = Self.normalizedSystemPrompt(
      defaults.string(forKey: Key.defaultSystemPrompt) ?? ""
    )
    webSearchEnabled = defaults.object(forKey: Key.webSearchEnabled) as? Bool ?? true
    webFetchEnabled = defaults.object(forKey: Key.webFetchEnabled) as? Bool ?? true
    notificationsEnabled = defaults.object(forKey: Key.notificationsEnabled) as? Bool ?? false
    notifyOnTurnCompleted = defaults.object(forKey: Key.notifyOnTurnCompleted) as? Bool ?? true
    notifyOnActionRequired = defaults.object(forKey: Key.notifyOnActionRequired) as? Bool ?? true
    notifyOnTurnFailed = defaults.object(forKey: Key.notifyOnTurnFailed) as? Bool ?? true
    notificationSoundEnabled =
      defaults.object(forKey: Key.notificationSoundEnabled) as? Bool ?? true
    globalPromptPresets = GlobalPromptPresetPolicy.load(from: defaults)
    let storedFontSize = defaults.object(forKey: Key.transcriptFontSize) as? Double
    transcriptFontSize = Self.clampedTranscriptFontSize(
      storedFontSize ?? Self.defaultTranscriptFontSize
    )
    shareUsageData = MacAppAnalytics.shareUsageDataPreference(in: defaults)
    showMenuBarQuickChat = defaults.object(forKey: Key.showMenuBarQuickChat) as? Bool ?? true
    quickChatAlwaysOnTop = defaults.object(forKey: Key.quickChatAlwaysOnTop) as? Bool ?? true
    quickChatTemporaryDefault = defaults.object(forKey: Key.quickChatTemporaryDefault) as? Bool ?? true

    let shortcutCleared = defaults.bool(forKey: Key.quickChatShortcutCleared)
    if shortcutCleared {
      quickChatShortcut = nil
    } else if let data = defaults.data(forKey: Key.quickChatShortcut),
      let decoded = try? JSONDecoder().decode(MacQuickChatShortcut.self, from: data),
      decoded.isValid
    {
      quickChatShortcut = decoded
    } else {
      quickChatShortcut = .defaultShortcut
    }

    if let rawFrame = defaults.array(forKey: Key.quickChatPanelFrame) as? [Double],
      rawFrame.count == 4,
      rawFrame[2] > 0,
      rawFrame[3] > 0
    {
      quickChatPanelFrame = CGRect(
        x: rawFrame[0],
        y: rawFrame[1],
        width: rawFrame[2],
        height: rawFrame[3]
      )
    } else {
      quickChatPanelFrame = nil
    }
  }

  func resetQuickChatShortcut() {
    quickChatShortcut = .defaultShortcut
  }

  func prunePinnedConversations(keeping validIDs: Set<ConversationID>) {
    MacSidebarPinStore.prune(keeping: validIDs, in: defaults)
  }

  func clearPinnedConversations() {
    MacSidebarPinStore.clear(in: defaults)
  }

  @discardableResult
  func upsertGlobalPromptPreset(_ preset: ProjectPromptPreset) -> String? {
    do {
      globalPromptPresets = try GlobalPromptPresetPolicy.validateUpsert(
        preset,
        into: globalPromptPresets
      )
      return nil
    } catch {
      return error.localizedDescription
    }
  }

  func deleteGlobalPromptPreset(_ id: String) {
    globalPromptPresets.removeAll { $0.id == id }
  }

  func applyImportedGlobalPromptPresets(
    _ imported: [ProjectPromptPreset],
    strategy: ProviderImportStrategy
  ) {
    globalPromptPresets = GlobalPromptPresetPolicy.merged(
      existing: globalPromptPresets,
      imported: imported,
      strategy: strategy
    )
  }

  private func persistGlobalPromptPresets() {
    GlobalPromptPresetPolicy.save(globalPromptPresets, to: defaults)
  }

  func reset() {
    defaultSystemPrompt = ""
    webSearchEnabled = true
    webFetchEnabled = true
    globalPromptPresets = []
    transcriptFontSize = Self.defaultTranscriptFontSize
    showMenuBarQuickChat = true
    quickChatAlwaysOnTop = true
    quickChatTemporaryDefault = true
    quickChatShortcut = .defaultShortcut
    quickChatPanelFrame = nil
    notificationsEnabled = false
    notifyOnTurnCompleted = true
    notifyOnActionRequired = true
    notifyOnTurnFailed = true
    notificationSoundEnabled = true
    clearPinnedConversations()
  }
}
