import AppFoundation
import BYOKchatProviderCore
import SwiftUI

/// Inset-grouped provider list: one row per account. Active accounts appear
/// first with the default account pinned at the top; disabled accounts are
/// grouped into a separate section when present.
struct ProvidersView: View {
  @Bindable var model: ProviderManagementModel
  /// Non-nil means this screen was opened to repair/setup a chat rather than
  /// as the persistent Settings manager; completing setup returns to the chat.
  let onConnectionReady: (() -> Void)?
  /// Set when providers is a top-level sidebar destination. Other call sites
  /// present this view inside a navigation stack and keep the system back or
  /// sheet dismissal path instead.
  let openSidebar: (() -> Void)?

  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(AppModel.self) private var appModel: AppModel?
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var showAddConnection = false
  @State private var selectedInitialKind: ProviderKind?
  @State private var showProUpsell = false
  @State private var showPaywall = false
  @State private var showSupportedProviders = false
  @State private var didHandleInitialSetup = false
  @State private var isVisible = false
  @State private var hasLoaded = false
  @State private var pendingDelete: ProviderAccount?

  init(
    model: ProviderManagementModel,
    openSidebar: (() -> Void)? = nil,
    onConnectionReady: (() -> Void)? = nil
  ) {
    self.model = model
    self.openSidebar = openSidebar
    self.onConnectionReady = onConnectionReady
  }

  var body: some View {
    Group {
      if model.accounts.isEmpty {
        if model.isBusy || (!hasLoaded && model.definitions.isEmpty) {
          ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel("Loading AI providers")
        } else {
          emptyState
        }
      } else {
        managerList
      }
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("AI Providers")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if let openSidebar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Open Sidebar", systemImage: "text.alignleft", action: openSidebar)
            .labelStyle(.iconOnly)
            .accessibilityLabel("Open sidebar")
        }
      } else if onConnectionReady != nil {
        ToolbarItem(placement: .cancellationAction) {
          Button("Done") { dismiss() }
        }
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button("Add Connection", systemImage: "plus") {
          addConnection()
        }
        .disabled(model.isBusy)
      }
    }
    .task {
      if model.definitions.isEmpty {
        await model.load()
      }
      hasLoaded = true
      // Automatic setup is for an initially empty list, not deleting the last
      // account while an existing connection editor is being popped.
      if !model.accounts.isEmpty { didHandleInitialSetup = true }
      autoPresentSetupIfNeeded()
    }
    .onChange(of: model.accounts.count) { _, _ in
      autoPresentSetupIfNeeded()
    }
    .sheet(isPresented: $showAddConnection, onDismiss: { selectedInitialKind = nil }) {
      NavigationStack {
        ConnectionEditorView(
          model: model,
          initialKind: selectedInitialKind,
          onFinished: finishConnectionSetup
        )
      }
      .presentationDragIndicator(.visible)
    }
    .sheet(isPresented: $showProUpsell) {
      BYOKProUpsellFlow(feature: .providerAccounts)
    }
    .sheet(isPresented: $showPaywall) {
      ProPaywallView(
        purchases: purchaseManager,
        configuration: BYOKPurchaseStore.paywallConfiguration,
        initialSelectedProductID: BYOKPurchaseStore.yearlyProductID
      )
      .environment(purchaseManager)
      .presentationDragIndicator(.visible)
    }
    .navigationDestination(isPresented: $showSupportedProviders) {
      SupportedProvidersCatalogView(
        model: model,
        onFinished: finishConnectionSetup
      )
    }
    .onAppear { isVisible = true }
    .onDisappear { isVisible = false }
    .alert(
      "Connection Error",
      isPresented: Binding(
        get: { isVisible && !showAddConnection && model.errorMessage != nil },
        set: { if !$0 { model.errorMessage = nil } }
      )
    ) {
      Button("OK") { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage ?? "Unknown error")
    }
    .confirmationDialog(
      deleteConfirmationTitle,
      isPresented: Binding(
        get: { pendingDelete != nil },
        set: { if !$0 { pendingDelete = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Delete Connection", role: .destructive) {
        guard let account = pendingDelete else { return }
        pendingDelete = nil
        Task { @MainActor in
          await model.deleteAccount(account.id)
        }
      }
      Button("Cancel", role: .cancel) { pendingDelete = nil }
    } message: {
      Text(
        "This removes the saved connection settings and API key from Keychain. Your existing chats will not be deleted."
      )
    }
  }

  private var enabledAccounts: [ProviderAccount] {
    model.accounts.filter(\.isEnabled)
  }

  private var disabledAccounts: [ProviderAccount] {
    model.accounts.filter { !$0.isEnabled }
  }

  private var deleteConfirmationTitle: String {
    guard let account = pendingDelete else { return "Delete this connection?" }
    return "Delete \"\(ProviderRow.displayTitle(for: account, in: model))\"?"
  }

  private var showsFreeLimitSection: Bool {
    !BYOKProAccess.canCreateProviderAccount(
      currentCount: model.accounts.count,
      hasPro: purchaseManager.hasPro
    )
  }

  private var freeLimitSection: some View {
    Section {
      VStack(alignment: .leading, spacing: 12) {
        Text(
          "Free includes 1 connection. Upgrade to BYOK Pro to add unlimited cloud, local, and custom providers."
        )
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
        .fixedSize(horizontal: false, vertical: true)

        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) {
            upgradeButton
            browseSupportedProvidersButton
          }
          VStack(alignment: .leading, spacing: 8) {
            upgradeButton
            browseSupportedProvidersButton
          }
        }
      }
      .padding(.vertical, 4)
    }
    .listRowBackground(theme.surfaceColor)
  }

  private var upgradeButton: some View {
    Button("Upgrade") {
      appModel?.reviewPrompt.recordPaywallShown()
      BYOKAppAnalytics.track(.upgradeRequested, dimension: .init(feature: .providerAccounts))
      showPaywall = true
    }
    .buttonStyle(.borderedProminent)
    .tint(theme.accentColor)
    .controlSize(.small)
  }

  private var browseSupportedProvidersButton: some View {
    Button("Supported Providers") {
      showSupportedProviders = true
    }
    .buttonStyle(.bordered)
    .tint(theme.accentColor)
    .controlSize(.small)
  }

  private var managerList: some View {
    List {
      if showsFreeLimitSection {
        freeLimitSection
      }

      if !enabledAccounts.isEmpty {
        Section {
          ForEach(enabledAccounts) { account in
            connectionLink(account)
          }
          .listRowSeparatorTint(theme.borderColor)
        } header: {
          if !disabledAccounts.isEmpty || showsFreeLimitSection {
            Text("Active")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        } footer: {
          if enabledAccounts.count > 1 {
            Text(
              "The default connection is used for new chats. Swipe right on a connection to make it the default."
            )
            .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        .listRowBackground(theme.surfaceColor)
      }

      if !disabledAccounts.isEmpty {
        Section {
          ForEach(disabledAccounts) { account in
            connectionLink(account)
          }
          .listRowSeparatorTint(theme.borderColor)
        } header: {
          Text("Disabled")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .disabled(model.isBusy)
    .refreshable { await model.load() }
  }

  @ViewBuilder
  private func connectionLink(_ account: ProviderAccount) -> some View {
    let canMakeDefault =
      model.accounts.count > 1
      && !model.isDefaultAccount(account.id)
      && model.isReady(account)
    let canRefreshModels =
      account.isEnabled
      && model.isReady(account)
      && (model.provider(for: account.providerID)?.modelsPath ?? account.definition.modelsPath)
        != nil
    NavigationLink {
      ConnectionEditorView(
        model: model,
        existing: account,
        onFinished: onConnectionReady == nil ? nil : { finishEditSetup(accountID: account.id) }
      )
    } label: {
      ProviderRow(
        model: model,
        account: account,
        showsDefaultBadge: model.accounts.count > 1 && model.isDefaultAccount(account.id)
      )
    }
    .accessibilityHint("Edit connection.")
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      Button("Delete", systemImage: "trash", role: .destructive) {
        pendingDelete = account
      }
      if canMakeDefault {
        Button("Default", systemImage: "star.fill") {
          Task { @MainActor in
            _ = await model.setDefaultAccount(account.id)
          }
        }
        .tint(theme.accentColor)
      }
    }
    .contextMenu {
      if canMakeDefault {
        Button("Set as Default", systemImage: "star") {
          Task { @MainActor in
            _ = await model.setDefaultAccount(account.id)
          }
        }
      }
      if canRefreshModels {
        Button("Refresh Models", systemImage: "arrow.clockwise") {
          Task { @MainActor in
            _ = await model.refreshModelsResult(accountID: account.id)
          }
        }
      }
      Button(
        account.isEnabled ? "Disable" : "Enable",
        systemImage: account.isEnabled ? "pause.circle" : "play.circle"
      ) {
        let nextEnabled = !account.isEnabled
        Task { @MainActor in
          _ = await model.setAccountEnabled(nextEnabled, accountID: account.id)
        }
      }
      Divider()
      Button("Delete Connection", systemImage: "trash", role: .destructive) {
        pendingDelete = account
      }
    }
  }

  private var emptyState: some View {
    ScrollView {
      VStack(spacing: 20) {
        VStack(spacing: 10) {
          Image(systemName: "key.horizontal")
            .font(.system(size: 32, weight: .medium))
            .foregroundStyle(theme.accentColor)
          Text("Connect your AI")
            .font(.title2.weight(.semibold))
          Text(
            "Bring your own API key from any cloud provider, or connect a local server like Ollama or LM Studio."
          )
          .font(.subheadline)
          .foregroundStyle(theme.secondaryForegroundColor)
          .multilineTextAlignment(.center)
          .frame(maxWidth: 420)
        }
        .padding(.top, 20)

        VStack(alignment: .leading, spacing: 10) {
          Text("FREE TO START")
            .font(.caption.weight(.semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
            .padding(.horizontal, 4)

          ForEach(StarterProviderGuide.freeToStart) { guide in
            Button {
              addConnection(initialKind: guide.kind)
            } label: {
              HStack(spacing: 12) {
                ConnectionProviderMark(kind: guide.kind, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                  HStack(spacing: 6) {
                    Text(guide.kind.displayName)
                      .font(.subheadline.weight(.semibold))
                      .foregroundStyle(theme.primaryForegroundColor)
                    Text(guide.badge)
                      .font(.caption2.weight(.semibold))
                      .foregroundStyle(theme.accentColor)
                      .padding(.horizontal, 6)
                      .padding(.vertical, 2)
                      .background(theme.accentColor.opacity(0.12), in: Capsule())
                  }
                  Text(guide.summary)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryForegroundColor)
                    .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(theme.secondaryForegroundColor.opacity(0.7))
              }
              .padding(12)
              .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
              .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                  .strokeBorder(theme.borderColor, lineWidth: 0.75)
              )
            }
            .buttonStyle(.plain)
          }
        }
        .frame(maxWidth: 480)

        VStack(spacing: 10) {
          Button {
            addConnection()
          } label: {
            Label("Choose From All Providers", systemImage: "plus.circle.fill")
              .font(.subheadline.weight(.semibold))
              .frame(maxWidth: 320)
              .padding(.vertical, 6)
          }
          .buttonStyle(.borderedProminent)
          .tint(theme.accentColor)

          Button("Browse Supported Providers") {
            showSupportedProviders = true
          }
          .font(.subheadline)
          .tint(theme.accentColor)
        }
        .padding(.bottom, 24)
      }
      .padding(.horizontal, 20)
      .frame(maxWidth: .infinity)
    }
  }

  private func autoPresentSetupIfNeeded() {
    guard onConnectionReady != nil,
      model.accounts.isEmpty,
      !didHandleInitialSetup,
      !showAddConnection
    else { return }
    didHandleInitialSetup = true
  }

  private func finishEditSetup(accountID: ProviderAccountID) {
    guard onConnectionReady != nil else { return }
    if let updated = model.accounts.first(where: { $0.id == accountID }),
      model.isReady(updated)
    {
      finishConnectionSetup()
    }
  }

  private func finishConnectionSetup() {
    guard let onConnectionReady else { return }
    showAddConnection = false
    onConnectionReady()
    Task { @MainActor in
      await Task.yield()
      dismiss()
    }
  }

  private func addConnection(initialKind: ProviderKind? = nil) {
    if BYOKProAccess.canCreateProviderAccount(
      currentCount: model.accounts.count,
      hasPro: purchaseManager.hasPro
    ) {
      if let initialKind {
        BYOKAppAnalytics.track(.providerSetupStarted, dimension: .init(providerKind: initialKind))
      }
      selectedInitialKind = initialKind
      showAddConnection = true
    } else {
      showProUpsell = true
    }
  }
}

/// One row per account: logo, provider-derived label, default model or the
/// reason it is not ready, status dot, and optional default badge.
private struct ProviderRow: View {
  let model: ProviderManagementModel
  let account: ProviderAccount
  let showsDefaultBadge: Bool

  @Environment(\.appFoundationTheme) private var theme

  private var provider: ProviderDefinition? {
    model.provider(for: account.providerID)
  }

  private var providerName: String {
    provider?.displayName ?? account.providerID.rawValue
  }

  private var status: ConnectionStatus {
    connectionStatus(model: model, account: account)
  }

  private var rowTitle: String {
    Self.displayTitle(for: account, in: model)
  }

  static func displayTitle(for account: ProviderAccount, in model: ProviderManagementModel) -> String {
    let providerName = model.provider(for: account.providerID)?.displayName ?? account.providerID.rawValue
    // A user label matching the provider name (or the legacy "Personal"
    // default when it is the only account for that provider) presents as the
    // provider itself.
    let isLegacySinglePersonal =
      account.label == "Personal" && model.accounts(for: account.providerID).count == 1
    if account.label == providerName || isLegacySinglePersonal {
      return providerName
    }
    return account.label
  }

  private var statusDotColor: Color {
    if status.isReady { return .green }
    return account.isEnabled ? .orange : theme.secondaryForegroundColor.opacity(0.6)
  }

  private var subtitleColor: Color {
    if !status.isReady && account.isEnabled {
      return .orange
    }
    return theme.secondaryForegroundColor
  }

  private var providerContextPrefix: String? {
    if account.kind == .openAICompatible {
      let host = (account.baseURLOverride ?? provider?.defaultBaseURL)?.host
      if let host, !host.isEmpty, host.localizedCaseInsensitiveCompare(rowTitle) != .orderedSame {
        return host
      }
      return nil
    }
    if rowTitle != providerName {
      return providerName
    }
    return nil
  }

  private var subtitleText: String {
    let detail: String
    if status.isReady, let modelName = activeVisibleModelName {
      detail = modelName
    } else {
      detail = status.label
    }
    guard let prefix = providerContextPrefix else {
      return detail
    }
    return "\(prefix) · \(detail)"
  }

  private var activeVisibleModelName: String? {
    let visible = model.models(for: account.id).filter(\.isAvailable)
    if let defaultID = account.defaultModelID,
      let match = visible.first(where: { $0.model.id == defaultID })
    {
      return match.model.displayName
    }
    return visible.first?.model.displayName
  }

  var body: some View {
    HStack(spacing: 12) {
      ConnectionProviderMark(definition: provider, size: 38)
        .opacity(account.isEnabled ? 1 : 0.55)
      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 7) {
          Text(rowTitle)
            .font(.body.weight(.semibold))
            .foregroundStyle(
              account.isEnabled ? theme.primaryForegroundColor : theme.secondaryForegroundColor
            )
            .lineLimit(1)
          Circle()
            .fill(statusDotColor)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
          if showsDefaultBadge {
            Text("Default")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(theme.accentColor)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(theme.accentColor.opacity(0.14), in: Capsule())
              .fixedSize()
          }
        }
        Text(subtitleText)
          .font(.caption)
          .foregroundStyle(subtitleColor)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 2)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityValue(status.isReady ? "Ready" : "")
  }
}

/// Searchable catalog of every supported provider, reachable from the free-limit
/// section so users can explore supported cloud, local, and custom providers.
private struct SupportedProvidersCatalogView: View {
  private struct KindSelection: Identifiable {
    let kind: ProviderKind
    var id: ProviderKind { kind }
  }

  @Bindable var model: ProviderManagementModel
  let onFinished: (() -> Void)?

  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""
  @State private var showProUpsell = false
  @State private var pendingCreate: KindSelection?

  private var connectedKinds: Set<ProviderKind> {
    Set(model.accounts.map(\.kind))
  }

  private var trimmedQuery: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var filteredCloud: [ProviderKind] {
    filtered(ProviderKind.cloudCatalog)
  }

  private var filteredLocalAndCustom: [ProviderKind] {
    filtered(ProviderKind.localAndCustomCatalog)
  }

  private func filtered(_ candidates: [ProviderKind]) -> [ProviderKind] {
    let query = trimmedQuery
    guard !query.isEmpty else { return candidates }
    return candidates.filter { $0.matchesProviderSearch(query) }
  }

  var body: some View {
    List {
      if filteredCloud.isEmpty && filteredLocalAndCustom.isEmpty {
        ContentUnavailableView.search(text: searchText)
          .listRowBackground(Color.clear)
      } else {
        if !filteredCloud.isEmpty {
          Section {
            ForEach(filteredCloud, id: \.self) { candidate in
              providerRow(candidate)
            }
          } header: {
            Text("Cloud Providers")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }

        if !filteredLocalAndCustom.isEmpty {
          Section {
            ForEach(filteredLocalAndCustom, id: \.self) { candidate in
              providerRow(candidate)
            }
          } header: {
            Text("Local & Custom")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Supported Providers")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search providers")
    .sheet(isPresented: $showProUpsell) {
      BYOKProUpsellFlow(feature: .providerAccounts)
    }
    .sheet(item: $pendingCreate) { selection in
      NavigationStack {
        ConnectionEditorView(
          model: model,
          initialKind: selection.kind,
          onFinished: {
            pendingCreate = nil
            onFinished?()
          }
        )
      }
      .presentationDragIndicator(.visible)
    }
  }

  private func providerRow(_ candidate: ProviderKind) -> some View {
    let isConnected = connectedKinds.contains(candidate)
    return Button {
      if BYOKProAccess.canCreateProviderAccount(
        currentCount: model.accounts.count,
        hasPro: purchaseManager.hasPro
      ) {
        BYOKAppAnalytics.track(.providerSetupStarted, dimension: .init(providerKind: candidate))
        pendingCreate = KindSelection(kind: candidate)
      } else {
        showProUpsell = true
      }
    } label: {
      HStack(spacing: 12) {
        ConnectionProviderMark(kind: candidate, size: 32)
        VStack(alignment: .leading, spacing: 2) {
          Text(candidate.pickerTitle)
            .font(.body.weight(.medium))
            .foregroundStyle(theme.primaryForegroundColor)
            .lineLimit(1)
          if let subtitle = candidate.pickerSubtitle {
            Text(subtitle)
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
              .lineLimit(1)
          }
        }
        Spacer(minLength: 8)
        if isConnected {
          Text("Connected")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.green)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.green.opacity(0.14), in: Capsule())
            .fixedSize()
        }
      }
      .padding(.vertical, 2)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .listRowBackground(theme.surfaceColor)
    .listRowSeparatorTint(theme.borderColor)
  }
}

/// Sheet wrapper that locks its initial root (`ConnectProviderPickerView` when
/// empty, `ProvidersView` otherwise) so creating the first account does not
/// swap the root view mid-dismissal.
struct ChatConnectionsSheet: View {
  @Bindable var providers: ProviderManagementModel
  let onConnectionReady: () -> Void
  @State private var startsWithPicker: Bool

  init(
    providers: ProviderManagementModel,
    onConnectionReady: @escaping () -> Void
  ) {
    self.providers = providers
    self.onConnectionReady = onConnectionReady
    _startsWithPicker = State(initialValue: providers.accounts.isEmpty)
  }

  var body: some View {
    NavigationStack {
      if startsWithPicker {
        ConnectProviderPickerView(model: providers, onConnectionReady: onConnectionReady)
      } else {
        ProvidersView(model: providers, onConnectionReady: onConnectionReady)
      }
    }
  }
}

/// Direct searchable provider picker presented when connecting a first provider
/// from an empty or Starter Preview chat. Tapping any provider pushes straight
/// into `ConnectionEditorView` without nested sheets.
struct ConnectProviderPickerView: View {
  @Bindable var model: ProviderManagementModel
  let onConnectionReady: () -> Void

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""
  @State private var selectedKind: ProviderKind?

  private var trimmedQuery: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var freeGuideKinds: Set<ProviderKind> {
    Set(StarterProviderGuide.freeToStart.map(\.kind))
  }

  private var filteredFreeGuides: [StarterProviderGuide] {
    let query = trimmedQuery
    guard !query.isEmpty else { return StarterProviderGuide.freeToStart }
    return StarterProviderGuide.freeToStart.filter {
      $0.kind.matchesProviderSearch(query)
        || $0.badge.localizedCaseInsensitiveContains(query)
        || $0.summary.localizedCaseInsensitiveContains(query)
    }
  }

  private var filteredCloud: [ProviderKind] {
    let query = trimmedQuery
    let base = query.isEmpty
      ? ProviderKind.cloudCatalog.filter { !freeGuideKinds.contains($0) }
      : ProviderKind.cloudCatalog.filter { !freeGuideKinds.contains($0) && $0.matchesProviderSearch(query) }
    return base
  }

  private var filteredLocalAndCustom: [ProviderKind] {
    let query = trimmedQuery
    guard !query.isEmpty else { return ProviderKind.localAndCustomCatalog }
    return ProviderKind.localAndCustomCatalog.filter { $0.matchesProviderSearch(query) }
  }

  var body: some View {
    List {
      if filteredFreeGuides.isEmpty && filteredCloud.isEmpty && filteredLocalAndCustom.isEmpty {
        ContentUnavailableView.search(text: searchText)
          .listRowBackground(Color.clear)
      } else {
        if !filteredFreeGuides.isEmpty {
          Section {
            ForEach(filteredFreeGuides) { guide in
              freeGuideRow(guide)
            }
          } header: {
            Text("Free to Start")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }

        if !filteredCloud.isEmpty {
          Section {
            ForEach(filteredCloud, id: \.self) { candidate in
              providerRow(candidate)
            }
          } header: {
            Text("Cloud Providers")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }

        if !filteredLocalAndCustom.isEmpty {
          Section {
            ForEach(filteredLocalAndCustom, id: \.self) { candidate in
              providerRow(candidate)
            }
          } header: {
            Text("Local & Custom")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Connect Provider")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search providers")
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("Close") { dismiss() }
      }
    }
    .task {
      if model.definitions.isEmpty {
        await model.load()
      }
    }
    .navigationDestination(item: $selectedKind) { kind in
      ConnectionEditorView(
        model: model,
        initialKind: kind,
        onFinished: {
          selectedKind = nil
          onConnectionReady()
          Task { @MainActor in
            await Task.yield()
            dismiss()
          }
        }
      )
      .navigationBarBackButtonHidden(true)
    }
  }

  private func freeGuideRow(_ guide: StarterProviderGuide) -> some View {
    Button {
      BYOKAppAnalytics.track(.providerSetupStarted, dimension: .init(providerKind: guide.kind))
      selectedKind = guide.kind
    } label: {
      HStack(spacing: 12) {
        ConnectionProviderMark(kind: guide.kind, size: 32)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) {
            Text(guide.kind.pickerTitle)
              .font(.body.weight(.medium))
              .foregroundStyle(theme.primaryForegroundColor)
              .lineLimit(1)
            Text(guide.badge)
              .font(.caption2.weight(.semibold))
              .foregroundStyle(theme.accentColor)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(theme.accentColor.opacity(0.12), in: Capsule())
              .fixedSize()
          }
          Text(guide.summary)
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
            .lineLimit(2)
        }
        Spacer(minLength: 8)
        Image(systemName: "chevron.right")
          .font(.caption.weight(.semibold))
          .foregroundStyle(theme.secondaryForegroundColor.opacity(0.65))
      }
      .padding(.vertical, 2)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .listRowBackground(theme.surfaceColor)
    .listRowSeparatorTint(theme.borderColor)
  }

  private func providerRow(_ candidate: ProviderKind) -> some View {
    Button {
      BYOKAppAnalytics.track(.providerSetupStarted, dimension: .init(providerKind: candidate))
      selectedKind = candidate
    } label: {
      HStack(spacing: 12) {
        ConnectionProviderMark(kind: candidate, size: 32)
        VStack(alignment: .leading, spacing: 2) {
          Text(candidate.pickerTitle)
            .font(.body.weight(.medium))
            .foregroundStyle(theme.primaryForegroundColor)
            .lineLimit(1)
          if let subtitle = candidate.pickerSubtitle {
            Text(subtitle)
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
              .lineLimit(1)
          }
        }
        Spacer(minLength: 8)
        Image(systemName: "chevron.right")
          .font(.caption.weight(.semibold))
          .foregroundStyle(theme.secondaryForegroundColor.opacity(0.65))
      }
      .padding(.vertical, 2)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .listRowBackground(theme.surfaceColor)
    .listRowSeparatorTint(theme.borderColor)
  }
}
