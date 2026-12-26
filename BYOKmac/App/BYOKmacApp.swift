import AppKit
import BYOKchatProviderCore
import Foundation
import MacAppFoundation
import Observation
import SwiftUI

enum BYOKmacWindowID {
  static let main = "main"
  static let onboarding = "byokchat.onboarding"
}

@MainActor
final class BYOKmacAppDelegate: NSObject, NSApplicationDelegate {
  weak var model: MacAppModel?
  private var hasRepliedToTermination = false
  private var quickChatCoordinator: MacQuickChatCoordinator?
  private var openMainWindowHandler: (@MainActor () -> Void)?
  private var openSettingsHandler: (@MainActor () -> Void)?

  func applicationDidFinishLaunching(_ notification: Notification) {
    MacNotificationDelegateBridge.shared.install()
  }

  func configureQuickChat(
    model: MacAppModel,
    purchases: PurchaseManager,
    proGateCenter: MacProGateCenter,
    analytics: AppAnalyticsClient?,
    openMainWindow: @escaping @MainActor () -> Void,
    openSettings: @escaping @MainActor () -> Void
  ) {
    self.model = model
    openMainWindowHandler = openMainWindow
    openSettingsHandler = openSettings
    model.notifications.onTapReceived = { [weak self] in
      self?.drainPendingNotificationRouteIfReady()
    }
    MacNotificationDelegateBridge.shared.installAndBind(model.notifications)

    if let coordinator = quickChatCoordinator {
      coordinator.updateWindowActions(
        openMainWindow: { [weak self] in
          self?.bringMainWindowToFront()
        },
        hideMainWindow: { [weak self] in
          self?.hideMainWindow()
        },
        openSettings: { [weak self] in
          self?.openSettingsWindow()
        }
      )
      drainPendingNotificationRouteIfReady()
      return
    }

    guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
      return
    }

    let coordinator = MacQuickChatCoordinator(
      model: model,
      purchases: purchases,
      proGateCenter: proGateCenter,
      analytics: analytics,
      openMainWindow: { [weak self] in
        self?.bringMainWindowToFront()
      },
      hideMainWindow: { [weak self] in
        self?.hideMainWindow()
      },
      openSettings: { [weak self] in
        self?.openSettingsWindow()
      },
      quitApp: {
        NSApp.terminate(nil)
      }
    )
    quickChatCoordinator = coordinator
    coordinator.start()
    drainPendingNotificationRouteIfReady()
  }

  func drainPendingNotificationRouteIfReady() {
    guard let model, model.isReady, openMainWindowHandler != nil else { return }
    guard let route = model.notifications.consumePendingRoute() else { return }

    switch route.surface {
    case .quickChat:
      if route.isTemporary {
        guard model.quickChat.isTemporary,
          model.quickChat.conversationID == route.conversationID
        else { return }
        quickChatCoordinator?.showQuickChat()
      } else if !model.quickChat.isTemporary,
        model.quickChat.conversationID == route.conversationID
      {
        quickChatCoordinator?.showQuickChat()
      } else if model.chats?.summary(route.conversationID) != nil {
        bringMainWindowToFront()
        model.requestOpenConversationInMainWindow(route.conversationID)
      }
    case .main:
      guard model.chats?.summary(route.conversationID) != nil else { return }
      bringMainWindowToFront()
      model.requestOpenConversationInMainWindow(route.conversationID)
    }
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    let hasVisiblePrimaryWindow = sender.windows.contains { window in
      window.isVisible && !(window is NSPanel) && window.canBecomeMain
    }
    if !flag || !hasVisiblePrimaryWindow {
      bringMainWindowToFront()
    }
    return true
  }

  private func primaryMainWindow() -> NSWindow? {
    if let mainWindow = NSApp.windows.first(where: { window in
      !(window is NSPanel)
        && window.canBecomeMain
        && window.toolbar?.identifier == MacMainWindowConfigurationView.toolbarIdentifier
    }) {
      return mainWindow
    }
    return NSApp.windows.first(where: { !($0 is NSPanel) && $0.canBecomeMain })
  }

  private func bringMainWindowToFront() {
    NSApp.activate(ignoringOtherApps: true)
    if let existingMain = primaryMainWindow() {
      if existingMain.isMiniaturized {
        existingMain.deminiaturize(nil)
      }
      existingMain.makeKeyAndOrderFront(nil)
    } else {
      openMainWindowHandler?()
    }
  }

  private func hideMainWindow() {
    guard let mainWindow = primaryMainWindow(), mainWindow.isVisible else { return }
    if mainWindow.styleMask.contains(.fullScreen) {
      mainWindow.close()
    } else {
      mainWindow.orderOut(nil)
    }
  }

  private func openSettingsWindow() {
    NSApp.activate(ignoringOtherApps: true)
    if let openSettingsHandler {
      openSettingsHandler()
    } else {
      NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }
  }

  #if DEBUG
  func resetMainWindowToDefaultSize() {
    guard let mainWindow = NSApp.windows.first(where: { window in
      !(window is NSPanel)
        && window.canBecomeMain
        && window.toolbar?.identifier == MacMainWindowConfigurationView.toolbarIdentifier
    }) else {
      return
    }

    if mainWindow.isMiniaturized {
      mainWindow.deminiaturize(nil)
    }
    mainWindow.makeKeyAndOrderFront(nil)

    guard !mainWindow.styleMask.contains(.fullScreen) else { return }

    let targetSize = mainWindow.frameRect(
      forContentRect: CGRect(origin: .zero, size: BYOKmacApp.defaultMainWindowSize)
    ).size
    let currentFrame = mainWindow.frame
    var origin = CGPoint(
      x: currentFrame.midX - targetSize.width / 2,
      y: currentFrame.midY - targetSize.height / 2
    )

    if let visibleFrame = mainWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
      let maxX = max(visibleFrame.minX, visibleFrame.maxX - targetSize.width)
      let maxY = max(visibleFrame.minY, visibleFrame.maxY - targetSize.height)
      origin.x = min(max(origin.x, visibleFrame.minX), maxX)
      origin.y = min(max(origin.y, visibleFrame.minY), maxY)
    }

    mainWindow.setFrame(CGRect(origin: origin, size: targetSize), display: true, animate: true)
  }
  #endif

  func applicationDidResignActive(_ notification: Notification) {
    model?.notifications.updateAppActive(false)
    Task { @MainActor [weak self] in
      await self?.model?.flushPendingState()
    }
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    model?.notifications.updateAppActive(true)
    if let notifications = model?.notifications {
      Task { @MainActor in
        await notifications.refreshAuthorizationStatus()
      }
    }
    model?.handleApplicationDidBecomeActive()
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let model, model.hasPendingWorkToFlush else { return .terminateNow }
    hasRepliedToTermination = false

    let timeoutTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(2))
      self?.completeTermination(sender)
    }

    Task { @MainActor [weak self] in
      await model.flushPendingState()
      timeoutTask.cancel()
      self?.completeTermination(sender)
    }

    return .terminateLater
  }

  private func completeTermination(_ sender: NSApplication) {
    guard !hasRepliedToTermination else { return }
    hasRepliedToTermination = true
    sender.reply(toApplicationShouldTerminate: true)
  }
}

@main
@MainActor
struct BYOKmacApp: App {
  static let defaultMainWindowSize = CGSize(width: 1_080, height: 720)

  @NSApplicationDelegateAdaptor(BYOKmacAppDelegate.self) private var appDelegate
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings
  @State private var model = MacAppModel()
  @State private var proGateCenter = MacProGateCenter.shared
  @State private var settingsRouter = MacSettingsRouter.shared
  @State private var onboarding = OnboardingState(
    id: "byokchat",
    stepCount: 3
  )

  private let purchases = MacPurchaseStore.manager
  private let analytics: AppAnalyticsClient? = MacAppAnalytics.activeClient

  var body: some Scene {
    Window("BYOK Chat", id: BYOKmacWindowID.main) {
      MacStartupView(model: model)
        .frame(minWidth: 760, minHeight: 520)
        .ignoresSafeArea(edges: .top)
        .background(MacMainWindowConfigurator())
        .macAppTheme(model.themeStore, purchaseManager: purchases)
        .syncMacApplicationAppearance(themeStore: model.themeStore, purchaseManager: purchases)
        .environment(purchases)
        .environment(proGateCenter)
        .environment(settingsRouter)
        .environment(model.preferences)
        .managesPurchases(purchases)
        .managesMacAnalyticsIfEnabled(analytics)
        .managesMacProAccess(
          model: model,
          purchases: purchases,
          proGateCenter: proGateCenter
        )
        .requestsMacDeclaredAgeRangeIfEligible(
          when: onboarding.isCompleted && model.isReady
        )
        .onAppear {
          configureQuickChatCoordinator()
        }
        .onChange(of: model.isReady) { _, ready in
          if ready {
            appDelegate.drainPendingNotificationRouteIfReady()
          }
        }
        .onChange(of: model.notifications.routeRevision) { _, _ in
          appDelegate.drainPendingNotificationRouteIfReady()
        }
        .task {
          await model.start()
        }
    }
    .windowStyle(.hiddenTitleBar)
    .defaultSize(
      width: Self.defaultMainWindowSize.width,
      height: Self.defaultMainWindowSize.height
    )
    .windowResizability(.contentMinSize)
    .defaultLaunchBehavior(onboarding.mainWindowLaunchBehavior)
    .commands {
      MacCommands(model: model)

      #if DEBUG
      CommandMenu("Developer") {
        Button("Open Developer Tools…") {
          openWindow(id: MacAppFoundationDeveloperTools.windowID)
        }
        .keyboardShortcut("d", modifiers: [.command, .option])

        Divider()

        Button("Reset Window to Default Size") {
          appDelegate.resetMainWindowToDefaultSize()
        }
        .keyboardShortcut("0", modifiers: [.command, .option])

        Button("Replay Onboarding") {
          onboarding.restart()
          openWindow(id: BYOKmacWindowID.onboarding)
        }
      }
      #endif
    }

    OnboardingWindow(
      "Welcome to BYOK Chat",
      id: BYOKmacWindowID.onboarding,
      state: onboarding,
      defaultWidth: 800,
      defaultHeight: 560
    ) {
      MacBYOKOnboardingView(onboarding: onboarding)
        .macAppTheme(model.themeStore, purchaseManager: purchases)
        .syncMacApplicationAppearance(themeStore: model.themeStore, purchaseManager: purchases)
        .managesPurchases(purchases)
        .managesMacAnalyticsIfEnabled(analytics)
        .onAppear {
          configureQuickChatCoordinator()
        }
        .task {
          await model.start()
        }
    }

    Window("BYOK Pro", id: MacWindowID.proPaywall) {
      MacProPaywallWindow(purchaseManager: purchases)
        .macAppTheme(model.themeStore, purchaseManager: purchases)
        .syncMacApplicationAppearance(themeStore: model.themeStore, purchaseManager: purchases)
        .environment(purchases)
        .managesMacAnalyticsIfEnabled(analytics)
    }
    .windowStyle(.hiddenTitleBar)
    .defaultSize(width: 860, height: 600)
    .windowResizability(.contentSize)

    #if DEBUG
    Window(
      MacAppFoundationDeveloperTools.windowTitle,
      id: MacAppFoundationDeveloperTools.windowID
    ) {
      FoundationDeveloperView(
        purchaseManager: purchases,
        configuration: MacDeveloperTools.configuration(
          model: model,
          purchases: purchases,
          replayOnboarding: {
            onboarding.restart()
            openWindow(id: BYOKmacWindowID.onboarding)
          }
        )
      )
      .macAppTheme(model.themeStore, purchaseManager: purchases)
      .environment(purchases)
      .environment(proGateCenter)
      .managesMacAnalyticsIfEnabled(analytics)
    }
    .defaultSize(
      width: MacAppFoundationDeveloperTools.defaultWidth,
      height: MacAppFoundationDeveloperTools.defaultHeight
    )
    #endif

    Settings {
      MacSettingsView(model: model, purchaseManager: purchases)
        .modifier(MacThemeAccentModifier())
        .macAppTheme(model.themeStore, purchaseManager: purchases)
        .syncMacApplicationAppearance(themeStore: model.themeStore, purchaseManager: purchases)
        .environment(purchases)
        .environment(proGateCenter)
        .environment(settingsRouter)
        .environment(model.preferences)
        .managesPurchases(purchases)
        .managesMacAnalyticsIfEnabled(analytics)
        .managesMacProAccess(
          model: model,
          purchases: purchases,
          proGateCenter: proGateCenter
        )
        .onAppear {
          configureQuickChatCoordinator()
        }
        .onChange(of: model.isReady) { _, ready in
          if ready {
            appDelegate.drainPendingNotificationRouteIfReady()
          }
        }
        .onChange(of: model.notifications.routeRevision) { _, _ in
          appDelegate.drainPendingNotificationRouteIfReady()
        }
        .task {
          await model.start()
        }
    }
  }

  private func configureQuickChatCoordinator() {
    let openWindowAction = openWindow
    let openSettingsAction = openSettings
    appDelegate.configureQuickChat(
      model: model,
      purchases: purchases,
      proGateCenter: proGateCenter,
      analytics: analytics,
      openMainWindow: {
        openWindowAction(id: BYOKmacWindowID.main)
      },
      openSettings: {
        openSettingsAction()
      }
    )
  }
}

@MainActor
private final class MacQuickChatCoordinator {
  private let model: MacAppModel
  private let purchases: PurchaseManager
  private let proGateCenter: MacProGateCenter
  private let analytics: AppAnalyticsClient?
  private let quitApp: @MainActor () -> Void

  private var openMainWindow: @MainActor () -> Void
  private var hideMainWindow: @MainActor () -> Void
  private var openSettings: @MainActor () -> Void

  private var panelController: MacQuickChatPanelController?
  private var menuBarController: MacMenuBarController?
  private var hotkeyManager: MacGlobalHotkeyManager?

  private var lastShowMenuBar: Bool
  private var lastAlwaysOnTop: Bool
  private var lastShortcut: MacQuickChatShortcut?
  private var lastToggleRequestID: Int
  private var lastNewRequestID: Int
  private var lastPopOutRequestID: Int
  private var isStarted = false

  init(
    model: MacAppModel,
    purchases: PurchaseManager,
    proGateCenter: MacProGateCenter,
    analytics: AppAnalyticsClient?,
    openMainWindow: @escaping @MainActor () -> Void,
    hideMainWindow: @escaping @MainActor () -> Void,
    openSettings: @escaping @MainActor () -> Void,
    quitApp: @escaping @MainActor () -> Void
  ) {
    self.model = model
    self.purchases = purchases
    self.proGateCenter = proGateCenter
    self.analytics = analytics
    self.openMainWindow = openMainWindow
    self.hideMainWindow = hideMainWindow
    self.openSettings = openSettings
    self.quitApp = quitApp

    lastShowMenuBar = model.preferences.showMenuBarQuickChat
    lastAlwaysOnTop = model.preferences.quickChatAlwaysOnTop
    lastShortcut = model.preferences.quickChatShortcut
    lastToggleRequestID = model.quickChatToggleRequestID
    lastNewRequestID = model.quickChatNewRequestID
    lastPopOutRequestID = model.quickChatPopOutRequestID
  }

  func updateWindowActions(
    openMainWindow: @escaping @MainActor () -> Void,
    hideMainWindow: @escaping @MainActor () -> Void,
    openSettings: @escaping @MainActor () -> Void
  ) {
    self.openMainWindow = openMainWindow
    self.hideMainWindow = hideMainWindow
    self.openSettings = openSettings
  }

  func start() {
    guard !isStarted else { return }
    isStarted = true

    let panelController = MacQuickChatPanelController(
      model: model,
      purchases: purchases,
      proGateCenter: proGateCenter,
      analytics: analytics,
      onOpenMainWindow: { [weak self] in
        self?.openMainWindow()
      },
      onOpenSettings: { [weak self] in
        self?.openSettings()
      }
    )
    self.panelController = panelController

    let menuBarController = MacMenuBarController(
      isQuickChatVisible: { [weak self] in
        self?.panelController?.isVisible == true
      },
      onToggleQuickChat: { [weak self] anchor in
        self?.panelController?.toggle(anchorFrame: anchor)
      },
      onNewQuickChat: { [weak self] anchor in
        self?.panelController?.show(anchorFrame: anchor, startNew: true)
      },
      onOpenMainWindow: { [weak self] in
        self?.openMainWindow()
      },
      onOpenSettings: { [weak self] in
        self?.openSettings()
      },
      onQuit: { [weak self] in
        self?.quitApp()
      }
    )
    self.menuBarController = menuBarController

    let hotkeyManager = MacGlobalHotkeyManager { [weak self] in
      guard let self else { return }
      self.panelController?.toggle(anchorFrame: self.menuBarController?.statusItemScreenFrame)
    }
    self.hotkeyManager = hotkeyManager

    menuBarController.setVisible(lastShowMenuBar)
    panelController.updateAlwaysOnTop(lastAlwaysOnTop)
    model.quickChat.hotkeyConflictMessage = hotkeyManager.register(lastShortcut)
    model.notifications.updateQuickChat(
      isVisible: model.quickChat.isPanelVisible,
      isTemporary: model.quickChat.isTemporary,
      conversationID: model.quickChat.conversationID
    )
    startObserving()
  }

  func showQuickChat() {
    panelController?.show(anchorFrame: menuBarController?.statusItemScreenFrame, startNew: false)
  }

  private func startObserving() {
    withObservationTracking {
      _ = model.preferences.showMenuBarQuickChat
      _ = model.preferences.quickChatAlwaysOnTop
      _ = model.preferences.quickChatShortcut
      _ = model.quickChatToggleRequestID
      _ = model.quickChatNewRequestID
      _ = model.quickChatPopOutRequestID
      _ = model.quickChat.isPanelVisible
      _ = model.quickChat.isTemporary
      _ = model.quickChat.conversationID
    } onChange: { [weak self] in
      Task { @MainActor [weak self] in
        self?.handleObservedChanges()
      }
    }
  }

  private func handleObservedChanges() {
    let showMenuBar = model.preferences.showMenuBarQuickChat
    if showMenuBar != lastShowMenuBar {
      lastShowMenuBar = showMenuBar
      menuBarController?.setVisible(showMenuBar)
    }

    let alwaysOnTop = model.preferences.quickChatAlwaysOnTop
    if alwaysOnTop != lastAlwaysOnTop {
      lastAlwaysOnTop = alwaysOnTop
      panelController?.updateAlwaysOnTop(alwaysOnTop)
    }

    let shortcut = model.preferences.quickChatShortcut
    if shortcut != lastShortcut {
      lastShortcut = shortcut
      model.quickChat.hotkeyConflictMessage = hotkeyManager?.register(shortcut)
    }

    let toggleID = model.quickChatToggleRequestID
    if toggleID != lastToggleRequestID {
      lastToggleRequestID = toggleID
      panelController?.toggle(anchorFrame: menuBarController?.statusItemScreenFrame)
    }

    let newID = model.quickChatNewRequestID
    if newID != lastNewRequestID {
      lastNewRequestID = newID
      panelController?.show(anchorFrame: menuBarController?.statusItemScreenFrame, startNew: true)
    }

    let popOutID = model.quickChatPopOutRequestID
    if popOutID != lastPopOutRequestID {
      lastPopOutRequestID = popOutID
      let popOut = model.consumeRequestedQuickChatPopOut()
      if popOut.hasRequest {
        panelController?.togglePopOut(
          conversationID: popOut.conversationID,
          anchorFrame: menuBarController?.statusItemScreenFrame
        )
        if panelController?.isVisible == true {
          hideMainWindow()
        }
      }
    }

    model.notifications.updateQuickChat(
      isVisible: model.quickChat.isPanelVisible,
      isTemporary: model.quickChat.isTemporary,
      conversationID: model.quickChat.conversationID
    )

    startObserving()
  }
}

@MainActor
private struct MacThemeAccentModifier: ViewModifier {
  @Environment(\.macAppTheme) private var theme

  func body(content: Content) -> some View {
    // Keep legacy SwiftUI `Color.accentColor` call sites aligned with the active theme.
    content.accentColor(theme.accent)
  }
}

@MainActor
private struct MacProSceneLifecycleModifier: ViewModifier {
  let model: MacAppModel
  let purchases: PurchaseManager
  let proGateCenter: MacProGateCenter

  @Environment(\.openWindow) private var openWindow

  func body(content: Content) -> some View {
    content
      .onChange(of: proGateCenter.requestID) { _, _ in
        guard proGateCenter.claimPendingPaywallOpen() else { return }
        openWindow(id: MacWindowID.proPaywall)
      }
      .onChange(of: purchases.entitlementState) { _, _ in
        model.reconcileProEntitlement(MacProAccess.entitlementAccess)
      }
      .task(id: purchases.hasPro) {
        await model.setFullTextSearchEnabled(purchases.hasPro)
      }
      .task(id: model.runtimeGeneration) {
        model.reconcileProEntitlement(MacProAccess.entitlementAccess)
        await model.setFullTextSearchEnabled(purchases.hasPro)
      }
  }
}

@MainActor
private extension View {
  func managesMacProAccess(
    model: MacAppModel,
    purchases: PurchaseManager,
    proGateCenter: MacProGateCenter
  ) -> some View {
    modifier(
      MacProSceneLifecycleModifier(
        model: model,
        purchases: purchases,
        proGateCenter: proGateCenter
      )
    )
  }
}

@MainActor
private struct MacMainWindowConfigurator: NSViewRepresentable {
  func makeNSView(context: Context) -> MacMainWindowConfigurationView {
    MacMainWindowConfigurationView()
  }

  func updateNSView(_ nsView: MacMainWindowConfigurationView, context: Context) {}
}

@MainActor
private final class MacMainWindowConfigurationView: NSView {
  static let toolbarIdentifier = NSToolbar.Identifier("BYOKchatTitlebarGeometry")

  private var toolbarVisibilityBeforeFullScreen: Bool?

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    NotificationCenter.default.removeObserver(self)
    toolbarVisibilityBeforeFullScreen = nil
    guard let window else { return }

    window.styleMask.insert(.fullSizeContentView)
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.titlebarSeparatorStyle = .none

    if window.toolbar == nil {
      let toolbar = NSToolbar(identifier: Self.toolbarIdentifier)
      toolbar.allowsUserCustomization = false
      toolbar.autosavesConfiguration = false
      window.toolbar = toolbar
    }
    window.toolbarStyle = .unified

    for name in [
      NSWindow.willEnterFullScreenNotification,
      NSWindow.didEnterFullScreenNotification,
    ] {
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(hideToolbarForFullScreen(_:)),
        name: name,
        object: window
      )
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(windowDidExitFullScreen(_:)),
      name: NSWindow.didExitFullScreenNotification,
      object: window
    )

    if window.styleMask.contains(.fullScreen) {
      hideToolbarForFullScreen()
    }
  }

  @objc
  private func hideToolbarForFullScreen(_ notification: Notification) {
    hideToolbarForFullScreen()
  }

  private func hideToolbarForFullScreen() {
    guard let toolbar = window?.toolbar else { return }

    if toolbarVisibilityBeforeFullScreen == nil {
      toolbarVisibilityBeforeFullScreen = toolbar.isVisible
    }
    toolbar.isVisible = false
  }

  @objc
  private func windowDidExitFullScreen(_ notification: Notification) {
    if let toolbarVisibilityBeforeFullScreen {
      window?.toolbar?.isVisible = toolbarVisibilityBeforeFullScreen
    }
    toolbarVisibilityBeforeFullScreen = nil
  }
}

@MainActor
private struct MacBYOKOnboardingView: View {
  let onboarding: OnboardingState

  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismissWindow) private var dismissWindow
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    OnboardingView {
      // The footer bar is stacked below this content, so the page must yield
      // vertical space by scrolling instead of pushing the footer off-window.
      GeometryReader { proxy in
        ScrollView(.vertical) {
          content
            .padding(.top, 32)
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .frame(width: proxy.size.width)
            .frame(minHeight: proxy.size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
      }
      .id(onboarding.currentStep)
      .transition(
        reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.985))
      )
    } leadingActions: {
      HStack(spacing: 8) {
        if onboarding.canGoBack {
          Button("Back") {
            if reduceMotion {
              onboarding.goBack()
            } else {
              withAnimation(.snappy(duration: 0.22)) {
                onboarding.goBack()
              }
            }
          }
          .buttonStyle(MacActionButtonStyle(.secondary))
        }

        if !onboarding.isLastStep {
          Button("Skip") {
            completeOnboarding()
          }
          .buttonStyle(MacActionButtonStyle(.subtle))
        }
      }
    } message: {
      OnboardingStepMessage(
        title: stepTitle,
        currentStep: onboarding.currentStep,
        stepCount: onboarding.stepCount
      )
    } trailingActions: {
      Button(onboarding.isLastStep ? "Get Started" : "Continue") {
        continueFlow()
      }
      .buttonStyle(MacActionButtonStyle(.primary))
      .keyboardShortcut(.defaultAction)
    }
    .frame(
      minWidth: 640,
      idealWidth: 800,
      maxWidth: .infinity,
      minHeight: 420,
      idealHeight: 560,
      maxHeight: .infinity
    )
    .background(MacDesignTokens.Colors.canvas, ignoresSafeAreaEdges: .all)
  }

  @ViewBuilder
  private var content: some View {
    switch onboarding.currentStep {
    case 0:
      onboardingPage(
        eyebrow: "WELCOME",
        symbol: "sparkles",
        title: "Chat with any model",
        message: "Streaming answers, reasoning, files, and tools in one native workspace.",
        rows: [
          OnboardingFeature(
            symbol: "bolt.fill",
            title: "Fast native chat",
            detail: "Stream responses directly from the provider you choose."
          ),
          OnboardingFeature(
            symbol: "brain",
            title: "Reasoning when available",
            detail: "Choose supported reasoning modes and effort per conversation."
          ),
          OnboardingFeature(
            symbol: "paperclip",
            title: "Files in context",
            detail: "Attach local files, saved Library items, and project sources."
          ),
        ]
      ) {
        MacOnboardingStreamingDemoCard()
      }

    case 1:
      onboardingPage(
        eyebrow: "PROVIDERS",
        symbol: "key.horizontal",
        title: "Your providers. Your API keys.",
        message: "Connect cloud models, private endpoints, and local servers directly.",
        rows: [
          OnboardingFeature(
            symbol: "server.rack",
            title: "Multiple providers",
            detail: "Use built-in providers or OpenAI-compatible endpoints."
          ),
          OnboardingFeature(
            symbol: "key.fill",
            title: "Credentials stay in Keychain",
            detail: "BYOK Chat stores provider secrets using macOS Keychain."
          ),
          OnboardingFeature(
            symbol: "slider.horizontal.3",
            title: "Pick the model per chat",
            detail: "Switch provider, model, reasoning, and effort without leaving the conversation."
          ),
        ]
      ) {
        MacOnboardingProviderPillDemoCard()
      }

    default:
      onboardingPage(
        eyebrow: "WORKSPACE",
        symbol: "square.grid.2x2",
        title: "More than chat",
        message: "Projects, tools, saved files, and usage insights stay together in one focused workspace.",
        rows: [
          OnboardingFeature(
            symbol: "folder",
            title: "Projects",
            detail: "Group chats, instructions, sources, prompt presets, and tool defaults."
          ),
          OnboardingFeature(
            symbol: "puzzlepiece.extension",
            title: "MCP tools",
            detail: "Connect tool servers and control permissions per chat or project."
          ),
          OnboardingFeature(
            symbol: "books.vertical",
            title: "Library & analytics",
            detail: "Reuse saved files and understand local usage, cost, and reliability."
          ),
        ]
      ) {
        MacOnboardingWorkspaceDemoCard()
      }
    }
  }

  private func onboardingPage<Demo: View>(
    eyebrow: String,
    symbol: String,
    title: String,
    message: String,
    rows: [OnboardingFeature],
    @ViewBuilder demo: () -> Demo
  ) -> some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(alignment: .center, spacing: 16) {
        Image(systemName: symbol)
          .font(.system(size: 26, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.accent)
          .frame(width: 52, height: 52)
          .background(
            MacDesignTokens.Colors.accentSoft,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
          )

        VStack(alignment: .leading, spacing: 4) {
          Text(eyebrow)
            .font(.caption.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(MacDesignTokens.Colors.accent)

          Text(title)
            .font(.system(size: 26, weight: .bold, design: .rounded))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)

          Text(message)
            .font(.callout)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      // Two columns when the window is wide enough; otherwise stack the demo
      // below the feature rows. Ideal widths drive the ViewThatFits threshold.
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top, spacing: 18) {
          onboardingFeatureColumn(rows)
            .frame(minWidth: 300, idealWidth: 340, maxWidth: .infinity, maxHeight: .infinity)

          demo()
            .frame(minWidth: 280, idealWidth: 306, maxWidth: 340, maxHeight: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)

        VStack(spacing: 14) {
          onboardingFeatureColumn(rows)

          demo()
            .frame(maxWidth: .infinity, minHeight: 240)
        }
      }
    }
    .frame(maxWidth: 760, alignment: .leading)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
  }

  private func onboardingFeatureColumn(_ rows: [OnboardingFeature]) -> some View {
    VStack(spacing: 10) {
      ForEach(rows) { row in
        onboardingRow(row)
      }
    }
  }

  private func onboardingRow(_ feature: OnboardingFeature) -> some View {
    HStack(alignment: .top, spacing: 11) {
      Image(systemName: feature.symbol)
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(MacDesignTokens.Colors.accent)
        .frame(width: 30, height: 30)
        .background(
          MacDesignTokens.Colors.accentSoft.opacity(0.75),
          in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )

      VStack(alignment: .leading, spacing: 2) {
        Text(feature.title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        Text(feature.detail)
          .font(.caption)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .fixedSize(horizontal: false, vertical: true)
      }

      Spacer(minLength: 0)
    }
    .padding(.horizontal, 13)
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(
      MacDesignTokens.Colors.surface,
      in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
        .stroke(MacDesignTokens.Colors.separator.opacity(0.82), lineWidth: 1)
    }
  }

  private var stepTitle: String {
    switch onboarding.currentStep {
    case 0: "Chat"
    case 1: "Providers"
    default: "Workspace"
    }
  }

  private func continueFlow() {
    guard onboarding.isLastStep else {
      if reduceMotion {
        onboarding.goForward()
      } else {
        withAnimation(.snappy(duration: 0.22)) {
          onboarding.goForward()
        }
      }
      return
    }

    completeOnboarding()
  }

  private func completeOnboarding() {
    if !onboarding.isCompleted {
      MacAppAnalytics.track(.onboardingCompleted)
    }
    onboarding.complete()
    openWindow(id: BYOKmacWindowID.main)
    dismissWindow(id: BYOKmacWindowID.onboarding)
  }
}

@MainActor
private struct MacOnboardingStreamingDemoCard: View {
  private enum Mode: String, CaseIterable, Identifiable {
    case reasoning = "Reasoning"
    case markdown = "Markdown"
    var id: String { rawValue }
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.macAppTheme) private var theme
  @State private var mode: Mode = .reasoning
  @State private var visibleWordCount = 0
  @State private var replayID = 0

  private var previewText: String {
    switch mode {
    case .reasoning:
      "Compared Q3 vs Q4 latency: median TTFT dropped 28% while prompt cache hits doubled."
    case .markdown:
      "Native rendering handles **tables**, `code blocks`, Mermaid diagrams, and inline LaTeX smoothly."
    }
  }

  private var words: [Substring] {
    previewText.split(separator: " ")
  }

  private var streamedText: String {
    words.prefix(visibleWordCount).joined(separator: " ")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 6) {
        ForEach(Mode.allCases) { item in
          Button {
            withAnimation(.snappy(duration: 0.2)) {
              mode = item
              replayID &+= 1
            }
          } label: {
            Text(item.rawValue)
              .font(.caption.weight(.semibold))
              .padding(.horizontal, 9)
              .padding(.vertical, 4)
              .background(
                mode == item ? MacDesignTokens.Colors.accent : MacDesignTokens.Colors.canvas,
                in: Capsule()
              )
              .foregroundStyle(
                mode == item ? theme.accentForeground : MacDesignTokens.Colors.textMuted
              )
              .contentShape(Capsule())
          }
          .buttonStyle(.plain)
        }
        Spacer()
        Button {
          replayID &+= 1
        } label: {
          Image(systemName: "arrow.clockwise")
            .font(.caption.weight(.semibold))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        .buttonStyle(.plain)
        .help("Replay streaming preview")
      }

      HStack {
        Spacer(minLength: 28)
        Text(mode == .reasoning ? "Compare Q3 & Q4 latency?" : "Show formatted output?")
          .font(.caption.weight(.medium))
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .background(MacDesignTokens.Colors.accentSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
      }

      VStack(alignment: .leading, spacing: 7) {
        HStack(spacing: 5) {
          Image(systemName: mode == .reasoning ? "brain" : "doc.richtext")
            .foregroundStyle(MacDesignTokens.Colors.accent)
          Text(mode == .reasoning ? "Thought for 1.2s · Medium" : "Markdown & Code Ready")
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        .font(.caption2.weight(.semibold))

        formattedPreview(previewText)
          .font(.caption)
          .fixedSize(horizontal: false, vertical: true)
          .opacity(0)
          .frame(maxWidth: .infinity, alignment: .topLeading)
          .overlay(alignment: .topLeading) {
            formattedPreview(streamedText)
              .font(.caption)
              .foregroundStyle(MacDesignTokens.Colors.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
              .frame(maxWidth: .infinity, alignment: .topLeading)
          }

        Spacer(minLength: 4)

        Group {
          if mode == .markdown {
            Text("let stream = runtime.stream(request)")
              .font(.caption2.monospaced())
              .foregroundStyle(MacDesignTokens.Colors.accent)
              .lineLimit(1)
          } else {
            HStack(spacing: 6) {
              Image(systemName: "bolt.fill")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(MacDesignTokens.Colors.accent)
              Text("2 steps · Cache hit 2.1× · 184 tok/s")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
                .lineLimit(1)
            }
          }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          MacDesignTokens.Colors.codeSurface,
          in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
      }
      .padding(11)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(MacDesignTokens.Colors.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(MacDesignTokens.Colors.separator.opacity(0.7), lineWidth: 1)
      }

      HStack(spacing: 6) {
        Image(systemName: "sparkles")
          .font(.caption2.weight(.bold))
          .foregroundStyle(MacDesignTokens.Colors.accent)
        Text("Claude Sonnet · Direct Stream")
          .font(.caption2.weight(.medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
        Spacer()
        Text("340 ms TTFT")
          .font(.caption2.monospacedDigit())
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(
      MacDesignTokens.Colors.surface,
      in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
        .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 1)
    }
    .task(id: "\(mode.rawValue)-\(replayID)-\(reduceMotion)") {
      if reduceMotion {
        visibleWordCount = words.count
        return
      }
      visibleWordCount = 0
      for count in 1...words.count {
        try? await Task.sleep(for: .milliseconds(55))
        if Task.isCancelled { return }
        visibleWordCount = count
      }
    }
  }

  private func formattedPreview(_ value: String) -> Text {
    guard mode == .markdown,
      let attributed = try? AttributedString(
        markdown: value,
        options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
      )
    else {
      return Text(value)
    }
    return Text(attributed)
  }
}

@MainActor
private struct MacOnboardingProviderPillDemoCard: View {
  private struct SampleProvider: Identifiable, Equatable {
    let id: String
    let name: String
    let endpoint: String
    let models: String
    let authBadge: String
    let symbol: String
  }

  private let providers: [SampleProvider] = [
    SampleProvider(
      id: "anthropic",
      name: "Anthropic",
      endpoint: "api.anthropic.com",
      models: "Claude Sonnet · Opus",
      authBadge: "Keychain · Direct TLS",
      symbol: "sparkles"
    ),
    SampleProvider(
      id: "openai",
      name: "OpenAI",
      endpoint: "api.openai.com",
      models: "GPT-5 · o3 · o4-mini",
      authBadge: "Keychain · Direct TLS",
      symbol: "bolt.fill"
    ),
    SampleProvider(
      id: "gemini",
      name: "Gemini",
      endpoint: "generativelanguage.googleapis.com",
      models: "Gemini 2.5 Pro · Flash",
      authBadge: "Keychain · Direct TLS",
      symbol: "wand.and.stars"
    ),
    SampleProvider(
      id: "ollama",
      name: "Ollama",
      endpoint: "localhost:11434/v1",
      models: "Qwen 3 · Llama · Local",
      authBadge: "No API Key · Local",
      symbol: "desktopcomputer"
    ),
  ]

  @Environment(\.macAppTheme) private var theme
  @State private var selectedID = "anthropic"

  private var selectedProvider: SampleProvider {
    providers.first { $0.id == selectedID } ?? providers[0]
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("PREVIEW CONNECTIONS")
        .font(.caption2.weight(.bold))
        .tracking(0.8)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)

      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
        ForEach(providers) { provider in
          Button {
            withAnimation(.snappy(duration: 0.2)) {
              selectedID = provider.id
            }
          } label: {
            HStack(spacing: 6) {
              Image(systemName: provider.symbol)
                .font(.caption2.weight(.semibold))
              Text(provider.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(
              selectedID == provider.id
                ? MacDesignTokens.Colors.accent
                : MacDesignTokens.Colors.canvas,
              in: Capsule()
            )
            .foregroundStyle(
              selectedID == provider.id ? theme.accentForeground : MacDesignTokens.Colors.textPrimary
            )
            .contentShape(Capsule())
          }
          .buttonStyle(.plain)
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Label(selectedProvider.name, systemImage: selectedProvider.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          Spacer()
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(MacDesignTokens.Colors.accent)
        }

        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text("Endpoint")
            .font(.caption)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
          Spacer(minLength: 4)
          Text(selectedProvider.endpoint)
            .font(.caption2.monospaced())
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            .lineLimit(1)
            .truncationMode(.middle)
        }

        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text("Models")
            .font(.caption)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
          Spacer(minLength: 4)
          Text(selectedProvider.models)
            .font(.caption)
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            .lineLimit(1)
        }

        Spacer(minLength: 4)

        HStack(spacing: 6) {
          Image(systemName: "lock.shield.fill")
            .foregroundStyle(MacDesignTokens.Colors.accent)
          Text(selectedProvider.authBadge)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          Spacer()
          Text("No proxy")
            .font(.caption2)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        .padding(.top, 2)
      }
      .padding(11)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(MacDesignTokens.Colors.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(MacDesignTokens.Colors.separator.opacity(0.7), lineWidth: 1)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(
      MacDesignTokens.Colors.surface,
      in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
        .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 1)
    }
  }
}

@MainActor
private struct MacOnboardingWorkspaceDemoCard: View {
  @State private var requireToolApproval = true

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("PRIVACY & TOOLS PREVIEW")
        .font(.caption2.weight(.bold))
        .tracking(0.8)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)

      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 1) {
            Text("Ask before MCP tools")
              .font(.caption.weight(.semibold))
              .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            Text(requireToolApproval ? "Prompt before remote tool calls" : "Auto-allow trusted server tools")
              .font(.caption2)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)
              .lineLimit(1)
          }
          Spacer(minLength: 6)
          Toggle("Ask before MCP tools", isOn: $requireToolApproval)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }

        Divider()

        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 1) {
            Text("Local-only Keychain")
              .font(.caption.weight(.semibold))
              .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            Text("Secrets never leave this Mac")
              .font(.caption2)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)
              .lineLimit(1)
          }
          Spacer(minLength: 6)
          Label("On", systemImage: "lock.fill")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(MacDesignTokens.Colors.accentSoft, in: Capsule())
            .foregroundStyle(MacDesignTokens.Colors.accent)
        }
      }
      .padding(10)
      .background(MacDesignTokens.Colors.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(MacDesignTokens.Colors.separator.opacity(0.7), lineWidth: 1)
      }

      HStack(spacing: 8) {
        Image(systemName: requireToolApproval ? "hand.raised.fill" : "checkmark.seal.fill")
          .foregroundStyle(MacDesignTokens.Colors.accent)
        VStack(alignment: .leading, spacing: 1) {
          Text("search_docs · MCP")
            .font(.caption.weight(.semibold))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          Text(requireToolApproval ? "Waiting for your approval" : "Approved automatically")
            .font(.caption2)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        Spacer()
        Text(requireToolApproval ? "Ask" : "Allow")
          .font(.caption2.weight(.bold))
          .padding(.horizontal, 7)
          .padding(.vertical, 3)
          .background(MacDesignTokens.Colors.accentSoft, in: Capsule())
          .foregroundStyle(MacDesignTokens.Colors.accent)
      }
      .padding(10)
      .background(MacDesignTokens.Colors.canvas, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

      Spacer(minLength: 0)

      HStack(spacing: 0) {
        metricCell(value: "$12.48", label: "Local Spend")
        Divider().frame(height: 24)
        metricCell(value: "340 ms", label: "TTFT")
        Divider().frame(height: 24)
        metricCell(value: "99.4%", label: "Success")
      }
      .padding(.vertical, 8)
      .background(MacDesignTokens.Colors.canvas, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(
      MacDesignTokens.Colors.surface,
      in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MacDesignTokens.Radius.large, style: .continuous)
        .stroke(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 1)
    }
  }

  private func metricCell(value: String, label: String) -> some View {
    VStack(spacing: 1) {
      Text(value)
        .font(.caption.weight(.bold).monospacedDigit())
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
      Text(label)
        .font(.caption2)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
    }
    .frame(maxWidth: .infinity)
  }
}

private struct OnboardingFeature: Identifiable {
  let symbol: String
  let title: String
  let detail: String

  var id: String { title }
}
