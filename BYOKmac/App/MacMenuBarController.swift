import AppKit
import Foundation

@MainActor
final class MacMenuBarController: NSObject {
  private let isQuickChatVisible: @MainActor () -> Bool
  private let onToggleQuickChat: @MainActor (CGRect?) -> Void
  private let onNewQuickChat: @MainActor (CGRect?) -> Void
  private let onOpenMainWindow: @MainActor () -> Void
  private let onOpenSettings: @MainActor () -> Void
  private let onQuit: @MainActor () -> Void

  private var statusItem: NSStatusItem?

  var statusItemScreenFrame: CGRect? {
    statusItem?.button?.window?.frame
  }

  init(
    isQuickChatVisible: @escaping @MainActor () -> Bool,
    onToggleQuickChat: @escaping @MainActor (CGRect?) -> Void,
    onNewQuickChat: @escaping @MainActor (CGRect?) -> Void,
    onOpenMainWindow: @escaping @MainActor () -> Void,
    onOpenSettings: @escaping @MainActor () -> Void,
    onQuit: @escaping @MainActor () -> Void
  ) {
    self.isQuickChatVisible = isQuickChatVisible
    self.onToggleQuickChat = onToggleQuickChat
    self.onNewQuickChat = onNewQuickChat
    self.onOpenMainWindow = onOpenMainWindow
    self.onOpenSettings = onOpenSettings
    self.onQuit = onQuit
    super.init()
  }

  func setVisible(_ visible: Bool) {
    if visible {
      guard statusItem == nil else { return }
      let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
      if let button = item.button {
        let image = makeStatusBarImage()
        button.image = image
        button.toolTip = "BYOK Chat Quick Chat (Right-click for menu)"
        button.target = self
        button.action = #selector(handleStatusButtonClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      }
      statusItem = item
    } else if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
    }
  }

  private func makeStatusBarImage() -> NSImage? {
    if let branded = NSImage(named: NSImage.Name("MenuBarIcon"))?.copy() as? NSImage {
      branded.size = NSSize(width: 18, height: 18)
      branded.isTemplate = true
      branded.accessibilityDescription = "BYOK Chat Quick Chat"
      return branded
    }
    let fallback = NSImage(
      systemSymbolName: "bubble.left.and.bubble.right",
      accessibilityDescription: "BYOK Chat Quick Chat"
    )
    fallback?.isTemplate = true
    return fallback
  }

  @objc
  private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
    let event = NSApp.currentEvent
    let isContextClick =
      event?.type == .rightMouseUp
      || (event?.modifierFlags.contains(.control) == true)

    if isContextClick {
      let menu = makeContextMenu()
      menu.popUp(
        positioning: nil,
        at: NSPoint(x: 0, y: sender.bounds.height + 4),
        in: sender
      )
    } else {
      onToggleQuickChat(statusItemScreenFrame)
    }
  }

  private func makeContextMenu() -> NSMenu {
    let menu = NSMenu()

    let toggleItem = NSMenuItem(
      title: isQuickChatVisible() ? "Hide Quick Chat" : "Show Quick Chat",
      action: #selector(handleToggleQuickChat),
      keyEquivalent: ""
    )
    toggleItem.target = self
    menu.addItem(toggleItem)

    let newItem = NSMenuItem(
      title: "New Quick Chat",
      action: #selector(handleNewQuickChat),
      keyEquivalent: ""
    )
    newItem.target = self
    menu.addItem(newItem)

    menu.addItem(.separator())

    let mainWindowItem = NSMenuItem(
      title: "Open Main Window",
      action: #selector(handleOpenMainWindow),
      keyEquivalent: ""
    )
    mainWindowItem.target = self
    menu.addItem(mainWindowItem)

    let settingsItem = NSMenuItem(
      title: "Settings…",
      action: #selector(handleOpenSettings),
      keyEquivalent: ","
    )
    settingsItem.target = self
    menu.addItem(settingsItem)

    menu.addItem(.separator())

    let quitItem = NSMenuItem(
      title: "Quit BYOK Chat",
      action: #selector(handleQuit),
      keyEquivalent: "q"
    )
    quitItem.target = self
    menu.addItem(quitItem)

    return menu
  }

  @objc
  private func handleToggleQuickChat() {
    onToggleQuickChat(statusItemScreenFrame)
  }

  @objc
  private func handleNewQuickChat() {
    onNewQuickChat(statusItemScreenFrame)
  }

  @objc
  private func handleOpenMainWindow() {
    onOpenMainWindow()
  }

  @objc
  private func handleOpenSettings() {
    onOpenSettings()
  }

  @objc
  private func handleQuit() {
    onQuit()
  }
}
