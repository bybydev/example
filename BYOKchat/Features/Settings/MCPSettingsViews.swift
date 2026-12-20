import AppFoundation
import BYOKchatProviderCore
import SwiftUI
import UIKit

nonisolated func mcpToolCountLabel(_ count: Int) -> String {
  count == 1 ? "1 tool" : "\(count) tools"
}

nonisolated enum MCPServerFormSupport {
  static func parseHeaders(
    _ value: String,
    authenticationHeader: String? = nil
  ) throws -> [String: String] {
    var headers: [String: String] = [:]
    var seenNames: [String] = []
    let policy = HTTPHeaderValidationPolicy.mcp(authenticationHeader: authenticationHeader)
    for rawLine in value.split(whereSeparator: \.isNewline) {
      let line = String(rawLine).trimmingCharacters(in: .whitespacesAndNewlines)
      guard !line.isEmpty else { continue }
      guard let separator = line.firstIndex(of: ":") else {
        throw MCPError.invalidServer("Each additional header must use Name: Value.")
      }
      let rawName = String(line[..<separator])
      let rawValue = String(line[line.index(after: separator)...])
      do {
        let validated = try HTTPHeaderValidator.validateEntry(
          name: rawName,
          value: rawValue,
          existingNames: seenNames,
          policy: policy
        )
        seenNames.append(validated.name)
        headers[validated.name] = validated.value
      } catch {
        throw MCPError.invalidServer(error.localizedDescription)
      }
    }
    return headers
  }
}

struct MCPServerListView: View {
  @Bindable var model: MCPManagementModel
  /// Set when the list renders as the app's main screen (sidebar MCP Servers
  /// destination), showing a leading sidebar-hamburger button. Left nil when
  /// pushed onto an existing stack, where the system back button applies.
  var openSidebar: (() -> Void)? = nil

  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(AppModel.self) private var appModel: AppModel?
  @Environment(\.appFoundationTheme) private var theme
  @State private var showAddServer = false
  @State private var showProUpsell = false
  @State private var showPaywall = false
  @State private var showSuggestedServers = false
  @State private var pendingDelete: MCPRemoteServer?
  @State private var errorPresenterID = UUID()

  var body: some View {
    VStack(spacing: 0) {
      if let warning = model.warningMessage {
        HStack(alignment: .top, spacing: 12) {
          Label(warning, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          Button("Dismiss warning", systemImage: "xmark") {
            model.warningMessage = nil
          }
          .labelStyle(.iconOnly)
        }
        .padding()
        .background(theme.surfaceColor)
      }
      Group {
        if model.servers.isEmpty {
          ContentUnavailableView {
            Label("No MCP Servers", systemImage: "shippingbox.and.arrow.backward")
          } description: {
            Text("Add a remote Streamable HTTP MCP endpoint to discover its tools.")
          } actions: {
            VStack(spacing: 10) {
              Button("Add MCP Server", action: requestAddServer)
                .buttonStyle(.borderedProminent)
                .disabled(model.isBusy)

              if MCPServerCatalog.bundled != nil {
                Button("Browse Popular Servers") {
                  showSuggestedServers = true
                }
                .buttonStyle(.bordered)
                .tint(theme.accentColor)
              }
            }
          }
        } else {
          serverList
        }
      }
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("MCP Servers")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if let openSidebar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Open Sidebar", systemImage: "text.alignleft", action: openSidebar)
            .labelStyle(.iconOnly)
            .accessibilityLabel("Open sidebar")
        }
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button("Add MCP Server", systemImage: "plus", action: requestAddServer)
          .disabled(model.isBusy)
      }
    }
    .sheet(isPresented: $showAddServer) {
      NavigationStack {
        MCPServerEditorView(model: model, server: nil)
      }
    }
    .sheet(isPresented: $showProUpsell) {
      BYOKProUpsellFlow(feature: .mcpServers)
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
    .navigationDestination(isPresented: $showSuggestedServers) {
      SuggestedMCPServersCatalogView(model: model) {
        showSuggestedServers = false
      }
    }
    .alert(
      "MCP Error",
      isPresented: Binding(
        get: { model.shouldPresentError(in: errorPresenterID) },
        set: { if !$0, model.shouldPresentError(in: errorPresenterID) { model.errorMessage = nil } }
      )
    ) {
      Button("OK") { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage ?? "Unknown error")
    }
    .onAppear { model.registerErrorPresenter(errorPresenterID) }
    .onDisappear { model.unregisterErrorPresenter(errorPresenterID) }
    .confirmationDialog(
      deleteConfirmationTitle,
      isPresented: Binding(
        get: { pendingDelete != nil },
        set: { if !$0 { pendingDelete = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Delete", role: .destructive) {
        guard let server = pendingDelete else { return }
        pendingDelete = nil
        Task { await model.deleteServer(server.id) }
      }
      Button("Cancel", role: .cancel) { pendingDelete = nil }
    } message: {
      Text("The server configuration, cached tool catalog, chat selections, and its Keychain credential will be removed.")
    }
  }

  private var enabledServers: [MCPRemoteServer] {
    model.servers.filter(\.isEnabled)
  }

  private var disabledServers: [MCPRemoteServer] {
    model.servers.filter { !$0.isEnabled }
  }

  private var deleteConfirmationTitle: String {
    guard let server = pendingDelete else { return "Delete MCP server?" }
    return "Delete \"\(server.name)\"?"
  }

  private func requestAddServer() {
    if BYOKProAccess.canCreateMCPServer(
      currentCount: model.servers.count,
      hasPro: purchaseManager.hasPro
    ) {
      showAddServer = true
    } else {
      showProUpsell = true
    }
  }

  private var requiresProUpgrade: Bool {
    !BYOKProAccess.canCreateMCPServer(
      currentCount: model.servers.count,
      hasPro: purchaseManager.hasPro
    )
  }

  private var showsBannerSection: Bool {
    requiresProUpgrade || MCPServerCatalog.bundled != nil
  }

  private var bannerTitle: String {
    requiresProUpgrade ? "Free includes 1 MCP server" : "Popular MCP Servers"
  }

  private var bannerMessage: String {
    if requiresProUpgrade {
      return "Upgrade to BYOK Pro to connect unlimited remote MCP servers, or browse popular servers."
    }
    return "Browse curated remote MCP servers for docs, search, cloud, and developer tools."
  }

  private var bannerSection: some View {
    Section {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          Text(bannerTitle)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(theme.primaryForegroundColor)
          Text(bannerMessage)
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
            .fixedSize(horizontal: false, vertical: true)
        }

        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) {
            if requiresProUpgrade {
              upgradeButton
            }
            if MCPServerCatalog.bundled != nil {
              browseSuggestedServersButton
            }
          }
          VStack(alignment: .leading, spacing: 8) {
            if requiresProUpgrade {
              upgradeButton
            }
            if MCPServerCatalog.bundled != nil {
              browseSuggestedServersButton
            }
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
      BYOKAppAnalytics.track(.upgradeRequested, dimension: .init(feature: .mcpServers))
      showPaywall = true
    }
    .buttonStyle(.borderedProminent)
    .tint(theme.accentColor)
    .controlSize(.small)
  }

  private var browseSuggestedServersButton: some View {
    Button("Browse Servers") {
      showSuggestedServers = true
    }
    .buttonStyle(.bordered)
    .tint(theme.accentColor)
    .controlSize(.small)
  }

  private var serverList: some View {
    List {
      if showsBannerSection {
        bannerSection
      }

      if !enabledServers.isEmpty {
        Section {
          ForEach(enabledServers) { server in
            serverLink(server)
          }
          .listRowSeparatorTint(theme.borderColor)
        } header: {
          if !disabledServers.isEmpty || showsBannerSection {
            Text("Active")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        .listRowBackground(theme.surfaceColor)
      }

      if !disabledServers.isEmpty {
        Section {
          ForEach(disabledServers) { server in
            serverLink(server)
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
  }

  @ViewBuilder
  private func serverLink(_ server: MCPRemoteServer) -> some View {
    NavigationLink {
      MCPServerEditorView(model: model, server: server)
    } label: {
      serverRow(server)
    }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      Button("Delete", systemImage: "trash", role: .destructive) {
        pendingDelete = server
      }
      if server.isEnabled {
        Button("Refresh", systemImage: "arrow.clockwise") {
          Task { await model.refresh(server.id) }
        }
        .tint(theme.accentColor)
      }
    }
    .contextMenu {
      if server.isEnabled {
        Button("Refresh Tools", systemImage: "arrow.clockwise") {
          Task { await model.refresh(server.id) }
        }
      }
      Button(
        server.isEnabled ? "Disable" : "Enable",
        systemImage: server.isEnabled ? "pause.circle" : "play.circle"
      ) {
        Task { await model.setEnabled(!server.isEnabled, serverID: server.id) }
      }
      Divider()
      Button("Delete", systemImage: "trash", role: .destructive) {
        pendingDelete = server
      }
    }
  }

  @ViewBuilder
  private func serverRow(_ server: MCPRemoteServer) -> some View {
    let snapshot = model.snapshot(for: server.id)
    let isUndiscovered = server.isEnabled && snapshot == nil
    let statusDotColor: Color = {
      guard server.isEnabled else { return theme.secondaryForegroundColor.opacity(0.6) }
      return snapshot != nil ? .green : .orange
    }()
    let iconColor = server.isEnabled ? theme.accentColor : theme.secondaryForegroundColor
    let host = endpointDisplayHost(server.endpoint)
    let subtitle: String = {
      if let snapshot {
        return "\(host) · \(mcpToolCountLabel(snapshot.tools.count))"
      }
      return server.isEnabled ? "Not discovered · \(host)" : host
    }()

    HStack(spacing: 12) {
      MCPServerIconView(
        color: iconColor,
        assetName: MCPServerLogoCatalog.assetName(for: server),
        size: 36
      )
      .opacity(server.isEnabled ? 1 : 0.6)

      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 7) {
          Text(server.name)
            .font(.body.weight(.semibold))
            .foregroundStyle(
              server.isEnabled ? theme.primaryForegroundColor : theme.secondaryForegroundColor
            )
            .lineLimit(1)
          Circle()
            .fill(statusDotColor)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
        }
        Text(subtitle)
          .font(.caption)
          .foregroundStyle(isUndiscovered ? Color.orange : theme.secondaryForegroundColor)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 2)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityValue(server.isEnabled && snapshot != nil ? "Connected" : "")
  }

  private func endpointDisplayHost(_ endpoint: URL) -> String {
    guard let host = endpoint.host, !host.isEmpty else {
      return endpoint.absoluteString
    }
    if let port = endpoint.port {
      let scheme = endpoint.scheme?.lowercased()
      let isDefaultPort = (scheme == "https" && port == 443) || (scheme == "http" && port == 80)
      if !isDefaultPort {
        return "\(host):\(port)"
      }
    }
    return host
  }
}

private struct MCPServerIconView: View {
  let color: Color
  var assetName: String? = nil
  var symbolName: String = "puzzlepiece.extension.fill"
  var size: CGFloat = 36

  var body: some View {
    iconContent
      .font(.system(size: size * 0.45, weight: .semibold))
      .foregroundStyle(color)
      .frame(width: size, height: size)
      .background(
        color.opacity(0.14),
        in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
      )
      .accessibilityHidden(true)
  }

  @ViewBuilder
  private var iconContent: some View {
    if let assetName, UIImage(named: assetName) != nil {
      Image(assetName)
        .renderingMode(.template)
        .resizable()
        .scaledToFit()
        .padding(size * 0.22)
    } else {
      Image(systemName: symbolName)
    }
  }
}

private struct SuggestedMCPServersCatalogView: View {
  @Bindable var model: MCPManagementModel
  let onServerAdded: () -> Void

  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""

  private let catalog = MCPServerCatalog.bundled

  private var filteredSections: [MCPServerCatalog.CategorySection] {
    catalog?.sections(matching: searchText) ?? []
  }

  var body: some View {
    List {
      if filteredSections.isEmpty {
        ContentUnavailableView.search(text: searchText)
          .listRowBackground(Color.clear)
      } else {
        ForEach(filteredSections) { section in
          Section {
            ForEach(section.servers) { entry in
              NavigationLink {
                SuggestedMCPServerDetailView(
                  model: model,
                  entry: entry,
                  category: section.category,
                  onServerAdded: onServerAdded
                )
              } label: {
                suggestedServerRow(entry: entry, category: section.category)
              }
              .listRowBackground(theme.surfaceColor)
              .listRowSeparatorTint(theme.borderColor)
            }
          } header: {
            Text(section.category.title)
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Suggested MCP Servers")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search MCP servers")
  }

  @ViewBuilder
  private func suggestedServerRow(
    entry: MCPServerCatalog.Entry,
    category: MCPServerCatalog.Category
  ) -> some View {
    let isConnected = model.servers.contains { entry.matches(server: $0) }
    HStack(spacing: 12) {
      MCPServerIconView(
        color: theme.accentColor,
        assetName: MCPServerLogoCatalog.assetName(for: entry),
        symbolName: category.symbolName,
        size: 34
      )

      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 6) {
          Text(entry.name)
            .font(.body.weight(.semibold))
            .foregroundStyle(theme.primaryForegroundColor)
            .lineLimit(1)
          Spacer(minLength: 4)
          if isConnected {
            Text("Connected")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(.green)
              .padding(.horizontal, 7)
              .padding(.vertical, 2)
              .background(Color.green.opacity(0.14), in: Capsule())
              .fixedSize()
          } else {
            Text(entry.authenticationBadgeTitle)
              .font(.caption2.weight(.medium))
              .foregroundStyle(theme.secondaryForegroundColor)
              .padding(.horizontal, 7)
              .padding(.vertical, 2)
              .background(theme.elevatedSurfaceColor, in: Capsule())
              .fixedSize()
          }
        }
        Text(entry.summary)
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(2)
      }
    }
    .padding(.vertical, 2)
    .contentShape(Rectangle())
  }
}

private struct SuggestedMCPServerDetailView: View {
  @Bindable var model: MCPManagementModel
  let entry: MCPServerCatalog.Entry
  let category: MCPServerCatalog.Category?
  let onServerAdded: () -> Void

  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(\.appFoundationTheme) private var theme
  @State private var showAddPrefilled = false
  @State private var showProUpsell = false

  private var configuredServer: MCPRemoteServer? {
    model.servers.first { entry.matches(server: $0) }
  }

  private var docsLinkTitle: String {
    entry.authentication.kind == .none ? "Documentation" : "Documentation & API Key"
  }

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            MCPServerIconView(
              color: theme.accentColor,
              assetName: MCPServerLogoCatalog.assetName(for: entry),
              symbolName: category?.symbolName ?? "puzzlepiece.extension.fill",
              size: 42
            )

            VStack(alignment: .leading, spacing: 3) {
              HStack(spacing: 8) {
                Text(entry.name)
                  .font(.headline)
                  .foregroundStyle(theme.primaryForegroundColor)
                if configuredServer != nil {
                  Text("Connected")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.14), in: Capsule())
                    .fixedSize()
                }
              }
              if let categoryTitle = category?.title {
                Text(categoryTitle)
                  .font(.caption)
                  .foregroundStyle(theme.secondaryForegroundColor)
              }
            }
          }

          Text(entry.summary)
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        HStack(alignment: .center, spacing: 10) {
          VStack(alignment: .leading, spacing: 3) {
            Text("Endpoint")
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
            Text(entry.endpoint.absoluteString)
              .font(.footnote.monospaced())
              .foregroundStyle(theme.primaryForegroundColor)
              .textSelection(.enabled)
          }
          Spacer(minLength: 8)
          CopyButton(
            text: entry.endpoint.absoluteString,
            accessibilityTitle: "Copy endpoint URL",
            size: .compact,
            triggersReviewCheck: false
          )
        }
        .padding(.vertical, 2)

        LabeledContent("Authentication", value: entry.authenticationDisplayName)
        LabeledContent("Transport", value: "Streamable HTTP")
      } header: {
        Text("Connection")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)
      .listRowSeparatorTint(theme.borderColor)

      if entry.credentialNote != nil || entry.documentationURL != nil {
        Section {
          if let credentialNote = entry.credentialNote {
            Text(credentialNote)
              .font(.subheadline)
              .foregroundStyle(theme.secondaryForegroundColor)
              .fixedSize(horizontal: false, vertical: true)
          }
          if let documentationURL = entry.documentationURL {
            Link(destination: documentationURL) {
              HStack {
                Text(docsLinkTitle)
                  .foregroundStyle(theme.accentColor)
                Spacer()
                Image(systemName: "arrow.up.right")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(theme.secondaryForegroundColor)
              }
            }
          }
        } header: {
          Text("Setup")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
        .listRowSeparatorTint(theme.borderColor)
      }

      Section {
        Button {
          requestAddServer()
        } label: {
          Label(
            configuredServer == nil ? "Add Server" : "Add Another Copy",
            systemImage: "plus.circle.fill"
          )
          .font(.body.weight(.semibold))
          .frame(maxWidth: .infinity)
          .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentColor)
        .disabled(model.isBusy)
        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))

        if let configuredServer {
          NavigationLink {
            MCPServerEditorView(model: model, server: configuredServer)
          } label: {
            Label("Open Configured Server", systemImage: "slider.horizontal.3")
          }
        }
      }
      .listRowBackground(theme.surfaceColor)
      .listRowSeparatorTint(theme.borderColor)
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle(entry.name)
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $showAddPrefilled) {
      NavigationStack {
        MCPServerEditorView(
          model: model,
          server: nil,
          prefill: entry,
          onSaved: {
            showAddPrefilled = false
            Task { @MainActor in
              await Task.yield()
              onServerAdded()
            }
          }
        )
      }
      .presentationDragIndicator(.visible)
    }
    .sheet(isPresented: $showProUpsell) {
      BYOKProUpsellFlow(feature: .mcpServers)
    }
  }

  private func requestAddServer() {
    if BYOKProAccess.canCreateMCPServer(
      currentCount: model.servers.count,
      hasPro: purchaseManager.hasPro
    ) {
      showAddPrefilled = true
    } else {
      showProUpsell = true
    }
  }
}

struct MCPServerEditorView: View {
  @Bindable var model: MCPManagementModel
  let server: MCPRemoteServer?

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var name: String
  @State private var endpoint: String
  @State private var authenticationKind: MCPAuthenticationKind
  @State private var authenticationHeader: String
  @State private var credential = ""
  @State private var additionalHeaders: [AdditionalHeaderItem]
  @State private var headerEditorTarget: AdditionalHeaderEditorTarget?
  @State private var isEnabled: Bool
  @State private var errorPresenterID = UUID()

  private let initialName: String
  private let initialEndpoint: String
  private let initialAuthenticationKind: MCPAuthenticationKind
  private let initialAuthenticationHeader: String
  private let initialAdditionalHeaders: [String: String]
  private let setupNote: String?
  private let documentationURL: URL?
  private let onSaved: (() -> Void)?

  init(
    model: MCPManagementModel,
    server: MCPRemoteServer?,
    prefill: MCPServerCatalog.Entry? = nil,
    onSaved: (() -> Void)? = nil
  ) {
    self.model = model
    self.server = server
    self.onSaved = onSaved
    let savedHeaders = server?.additionalHeaders ?? prefill?.additionalHeaders ?? [:]
    let startName = server?.name ?? prefill?.name ?? ""
    let startEndpoint = server?.endpoint.absoluteString ?? prefill?.endpoint.absoluteString ?? "https://"
    let startAuthKind = server?.authentication.kind ?? prefill?.authentication.kind ?? .none
    let startAuthHeader = server?.authentication.headerName ?? prefill?.authentication.headerName ?? "X-API-Key"
    initialName = startName
    initialEndpoint = startEndpoint
    initialAuthenticationKind = startAuthKind
    initialAuthenticationHeader = startAuthHeader
    initialAdditionalHeaders = savedHeaders
    setupNote = server == nil ? prefill?.credentialNote : nil
    documentationURL = server == nil ? prefill?.documentationURL : nil
    _name = State(initialValue: startName)
    _endpoint = State(initialValue: startEndpoint)
    _authenticationKind = State(initialValue: startAuthKind)
    _authenticationHeader = State(initialValue: startAuthHeader)
    _additionalHeaders = State(initialValue: AdditionalHeaderItem.items(from: savedHeaders))
    _isEnabled = State(initialValue: server?.isEnabled ?? true)
  }

  private var headerValidationPolicy: HTTPHeaderValidationPolicy {
    .mcp(
      authenticationHeader: authenticationKind == .customHeader
        ? authenticationHeader
        : nil
    )
  }

  private var hasInvalidAdditionalHeaders: Bool {
    AdditionalHeaderItem.hasValidationErrors(
      in: additionalHeaders,
      policy: headerValidationPolicy
    )
  }

  private var hasConnectionChanges: Bool {
    let trimmedEndpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedHeader = authenticationHeader.trimmingCharacters(in: .whitespacesAndNewlines)
    let headerChanged = authenticationKind == .customHeader
      && trimmedHeader != initialAuthenticationHeader
    return trimmedEndpoint != initialEndpoint
      || authenticationKind != initialAuthenticationKind
      || headerChanged
      || !credential.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || AdditionalHeaderItem.dictionary(from: additionalHeaders) != initialAdditionalHeaders
  }

  private var hasUnsavedChanges: Bool {
    guard let server else {
      return name.trimmingCharacters(in: .whitespacesAndNewlines) != initialName
        || !isEnabled
        || hasConnectionChanges
    }
    return name.trimmingCharacters(in: .whitespacesAndNewlines) != server.name
      || isEnabled != server.isEnabled
      || hasConnectionChanges
  }

  private var shouldDiscoverAfterSave: Bool {
    guard isEnabled else { return false }
    guard let server else { return true }
    return hasConnectionChanges || !server.isEnabled || model.snapshot(for: server.id) == nil
  }

  var body: some View {
    Form {
      serverSection
      authenticationSection
      additionalHeadersSection
      if let server {
        discoverySection(server)
      }
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle(server.map { $0.name.isEmpty ? "MCP Server" : $0.name } ?? "Add MCP Server")
    .navigationBarTitleDisplayMode(.inline)
    .interactiveDismissDisabled(server == nil && (hasUnsavedChanges || model.isBusy))
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        if server == nil {
          Button("Cancel") { dismiss() }
        }
      }
      ToolbarItem(placement: .confirmationAction) {
        Button(server == nil ? "Add" : "Save") { save() }
          .disabled(model.isBusy || hasInvalidAdditionalHeaders)
      }
    }
    .alert(
      "MCP Error",
      isPresented: Binding(
        get: { model.shouldPresentError(in: errorPresenterID) },
        set: { if !$0, model.shouldPresentError(in: errorPresenterID) { model.errorMessage = nil } }
      )
    ) {
      Button("OK") { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage ?? "Unknown error")
    }
    .additionalHeaderEditorSheet(
      target: $headerEditorTarget,
      headers: $additionalHeaders,
      policy: headerValidationPolicy
    )
    .onAppear { model.registerErrorPresenter(errorPresenterID) }
    .onDisappear { model.unregisterErrorPresenter(errorPresenterID) }
  }

  private var serverSection: some View {
    Section {
      TextField("Name", text: $name)
      TextField("https://example.com/mcp", text: $endpoint)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .keyboardType(.URL)
      Toggle("Enabled", isOn: $isEnabled)
        .tint(theme.accentColor)
    } header: {
      Text("Server")
        .foregroundStyle(theme.secondaryForegroundColor)
    } footer: {
      Text("Enable this server globally here, then choose which chats can use it from Chat → Tools. Each tool can Ask, Always Allow, or stay Disabled.")
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .listRowBackground(theme.surfaceColor)
  }

  private var authenticationSection: some View {
    Section {
      Picker("Authentication", selection: $authenticationKind) {
        Text("None").tag(MCPAuthenticationKind.none)
        Text("Bearer Token").tag(MCPAuthenticationKind.bearer)
        Text("Custom Header").tag(MCPAuthenticationKind.customHeader)
      }

      if authenticationKind == .customHeader {
        TextField("Header name", text: $authenticationHeader)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
      }

      if authenticationKind != .none {
        let hasExistingCredential = server.map { model.hasCredential($0.id) } ?? false
        SecureField(
          hasExistingCredential
            ? "Leave blank to keep current credential"
            : "Credential",
          text: $credential
        )
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
      }
    } header: {
      Text("Authentication")
        .foregroundStyle(theme.secondaryForegroundColor)
    } footer: {
      VStack(alignment: .leading, spacing: 6) {
        if let setupNote {
          Text(setupNote)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        if let documentationURL {
          Link(
            authenticationKind == .none ? "Open documentation" : "Get API key & documentation",
            destination: documentationURL
          )
          .font(.footnote)
          .tint(theme.accentColor)
        }
        Text("Credentials are stored in Keychain and are never written to the MCP server configuration file.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    }
    .listRowBackground(theme.surfaceColor)
  }

  private var additionalHeadersSection: some View {
    AdditionalHeadersSection(
      headers: $additionalHeaders,
      policy: headerValidationPolicy,
      footerText:
        "Optional non-secret headers sent with MCP requests. Stored in plain configuration, not Keychain. Authentication and MCP protocol headers are managed by BYOKchat.",
      editorTarget: $headerEditorTarget
    )
  }

  private func discoverySection(_ server: MCPRemoteServer) -> some View {
    Section {
      if let snapshot = model.snapshot(for: server.id) {
        if !snapshot.tools.isEmpty {
          NavigationLink {
            MCPServerDiscoveredToolsView(model: model, server: server)
          } label: {
            LabeledContent("Discovered Tools", value: "\(snapshot.tools.count)")
          }
        } else {
          LabeledContent("Discovered Tools", value: "0")
        }
        LabeledContent("Protocol", value: snapshot.protocolVersion)
        LabeledContent("Mode", value: snapshot.era == .modern ? "Modern" : "Legacy fallback")
        if let info = snapshot.serverInfo {
          LabeledContent("Server", value: "\(info.name) \(info.version)")
        }
        LabeledContent(
          "Refreshed",
          value: snapshot.refreshedAt.formatted(date: .abbreviated, time: .shortened)
        )
        if !snapshot.warnings.isEmpty {
          ForEach(snapshot.warnings, id: \.self) { warning in
            Label(warning, systemImage: "exclamationmark.triangle")
              .font(.footnote)
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      } else {
        Text("Not discovered yet.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }

      Button("Refresh Tools", systemImage: "arrow.clockwise") {
        Task { await model.refresh(server.id) }
      }
      .disabled(model.isBusy || hasConnectionChanges)
    } header: {
      Text("Discovery")
        .foregroundStyle(theme.secondaryForegroundColor)
    } footer: {
      if hasConnectionChanges {
        Text("Save changes before refreshing tools.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    }
    .listRowBackground(theme.surfaceColor)
  }

  private func save() {
    let headers: [String: String]
    do {
      headers = try AdditionalHeaderItem.validatedDictionary(
        from: additionalHeaders,
        policy: headerValidationPolicy
      )
    } catch {
      model.errorMessage = error.localizedDescription
      return
    }

    let shouldDiscover = shouldDiscoverAfterSave
    Task { @MainActor in
      let trimmedCredential = credential.trimmingCharacters(in: .whitespacesAndNewlines)
      let newCredential: String?
      if authenticationKind == .none {
        newCredential = ""
      } else if trimmedCredential.isEmpty, server != nil {
        newCredential = nil
      } else {
        newCredential = trimmedCredential
      }
      let saved = await model.saveServer(
        existing: server,
        name: name,
        endpoint: endpoint,
        authenticationKind: authenticationKind,
        authenticationHeader: authenticationHeader,
        credential: newCredential,
        additionalHeaders: headers,
        isEnabled: isEnabled
      )
      if let saved {
        if let onSaved {
          onSaved()
        } else {
          dismiss()
        }
        if shouldDiscover {
          await model.discoverSavedServer(saved)
        }
      }
    }
  }
}

private struct MCPServerDiscoveredToolsView: View {
  @Bindable var model: MCPManagementModel
  let server: MCPRemoteServer

  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""
  @State private var expandedToolNames: Set<String> = []

  private var snapshot: MCPServerSnapshot? {
    model.snapshot(for: server.id)
  }

  private var tools: [MCPRemoteTool] {
    guard let snapshot else { return [] }
    return snapshot.tools.sorted {
      let lhs = $0.title ?? $0.remoteName
      let rhs = $1.title ?? $1.remoteName
      return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
    }
  }

  private var showsSearch: Bool {
    tools.count > 10
  }

  private var filteredTools: [MCPRemoteTool] {
    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard showsSearch, !query.isEmpty else { return tools }
    return tools.filter { tool in
      if let title = tool.title, title.localizedCaseInsensitiveContains(query) {
        return true
      }
      if tool.remoteName.localizedCaseInsensitiveContains(query) {
        return true
      }
      return tool.description.localizedCaseInsensitiveContains(query)
    }
  }

  private var statusSubtitle: String {
    var parts = [mcpToolCountLabel(tools.count)]
    if let snapshot {
      parts.append("MCP \(snapshot.protocolVersion)")
    }
    return parts.joined(separator: " · ")
  }

  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        Text(statusSubtitle)
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)
          .padding(.horizontal, 16)
          .padding(.top, 8)
          .padding(.bottom, 12)

        if tools.isEmpty {
          ContentUnavailableView {
            Label("No Discovered Tools", systemImage: "wrench.and.screwdriver")
          } description: {
            Text("Refresh to discover tools from \(server.name).")
          } actions: {
            Button("Refresh Tools", systemImage: "arrow.clockwise") {
              Task { await model.refresh(server.id) }
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accentColor)
            .disabled(model.isBusy)
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 28)
        } else if filteredTools.isEmpty {
          ContentUnavailableView.search(text: searchText)
            .padding(.vertical, 28)
        } else {
          ForEach(Array(filteredTools.enumerated()), id: \.element.id) { index, tool in
            toolRow(tool)
            if index < filteredTools.count - 1 {
              Rectangle()
                .fill(theme.borderColor.opacity(0.55))
                .frame(height: 0.5)
                .padding(.leading, 16)
            }
          }
        }
      }
      .padding(.bottom, 20)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .refreshable {
      await model.refresh(server.id)
    }
    .mcpCatalogSearchable(
      showsSearch,
      text: $searchText,
      prompt: "Search \(tools.count) tools"
    )
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Discovered Tools")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        if model.isBusy {
          ProgressView()
            .controlSize(.small)
            .accessibilityLabel("Refreshing MCP tools")
        } else {
          Button("Refresh Tools", systemImage: "arrow.clockwise") {
            Task { await model.refresh(server.id) }
          }
          .disabled(model.isBusy)
        }
      }
    }
  }

  private func toolRow(_ tool: MCPRemoteTool) -> some View {
    let description = tool.description.trimmingCharacters(in: .whitespacesAndNewlines)
    let isReadOnly = annotationBool("readOnlyHint", tool: tool) == true
    let isDestructive = annotationBool("destructiveHint", tool: tool) == true
    let isExpanded = expandedToolNames.contains(tool.remoteName)

    return VStack(alignment: .leading, spacing: 4) {
      Text(tool.title ?? tool.remoteName)
        .font(.body.weight(.medium))
        .foregroundStyle(theme.primaryForegroundColor)

      if tool.title != nil {
        Text(tool.remoteName)
          .font(.caption.monospaced())
          .foregroundStyle(theme.secondaryForegroundColor)
      }

      if !description.isEmpty {
        Text(description)
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(isExpanded ? nil : 3)
          .fixedSize(horizontal: false, vertical: true)
      }

      if isReadOnly || isDestructive {
        HStack(spacing: 10) {
          if isReadOnly {
            Text("Read-only")
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.8))
          }
          if isDestructive {
            Text("Destructive")
              .foregroundStyle(Color.orange.opacity(0.9))
          }
        }
        .font(.caption2.weight(.medium))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(Rectangle())
    .onTapGesture {
      guard !description.isEmpty else { return }
      if isExpanded {
        expandedToolNames.remove(tool.remoteName)
      } else {
        expandedToolNames.insert(tool.remoteName)
      }
    }
  }

  private func annotationBool(_ key: String, tool: MCPRemoteTool) -> Bool? {
    guard case .object(let annotations)? = tool.annotations,
      case .bool(let value)? = annotations[key]
    else { return nil }
    return value
  }
}

private extension View {
  @ViewBuilder
  func mcpCatalogSearchable(
    _ isEnabled: Bool,
    text: Binding<String>,
    prompt: String
  ) -> some View {
    if isEnabled {
      self.searchable(text: text, prompt: prompt)
    } else {
      self
    }
  }
}
