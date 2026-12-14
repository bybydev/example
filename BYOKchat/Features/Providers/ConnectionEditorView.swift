import AppFoundation
import BYOKchatProviderCore
import SwiftUI

/// One editor for every provider account, create and edit. Fields are
/// conditioned on the account's (or prospective) `ProviderKind`: built-in
/// kinds hide wire configuration, `.openAICompatible` accounts expose auth and
/// paths in both create and edit. Nothing is persisted until Save/Done.
struct ConnectionEditorView: View {
  /// What a presenting surface wants fixed or focused.
  enum FocusRequest: Hashable {
    case apiKey
    case model
  }

  @Bindable var model: ProviderManagementModel
  /// nil = create mode. Otherwise the account being edited; its kind and
  /// provider identity are locked.
  let existing: ProviderAccount?
  /// Preselected kind in create mode (e.g. deep-links from an empty chat).
  let initialKind: ProviderKind?
  let focus: FocusRequest?
  let onFinished: (() -> Void)?

  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @Environment(\.appFoundationTheme) private var theme
  @FocusState private var focusedField: FocusRequest?

  // Provider & custom wire state
  @State private var selectedKind: ProviderKind
  @State private var customAPIFamily: CustomAPIFamilyChoice = .chatCompletions
  @State private var customAuth: AuthenticationChoice = .bearer
  @State private var customHeaderName = "X-API-Key"
  @State private var customChatPath = "/chat/completions"
  @State private var customModelsPath = "/models"

  // Shared field state
  @State private var label = ""
  @State private var isEnabled = true
  @State private var credential = ""
  @State private var isDraftCredentialVisible = false
  @State private var baseURL = ""
  @State private var additionalHeaders: [AdditionalHeaderItem] = []
  @State private var headerEditorTarget: AdditionalHeaderEditorTarget?
  @State private var appTitle = ""
  @State private var httpReferer = ""
  @State private var selectedModelID: ModelID?
  @State private var discoveredModels: [ProviderModel]? = nil
  @State private var manualModels: [ProviderModel] = []
  /// Staged until the editor's Done; Cancel leaves persisted models intact.
  @State private var removedManualModelIDs: Set<ModelID> = []
  @State private var discoveryTask: Task<Void, Never>?
  @State private var discoveryID: UUID?
  @State private var discoveryState: ModelDiscoveryState = .idle
  @State private var connectionTestTask: Task<Void, Never>?
  @State private var connectionTestID: UUID?
  @State private var connectionTestState: ConnectionTestState = .idle
  @State private var isAdvancedExpanded: Bool
  @State private var showModelPicker = false
  @State private var showDelete = false
  @State private var showDiscardChangesAlert = false
  @State private var isSaving = false
  @State private var replaceCredential = false
  @State private var clearCredential = false
  @State private var isDirty = false
  @State private var isRevealingCredential = false
  @State private var revealedCredential: String?
  @State private var revealFailed = false
  /// False until the user edits the name field; while false, the name
  /// pre-fills/updates with the provider-named suggestion.
  @State private var didEditName = false
  @State private var isApplyingSuggestedLabel = false
  @State private var suppressNextModelTestInvalidation = false

  init(
    model: ProviderManagementModel,
    existing: ProviderAccount? = nil,
    initialKind: ProviderKind? = nil,
    focus: FocusRequest? = nil,
    onFinished: (() -> Void)? = nil
  ) {
    self.model = model
    self.existing = existing
    self.initialKind = initialKind
    self.focus = focus
    self.onFinished = onFinished
    _selectedKind = State(
      initialValue: existing?.kind ?? initialKind ?? .anthropic)
    if let existing {
      _label = State(initialValue: existing.label)
      _isEnabled = State(initialValue: existing.isEnabled)
      _baseURL = State(initialValue: existing.baseURLOverride?.absoluteString ?? "")
      _additionalHeaders = State(
        initialValue: AdditionalHeaderItem.items(from: existing.additionalHeaders))
      _selectedModelID = State(initialValue: existing.defaultModelID)
      _appTitle = State(initialValue: existing.metadata["appTitle"] ?? "")
      _httpReferer = State(initialValue: existing.metadata["httpReferer"] ?? "")
      if existing.kind == .openAICompatible {
        let definition = existing.definition
        _customAPIFamily = State(
          initialValue: definition.apiFamily == .openAIResponses ? .responses : .chatCompletions
        )
        switch definition.authentication {
        case .bearer:
          _customAuth = State(initialValue: .bearer)
        case .header(let name):
          _customAuth = State(initialValue: .header)
          _customHeaderName = State(initialValue: name)
        case .none:
          _customAuth = State(initialValue: .none)
        }
        _customChatPath = State(initialValue: definition.chatCompletionsPath)
        _customModelsPath = State(initialValue: definition.modelsPath ?? "")
      }
      let hasCloudEndpointOverride =
        !existing.kind.isLocalServer
        && existing.kind != .openAICompatible
        && existing.baseURLOverride != nil
      let hasOpenRouterMetadata =
        !(existing.metadata["appTitle"] ?? "").isEmpty
        || !(existing.metadata["httpReferer"] ?? "").isEmpty
      _isAdvancedExpanded = State(
        initialValue: hasCloudEndpointOverride
          || hasOpenRouterMetadata
          || !existing.additionalHeaders.isEmpty
      )
    } else {
      let initial = initialKind ?? .anthropic
      // Built-in cloud providers inherit `kind.defaultEndpoint` when left empty
      // so we don't persist a redundant `baseURLOverride`.
      _baseURL = State(initialValue: "")
      _selectedModelID = State(initialValue: initial.seedModels.first?.id)
      _isAdvancedExpanded = State(initialValue: false)
    }
  }

  private var isCreate: Bool { existing == nil }

  private var currentAccount: ProviderAccount? {
    guard let existing else { return nil }
    return model.accounts.first { $0.id == existing.id } ?? existing
  }

  private var kind: ProviderKind { existing?.kind ?? selectedKind }

  private var isCustom: Bool { kind == .openAICompatible }

  private var isLocalServer: Bool { kind.isLocalServer }

  private var showsServerSection: Bool { isLocalServer || isCustom }

  private var draftAuthentication: ProviderAuthentication {
    switch customAuth {
    case .bearer: .bearer
    case .header: .header(name: customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines))
    case .none: .none
    }
  }

  /// For built-in kinds in edit mode, the account's derived definition supplies
  /// fixed wire defaults; for `.openAICompatible` (create or edit) and create
  /// mode, it is built from the live form fields.
  private var draftDefinition: ProviderDefinition {
    if let existing, !isCustom { return existing.definition }
    let endpoint = resolvedDraftEndpoint
    let chatPath = customChatPath.trimmingCharacters(in: .whitespacesAndNewlines)
    let modelsPath = customModelsPath.trimmingCharacters(in: .whitespacesAndNewlines)
    return kind.definition(
      providerID: existing?.providerID ?? kind.defaultProviderID ?? "custom",
      displayName: label.trimmingCharacters(in: .whitespacesAndNewlines),
      apiFamily: isCustom ? customAPIFamily.apiFamily : nil,
      baseURLOverride: endpoint,
      chatPath: chatPath,
      modelsPath: modelsPath.isEmpty ? nil : modelsPath,
      authentication: draftAuthentication,
      seedModelIDs: existing?.seedModelIDs ?? []
    )
    .withKind(kind)
  }

  private var trimmedCredential: String {
    credential.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var showsCredentialField: Bool {
    draftDefinition.authentication != .none
  }

  private var requiresCredential: Bool {
    draftDefinition.requiresCredential
  }

  private var hasStoredCredential: Bool {
    existing.map { model.credentialAccountIDs.contains($0.id) } ?? false
  }

  private var resolvedDraftEndpoint: URL? {
    let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
      let requiresExplicitURL =
        isCustom || (isLocalServer && (isCreate || existing?.baseURLOverride != nil))
      return requiresExplicitURL ? nil : kind.defaultEndpoint
    }
    guard let parsed = URL(string: trimmed),
      let scheme = parsed.scheme?.lowercased(),
      scheme == "https" || scheme == "http",
      let host = parsed.host, !host.isEmpty
    else { return nil }
    return kind.normalizedBaseURL(parsed)
  }

  private var showsPhysicalDeviceLoopbackWarning: Bool {
    #if targetEnvironment(simulator)
      return false
    #else
      let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let host = URL(string: trimmed)?.host else { return false }
      return ProviderHTTP.isLoopbackHost(host)
    #endif
  }

  private var headerValidationPolicy: HTTPHeaderValidationPolicy {
    .provider(kind: kind, authentication: draftDefinition.authentication)
  }

  private var hasInvalidAdditionalHeaders: Bool {
    AdditionalHeaderItem.hasValidationErrors(
      in: additionalHeaders,
      policy: headerValidationPolicy
    )
  }

  private var additionalHeadersDictionary: [String: String] {
    AdditionalHeaderItem.dictionary(from: additionalHeaders)
  }

  private var canSave: Bool {
    guard resolvedDraftEndpoint != nil else { return false }
    guard !hasInvalidAdditionalHeaders else { return false }
    if isCustom {
      guard !customChatPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        return false
      }
      if customAuth == .header,
        customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        return false
      }
    }
    if requiresCredential && isCreate, trimmedCredential.isEmpty {
      return false
    }
    let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
    if isCreate {
      if trimmedLabel.isEmpty, suggestedName.isEmpty {
        return false
      }
    } else if trimmedLabel.isEmpty {
      return false
    }
    let records = modelRecords
    if let existing {
      if records.isEmpty { return true }
      if let selectedModelID, records.contains(where: { $0.model.id == selectedModelID }) {
        return true
      }
      return selectedModelID == existing.defaultModelID
    }
    guard let selectedModelID else { return false }
    return records.contains { $0.model.id == selectedModelID }
  }

  private var hasCloudEndpointError: Bool {
    !showsServerSection
      && !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && resolvedDraftEndpoint == nil
  }

  private var hasAdvancedError: Bool {
    hasCloudEndpointError || hasInvalidAdditionalHeaders
  }

  private var advancedSummary: String {
    if hasAdvancedError { return "Needs attention" }
    var parts: [String] = []
    if !showsServerSection, !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      parts.append("Custom endpoint")
    }
    if kind.extraCredentialFields.contains(.appTitle),
      !appTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        || !httpReferer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      parts.append("Attribution")
    }
    if !additionalHeaders.isEmpty {
      parts.append(
        "\(additionalHeaders.count) \(additionalHeaders.count == 1 ? "header" : "headers")"
      )
    }
    if parts.isEmpty { return "Default" }
    if parts.count == 1 { return parts[0] }
    return "\(parts.count) configured"
  }

  var body: some View {
    Form {
      if isCreate {
        createIdentitySection
        connectionSection
        modelSection
        advancedSection
      } else {
        editIdentitySection
        connectionSection
        modelSection
        advancedSection
        deleteSection
      }
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle(isCreate ? "Add Connection" : "Edit Connection")
    .navigationBarTitleDisplayMode(.inline)
    .interactiveDismissDisabled(isSaving || hasDirtyChanges)
    .navigationBarBackButtonHidden(isSaving || (!isCreate && hasDirtyChanges))
    .toolbar {
      if isCreate {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { requestDismiss() }
        }
      } else if hasDirtyChanges {
        ToolbarItem(placement: .topBarLeading) {
          Button("Back", systemImage: "chevron.backward") {
            requestDismiss()
          }
          .disabled(isSaving)
        }
      }
      ToolbarItem(placement: .confirmationAction) {
        Button("Save") { save() }
          .disabled(isSaving || !canSave || (!isCreate && !hasDirtyChanges))
      }
    }
    .navigationDestination(isPresented: $showModelPicker) {
      modelPickerDestination(autoFocusManualInput: focus == .model)
    }
    .alert("Unsaved Changes", isPresented: $showDiscardChangesAlert) {
      Button("Discard Changes", role: .destructive) {
        dismiss()
      }
      if canSave {
        Button("Save") {
          save()
        }
      }
      Button("Keep Editing", role: .cancel) {}
    } message: {
      Text(
        canSave
          ? "You have unsaved changes to this connection. Do you want to save them before leaving?"
          : "You have unsaved changes to this connection that will be lost if you leave."
      )
    }
    .alert(
      "Connection Error",
      isPresented: Binding(
        get: { model.errorMessage != nil },
        set: { if !$0 { model.errorMessage = nil } }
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
    ) {
      isDirty = true
    }
    .confirmationDialog("Delete this connection?", isPresented: $showDelete) {
      Button("Delete Connection", role: .destructive) {
        guard let id = existing?.id else { return }
        isSaving = true
        Task { @MainActor in
          defer { isSaving = false }
          await model.deleteAccount(id)
          if !model.accounts.contains(where: { $0.id == id }) {
            dismiss()
          }
        }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "This removes the saved connection settings and API key from Keychain. Your existing chats will not be deleted."
      )
    }
    .onAppear {
      // Pre-fill the name with the suggestion without marking the form dirty.
      if isCreate, !didEditName {
        applySuggestedLabel()
      }
      switch focus {
      case .apiKey:
        focusedField = .apiKey
      case .model:
        showModelPicker = true
      case nil:
        break
      }
    }
    .onChange(of: discoveryInput) { _, _ in invalidateDiscovery() }
    .onChange(of: selectedModelID) { _, _ in
      if suppressNextModelTestInvalidation {
        suppressNextModelTestInvalidation = false
        return
      }
      invalidateConnectionTest()
    }
    .onChange(of: hasAdvancedError) { _, hasError in
      if hasError && !isAdvancedExpanded {
        withAnimation(.snappy(duration: 0.22)) {
          isAdvancedExpanded = true
        }
      }
    }
    .onChange(of: additionalHeaders.count) { oldCount, newCount in
      if newCount > oldCount && !isAdvancedExpanded {
        withAnimation(.snappy(duration: 0.22)) {
          isAdvancedExpanded = true
        }
      }
    }
    .onChange(of: selectedKind) { _, newValue in
      guard isCreate else { return }
      handleSelectedKindChange(to: newValue)
    }
    .onDisappear { cancelPreviewTasks() }
    .disabled(isSaving)
  }

  // MARK: - Sections

  private var editIdentitySection: some View {
    Section {
      HStack(spacing: 12) {
        ConnectionProviderMark(
          definition: isCustom ? draftDefinition : currentAccount?.definition,
          size: 38
        )
        VStack(alignment: .leading, spacing: 3) {
          TextField(isCustom ? "Server name" : suggestedName, text: $label)
            .font(.body.weight(.semibold))
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .onChange(of: label) { _, newValue in
              handleLabelChange(newValue)
            }
          HStack(spacing: 6) {
            Text(isCustom ? "Custom (OpenAI-Compatible)" : kind.displayName)
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
              .lineLimit(1)
            if let id = existing?.id, model.accounts.count > 1, model.isDefaultAccount(id) {
              Text("Default")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.accentColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(theme.accentColor.opacity(0.14), in: Capsule())
            }
          }
        }
      }
      .padding(.vertical, 2)

      Toggle("Enabled", isOn: $isEnabled)
        .onChange(of: isEnabled) { _, _ in isDirty = true }
    }
    .listRowBackground(theme.surfaceColor)
  }

  private var createIdentitySection: some View {
    Section {
      NavigationLink {
        ConnectionProviderPickerView(selection: $selectedKind)
      } label: {
        HStack(spacing: 12) {
          ConnectionProviderMark(kind: selectedKind, size: 34)
          VStack(alignment: .leading, spacing: 2) {
            Text(selectedKind.pickerTitle)
              .font(.body.weight(.medium))
              .foregroundStyle(theme.primaryForegroundColor)
              .lineLimit(1)
            if let subtitle = selectedKind.pickerSubtitle {
              Text(subtitle)
                .font(.caption)
                .foregroundStyle(theme.secondaryForegroundColor)
                .lineLimit(1)
            }
          }
        }
        .padding(.vertical, 2)
      }
      .accessibilityLabel("Provider")
      .accessibilityValue(selectedKind.pickerTitle)

      LabeledContent("Name") {
        TextField(isCustom ? "Server name" : suggestedName, text: $label)
          .multilineTextAlignment(.trailing)
          .textInputAutocapitalization(.words)
          .autocorrectionDisabled()
          .onChange(of: label) { _, newValue in
            handleLabelChange(newValue)
          }
      }
    } header: {
      Text("Provider")
    }
    .listRowBackground(theme.surfaceColor)
  }

  private func handleLabelChange(_ newValue: String) {
    if isApplyingSuggestedLabel {
      isApplyingSuggestedLabel = false
      return
    }
    isDirty = true
    if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      didEditName = false
    } else {
      didEditName = (newValue != suggestedName)
    }
  }

  private func handleSelectedKindChange(to newValue: ProviderKind) {
    invalidateDiscovery()
    baseURL = ""
    credential = ""
    isDraftCredentialVisible = false
    clearCredential = false
    additionalHeaders = []
    headerEditorTarget = nil
    appTitle = ""
    httpReferer = ""
    customAPIFamily = .chatCompletions
    customAuth = .bearer
    customHeaderName = "X-API-Key"
    customChatPath = "/chat/completions"
    customModelsPath = "/models"
    manualModels = []
    removedManualModelIDs = []
    selectedModelID = newValue.seedModels.first?.id
    if !didEditName { applySuggestedLabel() }
    isDirty = true
  }

  private var localServerPlaceholder: String {
    switch kind {
    case .ollama: "http://192.168.1.x:11434/v1"
    case .lmStudio: "http://192.168.1.x:1234/v1"
    default: "http://192.168.1.x:11434/v1"
    }
  }

  private var localServerHint: String {
    switch kind {
    case .ollama: "Enable 'Expose Ollama to the network' in Ollama settings."
    case .lmStudio: "Enable 'Serve on Local Network' in LM Studio's Developer tab."
    default: "HTTPS is required for internet hosts; HTTP is allowed for local and LAN hosts."
    }
  }

  private var connectionSectionFooter: String? {
    if isLocalServer { return localServerHint }
    if isCustom {
      return "HTTPS is required for internet hosts; HTTP is allowed for local and LAN addresses."
    }
    if isCreate && showsCredentialField {
      return "API keys are stored securely in Keychain."
    }
    return nil
  }

  private var connectionSection: some View {
    Section {
      if isLocalServer {
        localServerRows
      } else if isCustom {
        customWireRows
      }

      credentialRows
      testConnectionButton
      connectionTestStatusRow
      if connectionTestState == .idle,
        hasValidPreviewCredentialsAndEndpoint,
        previewTargetModelID == nil,
        draftDefinition.modelsPath == nil
      {
        Text("Select or enter a model ID below to test this connection.")
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    } header: {
      Text("Connection")
    } footer: {
      if let footer = connectionSectionFooter {
        Text(footer)
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    }
    .listRowBackground(theme.surfaceColor)
  }

  @ViewBuilder
  private var localServerRows: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Server URL")
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
      TextField(localServerPlaceholder, text: $baseURL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .keyboardType(.URL)
        .onChange(of: baseURL) { _, _ in isDirty = true }
    }
    .padding(.vertical, 2)
    if !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      resolvedDraftEndpoint == nil
    {
      Label(
        "Enter a valid URL starting with http:// or https://.",
        systemImage: "exclamationmark.triangle.fill"
      )
      .font(.caption)
      .foregroundStyle(.red)
    }
    if showsPhysicalDeviceLoopbackWarning {
      loopbackWarningLabel
    }
  }

  @ViewBuilder
  private var customWireRows: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Server URL")
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
      TextField("https://example.com/v1", text: $baseURL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .keyboardType(.URL)
        .onChange(of: baseURL) { _, _ in isDirty = true }
    }
    .padding(.vertical, 2)
    if !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      resolvedDraftEndpoint == nil
    {
      Label(
        "Enter a valid URL starting with http:// or https://.",
        systemImage: "exclamationmark.triangle.fill"
      )
      .font(.caption)
      .foregroundStyle(.red)
    }
    if showsPhysicalDeviceLoopbackWarning {
      loopbackWarningLabel
    }
    Picker("Authentication", selection: $customAuth) {
      ForEach(AuthenticationChoice.allCases) { choice in
        Text(choice.title).tag(choice)
      }
    }
    .onChange(of: customAuth) { _, newValue in
      isDirty = true
      if newValue == .none {
        credential = ""
        isDraftCredentialVisible = false
        replaceCredential = false
      }
    }
    if customAuth == .header {
      LabeledContent("Header") {
        TextField("X-API-Key", text: $customHeaderName)
          .multilineTextAlignment(.trailing)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .onChange(of: customHeaderName) { _, _ in isDirty = true }
      }
    }
    Picker("API Format", selection: $customAPIFamily) {
      ForEach(CustomAPIFamilyChoice.allCases) { choice in
        Text(choice.title).tag(choice)
      }
    }
    .onChange(of: customAPIFamily) { oldValue, newValue in
      isDirty = true
      let trimmed = customChatPath.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty || trimmed == oldValue.defaultPath {
        customChatPath = newValue.defaultPath
      }
    }
    LabeledContent(customAPIFamily == .responses ? "Responses Path" : "Chat Path") {
      TextField(customAPIFamily.defaultPath, text: $customChatPath)
        .font(.callout.monospaced())
        .multilineTextAlignment(.trailing)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onChange(of: customChatPath) { _, _ in isDirty = true }
    }
    LabeledContent("Models Path") {
      TextField("Optional", text: $customModelsPath)
        .font(.callout.monospaced())
        .multilineTextAlignment(.trailing)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onChange(of: customModelsPath) { _, _ in isDirty = true }
    }
  }

  private var loopbackWarningLabel: some View {
    Label(
      "localhost refers to this device. Use your computer's LAN IP or .local hostname instead.",
      systemImage: "exclamationmark.triangle"
    )
    .font(.caption)
    .foregroundStyle(.orange)
  }

  private var testConnectionButton: some View {
    Button {
      runPreSaveConnectionTest()
    } label: {
      HStack {
        Label("Test Connection", systemImage: "network")
        Spacer()
        if connectionTestState == .testing {
          ProgressView().controlSize(.small)
        }
      }
    }
    .disabled(!canTestConnection)
  }

  @ViewBuilder
  private var connectionTestStatusRow: some View {
    switch connectionTestState {
    case .idle:
      EmptyView()
    case .testing:
      Text("Testing connection…")
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor)
    case .connectedVerified(let verifiedModelID):
      Label("Connected — verified with \(verifiedModelID)", systemImage: "checkmark.circle.fill")
        .font(.caption)
        .foregroundStyle(.green)
        .fixedSize(horizontal: false, vertical: true)
    case .connectedNoModels:
      Label(
        "Connected — server reachable, no models installed yet",
        systemImage: "checkmark.circle.fill"
      )
      .font(.caption)
      .foregroundStyle(.green)
      .fixedSize(horizontal: false, vertical: true)
    case .failed(let message):
      Label(message, systemImage: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.orange)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  @ViewBuilder
  private var credentialRows: some View {
    if isCreate {
      if showsCredentialField {
        credentialField
        if let keyURL = StarterProviderGuide.keyURL(for: kind) {
          Button {
            BYOKAppAnalytics.track(
              .starterPreviewGetKeyOpened,
              dimension: .init(providerKind: kind)
            )
            openURL(keyURL)
          } label: {
            HStack {
              Label("Get \(kind.displayName) API Key", systemImage: "arrow.up.right.square")
              Spacer()
              Text("1. Create key → 2. Paste above")
                .font(.caption)
                .foregroundStyle(theme.secondaryForegroundColor)
            }
          }
          .tint(theme.accentColor)
        }
      } else {
        Label("No API key required", systemImage: "checkmark.shield")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    } else if showsCredentialField {
      if hasStoredCredential && !replaceCredential && !clearCredential {
        HStack(spacing: 12) {
          Image(systemName: "checkmark.shield.fill")
            .foregroundStyle(theme.secondaryForegroundColor)
          VStack(alignment: .leading, spacing: 3) {
            Text(requiresCredential ? "API Key" : "API Key (Optional)")
              .font(.system(size: 15, weight: .medium))
            Text(storedCredentialSubtitle)
              .font(.caption)
              .foregroundStyle(revealFailed ? .orange : theme.secondaryForegroundColor)
              .lineLimit(1)
          }
          Spacer(minLength: 8)
          Button {
            toggleReveal()
          } label: {
            if isRevealingCredential {
              ProgressView()
                .controlSize(.small)
                .frame(width: 36, height: 36)
            } else {
              Image(systemName: revealedCredential == nil ? "eye" : "eye.slash")
                .frame(width: 36, height: 36)
            }
          }
          .buttonStyle(.plain)
          .disabled(isRevealingCredential)
          .accessibilityLabel(revealedCredential == nil ? "Reveal API key" : "Hide API key")
        }

        Button("Replace API Key") {
          replaceCredential = true
          clearCredential = false
          revealedCredential = nil
          revealFailed = false
          isDraftCredentialVisible = false
          focusedField = .apiKey
        }

        if !requiresCredential {
          Button("Remove API Key", role: .destructive) {
            clearCredential = true
            replaceCredential = false
            credential = ""
            revealedCredential = nil
            revealFailed = false
            isDraftCredentialVisible = false
            isDirty = true
          }
        }
      } else {
        credentialField
        if hasStoredCredential && clearCredential {
          Text("Saved API key will be removed when you tap Save.")
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
          Button("Keep Saved Key") {
            clearCredential = false
            credential = ""
            isDraftCredentialVisible = false
          }
        } else if hasStoredCredential && replaceCredential {
          Text("Leave blank to keep your saved key.")
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
          Button("Keep Saved Key") {
            replaceCredential = false
            credential = ""
            isDraftCredentialVisible = false
          }
        }
      }
    } else {
      Label("No API key required", systemImage: "checkmark.shield")
        .foregroundStyle(theme.secondaryForegroundColor)
      if hasStoredCredential {
        Text("Saved API key will be removed when you tap Save.")
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    }
  }

  private var storedCredentialSubtitle: String {
    if revealFailed { return "Unable to read saved key from Keychain" }
    return revealedCredential == nil ? "Saved securely in Keychain" : maskedSummary
  }

  @ViewBuilder
  private var credentialField: some View {
    let placeholder =
      !requiresCredential
      ? (hasStoredCredential && replaceCredential ? "New API key (optional)" : "Optional API key")
      : (hasStoredCredential ? "New API key" : "Paste your API key")
    HStack(spacing: 8) {
      Group {
        if isDraftCredentialVisible {
          TextField(placeholder, text: $credential)
        } else {
          SecureField(placeholder, text: $credential)
        }
      }
      .focused($focusedField, equals: .apiKey)
      .textInputAutocapitalization(.never)
      .autocorrectionDisabled()
      .onChange(of: credential) { _, newValue in
        if !newValue.isEmpty { clearCredential = false }
        isDirty = true
      }

      if !credential.isEmpty {
        Button {
          isDraftCredentialVisible.toggle()
        } label: {
          Image(systemName: isDraftCredentialVisible ? "eye.slash" : "eye")
            .foregroundStyle(theme.secondaryForegroundColor)
            .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDraftCredentialVisible ? "Hide API key" : "Show API key")
      }
    }
  }

  private var maskedSummary: String {
    guard let value = revealedCredential else { return "" }
    if value.count > 8 {
      return "\(value.prefix(4))···\(value.suffix(4))  (\(value.count) chars)"
    }
    if value.count > 2 {
      return "\(value.prefix(1))···\(value.suffix(1))  (\(value.count) chars)"
    }
    return "•••  (\(value.count) \(value.count == 1 ? "char" : "chars"))"
  }

  private func toggleReveal() {
    if revealedCredential != nil {
      revealedCredential = nil
      revealFailed = false
      return
    }
    guard let id = existing?.id else { return }
    isRevealingCredential = true
    revealFailed = false
    Task { @MainActor in
      defer { isRevealingCredential = false }
      let secret = await model.revealCredential(accountID: id)
      revealedCredential = secret
      revealFailed = (secret == nil)
    }
  }

  private var modelSection: some View {
    Section {
      modelSelectionRow

      if draftDefinition.modelsPath != nil {
        Button {
          fetchModels()
        } label: {
          HStack {
            Label("Fetch Models", systemImage: "arrow.clockwise")
            Spacer()
            if discoveryState == .loading {
              ProgressView().controlSize(.small)
            }
            if let discoveredModels {
              Text("\(discoveredModels.count)").foregroundStyle(theme.secondaryForegroundColor)
            }
          }
        }
        .disabled(!canFetchModels)
      }

      modelDiscoveryStatusRow
    } header: {
      Text("Models")
    }
    .listRowBackground(theme.surfaceColor)
  }

  @ViewBuilder
  private var modelDiscoveryStatusRow: some View {
    switch discoveryState {
    case .idle:
      EmptyView()
    case .loading:
      Text("Fetching models…")
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor)
    case .loaded(let count):
      if count == 0 {
        Label(
          "No models returned. Tap Default Model to enter a model ID manually.",
          systemImage: "exclamationmark.triangle"
        )
        .font(.caption)
        .foregroundStyle(.orange)
        .fixedSize(horizontal: false, vertical: true)
      } else {
        Label(
          "Fetched \(count) \(count == 1 ? "model" : "models")",
          systemImage: "checkmark.circle.fill"
        )
        .font(.caption)
        .foregroundStyle(theme.accentColor)
      }
    case .failed(let message):
      Label(message, systemImage: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.orange)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var keyAvailableForDiscovery: Bool {
    !trimmedCredential.isEmpty || (hasStoredCredential && !clearCredential)
  }

  private var hasValidPreviewCredentialsAndEndpoint: Bool {
    guard resolvedDraftEndpoint != nil, !hasInvalidAdditionalHeaders else { return false }
    if isCustom {
      guard !customChatPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        return false
      }
      if customAuth == .header,
        customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        return false
      }
    }
    if requiresCredential && !keyAvailableForDiscovery {
      return false
    }
    return true
  }

  private var previewTargetModelID: ModelID? {
    selectedModelID ?? modelRecords.first?.model.id
  }

  private var canFetchModels: Bool {
    discoveryState != .loading
      && hasValidPreviewCredentialsAndEndpoint
      && draftDefinition.modelsPath != nil
  }

  private var canTestConnection: Bool {
    connectionTestState != .testing
      && hasValidPreviewCredentialsAndEndpoint
      && (previewTargetModelID != nil || draftDefinition.modelsPath != nil)
  }

  private var modelSelection: Binding<ModelID?> {
    Binding(
      get: { selectedModelID },
      set: {
        selectedModelID = $0
        isDirty = true
      }
    )
  }

  private func modelPickerDestination(autoFocusManualInput: Bool = false) -> some View {
    ConnectionModelPickerView(
      records: modelRecords,
      selection: modelSelection,
      removedManualModelIDs: $removedManualModelIDs,
      autoFocusManualInput: autoFocusManualInput || modelRecords.isEmpty,
      onAddManual: addManualModel,
      onRemoveManual: stageManualRemoval
    )
  }

  private var modelSelectionRow: some View {
    let records = modelRecords
    return NavigationLink {
      modelPickerDestination()
    } label: {
      LabeledContent("Default Model") {
        VStack(alignment: .trailing, spacing: 2) {
          Text(selectedModelTitle)
            .foregroundStyle(theme.secondaryForegroundColor)
            .lineLimit(1)
          Text(records.isEmpty ? "Enter model ID" : "\(records.count) available")
            .font(.caption2)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      }
    }
  }

  private var selectedModelTitle: String {
    if let match = modelRecords.first(where: { $0.model.id == selectedModelID }) {
      return match.model.displayName
    }
    if let selectedModelID, let existing,
      let hidden = model.models(for: existing.id, includeHidden: true).first(where: {
        $0.model.id == selectedModelID
      })
    {
      return hidden.isHidden ? "\(hidden.model.displayName) (Hidden)" : hidden.model.displayName
    }
    if let selectedModelID {
      return selectedModelID.rawValue
    }
    return "Choose model"
  }

  private var modelRecords: [AccountModelRecord] {
    let stored = existing.map { model.models(for: $0.id, includeHidden: true) } ?? []
    var records: [ModelID: AccountModelRecord] = [:]
    let catalog = discoveredModels ?? (isCreate ? kind.seedModels : [])
    for record in stored where discoveredModels == nil || record.isManual {
      records[record.model.id] = record
    }
    for value in catalog {
      if var existingRecord = stored.first(where: { $0.model.id == value.id }) {
        existingRecord.model = value.mergingCapabilities(from: existingRecord.model)
        existingRecord.isAvailable = true
        records[value.id] = existingRecord
      } else {
        records[value.id] = AccountModelRecord(accountID: existing?.id ?? "", model: value)
      }
    }
    for value in manualModels {
      if var record = records[value.id] {
        record.isAvailable = true
        record.isHidden = false
        records[value.id] = record
      } else {
        records[value.id] = AccountModelRecord(
          accountID: existing?.id ?? "", model: value, isManual: true)
      }
    }
    return records.values.filter {
      $0.isAvailable && !$0.isHidden && !removedManualModelIDs.contains($0.model.id)
    }.sorted {
      if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
      return $0.model.displayName.localizedCaseInsensitiveCompare($1.model.displayName)
        == .orderedAscending
    }
  }

  private func addManualModel(_ rawID: String) {
    let value = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }
    let id = ModelID(rawValue: value)
    removedManualModelIDs.remove(id)
    if !manualModels.contains(where: { $0.id == id }) {
      manualModels.append(ProviderModel(
        providerID: existing?.providerID ?? kind.defaultProviderID ?? "custom",
        id: id, displayName: value))
    }
    selectedModelID = id
    isDirty = true
  }

  private func stageManualRemoval(_ id: ModelID) {
    let inDraft = manualModels.contains { $0.id == id }
    let storedManual = existing.map { account in
      model.models(for: account.id, includeHidden: true).contains {
        $0.model.id == id && $0.isManual
      }
    } ?? false
    guard inDraft || storedManual else { return }
    manualModels.removeAll { $0.id == id }
    if storedManual { removedManualModelIDs.insert(id) }
    if selectedModelID == id { selectedModelID = modelRecords.first?.model.id }
    isDirty = true
  }

  private var advancedSection: some View {
    Section {
      Button {
        withAnimation(.snappy(duration: 0.22)) {
          isAdvancedExpanded.toggle()
        }
      } label: {
        HStack(spacing: 8) {
          Text("Advanced")
            .foregroundStyle(theme.primaryForegroundColor)
          Spacer(minLength: 8)
          if hasAdvancedError {
            Image(systemName: "exclamationmark.triangle.fill")
              .font(.caption)
              .foregroundStyle(.red)
              .accessibilityLabel("Advanced configuration error")
          }
          Text(advancedSummary)
            .font(.subheadline)
            .foregroundStyle(hasAdvancedError ? Color.red : theme.secondaryForegroundColor)
          Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
            .rotationEffect(.degrees(isAdvancedExpanded ? 90 : 0))
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityValue(
        isAdvancedExpanded ? "Expanded, \(advancedSummary)" : "Collapsed, \(advancedSummary)"
      )

      if isAdvancedExpanded {
        if !showsServerSection {
          endpointOverrideRows
        }

        if kind.extraCredentialFields.contains(.appTitle) {
          openRouterMetadataRows
        }

        AdditionalHeadersRows(
          headers: $additionalHeaders,
          policy: headerValidationPolicy,
          editorTarget: $headerEditorTarget
        ) {
          isDirty = true
        }
      }
    } footer: {
      if let auditFooter = auditMetadataFooter {
        Text(auditFooter)
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    }
    .listRowBackground(theme.surfaceColor)
  }

  @ViewBuilder
  private var endpointOverrideRows: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Endpoint Override")
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
      HStack(spacing: 8) {
        TextField(endpointPlaceholder, text: $baseURL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.URL)
          .onChange(of: baseURL) { _, _ in isDirty = true }

        if !baseURL.isEmpty {
          Button {
            baseURL = ""
            isDirty = true
          } label: {
            Image(systemName: "xmark.circle.fill")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Reset endpoint to default")
        }
      }
    }
    .padding(.vertical, 2)

    if hasCloudEndpointError {
      Label(
        "Enter a valid URL starting with https:// or http://.",
        systemImage: "exclamationmark.triangle.fill"
      )
      .font(.caption)
      .foregroundStyle(.red)
    }
  }

  @ViewBuilder
  private var openRouterMetadataRows: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("App Title")
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
      TextField("BYOKchat", text: $appTitle)
        .onChange(of: appTitle) { _, _ in isDirty = true }
    }
    .padding(.vertical, 2)

    VStack(alignment: .leading, spacing: 6) {
      Text("HTTP Referer")
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
      TextField("Optional", text: $httpReferer)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .keyboardType(.URL)
        .onChange(of: httpReferer) { _, _ in isDirty = true }
    }
    .padding(.vertical, 2)
  }

  private var auditMetadataFooter: String? {
    guard !isCreate, let account = currentAccount else { return nil }
    let created = account.createdAt.formatted(date: .abbreviated, time: .shortened)
    let updated = account.updatedAt.formatted(date: .abbreviated, time: .shortened)
    return "Created \(created) · Updated \(updated)"
  }

  private func applySuggestedLabel() {
    let target = suggestedName
    guard label != target else { return }
    isApplyingSuggestedLabel = true
    label = target
  }

  /// The provider-named suggestion with collision handling. Custom servers
  /// require the user to name the connection explicitly.
  private var suggestedName: String {
    if isCreate {
      return model.autoName(for: kind)
    }
    return existing?.label ?? ""
  }

  private var endpointPlaceholder: String {
    if isCustom { return "Endpoint (required)" }
    return kind.defaultEndpoint?.absoluteString ?? "Provider default"
  }

  private var deleteSection: some View {
    Section {
      Button("Delete Connection", systemImage: "trash", role: .destructive) {
        showDelete = true
      }
    }
    .listRowBackground(theme.surfaceColor)
  }

  // MARK: - Actions

  /// Raw form values identify the exact discovery request without storing keys
  /// outside this view. Changes cancel the request and invalidate its rates.
  private struct DiscoveryInput: Equatable {
    let kind: ProviderKind
    let endpoint: String
    let credential: String
    let clearCredential: Bool
    let headers: [String: String]
    let appTitle: String
    let referer: String
    let apiFamily: CustomAPIFamilyChoice
    let chatPath: String
    let modelsPath: String
    let auth: AuthenticationChoice
    let headerName: String
  }

  private var discoveryInput: DiscoveryInput {
    DiscoveryInput(
      kind: kind, endpoint: baseURL, credential: credential, clearCredential: clearCredential,
      headers: additionalHeadersDictionary, appTitle: appTitle, referer: httpReferer,
      apiFamily: customAPIFamily, chatPath: customChatPath, modelsPath: customModelsPath,
      auth: customAuth, headerName: customHeaderName)
  }

  private var draftMetadata: [String: String] {
    var metadata = existing?.metadata ?? [:]
    if kind.extraCredentialFields.contains(.appTitle) {
      let title = appTitle.trimmingCharacters(in: .whitespacesAndNewlines)
      let referer = httpReferer.trimmingCharacters(in: .whitespacesAndNewlines)
      metadata["appTitle"] = title.isEmpty ? nil : title
      metadata["httpReferer"] = referer.isEmpty ? nil : referer
    }
    return metadata
  }

  private func cancelPreviewTasks() {
    discoveryTask?.cancel()
    discoveryTask = nil
    discoveryID = nil
    connectionTestTask?.cancel()
    connectionTestTask = nil
    connectionTestID = nil
  }

  private func invalidateDiscovery() {
    cancelPreviewTasks()
    discoveredModels = nil
    discoveryState = .idle
    connectionTestState = .idle
  }

  private func invalidateConnectionTest() {
    connectionTestTask?.cancel()
    connectionTestTask = nil
    connectionTestID = nil
    connectionTestState = .idle
  }

  private func makePreviewResolvedAccount() throws -> (ResolvedProviderAccount, ProviderAccountID?) {
    guard let endpoint = resolvedDraftEndpoint else {
      throw ProviderError.invalidRequest("Enter a valid server URL first.")
    }
    let headers = try AdditionalHeaderItem.validatedDictionary(
      from: additionalHeaders,
      policy: headerValidationPolicy
    )
    let definition = draftDefinition
    let previewLabel = label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      ? (suggestedName.isEmpty ? "Custom" : suggestedName)
      : label
    let resolved = ResolvedProviderAccount(
      kind: kind, id: existing?.id ?? "", providerID: existing?.providerID ?? definition.id,
      label: previewLabel,
      apiKey: trimmedCredential.isEmpty ? nil : trimmedCredential,
      baseURLOverride: endpoint, additionalHeaders: headers, metadata: draftMetadata,
      apiFamily: isCustom ? customAPIFamily.apiFamily : nil,
      chatCompletionsPath: isCustom
        ? customChatPath.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
      modelsPath: isCustom ? definition.modelsPath : nil,
      authChoice: isCustom ? definition.authentication : nil,
      seedModelIDs: existing?.seedModelIDs ?? [])
    let storedCredentialID = (clearCredential || (isCustom && customAuth == .none)) ? nil : existing?.id
    return (resolved, storedCredentialID)
  }

  private func runPreSaveConnectionTest() {
    let initialTargetModelID = previewTargetModelID
    let canDiscoverModelFirst = draftDefinition.modelsPath != nil
    guard initialTargetModelID != nil || canDiscoverModelFirst else {
      connectionTestState = .failed("Select or add a model first to test this connection.")
      return
    }
    let resolved: ResolvedProviderAccount
    let storedCredentialID: ProviderAccountID?
    do {
      (resolved, storedCredentialID) = try makePreviewResolvedAccount()
    } catch {
      connectionTestState = .failed(error.localizedDescription)
      return
    }
    let input = discoveryInput
    let requestID = UUID()
    connectionTestTask?.cancel()
    connectionTestID = requestID
    connectionTestState = .testing
    connectionTestTask = Task { @MainActor in
      defer {
        if connectionTestID == requestID {
          connectionTestTask = nil
        }
      }
      var testedModelID = initialTargetModelID
      do {
        if testedModelID == nil {
          let models = try await model.previewModels(
            for: resolved,
            storedCredentialAccountID: storedCredentialID
          )
          guard !Task.isCancelled, connectionTestID == requestID, discoveryInput == input else {
            return
          }
          discoveredModels = models
          discoveryState = .loaded(modelCount: models.count)
          isDirty = true
          guard let discoveredTarget = modelRecords.first?.model.id else {
            connectionTestState = .connectedNoModels
            return
          }
          if selectedModelID != discoveredTarget {
            suppressNextModelTestInvalidation = true
            selectedModelID = discoveredTarget
          }
          testedModelID = discoveredTarget
        }
        guard let targetModelID = testedModelID else { return }
        try await model.testConnectionPreview(
          for: resolved,
          modelID: targetModelID,
          storedCredentialAccountID: storedCredentialID
        )
        guard !Task.isCancelled, connectionTestID == requestID, discoveryInput == input,
          previewTargetModelID == targetModelID
        else { return }
        connectionTestState = .connectedVerified(modelID: targetModelID.rawValue)
      } catch {
        guard !Task.isCancelled, connectionTestID == requestID, discoveryInput == input else {
          return
        }
        if let targetModelID = testedModelID, previewTargetModelID != targetModelID {
          return
        }
        connectionTestState = .failed("Connection failed: \(error.localizedDescription)")
      }
    }
  }

  private func fetchModels() {
    let resolved: ResolvedProviderAccount
    let storedCredentialID: ProviderAccountID?
    do {
      (resolved, storedCredentialID) = try makePreviewResolvedAccount()
    } catch {
      discoveryState = .failed(error.localizedDescription)
      return
    }
    let input = discoveryInput
    let requestID = UUID()
    discoveryTask?.cancel()
    discoveryID = requestID
    discoveryState = .loading
    discoveryTask = Task { @MainActor in
      defer {
        if discoveryID == requestID {
          discoveryTask = nil
        }
      }
      do {
        let models = try await model.previewModels(
          for: resolved, storedCredentialAccountID: storedCredentialID)
        guard !Task.isCancelled, discoveryID == requestID, discoveryInput == input else { return }
        discoveredModels = models
        isDirty = true
        discoveryState = .loaded(modelCount: models.count)
        if !modelRecords.contains(where: { $0.model.id == selectedModelID }) {
          selectedModelID = modelRecords.first?.model.id
        }
      } catch {
        guard !Task.isCancelled, discoveryID == requestID, discoveryInput == input else { return }
        discoveryState = .failed("Model discovery failed: \(error.localizedDescription)")
      }
    }
  }

  private var hasDirtyChanges: Bool {
    let resolvedModelID = selectedModelID
    let manualIDs = manualModels.map { $0.id.rawValue }
    let sanitizedCredential = (isCustom && customAuth == .none) ? "" : trimmedCredential
    let shouldClearCredential =
      (clearCredential || (isCustom && customAuth == .none)) && sanitizedCredential.isEmpty
    let trimmedBaseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    let persistedBaseURL = normalizedCloudBaseURL(trimmedBaseURL)
    let effectiveRemoved = removedManualModelIDs.subtracting(
      Set(manualIDs.map(ModelID.init(rawValue:)))
    )

    if let existing {
      let latest = currentAccount ?? existing
      let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
      let finalLabel = trimmedLabel.isEmpty ? suggestedName : trimmedLabel
      if hasInvalidAdditionalHeaders { return true }
      return hasUnsavedChanges(
        against: latest,
        finalLabel: finalLabel,
        persistedBaseURL: persistedBaseURL,
        parsedHeaders: additionalHeadersDictionary,
        metadata: draftMetadata,
        sanitizedCredential: sanitizedCredential,
        shouldClearCredential: shouldClearCredential,
        resolvedModelID: resolvedModelID,
        manualIDs: manualIDs,
        effectiveRemoved: effectiveRemoved,
        preview: discoveredModels
      )
    }

    if didEditName { return true }
    if !sanitizedCredential.isEmpty { return true }
    if !trimmedBaseURL.isEmpty { return true }
    if !additionalHeaders.isEmpty { return true }
    if !appTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
    if !httpReferer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
    if !manualIDs.isEmpty || discoveredModels != nil { return true }
    if selectedModelID != kind.seedModels.first?.id { return true }
    if isCustom {
      if customAuth != .bearer { return true }
      if customChatPath.trimmingCharacters(in: .whitespacesAndNewlines) != "/chat/completions" {
        return true
      }
      if customModelsPath.trimmingCharacters(in: .whitespacesAndNewlines) != "/models" {
        return true
      }
    }
    return false
  }

  private func requestDismiss() {
    if hasDirtyChanges {
      showDiscardChangesAlert = true
    } else {
      dismiss()
    }
  }

  private func normalizedCloudBaseURL(_ trimmedBaseURL: String) -> String {
    guard !isCustom && !isLocalServer else { return trimmedBaseURL }
    guard !trimmedBaseURL.isEmpty else { return "" }
    let defaultString = kind.defaultEndpoint?.absoluteString
    let withoutTrailingSlash =
      trimmedBaseURL.hasSuffix("/") ? String(trimmedBaseURL.dropLast()) : trimmedBaseURL
    if trimmedBaseURL == defaultString || withoutTrailingSlash == defaultString {
      return ""
    }
    return trimmedBaseURL
  }

  private func hasUnsavedChanges(
    against existing: ProviderAccount,
    finalLabel: String,
    persistedBaseURL: String,
    parsedHeaders: [String: String],
    metadata: [String: String],
    sanitizedCredential: String,
    shouldClearCredential: Bool,
    resolvedModelID: ModelID?,
    manualIDs: [String],
    effectiveRemoved: Set<ModelID>,
    preview: [ProviderModel]?
  ) -> Bool {
    if finalLabel != existing.label { return true }
    if isEnabled != existing.isEnabled { return true }
    if persistedBaseURL != (existing.baseURLOverride?.absoluteString ?? "") { return true }
    if parsedHeaders != existing.additionalHeaders { return true }
    if metadata != existing.metadata { return true }
    if !sanitizedCredential.isEmpty || (shouldClearCredential && hasStoredCredential) { return true }
    if resolvedModelID != existing.defaultModelID { return true }
    if preview != nil || !manualIDs.isEmpty || !effectiveRemoved.isEmpty { return true }
    if isCustom {
      let existingDef = existing.definition
      let trimmedChat = customChatPath.trimmingCharacters(in: .whitespacesAndNewlines)
      let trimmedModels = customModelsPath.trimmingCharacters(in: .whitespacesAndNewlines)
      let normalizedModels: String? = trimmedModels.isEmpty ? nil : trimmedModels
      if customAPIFamily.apiFamily != existingDef.apiFamily { return true }
      if trimmedChat != existingDef.chatCompletionsPath { return true }
      if normalizedModels != existingDef.modelsPath { return true }
      if draftAuthentication != existingDef.authentication { return true }
    }
    return false
  }

  private func save() {
    let parsedHeaders: [String: String]
    do {
      parsedHeaders = try AdditionalHeaderItem.validatedDictionary(
        from: additionalHeaders,
        policy: headerValidationPolicy
      )
    } catch {
      model.errorMessage = error.localizedDescription
      return
    }

    let metadata = draftMetadata
    let resolvedModelID = selectedModelID
    let preview = discoveredModels
    let manualIDs = manualModels.map { $0.id.rawValue }
    let sanitizedCredential = (isCustom && customAuth == .none) ? "" : trimmedCredential
    let shouldClearCredential =
      (clearCredential || (isCustom && customAuth == .none)) && sanitizedCredential.isEmpty
    let trimmedBaseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    let persistedBaseURL = normalizedCloudBaseURL(trimmedBaseURL)
    let trimmedCustomChatPath = customChatPath.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedCustomModelsPath = customModelsPath.trimmingCharacters(in: .whitespacesAndNewlines)
    let effectiveAuth = draftAuthentication
    let effectiveRemoved = removedManualModelIDs.subtracting(
      Set(manualIDs.map(ModelID.init(rawValue:)))
    )

    // Capture values before suspension; invalidate any outstanding preview tasks.
    cancelPreviewTasks()

    let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
    let finalLabel = trimmedLabel.isEmpty ? suggestedName : trimmedLabel
    guard !finalLabel.isEmpty else { return }

    if let existing {
      let latest = currentAccount ?? existing
      if !hasUnsavedChanges(
        against: latest,
        finalLabel: finalLabel,
        persistedBaseURL: persistedBaseURL,
        parsedHeaders: parsedHeaders,
        metadata: metadata,
        sanitizedCredential: sanitizedCredential,
        shouldClearCredential: shouldClearCredential,
        resolvedModelID: resolvedModelID,
        manualIDs: manualIDs,
        effectiveRemoved: effectiveRemoved,
        preview: preview
      ) {
        dismiss()
        return
      }
      let modelSelectionChanged =
        resolvedModelID != latest.defaultModelID
        || (resolvedModelID == nil && !effectiveRemoved.isEmpty)
      isSaving = true
      Task { @MainActor in
        defer { isSaving = false }
        guard await model.updateAccount(
          accountID: existing.id,
          label: finalLabel,
          isEnabled: isEnabled,
          newCredential: sanitizedCredential.isEmpty ? nil : sanitizedCredential,
          clearCredential: shouldClearCredential,
          baseURLString: persistedBaseURL,
          headers: parsedHeaders,
          metadata: metadata,
          apiFamily: isCustom ? customAPIFamily.apiFamily : nil,
          chatCompletionsPath: isCustom ? trimmedCustomChatPath : nil,
          modelsPath: isCustom && !trimmedCustomModelsPath.isEmpty ? trimmedCustomModelsPath : nil,
          clearModelsPath: isCustom && trimmedCustomModelsPath.isEmpty,
          authChoice: isCustom ? effectiveAuth : nil,
          defaultModelID: modelSelectionChanged ? resolvedModelID : nil,
          clearDefaultModel: modelSelectionChanged && resolvedModelID == nil,
          discoveredModels: preview,
          manualModelIDs: manualIDs,
          removedManualModelIDs: effectiveRemoved
        ) else { return }
        dismiss()
        onFinished?()
      }
      return
    }

    isSaving = true
    Task { @MainActor in
      defer { isSaving = false }
      let created = await model.createConnection(
        kind: kind,
        label: finalLabel,
        credential: sanitizedCredential,
        baseURL: persistedBaseURL,
        defaultModel: resolvedModelID?.rawValue ?? "",
        headers: parsedHeaders,
        metadata: metadata,
        apiFamily: isCustom ? customAPIFamily.apiFamily : nil,
        chatCompletionsPath: isCustom ? trimmedCustomChatPath : nil,
        modelsPath: isCustom && !trimmedCustomModelsPath.isEmpty ? trimmedCustomModelsPath : nil,
        authChoice: isCustom ? effectiveAuth : nil,
        seedModelIDs: [],
        discoveredModels: preview,
        manualModelIDs: manualIDs
      )
      guard created != nil else { return }
      dismiss()
      onFinished?()
    }
  }

  private enum ModelDiscoveryState: Equatable {
    case idle
    case loading
    case loaded(modelCount: Int)
    case failed(String)
  }

  private enum ConnectionTestState: Equatable {
    case idle
    case testing
    case connectedVerified(modelID: String)
    case connectedNoModels
    case failed(String)
  }

  private enum CustomAPIFamilyChoice: String, CaseIterable, Identifiable {
    case chatCompletions
    case responses

    var id: Self { self }

    var apiFamily: ProviderAPIFamily {
      switch self {
      case .chatCompletions: .openAIChatCompletions
      case .responses: .openAIResponses
      }
    }

    var defaultPath: String {
      apiFamily.defaultOpenAICompatiblePath
    }

    var title: String {
      switch self {
      case .chatCompletions: "Chat Completions"
      case .responses: "Responses"
      }
    }
  }

  private enum AuthenticationChoice: String, CaseIterable, Identifiable {
    case bearer
    case header
    case none

    var id: Self { self }

    var title: String {
      switch self {
      case .bearer: "Bearer token"
      case .header: "Named header"
      case .none: "No authentication"
      }
    }
  }
}

/// Searchable provider list with brand icons. Tap selects and pops back to the
/// connection editor.
struct ConnectionProviderPickerView: View {
  @Binding var selection: ProviderKind

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""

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
    .navigationTitle("Choose Provider")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search providers")
  }

  private func providerRow(_ candidate: ProviderKind) -> some View {
    let isSelected = candidate == selection
    return Button {
      if !isSelected {
        selection = candidate
      }
      dismiss()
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
        if isSelected {
          Image(systemName: "checkmark")
            .font(.body.weight(.semibold))
            .foregroundStyle(.tint)
        }
      }
      .padding(.vertical, 2)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .listRowBackground(theme.surfaceColor)
    .listRowSeparatorTint(theme.borderColor)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// Searchable picker for every provider. Supports picking from discovered/seed
/// models or entering a custom model ID; only the editor's Save persists changes.
struct ConnectionModelPickerView: View {
  let records: [AccountModelRecord]
  @Binding var selection: ModelID?
  @Binding var removedManualModelIDs: Set<ModelID>
  var autoFocusManualInput = false
  let onAddManual: (String) -> Void
  let onRemoveManual: (ModelID) -> Void

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""
  @State private var manualModelID = ""
  @FocusState private var isManualFocused: Bool

  private var trimmedQuery: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var trimmedManualID: String {
    manualModelID.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var filtered: [AccountModelRecord] {
    let query = trimmedQuery
    let visibleRecords = records.filter { !removedManualModelIDs.contains($0.model.id) }
    let base = query.isEmpty
      ? visibleRecords
      : visibleRecords.filter {
        $0.model.displayName.localizedCaseInsensitiveContains(query)
          || $0.model.id.rawValue.localizedCaseInsensitiveContains(query)
      }
    return base.sorted { lhs, rhs in
      if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite }
      return lhs.model.displayName.localizedCaseInsensitiveCompare(rhs.model.displayName)
        == .orderedAscending
    }
  }

  private func modelDetails(_ record: AccountModelRecord) -> String {
    var parts: [String] = []
    if let context = record.model.contextWindow {
      parts.append("\(context.formatted(.number.notation(.compactName))) ctx")
    }
    if record.model.inputModalities.contains("image") {
      parts.append("Vision")
    }
    if record.model.inputModalities.contains("file") {
      parts.append("Files")
    }
    return parts.joined(separator: " • ")
  }

  private func commitManualModel(_ rawID: String) {
    let trimmed = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    onAddManual(trimmed)
    manualModelID = ""
    dismiss()
  }

  var body: some View {
    List {
      Section {
        HStack(spacing: 10) {
          TextField("Enter model ID", text: $manualModelID)
            .focused($isManualFocused)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit { commitManualModel(manualModelID) }

          Button("Use") {
            commitManualModel(manualModelID)
          }
          .buttonStyle(.borderless)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(
            trimmedManualID.isEmpty
              ? theme.secondaryForegroundColor.opacity(0.5)
              : theme.accentColor
          )
          .disabled(trimmedManualID.isEmpty)
        }
        .listRowBackground(theme.surfaceColor)
      } header: {
        Text("Custom Model")
          .foregroundStyle(theme.secondaryForegroundColor)
      } footer: {
        Text("Enter an exact model ID if it isn't listed below.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }

      if filtered.isEmpty {
        if trimmedQuery.isEmpty {
          ContentUnavailableView(
            "No Listed Models",
            systemImage: "square.stack.3d.up.slash",
            description: Text("Enter a model ID above or tap Fetch Models in the connection editor.")
          )
          .listRowBackground(Color.clear)
        } else {
          ContentUnavailableView {
            Label("No Results for \"\(trimmedQuery)\"", systemImage: "magnifyingglass")
          } description: {
            Text("Use this exact ID as a custom model.")
          } actions: {
            Button("Use \"\(trimmedQuery)\"") {
              commitManualModel(trimmedQuery)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accentColor)
          }
          .listRowBackground(Color.clear)
        }
      } else {
        Section {
          ForEach(filtered) { record in
            let details = modelDetails(record)
            Button {
              selection = record.model.id
              dismiss()
            } label: {
              HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                  HStack(spacing: 6) {
                    if record.isFavorite {
                      Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                    }
                    Text(record.model.displayName)
                      .font(.body.weight(.medium))
                      .foregroundStyle(theme.primaryForegroundColor)
                    if record.model.id == selection {
                      Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                    }
                  }
                  Text(record.model.id.rawValue)
                    .font(.caption.monospaced())
                    .foregroundStyle(theme.secondaryForegroundColor)
                    .lineLimit(2)
                  if !details.isEmpty {
                    Text(details)
                      .font(.caption2)
                      .foregroundStyle(theme.secondaryForegroundColor)
                      .lineLimit(1)
                  }
                }
                Spacer(minLength: 8)
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(theme.surfaceColor)
            .alignmentGuide(.listRowSeparatorLeading) { d in d[.leading] }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
              if record.isManual {
                Button("Remove", systemImage: "trash", role: .destructive) {
                  onRemoveManual(record.model.id)
                }
              }
            }
            .contextMenu {
              if record.isManual {
                Button("Remove Custom Model", systemImage: "trash", role: .destructive) {
                  onRemoveManual(record.model.id)
                }
              }
            }
          }
        } header: {
          Text("Available Models")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      }
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Choose Model")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search models")
    .onAppear {
      if autoFocusManualInput {
        isManualFocused = true
      }
    }
  }
}
