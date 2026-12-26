import BYOKchatProviderCore
import Foundation
import Observation
import os

enum MacChatConfigurationIssue: Equatable, Sendable {
  case providerMissing
  case accountMissing
  case accountDisabled(label: String)
  case missingCredential(label: String)
  case modelMissing(modelID: ModelID)
  case modelUnavailable(modelName: String)

  var message: String {
    switch self {
    case .providerMissing:
      "This conversation references a provider that is no longer configured."
    case .accountMissing:
      "The provider account used by this conversation was deleted. Select another account to continue."
    case .accountDisabled(let label):
      "The selected provider account \"\(label)\" is disabled."
    case .missingCredential(let label):
      "The selected account \"\(label)\" is missing its API key."
    case .modelMissing:
      "The selected model is missing. Choose another model to continue."
    case .modelUnavailable(let modelName):
      "The selected model \"\(modelName)\" is no longer reported by the provider."
    }
  }

  var prefersProviderRepair: Bool {
    switch self {
    case .accountDisabled, .missingCredential:
      true
    case .providerMissing, .accountMissing, .modelMissing, .modelUnavailable:
      false
    }
  }
}

enum MacChatSetupReadiness: Equatable, Sendable {
  case ready
  case noConnection
  case projectAccountUnavailable(projectName: String)
  case missingCredential(accountLabel: String)
  case noModel(accountLabel: String)
  case projectModelUnavailable(projectName: String)
}

@MainActor
func performMacConversationDeletion(
  deleteConversation: () async throws -> Void,
  removeMCPConfiguration: () async throws -> Void,
  removeProjectReference: () async throws -> Void
) async throws -> [String] {
  try await deleteConversation()

  var warnings: [String] = []
  do {
    try await removeMCPConfiguration()
  } catch {
    warnings.append("Tool configuration cleanup failed: \(error.localizedDescription)")
  }

  do {
    try await removeProjectReference()
  } catch {
    warnings.append("Project reference cleanup failed: \(error.localizedDescription)")
  }

  return warnings
}

@MainActor
@Observable
final class MacChatSessionModel {
  struct LiveMessage: Equatable, Sendable {
    var content = ""
    var reasoning = ""
    var usage: ProviderUsage?
  }

  struct SearchItem: Identifiable, Equatable, Sendable {
    let conversationID: ConversationID
    let messageID: ChatMessageID?
    let title: String
    let snippet: String
    let role: ConversationSearchMatchRole
    let updatedAt: Date

    var id: ConversationID { conversationID }
  }

  private enum GenerationAction: Sendable {
    case send(String, [ChatAttachment])
    case edit(ChatMessageID, String)
    case regenerate(confirmingUncertainCompletion: Bool)

    var draftToRestoreIfTurnNeverStarts: String? {
      if case .send(let text, _) = self { return text }
      return nil
    }
  }

  private static let streamPresentationInterval: Duration = .milliseconds(50)
  private static let searchDebounce: Duration = .milliseconds(160)

  private(set) var conversationSummaries: [ChatConversation]
  private var summariesByID: [ConversationID: ChatConversation]
  private(set) var hydratedConversations: [ConversationID: ChatConversation] = [:]
  private(set) var livePresentations: [ChatMessageID: MacLiveMessagePresentation] = [:]
  private(set) var activeConversationIDs: Set<ConversationID> = []
  private(set) var activeToolCallsByConversation: [ConversationID: [ChatToolCall]] = [:]
  private(set) var streamRevisions: [ConversationID: Int] = [:]
  private(set) var searchItems: [SearchItem] = []
  private(set) var isSearching = false
  private(set) var isIndexingSearch = false
  private(set) var searchIndexingProgress: ConversationSearchIndexProgress?
  private(set) var newChatTarget: MacChatTarget?
  private(set) var newChatProjectID: ProjectID?
  private(set) var newChatSystemPromptOverride: String?
  private(set) var newChatOptions = ProviderRequestOptions()
  private(set) var newChatMCPConfiguration: MCPChatToolConfiguration?
  static let starterTarget = MacChatTarget(
    accountID: StarterPreviewTarget.accountID,
    modelID: StarterPreviewTarget.modelID,
    reasoning: nil
  )

  var errorMessage: String?
  var starterPreview: MacStarterPreviewModel?
  var onSummariesChanged: (([ChatConversation]) -> Void)?
  var onFileReferencesChanged: (() -> Void)?
  var onTurnFinished: (() -> Void)?
  var onNotificationEvent: ((LocalNotificationEvent, ConversationID, Bool, TimeInterval?) -> Void)?
  var onConversationDeleted: ((ConversationID) -> Void)?

  let isTemporary: Bool
  private let store: ConversationStore
  private let runtime: ChatRuntime
  private let temporaryBlobs: InMemoryAttachmentBlobStore?
  private let providers: MacProviderModel
  private let preferences: MacPreferencesModel
  private let projectWorkspace: ProjectWorkspaceStore
  private let mcpWorkspace: MCPWorkspaceStore
  private let streamAccumulator = MacStreamAccumulator()

  @ObservationIgnored private var conversationLoadTasks: [ConversationID: Task<ChatConversation, Error>] = [:]

  private var generationTasks: [ConversationID: Task<Void, Never>] = [:]
  private var draftTasks: [ConversationID: Task<Void, Never>] = [:]
  private var draftRevisions: [ConversationID: Int] = [:]
  private var draftValues: [ConversationID: String] = [:]
  private var streamPresentationTasks: [ChatMessageID: Task<Void, Never>] = [:]
  private var searchTask: Task<Void, Never>?
  private var searchQuery = ""
  private var newChatDraft = ""
  private var hasQueuedNewChat = false
  private var queuedNewChatProjectID: ProjectID?
  private var queuedNewChatDraft: String?
  private var queuedNewChatTarget: MacChatTarget?

  convenience init(
    services: BYOKCoreServices,
    providers: MacProviderModel,
    preferences: MacPreferencesModel,
    initialSummaries: [ChatConversation],
    starterPreview: MacStarterPreviewModel? = nil
  ) {
    self.init(
      store: services.conversationStore,
      runtime: services.chatRuntime,
      projectWorkspace: services.projectWorkspace,
      mcpWorkspace: services.mcpWorkspace,
      providers: providers,
      preferences: preferences,
      initialSummaries: initialSummaries,
      isTemporary: false,
      temporaryBlobs: nil,
      starterPreview: starterPreview
    )
  }

  /// Creates an isolated in-memory session for temporary Quick Chat threads.
  /// Messages, drafts, attachments, and telemetry never touch durable storage.
  static func makeTemporary(
    services: BYOKCoreServices,
    providers: MacProviderModel,
    preferences: MacPreferencesModel,
    starterPreview: MacStarterPreviewModel? = nil
  ) -> MacChatSessionModel {
    let temporaryBlobs = InMemoryAttachmentBlobStore()
    let temporaryStore = ConversationStore(
      persistence: InMemoryConversationWorkspacePersistence(),
      blobs: temporaryBlobs,
      searchIndex: nil
    )
    let temporaryBuiltInTools = BuiltInToolRuntime(
      conversations: temporaryStore,
      isWebFetchEnabled: { @MainActor [weak preferences] in
        preferences?.webFetchEnabled ?? true
      },
      memoryStore: nil,
      memoryEnabled: false
    )
    let temporaryRuntime = ChatRuntime(
      providerRuntime: services.streamingRuntime,
      providerWorkspace: services.providerWorkspace,
      conversations: temporaryStore,
      toolRuntime: temporaryBuiltInTools,
      telemetryRecorder: nil,
      injectCurrentDateContext: BYOKFeatureFlags.injectCurrentDateContext,
      memoryStore: nil,
      memoryEnabled: false,
      isWebSearchEnabled: { @MainActor [weak preferences] in
        preferences?.webSearchEnabled ?? true
      }
    )
    return MacChatSessionModel(
      store: temporaryStore,
      runtime: temporaryRuntime,
      projectWorkspace: services.projectWorkspace,
      mcpWorkspace: services.mcpWorkspace,
      providers: providers,
      preferences: preferences,
      initialSummaries: [],
      isTemporary: true,
      temporaryBlobs: temporaryBlobs,
      starterPreview: starterPreview
    )
  }

  init(
    store: ConversationStore,
    runtime: ChatRuntime,
    projectWorkspace: ProjectWorkspaceStore,
    mcpWorkspace: MCPWorkspaceStore,
    providers: MacProviderModel,
    preferences: MacPreferencesModel,
    initialSummaries: [ChatConversation],
    isTemporary: Bool = false,
    temporaryBlobs: InMemoryAttachmentBlobStore? = nil,
    starterPreview: MacStarterPreviewModel? = nil
  ) {
    self.store = store
    self.runtime = runtime
    self.projectWorkspace = projectWorkspace
    self.mcpWorkspace = mcpWorkspace
    self.providers = providers
    self.preferences = preferences
    self.isTemporary = isTemporary
    self.temporaryBlobs = temporaryBlobs
    self.starterPreview = starterPreview
    let sortedSummaries = Self.sorted(initialSummaries)
    conversationSummaries = sortedSummaries
    summariesByID = Dictionary(
      sortedSummaries.map { ($0.id, $0) },
      uniquingKeysWith: { first, _ in first }
    )
    newChatTarget = nil
  }

  var sendsOnReturn: Bool { preferences.sendOnReturn }
  var defaultSystemPrompt: String { preferences.defaultSystemPrompt }
  var hasPendingStateToFlush: Bool {
    guard !isTemporary else { return false }
    return !draftTasks.isEmpty || !activeConversationIDs.isEmpty
  }

  func setFullTextSearchEnabled(_ enabled: Bool) async {
    await store.setFullTextSearchEnabled(enabled)
  }

  /// Flushes debounced draft writes and any in-flight streaming responses to
  /// durable storage (called on app deactivation and termination).
  func flushPendingState() async {
    guard !isTemporary else { return }
    let pendingDraftIDs = Array(draftTasks.keys)
    for conversationID in pendingDraftIDs {
      let pendingValue = draftValues[conversationID] ?? ""
      cancelDraftPersistence(for: conversationID)
      try? await store.setDraft(pendingValue, conversationID: conversationID)
    }
    await runtime.flushActiveGenerations()
  }

  func effectiveSystemPrompt(for conversationID: ConversationID?, project: ChatProject?) -> String {
    if let conversationID {
      return conversation(conversationID)?.systemPrompt ?? ""
    }
    if let override = newChatSystemPromptOverride {
      return override
    }
    let projectInstructions = project?.instructions.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if !projectInstructions.isEmpty {
      return projectInstructions
    }
    return preferences.defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func effectiveOptions(for conversationID: ConversationID?) -> ProviderRequestOptions {
    if let conversationID {
      return conversation(conversationID)?.options ?? ProviderRequestOptions()
    }
    var options = newChatOptions
    options.reasoning = target(for: nil)?.reasoning
    return options
  }

  func setNewChatMCPConfiguration(_ configuration: MCPChatToolConfiguration?) {
    newChatMCPConfiguration = configuration
  }

  func resetNewChatMCPConfiguration() {
    newChatMCPConfiguration = nil
  }

  func isWebSearchEnabled(for conversationID: ConversationID?) -> Bool {
    effectiveOptions(for: conversationID).webSearch?.enabled == true
  }

  @discardableResult
  func setWebSearchEnabled(_ enabled: Bool, for conversationID: ConversationID?) async -> Bool {
    let nextValue: WebSearchOptions? = enabled ? WebSearchOptions(enabled: true) : nil
    guard let conversationID else {
      newChatOptions.webSearch = nextValue
      return true
    }

    if generationTasks[conversationID] != nil {
      errorMessage = "Wait for the current response to finish before changing tools."
      return false
    }

    await loadConversation(conversationID)
    guard var conversation = hydratedConversations[conversationID] else { return false }
    var updatedOptions = conversation.options
    updatedOptions.webSearch = nextValue

    do {
      try await store.updateTarget(
        conversationID,
        providerID: conversation.providerID,
        accountID: conversation.accountID,
        modelID: conversation.modelID,
        systemPrompt: conversation.systemPrompt,
        options: updatedOptions
      )
      conversation.options = updatedOptions
      conversation.updatedAt = .now
      hydratedConversations[conversationID] = conversation
      try await reloadSummaries()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  func isBuiltInToolEnabled(
    _ toolID: BuiltInToolID,
    for conversationID: ConversationID?
  ) -> Bool {
    effectiveOptions(for: conversationID).isBuiltInToolEnabled(toolID)
  }

  @discardableResult
  func setBuiltInToolEnabled(
    _ toolID: BuiltInToolID,
    enabled: Bool,
    for conversationID: ConversationID?
  ) async -> Bool {
    guard let conversationID else {
      newChatOptions.setBuiltInTool(toolID, enabled: enabled)
      return true
    }

    if generationTasks[conversationID] != nil {
      errorMessage = "Wait for the current response to finish before changing tools."
      return false
    }

    await loadConversation(conversationID)
    guard var conversation = hydratedConversations[conversationID] else { return false }
    var updatedOptions = conversation.options
    updatedOptions.setBuiltInTool(toolID, enabled: enabled)

    do {
      try await store.updateTarget(
        conversationID,
        providerID: conversation.providerID,
        accountID: conversation.accountID,
        modelID: conversation.modelID,
        systemPrompt: conversation.systemPrompt,
        options: updatedOptions
      )
      conversation.options = updatedOptions
      conversation.updatedAt = .now
      hydratedConversations[conversationID] = conversation
      try await reloadSummaries()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  func configurationIssue(for conversationID: ConversationID?) -> MacChatConfigurationIssue? {
    guard let conversationID,
      let conversation = conversation(conversationID) ?? summary(conversationID)
    else { return nil }
    return configurationIssue(for: conversation)
  }

  func configurationIssue(for conversation: ChatConversation) -> MacChatConfigurationIssue? {
    if StarterPreviewTarget.isStarterConversation(conversation) {
      return nil
    }
    guard providers.definitions.contains(where: { $0.id == conversation.providerID }) else {
      return .providerMissing
    }
    guard let account = providers.account(conversation.accountID) else {
      return .accountMissing
    }
    guard account.isEnabled else {
      return .accountDisabled(label: account.label)
    }
    let requiresCredential =
      providers.provider(for: account.providerID)?.requiresCredential
      ?? account.definition.requiresCredential
    if requiresCredential && !providers.hasCredential(account.id) {
      return .missingCredential(label: account.label)
    }
    guard
      let model = providers.modelRecord(for: account.id, modelID: conversation.modelID)
    else {
      return .modelMissing(modelID: conversation.modelID)
    }
    guard model.isAvailable else {
      return .modelUnavailable(modelName: model.model.displayName)
    }
    return nil
  }

  func newChatSetupReadiness(project: ChatProject?) -> MacChatSetupReadiness {
    if let project, let accountID = project.accountID {
      guard let account = providers.account(accountID), account.isEnabled else {
        return .projectAccountUnavailable(projectName: project.name)
      }
      let requiresCredential =
        providers.provider(for: account.providerID)?.requiresCredential
        ?? account.definition.requiresCredential
      if requiresCredential && !providers.hasCredential(account.id) {
        return .missingCredential(accountLabel: account.label)
      }
      let availableModels = providers.models(for: account.id).filter(\.isAvailable)
      if let projectModelID = project.modelID {
        if !availableModels.contains(where: { $0.model.id == projectModelID }) {
          return .projectModelUnavailable(projectName: project.name)
        }
      } else if availableModels.isEmpty {
        return .noModel(accountLabel: account.label)
      }
      return .ready
    }

    if project == nil, providers.accounts.isEmpty, starterPreview?.canSend == true {
      return .ready
    }

    if target(for: nil) != nil {
      return .ready
    }

    let enabled = providers.accounts.filter(\.isEnabled)
    guard !enabled.isEmpty else { return .noConnection }

    let primary = providers.resolvedDefaultAccount.flatMap { resolved in
      enabled.first { $0.id == resolved.id }
    } ?? enabled.first!

    let requiresCredential =
      providers.provider(for: primary.providerID)?.requiresCredential
      ?? primary.definition.requiresCredential
    if requiresCredential && !providers.hasCredential(primary.id) {
      return .missingCredential(accountLabel: primary.label)
    }

    return .noModel(accountLabel: primary.label)
  }

  func summary(_ id: ConversationID?) -> ChatConversation? {
    guard let id else { return nil }
    return summariesByID[id]
  }

  func conversation(_ id: ConversationID?) -> ChatConversation? {
    guard let id else { return nil }
    return hydratedConversations[id]
  }

  func loadConversation(_ id: ConversationID?) async {
    guard let id else { return }
    do {
      _ = try await hydrateConversation(id)
    } catch is CancellationError {
      // Deletion cancels in-flight hydration.
    } catch {
      if !isTemporary {
        MacAppAnalytics.reportError(
          operation: "conv_load",
          component: "chat_storage",
          error: error
        )
      }
      errorMessage = error.localizedDescription
    }
  }

  private func hydrateConversation(_ id: ConversationID) async throws -> ChatConversation {
    if let cached = hydratedConversations[id] { return cached }
    if let pending = conversationLoadTasks[id] { return try await pending.value }
    let task = Task { @MainActor [self] in
      let conversation = try await store.conversation(id: id)
      try Task.checkCancellation()
      // A concurrent generation/target change may already have published newer data.
      if let current = hydratedConversations[id] { return current }
      hydratedConversations[id] = conversation
      if draftValues[id] == nil {
        draftValues[id] = conversation.draftText ?? ""
      }
      if summary(id) == nil {
        try await reloadSummaries()
      }
      return conversation
    }
    conversationLoadTasks[id] = task
    defer { conversationLoadTasks.removeValue(forKey: id) }
    return try await task.value
  }

  func prepareConversation(_ id: ConversationID) async throws -> MacPreparedConversation {
    try Task.checkCancellation()
    let log = OSLog(subsystem: "pro.byok.BYOKchat", category: "ChatSwitch")
    let signpostID = OSSignpostID(log: log)
    os_signpost(.begin, log: log, name: "Prepare Conversation", signpostID: signpostID)
    defer { os_signpost(.end, log: log, name: "Prepare Conversation", signpostID: signpostID) }
    let conversation = try await hydrateConversation(id)
    try Task.checkCancellation()
    guard summary(id) != nil else { throw ProviderError.conversationNotFound(id) }
    return MacPreparedConversation(
      id: id,
      conversation: hydratedConversations[id] ?? conversation
    )
  }

  func displayMessage(_ message: ChatMessage) -> ChatMessage {
    guard let presentation = livePresentations[message.id] else { return message }
    return presentation.resolve(message)
  }

  func messages(for conversationID: ConversationID?) -> [ChatMessage] {
    guard let conversation = conversation(conversationID) else { return [] }
    return conversation.messages
  }

  func streamRevision(for conversationID: ConversationID?) -> Int {
    guard let conversationID else { return 0 }
    return streamRevisions[conversationID, default: 0]
  }

  func activeToolCalls(for conversationID: ConversationID?) -> [ChatToolCall] {
    guard let conversationID else { return [] }
    return activeToolCallsByConversation[conversationID] ?? []
  }

  func draft(for conversationID: ConversationID?) -> String {
    guard let conversationID else { return newChatDraft }
    if let value = draftValues[conversationID] { return value }
    if let value = hydratedConversations[conversationID]?.draftText { return value }
    return summary(conversationID)?.draftText ?? ""
  }

  func setDraft(_ value: String, conversationID: ConversationID?) {
    guard let conversationID else {
      newChatDraft = value
      return
    }

    // Draft editing is composer-local state. Do not rewrite the hydrated
    // conversation value on every keystroke: that invalidates transcript
    // readers even though no message content changed.
    draftValues[conversationID] = value
    guard !isTemporary else { return }

    draftTasks[conversationID]?.cancel()
    let revision = (draftRevisions[conversationID] ?? 0) &+ 1
    draftRevisions[conversationID] = revision
    draftTasks[conversationID] = Task { @MainActor [weak self] in
      guard let self else { return }
      do {
        try await Task.sleep(for: .milliseconds(250))
        try Task.checkCancellation()
        guard draftRevisions[conversationID] == revision else { return }
        try await store.setDraft(value, conversationID: conversationID)
        try Task.checkCancellation()
      } catch is CancellationError {
      } catch {
        if draftRevisions[conversationID] == revision {
          MacAppAnalytics.reportError(
            operation: "draft_save",
            component: "chat_storage",
            error: error
          )
          errorMessage = error.localizedDescription
        }
      }
      if draftRevisions[conversationID] == revision {
        draftTasks.removeValue(forKey: conversationID)
      }
    }
  }

  func updateSearch(_ value: String) {
    searchQuery = value
    searchTask?.cancel()

    let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else {
      searchItems = []
      isSearching = false
      return
    }

    isSearching = true
    searchTask = Task { @MainActor [weak self] in
      guard let self else { return }
      do {
        try await Task.sleep(for: Self.searchDebounce)
        try Task.checkCancellation()
        let indexStatus = await store.searchIndexStatus()
        try Task.checkCancellation()
        if indexStatus.isConfigured,
          indexStatus.staleConversationCount > 0 || indexStatus.phase == .notBuilt || indexStatus.phase == .stale
        {
          await reconcileSearchIndex()
          try Task.checkCancellation()
        }
        let results = await store.search(query, limit: 120)
        try Task.checkCancellation()
        applySearchResults(results)
        isSearching = false
      } catch is CancellationError {
      } catch {
        isSearching = false
        MacAppAnalytics.reportError(
          operation: "conv_search",
          component: "chat_storage",
          error: error
        )
        errorMessage = error.localizedDescription
      }
    }
  }

  func reconcileSearchIndex() async {
    guard !isIndexingSearch else { return }
    isIndexingSearch = true
    defer {
      isIndexingSearch = false
      searchIndexingProgress = nil
    }
    await store.reconcileSearchIndex { [weak self] progress in
      Task { @MainActor in
        self?.searchIndexingProgress = progress
      }
    }
  }

  func rebuildSearchIndex() async throws {
    guard !isIndexingSearch else { return }
    isIndexingSearch = true
    defer {
      isIndexingSearch = false
      searchIndexingProgress = nil
    }
    try await store.rebuildSearchIndex { [weak self] progress in
      Task { @MainActor in
        self?.searchIndexingProgress = progress
      }
    }
  }

  func clearSearchIndex() async throws {
    try await store.clearSearchIndex()
  }

  /// Propagates a changed default system prompt into untouched empty
  /// conversations and the unsent new-chat draft when they have no overriding
  /// project instructions and still carry the previous default. Conversations
  /// with messages or custom prompts are never modified.
  func syncDefaultSystemPrompt(from previousDefault: String, to newDefault: String) async {
    let previous = MacPreferencesModel.normalizedSystemPrompt(previousDefault)
    let updated = MacPreferencesModel.normalizedSystemPrompt(newDefault)
    guard previous != updated else { return }

    if let draftOverride = newChatSystemPromptOverride {
      let newChatHasProjectInstructions: Bool
      if let projectID = newChatProjectID,
        let project = try? await projectWorkspace.project(id: projectID)
      {
        newChatHasProjectInstructions = !project.instructions
          .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      } else {
        newChatHasProjectInstructions = false
      }
      if !newChatHasProjectInstructions,
        MacPreferencesModel.normalizedSystemPrompt(draftOverride) == previous
      {
        newChatSystemPromptOverride = updated
      }
    }

    let candidateIDs = conversationSummaries.compactMap { summary -> ConversationID? in
      guard summary.messageCount == 0,
        !activeConversationIDs.contains(summary.id)
      else { return nil }
      return summary.id
    }
    guard !candidateIDs.isEmpty else { return }

    var didUpdateAny = false
    for id in candidateIDs {
      if let project = await projectWorkspace.project(for: id),
        !project.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        continue
      }

      let full: ChatConversation
      if let cached = hydratedConversations[id] {
        full = cached
      } else if let loaded = try? await store.conversation(id: id) {
        full = loaded
      } else {
        continue
      }

      guard full.messages.isEmpty,
        MacPreferencesModel.normalizedSystemPrompt(full.systemPrompt) == previous
      else { continue }

      do {
        try await store.updateTarget(
          id,
          providerID: full.providerID,
          accountID: full.accountID,
          modelID: full.modelID,
          systemPrompt: updated,
          options: full.options
        )
        if var hydrated = hydratedConversations[id] {
          hydrated.systemPrompt = updated
          hydrated.updatedAt = .now
          hydratedConversations[id] = hydrated
        }
        didUpdateAny = true
      } catch {
        continue
      }
    }

    if didUpdateAny {
      try? await reloadSummaries()
    }
  }

  func renameConversation(_ id: ConversationID, title: String) async -> Bool {
    do {
      try await store.renameConversation(id, title: title)
      if hydratedConversations[id] != nil {
        try await reloadConversation(id)
      }
      try await reloadSummaries()
      return true
    } catch {
      MacAppAnalytics.reportError(
        operation: "conv_rename",
        component: "chat_storage",
        error: error
      )
      errorMessage = error.localizedDescription
      return false
    }
  }

  func deleteConversation(_ id: ConversationID) async -> Bool {
    await stop(id)
    errorMessage = nil

    if isTemporary {
      let attachmentIDs = Set(
        (hydratedConversations[id]?.messages ?? []).flatMap { ($0.attachments ?? []).map(\.id) }
      )
      cancelDraftPersistence(for: id)
      do {
        try await store.deleteConversation(id)
        if !attachmentIDs.isEmpty {
          try? await temporaryBlobs?.deleteIDs(attachmentIDs)
        }
        clearPresentationState(for: id)
        onConversationDeleted?(id)
        try? await reloadSummaries()
        return true
      } catch {
        errorMessage = error.localizedDescription
        return false
      }
    }

    let draftBeforeDelete = draft(for: id)
    cancelDraftPersistence(for: id)

    do {
      var warnings = try await performMacConversationDeletion(
        deleteConversation: { try await store.deleteConversation(id) },
        removeMCPConfiguration: {
          try await mcpWorkspace.removeChatConfiguration(conversationID: id)
        },
        removeProjectReference: { try await projectWorkspace.removeConversation(id) }
      )

      clearPresentationState(for: id)
      onConversationDeleted?(id)

      do {
        try await reloadSummaries()
      } catch {
        warnings.append("Conversation list refresh failed: \(error.localizedDescription)")
      }

      if !warnings.isEmpty {
        errorMessage = "Conversation deleted, but some related cleanup needs attention. "
          + warnings.joined(separator: " ")
      }
      onFileReferencesChanged?()
      return true
    } catch {
      setDraft(draftBeforeDelete, conversationID: id)
      try? await reloadSummaries()
      MacAppAnalytics.reportError(
        operation: "conv_delete",
        component: "chat_storage",
        error: error
      )
      errorMessage = error.localizedDescription
      return false
    }
  }

  func target(for conversationID: ConversationID?) -> MacChatTarget? {
    guard let conversationID else {
      if let explicit = newChatTarget ?? providers.preferredTarget() {
        return explicit
      }
      if newChatProjectID == nil, providers.accounts.isEmpty, starterPreview?.canSend == true {
        return Self.starterTarget
      }
      return nil
    }

    let conversation = hydratedConversations[conversationID] ?? summary(conversationID)
    guard let conversation else { return providers.preferredTarget() }
    if StarterPreviewTarget.isStarterConversation(conversation) {
      return Self.starterTarget
    }
    let reasoning = providers.capabilities(accountID: conversation.accountID, modelID: conversation.modelID)
      .reasoning.normalize(conversation.options.reasoning)
    return MacChatTarget(
      accountID: conversation.accountID,
      modelID: conversation.modelID,
      reasoning: reasoning
    )
  }

  func migrateStarterConversationToPreferredProvider(_ conversationID: ConversationID) async -> Bool {
    guard let preferred = providers.preferredTarget() else { return false }
    return await applyTarget(preferred, conversationID: conversationID)
  }

  func applyTarget(_ target: MacChatTarget, conversationID: ConversationID?) async -> Bool {
    var target = target
    target.reasoning = providers.capabilities(accountID: target.accountID, modelID: target.modelID)
      .reasoning.normalize(target.reasoning)
    guard let account = providers.account(target.accountID), providers.isReady(account) else {
      errorMessage = "Choose a ready provider connection."
      return false
    }
    guard providers.models(for: target.accountID).contains(where: {
      $0.model.id == target.modelID && $0.isAvailable
    }) else {
      errorMessage = "Choose an available model."
      return false
    }

    guard let conversationID else {
      newChatTarget = target
      newChatOptions.reasoning = target.reasoning
      if account.kind != .openRouter {
        newChatOptions.openRouterRouting = nil
      }
      return true
    }

    await loadConversation(conversationID)
    guard var conversation = hydratedConversations[conversationID] else { return false }

    do {
      var options = conversation.options
      if account.kind != .openRouter {
        options.openRouterRouting = nil
      }
      options.reasoning = target.reasoning

      try await store.updateTarget(
        conversationID,
        providerID: account.providerID,
        accountID: account.id,
        modelID: target.modelID,
        systemPrompt: conversation.systemPrompt,
        options: options
      )

      conversation.providerID = account.providerID
      conversation.accountID = account.id
      conversation.modelID = target.modelID
      conversation.options = options
      conversation.updatedAt = .now
      hydratedConversations[conversationID] = conversation
      try await reloadSummaries()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  func updateChatSettings(
    conversationID: ConversationID?,
    systemPrompt: String,
    options: ProviderRequestOptions
  ) async -> Bool {
    let normalizedPrompt = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)

    guard let conversationID else {
      var updatedOptions = options
      let currentTarget = target(for: nil)
      let activeKind = currentTarget.flatMap { providers.account($0.accountID)?.kind }
      if activeKind != .openRouter {
        updatedOptions.openRouterRouting = nil
      }
      updatedOptions.reasoning = currentTarget?.reasoning
      updatedOptions.webSearch = newChatOptions.webSearch
      updatedOptions.builtInTools = newChatOptions.builtInTools
      newChatSystemPromptOverride = normalizedPrompt
      newChatOptions = updatedOptions
      return true
    }

    if generationTasks[conversationID] != nil {
      errorMessage = "Wait for the current response to finish before saving chat settings."
      return false
    }

    await loadConversation(conversationID)
    guard var conversation = hydratedConversations[conversationID] else { return false }

    do {
      var updatedOptions = options
      updatedOptions.webSearch = conversation.options.webSearch
      updatedOptions.builtInTools = conversation.options.builtInTools
      if providers.account(conversation.accountID)?.kind != .openRouter {
        updatedOptions.openRouterRouting = nil
      }
      try await store.updateTarget(
        conversationID,
        providerID: conversation.providerID,
        accountID: conversation.accountID,
        modelID: conversation.modelID,
        systemPrompt: normalizedPrompt,
        options: updatedOptions
      )

      conversation.systemPrompt = normalizedPrompt
      conversation.options = updatedOptions
      conversation.updatedAt = .now
      hydratedConversations[conversationID] = conversation
      try await reloadSummaries()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  func queueNewChat(
    projectID: ProjectID?,
    initialDraft: String?,
    target: MacChatTarget? = nil
  ) {
    hasQueuedNewChat = true
    queuedNewChatProjectID = projectID
    queuedNewChatDraft = initialDraft
    queuedNewChatTarget = target
  }

  func resetNewChat() {
    newChatSystemPromptOverride = nil
    newChatOptions = ProviderRequestOptions()
    newChatMCPConfiguration = nil
    if hasQueuedNewChat {
      newChatProjectID = queuedNewChatProjectID
      newChatDraft = queuedNewChatDraft ?? ""
      newChatTarget = queuedNewChatTarget
      hasQueuedNewChat = false
      queuedNewChatProjectID = nil
      queuedNewChatDraft = nil
      queuedNewChatTarget = nil
    } else {
      newChatProjectID = nil
      newChatDraft = ""
      newChatTarget = nil
    }
  }

  func refreshNewChatTargetAfterProviderChanges() {
    _ = validatedNewChatTarget()
  }

  func attachmentThumbnail(_ id: String, maxPixelSize: CGFloat) async -> Data? {
    await store.attachmentThumbnail(id, maxPixelSize: maxPixelSize)
  }

  func attachmentData(_ id: String) async -> Data? {
    await store.attachmentData(id)
  }

  @discardableResult
  func send(
    conversationID: ConversationID?,
    text: String,
    attachments: [ChatAttachment] = []
  ) async -> ConversationID? {
    if let conversationID, generationTasks[conversationID] != nil {
      errorMessage = "Wait for the current response to finish, or stop it before sending again."
      return nil
    }

    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty || !attachments.isEmpty else { return conversationID }

    var effectiveID = conversationID
    if let conversationID {
      await loadConversation(conversationID)
      guard hydratedConversations[conversationID] != nil else { return nil }
    } else if newChatProjectID == nil,
      providers.accounts.isEmpty,
      starterPreview?.canSend == true
    {
      guard attachments.isEmpty else {
        errorMessage = "Starter Preview supports text only. Connect a provider to send images or files."
        newChatDraft = trimmed
        return nil
      }
      do {
        let systemPrompt = newChatSystemPromptOverride
          ?? preferences.defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let conversation = try await store.createConversation(
          providerID: StarterPreviewTarget.providerID,
          accountID: StarterPreviewTarget.accountID,
          modelID: StarterPreviewTarget.modelID,
          systemPrompt: systemPrompt,
          options: ProviderRequestOptions()
        )
        hydratedConversations[conversation.id] = conversation
        draftValues[conversation.id] = trimmed
        newChatDraft = ""
        newChatProjectID = nil
        newChatSystemPromptOverride = nil
        newChatOptions = ProviderRequestOptions()
        newChatMCPConfiguration = nil
        effectiveID = conversation.id
        try await reloadSummaries()
      } catch {
        MacAppAnalytics.reportError(
          operation: "conv_create",
          component: "chat_storage",
          error: error
        )
        errorMessage = error.localizedDescription
        newChatDraft = trimmed
        return nil
      }
    } else {
      guard let target = validatedNewChatTarget(),
        let account = providers.account(target.accountID), providers.isReady(account)
      else {
        errorMessage = "Set up a provider connection before starting a chat."
        newChatDraft = trimmed
        return nil
      }

      do {
        let project: ChatProject?
        if let projectID = newChatProjectID {
          project = try? await projectWorkspace.project(id: projectID)
        } else {
          project = nil
        }
        let systemPrompt: String
        if let override = newChatSystemPromptOverride {
          systemPrompt = override
        } else {
          let projectInstructions = project?.instructions.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
          let defaultPrompt = preferences.defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
          systemPrompt = projectInstructions.isEmpty ? defaultPrompt : projectInstructions
        }

        var options = newChatOptions
        options.reasoning = target.reasoning
        if account.kind != .openRouter {
          options.openRouterRouting = nil
        }

        let conversation = try await store.createConversation(
          providerID: account.providerID,
          accountID: account.id,
          modelID: target.modelID,
          systemPrompt: systemPrompt,
          options: options
        )

        if let projectID = newChatProjectID {
          do {
            try await projectWorkspace.assignConversation(conversation.id, to: projectID)
          } catch let assignmentError {
            try? await projectWorkspace.removeConversation(conversation.id)
            do {
              try await store.deleteConversation(conversation.id)
            } catch let rollbackError {
              try? await reloadSummaries()
              errorMessage = "Couldn't add the new chat to its project (\(assignmentError.localizedDescription)), and cleanup of the empty chat also failed: \(rollbackError.localizedDescription)"
              newChatDraft = trimmed
              return nil
            }
            throw assignmentError
          }
        }

        if let draftMCP = newChatMCPConfiguration {
          do {
            try await mcpWorkspace.replaceChatConfiguration(
              draftMCP,
              conversationID: conversation.id,
              preserveEmpty: project?.mcpConfiguration != nil
            )
          } catch let mcpError {
            try? await mcpWorkspace.removeChatConfiguration(conversationID: conversation.id)
            if newChatProjectID != nil {
              try? await projectWorkspace.removeConversation(conversation.id)
            }
            do {
              try await store.deleteConversation(conversation.id)
            } catch let rollbackError {
              try? await reloadSummaries()
              errorMessage = "Couldn't apply the new chat's tool configuration (\(mcpError.localizedDescription)), and cleanup of the empty chat also failed: \(rollbackError.localizedDescription)"
              newChatDraft = trimmed
              return nil
            }
            throw mcpError
          }
        }

        hydratedConversations[conversation.id] = conversation
        draftValues[conversation.id] = trimmed
        newChatDraft = ""
        newChatProjectID = nil
        newChatSystemPromptOverride = nil
        newChatOptions = ProviderRequestOptions()
        newChatMCPConfiguration = nil
        effectiveID = conversation.id
        try await reloadSummaries()
      } catch {
        MacAppAnalytics.reportError(
          operation: "conv_create",
          component: "chat_storage",
          error: error
        )
        errorMessage = error.localizedDescription
        newChatDraft = trimmed
        return nil
      }
    }

    guard let effectiveID else { return nil }
    setDraft("", conversationID: effectiveID)
    startGeneration(conversationID: effectiveID, action: .send(trimmed, attachments))
    return effectiveID
  }

  func validateQuickChatTarget(_ candidate: MacChatTarget?) -> MacChatTarget? {
    if var current = candidate,
      let account = providers.account(current.accountID),
      providers.isReady(account),
      providers.models(for: current.accountID).contains(where: {
        $0.model.id == current.modelID && $0.isAvailable
      })
    {
      current.reasoning = providers.capabilities(accountID: current.accountID, modelID: current.modelID)
        .reasoning.normalize(current.reasoning)
      return current
    }
    if let preferred = providers.preferredTarget() {
      return preferred
    }
    if providers.accounts.isEmpty, starterPreview?.canSend == true {
      return Self.starterTarget
    }
    return nil
  }

  /// Sends a message from Quick Chat without mutating the main window's fresh
  /// New Chat draft, queued project, or draft tool configuration.
  @discardableResult
  func sendQuickChat(
    conversationID: ConversationID?,
    text: String,
    attachments: [ChatAttachment] = [],
    target: MacChatTarget? = nil,
    webSearch: WebSearchOptions? = nil
  ) async -> ConversationID? {
    if let conversationID {
      return await send(conversationID: conversationID, text: text, attachments: attachments)
    }

    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty || !attachments.isEmpty else { return nil }

    let effectiveTarget = validateQuickChatTarget(target)
    if let effectiveTarget,
      StarterPreviewTarget.isStarterAccount(effectiveTarget.accountID),
      providers.accounts.isEmpty,
      starterPreview?.canSend == true
    {
      guard attachments.isEmpty else {
        errorMessage = "Starter Preview supports text only. Connect a provider to send images or files."
        return nil
      }
      do {
        let systemPrompt = preferences.defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let conversation = try await store.createConversation(
          providerID: StarterPreviewTarget.providerID,
          accountID: StarterPreviewTarget.accountID,
          modelID: StarterPreviewTarget.modelID,
          systemPrompt: systemPrompt,
          options: ProviderRequestOptions()
        )
        hydratedConversations[conversation.id] = conversation
        try await reloadSummaries()
        setDraft("", conversationID: conversation.id)
        startGeneration(conversationID: conversation.id, action: .send(trimmed, attachments))
        return conversation.id
      } catch {
        if !isTemporary {
          MacAppAnalytics.reportError(
            operation: "conv_create",
            component: "chat_storage",
            error: error
          )
        }
        errorMessage = error.localizedDescription
        return nil
      }
    }

    guard let effectiveTarget,
      let account = providers.account(effectiveTarget.accountID),
      providers.isReady(account)
    else {
      errorMessage = "Set up a provider connection before starting a chat."
      return nil
    }

    do {
      let systemPrompt = preferences.defaultSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
      var options = ProviderRequestOptions()
      options.reasoning = effectiveTarget.reasoning
      options.webSearch = webSearch

      let conversation = try await store.createConversation(
        providerID: account.providerID,
        accountID: account.id,
        modelID: effectiveTarget.modelID,
        systemPrompt: systemPrompt,
        options: options
      )

      hydratedConversations[conversation.id] = conversation
      try await reloadSummaries()
      setDraft("", conversationID: conversation.id)
      startGeneration(conversationID: conversation.id, action: .send(trimmed, attachments))
      return conversation.id
    } catch {
      if !isTemporary {
        MacAppAnalytics.reportError(
          operation: "conv_create",
          component: "chat_storage",
          error: error
        )
      }
      errorMessage = error.localizedDescription
      return nil
    }
  }

  /// Exports a temporary conversation with its attachment bytes hydrated inline
  /// so it can be promoted into durable history.
  func exportTemporaryConversation(_ id: ConversationID) async -> ChatConversation? {
    guard isTemporary, !isGenerating(id) else { return nil }
    do {
      var conversation = try await store.conversationWithHydratedAttachments(id: id)
      let pendingDraft = draftValues[id] ?? ""
      conversation.draftText = pendingDraft.isEmpty ? nil : pendingDraft
      return conversation
    } catch {
      errorMessage = error.localizedDescription
      return nil
    }
  }

  /// Promotes an exported temporary conversation into durable history under a
  /// fresh conversation ID, offloading any inline attachment bytes to disk.
  @discardableResult
  func saveConversationFromTemporary(_ source: ChatConversation) async -> ConversationID? {
    guard !isTemporary else { return nil }
    var promoted = source
    promoted.id = ConversationID()
    do {
      let saved = try await store.saveConversation(promoted)
      hydratedConversations[saved.id] = saved
      draftValues[saved.id] = saved.draftText ?? ""
      try await reloadSummaries()
      return saved.id
    } catch {
      MacAppAnalytics.reportError(
        operation: "conv_save_temporary",
        component: "chat_storage",
        error: error
      )
      errorMessage = error.localizedDescription
      return nil
    }
  }

  func editAndResend(
    conversationID: ConversationID,
    messageID: ChatMessageID,
    text: String
  ) async -> Bool {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, generationTasks[conversationID] == nil else { return false }
    await loadConversation(conversationID)
    guard let conversation = hydratedConversations[conversationID],
      conversation.messages.contains(where: { $0.id == messageID && $0.role == .user })
    else { return false }
    startGeneration(conversationID: conversationID, action: .edit(messageID, trimmed))
    return true
  }

  func regenerate(
    conversationID: ConversationID,
    confirmingUncertainCompletion: Bool = false
  ) async -> Bool {
    guard generationTasks[conversationID] == nil else { return false }
    await loadConversation(conversationID)
    guard hydratedConversations[conversationID] != nil else { return false }
    startGeneration(
      conversationID: conversationID,
      action: .regenerate(confirmingUncertainCompletion: confirmingUncertainCompletion)
    )
    return true
  }

  func isLatestAssistant(_ messageID: ChatMessageID, conversationID: ConversationID) -> Bool {
    guard let conversation = hydratedConversations[conversationID] else { return false }
    return conversation.messages.last(where: { $0.role == .assistant })?.id == messageID
  }

  func latestAssistantRequiresRegenerationConfirmation(_ conversationID: ConversationID) -> Bool {
    guard
      let conversation = hydratedConversations[conversationID],
      let userIndex = conversation.messages.lastIndex(where: { $0.role == .user })
    else { return false }
    return conversation.messages[(userIndex + 1)..<conversation.messages.endIndex]
      .contains { $0.requiresRegenerationConfirmation }
  }

  func stop(_ conversationID: ConversationID?) async {
    guard let conversationID, let consumerTask = generationTasks[conversationID] else { return }
    await runtime.cancel(conversationID: conversationID)
    consumerTask.cancel()
    await consumerTask.value
    activeToolCallsByConversation.removeValue(forKey: conversationID)
    try? await reloadConversation(conversationID)
    try? await reloadSummaries()
    advanceStreamRevision(for: conversationID)
  }

  func isGenerating(_ conversationID: ConversationID?) -> Bool {
    guard let conversationID else { return false }
    return activeConversationIDs.contains(conversationID)
  }

  private func startGeneration(conversationID: ConversationID, action: GenerationAction) {
    guard generationTasks[conversationID] == nil else { return }
    activeConversationIDs.insert(conversationID)
    activeToolCallsByConversation.removeValue(forKey: conversationID)

    let runtime = self.runtime
    let accumulator = streamAccumulator
    let isTemporary = self.isTemporary
    generationTasks[conversationID] = Task.detached(priority: .userInitiated) { [weak self] in
      guard let self else { return }
      var didStartTurn = false
      var didRecordAnalyticsOutcome = isTemporary
      var didEmitNotificationOutcome = false
      let turnStartedAt = Date.now
      var inlineFailedMessage: ChatMessage?

      do {
        let stream: AsyncThrowingStream<ChatRuntimeEvent, Error>
        switch action {
        case .send(let text, let attachments):
          stream = await runtime.send(
            conversationID: conversationID,
            userText: text,
            attachments: attachments
          )
        case .edit(let messageID, let text):
          stream = await runtime.editAndResend(
            conversationID: conversationID,
            messageID: messageID,
            newText: text
          )
        case .regenerate(let confirmingUncertainCompletion):
          stream = await runtime.regenerate(
            conversationID: conversationID,
            confirmingUncertainCompletion: confirmingUncertainCompletion
          )
        }

        for try await event in stream {
          if case .turnStarted = event, !didStartTurn {
            didStartTurn = true
            await self.recordStarterMessageSentIfNeeded(conversationID: conversationID)
            if !isTemporary {
              await self.trackAcceptedTurn(action)
            }
          }

          switch event {
          case .completed:
            if !didEmitNotificationOutcome {
              didEmitNotificationOutcome = true
              let duration = Date.now.timeIntervalSince(turnStartedAt)
              await self.emitNotificationEvent(
                .turnCompleted,
                conversationID: conversationID,
                duration: duration
              )
            }
          case .cancelled:
            didEmitNotificationOutcome = true
          case .failed:
            if !didEmitNotificationOutcome {
              didEmitNotificationOutcome = true
              let duration = Date.now.timeIntervalSince(turnStartedAt)
              await self.emitNotificationEvent(
                .turnFailed,
                conversationID: conversationID,
                duration: duration
              )
            }
          default:
            break
          }

          // A terminal runtime event can be followed by a thrown error.
          // Keep outcome ownership in this consumer so every turn counts once.
          if !didRecordAnalyticsOutcome {
            switch event {
            case .completed(let message):
              didRecordAnalyticsOutcome = true
              let detail = await self.analyticsDimension(
                conversationID: conversationID,
                providerID: message.providerID
              )
              await MacAppAnalytics.track(.chatTurnCompleted, detail: detail)
            case .cancelled(let message):
              didRecordAnalyticsOutcome = true
              let detail = await self.analyticsDimension(
                conversationID: conversationID,
                providerID: message.providerID
              )
              await MacAppAnalytics.track(.chatTurnCancelled, detail: detail)
            case .failed(let message):
              inlineFailedMessage = message
            default:
              break
            }
          }

          switch event {
          case .textDelta(let messageID, let value):
            if await accumulator.appendText(value, to: messageID) {
              await self.scheduleStreamPresentation(messageID, conversationID: conversationID)
            }
          case .reasoningDelta(let messageID, let value):
            if await accumulator.appendReasoning(value, to: messageID) {
              await self.scheduleStreamPresentation(messageID, conversationID: conversationID)
            }
          case .webSearchActivity(let messageID, let value):
            if await accumulator.upsertWebSearch(value, for: messageID) {
              await self.scheduleStreamPresentation(messageID, conversationID: conversationID)
            }
          case .usage(let messageID, let value):
            if await accumulator.setUsage(value, for: messageID) {
              await self.scheduleStreamPresentation(messageID, conversationID: conversationID)
            }
          default:
            await self.handle(event, conversationID: conversationID)
          }
        }
      } catch is CancellationError {
        didEmitNotificationOutcome = true
        if didStartTurn, !didRecordAnalyticsOutcome {
          didRecordAnalyticsOutcome = true
          let detail = await self.analyticsDimension(conversationID: conversationID)
          await MacAppAnalytics.track(.chatTurnCancelled, detail: detail)
        }
        await self.handleGenerationCancellation(
          conversationID: conversationID,
          action: action,
          didStartTurn: didStartTurn
        )
      } catch {
        if !didEmitNotificationOutcome {
          didEmitNotificationOutcome = true
          let duration = Date.now.timeIntervalSince(turnStartedAt)
          await self.emitNotificationEvent(
            .turnFailed,
            conversationID: conversationID,
            duration: duration
          )
        }
        if !didRecordAnalyticsOutcome {
          didRecordAnalyticsOutcome = true
          let resolvedProviderID = await self.analyticsProviderID(
            conversationID: conversationID,
            providerID: inlineFailedMessage?.providerID
          )
          if didStartTurn {
            await MacAppAnalytics.reportError(
              operation: "chat",
              component: MacAppAnalytics.providerComponent(
                prefix: "chat",
                providerID: resolvedProviderID
              ),
              error: error
            )
          } else {
            await MacAppAnalytics.reportError(
              operation: "chat_prepare",
              component: "chat_storage",
              error: error
            )
          }
          let detail = await self.analyticsDimension(
            conversationID: conversationID,
            providerID: resolvedProviderID
          )
          await MacAppAnalytics.track(
            didStartTurn ? .chatTurnFailed : .chatPreparationFailed,
            detail: detail
          )
        }
        await self.handleGenerationFailure(
          error,
          conversationID: conversationID,
          action: action,
          didStartTurn: didStartTurn
        )
      }

      if let failedMessage = inlineFailedMessage, !didRecordAnalyticsOutcome {
        didRecordAnalyticsOutcome = true
        let resolvedProviderID = await self.analyticsProviderID(
          conversationID: conversationID,
          providerID: failedMessage.providerID
        )
        await MacAppAnalytics.reportError(
          operation: "chat",
          component: MacAppAnalytics.providerComponent(
            prefix: "chat",
            providerID: resolvedProviderID
          ),
          persistedChatErrorCode: failedMessage.errorCode
        )
        let detail = await self.analyticsDimension(
          conversationID: conversationID,
          providerID: resolvedProviderID
        )
        await MacAppAnalytics.track(.chatTurnFailed, detail: detail)
      }

      // Cancellation may end the stream without delivering its terminal event.
      if didStartTurn, !didRecordAnalyticsOutcome {
        let resolvedProviderID = await self.analyticsProviderID(conversationID: conversationID)
        if !Task.isCancelled {
          await MacAppAnalytics.reportError(
            "chat_stream_incomplete",
            component: MacAppAnalytics.providerComponent(
              prefix: "chat",
              providerID: resolvedProviderID
            )
          )
        }
        let detail = await self.analyticsDimension(conversationID: conversationID)
        await MacAppAnalytics.track(
          Task.isCancelled ? .chatTurnCancelled : .chatTurnFailed,
          detail: detail
        )
      }
      await self.finishGeneration(conversationID)
    }
  }

  private func emitNotificationEvent(
    _ event: LocalNotificationEvent,
    conversationID: ConversationID,
    duration: TimeInterval?
  ) {
    onNotificationEvent?(event, conversationID, isTemporary, duration)
  }

  private func recordStarterMessageSentIfNeeded(conversationID: ConversationID) {
    guard let resolvedProviderID = analyticsProviderID(conversationID: conversationID),
      StarterPreviewTarget.isStarterProvider(resolvedProviderID)
    else { return }
    starterPreview?.recordStarterMessageSent()
  }

  private func analyticsProviderID(
    conversationID: ConversationID,
    providerID: ProviderID? = nil
  ) -> ProviderID? {
    if let providerID { return providerID }
    return (hydratedConversations[conversationID] ?? summary(conversationID))?.providerID
  }

  /// Composer-style provider · model · effort label, sanitized for analytics.
  private func analyticsDimension(
    conversationID: ConversationID?,
    providerID: ProviderID? = nil
  ) -> String? {
    guard let conversationID,
      let conversation = hydratedConversations[conversationID] ?? summary(conversationID)
    else { return nil }
    let resolvedProviderID = providerID ?? conversation.providerID
    if StarterPreviewTarget.isStarterProvider(resolvedProviderID) {
      return "\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName)"
    }
    let kind = ProviderKind(providerID: resolvedProviderID)
    let providerName = kind.displayName.isEmpty ? resolvedProviderID.rawValue : kind.displayName
    let modelID = conversation.modelID
    let modelRecord = providers.modelRecord(for: conversation.accountID, modelID: modelID)
    let capabilities = ModelCapabilityResolver.resolve(
      kind: kind,
      modelID: modelID,
      model: modelRecord?.model
    )
    return MacTargetLabelFormatter.analyticsDimension(
      providerID: resolvedProviderID,
      providerName: providerName,
      modelName: modelRecord?.model.displayName ?? modelID.rawValue,
      modelID: modelID.rawValue,
      supportedParameters: modelRecord?.model.supportedParameters ?? [],
      reasoning: conversation.options.reasoning,
      capabilities: capabilities
    )
  }

  private func trackAcceptedTurn(_ action: GenerationAction) {
    switch action {
    case .send(_, let attachments):
      if !attachments.isEmpty {
        let category: MacAppAnalytics.Dimension = attachments.allSatisfy({ $0.isImage })
          ? .image : (attachments.contains(where: { $0.isImage }) ? .mixed : .file)
        MacAppAnalytics.track(.attachmentSent, dimension: category)
      }
    case .edit:
      MacAppAnalytics.track(.messageEdited)
    case .regenerate:
      MacAppAnalytics.track(.responseRegenerated)
    }
  }

  private func handleGenerationCancellation(
    conversationID: ConversationID,
    action: GenerationAction,
    didStartTurn: Bool
  ) async {
    activeToolCallsByConversation.removeValue(forKey: conversationID)
    if !didStartTurn, let draft = action.draftToRestoreIfTurnNeverStarts {
      setDraft(draft, conversationID: conversationID)
    }
    try? await reloadConversation(conversationID)
    try? await reloadSummaries()
    advanceStreamRevision(for: conversationID)
  }

  private func handleGenerationFailure(
    _ error: Error,
    conversationID: ConversationID,
    action: GenerationAction,
    didStartTurn: Bool
  ) async {
    activeToolCallsByConversation.removeValue(forKey: conversationID)
    if !didStartTurn, let draft = action.draftToRestoreIfTurnNeverStarts {
      setDraft(draft, conversationID: conversationID)
    }
    errorMessage = error.localizedDescription
    try? await reloadConversation(conversationID)
    try? await reloadSummaries()
    advanceStreamRevision(for: conversationID)
  }

  private func finishGeneration(_ conversationID: ConversationID) {
    activeConversationIDs.remove(conversationID)
    generationTasks.removeValue(forKey: conversationID)
    onTurnFinished?()
  }

  private func handle(_ event: ChatRuntimeEvent, conversationID: ConversationID) async {
    switch event {
    case .turnStarted(let turn):
      try? await reloadConversation(conversationID)
      await streamAccumulator.reset(turn.assistantMessage.id)
      livePresentations[turn.assistantMessage.id] = MacLiveMessagePresentation(
        messageID: turn.assistantMessage.id
      )
      try? await reloadSummaries()
      advanceStreamRevision(for: conversationID)

    case .textDelta, .reasoningDelta, .webSearchActivity, .usage:
      // Raw deltas are consumed by the detached stream task and accumulator.
      break

    case .toolCallsStarted(_, let calls):
      activeToolCallsByConversation[conversationID] = calls
      advanceStreamRevision(for: conversationID)

    case .toolRound(let messageID, _):
      activeToolCallsByConversation.removeValue(forKey: conversationID)
      await flushStreamPresentation(messageID, conversationID: conversationID)
      livePresentations.removeValue(forKey: messageID)?.cancelPendingRenders()
      try? await reloadConversation(conversationID)
      try? await reloadSummaries()
      await streamAccumulator.reset(messageID)
      livePresentations[messageID] = MacLiveMessagePresentation(messageID: messageID)
      advanceStreamRevision(for: conversationID)

    case .completed(let message), .cancelled(let message), .failed(let message):
      activeToolCallsByConversation.removeValue(forKey: conversationID)
      await flushStreamPresentation(message.id, conversationID: conversationID)
      await streamAccumulator.remove(message.id)
      livePresentations.removeValue(forKey: message.id)?.cancelPendingRenders()
      if message.status == .failed {
        errorMessage = message.errorDescription ?? "The response failed."
      }
      try? await reloadConversation(conversationID)
      try? await reloadSummaries()
      advanceStreamRevision(for: conversationID)
    }
  }

  private func scheduleStreamPresentation(
    _ messageID: ChatMessageID,
    conversationID: ConversationID
  ) {
    guard streamPresentationTasks[messageID] == nil else { return }
    streamPresentationTasks[messageID] = Task { @MainActor [weak self] in
      guard let self else { return }
      defer { streamPresentationTasks.removeValue(forKey: messageID) }
      do {
        try await Task.sleep(for: Self.streamPresentationInterval)
      } catch {
        return
      }
      await presentStreamTarget(messageID, conversationID: conversationID)
    }
  }

  private func presentStreamTarget(
    _ messageID: ChatMessageID,
    conversationID: ConversationID
  ) async {
    guard let target = await streamAccumulator.takeSnapshot(for: messageID) else { return }
    let presentation: MacLiveMessagePresentation
    if let existing = livePresentations[messageID] {
      presentation = existing
    } else {
      let created = MacLiveMessagePresentation(messageID: messageID)
      livePresentations[messageID] = created
      presentation = created
    }
    guard presentation.apply(
      content: target.content,
      reasoning: target.reasoning,
      usage: target.usage,
      webSearches: target.webSearches
    ) else { return }
    advanceStreamRevision(for: conversationID)
  }

  private func flushStreamPresentation(
    _ messageID: ChatMessageID,
    conversationID: ConversationID
  ) async {
    if let task = streamPresentationTasks.removeValue(forKey: messageID) {
      task.cancel()
      await task.value
    }
    await presentStreamTarget(messageID, conversationID: conversationID)
  }

  private func advanceStreamRevision(for conversationID: ConversationID) {
    streamRevisions[conversationID, default: 0] &+= 1
  }

  private func applySearchResults(_ results: [ConversationSearchResult]) {
    searchItems = Self.searchItems(from: results)
  }

  nonisolated static func searchItems(from results: [ConversationSearchResult]) -> [SearchItem] {
    var items: [SearchItem] = []
    var indexByConversation: [ConversationID: Int] = [:]

    for result in results {
      if let existingIndex = indexByConversation[result.conversationID] {
        // Preserve a matched messageID if an earlier title-only match already
        // claimed this conversation's slot during deduplication.
        if items[existingIndex].messageID == nil, let matchedMessageID = result.messageID {
          items[existingIndex] = SearchItem(
            conversationID: result.conversationID,
            messageID: matchedMessageID,
            title: result.title,
            snippet: result.snippet,
            role: result.role,
            updatedAt: result.updatedAt
          )
        }
        continue
      }

      indexByConversation[result.conversationID] = items.count
      items.append(
        SearchItem(
          conversationID: result.conversationID,
          messageID: result.messageID,
          title: result.title,
          snippet: result.snippet,
          role: result.role,
          updatedAt: result.updatedAt
        )
      )
    }

    return items
  }

  private func validatedNewChatTarget() -> MacChatTarget? {
    if let current = newChatTarget {
      if let account = providers.account(current.accountID),
        providers.isReady(account),
        providers.models(for: current.accountID).contains(where: {
          $0.model.id == current.modelID && $0.isAvailable
        })
      {
        return current
      }
      newChatTarget = nil
    }
    return providers.preferredTarget()
  }

  private func cancelDraftPersistence(for conversationID: ConversationID) {
    draftRevisions[conversationID, default: 0] &+= 1
    draftTasks.removeValue(forKey: conversationID)?.cancel()
  }

  private func clearPresentationState(for id: ConversationID) {
    conversationLoadTasks.removeValue(forKey: id)?.cancel()
    if let conversation = hydratedConversations[id] {
      let messageIDs = Set(conversation.messages.map(\.id))
      for messageID in messageIDs {
        streamPresentationTasks.removeValue(forKey: messageID)?.cancel()
        livePresentations.removeValue(forKey: messageID)?.cancelPendingRenders()
      }
      Task { [streamAccumulator] in
        await streamAccumulator.remove(messageIDs)
      }
    }

    hydratedConversations.removeValue(forKey: id)
    draftTasks.removeValue(forKey: id)?.cancel()
    draftRevisions.removeValue(forKey: id)
    draftValues.removeValue(forKey: id)
    activeToolCallsByConversation.removeValue(forKey: id)
    streamRevisions.removeValue(forKey: id)
  }

  private func reloadConversation(_ id: ConversationID) async throws {
    var conversation = try await store.conversation(id: id)
    if draftTasks[id] != nil, let pendingDraft = draftValues[id] {
      conversation.draftText = pendingDraft.isEmpty ? nil : pendingDraft
    } else {
      draftValues[id] = conversation.draftText ?? ""
    }
    hydratedConversations[id] = conversation
  }

  private func reloadSummaries() async throws {
    let summaries = Self.sorted(await store.conversationSummaries())
    guard summaries != conversationSummaries else { return }
    conversationSummaries = summaries
    summariesByID = Dictionary(
      summaries.map { ($0.id, $0) },
      uniquingKeysWith: { first, _ in first }
    )
    onSummariesChanged?(summaries)
    if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      updateSearch(searchQuery)
    }
  }

  private static func sorted(_ values: [ChatConversation]) -> [ChatConversation] {
    values.sorted { lhs, rhs in
      if lhs.updatedAt == rhs.updatedAt { return lhs.id.rawValue > rhs.id.rawValue }
      return lhs.updatedAt > rhs.updatedAt
    }
  }
}

struct MacPreparedConversation: Identifiable, Sendable {
  let id: ConversationID?
  let conversation: ChatConversation?

  static var newChat: Self { Self(id: nil, conversation: nil) }
}

