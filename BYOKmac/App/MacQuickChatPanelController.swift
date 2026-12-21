import AppKit
import BYOKchatProviderCore
import MacAppFoundation
import SwiftUI

@MainActor
final class MacQuickChatPanel: NSPanel {
  var onEscapeHide: (@MainActor () -> Void)?
  var onEscapeIntercept: (@MainActor () -> Bool)?

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }

  override func cancelOperation(_ sender: Any?) {
    if onEscapeIntercept?() == true {
      return
    }
    let hasOpenPopoverOrSheet =
      attachedSheet != nil
      || (childWindows?.contains(where: { $0.isVisible }) == true)
    guard !hasOpenPopoverOrSheet else { return }
    onEscapeHide?()
  }

  override func performClose(_ sender: Any?) {
    onEscapeHide?()
  }
}

@MainActor
final class MacQuickChatPanelController: NSObject, NSWindowDelegate {
  private let model: MacAppModel
  private let purchases: PurchaseManager
  private let proGateCenter: MacProGateCenter
  private let analytics: AppAnalyticsClient?
  private let onOpenMainWindow: @MainActor () -> Void
  private let onOpenSettings: @MainActor () -> Void

  private var panel: MacQuickChatPanel?

  var isVisible: Bool {
    panel?.isVisible == true
  }

  init(
    model: MacAppModel,
    purchases: PurchaseManager,
    proGateCenter: MacProGateCenter,
    analytics: AppAnalyticsClient?,
    onOpenMainWindow: @escaping @MainActor () -> Void,
    onOpenSettings: @escaping @MainActor () -> Void
  ) {
    self.model = model
    self.purchases = purchases
    self.proGateCenter = proGateCenter
    self.analytics = analytics
    self.onOpenMainWindow = onOpenMainWindow
    self.onOpenSettings = onOpenSettings
    super.init()
  }

  func toggle(anchorFrame: CGRect? = nil) {
    if isVisible {
      hide()
    } else {
      show(anchorFrame: anchorFrame)
    }
  }

  func togglePopOut(conversationID: ConversationID?, anchorFrame: CGRect? = nil) {
    if isVisible {
      if let conversationID,
        model.quickChat.isTemporary || model.quickChat.conversationID != conversationID
      {
        model.quickChat.openPersistedConversation(
          conversationID,
          temporaryChats: model.temporaryQuickChats
        )
        show(anchorFrame: anchorFrame, startNew: false)
      } else {
        hide()
      }
      return
    }

    if let conversationID {
      model.quickChat.openPersistedConversation(
        conversationID,
        temporaryChats: model.temporaryQuickChats
      )
    }
    show(anchorFrame: anchorFrame, startNew: false)
  }

  func show(anchorFrame: CGRect? = nil, startNew: Bool = false) {
    let panel = ensurePanel()

    if startNew {
      Task { @MainActor in
        await model.quickChat.startNewQuickChat(
          pendingStore: model.pendingAttachmentStore,
          temporaryChats: model.temporaryQuickChats
        )
      }
    }

    applyWindowLevel(to: panel)
    positionPanel(panel, anchorFrame: anchorFrame)

    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    model.quickChat.isPanelVisible = true
    model.quickChat.requestComposerFocus()

    Task { @MainActor in
      await model.start()
    }
  }

  func hide() {
    guard let panel else { return }
    persistFrame(for: panel)
    panel.orderOut(nil)
    model.quickChat.isPanelVisible = false
  }

  func updateAlwaysOnTop(_ alwaysOnTop: Bool) {
    guard let panel else { return }
    panel.level = alwaysOnTop ? .floating : .normal
  }

  func windowDidMove(_ notification: Notification) {
    guard let panel = notification.object as? MacQuickChatPanel else { return }
    persistFrame(for: panel)
  }

  func windowDidEndLiveResize(_ notification: Notification) {
    guard let panel = notification.object as? MacQuickChatPanel else { return }
    panel.invalidateShadow()
    persistFrame(for: panel)
  }

  func windowWillClose(_ notification: Notification) {
    guard let panel = notification.object as? MacQuickChatPanel else { return }
    persistFrame(for: panel)
    model.quickChat.isPanelVisible = false
  }

  private func ensurePanel() -> MacQuickChatPanel {
    if let existing = panel {
      return existing
    }

    let created = MacQuickChatPanel(
      contentRect: CGRect(origin: .zero, size: MacQuickChatFramePolicy.defaultSize),
      styleMask: [.borderless, .resizable],
      backing: .buffered,
      defer: false
    )
    created.title = "Quick Chat"
    created.isOpaque = false
    created.backgroundColor = .clear
    created.hasShadow = true
    created.isMovableByWindowBackground = false
    created.isReleasedWhenClosed = false
    created.hidesOnDeactivate = false
    created.animationBehavior = .utilityWindow
    created.minSize = MacQuickChatFramePolicy.minimumSize
    created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    created.delegate = self
    created.onEscapeIntercept = { [weak self] in
      self?.model.quickChat.cancelActiveVoiceInput?() == true
    }
    created.onEscapeHide = { [weak self] in
      self?.hide()
    }

    let rootView = MacQuickChatView(
      model: model,
      onToggleAlwaysOnTop: { [weak self] in
        guard let self else { return }
        self.model.preferences.quickChatAlwaysOnTop.toggle()
        self.updateAlwaysOnTop(self.model.preferences.quickChatAlwaysOnTop)
      },
      onOpenInMainWindow: { [weak self] conversationID in
        self?.openInMainWindow(conversationID: conversationID)
      },
      onOpenProvidersInMainWindow: { [weak self] in
        self?.openProvidersInMainWindow()
      },
      onOpenSettings: { [weak self] tab, aiSheet in
        if let tab {
          MacSettingsRouter.shared.request(tab, aiSheet: aiSheet)
        }
        self?.onOpenSettings()
      },
      onClose: { [weak self] in
        self?.hide()
      }
    )
    .macAppTheme(model.themeStore, purchaseManager: purchases)
    .environment(purchases)
    .environment(proGateCenter)
    .environment(model.preferences)
    .environment(MacSettingsRouter.shared)
    .managesMacAnalyticsIfEnabled(analytics)

    let hostingController = NSHostingController(rootView: rootView)
    hostingController.sizingOptions = []
    created.contentViewController = hostingController

    applyWindowLevel(to: created)
    panel = created
    return created
  }

  private func applyWindowLevel(to panel: MacQuickChatPanel) {
    panel.level = model.preferences.quickChatAlwaysOnTop ? .floating : .normal
  }

  private func positionPanel(_ panel: MacQuickChatPanel, anchorFrame: CGRect?) {
    let targetScreen = resolvedScreen(for: anchorFrame)
    let visibleFrame = targetScreen?.visibleFrame
      ?? CGRect(origin: .zero, size: CGSize(width: 1440, height: 900))

    let resolvedFrame: CGRect
    if let saved = model.preferences.quickChatPanelFrame {
      resolvedFrame = MacQuickChatFramePolicy.clampedFrame(saved, visibleFrame: visibleFrame)
    } else {
      resolvedFrame = MacQuickChatFramePolicy.defaultFrame(
        statusItemFrame: anchorFrame,
        visibleFrame: visibleFrame
      )
    }
    panel.setFrame(resolvedFrame, display: true)
    panel.invalidateShadow()
  }

  private func resolvedScreen(for anchorFrame: CGRect?) -> NSScreen? {
    if let anchorFrame, !anchorFrame.isEmpty {
      let anchorPoint = CGPoint(x: anchorFrame.midX, y: anchorFrame.midY)
      if let matching = NSScreen.screens.first(where: { $0.frame.contains(anchorPoint) }) {
        return matching
      }
    }
    if let saved = model.preferences.quickChatPanelFrame {
      let center = CGPoint(x: saved.midX, y: saved.midY)
      if let matching = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
        return matching
      }
    }
    let mouseLocation = NSEvent.mouseLocation
    if let pointerScreen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }) {
      return pointerScreen
    }
    return NSScreen.main ?? NSScreen.screens.first
  }

  private func persistFrame(for panel: MacQuickChatPanel) {
    guard panel.frame.width >= MacQuickChatFramePolicy.minimumSize.width,
      panel.frame.height >= MacQuickChatFramePolicy.minimumSize.height
    else { return }
    model.preferences.quickChatPanelFrame = panel.frame
  }

  private func openInMainWindow(conversationID: ConversationID?) {
    if let conversationID {
      model.requestOpenConversationInMainWindow(conversationID)
    }
    hide()
    onOpenMainWindow()
  }

  private func openProvidersInMainWindow() {
    model.requestOpenProvidersInMainWindow()
    hide()
    onOpenMainWindow()
  }
}
