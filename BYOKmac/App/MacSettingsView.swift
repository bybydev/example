import AppKit
import BYOKchatProviderCore
import CoreImage
import CoreImage.CIFilterBuiltins
import MacAppFoundation
import SwiftUI

struct MacSettingsView: View {
  static let contentWidth: CGFloat = 560
  private static let maxTabHeight: CGFloat = 500
  /// Fits 3 full rows of compact `ThemePickerView` cards (~136pt each + 12pt spacing + 4pt padding)
  /// without clipping the 3rd row or peeking the 4th row.
  private static let themeTabHeight: CGFloat = 440

  let model: MacAppModel
  let purchaseManager: PurchaseManager

  @Environment(\.macAppTheme) private var theme
  @Environment(\.openWindow) private var openWindow
  @Environment(MacSettingsRouter.self) private var settingsRouter
  @State private var selection: MacSettingsTab = .general
  @State private var tabHeights: [MacSettingsTab: CGFloat] = [:]

  var body: some View {
    VStack(spacing: 0) {
      TabView(selection: $selection) {
        tabContent(for: .general) {
          MacSettingsTabScrollContainer(
            maxHeight: Self.maxTabHeight,
            measuredHeight: tabHeights[.general],
            onHeightChange: { tabHeights[.general] = $0 }
          ) {
            MacGeneralSettingsView(
              preferences: model.preferences,
              quickChat: model.quickChat,
              notifications: model.notifications
            )
          }
        }
        .tabItem {
          Label("General", systemImage: "gearshape")
        }
        .tag(MacSettingsTab.general)

        tabContent(for: .ai) {
          MacSettingsTabScrollContainer(
            maxHeight: Self.maxTabHeight,
            measuredHeight: tabHeights[.ai],
            onHeightChange: { tabHeights[.ai] = $0 }
          ) {
            MacAISettingsView(
              preferences: model.preferences,
              chats: model.chats,
              memory: model.memory,
              purchaseManager: purchaseManager
            )
          }
        }
        .tabItem {
          Label("AI", systemImage: "sparkles")
        }
        .tag(MacSettingsTab.ai)

        tabContent(for: .data) {
          MacDataSettingsView(
            model: model,
            maxHeight: Self.maxTabHeight,
            measuredHeight: tabHeights[.data],
            onHeightChange: { tabHeights[.data] = $0 }
          )
        }
        .tabItem {
          Label("Data", systemImage: "externaldrive")
        }
        .tag(MacSettingsTab.data)

        tabContent(for: .theme) {
          ThemePickerView(
            themeStore: model.themeStore,
            purchaseManager: purchaseManager,
            variant: .compact,
            onUpgrade: {
              MacProAccess.requestUpgrade(.themes)
            }
          )
          .frame(
            maxWidth: .infinity,
            minHeight: Self.themeTabHeight,
            maxHeight: Self.themeTabHeight,
            alignment: .top
          )
        }
        .tabItem {
          Label("Theme", systemImage: "paintpalette")
        }
        .tag(MacSettingsTab.theme)

        tabContent(for: .plan) {
          MacSettingsTabScrollContainer(
            maxHeight: Self.maxTabHeight,
            measuredHeight: tabHeights[.plan],
            onHeightChange: { tabHeights[.plan] = $0 }
          ) {
            ProPlanPane(
              purchaseManager: purchaseManager,
              configuration: MacPurchaseStore.planConfiguration,
              onUpgrade: { openWindow(id: MacWindowID.proPaywall) }
            )
            .frame(maxWidth: .infinity, alignment: .top)
          }
        }
        .tabItem {
          Label("Plan", systemImage: "creditcard")
        }
        .tag(MacSettingsTab.plan)

        tabContent(for: .about) {
          MacSettingsTabScrollContainer(
            maxHeight: Self.maxTabHeight,
            measuredHeight: tabHeights[.about],
            onHeightChange: { tabHeights[.about] = $0 }
          ) {
            MacAboutSettingsView()
          }
        }
        .tabItem {
          Label("About", systemImage: "info.circle")
        }
        .tag(MacSettingsTab.about)
      }
    }
    .padding(16)
    .frame(width: Self.contentWidth)
    .fixedSize(horizontal: false, vertical: true)
    .background(theme.canvas)
    .foregroundStyle(theme.textPrimary)
    .tint(theme.accent)
    .onAppear {
      consumeRouterRequest()
      MacAppAnalytics.track(.featureOpened, dimension: .settings)
    }
    .onChange(of: settingsRouter.requestID) { _, _ in
      consumeRouterRequest()
    }
    .macProUpsellPresenter()
  }

  @ViewBuilder
  private func tabContent<Content: View>(
    for tab: MacSettingsTab,
    @ViewBuilder content: () -> Content
  ) -> some View {
    if selection == tab {
      content()
    } else {
      Color.clear
        .frame(height: 0)
    }
  }

  private func consumeRouterRequest() {
    if let tab = settingsRouter.consumeRequestedTab() {
      selection = tab
    }
  }
}

struct MacSettingsTabScrollContainer<Content: View>: View {
  let maxHeight: CGFloat
  let measuredHeight: CGFloat?
  let onHeightChange: (CGFloat) -> Void
  @ViewBuilder let content: () -> Content

  private var resolvedHeight: CGFloat? {
    guard let measuredHeight, measuredHeight > 0 else { return nil }
    return min(measuredHeight, maxHeight)
  }

  var body: some View {
    ScrollView {
      content()
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { proxy in
          ceil(proxy.size.height)
        } action: { newHeight in
          guard newHeight > 0 else { return }
          if abs((measuredHeight ?? 0) - newHeight) > 0.5 {
            onHeightChange(newHeight)
          }
        }
    }
    .scrollBounceBehavior(.basedOnSize)
    .scrollContentBackground(.hidden)
    .frame(height: resolvedHeight)
    .frame(maxHeight: maxHeight)
  }
}

struct MacSettingsCard<Content: View>: View {
  let title: String?
  let content: Content

  @Environment(\.macAppTheme) private var theme

  init(
    _ title: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let title {
        Text(title)
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(theme.textSecondary)
          .textCase(.uppercase)
          .tracking(0.4)
          .padding(.leading, 2)
      }

      VStack(alignment: .leading, spacing: 10) {
        content
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(12)
      .background(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(theme.surface)
      )
      .overlay {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .strokeBorder(theme.border.opacity(0.6), lineWidth: 1)
      }
    }
  }
}

struct MacSettingsDivider: View {
  var body: some View {
    Divider()
      .opacity(0.5)
  }
}

struct MacSettingsButtonStyle: ButtonStyle {
  var isDestructive = false

  func makeBody(configuration: Configuration) -> some View {
    MacSettingsButtonStyleBody(
      configuration: configuration,
      isDestructive: isDestructive
    )
  }

  private struct MacSettingsButtonStyleBody: View {
    @Environment(\.macAppTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let configuration: ButtonStyle.Configuration
    let isDestructive: Bool

    @State private var isHovered = false

    var body: some View {
      configuration.label
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(foregroundColor)
        .lineLimit(1)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(backgroundColor)
        .clipShape(shape)
        .overlay {
          shape.strokeBorder(borderColor, lineWidth: 1)
        }
        .contentShape(shape)
        .onHover { isHovered = $0 }
    }

    private var shape: RoundedRectangle {
      RoundedRectangle(cornerRadius: 6, style: .continuous)
    }

    private var foregroundColor: Color {
      guard isEnabled else {
        return isDestructive ? theme.destructive.opacity(0.45) : theme.textSecondary
      }
      return isDestructive ? theme.destructive : theme.textPrimary
    }

    private var backgroundColor: Color {
      if isDestructive {
        guard isEnabled else { return theme.destructive.opacity(0.03) }
        if configuration.isPressed { return theme.destructive.opacity(0.18) }
        if isHovered { return theme.destructive.opacity(0.12) }
        return theme.destructive.opacity(0.06)
      }

      guard isEnabled else {
        return theme.codeSurface.opacity(0.5)
      }

      if configuration.isPressed {
        return theme.accent.opacity(0.14)
      }

      if isHovered {
        return theme.surfaceRaised
      }

      return theme.codeSurface
    }

    private var borderColor: Color {
      if isDestructive {
        guard isEnabled else { return theme.destructive.opacity(0.14) }
        if configuration.isPressed { return theme.destructive.opacity(0.45) }
        if isHovered { return theme.destructive.opacity(0.32) }
        return theme.destructive.opacity(0.24)
      }

      guard isEnabled else {
        return theme.border.opacity(0.45)
      }

      if configuration.isPressed {
        return theme.accent.opacity(0.35)
      }

      if isHovered {
        return theme.border
      }

      return theme.border.opacity(0.7)
    }
  }
}

private struct MacGeneralSettingsView: View {
  @Bindable var preferences: MacPreferencesModel
  @Bindable var quickChat: MacQuickChatModel
  @Bindable var notifications: MacNotificationCoordinator

  @Environment(\.macAppTheme) private var theme
  @State private var isUpdatingNotificationPermission = false
  @State private var showNotificationsConfigSheet = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      MacIOSAppPromoCard()

      MacSettingsCard {
        VStack(alignment: .leading, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text("Show Quick Chat in menu bar")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Toggle("Show Quick Chat in menu bar", isOn: $preferences.showMenuBarQuickChat)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(theme.accent)
            }

            Text("Left-click the menu bar icon to toggle floating Quick Chat, or right-click for quick actions.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          MacSettingsDivider()

          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text("Float Quick Chat above other windows")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Toggle(
                "Float Quick Chat above other windows",
                isOn: $preferences.quickChatAlwaysOnTop
              )
              .labelsHidden()
              .toggleStyle(.switch)
              .tint(theme.accent)
            }

            Text("Keeps the minimal Quick Chat panel visible over apps and full-screen spaces until you hide or unpin it.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          MacSettingsDivider()

          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
              Text("Global Quick Chat shortcut")
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)

              Spacer(minLength: 6)

              MacQuickChatShortcutRecorder(
                shortcut: $preferences.quickChatShortcut
              )

              if preferences.quickChatShortcut != .defaultShortcut {
                Button("Reset") {
                  preferences.resetQuickChatShortcut()
                }
                .buttonStyle(MacSettingsButtonStyle())
              }

              if preferences.quickChatShortcut != nil {
                Button("Clear") {
                  preferences.quickChatShortcut = nil
                }
                .buttonStyle(MacSettingsButtonStyle())
              }
            }

            if let conflict = quickChat.hotkeyConflictMessage {
              Label(conflict, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            } else {
              Text("Opens or hides Quick Chat from any app without requiring Accessibility permissions.")
                .font(.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
      }

      MacSettingsCard {
        VStack(alignment: .leading, spacing: 8) {
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
              Text("Allow notifications")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              if notifications.isEffectivelyEnabled {
                Button("Configure…") {
                  showNotificationsConfigSheet = true
                }
                .buttonStyle(MacSettingsButtonStyle())
              }
              Toggle(
                "Allow notifications",
                isOn: Binding(
                  get: { notifications.isEffectivelyEnabled },
                  set: { enabled in
                    guard !isUpdatingNotificationPermission else { return }
                    isUpdatingNotificationPermission = true
                    Task { @MainActor in
                      defer { isUpdatingNotificationPermission = false }
                      await notifications.setNotificationsEnabled(enabled)
                    }
                  }
                )
              )
              .labelsHidden()
              .toggleStyle(.switch)
              .tint(theme.accent)
              .disabled(isUpdatingNotificationPermission)
            }

            Text("Notify when a reply finishes, fails, or needs input while you're in another chat or app.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          if notifications.isDenied {
            MacSettingsDivider()

            HStack(spacing: 8) {
              Label(
                "Notifications are off in System Settings.",
                systemImage: "exclamationmark.triangle.fill"
              )
              .font(.caption)
              .foregroundStyle(.orange)
              .fixedSize(horizontal: false, vertical: true)

              Spacer(minLength: 8)

              Button("Open System Settings") {
                notifications.openSystemNotificationSettings()
              }
              .buttonStyle(MacSettingsButtonStyle())
            }
          }
        }
      }
      .task {
        await notifications.refreshAuthorizationStatus()
      }
      .sheet(isPresented: $showNotificationsConfigSheet) {
        MacNotificationsConfigSheet(preferences: preferences)
      }

      if MacAppAnalytics.isFeatureEnabled {
        MacSettingsCard {
          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text("Share anonymous usage data")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Toggle("Share anonymous usage data", isOn: $preferences.shareUsageData)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(theme.accent)
            }

            Text("Sends anonymous product usage counters to help improve BYOK Chat. Messages, prompts, and file names are never collected.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .onChange(of: preferences.shareUsageData) { _, enabled in
          Task { await MacAppAnalytics.setEnabled(enabled) }
        }
      }
    }
    .padding(.top, 8)
    .padding(.bottom, 4)
  }
}

private struct MacNotificationsConfigSheet: View {
  @Bindable var preferences: MacPreferencesModel

  @Environment(\.dismiss) private var dismiss
  @Environment(\.macAppTheme) private var theme

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Notifications")
        .font(.headline)
        .foregroundStyle(theme.textPrimary)

      MacSettingsCard {
        VStack(alignment: .leading, spacing: 10) {
          toggleRow("Response ready", isOn: $preferences.notifyOnTurnCompleted)
          MacSettingsDivider()
          toggleRow("Tool approval or input needed", isOn: $preferences.notifyOnActionRequired)
          MacSettingsDivider()
          toggleRow("Response failed", isOn: $preferences.notifyOnTurnFailed)
          MacSettingsDivider()
          toggleRow("Play sound", isOn: $preferences.notificationSoundEnabled)
        }
      }

      HStack {
        Spacer()
        Button("Done") {
          dismiss()
        }
        .keyboardShortcut(.defaultAction)
        .buttonStyle(MacSettingsButtonStyle())
      }
    }
    .padding(18)
    .frame(width: 360)
    .background(theme.canvas)
  }

  private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
    HStack {
      Text(title)
        .foregroundStyle(theme.textPrimary)
      Spacer()
      Toggle(title, isOn: isOn)
        .labelsHidden()
        .toggleStyle(.switch)
        .tint(theme.accent)
    }
  }
}

private struct MacIOSAppPromoCard: View {
  @Environment(\.macAppTheme) private var theme

  var body: some View {
    MacSettingsCard {
      HStack(alignment: .center, spacing: 16) {
        VStack(alignment: .leading, spacing: 0) {
          Text("BYOK Chat for iPhone")
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(theme.textPrimary)

          Text("Chat with any AI provider anywhere.")
            .font(.system(size: 12.5))
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)

          Button("View on App Store") {
            NSWorkspace.shared.open(MacPurchaseStore.appStoreURL)
          }
          .buttonStyle(MacActionButtonStyle(.primary))
          .padding(.top, 10)
        }

        Spacer(minLength: 8)

        if let qrImage = MacQRCodeGenerator.appStoreQRImage {
          Image(nsImage: qrImage)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: 72, height: 72)
            .padding(7)
            .background(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white)
            )
            .overlay {
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.75)
            }
            .help("Scan with your iPhone to view BYOK Chat on the App Store")
            .accessibilityLabel("QR code for BYOK Chat on the App Store")
        }
      }
      .padding(2)
    }
  }
}

@MainActor
enum MacQRCodeGenerator {
  private static let context = CIContext()

  static let appStoreQRImage: NSImage? = image(
    for: MacPurchaseStore.appStoreURL.absoluteString
  )

  static func image(for content: String, correctionLevel: String = "M") -> NSImage? {
    guard !content.isEmpty else { return nil }
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(content.utf8)
    filter.correctionLevel = correctionLevel

    guard let outputImage = filter.outputImage,
      !outputImage.extent.isEmpty,
      let cgImage = context.createCGImage(outputImage, from: outputImage.extent)
    else {
      return nil
    }

    return NSImage(
      cgImage: cgImage,
      size: NSSize(width: cgImage.width, height: cgImage.height)
    )
  }
}

private struct MacAISettingsView: View {
  @Bindable var preferences: MacPreferencesModel
  let chats: MacChatSessionModel?
  let memory: MacMemoryModel?
  let purchaseManager: PurchaseManager

  @Environment(\.macAppTheme) private var theme
  @Environment(MacSettingsRouter.self) private var settingsRouter
  @State private var activeSheet: MacAISettingsSheet?

  private var promptsSummaryText: String {
    let hasDefault = preferences.hasDefaultSystemPrompt
    let savedCount = preferences.globalPromptPresets.count
    let savedLabel = savedCount == 1 ? "1 saved prompt" : "\(savedCount) saved prompts"
    switch (hasDefault, savedCount) {
    case (true, let count) where count > 0:
      return "Default set · \(savedLabel)"
    case (true, _):
      return "Default set"
    case (false, let count) where count > 0:
      return savedLabel
    default:
      return "No default or saved prompts"
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      MacSettingsCard("Prompts") {
        HStack(alignment: .center, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            Text("Default System Prompt & Reusable Prompts")
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(theme.textPrimary)
            Text(promptsSummaryText)
              .font(.system(size: 11.5))
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          Spacer(minLength: 8)

          Button("Manage…") {
            activeSheet = .prompts
          }
          .buttonStyle(MacSettingsButtonStyle())
        }
      }

      if BYOKFeatureFlags.memory {
        MacMemorySettingsCard(
          memory: memory,
          purchaseManager: purchaseManager,
          onManageMemories: {
            guard memory != nil else { return }
            activeSheet = .memories
          }
        )
      }

      MacSettingsCard("Web Access") {
        VStack(alignment: .leading, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text("Web Search")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Toggle("Web Search", isOn: $preferences.webSearchEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(theme.accent)
            }
            Text("Let supported models search the web when needed across all chats. Provider search fees may apply.")
              .font(.system(size: 11.5))
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          MacSettingsDivider()

          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text("Web Fetch")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Toggle("Web Fetch", isOn: $preferences.webFetchEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(theme.accent)
            }
            Text("Allow tool-capable models to read public webpages you link or reference across all chats. Runs locally with no search fee.")
              .font(.system(size: 11.5))
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }

      if BYOKFeatureFlags.memory {
        HStack(alignment: .top, spacing: 6) {
          Image(systemName: "info.circle")
            .font(.system(size: 11.5))
            .foregroundStyle(theme.textSecondary)
            .padding(.top, 1)
          Text(
            "Saved memories are stored locally and sent to whichever provider you chat with while enabled. Always disabled in Temporary Quick Chat and Starter Preview."
          )
          .font(.system(size: 11.5))
          .foregroundStyle(theme.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
      }
    }
    .padding(.top, 8)
    .padding(.bottom, 4)
    .onAppear {
      consumePendingSheet()
    }
    .onChange(of: settingsRouter.requestID) { _, _ in
      consumePendingSheet()
    }
    .sheet(item: $activeSheet) { sheet in
      switch sheet {
      case .prompts:
        MacPromptsManagementSheet(preferences: preferences, chats: chats)
      case .memories:
        if let memory {
          MacManageMemoriesSheet(memory: memory)
        }
      }
    }
  }

  private func consumePendingSheet() {
    if let requested = settingsRouter.consumeRequestedAISheet() {
      if requested == .memories, memory == nil {
        return
      }
      activeSheet = requested
    }
  }
}

private struct MacPromptsManagementSheet: View {
  let preferences: MacPreferencesModel
  let chats: MacChatSessionModel?

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("Prompts")
          .font(.headline)
          .foregroundStyle(theme.textPrimary)
        Spacer()
      }
      .padding(16)

      MacSettingsDivider()

      ScrollView {
        MacPromptsSettingsView(
          preferences: preferences,
          chats: chats
        )
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
      }
      .scrollContentBackground(.hidden)
      .frame(minHeight: 320, maxHeight: 460)

      MacSettingsDivider()

      HStack {
        Spacer()
        Button("Done") { dismiss() }
          .keyboardShortcut(.cancelAction)
          .buttonStyle(.borderedProminent)
      }
      .padding(16)
    }
    .frame(width: 520)
    .background(theme.canvas)
    .foregroundStyle(theme.textPrimary)
    .tint(theme.accent)
  }
}

private struct MacPromptsSettingsView: View {
  @Bindable var preferences: MacPreferencesModel
  let chats: MacChatSessionModel?

  @Environment(\.macAppTheme) private var theme
  @State private var promptDraft: String
  @State private var lastSyncedPrompt: String
  @State private var confirmClearPrompt = false
  @State private var showSavedBadge = false
  @State private var savedBadgeTask: Task<Void, Never>?
  @FocusState private var isPromptFocused: Bool

  @State private var showingNewPromptSheet = false
  @State private var promptToEdit: ProjectPromptPreset?
  @State private var promptToDelete: ProjectPromptPreset?

  init(
    preferences: MacPreferencesModel,
    chats: MacChatSessionModel?
  ) {
    self.preferences = preferences
    self.chats = chats
    let initial = MacPreferencesModel.normalizedSystemPrompt(preferences.defaultSystemPrompt)
    _promptDraft = State(initialValue: initial)
    _lastSyncedPrompt = State(initialValue: initial)
  }

  private var trimmedPrompt: String {
    MacPreferencesModel.normalizedSystemPrompt(promptDraft)
  }

  private var promptLengthSummary: String {
    GlobalPromptPresetPolicy.lengthSummary(for: trimmedPrompt)
  }

  private var atPromptLimit: Bool {
    preferences.globalPromptPresets.count >= GlobalPromptPresetPolicy.maxCount
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      defaultSystemPromptCard
      reusablePromptsCard
    }
    .padding(.top, 8)
    .padding(.bottom, 4)
    .sheet(isPresented: $showingNewPromptSheet) {
      let existingNames = Set(
        preferences.globalPromptPresets.map {
          $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
      )
      MacGlobalPromptEditorSheet(
        existing: nil,
        existingNames: existingNames,
        atLimit: atPromptLimit
      ) { preset in
        preferences.upsertGlobalPromptPreset(preset)
      }
    }
    .sheet(item: $promptToEdit) { preset in
      let otherNames = Set(
        preferences.globalPromptPresets
          .filter { $0.id != preset.id }
          .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
      )
      MacGlobalPromptEditorSheet(
        existing: preset,
        existingNames: otherNames
      ) { updated in
        preferences.upsertGlobalPromptPreset(updated)
      }
    }
    .confirmationDialog(
      "Clear default system prompt?",
      isPresented: $confirmClearPrompt,
      titleVisibility: .visible
    ) {
      Button("Clear", role: .destructive) {
        isPromptFocused = false
        promptDraft = ""
        commitPromptIfNeeded()
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("New conversations will start without a default system prompt.")
    }
    .confirmationDialog(
      promptToDelete.map { "Delete \"\($0.name)\"?" } ?? "Delete prompt?",
      isPresented: Binding(
        get: { promptToDelete != nil },
        set: { if !$0 { promptToDelete = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Delete Prompt", role: .destructive) {
        guard let target = promptToDelete else { return }
        promptToDelete = nil
        preferences.deleteGlobalPromptPreset(target.id)
      }
      Button("Cancel", role: .cancel) { promptToDelete = nil }
    } message: {
      Text("This removes the reusable prompt from Settings and all chat prompt pickers.")
    }
    .task(id: promptDraft) {
      try? await Task.sleep(for: .milliseconds(350))
      guard !Task.isCancelled else { return }
      commitPromptIfNeeded()
    }
    .onChange(of: isPromptFocused) { _, focused in
      if !focused {
        promptDraft = trimmedPrompt
        commitPromptIfNeeded()
      }
    }
    .onChange(of: preferences.defaultSystemPrompt) { _, updated in
      let normalized = MacPreferencesModel.normalizedSystemPrompt(updated)
      guard normalized != lastSyncedPrompt else { return }
      lastSyncedPrompt = normalized
      promptDraft = normalized
    }
    .onDisappear {
      savedBadgeTask?.cancel()
      commitPromptIfNeeded(showConfirmation: false)
    }
  }

  private var defaultSystemPromptCard: some View {
    MacSettingsCard {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          Text("Default system prompt")
            .foregroundStyle(theme.textPrimary)

          Spacer(minLength: 8)

          if showSavedBadge {
            HStack(spacing: 3) {
              Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .semibold))
              Text("Saved")
            }
            .font(.caption)
            .foregroundStyle(theme.textMuted)
            .transition(.opacity)
          }

          if !trimmedPrompt.isEmpty {
            Text(promptLengthSummary)
              .font(.caption)
              .monospacedDigit()
              .foregroundStyle(theme.textMuted)

            Button("Clear") {
              if trimmedPrompt.count > 40 {
                confirmClearPrompt = true
              } else {
                isPromptFocused = false
                promptDraft = ""
                commitPromptIfNeeded()
              }
            }
            .buttonStyle(MacSettingsButtonStyle())
          }
        }
        .animation(.easeOut(duration: 0.16), value: showSavedBadge)

        ZStack(alignment: .topLeading) {
          TextEditor(text: $promptDraft)
            .font(.system(size: 13))
            .lineSpacing(3)
            .foregroundStyle(theme.textPrimary)
            .scrollContentBackground(.hidden)
            .focused($isPromptFocused)
            .frame(height: 120)
            .padding(.horizontal, 5)
            .padding(.vertical, 8)
            .accessibilityLabel("Default System Prompt")

          if promptDraft.isEmpty {
            Text("e.g. Be concise, direct, and explain trade-offs clearly.")
              .font(.system(size: 13))
              .lineSpacing(3)
              .foregroundStyle(theme.textMuted)
              .padding(.top, 8)
              .padding(.leading, 10)
              .allowsHitTesting(false)
              .accessibilityHidden(true)
          }
        }
        .background(
          theme.canvas,
          in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(
              isPromptFocused ? theme.accent.opacity(0.65) : theme.border.opacity(0.6),
              lineWidth: isPromptFocused ? 1.5 : 1
            )
            .animation(.easeOut(duration: 0.14), value: isPromptFocused)
        }

        Text("Copied into new conversations unless a project defines its own instructions. Existing conversations with messages are unchanged.")
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private var reusablePromptsCard: some View {
    MacSettingsCard {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          HStack(spacing: 6) {
            Text("Reusable prompts")
              .foregroundStyle(theme.textPrimary)

            if !preferences.globalPromptPresets.isEmpty {
              Text("\(preferences.globalPromptPresets.count)")
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.codeSurface, in: Capsule())
            }
          }

          Spacer(minLength: 8)

          Button {
            showingNewPromptSheet = true
          } label: {
            Label("Add Prompt", systemImage: "plus")
          }
          .buttonStyle(MacSettingsButtonStyle())
          .disabled(atPromptLimit)
        }

        Text("Available in every chat and Quick Chat alongside project prompts.")
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
          .fixedSize(horizontal: false, vertical: true)

        MacSettingsDivider()

        if preferences.globalPromptPresets.isEmpty {
          HStack(spacing: 10) {
            Image(systemName: "text.badge.plus")
              .font(.system(size: 15, weight: .medium))
              .foregroundStyle(theme.textMuted)
              .frame(width: 24)

            Text("No global prompts yet. Save prompts you reuse across conversations.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(.vertical, 6)
        } else {
          VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(preferences.globalPromptPresets.enumerated()), id: \.element.id) { index, preset in
              if index > 0 {
                MacSettingsDivider()
              }
              MacGlobalPromptRow(
                preset: preset,
                edit: { promptToEdit = preset },
                delete: { promptToDelete = preset }
              )
            }
          }
        }

        if atPromptLimit {
          Text("Maximum of \(GlobalPromptPresetPolicy.maxCount) global prompts reached.")
            .font(.caption)
            .foregroundStyle(theme.textMuted)
        }
      }
    }
  }

  private func commitPromptIfNeeded(showConfirmation: Bool = true) {
    let normalized = trimmedPrompt
    let previous = MacPreferencesModel.normalizedSystemPrompt(preferences.defaultSystemPrompt)
    lastSyncedPrompt = normalized
    let didChange = preferences.defaultSystemPrompt != normalized || previous != normalized
    if preferences.defaultSystemPrompt != normalized {
      preferences.defaultSystemPrompt = normalized
    }
    if previous != normalized {
      Task {
        await chats?.syncDefaultSystemPrompt(from: previous, to: normalized)
      }
    }
    if didChange && showConfirmation {
      savedBadgeTask?.cancel()
      showSavedBadge = true
      savedBadgeTask = Task {
        try? await Task.sleep(for: .seconds(1.8))
        guard !Task.isCancelled else { return }
        showSavedBadge = false
      }
    }
  }
}

private struct MacGlobalPromptRow: View {
  let preset: ProjectPromptPreset
  let edit: () -> Void
  let delete: () -> Void

  @Environment(\.macAppTheme) private var theme

  var body: some View {
    HStack(alignment: .center, spacing: 10) {
      Button(action: edit) {
        VStack(alignment: .leading, spacing: 3) {
          Text(preset.name)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(theme.textPrimary)
            .lineLimit(1)

          Text(preset.prompt)
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      HStack(spacing: 6) {
        Button("Edit", action: edit)
          .buttonStyle(MacSettingsButtonStyle())

        Button(action: delete) {
          Image(systemName: "trash")
            .font(.system(size: 11, weight: .medium))
        }
        .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
        .help("Delete prompt")
        .accessibilityLabel("Delete \(preset.name)")
      }
    }
    .padding(.vertical, 2)
  }
}

private struct MacGlobalPromptEditorSheet: View {
  let existing: ProjectPromptPreset?
  let existingNames: Set<String>
  let atLimit: Bool
  let save: (ProjectPromptPreset) -> String?

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @FocusState private var focusedField: Field?
  @State private var name: String
  @State private var prompt: String
  @State private var saveError: String?

  private enum Field {
    case name
    case prompt
  }

  init(
    existing: ProjectPromptPreset?,
    existingNames: Set<String>,
    atLimit: Bool = false,
    save: @escaping (ProjectPromptPreset) -> String?
  ) {
    self.existing = existing
    self.existingNames = existingNames
    self.atLimit = atLimit
    self.save = save
    _name = State(initialValue: existing?.name ?? "")
    _prompt = State(initialValue: existing?.prompt ?? "")
  }

  private var trimmedName: String {
    name.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var trimmedPrompt: String {
    prompt.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var nameError: String? {
    if atLimit {
      return GlobalPromptPresetError.tooManyPresets.localizedDescription
    }
    guard !trimmedName.isEmpty else { return nil }
    if trimmedName.count > GlobalPromptPresetPolicy.maxNameLength {
      return GlobalPromptPresetError.nameTooLong.localizedDescription
    }
    if existingNames.contains(trimmedName.lowercased()) {
      return GlobalPromptPresetError.duplicateName.localizedDescription
    }
    return nil
  }

  private var canSave: Bool {
    !atLimit
      && !trimmedName.isEmpty
      && !trimmedPrompt.isEmpty
      && nameError == nil
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Text(existing == nil ? "New Global Prompt" : "Edit Global Prompt")
          .font(.headline)
          .foregroundStyle(theme.textPrimary)

        Spacer()

        Button("Cancel") {
          dismiss()
        }
        .buttonStyle(MacSettingsButtonStyle())
        .keyboardShortcut(.cancelAction)

        Button("Save") {
          saveValue()
        }
        .buttonStyle(MacActionButtonStyle(.primary, size: .small))
        .disabled(!canSave)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(theme.surface)

      MacSettingsDivider()

      VStack(alignment: .leading, spacing: 12) {
        if let saveError {
          HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
              .font(.caption.weight(.semibold))
              .foregroundStyle(theme.destructive)
            Text(saveError)
              .font(.caption)
              .foregroundStyle(theme.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
          }
          .padding(8)
          .background(
            theme.destructive.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
          )
        }

        VStack(alignment: .leading, spacing: 5) {
          Text("Name")
            .font(.caption.weight(.medium))
            .foregroundStyle(theme.textSecondary)

          TextField("e.g. Summarize key points", text: $name)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(theme.textPrimary)
            .focused($focusedField, equals: .name)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
              theme.surface,
              in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                  focusedField == .name ? theme.accent.opacity(0.65) : theme.border.opacity(0.6),
                  lineWidth: focusedField == .name ? 1.5 : 1
                )
            }

          if let nameError {
            Text(nameError)
              .font(.caption)
              .foregroundStyle(theme.destructive)
          }
        }

        VStack(alignment: .leading, spacing: 5) {
          HStack {
            Text("Prompt")
              .font(.caption.weight(.medium))
              .foregroundStyle(theme.textSecondary)
            Spacer()
            if !trimmedPrompt.isEmpty {
              Text(trimmedPrompt.count == 1 ? "1 char" : "\(trimmedPrompt.count) chars")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(theme.textMuted)
            }
          }

          ZStack(alignment: .topLeading) {
            TextEditor(text: $prompt)
              .font(.system(size: 13))
              .lineSpacing(3)
              .foregroundStyle(theme.textPrimary)
              .scrollContentBackground(.hidden)
              .focused($focusedField, equals: .prompt)
              .frame(height: 170)
              .padding(.horizontal, 5)
              .padding(.vertical, 8)
              .accessibilityLabel("Prompt Text")

            if prompt.isEmpty {
              Text("Write a reusable prompt to insert into chats…")
                .font(.system(size: 13))
                .lineSpacing(3)
                .foregroundStyle(theme.textMuted)
                .padding(.top, 8)
                .padding(.leading, 10)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
          }
          .background(
            theme.surface,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
          )
          .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .strokeBorder(
                focusedField == .prompt ? theme.accent.opacity(0.65) : theme.border.opacity(0.6),
                lineWidth: focusedField == .prompt ? 1.5 : 1
              )
          }
        }
      }
      .padding(16)
    }
    .frame(width: 440)
    .background(theme.canvas)
    .foregroundStyle(theme.textPrimary)
    .tint(theme.accent)
    .onAppear {
      focusedField = .name
    }
  }

  private func saveValue() {
    guard canSave else { return }
    let value = ProjectPromptPreset(
      id: existing?.id ?? UUID().uuidString.lowercased(),
      name: trimmedName,
      prompt: trimmedPrompt
    )
    if let error = save(value) {
      saveError = error
    } else {
      dismiss()
    }
  }
}

private struct MacDataSettingsView: View {
  let model: MacAppModel
  let maxHeight: CGFloat
  let measuredHeight: CGFloat?
  let onHeightChange: (CGFloat) -> Void

  @Environment(\.macAppTheme) private var theme

  var body: some View {
    if let data = model.dataManagement {
      MacDataManagementView(
        app: model,
        data: data,
        maxHeight: maxHeight,
        measuredHeight: measuredHeight,
        onHeightChange: onHeightChange
      )
    } else {
      ContentUnavailableView(
        "Data Management Unavailable",
        systemImage: "externaldrive.badge.exclamationmark",
        description: Text("Finish app startup before importing, exporting, or resetting data.")
      )
      .foregroundStyle(theme.textPrimary)
      .frame(maxWidth: .infinity, minHeight: 240)
    }
  }
}

private struct MacAboutSettingsView: View {
  @Environment(\.macAppTheme) private var theme

  private var appVersionSummary: String {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
    return "\(version) (\(build))"
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      MacSettingsCard {
        HStack {
          Text("Version")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Text(appVersionSummary)
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.textSecondary)
        }
      }

      MacSettingsCard {
        HStack {
          Text("Rate BYOK Chat")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("Write a Review") {
            NSWorkspace.shared.open(MacPurchaseStore.writeReviewURL)
          }
          .buttonStyle(MacSettingsButtonStyle())
        }

        MacSettingsDivider()

        HStack {
          Text("Website")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("byok.pro") {
            NSWorkspace.shared.open(MacPurchaseStore.websiteURL)
          }
          .buttonStyle(MacSettingsButtonStyle())
        }

        MacSettingsDivider()

        HStack {
          Text("Contact and feedback")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("Contact Us") {
            NSWorkspace.shared.open(MacPurchaseStore.contactURL)
          }
          .buttonStyle(MacSettingsButtonStyle())
        }

        MacSettingsDivider()

        HStack {
          Text("Privacy Policy")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("View Policy") {
            NSWorkspace.shared.open(MacPurchaseStore.privacyURL)
          }
          .buttonStyle(MacSettingsButtonStyle())
        }

        MacSettingsDivider()

        HStack {
          Text("Terms of Use")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("View Terms") {
            NSWorkspace.shared.open(MacPurchaseStore.termsURL)
          }
          .buttonStyle(MacSettingsButtonStyle())
        }
      }
    }
    .padding(.top, 8)
    .padding(.bottom, 4)
  }
}

@MainActor
private final class MacShortcutEventMonitor {
  private var monitor: Any?

  func start(handler: @escaping @MainActor (UInt16, MacHotkeyModifiers) -> Bool) {
    stop()
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
      let keyCode = event.keyCode
      let modifiers = MacHotkeyModifiers(eventFlags: event.modifierFlags)
      let consumed = MainActor.assumeIsolated {
        handler(keyCode, modifiers)
      }
      return consumed ? nil : event
    }
  }

  func stop() {
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
  }
}

private struct MacQuickChatShortcutRecorder: View {
  @Binding var shortcut: MacQuickChatShortcut?

  @Environment(\.macAppTheme) private var theme
  @State private var isRecording = false
  @State private var validationHint: String?
  @State private var eventMonitor = MacShortcutEventMonitor()

  private var labelText: String {
    if isRecording {
      return validationHint ?? "Press shortcut…"
    }
    return shortcut?.displayString ?? "Off"
  }

  var body: some View {
    Button {
      if isRecording {
        stopRecording()
      } else {
        startRecording()
      }
    } label: {
      Text(labelText)
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(
          isRecording
            ? theme.accent
            : (shortcut == nil ? theme.textMuted : theme.textPrimary)
        )
        .padding(.horizontal, 10)
        .frame(minWidth: 96, minHeight: 26)
        .background(
          isRecording ? theme.accentSoft : theme.codeSurface,
          in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .strokeBorder(
              isRecording ? theme.accent : theme.border.opacity(0.7),
              lineWidth: isRecording ? 1.5 : 1
            )
        }
    }
    .buttonStyle(.plain)
    .help(
      isRecording
        ? "Press a key combination with Command, Option, or Control. Press Escape to cancel."
        : "Click to record a global Quick Chat shortcut"
    )
    .accessibilityLabel("Global Quick Chat shortcut")
    .accessibilityValue(shortcut?.displayString ?? "Off")
    .onDisappear {
      stopRecording()
    }
  }

  private func startRecording() {
    stopRecording()
    isRecording = true
    validationHint = nil

    eventMonitor.start { keyCode, modifiers in
      handleKeyDown(keyCode: keyCode, modifiers: modifiers)
    }
  }

  private func stopRecording() {
    eventMonitor.stop()
    isRecording = false
    validationHint = nil
  }

  private func handleKeyDown(keyCode: UInt16, modifiers: MacHotkeyModifiers) -> Bool {
    // Escape cancels recording without changing the stored shortcut.
    if keyCode == 53 {
      stopRecording()
      return true
    }

    // Bare Delete/Backspace clears the shortcut.
    if (keyCode == 51 || keyCode == 117) && modifiers.isEmpty {
      shortcut = nil
      stopRecording()
      return true
    }

    guard MacQuickChatShortcut.isValid(keyCode: keyCode, modifiers: modifiers) else {
      validationHint = "Add ⌘, ⌥, or ⌃"
      return true
    }

    shortcut = MacQuickChatShortcut(keyCode: keyCode, modifiers: modifiers)
    stopRecording()
    return true
  }
}
