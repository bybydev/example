import Carbon.HIToolbox
import Foundation

@MainActor
final class MacGlobalHotkeyManager {
  nonisolated static let signature: OSType = 0x4259_4F4B // "BYOK"
  nonisolated static let hotKeyID: UInt32 = 1

  private let onTrigger: @MainActor () -> Void
  nonisolated(unsafe) private var hotKeyRef: EventHotKeyRef?
  nonisolated(unsafe) private var eventHandlerRef: EventHandlerRef?
  private(set) var registeredShortcut: MacQuickChatShortcut?
  private(set) var conflictMessage: String?

  init(onTrigger: @escaping @MainActor () -> Void) {
    self.onTrigger = onTrigger
    installEventHandler()
  }

  deinit {
    if let hotKeyRef {
      UnregisterEventHotKey(hotKeyRef)
    }
    if let eventHandlerRef {
      RemoveEventHandler(eventHandlerRef)
    }
  }

  nonisolated static func carbonModifiers(from modifiers: MacHotkeyModifiers) -> UInt32 {
    var flags: UInt32 = 0
    if modifiers.contains(.command) { flags |= UInt32(cmdKey) }
    if modifiers.contains(.option) { flags |= UInt32(optionKey) }
    if modifiers.contains(.control) { flags |= UInt32(controlKey) }
    if modifiers.contains(.shift) { flags |= UInt32(shiftKey) }
    return flags
  }

  @discardableResult
  func register(_ shortcut: MacQuickChatShortcut?) -> String? {
    unregister()

    guard let shortcut else {
      conflictMessage = nil
      return nil
    }

    guard shortcut.isValid else {
      let message = "Shortcut must include Command, Option, or Control (or a function key)."
      conflictMessage = message
      return message
    }

    if eventHandlerRef == nil {
      installEventHandler()
    }

    let hotKeyIdentifier = EventHotKeyID(signature: Self.signature, id: Self.hotKeyID)
    var ref: EventHotKeyRef?
    let status = RegisterEventHotKey(
      UInt32(shortcut.keyCode),
      Self.carbonModifiers(from: shortcut.modifiers),
      hotKeyIdentifier,
      GetApplicationEventTarget(),
      0,
      &ref
    )

    if status == OSStatus(noErr), let ref {
      hotKeyRef = ref
      registeredShortcut = shortcut
      conflictMessage = nil
      return nil
    }

    let message =
      "Couldn't register \(shortcut.displayString). Another app or macOS shortcut may already use it."
    conflictMessage = message
    return message
  }

  func unregister() {
    if let hotKeyRef {
      UnregisterEventHotKey(hotKeyRef)
      self.hotKeyRef = nil
    }
    registeredShortcut = nil
  }

  private func installEventHandler() {
    guard eventHandlerRef == nil else { return }

    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )

    let status = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, userData -> OSStatus in
        guard let userData, let event else { return OSStatus(eventNotHandledErr) }

        var incomingID = EventHotKeyID()
        let paramStatus = GetEventParameter(
          event,
          EventParamName(kEventParamDirectObject),
          EventParamType(typeEventHotKeyID),
          nil,
          numericCast(MemoryLayout<EventHotKeyID>.size),
          nil,
          &incomingID
        )

        guard paramStatus == OSStatus(noErr),
          incomingID.signature == MacGlobalHotkeyManager.signature,
          incomingID.id == MacGlobalHotkeyManager.hotKeyID
        else {
          return OSStatus(eventNotHandledErr)
        }

        let rawAddress = Int(bitPattern: userData)
        MainActor.assumeIsolated {
          guard let pointer = UnsafeMutableRawPointer(bitPattern: rawAddress) else { return }
          let manager = Unmanaged<MacGlobalHotkeyManager>.fromOpaque(pointer).takeUnretainedValue()
          manager.handleHotKeyPressed()
        }
        return OSStatus(noErr)
      },
      1,
      &eventType,
      Unmanaged.passUnretained(self).toOpaque(),
      &eventHandlerRef
    )

    if status != OSStatus(noErr) {
      eventHandlerRef = nil
    }
  }

  private func handleHotKeyPressed() {
    onTrigger()
  }
}
